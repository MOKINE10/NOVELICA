@tool
extends RefCounted

const Quake = preload("res://Core/Effects/QuakeMotion.gd")

static func progress(time: float, duration: float, style: int = 0) -> float:
	var t := clampf(time / duration, 0.0, 1.0) if duration > 0.0 else 1.0
	match style:
		0: return t
		1: return 1.0 - cos(t * PI / 2.0)
		2: return sin(t * PI / 2.0)
		_: return (1.0 - cos(t * PI)) / 2.0

# A zero-time update retains the initial opacity even for a zero duration.
static func alpha(time: float, duration: float, style: int, fade_in: bool) -> float:
	var value := progress(time, duration, style) if time > 0.0 else 0.0
	return value if fade_in else 1.0 - value

static func quake_duration(data: Dictionary) -> float:
	return maxf(Quake.end_time(data.q_duration_x, data.q_frequency_x, data.q_decay_enabled),
		Quake.end_time(data.q_duration_y, data.q_frequency_y, data.q_decay_enabled))

static func duration(data: Dictionary) -> float:
	var result: float = data.fade_duration if data.fade_enabled else 0.0
	if data.kind == "video": result = maxf(result, data.video_duration)
	if data.slide_enabled: result = maxf(result, data.slide_duration)
	if data.quake_enabled: result = maxf(result, quake_duration(data))
	if data.kind == "main_text" and data.window_fade_enabled:
		result = maxf(result, data.window_fade_duration)
	return result

# Inputs and outputs contain only scalar values. Jitter samples are supplied by
# the playback clock so evaluation itself does not consume random numbers.
static func evaluate(data: Dictionary, time: float, noise_x := 0.0, noise_y := 0.0) -> Dictionary:
	var state := {
		"obj_pos_x": data.obj_pos_x, "obj_pos_y": data.obj_pos_y,
		"obj_scale": data.obj_scale, "obj_rotation": data.obj_rotation,
		"flip_h": data.flip_h, "flip_v": data.flip_v,
		"alpha": 1.0, "window_alpha": 1.0,
		"quake_x": 0.0, "quake_y": 0.0,
		"sliding": false, "quaking": false
	}
	if data.kind == "video":
		state.video_position = clampf(time, 0.0, data.video_duration)
		state.video_finished = time + 1e-9 >= data.video_duration
	if data.fade_enabled:
		state.alpha = alpha(time, data.fade_duration, data.fade_type, data.fade_in)
	if data.kind == "main_text" and data.window_fade_enabled:
		state.window_alpha = alpha(time, data.window_fade_duration, data.window_fade_type, data.window_fade_in)
	if data.slide_enabled: apply_slide(state, data, time)
	if data.quake_enabled: apply_quake(state, data, time, noise_x, noise_y)
	return state

# Shared by the Block clock and independently triggered standalone effects.
static func apply_slide(state: Dictionary, data: Dictionary, time: float) -> void:
	# Preserve the destination at t=0 and the legacy completion flag at the endpoint.
	state["sliding"] = time <= data.slide_duration
	if time > 0.0:
		var t := progress(time, data.slide_duration, data.slide_type)
		state.obj_pos_x = lerpf(data.slide_from_x, data.obj_pos_x, t)
		state.obj_pos_y = lerpf(data.slide_from_y, data.obj_pos_y, t)
		state.obj_scale = lerpf(data.slide_from_scale, data.obj_scale, t)
		state.obj_rotation = lerpf(data.slide_from_rotation, data.obj_rotation, t)

static func apply_quake(state: Dictionary, data: Dictionary, time: float, noise_x: float, noise_y: float) -> void:
	state["quaking"] = time < quake_duration(data)
	if not state.quaking:
		state["quake_x"] = 0.0
		state["quake_y"] = 0.0
	else:
		if data.q_jitter and data.q_decay_enabled:
			state.quake_x = noise_x * data.q_gain_x * Quake.decay_at(time, data.q_duration_x) * data.q_jitter_amount
			state.quake_y = noise_y * data.q_gain_y * Quake.decay_at(time, data.q_duration_y) * data.q_jitter_amount
		else:
			state.quake_x = Quake.sine_offset(time, data.q_duration_x, data.q_frequency_x, data.q_gain_x, data.q_decay_enabled)
			state.quake_y = Quake.sine_offset(time, data.q_duration_y, data.q_frequency_y, data.q_gain_y, data.q_decay_enabled)
