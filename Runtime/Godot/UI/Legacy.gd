@tool
extends RefCounted
# Turns the nodes of a scene from ui_version 1 into those of today, before any of
# them is ready. A node stays itself and only gets another script, so that what
# leads to it still does.
const Upgrade = preload("res://Core/UI/UiUpgrade.gd")
const Links = preload("res://Runtime/Godot/UI/Links.gd")
const Elements = preload("res://Runtime/Godot/UI/UiElements.gd")
const Action = preload("res://Runtime/Godot/UI/Data/UiAction.gd")
const Rules = preload("res://Core/Interaction/InputRules.gd")
const DO := {"New Game": "NewGame", "Continue": "Continue", "Open Screen": "Open", "Back": "Back", "Title": "Title", "Delete Mode": "DeleteMode", "Reset Settings": "ResetSettings", "Quit": "Quit"}

static func _is_button(node: Node) -> bool: return node.has_method("legacy_button")
static func _is_panel(node: Node) -> bool: return "pauses_story" in node
static func _spots(node: Node) -> Array: return node.spots.filter(func(spot): return spot != null and "actions" in spot) if "spots" in node else []

static func _is_old(node: Node) -> bool:
	return _is_button(node) or _is_panel(node) and (not node.condition.is_empty() or not node.pauses_story) or _spots(node).any(func(spot): return not spot.actions.is_empty())

# root: what the paths begin at. keeper: has the events of the UI or the screen.
static func upgrade(root: Node, keeper: Node, on_screen: bool) -> void:
	if root == null: return
	var nodes := root.find_children("*", "Control", true, false)
	if not nodes.any(_is_old): return
	var core := Upgrade.new()
	var found := Upgrade.by_path(core.elements(_plain(root), on_screen))
	for path in found: _apply(root.get_node(NodePath(path)), found[path], path)
	keeper.events = keeper.events.merged(Links.native(core.events, "" if on_screen else Links.ABOVE, Callable()), true)
	for item in core.lost: push_warning("%s: %s has no place in this version of NOVELICA." % [root.name, item])

# Only what the upgrade looks at. Pictures are themselves instead of their place.
static func _plain(parent: Node) -> Array:
	return parent.get_children().filter(func(child): return child is Control).map(func(node):
		var item := {"name": str(node.name), "type": "Button" if _is_button(node) else Elements.type_of(node), "children": _plain(node)}
		if _is_button(node):
			item.settings = {"text": node.text, "needs_bookmark": node.needs_bookmark and node.action == "Open Screen", "active_text": node.active_text if node.action == "Delete Mode" else ""}
			item.condition = node.condition
			item.actions = Action.entries(node.steps) if node.action == "Actions" else [{"do": DO[node.action], "target": node.screen, "question": node.question}]
		elif _is_panel(node):
			item.settings = {"pauses_story": node.pauses_story, "closable": node.closable, "close_after": node.close_after}
			item.condition = node.condition
		elif "spots" in node: item.settings = {"spots": node.spots.map(func(spot): return {"label": spot.label, "value": spot.value, "actions": Action.entries(spot.actions)} if spot != null else {})}
		return item)

static func _apply(node: Control, item: Dictionary, path: String) -> void:
	var was_button := _is_button(node)
	if was_button or item.type == "StoryPanel":
		var kept := {}
		for p in node.get_property_list():
			if p.usage & PROPERTY_USAGE_STORAGE and p.usage & PROPERTY_USAGE_SCRIPT_VARIABLE: kept[p.name] = node.get(p.name)
		node.set_script(load(Elements.KIT + Elements.SCRIPTS[item.type] + ".gd"))
		for key in kept:
			if key in node and key not in ["condition", "pauses_story"]: node.set(key, kept[key])
		if kept.get("area", false): node.area = true
	var settings: Dictionary = item.get("settings", {})
	if was_button:
		for key in settings: node.set(key, settings[key])
	elif _is_panel(node):
		if not node.condition.is_empty():
			node.closable = false
			node.close_after = 0.0
			node.start_open = false
		node.condition = ""
		node.pauses_story = true
	elif "spots" in node:
		for i in node.spots.size():
			if node.spots[i] == null or node.spots[i].actions.is_empty(): continue
			node.spots[i].answers = false
			node.spots[i].actions.clear()
	if item.get("visible") == false: node.visible = false
	if item.has("events"): node.events = node.events.merged(Links.native(item.events, path, func(picture): return picture), true)
