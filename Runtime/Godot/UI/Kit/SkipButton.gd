@tool
class_name NovelicaSkipButton
extends "res://Runtime/Godot/UI/Kit/KitControl.gd"
## Ends the video which is shown now. It appears only while that is allowed.

@export var text := "スキップ":
	set(value):
		text = value
		_changed()

var _button_node: Button

func _element() -> String: return "SkipButton"

func _build() -> void:
	_button_node = _button(text)
	if not _designed(): _button_node.autowrap_mode = TextServer.AUTOWRAP_OFF
	# With focus, the confirm key would press it as well as skip by itself.
	_button_node.focus_mode = FOCUS_NONE
	_button_node.pressed.connect(func():
		var book := _find_book()
		if book != null: book.skip_video())
	_body.add_child(_button_node)
	_update()

func _process(_delta: float) -> void:
	_update()

func _update() -> void:
	# The editor shows the button where it will be, except during a preview.
	var segment := _playing_segment()
	_body.visible = segment.can_skip_video() if segment != null else Engine.is_editor_hint()
