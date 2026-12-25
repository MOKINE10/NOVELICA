@tool
class_name NovelicaChoice
extends "res://Runtime/Godot/UI/Kit/InputControl.gd"
## Answer buttons for the Wait Input function. Place it under UILayer/Root.

## One option per line, as "Text" or "Text | Value".
@export_multiline var options := "はい | true\nいいえ | false":
	set(value):
		options = value
		_changed()
## Only for Fit Node. Otherwise the design says how the options are placed.
@export var vertical := false:
	set(value):
		vertical = value
		_changed()

func _element() -> String: return "Choice"

func _body_part() -> String: return "options"
func _fit_settings() -> Array: return ["vertical"]

func _adjust(rules: Dictionary) -> void: rules.options.direction = "column" if vertical else "row"

func _build() -> void:
	for option in Rules.options(options):
		var button := _button(option.text, "option")
		button.pressed.connect(_send.bind(option.value))
		_body.add_child(button)

func suggestions() -> Array: return Rules.options(options)
func _focus_target() -> Control: return _body.get_child(0) as Control if _body.get_child_count() > 0 else null
func _problem() -> String: return Rules.validate_options(options)
