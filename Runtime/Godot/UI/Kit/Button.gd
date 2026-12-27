@tool
class_name NovelicaButton
extends "res://Runtime/Godot/UI/Kit/KitControl.gd"
## A button which only tells that it is pressed. What happens then is chosen
## under Events. The buttons with a function, such as NovelicaBackButton, bring
## something of their own.
const Actions = preload("res://Runtime/Godot/UI/Actions.gd")

@export var text := "ボタン":
	set(value):
		text = value
		_changed()
# Only in scenes saved before a button could be without a style.
@export_storage var area := false:
	set(value):
		if not value: return
		_was_area = true
		design = UiStyle.NONE
# The number of its style may be read after that, and does not count then.
var _was_area := false

func _ready() -> void:
	if _was_area: design = UiStyle.NONE
	_was_area = false
	super()

signal pressed
signal released

var _button_node: Button
# Asked before a press does anything, when it is set.
var allow: Callable

func _element() -> String: return "MenuButton"

func _build() -> void:
	_button_node = _button(text)
	# Where the node decides the width, a long text takes another line.
	if not _designed() and get_parent() is Container: _button_node.autowrap_mode = TextServer.AUTOWRAP_OFF
	if not _unseen(): _button_node.focus_mode = _screen_focus()
	_button_node.pressed.connect(press)
	_button_node.button_up.connect(func(): Links.tell(self, "released"))
	_body.add_child(_button_node)

# The look of a button which cannot be pressed belongs to its design.
func _update_enabled() -> void: _button_node.disabled = not enabled

func press() -> void:
	if Engine.is_editor_hint() or allow.is_valid() and not allow.call(): return
	_press()

func _press() -> void: Links.tell(self, "pressed")

# The answers it can give to an Input Panel.
func submits() -> Array:
	return events.get("pressed", []).filter(func(link): return link.do == "Submit" and not link.get("value", "").is_empty()).map(func(link): return Links.evaluate(link.value, {}))
