@tool
extends RefCounted

const Functions = preload("res://Core/Interaction/Functions.gd")
var functions := Functions.new()
var variables := {}
var variable_types := {}
var system_variables := {}
# The arguments of a called Segment.
var locals := {}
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
# A Block which waits for a click holds its clock just before the end, where the
# next Block and its sounds would begin. In a Segment which is read by clicks
# that is its last Block. All others go by time.
const Reading = preload("res://Core/Text/Reading.gd")
const HOLD_GAP := 1e-7
var reading := Reading.new()
var _leaving := false
# The current Block stays at its end until a click.
var _holding := false
# From when on nothing but sounds goes on in a Block which holds.
var _settled := 0.0
# A click on the way: the Segment goes to its end at once.
var _hurrying := false
# A click which was meant for the previous text must not skip a video.
const SKIP_DELAY := 0.5
const Formula = preload("res://Core/Interaction/Formula.gd")
# One condition for each video of the Block. All of them have to allow it.
var _skips: Array = []
var _skipping := false
var _pending: Dictionary = {}
# Story seconds per real second. A change takes effect at the next Block head,
# so one Block never mixes two speeds. Waits outside Blocks always use real time.
var next_rate := 1.0
var rate := 1.0
# Real minus story time of the Blocks so far. Stays 0 at the authored speed.
var _time_offset := 0.0
var total_elapsed: float:
	get: return elapsed + wait_elapsed + _time_offset

# A bookmark may start at a later Block. On Start has already run then.
func start(data: Dictionary, block := 0) -> bool:
	stop()
	last_error = Model.validate(data)
	if not last_error.is_empty(): return false
	block = clampi(block, 0, maxi(0, data.blocks.size() - 1))
	_data = data.duplicate(true)
	current_index = block - 1
	elapsed = _data.audio_plan.blocks[block].at if block > 0 and _data.has("audio_plan") else 0.0
	_block_elapsed = 0.0
	_remaining = 0.0
	playing = true
	wait_elapsed = 0.0
	_time_offset = 0.0
	rate = 1.0
	_phase = "start"
	reading.start([])
	_leaving = false
	_hurrying = false
	if block == 0: _begin_gate("on_start")
	return true

func _begin_gate(key: String) -> void:
	if _data.get(key, []).is_empty(): return
	functions.answers = answers
	functions.types = variable_types
	functions.system = system_variables
	functions.locals = locals
	functions.start(_data[key], _data.segment_id + "/" + key)
	_gate = key

func stop() -> void:
	_holding = false
	_skips = []
	_skipping = false
	_gate = ""
	functions.start([])
	functions.target = {}
	reading.start([])
	_leaving = false
	_hurrying = false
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
				"message", "reroute", "screen", "toast", "fade", "music_stop", "call":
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
		reading.start([])
		_leaving = false
		_skipping = false
		_skips = _data.blocks[current_index].objects.filter(func(item): return item.has("skip")).map(func(item): return Formula.new(item.skip))
		# A Block with a video keeps the authored speed.
		var block: Dictionary = _data.blocks[current_index]
		_holding = block.get("hold", false)
		# Videos are only left by their own Skip.
		if not _skips.is_empty(): _hurrying = false
		# The reader sets the speed of a text which waits.
		rate = 1.0 if block.get("fixed_speed", false) or block.get("read", false) else next_rate
		_pending = {"kind": "start_block", "token": _token, "index": current_index,
			"previous_index": previous, "block_id": _data.blocks[current_index].block_id}
	else:
		var until_end := maxf(0.0, _block_duration - _block_elapsed)
		if _hurrying:
			_pending = {"kind": "advance_block", "token": _token, "index": current_index,
				"delta": maxf(0.0, until_end - HOLD_GAP) if _holding else until_end, "reaches_end": not _holding, "skipped": true, "hurried": true}
			return _pending.duplicate()
		if _leaving or _holding:
			var step := until_end if _leaving else minf(_remaining * rate, maxf(0.0, until_end - HOLD_GAP))
			_pending = {"kind": "advance_block", "token": _token, "index": current_index, "delta": step,
				"reaches_end": _leaving, "skipped": _leaving, "held": 0.0 if _leaving else maxf(0.0, _remaining - step / rate)}
			# Sounds which began with the video end with it.
			if _skipping: _pending.cut_from = elapsed - _block_elapsed
			return _pending.duplicate()
		var available := _remaining * rate
		var reaches_end := available + 0.000000001 >= until_end
		_pending = {"kind": "advance_block", "token": _token, "index": current_index,
			"delta": until_end if reaches_end else available, "reaches_end": reaches_end}
	return _pending.duplicate()

# A called Segment uses the time of the Function which has called it.
func take_time() -> float:
	var rest := _remaining
	_remaining = 0.0
	return rest

func return_time(rest: float) -> void:
	_remaining = rest

func spend(seconds: float) -> void:
	wait_elapsed += seconds

# A click of the reader. False when it changes nothing. On the way it leads to the
# end of the Segment, where the next one leaves.
func click() -> bool:
	if not playing or _leaving or _hurrying or not _gate.is_empty() or current_index < 0: return false
	if waiting_for_click():
		_leaving = true
		return true
	if not reads_by_click(): return false
	# A video is never passed over by a click which was meant for a text.
	if not _skips.is_empty(): return reading.finish()
	if _holding and _at_hold() and reading.complete(): return false
	_hurrying = true
	return true

# Whether the current Segment is read by clicks.
func reads_by_click() -> bool:
	return playing and _gate.is_empty() and _data.get("click", false)

# Texts which wait for a click come first: that click leaves the Block anyway.
func can_skip() -> bool:
	return playing and not _leaving and _gate.is_empty() and current_index >= 0 and not reading.active() \
		and _block_elapsed + 1e-9 >= SKIP_DELAY and not _skips.is_empty() \
		and _skips.all(func(condition): return condition.matches(variables if locals.is_empty() else variables.merged(locals, true)))

# Leaves the Block at the next frame, as if it had been watched to its end.
func skip() -> bool:
	if not can_skip(): return false
	_leaving = true
	_skipping = true
	return true

# Sounds may still go on. Next to a video, or in a hurry, the texts decide.
func waiting_for_click() -> bool:
	if not playing or not _holding or _leaving or _hurrying or not _gate.is_empty() or _phase != "idle": return false
	if not reading.complete(): return false
	return _at_hold() or reading.active() and (reading.hurried or not _skips.is_empty())

func _at_hold() -> bool:
	return _block_elapsed + 2.0 * HOLD_GAP >= minf(_settled, _block_duration)

# texts are given for the Block with which a Segment waits; see Reading. settled:
# when its effects are over, if that is before its sounds are.
func acknowledge(token: int, duration: float = 0.0, texts: Array = [], settled := INF) -> bool:
	if _pending.is_empty() or _pending.token != token: return false
	if _pending.kind in ["message", "reroute", "screen", "toast", "fade", "music_stop", "call"]:
		_phase = "start"
	elif _pending.kind == "start_block":
		if not is_finite(duration) or duration < 0.0: return false
		# Duration comes from the started Block Core, after the adapter resolves
		# the inherited background and availability of UI. No assets enter here.
		_block_duration = duration
		if _data.has("audio_plan"):
			var bar: Dictionary = _data.audio_plan.blocks[current_index]
			_block_duration = bar.end - bar.at
		_settled = settled
		reading.start(texts)
		reading.advance(0.0, 0.0)
		_phase = "step"
	elif _pending.get("hurried", false):
		# The time in between is not spent.
		_block_elapsed += _pending.delta
		elapsed += _pending.delta
		_time_offset -= _pending.delta
		if _holding:
			_hurrying = false
			reading.advance(_block_elapsed, 0.0)
			reading.finish()
			_phase = "step"
		else: _phase = "start"
	elif _pending.get("skipped", false):
		# The rest of the Block takes no time.
		_block_elapsed += _pending.delta
		elapsed += _pending.delta
		_time_offset -= _pending.delta
		reading.start([])
		_leaving = false
		_holding = false
		_skipping = false
		_phase = "start"
	elif _pending.has("held"):
		_block_elapsed += _pending.delta
		elapsed += _pending.delta
		wait_elapsed += _pending.held
		_time_offset += _pending.delta / rate - _pending.delta
		reading.advance(_block_elapsed, _pending.delta + _pending.held)
		_remaining = 0.0
		_phase = "idle"
	else:
		var step: float = _pending.delta
		_block_elapsed += step
		elapsed += step
		_time_offset += step / rate - step
		_remaining = maxf(0.0, _remaining - step / rate)
		_phase = "start" if _pending.reaches_end else "idle"
	_pending.clear()
	return true
