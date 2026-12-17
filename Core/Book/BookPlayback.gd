@tool
extends RefCounted

const Model = preload("res://Core/Book/BookModel.gd")
var playing := false
var completed := false
var current_index := -1
var elapsed := 0.0
var last_error := ""
var auto_advance := true
var generation := 0
var _data: Dictionary = {}
var _indices: Dictionary = {}
var _remaining := 0.0
var _phase := "idle"
var _token := 0
var _pending: Dictionary = {}
var _visited: Dictionary = {}
var _next_requested := false
var _seek_index := -1

func _capture(data: Dictionary) -> void:
	_data = data.duplicate(true)
	_indices.clear()
	for i in _data.sections.size(): _indices[_data.sections[i].section_id] = i
	auto_advance = _data.auto_advance
	elapsed = 0.0
	playing = true

func start(data: Dictionary) -> bool:
	stop()
	last_error = Model.validate(data)
	if not last_error.is_empty(): return false
	_capture(data)
	current_index = -1
	_phase = "start"
	return true

func start_seek(data: Dictionary, section_index: int, segment_index: int) -> bool:
	# Invalid seeks leave the current run intact.
	if section_index < 0 or section_index >= data.sections.size(): return false
	if segment_index < 0 or segment_index >= data.sections[section_index].segments.size(): return false
	var error := Model.validate(data)
	if not error.is_empty():
		last_error = error
		return false
	stop()
	var previous_elapsed := elapsed
	_capture(data)
	current_index = section_index
	# Match the public Book contract during child seek notifications: the
	# Book stays stopped with its previous clock until seeking is acknowledged.
	playing = false
	elapsed = previous_elapsed
	_seek_index = segment_index
	_phase = "seek"
	return true

func stop() -> void:
	generation += 1
	_token += 1
	_pending.clear()
	_visited.clear()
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
	_visited.clear()
	_phase = "step"
	return true

func request_next(child_completed: bool) -> bool:
	if not playing or not child_completed: return false
	if not _pending.is_empty() or _phase != "idle":
		# Also defer Next from section_started: a zero-time route must stay in
		# this drain's cycle detector rather than recursively starting new drains.
		_next_requested = true
		return false
	generation += 1
	_visited.clear()
	_next_requested = false
	_remaining = 0.0
	_phase = "start"
	return true

func next_command() -> Dictionary:
	if (not playing and _phase != "seek") or not _pending.is_empty() or _phase == "idle": return {}
	_token += 1
	if _phase == "cancel":
		stop()
		return {"kind": "stopped"}
	if _phase == "seek":
		_pending = {"kind": "seek_segment", "token": _token, "index": current_index,
			"segment_index": _seek_index, "ui_commands": Model.seek_commands(_data.sections[current_index], _seek_index)}
	elif _phase == "start":
		var previous := current_index
		var target: String = _data.sections[previous].next_section_id if previous >= 0 else _data.first_section_id
		if target.is_empty() or _data.sections.is_empty():
			playing = false
			completed = true
			_phase = "idle"
			_remaining = 0.0
			return {"kind": "finished", "book_id": _data.book_id, "previous_index": previous}
		current_index = _indices.get(target, -1)
		if current_index < 0:
			fail("Missing Section: " + target)
			return {"kind": "failed", "message": last_error}
		_pending = {"kind": "start_section", "token": _token, "index": current_index,
			"previous_index": previous, "section_id": target}
	else:
		if _visited.has(current_index) and _visited[current_index] == _remaining:
			fail("Section cycle without elapsed time.")
			return {"kind": "failed", "message": last_error}
		_visited[current_index] = _remaining
		_pending = {"kind": "advance_section", "token": _token, "index": current_index, "delta": _remaining}
	return _pending.duplicate(true)

func acknowledge_start(token: int) -> bool:
	if not _matches(token, "start_section"): return false
	_pending.clear()
	_phase = "step"
	return true

func acknowledge_seek(token: int, success: bool, error := "") -> bool:
	if not _matches(token, "seek_segment"): return false
	_pending.clear()
	elapsed = 0.0
	if not success:
		fail(error)
	else:
		playing = true
		# Seeking starts only the selected Section. Book does not advance its
		# route until the next frame, even if the Section finishes at time zero.
		_phase = "start" if _next_requested else "idle"
		_next_requested = false
	return true

func acknowledge_advance(token: int, consumed: float, child_playing: bool, child_completed: bool) -> bool:
	if not _matches(token, "advance_section") or not is_finite(consumed) or consumed < 0.0: return false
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
