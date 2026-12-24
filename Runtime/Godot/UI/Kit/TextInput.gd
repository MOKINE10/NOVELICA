@tool
class_name NovelicaTextInput
extends "res://Runtime/Godot/UI/Kit/InputControl.gd"
## A text field for the Wait Input function. It answers with text or a number.

@export var placeholder := "入力してください":
	set(value):
		placeholder = value
		_changed()
@export var initial_text := "":
	set(value):
		initial_text = value
		_changed()
## 0 means no limit.
@export_range(0, 200, 1, "or_greater") var max_length := 20:
	set(value):
		max_length = value
		_changed()
## Accept numbers only and answer with a number. Full-width digits are converted.
@export var numeric := false:
	set(value):
		numeric = value
		_changed()
@export var allow_empty := false:
	set(value):
		allow_empty = value
		_changed()
@export var submit_text := "決定":
	set(value):
		submit_text = value
		_changed()

var _field: LineEdit
var _submit: Button

func _build() -> void:
	_body.vertical = false
	_field = LineEdit.new()
	_field.placeholder_text = placeholder
	_field.max_length = max_length
	_field.alignment = HORIZONTAL_ALIGNMENT_CENTER
	_field.size_flags_horizontal = SIZE_EXPAND_FILL
	_field.size_flags_vertical = SIZE_EXPAND_FILL
	_field.size_flags_stretch_ratio = 3.0
	if numeric: _field.virtual_keyboard_type = LineEdit.KEYBOARD_TYPE_NUMBER_DECIMAL
	_field.keep_editing_on_text_submit = true
	_style(_field, &"InputField")
	_field.text_changed.connect(func(_text): _refresh())
	_field.text_submitted.connect(func(_text): _send(current_value()))
	_body.add_child(_field)
	_submit = _button(submit_text)
	_submit.pressed.connect(func(): _send(current_value()))
	_body.add_child(_submit)
	_reset()

func _reset() -> void:
	_field.text = initial_text
	_refresh()

func _refresh() -> void:
	_submit.disabled = current_value() == null
	# Clicking a disabled button must not take the keyboard away from the field.
	_submit.focus_mode = FOCUS_NONE if _submit.disabled else FOCUS_ALL

func _opened() -> void: _field.edit()
func current_value() -> Variant: return Rules.text_answer(_field.text, numeric, allow_empty)
func suggestions() -> Array: return []
func _focus_target() -> Control: return _field
