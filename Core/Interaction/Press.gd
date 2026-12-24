@tool
extends RefCounted
# A button which is pressed once, held for a time, or pressed repeatedly.
enum Mode { PRESS, HOLD, REPEAT }

var mode := Mode.PRESS
var goal := 1.0
var submit_on_release := false
var held := false
var done := false
var _amount := 0.0

func start(kind: int, target: float, release := false) -> void:
	mode = kind as Mode
	goal = target
	submit_on_release = release
	held = false
	done = false
	_amount = 0.0

func press() -> void:
	if done or held: return
	held = true
	match mode:
		Mode.PRESS: done = true
		Mode.HOLD:
			_amount = 0.0
			done = goal <= 0.0
		Mode.REPEAT:
			_amount += 1.0
			done = goal > 0.0 and _amount >= goal

func release() -> void:
	if not held: return
	held = false
	if mode != Mode.HOLD or done: return
	if submit_on_release: done = true
	else: _amount = 0.0

func advance(delta: float) -> void:
	if mode != Mode.HOLD or not held or done: return
	_amount = minf(goal, _amount + delta)
	done = _amount + 1e-9 >= goal

func ratio() -> float:
	if mode == Mode.PRESS: return 1.0 if done else 0.0
	if goal <= 0.0: return 1.0 if mode == Mode.HOLD and done else 0.0
	return clampf(_amount / goal, 0.0, 1.0)

# Press answers true, Hold a ratio from 0 to 1, Repeat the number of presses.
func value() -> Variant:
	match mode:
		Mode.PRESS: return done
		Mode.HOLD: return ratio()
	return int(_amount)
