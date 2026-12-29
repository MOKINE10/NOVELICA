extends SceneTree
# Reads whole works, leaves a bookmark at every checkpoint and continues from
# it in a new copy of the Book. Both have to be in the same state.
const Segment = preload("res://Runtime/Godot/Book/Segment.gd")
const WORKS := ["res://Examples/InteractionDemo.tscn", "res://Examples/InputKitDemo.tscn", "res://Examples/PlaybackDemo.tscn", "res://Examples/FunctionalDemo.tscn", "res://Examples/BookDemo.tscn"]
var failures := 0

func check(ok: bool, message: String) -> void:
	if ok: return
	failures += 1
	push_error(message)

func _initialize() -> void: call_deferred("run")

func open(path: String) -> Control:
	var scene = load(path).instantiate()
	if scene.has_method("capture_bookmark"):
		scene.autoplay = false
		scene.settings.reset()
	root.add_child(scene)
	return scene if scene.has_method("capture_bookmark") else scene.find_children("*", "NovelicaBook", true, false)[0]

func signature(book: Node) -> Dictionary:
	var section = book.get_current_section()
	var segment = section.get_current_segment()
	var block = segment.get_current_block()
	var tracks := {}
	if book.audio_session != null:
		for key in book.audio_session.clock.tracks:
			var state: Dictionary = book.audio_session.clock.tracks[key]
			tracks[key] = [state.asset, snappedf(state.volume, 0.01), snappedf(state.target, 0.01)]
	var path := []
	for item in section.path_segments().slice(0, section.current_index + 1): path.append(item.segment_id)
	return {"section": section.section_id, "segment": segment.segment_id, "block": block.block_id if block != null else "",
		"path": path, "variables": book.variables.duplicate(true), "tracks": tracks, "bg": [_path(block, "from_image"), _path(block, "to_image")],
		"poses": segment._initial_entries.size(), "ui": book.get_ui_layer().capture_state(), "waiting": segment.waiting.duplicate(true)}

func _path(block: Node, key: String) -> String:
	var image = block._bg.material.get_shader_parameter(key) if block != null else null
	return image.resource_path if image != null else ""

func answer(book: Node, turn: int) -> void:
	var section = book.get_current_section()
	var segment = section.get_shown_segment() if section != null else null
	if segment == null: return
	if segment.reads_by_click():
		segment.click()
		return
	var waiting: Dictionary = segment.waiting
	match waiting.get("action", ""):
		"Wait Input":
			var control = segment.input_control()
			var found: Array = control.suggestions() if control != null else []
			segment.submit_input(found[turn % found.size()].value if not found.is_empty() else 1)
		"Wait Click": segment.accept_input()
		"Wait Button": segment.accept_input(waiting.button)
		"Wait Until": book.variables.ready = true

func read(path: String) -> void:
	var book := open(path)
	var other := open(path)
	book.set_process(false)
	other.set_process(false)
	await process_frame
	check(book.play(), "Play " + path + book.last_error)
	var tried := 0
	var last := {}
	for turn in 1500:
		if not book.playing: break
		var place := [book._checkpoint.segment.segment_id, book._checkpoint.block]
		# The state right at a checkpoint can be compared directly.
		if last.is_empty() or place != last.place or turn % 40 == 0:
			var segment = book.get_current_section().get_current_segment()
			var fresh: bool = last.is_empty() or place != last.place
			last = {"place": place}
			var saved: Dictionary = JSON.parse_string(JSON.stringify(book.capture_bookmark(), "", false, true))
			check(not saved.is_empty(), "Capture")
			var expected := signature(book)
			other.restore_system_variables(book.capture_system_variables())
			check(other.restore_bookmark(saved), "Continue in %s: %s" % [path, other.last_error])
			var again: Dictionary = JSON.parse_string(JSON.stringify(other.capture_bookmark(), "", false, true))
			check(JSON.stringify(again) == JSON.stringify(saved), "A bookmark of the bookmark\n%s\n%s" % [saved, again])
			if fresh and place[1] == 0: other.advance(segment.total_elapsed)
			var found := signature(other)
			check(found.section == expected.section and found.segment == expected.segment and found.path == expected.path, "Place in %s\n%s\n%s" % [path, expected, found])
			check(other._checkpoint.block == place[1] and other.variables.keys().size() <= book.variables.keys().size(), "Block %s" % [place])
			if fresh and place[1] == 0:
				for key in expected: check(var_to_str(expected[key]) == var_to_str(found[key]) or (key == "variables" and expected[key] == found[key]) , "%s of %s in %s\n%s\n%s" % [key, expected.segment, path, expected[key], found[key]])
				tried += 1
			other.advance(0.1)
			check(other.playing or other.completed, "Go on " + other.last_error)
		answer(book, turn)
		book.advance(0.25)
	check(book.completed, "Finish " + path + " " + book.last_error)
	print(path.get_file(), " compared ", tried)
	check(tried > 2, "Compared something")
	check(book.capture_bookmark().is_empty(), "Nothing to save after the end")
	for item in [book, other]: (item if item.get_parent() == root else item.get_parent()).queue_free()
	await process_frame

func run() -> void:
	for path in WORKS: await read(path)
	print("Bookmark ", "PASS" if failures == 0 else "FAIL")
	quit(0 if failures == 0 else 1)
