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
var _sealed := false
var _waiting := false
var jump_target := {}
var _gaps := {}
var _exit_checked := false
var _fade_duration := 0.0
var _fade_elapsed := 0.0
var _destination := {}

func fading_out() -> bool:
	return _fade_elapsed < _fade_duration

func begin_exit(duration: float, destination := {}) -> void:
	_exit_checked = true
	_destination = destination
	_fade_duration = duration
	_fade_elapsed = 0.0

func update_path(segments: Array, sealed: bool, gaps := {}) -> void:
	_gaps = gaps.duplicate()
	_data.segments = segments.duplicate(true)
	_sealed = sealed

func waiting_for_route() -> bool:
	return _waiting

func wait_for_route() -> void:
	_waiting = true
	_phase = "idle"
	_remaining = 0.0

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
	_waiting = false
	begin_exit(0.0)
	_exit_checked = false
	jump_target = {}
	_gaps = {}
	_sealed = false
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
	_phase = "start" if _waiting or fading_out() else "step"
	_waiting = false
	return true

func request_next(child_completed: bool) -> bool:
	if not playing or not child_completed or fading_out(): return false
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
		if fading_out():
			var consumed := minf(_remaining, _fade_duration - _fade_elapsed)
			elapsed += consumed
			_remaining -= consumed
			_fade_elapsed += consumed
			if _fade_elapsed + 1e-9 >= _fade_duration: _fade_elapsed = _fade_duration
			else: _phase = "idle"
			return {"kind": "advance_exit", "time": _fade_elapsed}
		if not _destination.is_empty():
			_phase = "idle"
			return {"kind": "jump", "destination": _destination}
		if not _first_start and not _exit_checked and (_data.has("groups") or not jump_target.is_empty()):
			var target := jump_target
			jump_target = {}
			return {"kind": "end_segment", "operation": target}
		if not _first_start and _gaps.has(current_index + 1):
			return {"kind": "open_group", "at": _gaps[current_index + 1]}
		var previous := current_index
		if current_index + 1 >= _data.segments.size():
			if _sealed: return {"kind": "open_group"}
			playing = false
			completed = true
			_phase = "idle"
			_remaining = 0.0
			return {"kind": "finished", "section_id": _data.section_id, "previous_index": previous}
		_exit_checked = false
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
