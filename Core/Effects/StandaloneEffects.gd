@tool
extends RefCounted

const Effects = preload("res://Core/Effects/ObjectEffects.gd")

# Standalone triggers can arrive separately. Emit only the fields being driven,
# so restarting a fade cannot reset a slide, an edited transform or a flip.
var _fades := {}
var _slide := {}
var _slide_time := 0.0
var _quake_time := 0.0
var quaking := false

func active() -> bool:
	return not _fades.is_empty() or not _slide.is_empty() or quaking

func start_fade(fade_in: bool, duration: float, style: int, window := false) -> float:
	_fades["window_alpha" if window else "alpha"] = {
		"fade_in": fade_in, "duration": duration, "style": style, "time": 0.0}
	return Effects.alpha(0.0, duration, style, fade_in)

func start_slide(data: Dictionary) -> void:
	_slide = data.duplicate()
	_slide_time = 0.0

func start_quake(data: Dictionary) -> bool:
	_quake_time = 0.0
	quaking = Effects.quake_duration(data) > 0.0
	return quaking

# Fade and Slide capture their settings on trigger. Quake follows live settings
# for the duration of the effect, as in the original Inspector preview.
func advance(delta: float, quake: Dictionary) -> Dictionary:
	if not is_finite(delta) or delta < 0.0: return {}
	var state := {}
	for channel in _fades.keys():
		var fade: Dictionary = _fades[channel]
		fade.time += delta
		state[channel] = Effects.alpha(fade.time, fade.duration, fade.style, fade.fade_in)
		if fade.time > 0.0 and fade.time >= fade.duration: _fades.erase(channel)
	if not _slide.is_empty():
		_slide_time += delta
		Effects.apply_slide(state, _slide, _slide_time)
		if not state.sliding: _slide.clear()
	if quaking:
		_quake_time += delta
		var jitter: bool = quake.q_jitter and quake.q_decay_enabled
		Effects.apply_quake(state, quake, _quake_time,
			randf_range(-1.0, 1.0) if jitter else 0.0, randf_range(-1.0, 1.0) if jitter else 0.0)
		quaking = state.quaking
	return state
