@tool
extends RefCounted

# Reading one Block by clicks: a click completes what is being typed, the next
# one goes on to the following part, and after the last part to the next Block.
const Typing = preload("res://Core/Text/Typing.gd")
enum { NOTHING, COMPLETED, CONTINUED, LEFT }

# {"start": seconds after the head of the Block, "plan": a schedule of Typing}
var _texts: Array = []
var _times: Array = []
var _part := 0
# The reader hurries on: a text which has appeared is there as a whole at once.
var hurried := false

func start(texts: Array) -> void:
	_texts = texts
	_part = 0
	_times = texts.map(func(_text): return -1.0)

func active() -> bool:
	return not _texts.is_empty()

func _limit(i: int) -> float:
	var plan: Dictionary = _texts[i].plan
	return Typing.stop_time(plan, mini(_part, plan.stops.size() - 1))

# elapsed is the time since the head of the Block, including this step.
func advance(elapsed: float, delta: float) -> void:
	for i in _texts.size():
		if elapsed + Typing.EPSILON < _texts[i].start: continue
		if hurried: _times[i] = _limit(i)
		else: _times[i] = minf(_limit(i), elapsed - _texts[i].start if _times[i] < 0.0 else _times[i] + delta)

func _started() -> bool:
	return _times.all(func(time): return time >= 0.0)

# Everything of this part is there.
func waiting() -> bool:
	return active() and _started() and range(_texts.size()).all(func(i): return _times[i] + Typing.EPSILON >= _limit(i))

func last_part() -> bool:
	return _texts.all(func(text): return _part >= text.plan.stops.size() - 1)

func click() -> int:
	if not active(): return NOTHING
	if waiting():
		if last_part(): return LEFT
		_part += 1
		return CONTINUED
	var changed := false
	for i in _texts.size():
		if _times[i] < 0.0 or _times[i] + Typing.EPSILON >= _limit(i): continue
		_times[i] = _limit(i)
		changed = true
	# A text which has not appeared yet is never skipped.
	return COMPLETED if changed else NOTHING

func shown(i: int) -> int:
	if _times[i] < 0.0: return 0
	var plan: Dictionary = _texts[i].plan
	return mini(Typing.shown(plan, _times[i]), plan.stops[mini(_part, plan.stops.size() - 1)])

func count() -> int:
	return _texts.size()

# The same texts in another language. What has been typed so far stays typed.
func replace(texts: Array) -> void:
	_texts = texts
	for i in _texts.size():
		if _times[i] >= 0.0: _times[i] = _limit(i)
