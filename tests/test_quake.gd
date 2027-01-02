extends SceneTree
const Inside = preload("res://tests/helpers/Inside.gd")

const Motion = preload("res://Core/Effects/QuakeMotion.gd")
const Entry = preload("res://Runtime/Godot/Block/BlockEntry.gd")
const Block = preload("res://Runtime/Godot/Block/Block.gd")
const Obj = preload("res://Runtime/Godot/Obj/NodeObj.tscn")
var failures := 0

func check(value: bool, message: String) -> void:
	if not value:
		failures += 1
		push_error(message)

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	check(is_equal_approx(Motion.end_time(0.61, 2.0, false), 0.5), "Nearest zero crossing must round down")
	check(is_equal_approx(Motion.end_time(0.64, 2.0, false), 0.75), "Nearest zero crossing must round up")
	check(is_equal_approx(Motion.end_time(0.625, 2.0, false), 0.75), "Halfway durations must round upward")
	check(Motion.end_time(0.1, 2.0, false) == 0.0, "Short durations may round to the initial zero crossing")
	check(Motion.end_time(0.0, 2.0, false) == 0.0 and Motion.sine_offset(0.2, 1.0, 0.0, 10.0, false) == 0.0, "Zero duration/frequency must be safe")
	check(is_equal_approx(Motion.sine_offset(0.125, 1.0, 2.0, 10.0, false), 10.0), "Undamped first peak must reach Gain")
	check(is_equal_approx(Motion.sine_offset(0.625, 1.0, 2.0, 10.0, false), 10.0), "Undamped later peaks must retain full Gain")
	check(absf(Motion.sine_offset(0.749999, 0.64, 2.0, 10.0, false)) < 0.001, "Undamped offset must approach zero continuously at the rounded endpoint")
	check(Motion.sine_offset(0.75, 0.64, 2.0, 10.0, false) == 0.0 and Motion.sine_offset(5.0, 0.64, 2.0, 10.0, false) == 0.0, "Rounded endpoint must remain exactly zero")
	check(is_equal_approx(Motion.end_time(0.64, 2.0, true), 0.64), "Damped duration must remain unchanged")
	check(absf(Motion.sine_offset(0.625, 1.0, 2.0, 10.0, true)) < absf(Motion.sine_offset(0.125, 1.0, 2.0, 10.0, true)), "Existing damped motion must still decay")
	var obj = Obj.instantiate()
	obj.block_managed = true
	root.add_child(obj)
	obj.q_jitter = true
	obj.q_decay_enabled = false
	check(not obj.q_jitter, "NodeObj must clear Jitter when decay is disabled")
	obj.q_jitter = true
	check(not obj.q_jitter, "NodeObj must reject Jitter in undamped mode")
	obj.q_frequency_x = 2.0
	obj.q_frequency_y = 2.0
	obj.q_duration_x = 0.61
	obj.q_duration_y = 0.64
	obj.q_gain_x = 10.0
	obj.q_gain_y = 10.0
	obj.obj_pos_x = 20.0
	obj.slide_from_x = -20.0
	obj.slide_duration = 1.0
	obj.begin_effects(false, true, true)
	obj._process(0.25)
	check(obj.obj_pos_x == 20.0 and Inside.quake_offset(obj) == Vector2.ZERO, "A managed object must wait for its manual clock")
	obj.advance_effects(0.625)
	check(Inside.quake_offset(obj).x == 0.0 and is_equal_approx(Inside.quake_offset(obj).y, 10.0), "Each axis must stop at its independently rounded time")
	check(obj.get_node("Output").position.is_equal_approx(Inside.quake_rest(obj) + Inside.quake_offset(obj)), "Undamped quake must compose with Slide")
	obj.advance_effects(0.125)
	check(not Inside.quaking(obj) and Inside.quake_offset(obj) == Vector2.ZERO, "Quake must finish at the last rounded axis endpoint")
	obj.advance_effects(1.0)
	check(obj.get_node("Output").position == Inside.quake_rest(obj) and obj.obj_pos_x == 20.0, "Slide must finish without quake drift")
	obj.stop_effects()
	obj._start_quake()
	obj.advance_effects(20.0)
	check(Inside.quake_offset(obj) == Vector2.ZERO and not Inside.quaking(obj), "Large frame steps must land on the zero endpoint")
	var entry := Entry.new()
	check(entry.q_decay_enabled, "Existing scenes must default to damped motion")
	entry.kind = "main_text"
	entry.quake_enabled = true
	entry.q_jitter = true
	entry.q_decay_enabled = false
	entry.q_frequency_x = 2.0
	entry.q_frequency_y = 2.0
	entry.q_duration_x = 0.61
	entry.q_duration_y = 0.64
	entry.q_gain_x = 10.0
	entry.q_gain_y = 10.0
	check(not entry.q_jitter and is_equal_approx(entry.animation_duration(), 0.75), "Block must share playback endpoint calculations and prohibit Jitter")
	for property in entry.get_property_list():
		if property.name in ["q_jitter", "q_jitter_amount"]:
			check(bool(property.usage & PROPERTY_USAGE_READ_ONLY), "Undamped Jitter controls must be read-only")
	var block := Block.new()
	block.size = Vector2(1920, 1080)
	block.objects.assign([entry])
	root.add_child(block)
	block.set_process(false)
	block.play()
	block.advance(0.625)
	var main = block.get_object(0)
	var display = main.get_node("VP/DrawRoot").get_child(0)
	check(not main.q_decay_enabled and is_equal_approx(Inside.quake_offset(main).y, 10.0), "Block playback must apply the undamped setting")
	check(display.window.position == entry.window_position and display.text_root.position.y != entry.window_position.y, "Only the Main Text body may quake")
	block.advance(0.125)
	check(Inside.quake_offset(main) == Vector2.ZERO and not Inside.quaking(main), "Main Text must stop at the timeline endpoint")
	var packed := PackedScene.new()
	check(packed.pack(block) == OK, "Quake settings must pack")
	var restored = packed.instantiate()
	check(not restored.objects[0].q_decay_enabled and is_equal_approx(restored.objects[0].animation_duration(), 0.75), "Undamped settings must survive serialization")
	restored.free()
	block.queue_free()
	obj.queue_free()
	await process_frame
	print("Quake checks: ", "PASS" if failures == 0 else "FAIL (%d)" % failures)
	quit(0 if failures == 0 else 1)
