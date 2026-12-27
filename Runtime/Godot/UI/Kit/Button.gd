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
## Takes presses on the whole place of the node without being seen, for example
## at an edge of the screen from which a Panel comes.
@export var area := false:
	set(value):
		area = value
		_changed()

signal pressed
signal released

var _button_node: Button
# Asked before a press does anything, when it is set.
var allow: Callable

func _element() -> String: return "MenuButton"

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
	_button_node.button_up.connect(func(): Links.tell(self, "released"))
	_body.add_child(_button_node)

# The look of a button which cannot be pressed belongs to its design.
func _update_enabled() -> void: _button_node.disabled = not enabled

# Only the editor shows where an area is.
func _draw() -> void:
	if not area or not Engine.is_editor_hint(): return
	draw_rect(Rect2(Vector2.ZERO, size), Color(1, 1, 1, 0.12))
	draw_rect(Rect2(Vector2.ZERO, size), Color(1, 1, 1, 0.5), false, 2.0)

func press() -> void:
	if Engine.is_editor_hint() or allow.is_valid() and not allow.call(): return
	_press()

func _press() -> void: Links.tell(self, "pressed")

# The answers it can give to an Input Panel.
func submits() -> Array:
	return events.get("pressed", []).filter(func(link): return link.do == "Submit" and not link.get("value", "").is_empty()).map(func(link): return Links.evaluate(link.value, {}))
