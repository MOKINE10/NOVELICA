@tool
class_name NovelicaMenuButton
extends "res://Runtime/Godot/UI/Kit/KitControl.gd"
## A button of a screen of NovelicaPlayer, or below the UILayer of the Book. With
## Actions it does what is listed there. The others need the game, and are hidden
## when the Book is played without one.
const Actions = preload("res://Runtime/Godot/UI/Actions.gd")

@export var text := "はじめから":
	set(value):
		text = value
		_changed()
## New Game starts the first Book. A Book List offers all of them.
@export_enum("New Game", "Continue", "Open Screen", "Back", "Title", "Delete Mode", "Reset Settings", "Quit", "Actions") var action := "New Game":
	set(value):
		action = value
		notify_property_list_changed()
		update_configuration_warnings()
## From top to bottom. After one which leaves the place the others are not done.
@export var steps: Array[NovelicaUiAction] = []
## Shown only while this is true. Empty always shows it.
@export var condition := ""
## The node name of the screen to open.
@export var screen := ""
## Disabled while there is nothing to load.
@export var needs_bookmark := false
## Shown while bookmarks are being deleted. Empty keeps the text.
@export var active_text := "削除をやめる"
## Asked before the action. Empty does it at once.
@export var question := ""
## Takes presses on the whole place of the node without being seen, for example
## at an edge of the screen from which a Panel comes.
@export var area := false:
	set(value):
		area = value
		_changed()

var _button_node: Button
# Asked before a press does anything, when it is set.
var allow: Callable

func _validate_property(property: Dictionary) -> void:
	super(property)
	if (property.name == "steps") != (action == "Actions") and property.name in ["steps", "question"]: property.usage &= ~PROPERTY_USAGE_EDITOR
	if (property.name in ["screen", "needs_bookmark"] and action != "Open Screen") or (property.name == "active_text" and action != "Delete Mode"): property.usage &= ~PROPERTY_USAGE_EDITOR

func _element() -> String: return "MenuButton"

# What it does, as actions of UI.json.
func entries() -> Array:
	return NovelicaUiAction.entries(steps)

# The answers it can give to an Input Panel.
func submits() -> Array:
	return entries().filter(func(item): return item.do == "Submit" and item.has("value")).map(func(item): return item.value) if action == "Actions" else []

# An area is as large as its node.
func _designed() -> bool: return super() and not area

func _build() -> void:
	if area:
		_button_node = Button.new()
		_button_node.flat = true
		_button_node.add_theme_font_size_override("font_size", 1)
		for state in ["normal", "hover", "pressed", "focus", "disabled"]: _button_node.add_theme_stylebox_override(state, StyleBoxEmpty.new())
		_button_node.set_meta(PartBox.RULES, {"grow": 1})
		_button_node.pressed.connect(func(): _sound("button"))
	else:
		_button_node = _button(text)
		# Where the node decides the width, a long text takes another line.
		if not _designed() and get_parent() is Container: _button_node.autowrap_mode = TextServer.AUTOWRAP_OFF
	_button_node.focus_mode = _screen_focus() if not area else FOCUS_NONE
	queue_redraw()
	_button_node.pressed.connect(press)
	_body.add_child(_button_node)
	if Engine.is_editor_hint(): return
	# A page in a browser, or an app on a phone, is closed from outside.
	if action == "Quit" and (OS.has_feature("web") or OS.has_feature("mobile")): hide()
	elif action == "Open Screen": _hide_unused.call_deferred()
	else: _hide_unused()

# Without a game there is nothing to do for most buttons. The Panel which one
# opens may come after the button, so that it is looked for a little later.
func _hide_unused() -> void:
	if is_inside_tree() and action != "Actions" and _find_game() == null and _panel() == null: hide()

# Only the editor shows where an area is.
func _draw() -> void:
	if not area or not Engine.is_editor_hint(): return
	draw_rect(Rect2(Vector2.ZERO, size), Color(1, 1, 1, 0.12))
	draw_rect(Rect2(Vector2.ZERO, size), Color(1, 1, 1, 0.5), false, 2.0)

# Open Screen also opens a Panel of the same UI.
func _panel() -> Node: return Actions.panel_at(self, screen) if action == "Open Screen" else null

func press() -> void:
	if allow.is_valid() and not allow.call(): return
	if action == "Actions":
		Actions.run(entries(), self)
		return
	if _panel() != null:
		Actions.run([{"do": "Open", "target": screen, "question": question}], self)
		return
	var game := _find_game()
	if game != null: game.ask(question, _run.bind(game))

func _run(game: Node) -> void:
	match action:
		"New Game": game.new_game()
		"Continue": game.continue_game()
		"Open Screen": game.open_screen(screen)
		"Back": game.back()
		"Title": game.show_title()
		"Delete Mode":
			var list := _list()
			if list != null: list.deleting = not list.deleting
		"Reset Settings": game.settings.reset()
		"Quit": game.quit()

func _process(_delta: float) -> void:
	if Engine.is_editor_hint(): return
	if not condition.strip_edges().is_empty(): _outer.visible = Actions.allowed({"condition": condition}, self)
	var game := _find_game()
	if game == null: return
	if action == "Continue" or (action == "Open Screen" and needs_bookmark): _button_node.disabled = not game.can_continue()
	elif action == "Delete Mode":
		var list := _list()
		var offered: bool = list != null and not game.in_story()
		# In a row the others move together instead.
		if get_parent() is Container: visible = offered
		else: _button_node.visible = offered
		_button_node.disabled = list == null or not list.can_delete()
		var next := active_text if list != null and list.deleting and not active_text.is_empty() else text
		if not area and _button_node.text != next: _button_node.text = next

# The list of bookmarks on the same screen.
func _list() -> Node:
	var parent := get_parent()
	while parent != null and not parent.has_method("is_screen"): parent = parent.get_parent()
	if parent == null: return null
	for node in parent.find_children("*", "Control", true, false):
		if node.has_method("can_delete"): return node
	return null

func _get_configuration_warnings() -> PackedStringArray:
	if action != "Open Screen": return PackedStringArray()
	if screen.is_empty(): return PackedStringArray(["Enter the name of the Screen to open."])
	var game := _find_game()
	if game == null or game.has_node(NodePath(screen)) or not is_inside_tree() or _panel() != null: return PackedStringArray()
	return PackedStringArray(["There is no screen named %s yet. Add it with + New Screen, or choose another one." % screen])
