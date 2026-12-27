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
		notify_property_list_changed()
		_changed()
@export var allow_empty := false:
	set(value):
		allow_empty = value
		_changed()
@export var submit_text := "決定":
	set(value):
		submit_text = value
		_changed()

## More than one gives a larger field, in which Enter begins a new line.
@export_range(1, 12) var lines := 1:
	set(value):
		lines = value
		notify_property_list_changed()
		_changed()

var _field: Control
var _submit: Button
var _known := ""

# The height of one line in a larger field.
const LINE := 50.0

func _validate_property(property: Dictionary) -> void:
	super(property)
	if property.name == "lines" and numeric: property.usage &= ~PROPERTY_USAGE_EDITOR

func _element() -> String: return "TextInput"

func _build() -> void:
	_field = _text_field(placeholder, 1 if numeric else lines, max_length, numeric, "field")
	if _field is LineEdit:
		_field.alignment = HORIZONTAL_ALIGNMENT_CENTER
		_field.text_submitted.connect(func(_text): _send(current_value()))
	else: _field.custom_minimum_size.y = maxf(_field.custom_minimum_size.y, LINE * lines + 28.0)
	_field.text_changed.connect(func(_text = ""): _refresh())
	_body.add_child(_field)
	_submit = _button(submit_text, "submit")
	_submit.pressed.connect(func(): _send(current_value()))
	_body.add_child(_submit)
	_reset()

func _reset() -> void:
	_field.text = initial_text
	_refresh()

func set_value(next: Variant) -> void:
	_field.text = str(next) if next != null else ""
	_refresh()

func _tick(_delta: float) -> void: _notice_text(_field, _known)

func _refresh() -> void:
	_known = _field.text
	_submit.disabled = current_value() == null
	# Clicking a disabled button must not take the keyboard away from the field.
	_submit.focus_mode = FOCUS_NONE if _submit.disabled else FOCUS_ALL

func take_focus() -> void:
	if _field is LineEdit: _field.edit()
	else: _field.grab_focus()
func current_value() -> Variant: return Rules.text_answer(_field.text, numeric, allow_empty)
func _can_be_held() -> bool: return true
func held_question() -> Dictionary: return super().merged({"type": "Text", "numeric": numeric}, true)
func held_value() -> Variant: return _field.text
func suggestions() -> Array: return []
func _focus_target() -> Control: return _field
