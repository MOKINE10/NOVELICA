extends SceneTree

const Book = preload("res://Runtime/Godot/Book/Book.gd")
const Section = preload("res://Runtime/Godot/Book/Section.gd")
const Segment = preload("res://Runtime/Godot/Book/Segment.gd")
const Block = preload("res://Runtime/Godot/Block/Block.gd")
const Entry = preload("res://Runtime/Godot/Block/BlockEntry.gd")
const Command = preload("res://Runtime/Godot/UI/UiControl.gd")
const FIXTURE = "res://tests/fixtures/book_playback_4_6_1.json"
var failures := 0

func _initialize() -> void: call_deferred("run")

func ui_command(action: int, target := 1, path := "", delayed := false) -> Resource:
	var command := Command.new()
	command.action = action
	command.target = target
	command.target_path = NodePath(path)
	command.sync_text_window_appearance = delayed
	command.fade_duration = 0.2
	return command

func capture(actions: Array, automatic := true, same_initial := false, cycle := false, zero := false) -> Array:
	var book := Book.new()
	book.book_id = "book-fixture"
	book.auto_advance = automatic
	book.first_section_id = "a"
	var texture := ImageTexture.create_from_image(Image.create(2, 2, false, Image.FORMAT_RGBA8))
	for id in ["c", "a", "b"]:
		var section := Section.new()
		section.section_id = id
		section.name = "Section_" + id
		section.next_section_id = "b" if id == "a" else (("a" if cycle else "c") if id == "b" else "")
		for i in 2:
			var segment := Segment.new()
			segment.segment_id = id + "-segment-%d" % i
			var block := Block.new()
			block.block_id = id + "-block-%d" % i
			block.bg_image = texture if id != "c" and not zero else null
			block.bg_duration = 0.3 if not zero else 0.0
			var entry := Entry.new()
			entry.display_name = "Main"
			entry.kind = "main_text"
			entry.layer = 20
			entry.fade_enabled = not zero
			entry.fade_duration = 0.2
			entry.window_fade_enabled = not zero
			entry.window_fade_duration = 0.1
			block.objects.assign([entry])
			if not zero:
				if id == "a" and i == 0: block.ui_controls.assign([ui_command(1, 2, "Buttons")])
				if id == "b" and i == 0:
					var disabled := ui_command(0, 2, "Buttons", true)
					disabled.text_window_label = "Missing"
					block.ui_controls.assign([ui_command(2, 1, "", true), ui_command(1), disabled, null])
				if id == "c" and i == 1: block.ui_controls.assign([ui_command(3, 0)])
			segment.add_child(block)
			section.add_child(segment)
		book.add_child(section)
	root.add_child(book)
	book.set_process(false)
	var ui = book.get_ui_layer()
	ui.set_process(false)
	var buttons := Control.new()
	buttons.name = "Buttons"
	ui.ui_root.add_child(buttons)
	for i in 3: await process_frame
	var events: Array = []
	book.section_started.connect(func(index: int, id: String): events.append(["section", index, id, book.elapsed]))
	book.book_finished.connect(func(id: String): events.append(["finished", id, book.elapsed]))
	book.playback_failed.connect(func(message: String): events.append(["error", message, book.elapsed]))
	for section in book.get_sections():
		section.section_finished.connect(func(id: String): events.append(["section_finished", id, book.elapsed]))
		section.segment_started.connect(func(index: int, id: String): events.append(["segment", index, id, book.elapsed, book.playing]))
	book.play(texture if same_initial else null)
	var states: Array = []
	for action in actions:
		var accepted := true
		match action[0]:
			"advance": book.advance(action[1])
			"next": book.next_section()
			"seek": accepted = book.seek_segment(action[1])
			"auto": book.auto_advance = action[1]
			"route": book.get_sections()[2].next_section_id = action[1]
			"stop": book.stop()
			"play": accepted = book.play(texture if same_initial else null)
			"preview": book.preview_section(action[1])
			"reset": book.reset_preview()
			"claim": book.get_sections()[action[1]].play()
			"drag":
				ui._dragging = true
				book._process(action[1])
				ui._dragging = false
		var children: Array = []
		for section in book.get_sections():
			var segments: Array = []
			for segment in section.get_segments():
				var block = segment.get_current_block()
				segments.append([segment.visible, segment.playing, segment.completed, segment.elapsed,
					block.elapsed if block != null else -1.0, block.get_playback_duration() if block != null else -1.0])
			children.append([section.visible, section.playing, section.completed, section.elapsed, section.current_index, segments])
		states.append([accepted, book.current_index, book.elapsed, book.playing, book.completed, book.last_error,
			events.duplicate(true), children, book.get_bg_image() == texture,
			[ui.ui_root.visible, ui.ui_root.modulate.a, ui.seek_bar.visible, ui.seek_bar.modulate.a, buttons.visible, buttons.modulate.a]])
	book.free()
	await process_frame
	return states

func compare(a: Variant, b: Variant, at: String) -> void:
	if a is Array and b is Array:
		if a.size() != b.size():
			failures += 1
			push_error(at + ": different lengths")
			return
		for i in a.size(): compare(a[i], b[i], at + "/%d" % i)
	elif (a is int or a is float) and (b is int or b is float):
		if absf(float(a) - float(b)) > 0.0001:
			failures += 1
			push_error("%s: %s != %s" % [at, a, b])
	elif a != b:
		failures += 1
		push_error("%s: %s != %s" % [at, a, b])

func run() -> void:
	var states: Array = []
	for same in [false, true]:
		states.append(await capture([["advance", 0.0], ["advance", 0.1], ["drag", 9.0], ["advance", 0.4], ["advance", 0.1], ["advance", 0.25], ["advance", 10.0], ["reset", 0]], true, same))
		states.append(await capture([["advance", 0.1], ["seek", 1], ["advance", 0.1], ["seek", 0], ["advance", 0.6], ["seek", 1], ["advance", 0.1], ["seek", -1], ["seek", 2], ["advance", 10.0], ["seek", 0], ["advance", 10.0]], true, same))
	states.append(await capture([["advance", 10.0], ["advance", 10.0], ["next", 0], ["advance", 10.0], ["next", 0], ["advance", 10.0], ["next", 0]], false))
	states.append(await capture([["advance", 10.0], ["auto", true], ["advance", 0.0], ["auto", false], ["advance", 10.0], ["next", 0], ["advance", 10.0], ["next", 0]], false))
	states.append(await capture([["route", ""], ["advance", 10.0], ["play", 0], ["advance", 10.0], ["reset", 0], ["play", 0], ["advance", 0.1], ["stop", 0], ["advance", 10.0], ["claim", 2], ["seek", 1], ["advance", 10.0]]))
	states.append(await capture([["advance", 1.2], ["advance", 0.5], ["seek", 1], ["advance", 0.3], ["stop", 0]], true, false, true))
	states.append(await capture([["advance", 0.0]], true, false, true, true))
	if "--record" in OS.get_cmdline_user_args():
		if FileAccess.file_exists("res://Core/Book/BookPlayback.gd"):
			push_error("Record only in the pre-Book-Core baseline")
			quit(1)
			return
		var file := FileAccess.open(FIXTURE, FileAccess.WRITE)
		file.store_string(JSON.stringify(states, "\t") + "\n")
		print("Recorded pre-extraction Book states")
	else:
		compare(states, JSON.parse_string(FileAccess.get_file_as_string(FIXTURE)), "Book")
		print("Book compatibility checks: %s (%d failures)" % ["PASS" if failures == 0 else "FAIL", failures])
	quit(0 if failures == 0 else 1)
