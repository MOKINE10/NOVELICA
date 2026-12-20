@tool
extends RefCounted

const Formula = preload("res://Core/Interaction/Formula.gd")
const DEFAULTS := {
	"Wait Click": {},
	"Set Next Segment": {"segment_id": "", "jump_priority": false, "fallback": ""},
	"Wait Button": {"button": "ui_accept"},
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
			if key == "jump_priority":
				if not step.get(key, false) is bool: return "Invalid Jump Priority."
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
		if step.action == "Set Variable" and not Formula.valid_name(step.variable): return "Invalid variable name."
		if step.action == "Send Message" and not JSON.parse_string(step.payload) is Dictionary:
			return "Message payload must be a JSON object."
	return ""

func start(steps: Array) -> void:
	_steps = steps.duplicate(true)
	_index = 0
	error = ""
	_reset_step()

func _reset_step() -> void:
	_timer = 0.0
	_formula = null
	waiting = {}
	_accepted = false

func accept(button := "") -> bool:
	if waiting.get("action") == "Wait Click" and button.is_empty():
		_accepted = true
	elif waiting.get("action") == "Wait Button" and waiting.button == button:
		_accepted = true
	return _accepted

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
