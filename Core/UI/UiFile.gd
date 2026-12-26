@tool
extends RefCounted
# Reads and checks UI.json: which elements the UI of a Book has, where they are
# and what they do. The runtime builds them in its own way.

const VERSION := 1
const PATH := "UI.json"
const SEEK_BAR := "SeekBar"
# Elements whose contents and layout come from a frame.
const FRAMES := {"Choice": "Choice", "Press": "Press", "Slider": "Slider", "Toggle": "Toggle", "TextInput": "TextInput", "Gauge": "Gauge",
	"PlaybackButtons": "PlaybackButtons", "SpeedSlider": "SpeedSlider", "TextSpeedSlider": "TextSpeedSlider", "VolumeSlider": "VolumeSlider",
	"SettingToggle": "SettingToggle", "LanguageButtons": "LanguageButtons", "HideButton": "HideButton", "SkipButton": "SkipButton",
	"Button": "MenuButton", "ClickMark": "ClickMark", "BookList": "BookList", "BookmarkList": "BookmarkList",
	"Panel": "Panel", "InputPanel": "Panel", "Dropdown": "Dropdown", "Form": "Form", "FreeMap": "FreeMap", "Toast": "Toast", "ScenePicker": "ScenePicker",
	"UiScaleSlider": "UiScaleSlider", "Gallery": "Gallery", "Encyclopedia": "Encyclopedia", "PageText": "PageText", "Slides": "Slides"}
# Frames which hold other elements.
const HOLDERS := ["Panel", "InputPanel"]
# Custom stands for something which only one runtime has.
const BASIC := ["SeekBar", "Group", "Row", "Column", "Grid", "List", "Effect", "Text", "Image", "Box", "Custom"]
const FIELDS := ["name", "type", "place", "min_size", "visible", "condition", "settings", "actions", "children"]
# Elements which can appear while a condition is true.
const CONDITIONAL := ["Panel", "Button"]
# These need the player around the Books.
const ONLY_ON_SCREENS := ["UiScaleSlider", "Gallery", "Encyclopedia", "PageText", "Slides"]
# What a screen of Screens.json can have. The others belong to a story.
const ON_SCREENS := ["Group", "Row", "Column", "Grid", "List", "Effect", "Text", "Image", "Box", "Button", "Panel", "SpeedSlider", "TextSpeedSlider", "VolumeSlider",
	"SettingToggle", "LanguageButtons", "HideButton", "BookList", "BookmarkList", "Custom", "UiScaleSlider", "Gallery", "Encyclopedia", "PageText", "Slides"]
const Actions = preload("res://Core/UI/UiActions.gd")
const Places = preload("res://Core/Layout/ScreenPlace.gd")
const Formula = preload("res://Core/Interaction/Formula.gd")

var error := ""
# What leads nowhere, but does not keep the rest from working.
var warnings := []
# The elements are those of a screen.
var _on_screen := false

static func write(elements: Array) -> String:
	return _line({"ui_version": VERSION, "elements": elements}, "") + "\n"

# One line for every entry, with short lists of numbers in the same line.
static func _line(value: Variant, indent: String) -> String:
	if value is float and value == floorf(value) and absf(value) < 1e15: return str(int(value))
	if value is Dictionary and not value.is_empty():
		var lines: Array = value.keys().map(func(key): return "%s\t%s: %s" % [indent, JSON.stringify(key), _line(value[key], indent + "\t")])
		return "{\n%s\n%s}" % [",\n".join(lines), indent]
	if value is Array and value.any(func(item): return item is Dictionary):
		return "[\n%s\n%s]" % [",\n".join(value.map(func(item): return indent + "\t" + _line(item, indent + "\t"))), indent]
	if value is Array: return "[%s]" % ", ".join(value.map(func(item): return _line(item, indent)))
	return JSON.stringify(value)

func read(text: String) -> Array:
	error = ""
	var parser := JSON.new()
	if parser.parse(text) != OK:
		_fail("line %d: %s" % [parser.get_error_line(), parser.get_error_message()])
		return []
	var data: Variant = parser.data
	if not data is Dictionary or not data.get("ui_version") is float or data.ui_version < 1.0: _fail("ui_version is missing")
	elif data.ui_version > VERSION: _fail("Needs a newer NOVELICA (ui_version %d)" % data.ui_version)
	elif not data.get("elements") is Array: _fail("elements must be a list")
	else:
		_check(data.elements, "")
		if error.is_empty() and not data.elements.any(func(item): return item.name == SEEK_BAR and item.type == SEEK_BAR): _fail("The SeekBar is missing")
	return data.elements if error.is_empty() else []

# The elements of a screen. opens: the names of the screens and pages there are.
func check_screen(elements: Variant, where: String, opens: Array) -> void:
	error = ""
	warnings = []
	_on_screen = true
	if not elements is Array: _fail(where + " must be a list")
	else: _check(elements, where)
	_on_screen = false
	if not error.is_empty(): return
	var panels := paths(elements, "Panel")
	for item in all(elements):
		var here := "%s/%s" % [where, item[0]]
		for action in item[1].get("actions", []):
			if action.do == "Open" and action.target not in opens and action.target not in panels: warnings.append("%s: there is no Panel or screen %s to open" % [here, action.target])
			elif action.do == "Close" and not action.get("target", "").is_empty() and action.target not in panels: _fail("%s: there is no Panel %s to close" % [here, action.target])
		_check_entries(item[1], here, opens)

# The lists in the settings of the larger elements.
func _check_entries(item: Dictionary, where: String, opens: Array) -> void:
	var settings: Dictionary = item.get("settings", {})
	for key in ENTRIES.get(item.type, []):
		var list: Variant = settings.get(key, [])
		if not list is Array or not list.all(func(entry): return entry is Dictionary): _fail("%s/%s must be a list of objects" % [where, key]); return
		for i in list.size():
			var entry: Dictionary = list[i]
			var here := "%s/%s/%d" % [where, key, i + 1]
			var condition: Variant = entry.get("condition", "")
			if not condition is String or not condition.strip_edges().is_empty() and not Formula.new(condition).error.is_empty(): _fail(here + ": condition is not valid")
			if entry.get("on_press") == "Open Screen" and entry.get("screen", "") not in opens: warnings.append("%s: there is no screen %s to open" % [here, entry.get("screen", "")])
	if item.type == "Slides" and settings.get("next_screen", "Title") not in opens: warnings.append("%s: there is no screen %s to open" % [where, settings.get("next_screen", "Title")])

const ENTRIES := {"Gallery": ["pictures"], "Encyclopedia": ["items"], "PageText": ["parts"], "Slides": ["slides"]}

# [[path, element]] with everything in it.
static func all(elements: Array, parent := "") -> Array:
	var result := []
	for item in elements:
		result.append([parent + item.name, item])
		result.append_array(all(item.get("children", []), parent + item.name + "/"))
	return result

static func paths(elements: Array, type: String) -> Array:
	return all(elements).filter(func(item): return item[1].type == type).map(func(item): return item[0])

func _fail(message: String) -> void:
	if error.is_empty(): error = message

func _check(elements: Array, parent: String) -> void:
	var names := []
	for item in elements:
		if not error.is_empty(): return
		if not item is Dictionary: _fail("%s: an element must be an object" % parent); return
		var name: Variant = item.get("name")
		if not name is String or name.is_empty() or name != name.validate_node_name(): _fail("%s: invalid name %s" % [parent, name]); return
		var where: String = name if parent.is_empty() else parent + "/" + name
		if name in names: _fail(where + ": this name is used twice"); return
		names.append(name)
		for key in item:
			if key not in FIELDS: _fail("%s: unknown entry %s" % [where, key]); return
		var type: Variant = item.get("type")
		if not type is String or not (type in BASIC or FRAMES.has(type)): _fail("%s: unknown type %s" % [where, type]); return
		if _on_screen and type not in ON_SCREENS: _fail("%s: %s is not for a screen. Known are %s" % [where, type, ", ".join(ON_SCREENS)]); return
		if not _on_screen and type in ONLY_ON_SCREENS: _fail("%s: %s is only for a screen of a NovelicaPlayer" % [where, type]); return
		if type == SEEK_BAR and where != SEEK_BAR: _fail(where + ": the SeekBar stands directly below the UI"); return
		_check_place(item.get("place", {}), where)
		if item.has("min_size") and not _numbers(item.min_size, 2): _fail(where + ": min_size needs 2 numbers")
		if not item.get("visible", true) is bool: _fail(where + ": visible must be true or false")
		if not item.get("settings", {}) is Dictionary: _fail(where + ": settings must be an object")
		if item.has("actions"): _check_actions(item.actions, where)
		if item.has("condition"):
			if type not in CONDITIONAL: _fail("%s: only %s can have a condition" % [where, " and ".join(CONDITIONAL)])
			elif not item.condition is String: _fail(where + ": condition must be a text")
			elif not item.condition.strip_edges().is_empty() and not Formula.new(item.condition).error.is_empty(): _fail("%s: %s" % [where, Formula.new(item.condition).error])
		if not item.get("children", []) is Array or (item.has("children") and FRAMES.has(type) and type not in HOLDERS): _fail(where + ": cannot have these children"); return
		_check(item.get("children", []), where)

func _numbers(value: Variant, count: int) -> bool:
	return value is Array and value.size() == count and value.all(func(item): return item is float or item is int)

func _check_place(place: Variant, where: String) -> void:
	var problem := Places.problem(place)
	if not problem.is_empty(): _fail("%s: %s" % [where, problem])

func _check_actions(actions: Variant, where: String) -> void:
	var problem := Actions.validate(actions)
	if problem.is_empty() and _on_screen:
		for action in actions:
			if action.do in Actions.STORY: problem = action.do + " needs a story, and is not for a screen"
	if not problem.is_empty(): _fail("%s: %s" % [where, problem])
