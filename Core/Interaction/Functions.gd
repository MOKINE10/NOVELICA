@tool
extends RefCounted

const Formula = preload("res://Core/Interaction/Formula.gd")
const Rules = preload("res://Core/Interaction/InputRules.gd")
const DEFAULTS := {
	"Wait Click": {},
	"Set Next Segment": {"segment_id": "", "jump_priority": false, "fallback": ""},
	"Wait Button": {"button": "ui_accept"},
	"Wait Input": {"input": "", "variable": "answer", "ask_again": false, "time_limit": 0.0, "timeout_value": ""},
	"Wait Timer": {"seconds": 1.0},
	"Wait Until": {"expression": "ready"},
	"Send Message": {"message": "event", "payload": "{}"},
	"Set Variable": {"variable": "ready", "expression": "true"},
}

var _steps: Array = []
var _index := 0
var _timer := 0.0
var _formula: Formula
var _accepted := false
var _scope := ""
var _answer: Variant
# Answers belong to one playback. The host shares and clears this dictionary.
var answers := {}
# What the visible input would answer now. Used when time runs out.
var draft: Variant
var waiting := {}
var target := {}
var consumed := 0.0
var error := ""

static func create(action: String) -> Dictionary:
	return DEFAULTS[action].merged({"action": action})

static func validate(steps: Array) -> String:
	for step in steps:
		if not step is Dictionary or not DEFAULTS.has(step.get("action")): return "Unknown Function."
		var defaults := create(step.action)
		for key in step:
			if not defaults.has(key): return "Unknown Function property: " + str(key)
		for key in defaults:
			var value: Variant = step.get(key)
			if key in ["jump_priority", "ask_again"]:
				if not step.get(key, false) is bool: return "Invalid %s." % key.capitalize()
			elif key == "time_limit":
				var limit: Variant = step.get(key, 0.0)
				if typeof(limit) not in [TYPE_INT, TYPE_FLOAT] or not is_finite(limit) or limit < 0: return "Invalid Time Limit."
			elif key == "timeout_value":
				if not step.get(key, "") is String: return "Invalid Timeout Value."
			elif key == "fallback":
				if not step.get(key, "") is String: return "Invalid Fallback."
			elif key == "seconds":
				if typeof(value) not in [TYPE_INT, TYPE_FLOAT] or not is_finite(value) or value < 0:
					return "Invalid Wait Timer."
			elif not value is String or value.strip_edges().is_empty(): return "Missing " + key + " in " + step.action
		if step.has("expression"):
			if not step.expression is String: return "Invalid Function expression."
			var problem := Formula.new(step.expression).error
			if not problem.is_empty(): return problem
		if step.has("variable") and not Formula.valid_name(step.variable): return "Invalid variable name."
		if step.action == "Send Message" and not JSON.parse_string(step.payload) is Dictionary:
			return "Message payload must be a JSON object."
	return ""

func start(steps: Array, scope := "") -> void:
	_scope = scope
	_steps = steps.duplicate(true)
	_index = 0
	error = ""
	_reset_step()

func _reset_step() -> void:
	_timer = 0.0
	_formula = null
	waiting = {}
	_accepted = false
	_answer = null
	draft = null

func accept(button := "") -> bool:
	if waiting.get("action") == "Wait Click" and button.is_empty():
		_accepted = true
	elif waiting.get("action") == "Wait Button" and waiting.button == button:
		_accepted = true
	return _accepted

# Identifies one input across rewinds. Duplicated Segments have their own IDs.
func input_key() -> String:
	return "%s/%d" % [_scope, _index]

func submit(value: Variant) -> bool:
	if waiting.get("action") != "Wait Input" or _accepted: return false
	if not Rules.valid_answer(value): return false
	_answer = value.duplicate() if value is Dictionary else value
	_accepted = true
	return true

# Remaining share of the time limit, or -1 without a limit.
func time_left() -> float:
	if waiting.get("action") != "Wait Input" or waiting.get("time_limit", 0.0) <= 0.0: return -1.0
	return clampf(1.0 - _timer / waiting.time_limit, 0.0, 1.0)

func _timeout_answer(op: Dictionary) -> Variant:
	var authored: String = op.get("timeout_value", "")
	if not authored.strip_edges().is_empty(): return Rules.literal(authored)
	return draft if Rules.valid_answer(draft) else false

# Advance the cursor before yielding a message. Synchronous replies can
# update variables, stop playback or seek without repeating that operation.
func step(delta: float, variables: Dictionary) -> Dictionary:
	consumed = 0.0
	while _index < _steps.size():
		var op: Dictionary = _steps[_index]
		var done := true
		if _formula == null and op.has("expression"): _formula = Formula.new(op.expression)
		match op.action:
			"Wait Timer":
				var amount := minf(delta - consumed, maxf(0.0, op.seconds - _timer))
				_timer += amount
				consumed += amount
				done = _timer + 1e-9 >= op.seconds
			"Wait Click", "Wait Button":
				done = _accepted
			"Wait Input":
				var key := input_key()
				var known := answers.has(key)
				var limit: float = op.get("time_limit", 0.0)
				if not _accepted and limit > 0.0 and (not known or op.get("ask_again", false)):
					var amount := minf(delta - consumed, maxf(0.0, limit - _timer))
					_timer += amount
					consumed += amount
					if _timer + 1e-9 >= limit:
						_answer = _timeout_answer(op)
						_accepted = true
				if _accepted:
					var changed: bool = known and not Rules.same(answers[key], _answer)
					answers[key] = _answer
					Rules.store(variables, op.variable, _answer)
					if changed:
						# Routes behind this input were chosen with the old answer.
						_index += 1
						_reset_step()
						return {"kind": "reroute"}
				elif known and not op.get("ask_again", false):
					Rules.store(variables, op.variable, answers[key])
				else:
					done = false
			"Wait Until":
				done = _formula.matches(variables)
			"Set Variable":
				var value: Variant = _formula.evaluate(variables)
				if value == null:
					error = "Cannot evaluate " + op.expression
					return {"kind": "failed", "message": error}
				variables[op.variable] = value
			"Set Next Segment":
				target = op
			"Send Message":
				_index += 1
				_reset_step()
				return {"kind": "message", "message": op.message, "payload": JSON.parse_string(op.payload)}
		if not done:
			waiting = op
			consumed = delta
			return {"kind": "wait"}
		_index += 1
		_reset_step()
	return {}
