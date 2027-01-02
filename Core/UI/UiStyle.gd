@tool
extends RefCounted
# Reads Style.json: the designs of the UI frames, each with the placement and
# the look of its parts. Plain data, without any class of an engine.

const VERSION := 1
const PATH := "Style.json"

# How many designs a frame has. Button1 is the first one of Button.
const DESIGNS := {"Button": 4, "Toggle": 4, "Slider": 4, "TextInput": 4, "Gauge": 4,
	"Choice": 2, "PlaybackButtons": 2, "SeekBar": 2, "BookList": 2, "BookmarkList": 2, "Dialog": 2,
	"Slides": 2, "Page": 2, "Gallery": 2, "Encyclopedia": 2,
	"Dropdown": 4, "Panel": 2, "Form": 2, "FreeMap": 2, "Toast": 2, "Scene": 2, "Log": 2}
# The style of an element which draws nothing by itself, only what its changes add.
# It has the number 0, no place in Style.json, and is as large as its element.
const NONE := 0
const CAN_BE_NONE := ["Button"]
# The frame which draws an element of UI.json.
const ELEMENTS := {"Choice": "Choice", "Press": "Button", "Slider": "Slider", "Toggle": "Toggle", "TextInput": "TextInput", "Gauge": "Gauge",
	"PlaybackButtons": "PlaybackButtons", "SpeedSlider": "Slider", "TextSpeedSlider": "Slider", "VolumeSlider": "Slider",
	"SettingToggle": "Toggle", "LanguageButtons": "Toggle", "HideButton": "Button", "SkipButton": "Button", "MenuButton": "Button",
	"BookList": "BookList", "BookmarkList": "BookmarkList",
	"Slides": "Slides",
	"Page": "Page", "Gallery": "Gallery", "Encyclopedia": "Encyclopedia",
	"Dropdown": "Dropdown", "Panel": "Panel", "InputPanel": "Panel", "Form": "Form", "FreeMap": "FreeMap", "Toast": "Toast", "ScenePicker": "Scene", "Log": "Log"}
# Frames which cover the whole screen.
const FULL := ["Slides"]
# Parts which one of the designs of a smaller frame draws, and the part of it.
const BORROWED := {"Design": ["Button", "button"], "SliderDesign": ["Slider", "slider"], "ToggleDesign": ["Toggle", "option"],
	"FieldDesign": ["TextInput", "field"], "DropdownDesign": ["Dropdown", "button"]}
# The parts of every frame and what draws them. "Box" only places other parts,
# and those of BORROWED are drawn by one of the designs of another frame.
const PARTS := {
	"Button": {"body": "Box", "button": "Button", "bar": "Bar", "timer": "Bar"},
	"Toggle": {"options": "Box", "option": "Toggle", "submit": "Design", "timer": "Bar"},
	"Slider": {"body": "Box", "control": "Box", "value": "Label", "slider": "Slider", "submit": "Design", "icon": "Picture", "timer": "Bar"},
	"TextInput": {"body": "Box", "field": "Field", "submit": "Design", "timer": "Bar"},
	"Gauge": {"body": "Box", "name": "Label", "bar": "Bar", "value": "Label"},
	"Choice": {"options": "Box", "option": "Button", "timer": "Bar"},
	"PlaybackButtons": {"body": "Box", "previous": "Design", "restart": "Design", "pause": "Design", "next": "Design"},
	"SeekBar": {"bar": "Slider", "preview": "Panel", "frame": "Panel", "picture": "Picture", "number": "Label", "chapter": "Label", "center_number": "Label"},
	"BookList": {"body": "Box", "cards": "Box", "card": "Button", "picture": "Picture", "name": "Label", "text": "Label"},
	"BookmarkList": {"body": "Box", "guide": "Label", "cards": "Box", "card": "Button", "delete_card": "Button", "main": "Box", "picture": "Picture",
		"info": "Box", "name": "Label", "chapter": "Label", "time": "Label", "text": "Label"},
	"Dialog": {"window": "Panel", "text": "Label", "buttons": "Box", "button": "Design"},
	"Slides": {"page": "Panel", "text": "Label"},
	"Page": {"body": "Box", "text": "Label", "picture": "Picture"},
	"Gallery": {"cards": "Box", "card": "Button", "picture": "Picture", "label": "Label"},
	"Encyclopedia": {"body": "Box", "index": "Panel", "category": "Label", "entry": "Toggle", "page": "Panel", "title": "Label", "picture": "Picture", "text": "Label"},
	"Dropdown": {"body": "Box", "button": "Button", "submit": "Design", "list": "Panel", "item": "Toggle", "timer": "Bar"},
	"Panel": {"panel": "Panel", "timer": "Bar"},
	"Form": {"form": "Panel", "title": "Label", "questions": "Box", "text": "Label", "picture": "Picture", "question": "Box", "label": "Label", "options": "Box", "option": "ToggleDesign",
		"dropdown": "DropdownDesign", "field": "FieldDesign", "lines": "FieldDesign", "control": "Box", "value": "Label", "slider": "SliderDesign", "missing": "Label",
		"scene": "Box", "ranks": "Box", "rank": "Design", "buttons": "Box", "cancel": "Design", "back": "Design", "progress": "Label", "next": "Design", "timer": "Bar"},
	"FreeMap": {"card": "Button", "picture": "Picture", "label": "Label", "timer": "Bar"},
	"Toast": {"toasts": "Box", "toast": "Panel", "text": "Label"},
	"Log": {"body": "Box", "entry": "Panel", "speaker": "Label", "text": "Label", "scroll_bar": "ScrollBar"},
	"Scene": {"body": "Box", "chapter": "Label", "view": "Panel", "picture": "Picture", "text": "Label", "control": "Box", "value": "Label", "slider": "SliderDesign", "ranks": "Box", "rank": "Design", "timer": "Bar"},
}
# A thin bar at the side of a list.
const SCROLL_BAR := {"min_size": [8, 0], "look": {"track": {"color": "#1a1a1a99", "border": 0, "border_color": "#ffffff00", "radius": 10}, "handle": {"color": "#ffffff66", "border": 0, "border_color": "#ffffff00", "radius": 10},
	"handle_hover": {"color": "#ffffffbf", "border": 0, "border_color": "#ffffff00", "radius": 10}, "handle_pressed": {"color": "#bfbfbfbf", "border": 0, "border_color": "#ffffff00", "radius": 10}}}
# The placement of a design which Style.json does not mention.
const PLACEMENT := {
	"Button": {"body": {"direction": "column", "gap": 24}, "button": {"size": [360, 88]}, "bar": {"min_size": [0, 14]}, "timer": {"min_size": [0, 10]}},
	"Toggle": {"options": {"direction": "row", "columns": 2, "gap": 24}, "option": {"size": [360, 88], "marks": ["○  ", "●  "]}, "submit": {"design": 1}, "timer": {"min_size": [0, 10]}},
	"Slider": {"body": {"direction": "row", "gap": 24}, "control": {"direction": "column", "gap": 4, "align": ["stretch", "center"]}, "value": {}, "slider": {"size": [720, 44]}, "submit": {"design": 1}, "icon": {"min_size": [64, 64]}, "timer": {"min_size": [0, 10]}},
	"TextInput": {"body": {"direction": "row", "gap": 24}, "field": {"size": [720, 88]}, "submit": {"design": 1}, "timer": {"min_size": [0, 10]}},
	"Gauge": {"body": {"direction": "row", "gap": 24}, "name": {}, "bar": {"size": [360, 22]}, "value": {}},
	"Choice": {"options": {"direction": "column", "columns": 2, "gap": 24}, "option": {"size": [720, 96]}, "timer": {"min_size": [0, 10]}},
	"PlaybackButtons": {"body": {"direction": "row", "gap": 24}, "previous": {"design": 1, "size": [140, 80]}, "restart": {"design": 1, "size": [180, 80]}, "pause": {"design": 1, "size": [240, 80]}, "next": {"design": 1, "size": [140, 80]}},
	"SeekBar": {"bar": {}, "preview": {"direction": "column", "gap": 4}, "frame": {}, "picture": {}, "number": {}, "chapter": {}, "center_number": {}},
	"BookList": {"body": {"direction": "column", "gap": 24}, "cards": {"direction": "grid", "columns": 3, "gap": 32, "align": ["center", "start"]}, "card": {"direction": "column", "gap": 12, "size": [520, 420]}, "picture": {"min_size": [0, 280]}, "name": {}, "text": {}},
	"BookmarkList": {"body": {"direction": "column", "gap": 16}, "guide": {}, "cards": {"direction": "grid", "columns": 4, "gap": [16, 14]}, "card": {"direction": "column", "gap": 4, "size": [420, 166]}, "delete_card": {},
		"main": {"direction": "row", "gap": 14, "align": ["stretch", "start"]}, "picture": {"min_size": [192, 108]}, "info": {"direction": "column", "gap": 0, "grow": 1}, "name": {}, "chapter": {}, "time": {}, "text": {}},
	"Dialog": {"window": {"direction": "column", "gap": 32}, "text": {}, "buttons": {"direction": "row", "gap": 24, "align": ["center", "stretch"]}, "button": {"design": 1, "size": [240, 76]}},
	"Slides": {"page": {"direction": "column", "gap": 32, "align": ["stretch", "center"]}, "text": {}},
	"Page": {"body": {"direction": "column", "gap": 32, "align": ["stretch", "start"]}, "text": {}, "picture": {"min_size": [0, 420]}},
	"Gallery": {"cards": {"direction": "grid", "columns": 4, "gap": 24, "align": ["center", "start"]}, "card": {"direction": "column", "gap": 10, "size": [420, 300]}, "picture": {"min_size": [0, 220]}, "label": {}},
	"Encyclopedia": {"body": {"direction": "row", "gap": 32}, "index": {"direction": "column", "gap": 10}, "category": {}, "entry": {"size": [420, 68], "marks": ["", ""]}, "page": {"direction": "column", "gap": 24, "align": ["stretch", "start"], "grow": 1}, "title": {}, "picture": {"min_size": [0, 360]}, "text": {}},
	"Dropdown": {"body": {"direction": "row", "gap": 24}, "button": {"size": [720, 88]}, "submit": {"design": 1}, "list": {"direction": "column", "gap": 4}, "item": {"size": [688, 64], "marks": ["", ""]}, "timer": {"min_size": [0, 10]}},
	"Panel": {"panel": {"grow": 1}, "timer": {"min_size": [0, 10]}},
	"Form": {"form": {"direction": "column", "gap": 24, "grow": 1}, "title": {}, "questions": {"direction": "column", "gap": 40, "grow": 1, "padding": [0, 0, 24, 0]}, "text": {}, "picture": {"min_size": [0, 320]},
		"question": {"direction": "column", "gap": 14}, "label": {}, "options": {"direction": "grid", "columns": 2, "gap": [24, 14], "align": "start"}, "option": {"design": 1, "size": [700, 72]},
		"dropdown": {"design": 1, "size": [700, 76], "align_self": ["start", "center"]}, "field": {"design": 1, "size": [1000, 76], "align_self": ["start", "center"]}, "lines": {"design": 1, "size": [1424, 240], "align_self": ["start", "center"]},
		"control": {"direction": "row", "gap": 24}, "value": {"min_size": [100, 0]}, "slider": {"design": 1, "size": [700, 60], "align_self": ["start", "center"]}, "missing": {},
		"scene": {"direction": "column", "gap": 14}, "ranks": {"direction": "row", "gap": 24}, "rank": {"design": 1, "size": [320, 76]},
		"buttons": {"direction": "row", "gap": 40, "align": "center"}, "cancel": {"design": 1, "size": [320, 80]}, "back": {"design": 1, "size": [320, 80]}, "progress": {"min_size": [160, 0]}, "next": {"design": 1, "size": [320, 80]}, "timer": {"min_size": [0, 10]}},
	"FreeMap": {"card": {"direction": "column", "gap": 8, "size": [240, 72]}, "picture": {"min_size": [0, 140]}, "label": {}, "timer": {"min_size": [0, 10]}},
	"Log": {"body": {"direction": "column", "gap": 8, "align": ["stretch", "start"]}, "entry": {"direction": "column", "gap": 4}, "speaker": {}, "text": {}, "scroll_bar": SCROLL_BAR},
	"Toast": {"toasts": {"direction": "column", "gap": 12, "align": ["end", "start"]}, "toast": {"direction": "column", "min_size": [420, 72], "align": ["stretch", "center"]}, "text": {}},
	"Scene": {"body": {"direction": "column", "gap": 14}, "chapter": {}, "view": {"direction": "row", "gap": 24}, "picture": {"min_size": [480, 270]}, "text": {"grow": 1}, "control": {"direction": "row", "gap": 24}, "value": {"min_size": [100, 0]},
		"slider": {"design": 1, "size": [900, 60], "grow": 1}, "ranks": {"direction": "row", "gap": 24}, "rank": {"design": 1, "size": [320, 76]}, "timer": {"min_size": [0, 10]}},
}
# What changes when an element fills its place instead of having the size of its
# design, as in works made before the designs. By element.
const FIT_NODE := {
	"Press": {"button": {"grow": 1}},
	"HideButton": {"button": {"grow": 1}},
	"SkipButton": {"button": {"grow": 1}},
	"MenuButton": {"button": {"grow": 1}},
	"Toggle": {"option": {"grow": 1}, "submit": {"grow": 1}},
	"SettingToggle": {"option": {"grow": 1}},
	"LanguageButtons": {"options": {"direction": "row"}, "option": {"grow": 1}},
	"Slider": {"control": {"grow": 3}, "slider": {"min_size": [0, 44]}, "submit": {"grow": 1}},
	"SpeedSlider": {"control": {"gap": 24, "align": "stretch"}, "slider": {"min_size": [0, 44]}},
	"TextSpeedSlider": {"control": {"gap": 24, "align": "stretch"}, "slider": {"min_size": [0, 44]}},
	"VolumeSlider": {"control": {"gap": 24, "align": "stretch"}, "slider": {"min_size": [0, 44]}},
	"TextInput": {"field": {"grow": 3}, "submit": {"grow": 1}},
	"Gauge": {"bar": {"min_size": [0, 22], "grow": 1, "align_self": ["stretch", "center"]}},
	"Choice": {"option": {"grow": 1}},
	"Dropdown": {"button": {"grow": 3}, "submit": {"grow": 1}},
	"PlaybackButtons": {"previous": {"grow": 1}, "restart": {"grow": 1}, "pause": {"grow": 1.6}, "next": {"grow": 1}},
	"BookmarkList": {"card": {"min_size": [0, 166]}},
}

# What a part holds, from the first to the last. Its rule "order" names them in
# another order. Those it leaves out follow behind.
const ORDERS := {
	"Button": {"body": ["button", "bar"]},
	"Slider": {"body": ["control", "submit"], "control": ["submit", "icon", "value", "slider"]},
	"TextInput": {"body": ["field", "submit"]},
	"Gauge": {"body": ["name", "bar", "value"]},
	"PlaybackButtons": {"body": ["previous", "restart", "pause", "next"]},
	"SeekBar": {"preview": ["picture", "number", "chapter"]},
	"BookList": {"card": ["picture", "name", "text"]},
	"BookmarkList": {"body": ["guide", "cards"], "card": ["main", "text"], "main": ["picture", "info"], "info": ["name", "chapter", "time"]},
	"Dialog": {"window": ["text", "buttons"]},
	"Gallery": {"card": ["picture", "label"]},
	"Encyclopedia": {"body": ["index", "page"], "page": ["title", "picture", "text"]},
	"Dropdown": {"body": ["button", "submit"]},
	"Form": {"form": ["title", "questions", "missing", "buttons"], "buttons": ["cancel", "back", "progress", "next"]},
	"FreeMap": {"card": ["picture", "label"]},
	"Log": {"entry": ["speaker", "text"]},
	"Scene": {"body": ["chapter", "view", "control", "ranks"], "view": ["picture", "text"], "control": ["value", "slider"]},
}
# The states of a look, by what draws it.
const STATES := {"Button": ["normal", "hover", "pressed", "focus", "disabled"], "Toggle": ["normal", "hover", "on", "on_hover", "focus", "disabled"],
	"Label": ["normal"], "Panel": ["normal"], "Field": ["normal", "focus"], "Bar": ["track", "fill"], "ScrollBar": ["track", "handle", "handle_hover", "handle_pressed"],
	"Slider": ["track", "fill", "fill_hover", "knob", "knob_hover", "knob_disabled"]}
const BOX := ["color", "border", "border_color", "radius", "image", "slice", "tint", "text_color"]
const LOOK_FIELDS := ["font", "font_size", "padding", "text_align", "vertical_align", "text_color", "placeholder_color", "caret_color", "caret_width", "selection_color", "outline", "outline_color", "letter_spacing", "line_spacing", "knob_offset", "knob_image_size"]
# Only for a slider, for a part with a text, and for one whose text can have lines.
const OF_SLIDER := ["knob_offset", "knob_image_size"]
const OF_TEXT := ["outline", "outline_color", "letter_spacing"]
const OF_LINES := ["line_spacing", "vertical_align"]
const RULES := ["direction", "columns", "gap", "align", "align_self", "padding", "min_size", "size", "grow", "hidden", "marks", "design", "sound", "look", "order", "mark_images", "mark_size", "corner", "paused_design", "arrow", "arrow_size", "knob_zoom", "placeholder_italic"]
# Rules of a part which also count where another frame borrows it.
const LENT := ["arrow", "arrow_size", "knob_zoom", "placeholder_italic"]
# Parts which can be pressed. Their sound is a file in Assets. A part which
# another design draws has the sound of that design unless it names its own.
const PRESSED := ["Button", "Toggle", "Design", "ToggleDesign", "DropdownDesign"]
const DIRECTIONS := ["row", "column", "grid"]
const ALIGNS := ["start", "center", "end", "stretch"]

var error := ""

static func names() -> Array:
	var result := []
	for frame in DESIGNS:
		for i in DESIGNS[frame]: result.append(frame + str(i + 1))
	return result

# The frame of a design, or an empty text.
static func frame_of(name: String) -> String:
	var frame := name.left(-1)
	return frame if DESIGNS.has(frame) and name.right(1).is_valid_int() and int(name.right(1)) in range(NONE if frame in CAN_BE_NONE else 1, DESIGNS[frame] + 1) else ""

static func is_none(name: String) -> bool: return name.ends_with(str(NONE)) and not frame_of(name).is_empty()

# What such an element begins with. below: the shared designs, for the font.
static func none(below: Dictionary) -> Dictionary:
	var look := {"font_size": 40, "text_align": "center", "padding": 0, "text_color": "#ffffff00", "normal": {"color": "#ffffff00"}}
	var font: String = below.get("Button1", {}).get("button", {}).get("look", {}).get("font", "")
	if not font.is_empty(): look.font = font
	var bar := {"hidden": true, "look": {"track": {"color": "#ffffff00"}, "fill": {"color": "#ffffff00"}}}
	return {"body": {"direction": "column", "gap": 0}, "button": {"size": [360, 88], "look": look}, "bar": {"min_size": [0, 14]}.merged(bar), "timer": {"min_size": [0, 10]}.merged(bar.duplicate(true))}

# What is wrong with the changes which one element makes to its style, or nothing.
func problem_of(changes: Variant, frame: String) -> String:
	error = ""
	_check_parts(changes, frame, "designs/%s1" % frame)
	return error.trim_prefix("designs/%s1/" % frame)

static func standard() -> Dictionary:
	var result := {"designs": {}, "fit_node": FIT_NODE.duplicate(true)}
	for name in names(): result.designs[name] = PLACEMENT[frame_of(name)].duplicate(true)
	return result

# later replaces single settings of earlier, never a whole design or look.
static func merged(earlier: Dictionary, later: Dictionary) -> Dictionary:
	var result := earlier.duplicate(true)
	# A new color stands for the picture which was there.
	if later.has("color") and not later.has("image"): result.erase("image")
	for key in later:
		result[key] = merged(result[key], later[key]) if result.get(key) is Dictionary and later[key] is Dictionary else later[key]
	return result

# The settings which are lengths, for a game drawn for another size.
const LENGTHS := ["gap", "min_size", "size", "padding", "mark_size", "corner", "arrow_size", "font_size", "border", "radius", "knob_offset", "knob_image_size", "caret_width", "outline", "letter_spacing", "line_spacing"]
static func scaled(value: Variant, factor: float, key := "") -> Variant:
	if value is Dictionary:
		var result := {}
		for item in value: result[item] = scaled(value[item], factor, item)
		return result
	if key not in LENGTHS: return value
	return value.map(func(item): return item * factor) if value is Array else value * factor

# The parts of a design as an element places them.
#   fit: the entry of fit_node, or empty for the size of the design.
static func placed(design: Dictionary, designed: bool, fit: Dictionary) -> Dictionary:
	if not designed: return merged(design, fit)
	var result := design.duplicate(true)
	for part in result:
		if not result[part].has("size"): continue
		result[part].min_size = result[part].size
		result[part].grow = 0
		if not result[part].has("align_self"): result[part].align_self = "center"
	return result

# below is the style under this one.
func read(text: String, below: Dictionary) -> Dictionary:
	error = ""
	var parser := JSON.new()
	if parser.parse(text) != OK: return _fail("line %d: %s" % [parser.get_error_line(), parser.get_error_message()])
	var data: Variant = parser.data
	if not data is Dictionary: return _fail("Expected an object")
	var version: Variant = data.get("ui_version")
	if not version is float or version < 1.0: return _fail("ui_version is missing")
	if version > VERSION: return _fail("Needs a newer NOVELICA (ui_version %d)" % version)
	for key in data:
		if key not in ["ui_version", "designs", "fit_node"]: return _fail("Unknown entry: " + str(key))
		if key == "ui_version": continue
		if not data[key] is Dictionary: return _fail("%s must be an object" % key)
		for name in data[key]:
			var frame: String = (frame_of(name) if name in names() else "") if key == "designs" else ELEMENTS.get(name, "")
			if frame.is_empty(): return _fail("%s/%s: unknown name. Known are %s" % [key, name, ", ".join(names() if key == "designs" else ELEMENTS.keys())])
			_check_parts(data[key][name], frame, "%s/%s" % [key, name])
	return merged(below, {"designs": data.get("designs", {}), "fit_node": data.get("fit_node", {})}) if error.is_empty() else {}

func _fail(message: String) -> Dictionary:
	if error.is_empty(): error = message
	return {}

# Style.json as text, with one line for every state and for the rules of a part.
static func write(data: Dictionary) -> String:
	return _write(data, "") + "\n"

static func _write(value: Variant, indent: String) -> String:
	if value is float and value == floorf(value): return str(int(value))
	if value is Array: return "[%s]" % ", ".join(value.map(func(item): return _write(item, indent)))
	if not value is Dictionary: return JSON.stringify(value)
	var entries: Array = value.keys().map(func(key): return "%s: %s" % [JSON.stringify(key), _write(value[key], indent + "\t")])
	# Only what holds a look, or something larger, takes several lines.
	if indent.length() >= 3 and not value.has("look") and not value.values().any(func(item): return item is Dictionary) or entries.is_empty(): return "{%s}" % ", ".join(entries)
	return "{\n%s\n%s}" % [",\n".join(entries.map(func(entry): return indent + "\t" + entry)), indent]

func _check_parts(parts: Variant, frame: String, where: String) -> void:
	if not parts is Dictionary: _fail(where + " must be an object"); return
	for part in parts:
		var place := "%s/%s" % [where, part]
		if not PARTS[frame].has(part): _fail("%s: unknown part. Known are %s" % [place, ", ".join(PARTS[frame].keys())]); return
		if not parts[part] is Dictionary: _fail(place + " must be an object"); return
		if parts[part].has("order"): _check_order(parts[part].order, ORDERS.get(frame, {}).get(part, []), place + "/order")
		for rule in parts[part]: _check_rule(rule, parts[part][rule], PARTS[frame][part], place + "/" + rule)

func _check_order(value: Variant, known: Array, place: String) -> void:
	if known.is_empty(): _fail(place + ": this part has nothing to put in order"); return
	if not value is Array or not value.all(func(part): return part in known and value.count(part) == 1): _fail("%s must name each part once. Known are %s" % [place, ", ".join(known)])

func _check_rule(rule: String, value: Variant, kind: String, place: String) -> void:
	match rule:
		"direction":
			if value not in DIRECTIONS: _fail("%s must be one of %s" % [place, ", ".join(DIRECTIONS)])
		"columns": _whole(value, 1, 100, place)
		"design":
			if not BORROWED.has(kind): _fail(place + ": only for a part drawn by another design")
			else: _whole(value, 1, DESIGNS[BORROWED[kind][0]], place)
		"gap": _numbers(value, 2, place)
		"min_size", "size":
			if not value is Array: _fail(place + " needs 2 numbers")
			else: _numbers(value, 2, place)
		"padding": _numbers(value, 4, place)
		"grow": _number(value, place)
		"align", "align_self":
			for item in (value if value is Array else [value]):
				if item not in ALIGNS: _fail("%s must be one of %s" % [place, ", ".join(ALIGNS)])
			if value is Array and value.size() != 2: _fail(place + " needs 2 entries")
		"hidden":
			if not value is bool: _fail(place + " must be true or false")
		"marks":
			if kind != "Toggle" or not value is Array or value.size() != 2 or not value.all(func(item): return item is String): _fail(place + " needs 2 texts, for off and on")
		"mark_images":
			if kind != "Toggle" or not value is Array or value.size() != 2 or not value.all(func(item): return item is String): _fail(place + " needs 2 images, for off and on")
		"mark_size":
			if kind != "Toggle": _fail(place + ": only for a part which can be on")
			else: _number(value, place)
		"corner":
			if not place.contains("/SeekBar") or not place.ends_with("/preview/corner") or not value is Array: _fail(place + ": only 2 numbers, for the preview of the seek bar")
			else: _numbers(value, 2, place)
		"paused_design":
			if not place.contains("/PlaybackButtons") or not place.ends_with("/pause/paused_design"): _fail(place + ": only for pause")
			else: _whole(value, 1, DESIGNS.Button, place)
		"arrow":
			if not _is_dropdown(place) or not value is String: _fail(place + " must name an image, for the button of a Dropdown")
		"arrow_size":
			if not _is_dropdown(place): _fail(place + ": only for the button of a Dropdown")
			else: _number(value, place)
		"knob_zoom":
			if kind != "Slider" or place.contains("/SeekBar"): _fail(place + ": only for a slider. The seek bar has a setting of its own")
			elif not (value is float or value is int) or value < 1.0: _fail(place + " must be a number from 1")
		"placeholder_italic":
			if kind != "Field" or not value is bool: _fail(place + " must be true or false, for a field")
		"sound":
			if kind not in PRESSED or not value is String: _fail(place + " must name a sound, for a part which can be pressed")
		"order": pass
		"look": _check_look(value, kind, place)
		_: _fail("%s: unknown rule. Known are %s" % [place, ", ".join(RULES)])

static func _is_dropdown(place: String) -> bool: return place.contains("/Dropdown") and place.get_slice("/", 2) == "button"

func _check_look(look: Variant, kind: String, where: String) -> void:
	if not STATES.has(kind): _fail(where + ": this part is not drawn by itself"); return
	if not look is Dictionary: _fail(where + " must be an object"); return
	for key in look:
		var place := "%s/%s" % [where, key]
		if key in STATES[kind]:
			if not look[key] is Dictionary: _fail(place + " must be an object"); return
			for field in look[key]:
				if field == "size" and key.begins_with("knob"): _number(look[key][field], place + "/size")
				elif field not in BOX: _fail("%s: unknown setting %s" % [place, field])
				else: _field(field, look[key][field], place + "/" + field)
		elif key in OF_SLIDER and kind != "Slider" or key in OF_TEXT and kind not in ["Button", "Toggle", "Label", "Field"] or key in OF_LINES and kind != "Label": _fail(place + ": not for this part")
		elif key in LOOK_FIELDS: _field(key, look[key], place)
		else: _fail("%s: unknown setting %s" % [where, key])

func _field(field: String, value: Variant, place: String) -> void:
	if field.ends_with("color") or field == "tint":
		if not value is String or not value.is_valid_html_color(): _fail(place + " must be a color such as #ffcc00")
	elif field in ["font", "image"]:
		if not value is String or value.is_empty(): _fail(place + " must be a text")
	elif field == "text_align":
		if value not in ["start", "center", "end"]: _fail(place + " must be start, center or end")
	elif field == "vertical_align":
		if value not in ["auto", "start", "center", "end"]: _fail(place + " must be auto, start, center or end")
	elif field in ["padding", "slice", "border", "radius"]: _numbers(value, 4, place)
	elif field in ["knob_offset", "letter_spacing", "line_spacing"]:
		if not (value is float or value is int): _fail(place + " must be a number")
	else: _number(value, place)

func _whole(value: Variant, least: int, most: int, place: String) -> void:
	if not (value is float or value is int) or value != floorf(value) or value < least or value > most: _fail("%s must be a whole number from %d to %d" % [place, least, most])

func _number(value: Variant, place: String) -> void:
	if not (value is float or value is int) or value < 0: _fail(place + " must be a number from 0")

func _numbers(value: Variant, count: int, place: String) -> void:
	if value is Array:
		if value.size() != count: _fail("%s needs %d numbers" % [place, count])
		for item in value: _number(item, place)
	else: _number(value, place)
