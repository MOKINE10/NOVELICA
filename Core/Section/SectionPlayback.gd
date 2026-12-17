@tool
extends RefCounted

const Model = preload("res://Core/Section/SectionModel.gd")
var playing := false
var completed := false
var current_index := -1
var elapsed := 0.0
var last_error := ""
var auto_advance := true
var generation := 0
var _data: Dictionary = {}
var _remaining := 0.0
var _phase := "idle"
var _token := 0
var _pending: Dictionary = {}
var _first_start := false
var _background_source: Dictionary = {}
var _next_requested := false

func start(data: Dictionary, index: int = 0) -> bool:
	stop()
	last_error = Model.validate(data)
	if not last_error.is_empty(): return false
	if index < 0 or (index >= data.segments.size() and not (index == 0 and data.segments.is_empty())):
		last_error = "Segment index is out of range."
		return false
	_data = data.duplicate(true)
	auto_advance = _data.auto_advance
	current_index = index - 1
	elapsed = 0.0
	_remaining = 0.0
	_first_start = true
	_background_source = Model.background_before(_data, index)
	playing = true
	_phase = "start"
	return true

func stop() -> void:
	generation += 1
	_token += 1
	_pending.clear()
	_next_requested = false
	playing = false
	completed = false
	_phase = "idle"
	_remaining = 0.0

func fail(message: String) -> void:
	stop()
	last_error = message

func select_preview(index: int, count: int, reset_elapsed := true) -> void:
	stop()
	current_index = index if index >= 0 and index < count else -1
	if reset_elapsed: elapsed = 0.0

func begin_frame(delta: float) -> bool:
	if not playing or delta < 0.0 or not is_finite(delta): return false
	if _phase != "idle" or not _pending.is_empty(): return false
	_remaining = delta
	_phase = "step"
	return true

func request_next(child_completed: bool) -> bool:
	if not playing or not child_completed: return false
	if not _pending.is_empty():
		# A child's completion signal may request Next before its current command
		# is acknowledged. Consume that command first, then honor one Next.
		_next_requested = true
		return false
	generation += 1
	_next_requested = false
	_remaining = 0.0
	_phase = "start"
	return true

func next_command() -> Dictionary:
	if not playing or not _pending.is_empty() or _phase == "idle": return {}
	_token += 1
	if _phase == "cancel":
		stop()
		return {"kind": "stopped"}
	if _phase == "start":
		var previous := current_index
		if current_index + 1 >= _data.segments.size():
			playing = false
			completed = true
			_phase = "idle"
			_remaining = 0.0
			return {"kind": "finished", "section_id": _data.section_id, "previous_index": previous}
		current_index += 1
		_pending = {"kind": "start_segment", "token": _token, "index": current_index,
			"previous_index": previous, "segment_id": _data.segments[current_index].segment_id,
			"inherit_previous": not _first_start, "background_source": _background_source.duplicate()}
		_first_start = false
	else:
		_pending = {"kind": "advance_segment", "token": _token, "index": current_index, "delta": _remaining}
	return _pending.duplicate(true)

func acknowledge_start(token: int) -> bool:
	if not _matches(token, "start_segment"): return false
	_pending.clear()
	_phase = "step"
	return true

func acknowledge_advance(token: int, consumed: float, child_playing: bool, child_completed: bool) -> bool:
	if not _matches(token, "advance_segment") or not is_finite(consumed) or consumed < 0.0: return false
	elapsed += consumed
	_remaining = maxf(0.0, _remaining - consumed)
	_pending.clear()
	if child_playing:
		_phase = "idle"
	elif not child_completed:
		_phase = "cancel"
	elif _next_requested:
		_remaining = 0.0
		_phase = "start"
	else:
		_phase = "start" if auto_advance else "idle"
	_next_requested = false
	return true

func _matches(token: int, kind: String) -> bool:
	return not _pending.is_empty() and _pending.token == token and _pending.kind == kind
