extends SceneTree

const Section = preload("res://Runtime/Godot/Book/Section.gd")
const Segment = preload("res://Runtime/Godot/Book/Segment.gd")
const Block = preload("res://Runtime/Godot/Block/Block.gd")
const Entry = preload("res://Runtime/Godot/Block/BlockEntry.gd")
const FIXTURE = "res://tests/fixtures/section_playback_4_6_1.json"
var failures := 0

func _initialize() -> void: call_deferred("run")

func capture(actions: Array, automatic: bool, same_initial: bool) -> Array:
	var section := Section.new()
	section.section_id = "section-fixture"
	section.auto_advance = automatic
	var texture := ImageTexture.create_from_image(Image.create(2, 2, false, Image.FORMAT_RGBA8))
	for i in 4:
		var segment := Segment.new()
		segment.segment_id = "segment-%d" % i
		if i != 1:
			var block := Block.new()
			block.block_id = "block-%d" % i
			block.bg_image = texture if i < 3 else null
			block.bg_duration = 0.4 if i == 0 else (9.0 if i == 2 else 0.0)
			var entry := Entry.new()
			entry.display_name = "Main"
			entry.kind = "main_text"
			entry.layer = 20
			entry.fade_enabled = i < 3
			entry.fade_duration = 0.25 if i == 0 else 0.5
			block.objects.assign([entry])
			segment.add_child(block)
		section.add_child(segment)
	root.add_child(section)
	section.set_process(false)
	for i in 3: await process_frame
	var events: Array = []
	section.segment_started.connect(func(index: int, id: String): events.append(["segment", index, id, section.elapsed]))
	section.section_finished.connect(func(id: String): events.append(["finished", id, section.elapsed]))
	for i in 4:
		var segment = section.get_segments()[i]
		segment.block_started.connect(func(index: int, id: String): events.append(["block", i, index, id, section.elapsed]))
		segment.segment_finished.connect(func(id: String): events.append(["segment_finished", id, section.elapsed]))
	section.play(texture if same_initial else null)
	var result: Array = []
	for action in actions:
		var accepted := true
		match action[0]:
			"advance": section.advance(action[1])
			"next": section.next_segment()
			"seek": accepted = section.seek_segment(action[1])
			"auto": section.auto_advance = action[1]
		var children: Array = []
		for segment in section.get_segments():
			var block = segment.get_current_block()
			var display: Array = []
			if block != null and block.has_node("Bg"):
				var bg = block.get_node("Bg")
				display = [block.elapsed, block.get_playback_duration(), bg.progress,
					bg.material.get_shader_parameter("from_image") == texture,
					bg.material.get_shader_parameter("to_image") == texture,
					block.get_object(0).get_node("VP/DrawRoot").get_child(0).text_root.modulate.a]
			children.append([segment.visible, segment.playing, segment.completed, segment.elapsed, segment.current_index, display])
		result.append([accepted, section.current_index, section.elapsed, section.playing, section.completed,
			events.duplicate(true), children, section.get_bg_image() == texture])
	section.free()
	await process_frame
	return result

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
		states.append(await capture([["advance", 0.0], ["advance", 0.1], ["advance", 0.3], ["advance", 0.2], ["advance", 0.3], ["advance", 10.0]], true, same))
		states.append(await capture([["advance", 10.0], ["next", 0], ["advance", 1.0], ["next", 0], ["advance", 10.0], ["next", 0], ["next", 0], ["advance", 10.0]], false, same))
		states.append(await capture([["advance", 0.1], ["seek", 2], ["advance", 0.2], ["seek", 0], ["advance", 0.1], ["seek", 1], ["advance", 0.2], ["seek", -1], ["seek", 4], ["seek", 3], ["advance", 10.0]], true, same))
	states.append(await capture([["advance", 10.0], ["auto", true], ["advance", 0.0], ["auto", false], ["advance", 10.0], ["next", 0], ["next", 0]], false, false))
	if "--record" in OS.get_cmdline_user_args():
		if FileAccess.file_exists("res://Core/Section/SectionPlayback.gd"):
			push_error("Record only in the pre-Section-Core baseline")
			quit(1)
			return
		var file := FileAccess.open(FIXTURE, FileAccess.WRITE)
		file.store_string(JSON.stringify(states, "\t") + "\n")
		print("Recorded pre-extraction Section states")
	else:
		compare(states, JSON.parse_string(FileAccess.get_file_as_string(FIXTURE)), "Section")
		print("Section compatibility checks: %s (%d failures)" % ["PASS" if failures == 0 else "FAIL", failures])
	quit(0 if failures == 0 else 1)
