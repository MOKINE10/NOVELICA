@tool
class_name NovelicaDropdown
extends "res://Runtime/Godot/UI/Kit/InputControl.gd"
## One of many options from a list, for the Wait Input function.
const DropdownBox = preload("res://Runtime/Godot/UI/Kit/DropdownBox.gd")

## One option per line, as "Text" or "Text | Value".
@export_multiline var options := "春\n夏\n秋\n冬":
	set(value):
		options = value
		_changed()
@export var placeholder := "選んでください":
	set(value):
		placeholder = value
		_changed()
@export var submit_text := "決定":
	set(value):
		submit_text = value
		_changed()

var _box_node: DropdownBox
var _submit: Button

func _element() -> String: return "Dropdown"

func _build() -> void:
	_box_node = _dropdown(Rules.options(options).map(func(item): return item.text), placeholder, "button", design_name())
	_box_node.chosen.connect(func(_i): _refresh())
	_body.add_child(_box_node)
	_submit = _button(submit_text, "submit")
	_submit.pressed.connect(func(): _send(current_value()))
	_body.add_child(_submit)
	_reset()

func _reset() -> void:
	_box_node.close()
	_box_node.selected = -1
	_refresh()

# One of the values of its options.
func set_value(next: Variant) -> void:
	var found := Rules.options(options)
	for i in found.size():
		if not Rules.same(found[i].value, next): continue
		_box_node.selected = i
		_refresh()
		return
	push_warning("%s has no option %s." % [name, next])

func _refresh() -> void:
	_submit.disabled = current_value() == null
	_submit.focus_mode = FOCUS_NONE if _submit.disabled else FOCUS_ALL

func _went() -> void: _box_node.close()

func _can_be_held() -> bool: return true
func held_question() -> Dictionary: return super().merged({"type": "Dropdown", "options": options}, true)

func current_value() -> Variant:
	return Rules.options(options)[_box_node.selected].value if _box_node.selected >= 0 else null

func suggestions() -> Array: return Rules.options(options)
func _focus_target() -> Control: return _box_node
func _problem() -> String: return Rules.validate_options(options)
