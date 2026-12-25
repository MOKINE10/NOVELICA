@tool
class_name NovelicaMenuButton
extends "res://Runtime/Godot/UI/Kit/KitControl.gd"
## A button of a screen of NovelicaGame. It also works below the UILayer of the
## Book, and is hidden there when the Book is played without a game.

@export var text := "はじめから":
	set(value):
		text = value
		_changed()
## New Game starts the first Book. A Book List offers all of them.
@export_enum("New Game", "Continue", "Open Screen", "Back", "Title", "Delete Mode", "Reset Settings", "Quit") var action := "New Game":
	set(value):
		action = value
		notify_property_list_changed()
		update_configuration_warnings()
## The node name of the screen to open.
@export var screen := ""
## Disabled while there is nothing to load.
@export var needs_bookmark := false
## Shown while bookmarks are being deleted. Empty keeps the text.
@export var active_text := "削除をやめる"
## Asked before the action. Empty does it at once.
@export var question := ""

var _button_node: Button

func _validate_property(property: Dictionary) -> void:
	if (property.name in ["screen", "needs_bookmark"] and action != "Open Screen") or (property.name == "active_text" and action != "Delete Mode"): property.usage &= ~PROPERTY_USAGE_EDITOR

func _build() -> void:
	_button_node = _button(text)
	_button_node.autowrap_mode = TextServer.AUTOWRAP_OFF
	_button_node.focus_mode = _screen_focus()
	_button_node.pressed.connect(press)
	_body.add_child(_button_node)
	if Engine.is_editor_hint(): return
	# A page in a browser, or an app on a phone, is closed from outside.
	if _find_game() == null or (action == "Quit" and (OS.has_feature("web") or OS.has_feature("mobile"))): hide()

func press() -> void:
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
	var game := _find_game()
	if game == null: return
	if action == "Continue" or (action == "Open Screen" and needs_bookmark): _button_node.disabled = not game.can_continue()
	elif action == "Delete Mode":
		# The place stays, so that the other buttons do not move.
		var list := _list()
		_button_node.visible = list != null and not game.in_story()
		_button_node.disabled = list == null or not list.can_delete()
		var next := active_text if list != null and list.deleting and not active_text.is_empty() else text
		if _button_node.text != next: _button_node.text = next

# The list of bookmarks on the same screen.
func _list() -> Node:
	var parent := get_parent()
	while parent != null and not parent.has_method("is_screen"): parent = parent.get_parent()
	if parent == null: return null
	for node in parent.find_children("*", "Control", true, false):
		if node.has_method("can_delete"): return node
	return null

func _get_configuration_warnings() -> PackedStringArray:
	return PackedStringArray(["Enter the name of the Screen to open."]) if action == "Open Screen" and screen.is_empty() else PackedStringArray()
