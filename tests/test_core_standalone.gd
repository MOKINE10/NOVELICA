extends SceneTree

const Effects = preload("res://Core/Effects/ObjectEffects.gd")
const Standalone = preload("res://Core/Effects/StandaloneEffects.gd")
var failures := 0

func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)

func _initialize() -> void:
	var data := {"kind": "main_text", "obj_pos_x": 100.0, "obj_pos_y": -10.0, "obj_scale": 1.25,
		"obj_rotation": 45.0, "flip_h": false, "flip_v": false,
		"slide_enabled": true, "slide_duration": 1.0, "slide_from_x": 0.0, "slide_from_y": 5.0,
		"slide_from_scale": 0.5, "slide_from_rotation": -45.0,
		"fade_enabled": true, "fade_in": true, "fade_duration": 0.75,
		"window_fade_enabled": true, "window_fade_in": false, "window_fade_duration": 1.25,
		"quake_enabled": true, "q_decay_enabled": false, "q_jitter": false,
		"q_duration_x": 0.64, "q_duration_y": 0.61, "q_frequency_x": 2.0, "q_frequency_y": 2.0,
		"q_gain_x": 10.0, "q_gain_y": 5.0}
	for style in 4:
		data["slide_type"] = style
		data["fade_type"] = style
		data["window_fade_type"] = style
		var clock := Standalone.new()
		clock.start_slide(data)
		clock.start_quake(data)
		var state := Effects.evaluate(data, 0.0)
		state.alpha = clock.start_fade(true, 0.75, style)
		state.window_alpha = clock.start_fade(false, 1.25, style, true)
		var time := 0.0
		for delta in [0.0, 0.125, 0.375, 0.125, 0.125, 0.25, 0.25, 2.0]:
			time += delta
			state.merge(clock.advance(delta, data), true)
			check(state == Effects.evaluate(data, time), "Block and standalone at %s seconds, style %d" % [time, style])
		check(not clock.active() and clock.advance(0.5, {}).is_empty(), "Completed channels release control")
	var clock := Standalone.new()
	data.slide_type = 0
	clock.start_slide(data)
	data.obj_pos_x = 200.0
	clock.start_fade(true, 0.5, 0)
	for delta in [-1.0, NAN, INF]:
		check(clock.advance(delta, {}).is_empty(), "Invalid delta must be ignored")
	var step := clock.advance(0.25, {})
	check(step.obj_pos_x == 25.0 and step.alpha == 0.5 and not step.has("quake_x"), "Snapshot slide destination and leave quake alone")
	clock.start_fade(false, 1.0, 0)
	step = clock.advance(0.25, {})
	check(step.obj_pos_x == 50.0 and step.alpha == 0.75, "Restarting fade does not rewind slide")
	clock.start_quake(data)
	data.q_gain_x = 18.0
	step = clock.advance(0.125, data)
	check(step.quake_x == 18.0 and step.obj_pos_x == 62.5, "Quake uses live gain and a separate clock")
	clock.start_quake(data)
	step = clock.advance(0.125, data)
	check(step.quake_x == 18.0 and step.obj_pos_x == 75.0, "Quake retriggers without drift")
	step = clock.advance(100.0, data)
	check(step.alpha == 0.0 and step.obj_pos_x == 100.0 and step.quake_x == 0.0 and not clock.active(), "Large delta settles every channel")
	data.q_decay_enabled = true
	data.q_jitter = true
	data["q_jitter_amount"] = 0.5
	clock.start_quake(data)
	step = clock.advance(0.1, data)
	check(absf(step.quake_x) <= 9.0 and absf(step.quake_y) <= 2.5, "Jitter respects gain bounds")
	step = clock.advance(1.0, data)
	check(step.quake_x == 0.0 and step.quake_y == 0.0 and not clock.active(), "Jitter ends at the origin")
	print("Core standalone checks: %s (%d failures)" % ["PASS" if failures == 0 else "FAIL", failures])
	quit(0 if failures == 0 else 1)
