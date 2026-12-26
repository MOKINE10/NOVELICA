@tool
class_name NovelicaHideButton
extends "res://Runtime/Godot/UI/Kit/KitControl.gd"
## Hides the texts and the UI, so that only the picture is left. The next click
## or key brings them back. Works below the UILayer of a Book and on a screen
## of NovelicaPlayer with the role Story.

@export var text := "隠す":
	set(value):
		text = value
		_changed()

var _button_node: Button

func _element() -> String: return "HideButton"

func _build() -> void:
	_button_node = _button(text)
	if not _designed(): _button_node.autowrap_mode = TextServer.AUTOWRAP_OFF
	# With focus, the confirm key would press it instead of reading on.
	_button_node.focus_mode = FOCUS_NONE
	_button_node.pressed.connect(press)
	_body.add_child(_button_node)

func press() -> void:
	var book := _story()
	if book != null: book.hide_interface()

func _story() -> Node:
	var book := _find_book()
	var game := _find_game()
	return book if book != null or game == null else game.book

func _process(_delta: float) -> void:
	if Engine.is_editor_hint(): return
	var book := _story()
	_button_node.disabled = book == null or not book.playing
