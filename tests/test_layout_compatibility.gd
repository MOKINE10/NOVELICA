extends SceneTree
const Inside = preload("res://tests/helpers/Inside.gd")

const Block = preload("res://Runtime/Godot/Block/Block.gd")
const Entry = preload("res://Runtime/Godot/Block/BlockEntry.gd")
const Obj = preload("res://Runtime/Godot/Obj/NodeObj.gd")
const FIXTURE := "res://tests/fixtures/layout_4_6_1.json"
var failures := 0

func _initialize() -> void:
	call_deferred("run")

func pair(value: Vector2) -> Array:
	return [value.x, value.y]

func output(obj: Control) -> Array:
	var node: TextureRect = obj.get_node("Output")
	var viewport: SubViewport = obj.get_node("VP")
	return [pair(obj.obj_texture_size), pair(node.size), pair(node.pivot_offset), pair(node.position),
		pair(node.scale), node.rotation, node.flip_h, node.flip_v, pair(viewport.size), pair(viewport.size_2d_override)]

func sample(block: Control) -> Array:
	var obj = block.get_object(0)
	var display = obj.get_node("VP/DrawRoot").get_child(0)
	var body = display.body
	var speaker = display.get_node("Window/Speaker")
	var text: Control = display.text_root
	return [output(obj), pair(display.window.position), pair(display.window.size),
		pair(body.position), pair(body.size), body.get_line_count(), body.first_line_width(),
		pair(speaker.position), pair(display.get_node("Window/SpeakerImage").position),
		speaker.font_size, pair(text.pivot_offset), pair(text.position),
		pair(text.scale), text.rotation, pair(Inside.quake_rest(obj))]

func settle() -> void:
	for i in 4: await process_frame

func run() -> void:
	var cases := {}
	var obj := Obj.new()
	root.add_child(obj)
	obj.size = Vector2(731, 411)
	await settle()
	for dims in [Vector2.ZERO, Vector2.ONE, Vector2(99.25, 13.5), Vector2(1024, 2048)]:
		obj.notify_texture_size(dims)
		obj.obj_pos_x = -323.5
		obj.obj_pos_y = 280.75
		obj.obj_scale = 0.725
		obj.obj_rotation = -33.0
		obj.flip_h = true
		obj._quake_offset = Vector2(1.5, -2.75)
		obj.update_transform()
		cases[str(dims)] = output(obj)
	obj.free()
	var block := Block.new()
	block.size = Vector2(870, 443)
	var entry := Entry.new()
	entry.kind = "main_text"
	entry.speaker = "Speaker"
	entry.window_position = Vector2(53.5, 123)
	entry.window_size = Vector2(362, 181)
	entry.text = "Text\nA longer second line"
	entry.font_size = 23
	entry.speaker_align_to_text = true
	entry.speaker_offset_x = -4.25
	entry.obj_pos_x = 113.25
	entry.obj_pos_y = -71.0
	entry.obj_scale = 0.84
	entry.obj_rotation = 27
	entry.slide_enabled = true
	entry.slide_duration = 1
	entry.slide_from_scale = 1.25
	entry.slide_from_x = -50.0
	entry.quake_enabled = true
	entry.q_duration_x = 1.0
	entry.q_gain_x = 13
	entry.q_frequency_x = 3
	entry.q_jitter = false
	block.objects.assign([entry])
	root.add_child(block)
	block.set_process(false)
	for alignment in 3:
		entry.horizontal_alignment = alignment
		entry.flip_h = alignment == 1
		entry.flip_v = alignment == 2
		await settle()
		cases["alignment%d" % alignment] = sample(block)
	entry.text = "折り返される長い本文です。A long line of wrapped text for layout checks."
	entry.window_size = Vector2(223, 144)
	entry.font_size = 18
	await settle()
	cases["wrapped"] = sample(block)
	block.play()
	block.advance(0.375)
	await settle()
	cases["slide_quake"] = sample(block)
	block.size = Vector2(1024, 576)
	await settle()
	cases["resize"] = sample(block)
	block.advance(1)
	await settle()
	cases["end"] = sample(block)
	entry.speaker_align_to_text = false
	entry.window_size = Vector2(32, 64)
	entry.text = ""
	await settle()
	cases["small"] = sample(block)
	block.free()
	if "--record" in OS.get_cmdline_user_args():
		if FileAccess.file_exists("res://Core/Layout/ObjectLayout.gd"):
			push_error("Record only in the pre-extraction copy")
			quit(1)
			return
		FileAccess.open(FIXTURE, FileAccess.WRITE).store_string(JSON.stringify(cases, "\t") + "\n")
		print("Recorded layout cases: ", cases.size())
	else:
		var expected: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(FIXTURE))
		for key in cases: compare(cases[key], expected[key], key)
		print("Layout compatibility checks: %s (%d failures)" % ["PASS" if failures == 0 else "FAIL", failures])
	quit(0 if failures == 0 else 1)

func compare(actual: Variant, expected: Variant, location: String) -> void:
	if actual is Array and expected is Array and actual.size() == expected.size():
		for i in actual.size(): compare(actual[i], expected[i], location + "/%d" % i)
	elif actual is float or actual is int:
		if absf(float(actual) - float(expected)) > 0.0001:
			push_error("%s: %.9f != %.9f" % [location, actual, expected])
			failures += 1
	elif actual != expected:
		push_error(location + " differs")
		failures += 1
