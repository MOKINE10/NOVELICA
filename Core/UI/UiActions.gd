@tool
extends RefCounted
# What a button of UI.json can do, one after the other. Plain data only.
const Formula = preload("res://Core/Interaction/Formula.gd")
const Variables = preload("res://Core/Interaction/Variables.gd")

# {name: {field: what it holds, with ? when it may be left out}}
const FIELDS := {"NewGame": {"music_fade": "number?", "transition": "number?"}, "Continue": {}, "Open": {"target": "text"}, "Close": {"target": "text?"}, "Back": {}, "Title": {}, "DeleteMode": {}, "ResetSettings": {}, "Quit": {},
	"SetVariable": {"variable": "name", "operation": "operation?", "expression": "formula"}, "Submit": {"value": "value?"}, "NextPage": {}, "PreviousPage": {}, "GoTo": {"segment": "text"},
	"ShowImage": {"picture": "text"}, "PlaySound": {"sound": "text", "volume": "number?"}, "OpenLink": {"link": "link"},
	"SendMessage": {"message": "text", "payload": "object?"}, "Toast": {"text": "text"}}
# Any action can have these. question is asked first, condition skips the action.
const COMMON := {"question": "text?", "condition": "formula?"}
# Only a game around the Book can do them.
const GAME := ["NewGame", "Continue", "Back", "Title", "DeleteMode", "ResetSettings", "Quit"]
# Only a Book can do them.
const STORY := ["SetVariable", "Submit", "NextPage", "PreviousPage", "GoTo", "SendMessage", "Toast"]
# Nothing after one of these is done, because the place has been left.
const LEAVING := ["NewGame", "Continue", "Back", "Title", "Quit", "GoTo"]
const LINKS := ["https://", "http://", "mailto:"]

# Returns what is wrong, or an empty text.
static func validate(actions: Variant) -> String:
	if not actions is Array: return "actions must be a list"
	for action in actions:
		if not action is Dictionary or not FIELDS.has(action.get("do")): return "unknown action. Known are " + ", ".join(FIELDS.keys())
		var fields: Dictionary = FIELDS[action.do].merged(COMMON)
		for key in action:
			if key != "do" and not fields.has(key): return "%s has no entry %s" % [action.do, key]
		for key in fields:
			var kind: String = fields[key]
			if not action.has(key):
				if kind.ends_with("?"): continue
				return "%s needs %s" % [action.do, key]
			var problem := _problem(kind.trim_suffix("?"), action[key], kind.ends_with("?"))
			if not problem.is_empty(): return "%s: %s %s" % [action.do, key, problem]
	return ""

static func _problem(kind: String, value: Variant, optional: bool) -> String:
	match kind:
		"number": return "" if value is float or value is int else "must be a number"
		"object": return "" if value is Dictionary else "must be an object"
		"value": return "" if typeof(value) in [TYPE_BOOL, TYPE_INT, TYPE_FLOAT, TYPE_STRING] else "must be true, false, a number or a text"
	if not value is String: return "must be a text"
	if value.strip_edges().is_empty(): return "" if optional else "is empty"
	match kind:
		"name": return "" if Formula.valid_name(value) else "is not a variable name"
		"operation": return "" if value in Variables.OPERATIONS else "must be one of " + ", ".join(Variables.OPERATIONS)
		"formula": return Formula.new(value).error
		"link": return "" if LINKS.any(func(start): return value.begins_with(start)) else "must begin with " + ", ".join(LINKS)
	return ""

# {name} in a link becomes the value of the variable, safe for an address.
static func fill_link(link: String, variables: Dictionary) -> String:
	var result := ""
	var rest := link
	for found in RegEx.create_from_string("\\{(\\w+)\\}").search_all(link):
		if not variables.has(found.get_string(1)): continue
		var at := rest.find(found.get_string())
		result += rest.left(at) + str(variables[found.get_string(1)]).uri_encode()
		rest = rest.substr(at + found.get_string().length())
	return result + rest
