extends SceneTree
const Inside = preload("res://tests/helpers/Inside.gd")

# Golden states captured with Godot 4.6.1 before the Core extraction.
const Block = preload("res://Runtime/Godot/Block/Block.gd")
const Entry = preload("res://Runtime/Godot/Block/BlockEntry.gd")
const Command = preload("res://Runtime/Godot/UI/UiControl.gd")
const UILayer = preload("res://Runtime/Godot/UI/UILayer.tscn")
const FIXTURE = "res://tests/fixtures/block_playback_4_6_1.json"
var failures := 0
var events: Array = []

class Host extends Control:
	var ui: Node
	func get_ui_layer() -> Node:
		return ui

func _initialize() -> void:
	call_deferred("run")

func record_object(obj: Control) -> Array:
	var output: Control = obj.get_node("Output")
	var main: bool = obj.get_script().resource_path.ends_with("MainTextObj.gd")
	var body: Control = obj.get_node("VP/DrawRoot").get_child(0).text_root if main else output
	return [obj.visible, obj.obj_pos_x, obj.obj_pos_y, obj.obj_scale, obj.obj_rotation,
		output.modulate.a, body.modulate.a, body.position.x, body.position.y,
		Inside.quake_offset(obj).x, Inside.quake_offset(obj).y, Inside.quaking(obj), Inside.sliding(obj)]

func capture(style: int, jitter: bool, steps: Array, zero_duration := false) -> Array:
	var host := Host.new()
	host.ui = UILayer.instantiate()
	host.add_child(host.ui)
	root.add_child(host)
	host.ui.follow_text_window = false
	var block := Block.new()
	block.size = Vector2(800, 600)
	var main := Entry.new()
	main.display_name = "Main"
	main.kind = "main_text"
	main.offset = 0.3
	main.fade_enabled = true
	main.fade_in = false
	main.fade_duration = 0.0 if zero_duration else 1.0
	main.fade_type = style
	main.window_fade_enabled = true
	main.window_fade_duration = 0.0 if zero_duration else 0.7
	main.window_fade_type = style
	main.slide_enabled = true
	main.slide_type = style
	main.slide_duration = 0.0 if zero_duration else 1.2
	main.slide_from_x = -100.0
	main.slide_from_y = 200.0
	main.slide_from_scale = 0.4
	main.slide_from_rotation = -35.0
	main.obj_pos_x = 80.0
	main.obj_pos_y = -70.0
	main.obj_scale = 1.3
	main.obj_rotation = 55.0
	main.quake_enabled = true
	main.q_duration_x = 0.64
	main.q_duration_y = 0.91
	main.q_frequency_x = 2.0
	main.q_frequency_y = 3.0
	main.q_gain_x = 30.0
	main.q_gain_y = 11.0
	main.q_decay_enabled = jitter or style % 2 == 0
	main.q_jitter = jitter
	main.window_position = Vector2(100, 300)
	main.window_size = Vector2(400, 200)
	var image := main.duplicate() as Entry
	image.display_name = "Image"
	image.kind = "image"
	image.fade_in = true
	var immediate := Entry.new()
	immediate.display_name = "Immediate"
	block.objects.assign([main, image, null, immediate])
	var hide := Command.new()
	hide.action = Command.Action.HIDE
	var fade := Command.new()
	fade.action = Command.Action.FADE_IN
	fade.sync_text_window_appearance = true
	fade.fade_duration = 0.5
	var overwrite := Command.new()
	overwrite.action = Command.Action.FADE_OUT
	overwrite.sync_text_window_appearance = true
	overwrite.fade_duration = 0.3
	block.ui_controls.assign([fade, hide, overwrite])
	var texture := ImageTexture.create_from_image(Image.create(2, 2, false, Image.FORMAT_RGBA8))
	block.bg_image = texture
	block.bg_duration = 0.9
	host.add_child(block)
	block.set_process(false)
	for i in 3: await process_frame
	events = []
	block.object_started.connect(func(index: int, at: float): events.append([index, at]))
	seed(123456)
	block.play()
	var result: Array = []
	for delta in steps:
		block.advance(delta)
		result.append([block.elapsed, block.get_playback_duration(), events.duplicate(true),
			record_object(block.get_object(0)), record_object(block.get_object(1)),
			block.get_node("Bg").progress, host.ui.seek_bar.visible, host.ui.seek_bar.modulate.a])
	host.free()
	await process_frame
	return result

func compare(actual: Variant, expected: Variant, location: String) -> void:
	if actual is Array and expected is Array:
		if actual.size() != expected.size():
			failures += 1
			push_error(location + ": array size differs")
			return
		for i in actual.size(): compare(actual[i], expected[i], location + "/%d" % i)
	elif (actual is float or actual is int) and (expected is float or expected is int):
		if absf(float(actual) - float(expected)) > 0.0001:
			failures += 1
			push_error("%s: %s != %s" % [location, actual, expected])
	elif actual != expected:
		failures += 1
		push_error("%s: %s != %s" % [location, actual, expected])

func run() -> void:
	var states: Array = []
	for style in 4:
		states.append(await capture(style, false, [0.0, 0.29, 0.01, 0.125, 0.25, 0.325, 0.5, 10.0]))
		states.append(await capture(style, false, [0.0, 0.675, 10.0]))
	states.append(await capture(0, true, [0.0, 0.3, 0.0, 0.125, 0.25, 0.325, 0.5, 10.0]))
	states.append(await capture(3, false, [0.0, 0.3, 0.0, 1.0], true))
	states.append(await capture(0, false, [0.3, 1.2, 0.0, 0.01]))
	if "--record" in OS.get_cmdline_user_args():
		if FileAccess.file_exists("res://Core/Block/BlockPlayback.gd"):
			push_error("Record golden states only in the pre-Core baseline checkout")
			quit(1)
			return
		var file := FileAccess.open(FIXTURE, FileAccess.WRITE)
		file.store_string(JSON.stringify(states, "\t") + "\n")
		print("Recorded legacy Block states")
	else:
		compare(states, JSON.parse_string(FileAccess.get_file_as_string(FIXTURE)), "Block")
		print("Block compatibility checks: ", "PASS" if failures == 0 else "FAIL (%d)" % failures)
	quit(0 if failures == 0 else 1)
