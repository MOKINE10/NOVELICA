@tool
class_name NovelicaChoice
extends "res://Runtime/Godot/UI/Kit/InputControl.gd"
## Answer buttons for the Wait Input function. Place it under UILayer/Root.

## One option per line, as "Text" or "Text | Value".
@export_multiline var options := "はい | true\nいいえ | false":
	set(value):
		options = value
		_changed()
@export var vertical := false:
	set(value):
		vertical = value
		_changed()

func _build() -> void:
	_body.vertical = vertical
	for option in Rules.options(options):
		var button := _button(option.text)
		button.pressed.connect(_send.bind(option.value))
		_body.add_child(button)

func suggestions() -> Array: return Rules.options(options)
func _focus_target() -> Control: return _body.get_child(0) as Control if _body.get_child_count() > 0 else null
func _problem() -> String: return Rules.validate_options(options)
