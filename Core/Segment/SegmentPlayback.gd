@tool
extends RefCounted

const Functions = preload("res://Core/Interaction/Functions.gd")
var functions := Functions.new()
var variables := {}
var answers := {}
var wait_elapsed := 0.0
var _gate := ""
const Model = preload("res://Core/Segment/SegmentModel.gd")
var playing := false
var completed := false
var current_index := -1
var elapsed := 0.0
var last_error := ""
var generation := 0
var _data: Dictionary = {}
var _block_elapsed := 0.0
var _block_duration := 0.0
var _remaining := 0.0
var _phase := "idle"
var _token := 0
var _pending: Dictionary = {}

func start(data: Dictionary) -> bool:
	stop()
	last_error = Model.validate(data)
	if not last_error.is_empty(): return false
	_data = data.duplicate(true)
	current_index = -1
	elapsed = 0.0
	_block_elapsed = 0.0
	_remaining = 0.0
	playing = true
	wait_elapsed = 0.0
	_phase = "start"
	_begin_gate("on_start")
	return true

func _begin_gate(key: String) -> void:
	if _data.get(key, []).is_empty(): return
	functions.answers = answers
	functions.start(_data[key], _data.segment_id + "/" + key)
	_gate = key

func stop() -> void:
	_gate = ""
	functions.start([])
	functions.target = {}
	generation += 1
	_token += 1
	_pending.clear()
	playing = false
	completed = false
	_phase = "idle"
	_remaining = 0.0

func preview(index: int, block_count: int) -> void:
	stop()
	elapsed = 0.0
	current_index = index if index >= 0 and index < block_count else -1
	_block_elapsed = 0.0

func begin_frame(delta: float) -> bool:
	if not playing or not is_finite(delta) or delta < 0.0: return false
	# Do not overwrite an in-flight frame from a signal handler. Stop/restart is
	# supported and invalidates the old command through its token/generation.
	if _phase != "idle" or not _pending.is_empty(): return false
	_remaining = delta
	_phase = "step" if _gate.is_empty() else "start"
	return true

# Commands are delivered one at a time. The adapter applies them and acknowledges
# only if no callback stopped/restarted playback. This preserves event ordering
# and avoids precomputing transitions past a reentrant stop.
func next_command() -> Dictionary:
	if not playing or not _pending.is_empty() or _phase == "idle": return {}
	_token += 1
	if _phase == "start":
		var at_end: bool = current_index + 1 >= _data.blocks.size()
		if at_end and _gate.is_empty(): _begin_gate("on_end")
		while not _gate.is_empty():
			var event := functions.step(_remaining, variables)
			wait_elapsed += functions.consumed
			_remaining = maxf(0.0, _remaining - functions.consumed)
			match event.get("kind", ""):
				"wait":
					_phase = "idle"
					return {}
				"message", "reroute":
					event.token = _token
					_pending = event
					return event.duplicate(true)
				"failed":
					last_error = event.message
					stop()
					return event
			if _gate == "on_start" and at_end:
				_gate = ""
				_begin_gate("on_end")
			else:
				_gate = ""
		var previous := current_index
		if current_index + 1 >= _data.blocks.size():
			playing = false
			completed = true
			_phase = "idle"
			_remaining = 0.0
			return {"kind": "finished", "segment_id": _data.segment_id, "previous_index": previous}
		current_index += 1
		_block_elapsed = 0.0
		_pending = {"kind": "start_block", "token": _token, "index": current_index,
			"previous_index": previous, "block_id": _data.blocks[current_index].block_id}
	else:
		var until_end := maxf(0.0, _block_duration - _block_elapsed)
		var reaches_end := _remaining + 0.000000001 >= until_end
		_pending = {"kind": "advance_block", "token": _token, "index": current_index,
			"delta": until_end if reaches_end else _remaining, "reaches_end": reaches_end}
	return _pending.duplicate()

func acknowledge(token: int, duration: float = 0.0) -> bool:
	if _pending.is_empty() or _pending.token != token: return false
	if _pending.kind in ["message", "reroute"]:
		_phase = "start"
	elif _pending.kind == "start_block":
		if not is_finite(duration) or duration < 0.0: return false
		# Duration comes from the started Block Core, after the adapter resolves
		# the inherited background and availability of UI. No assets enter here.
		_block_duration = duration
		if _data.has("audio_plan"):
			var bar: Dictionary = _data.audio_plan.blocks[current_index]
			_block_duration = bar.end - bar.at
		_phase = "step"
	else:
		var step: float = _pending.delta
		_block_elapsed += step
		elapsed += step
		_remaining = maxf(0.0, _remaining - step)
		_phase = "start" if _pending.reaches_end else "idle"
	_pending.clear()
	return true
