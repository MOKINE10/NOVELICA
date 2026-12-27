@tool
extends RefCounted
# Turns the elements of ui_version 1 into those of today. There a button had a
# list of actions, and a panel or a button was shown while a condition was true.
const Links = preload("res://Core/UI/UiLinks.gd")
const Formula = preload("res://Core/Interaction/Formula.gd")
# {action: [type of the button, {entry of the action: setting}]}
const BUTTONS := {"NewGame": ["StartButton", {"music_fade": "music_fade", "transition": "transition"}], "Continue": ["ContinueButton", {}], "Open": ["OpenScreenButton", {"target": "screen"}], "Back": ["BackButton", {}],
	"Title": ["TitleButton", {}], "Quit": ["QuitButton", {}], "ResetSettings": ["ResetSettingsButton", {}], "GoTo": ["SegmentButton", {"segment": "segment"}], "OpenLink": ["LinkButton", {"link": "link"}], "ShowImage": ["ImageButton", {"picture": "picture"}]}

# Events of the UI or of the screen around the elements.
var events := {}
# What has no place any more.
var lost := []
var _on_screen := false
var _all := {}
# The elements which a button opened. Only for them the story waited.
var _opened := []

# {path: element}
static func by_path(elements: Array, parent := "") -> Dictionary:
	var result := {}
	for item in elements:
		if not item is Dictionary or not item.get("name") is String: continue
		result[parent + item.name] = item
		if item.get("children") is Array: result.merge(by_path(item.children, parent + item.name + "/"))
	return result

# Until ui_version 2 a button without a style was an area.
static func areas(list: Variant) -> void:
	if not list is Array: return
	var found := by_path(list)
	for path in found:
		var settings: Variant = found[path].get("settings")
		if not settings is Dictionary or not settings.has("area"): continue
		if settings.area is bool and settings.area: settings.design = 0.0
		settings.erase("area")

func elements(list: Variant, on_screen: bool) -> Variant:
	events = {}
	lost = []
	if not list is Array: return list
	var result: Array = list.duplicate(true)
	_on_screen = on_screen
	_all = by_path(result)
	_opened = _opens()
	for path in _all: _item(path, _all[path])
	return result

func _opens() -> Array:
	var result := []
	for path in _all:
		var lists := [_all[path].get("actions")]
		var spots: Variant = _all[path].get("settings", {}).get("spots") if _all[path].get("settings") is Dictionary else null
		if spots is Array: lists.append_array(spots.map(func(spot): return spot.get("actions") if spot is Dictionary else null))
		for list in lists:
			if not list is Array: continue
			for action in list:
				if action is Dictionary and action.get("do") == "Open": result.append(action.get("target"))
	return result

# As a formula, in which a text has quotation marks.
static func _literal(value: Variant) -> String:
	return str(int(value)) if value is float and value == floorf(value) else JSON.stringify(value)

func _item(path: String, item: Dictionary) -> void:
	var condition: String = item.get("condition", "") if item.get("condition") is String else ""
	item.erase("condition")
	if not item.get("settings", {}) is Dictionary: return
	match item.get("type"):
		"Button": _button(path, item)
		"Panel": _panel(path, item, condition)
		"FreeMap": _map(path, item)
	if condition.strip_edges().is_empty(): return
	# The one who shows it now decides alone.
	if item.type in Links.PANELS: item.get_or_add("settings", {}).start_open = false
	else: item.visible = false
	var link := {"target": path, "do": "SetShown", "value": condition}
	var formula := Formula.new(condition)
	var names := formula.names()
	var around := _around(path, func(other): return other.type == "InputPanel")
	if ("page" in names or "pages" in names) and not around.is_empty(): _add(_all[around], "page_changed", link)
	if _on_screen: _tell("variables_changed", link)
	else:
		if "story_paused" in names: _tell("pause_changed", link)
		if names.any(func(name): return name not in ["story_paused", "page", "pages"]) or names.is_empty(): _tell("variables_changed", link)

func _tell(event: String, link: Dictionary) -> void: events.get_or_add(event, []).append(link.duplicate())
static func _add(item: Dictionary, event: String, link: Dictionary) -> void: item.get_or_add("events", {}).get_or_add(event, []).append(link)

# The path of the nearest element around another one.
func _around(path: String, fits: Callable) -> String:
	while path.contains("/"):
		path = path.get_base_dir()
		if fits.call(_all[path]): return path
	return ""

func _panel(path: String, item: Dictionary, condition: String) -> void:
	var settings: Dictionary = item.get_or_add("settings", {})
	var pauses: bool = settings.get("pauses_story", true)
	settings.erase("pauses_story")
	if not condition.strip_edges().is_empty():
		settings.closable = false
		settings.erase("close_after")
	elif pauses and not _on_screen and path in _opened: item.type = "StoryPanel"

func _button(path: String, item: Dictionary) -> void:
	var settings: Dictionary = item.get_or_add("settings", {})
	var needs_bookmark: Variant = settings.get("needs_bookmark", false)
	var deleting_text: Variant = settings.get("active_text", "")
	settings.erase("needs_bookmark")
	settings.erase("active_text")
	var actions: Variant = item.get("actions", [])
	item.erase("actions")
	if not actions is Array: return
	for action in actions:
		if not action is Dictionary: continue
		if action.get("do") == "PlaySound" and settings.get("press_sound") == null:
			settings.press_sound = action.get("sound")
			continue
		var found := _links(path, action)
		if not found.is_empty():
			for link in found: _add(item, "pressed", link)
			if action.do == "DeleteMode": _deleting(path, item, found[0].target, deleting_text)
			if not action.get("question", "").is_empty(): lost.append("%s: the question before %s" % [path, action.do])
		elif BUTTONS.has(action.get("do")) and item.type == "Button":
			item.type = BUTTONS[action.do][0]
			for key in BUTTONS[action.do][1]:
				if action.has(key): settings[BUTTONS[action.do][1][key]] = action[key]
			if action.do == "Open" and needs_bookmark: settings.needs_bookmark = true
			if not action.get("question", "").is_empty(): settings.question = action.question
			if not action.get("condition", "").is_empty(): lost.append("%s: the condition of %s" % [path, action.do])
		else: lost.append("%s: %s" % [path, action.get("do")])

# What an action has become, or nothing when it needs a button of its own.
func _links(path: String, action: Dictionary) -> Array:
	var link := {}
	match action.get("do"):
		"Open":
			if _all.get(action.get("target", ""), {}).get("type") not in Links.PANELS: return []
			link = {"target": action.target, "do": "Show"}
		"Close":
			var target: String = action.get("target", "")
			if target.is_empty(): target = _around(path, func(other): return other.type in ["Panel", "StoryPanel"])
			if target.is_empty(): return []
			link = {"target": target, "do": "Hide"}
		"Submit", "NextPage", "PreviousPage":
			var target := _around(path, func(other): return other.type == "InputPanel")
			if target.is_empty(): return []
			link = {"target": target, "do": action.do}
			if action.has("value"): link.value = _literal(action.value)
		"SetVariable":
			link = {"do": "SetVariable", "variable": action.get("variable", ""), "expression": action.get("expression", "")}
			if action.has("operation"): link.operation = action.operation
		"Toast": link = {"do": "ShowToast", "text": action.get("text", "")}
		"DeleteMode":
			var lists := _all.keys().filter(func(other): return _all[other].type == "BookmarkList")
			if lists.is_empty(): return []
			link = {"target": lists[0], "do": "ToggleDeleting"}
		_: return []
	if not action.get("condition", "").is_empty(): link.when = action.condition
	return [link]

# The button follows the list, which knows whether there is something to delete.
func _deleting(path: String, item: Dictionary, list: String, active: String) -> void:
	_add(_all[list], "can_delete_changed", {"target": path, "do": "SetShown", "value": "value"})
	if active.is_empty(): return
	_add(_all[list], "deleting_changed", {"target": path, "do": "SetText", "text": active, "when": "value"})
	_add(_all[list], "deleting_changed", {"target": path, "do": "SetText", "text": item.settings.get("text", ""), "when": "not value"})

func _map(path: String, item: Dictionary) -> void:
	for spot in item.get("settings", {}).get("spots", []):
		if not spot is Dictionary or not spot.has("actions"): continue
		var value: String = spot.get("value", "") if not spot.get("value", "").is_empty() else spot.get("label", "")
		for action in spot.actions:
			var found := _links(path, action)
			if found.is_empty(): lost.append("%s/%s: %s" % [path, value, action.get("do")])
			for link in found:
				link.when = "value == %s" % JSON.stringify(value) + (" and (%s)" % link.when if link.has("when") else "")
				_add(item, "spot_pressed", link)
		if not spot.actions.is_empty(): spot.answers = false
		spot.erase("actions")
