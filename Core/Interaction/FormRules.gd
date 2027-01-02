@tool
extends RefCounted
# Questions on the pages of a form, and the one answer they give together.
#   pages: [{"title", "text", "picture", "questions": [question]}]
#   question: see QUESTION. options are lines as in Choice, toggles for Toggle.
#   values: {name: value}. A Toggle has the list of its states.
const Rules = preload("res://Core/Interaction/InputRules.gd")
const Formula = preload("res://Core/Interaction/Formula.gd")

# Scene lets the player pick scenes of the story with a slider, and a button for
# every line of options takes the number of the shown one.
const TYPES := ["Choice", "Toggle", "Dropdown", "Text", "Slider", "Scene"]
# A value as it is, from an element of an Input Panel. A form does not have it.
const VALUE := "Value"
# The answer beside the others which tells whether the form was left without answers.
const CANCELLED := "cancelled"
const PAGE := {"title": "", "text": "", "picture": null, "questions": []}
const QUESTION := {"name": "", "type": "Choice", "label": "", "options": "", "required": true, "placeholder": "", "max_length": 0, "lines": 1, "numeric": false,
	"min_value": 0.0, "max_value": 100.0, "step": 1.0, "initial": 50.0, "sections": ""}

static func validate(pages: Array, can_cancel := false) -> String:
	if pages.is_empty(): return "Add at least one page."
	var seen := {}
	for page in pages:
		for question in page.get("questions", []):
			var q: Dictionary = QUESTION.merged(question, true)
			if not ("a_" + q.name).is_valid_ascii_identifier() or q.name.is_empty(): return "Name a question in ASCII letters: " + (q.label if q.name.is_empty() else q.name)
			if can_cancel and q.name == CANCELLED: return "A question cannot have the name " + CANCELLED
			if seen.has(q.name): return "Two questions have the name " + q.name
			seen[q.name] = true
			if q.type not in TYPES + [VALUE]: return "%s: unknown type %s" % [q.name, q.type]
			var problem := ""
			if q.type in ["Choice", "Dropdown"]: problem = Rules.validate_options(q.options, true)
			elif q.type == "Toggle": problem = Rules.validate_toggles(q.options)
			elif q.type == "Scene": problem = validate_places(q.options)
			elif q.type == "Slider" and q.max_value <= q.min_value: problem = "Max Value must be greater than Min Value."
			if not problem.is_empty(): return "%s: %s" % [q.name, problem]
	return ""

# The buttons of a Scene, as "Text" or "Text | key". Without a key they are counted.
static func places(source: String) -> Array:
	var result := Rules.toggles(source)
	if result.size() > 1:
		for i in result.size():
			if result[i].key.is_empty(): result[i].key = str(i + 1)
	return result

static func validate_places(source: String) -> String:
	var seen := {}
	var found := places(source)
	if found.is_empty(): return "Add at least one button for the scenes."
	for item in found:
		if item.text.is_empty(): return "A button has no text."
		if not ("a_" + item.key).is_valid_ascii_identifier(): return "Add a key in ASCII letters: " + item.text
		if seen.has(item.key): return "Duplicate key: " + item.key
		seen[item.key] = true
	return ""

# What a question holds before the player touches it. Null is no answer yet.
static func initial(q: Dictionary) -> Variant:
	match q.type:
		"Toggle": return Rules.toggles(q.options).map(func(item): return item.on)
		"Slider": return Rules.number(clampf(q.initial, q.min_value, q.max_value))
		"Text": return ""
		"Scene": return places(q.options).map(func(_item): return null)
	return null

static func answered(q: Dictionary, value: Variant) -> bool:
	match q.type:
		"Toggle": return value is Array and value.has(true)
		"Scene": return value is Array and value.any(func(item): return item != null)
		"Text": return value is String and Rules.text_answer(value, q.numeric, false) != null
	return value != null

# Whether the page may be left: required questions have an answer, and a text
# which was entered can be read.
static func accepts(q: Dictionary, value: Variant) -> bool:
	if answered(q, value): return true
	return not q.required and not (q.type == "Text" and value is String and not value.strip_edges().is_empty())

static func missing(page: Dictionary, values: Dictionary) -> Array:
	return page.questions.filter(func(q): return not accepts(q, values.get(q.name))).map(func(q): return q.name)

# One answer with a value for every question, which Wait Input stores as
# variable_name. A question without an answer leaves its variable alone.
static func answer(pages: Array, values: Dictionary, can_cancel := false) -> Variant:
	var result := {CANCELLED: false} if can_cancel else {}
	for page in pages:
		for q in page.questions:
			var value: Variant = values.get(q.name)
			if q.type == "Toggle":
				if not value is Array: continue
				var states: Variant = Rules.toggle_answer(q.options, value)
				if states is Dictionary:
					for key in states: result[q.name + "_" + key] = states[key]
				else: result[q.name] = states
			elif q.type == "Scene":
				var found := places(q.options)
				for i in found.size():
					if value is Array and value[i] != null: result[q.name if found[i].key.is_empty() else q.name + "_" + found[i].key] = value[i]
			elif answered(q, value): result[q.name] = Rules.text_answer(value, q.numeric, false) if q.type == "Text" else value
	return result if not result.is_empty() else 0

# A typical answer for the editor, which cannot operate the form.
static func sample(pages: Array, can_cancel := false) -> Variant:
	var values := {}
	for page in pages:
		for q in page.questions:
			values[q.name] = initial(q)
			if q.type in ["Choice", "Dropdown"]: values[q.name] = Rules.options(q.options)[0].value
			elif q.type == "Toggle": values[q.name][0] = true
			elif q.type == "Scene": values[q.name] = range(1, values[q.name].size() + 1)
			elif q.type == VALUE: values[q.name] = 1
			elif q.type == "Text": values[q.name] = "1" if q.numeric else "回答"
	return answer(pages, values, can_cancel)
