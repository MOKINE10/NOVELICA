@tool
extends RefCounted

# The texts of the Block at which a Segment waits for its click. They are typed
# at the speed of the player, which the timeline does not know.
const Typing = preload("res://Core/Text/Typing.gd")

# {"start": seconds after the head of the Block, "plan": a schedule of Typing}
var _texts: Array = []
var _times: Array = []
# The reader hurries on: a text which has appeared is there as a whole at once.
var hurried := false

func start(texts: Array) -> void:
	_texts = texts
	_times = texts.map(func(_text): return -1.0)

func active() -> bool:
	return not _texts.is_empty()

func _limit(i: int) -> float:
	return Typing.duration(_texts[i].plan)

# elapsed is the time since the head of the Block, including this step.
func advance(elapsed: float, delta: float) -> void:
	for i in _texts.size():
		if elapsed + Typing.EPSILON < _texts[i].start: continue
		if hurried: _times[i] = _limit(i)
		else: _times[i] = minf(_limit(i), elapsed - _texts[i].start if _times[i] < 0.0 else _times[i] + delta)

# Every text is there as a whole.
func complete() -> bool:
	return range(_texts.size()).all(func(i): return _times[i] >= 0.0 and _times[i] + Typing.EPSILON >= _limit(i))

# Shows the rest of what has appeared. False when nothing changes.
func finish() -> bool:
	var changed := false
	for i in _texts.size():
		if _times[i] < 0.0 or _times[i] + Typing.EPSILON >= _limit(i): continue
		_times[i] = _limit(i)
		changed = true
	return changed

func shown(i: int) -> int:
	return Typing.shown(_texts[i].plan, _times[i]) if _times[i] >= 0.0 else 0

func count() -> int:
	return _texts.size()

# The same texts in another language. What has been typed so far stays typed.
func replace(texts: Array) -> void:
	_texts = texts
	for i in _texts.size():
		if _times[i] >= 0.0: _times[i] = _limit(i)
