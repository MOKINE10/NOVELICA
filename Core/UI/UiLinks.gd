@tool
extends RefCounted
# What the elements of a UI tell (events) and what can be asked of them
# (functions). A link leads from an event to a function of an element or to a
# variable. Every runtime does the same with them. Plain data only.
const Formula = preload("res://Core/Interaction/Formula.gd")
const Variables = preload("res://Core/Interaction/Variables.gd")

# Buttons which come with something they do. The place of every other setting is
# the element itself.
const FUNCTION_BUTTONS := ["StartButton", "ContinueButton", "OpenScreenButton", "BackButton", "TitleButton", "QuitButton", "SegmentButton", "LinkButton", "ResetSettingsButton", "ImageButton"]
const BUTTONS := ["Button", "StartButton", "ContinueButton", "OpenScreenButton", "BackButton", "TitleButton", "QuitButton", "SegmentButton", "LinkButton", "ResetSettingsButton", "ImageButton"]
const INPUTS := ["Choice", "Press", "Slider", "Toggle", "TextInput", "Dropdown", "Form", "FreeMap", "ScenePicker"]
const PANELS := ["Panel", "StoryPanel", "InputPanel"]
# These are nodes without any events.
const SILENT := ["SeekBar", "Group", "Row", "Column", "Grid", "List", "Effect", "Text", "Image", "Box", "Custom"]
# They look like a text, and only tell which value they have.
const VALUE_TEXTS := ["ValueText"]
# Another element can take the value of these, with "from". A ScenePicker has one
# while it has no buttons.
const READABLE := ["Slider", "Toggle", "TextInput", "Dropdown", "Press", "ScenePicker", "ValueText"]
# The UI of a Book and a screen tell something as well.
const UI := "UI"
const SCREEN := "Screen"

# {event: [the types which tell it]}. An empty list stands for every element.
const EVENTS := {
	"pressed": BUTTONS, "released": BUTTONS,
	"value_changed": ["Press", "Slider", "Toggle", "TextInput", "Dropdown", "Form", "ScenePicker", "ValueText"], "submitted": ["Choice", "Press", "Slider", "Toggle", "TextInput", "Dropdown", "Form", "FreeMap", "InputPanel"],
	"reached": ["Slider"], "dropped": ["Slider"], "turned_on": ["Toggle"], "turned_off": ["Toggle"], "spot_pressed": ["FreeMap"],
	"page_changed": ["InputPanel", "Form"], "deleting_changed": ["BookmarkList"], "can_delete_changed": ["BookmarkList"],
	"started": [UI], "pause_changed": [UI], "variables_changed": [UI, SCREEN], "opened": [SCREEN], "closed": [SCREEN],
	"shown_changed": [], "hovered": [], "unhovered": [],
}
# These happen when the value passes the number in "at".
const CROSSING := ["reached", "dropped"]
# {function: {field: what it holds, with ? when it may be left out}}
const FUNCTIONS := {
	"Show": {}, "Hide": {}, "ToggleShown": {}, "SetShown": {"value": "formula"}, "SetEnabled": {"value": "formula"},
	"SetValue": {"value": "formula"}, "AddValue": {"value": "formula"}, "ToggleValue": {}, "Reset": {},
	"SetText": {"text": "text"}, "SetImage": {"image": "text"},
	"Submit": {"value": "formula?"}, "NextPage": {}, "PreviousPage": {}, "ToggleDeleting": {}, "ShowToast": {"text": "text"},
	"SetVariable": {"variable": "name", "operation": "operation?", "expression": "formula"},
}
# The types which have a function. Those which are not named belong to all.
const OF := {
	"SetEnabled": ["Button", "StartButton", "ContinueButton", "OpenScreenButton", "BackButton", "TitleButton", "QuitButton", "SegmentButton", "LinkButton", "ResetSettingsButton", "ImageButton",
		"Choice", "Press", "Slider", "Toggle", "TextInput", "Dropdown", "Form", "FreeMap", "ScenePicker",
		"PlaybackButtons", "SpeedSlider", "TextSpeedSlider", "VolumeSlider", "SettingToggle", "LanguageButtons", "HideButton", "SkipButton", "BookList", "BookmarkList", "UiScaleSlider", "Gallery", "Encyclopedia"],
	"SetValue": ["Slider", "Toggle", "TextInput", "Dropdown", "ScenePicker", "ValueText"], "AddValue": ["Slider", "ValueText"], "ToggleValue": ["Toggle"],
	"Reset": ["Choice", "Press", "Slider", "Toggle", "TextInput", "Dropdown", "Form", "FreeMap", "ScenePicker", "InputPanel", "ValueText"], "SetText": ["Button", "StartButton", "ContinueButton", "OpenScreenButton", "BackButton", "TitleButton", "QuitButton", "SegmentButton", "LinkButton", "ResetSettingsButton", "ImageButton", "Text", "Press"], "SetImage": ["Image"],
	"Submit": ["InputPanel"], "NextPage": ["InputPanel", "Form"], "PreviousPage": ["InputPanel", "Form"],
	"ToggleDeleting": ["BookmarkList"], "ShowToast": ["Toast"],
}
# Without an element: the variables of the story, and the usual place of messages.
const FREE := ["SetVariable", "ShowToast"]
# Only a Book has them.
const STORY := ["ShowToast", "Submit"]
# Where a page in the browser can lead.
const ADDRESSES := ["https://", "http://", "mailto:"]
# "when" leaves the link out while it is not true. "from" is the element whose value
# now is meant by value, instead of what the event brings. While it has none, the
# link is left out.
const COMMON := {"target": "text?", "from": "text?", "when": "formula?"}

static func events_of(type: String) -> Array:
	return EVENTS.keys().filter(func(event): return type in EVENTS[event] or EVENTS[event].is_empty() and type not in SILENT + VALUE_TEXTS + [UI, SCREEN])

static func functions_of(type: String) -> Array:
	return FUNCTIONS.keys().filter(func(name): return name != "SetVariable" and (not OF.has(name) or type in OF[name]))

# Whether a value goes with it, which can come from another element.
static func takes_value(name: String) -> bool: return FUNCTIONS.get(name, {}).keys().any(func(key): return key in ["value", "text", "expression"])

# events: {event: [link]}. type: what tells them. types: {path: type} of all
# elements to which a link can lead. Returns what is wrong, or an empty text.
static func validate(events: Variant, type: String, types: Dictionary) -> String:
	if not events is Dictionary: return "events must be an object"
	for event in events:
		if event not in events_of(type): return "%s has no event %s. Known are %s" % [type, event, ", ".join(events_of(type))]
		if not events[event] is Array: return event + " must be a list"
		for i in events[event].size():
			var problem := _link(events[event][i], event, types)
			if not problem.is_empty(): return "%s/%d: %s" % [event, i + 1, problem]
	return ""

# [target] of the links which lead nowhere.
static func missing(events: Dictionary, types: Dictionary) -> Array:
	var result := []
	for event in events:
		for link in events[event]:
			for key in ["target", "from"]:
				if not link.get(key, "").is_empty() and not types.has(link[key]): result.append(link[key])
	return result

static func _link(link: Variant, event: String, types: Dictionary) -> String:
	if not link is Dictionary or not FUNCTIONS.has(link.get("do")): return "unknown function. Known are " + ", ".join(FUNCTIONS.keys())
	var fields: Dictionary = FUNCTIONS[link.do].merged(COMMON)
	if event in CROSSING: fields.at = "number"
	for key in link:
		if key != "do" and not fields.has(key): return "%s has no entry %s" % [link.do, key]
	for key in fields:
		var kind: String = fields[key]
		if not link.has(key):
			if kind.ends_with("?"): continue
			return "%s needs %s" % [link.do, key]
		var problem := _problem(kind.trim_suffix("?"), link[key], kind.ends_with("?"))
		if not problem.is_empty(): return "%s: %s %s" % [link.do, key, problem]
	var giver: String = link.get("from", "")
	if types.has(giver) and types[giver] not in READABLE: return "%s: %s is a %s, which has no value to take" % [link.do, giver, types[giver]]
	var target: String = link.get("target", "")
	if target.is_empty(): return "" if link.do in FREE else link.do + " needs a target"
	if link.do == "SetVariable": return "SetVariable has no target"
	# One which has been deleted keeps the rest from nothing.
	if not types.has(target): return ""
	if OF.has(link.do) and types[target] not in OF[link.do]: return "%s: %s is a %s, which cannot do that" % [link.do, target, types[target]]
	return ""

static func _problem(kind: String, value: Variant, optional: bool) -> String:
	if kind == "number": return "" if value is float or value is int else "must be a number"
	if not value is String: return "must be a text"
	if value.strip_edges().is_empty(): return "" if optional or kind == "text" else "is empty"
	match kind:
		"name": return "" if Formula.valid_name(value) else "is not a variable name"
		"operation": return "" if value in Variables.OPERATIONS else "must be one of " + ", ".join(Variables.OPERATIONS)
		"formula": return Formula.new(value).error
	return ""

# Paths are written from the root of the UI, and kept from the element which has
# the link, so that a copy of a window leads to its own elements.
static func to_relative(from: String, target: String) -> String:
	var a := from.split("/", false)
	var b := target.split("/", false)
	var same := 0
	while same < a.size() and same < b.size() and a[same] == b[same]: same += 1
	var result := PackedStringArray()
	for i in a.size() - same: result.append("..")
	result.append_array(b.slice(same))
	return "/".join(result) if not result.is_empty() else "."

static func to_absolute(from: String, relative: String) -> String:
	var result := from.split("/", false)
	for part in relative.split("/", false):
		if part == "..":
			# Outside the UI.
			if result.is_empty(): return ""
			result.remove_at(result.size() - 1)
		elif part != ".": result.append(part)
	return "/".join(result)

# One which the author has only begun. It does nothing, and is not written.
static func unfinished(link: Dictionary) -> bool:
	if not FUNCTIONS.has(link.do): return true
	for key in FUNCTIONS[link.do]:
		var kind: String = FUNCTIONS[link.do][key]
		if not kind.ends_with("?") and kind != "text" and str(link.get(key, "")).strip_edges().is_empty(): return true
	return str(link.get("target", "")).is_empty() and link.do not in FREE

# Numbers of a file are never whole ones.
static func same(a: Dictionary, b: Dictionary) -> bool: return JSON.stringify(a, "", true) == JSON.stringify(JSON.parse_string(JSON.stringify(b)), "", true) or a == b

static func is_address(link: String) -> bool: return ADDRESSES.any(func(start): return link.begins_with(start))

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
