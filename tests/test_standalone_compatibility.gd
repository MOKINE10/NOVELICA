extends SceneTree
const Inside = preload("res://tests/helpers/Inside.gd")

const Obj = preload("res://Runtime/Godot/Obj/NodeObj.gd")
const TextObj = preload("res://Runtime/Godot/Block/MainTextObj.gd")
const Display = preload("res://Runtime/Godot/Display/MainTextDisplay.gd")
const Entry = preload("res://Runtime/Godot/Block/BlockEntry.gd")
const FIXTURE := "res://tests/fixtures/standalone_effects_4_6_1.json"
var failures := 0

func _initialize() -> void:
	call_deferred("run")

func sample(obj: Control) -> Array:
	var output: Control = obj.get_node("Output")
	var content = obj.get_node("VP/DrawRoot").get_child(0)
	var moved: Control = content.text_root if content is Display else output
	return [obj.obj_pos_x, obj.obj_pos_y, obj.obj_scale, obj.obj_rotation, Inside.sliding(obj), Inside.quaking(obj),
		Inside.quake_offset(obj).x, Inside.quake_offset(obj).y, moved.position.x, moved.position.y, moved.modulate.a, output.modulate.a]

func capture(style: int, main: bool, mode: String) -> Array:
	var obj: Control = TextObj.new() if main else Obj.new()
	obj.size = Vector2(640, 360)
	root.add_child(obj)
	obj.set_process(false)
	if main:
		var entry := Entry.new()
		entry.kind = "main_text"
		entry.window_position = Vector2(20, 70)
		entry.window_size = Vector2(400, 180)
		entry.window_fade_enabled = true
		entry.window_fade_in = false
		entry.window_fade_type = style
		entry.window_fade_duration = 0.75
		var display := Display.new()
		display.configure(entry)
		obj.replace_content(display, obj.size, true)
		obj.configure_window_fade(entry)
	else:
		obj.replace_content(Control.new(), Vector2(123, 79))
	obj.fade_type = style
	obj.fade_duration = 0.5
	obj.fade_in = true
	obj.obj_pos_x = 100
	obj.obj_pos_y = -35
	obj.obj_scale = 1.25
	obj.obj_rotation = 40
	obj.slide_from_x = -60
	obj.slide_from_y = 10
	obj.slide_from_scale = 0.25
	obj.slide_from_rotation = -20
	obj.slide_duration = 1.0
	obj.slide_type = style
	obj.q_duration_x = 0.25
	obj.q_duration_y = 0.64
	obj.q_frequency_x = 3.0
	obj.q_frequency_y = 2.0
	obj.q_gain_x = 5.0
	obj.q_gain_y = 9.0
	obj.q_decay_enabled = style % 2 == 0
	if mode == "zero":
		obj.fade_duration = 0.0
		obj.slide_duration = 0.0
		obj.q_duration_x = 0.0
		obj.q_duration_y = 0.0
	var result: Array = []
	obj.begin_effects(true, true, true)
	result.append(sample(obj))
	for delta in [0.0, 0.125, 0.25]:
		obj.advance_effects(delta)
		result.append(sample(obj))
	if mode == "restart":
		obj.fade_in = false
		obj.fade_duration = 0.25
		obj.begin_effects(true, false, false)
		result.append(sample(obj))
		obj.advance_effects(0.125)
		result.append(sample(obj))
		obj.begin_effects(false, true, true)
	elif mode == "stop":
		obj.stop_effects()
	elif mode == "edit":
		obj.slide_from_x = -400
		obj.slide_duration = 3.0
		obj.fade_in = false
		obj.q_gain_y = 13.0
	result.append(sample(obj))
	for delta in [0.125, 0.25, 0.25, 0.125, 2.0]:
		obj.advance_effects(delta)
		result.append(sample(obj))
	obj.free()
	return result

func compare(value: Variant, expected: Variant, path: String) -> void:
	if value is Array and expected is Array and value.size() == expected.size():
		for i in value.size(): compare(value[i], expected[i], path + "/%d" % i)
	elif value is float or value is int:
		if absf(value - expected) > 0.0001:
			failures += 1
			push_error("%s: %.8f != %.8f" % [path, value, expected])
	elif value != expected:
		failures += 1
		push_error("%s: %s != %s" % [path, value, expected])

func run() -> void:
	var cases := {}
	for main in [false, true]:
		for style in 4:
			cases["%s/%d" % [main, style]] = capture(style, main, "normal")
		for mode in ["restart", "stop", "zero", "edit"]:
			cases["%s/%s" % [main, mode]] = capture(1, main, mode)
	if "--record" in OS.get_cmdline_user_args():
		if FileAccess.file_exists("res://Core/Effects/StandaloneEffects.gd"):
			push_error("Record only in the pre-extraction copy")
			quit(1)
			return
		FileAccess.open(FIXTURE, FileAccess.WRITE).store_string(JSON.stringify(cases) + "\n")
		print("Recorded standalone cases: ", cases.size())
	else:
		var expected: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(FIXTURE))
		for key in cases: compare(cases[key], expected[key], key)
		print("Standalone compatibility checks: %s (%d failures)" % ["PASS" if failures == 0 else "FAIL", failures])
	quit(0 if failures == 0 else 1)
