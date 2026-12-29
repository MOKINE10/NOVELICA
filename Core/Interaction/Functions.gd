@tool
extends RefCounted

const Formula = preload("res://Core/Interaction/Formula.gd")
const Rules = preload("res://Core/Interaction/InputRules.gd")
const Variables = preload("res://Core/Interaction/Variables.gd")
const FadeCurve = preload("res://Core/Audio/FadeCurve.gd")
const MUSIC_STOPS := ["BGM Stop", "Ambient Stop"]
const DEFAULTS := {
	"Wait Click": {},
	"Set Next Segment": {"segment_id": "", "jump_priority": false, "fallback": ""},
	"Wait Button": {"button": "ui_accept"},
	"Wait Input": {"input": "", "variable": "answer", "save_answer": true, "time_limit": 0.0, "timeout_value": ""},
	"Wait Timer": {"seconds": 1.0},
	"Wait Until": {"expression": "ready"},
	"Send Message": {"message": "event", "payload": "{}"},
	"Open Screen": {"screen": ""},
	"BGM Stop": {"fade_duration": 0.0, "fade_curve": FadeCurve.LINEAR, "wait_for_completion": false},
	"Ambient Stop": {"fade_duration": 0.0, "fade_curve": FadeCurve.LINEAR, "wait_for_completion": false},
	"Fade": {"to": "Color", "picture": "", "color": "#000000", "duration": 0.5},
	"Call Segment": {"call_id": "", "segment": "", "arguments": {}},
	"Show Toast": {"text": "", "toast": ""},
	"Update Variable": {"variable": "ready", "operation": "Set", "expression": "true", "run_again": true},
}

# Former names. Saved works may use them and keep them until the step is edited.
const RENAMED := {"Set Variable": "Update Variable"}
const RESULT := "result:"
const FADE_TO := ["Picture", "Color", "Current Background"]

var _steps: Array = []
var _index := 0
var _timer := 0.0
var _formula: Formula
var _accepted := false
var _scope := ""
var _answer: Variant
# Open Screen: whether the host has been asked, and whether a screen is open.
var _asked := false
var _open := false
# Answers belong to one playback. The host shares and clears this dictionary.
var answers := {}
# Types of the listed variables, by name.
var types := {}
# The arguments of a called Segment. They are read like variables, never stored.
var locals := {}
# {name: true} of the variables of the whole game. What a step has already done
# to them is not repeated, because they may have changed since then.
var system := {}
# What the visible input would answer now. Used when time runs out.
var draft: Variant
var waiting := {}
var target := {}
var music_wait := 0.0
var consumed := 0.0
var error := ""

static func create(action: String) -> Dictionary:
	return DEFAULTS[action].merged({"action": action})

static func action_of(step: Dictionary) -> Variant:
	var action: Variant = step.get("action")
	return RENAMED.get(action, action)

# Whether an answer is used again when the reader comes back. Works used to say
# the opposite, as ask_again.
static func saves_answer(step: Dictionary) -> bool:
	return step.get("save_answer", not step.get("ask_again", false))

# A copy of the steps in the words of now.
static func updated(steps: Array) -> Array:
	var result := steps.duplicate(true)
	for i in result.size():
		if not result[i] is Dictionary or not result[i].get("ask_again") is bool: continue
		var step := {}
		for key in result[i]:
			if key != "ask_again": step[key] = result[i][key]
			elif not result[i].has("save_answer"): step.save_answer = saves_answer(result[i])
		result[i] = step
	return result

static func validate(steps: Array) -> String:
	for step in steps:
		if not step is Dictionary or not DEFAULTS.has(action_of(step)): return "Unknown Function."
		var defaults := create(action_of(step))
		for key in step:
			if key == "ask_again" and defaults.has("save_answer"):
				if not step[key] is bool: return "Invalid Ask Again."
				continue
			if not defaults.has(key): return "Unknown Function property: " + str(key)
		for key in defaults:
			var value: Variant = step.get(key)
			if key in ["jump_priority", "save_answer", "run_again", "wait_for_completion"]:
				if not step.get(key, defaults[key]) is bool: return "Invalid %s." % key.capitalize()
			elif key == "operation":
				if step.get(key, "Set") not in Variables.OPERATIONS: return "Unknown Operation."
			elif key == "time_limit":
				var limit: Variant = step.get(key, 0.0)
				if typeof(limit) not in [TYPE_INT, TYPE_FLOAT] or not is_finite(limit) or limit < 0: return "Invalid Time Limit."
			elif key == "timeout_value":
				if not step.get(key, "") is String: return "Invalid Timeout Value."
			elif key == "fallback":
				if not step.get(key, "") is String: return "Invalid Fallback."
			elif key == "toast":
				if not step.get(key, "") is String: return "Invalid Toast."
			elif key == "to":
				if value not in FADE_TO: return "Unknown Fade target."
			elif key == "picture":
				if not step.get(key, "") is String or step.get("to") == "Picture" and step.get(key, "").is_empty(): return "Choose a picture for Fade."
			elif key == "color":
				if not step.get(key, "") is String or not Color.html_is_valid(step.get(key, "#000000")): return "Invalid Fade color."
			elif key == "fade_curve":
				if value not in FadeCurve.NAMES: return "Invalid Fade Curve."
			elif key in ["duration", "fade_duration"]:
				if typeof(value) not in [TYPE_INT, TYPE_FLOAT] or not is_finite(value) or value < 0: return "Invalid Fade duration."
			elif key == "arguments":
				if not step.get(key, {}) is Dictionary: return "Invalid arguments."
			elif key == "seconds":
				if typeof(value) not in [TYPE_INT, TYPE_FLOAT] or not is_finite(value) or value < 0:
					return "Invalid Wait Timer."
			elif not value is String or value.strip_edges().is_empty(): return "Missing " + key + " in " + action_of(step)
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
	music_wait = 0.0
	_timer = 0.0
	_formula = null
	waiting = {}
	_accepted = false
	_answer = null
	_asked = false
	_open = false
	draft = null

func accept(button := "") -> bool:
	if waiting.get("action") == "Wait Click" and button.is_empty():
		_accepted = true
	elif waiting.get("action") == "Wait Button" and waiting.button == button:
		_accepted = true
	return _accepted

# How far the picture of Fade covers the screen, from 0 to 1.
func fade_progress() -> float:
	if waiting.get("action") != "Fade" or waiting.duration <= 0.0: return 1.0
	return clampf(_timer / waiting.duration, 0.0, 1.0)

# The host has opened the screen of Open Screen, or has closed it again. The same
# holds the story while a called Segment plays.
func hold_screen(open: bool) -> void:
	_open = open and _asked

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

func _readable(variables: Dictionary) -> Dictionary:
	return variables if locals.is_empty() else variables.merged(locals, true)

func _store(variable: String, value: Variant, variables: Dictionary) -> bool:
	var changes := {}
	Rules.store(changes, variable, value)
	for name in changes:
		if locals.has(name): error = "An argument cannot be changed: " + name
		elif types.has(name): error = Variables.problem(types, name, changes[name])
		if not error.is_empty(): return false
	variables.merge(changes, true)
	return true

# Results of Update Variable without Run Again live among the answers, because both
# belong to one playback. The dictionary keeps the order in which they came.
func _forget_results_after(answer: String) -> void:
	var after := false
	for key in answers.keys():
		if key == answer: after = true
		elif after and key.begins_with(RESULT): answers.erase(key)

# An authored jump back is a new round, so Update Variable counts again.
# Rewinding by the player is not.
static func repeat_results(answers: Dictionary, value: bool) -> void:
	for key in answers:
		if key.begins_with(RESULT): answers[key].repeat = value

# Advance the cursor before yielding a message. Synchronous replies can
# update variables, stop playback or seek without repeating that operation.
func step(delta: float, variables: Dictionary) -> Dictionary:
	consumed = 0.0
	while _index < _steps.size():
		var op: Dictionary = _steps[_index]
		var done := true
		if _formula == null and op.has("expression"): _formula = Formula.new(op.expression)
		match action_of(op):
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
				if not _accepted and limit > 0.0 and (not known or not saves_answer(op)):
					var amount := minf(delta - consumed, maxf(0.0, limit - _timer))
					_timer += amount
					consumed += amount
					if _timer + 1e-9 >= limit:
						_answer = _timeout_answer(op)
						_accepted = true
				if _accepted:
					var changed: bool = known and not Rules.same(answers[key], _answer)
					if not _store(op.variable, _answer, variables): return {"kind": "failed", "message": error}
					answers[key] = _answer
					if changed:
						_forget_results_after(key)
						# Routes behind this input were chosen with the old answer.
						_index += 1
						_reset_step()
						return {"kind": "reroute"}
				elif known and saves_answer(op):
					if system.has(op.variable) and variables.has(op.variable): pass
					elif not _store(op.variable, answers[key], variables): return {"kind": "failed", "message": error}
				else:
					done = false
			"Open Screen":
				# A host without that screen does not hold it, and the story goes on.
				if not _asked:
					_asked = true
					return {"kind": "screen", "screen": op.screen}
				done = not _open
			"Fade":
				# The host takes what is shown now before the time begins.
				if not _asked:
					_asked = true
					return {"kind": "fade", "step": op}
				var amount := minf(delta - consumed, maxf(0.0, op.duration - _timer))
				_timer += amount
				consumed += amount
				done = _timer + 1e-9 >= op.duration
			"Call Segment":
				# A host which does not know that Segment goes on without it.
				if not _asked:
					_asked = true
					return {"kind": "call", "step": op}
				done = not _open
			"Wait Until":
				done = _formula.matches(_readable(variables))
			"Update Variable":
				var key := RESULT + input_key()
				var once: bool = not op.get("run_again", true)
				var value: Variant
				var known: bool = once and answers.has(key) and not answers[key].repeat
				if known and system.has(op.variable):
					_index += 1
					_reset_step()
					continue
				if known: value = answers[key].value
				else:
					value = _formula.evaluate(_readable(variables))
					if value != null: value = Variables.combine(op.get("operation", "Set"), variables.get(op.variable), value)
					if value == null:
						error = "Cannot evaluate %s %s %s" % [op.get("operation", "Set"), op.variable, op.expression]
						return {"kind": "failed", "message": error}
				if not _store(op.variable, value, variables): return {"kind": "failed", "message": error}
				if once:
					answers[key] = {"value": value, "repeat": false}
					# A bookmark has to know that this has been done.
					if system.has(op.variable): answers[key].system = true
			"Set Next Segment":
				target = op
			"Show Toast":
				_index += 1
				_reset_step()
				return {"kind": "toast", "text": op.text, "toast": op.get("toast", "")}
			"BGM Stop", "Ambient Stop":
				if not _asked:
					_asked = true
					return {"kind": "music_stop", "step": op}
				var amount := minf(delta - consumed, music_wait)
				consumed += amount
				music_wait -= amount
				done = music_wait <= 1e-9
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
