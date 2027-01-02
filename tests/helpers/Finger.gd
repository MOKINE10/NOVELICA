extends RefCounted
# A finger on a phone: the system sends touches in the pixels of the window, and
# Godot makes the mouse events of them. Places are those of the screen of a game.
var _window: Window
var _at := Vector2.ZERO

func _init(window: Window) -> void:
	_window = window
	# Lists only scroll by dragging where there is a touchscreen.
	Input.emulate_touch_from_mouse = true

func _send(event: InputEvent, at: Vector2) -> void:
	_at = at
	event.position = _window.get_final_transform() * at
	Input.parse_input_event(event)
	Input.flush_buffered_events()

func frames(count := 4) -> void:
	for i in count: await _window.get_tree().process_frame

func down(at: Vector2) -> void:
	var touch := InputEventScreenTouch.new()
	touch.pressed = true
	_send(touch, at)
	await frames(1)

func move(to: Vector2, steps := 6) -> void:
	var from := _at
	for i in steps:
		var drag := InputEventScreenDrag.new()
		drag.relative = _window.get_final_transform().basis_xform((to - from) / steps)
		_send(drag, from + (to - from) * (i + 1) / steps)
		await frames(1)

# canceled: the system has taken the finger away, as when another app comes up.
func up(canceled := false) -> void:
	var touch := InputEventScreenTouch.new()
	touch.canceled = canceled
	_send(touch, _at)
	await frames()

# A finger never stays quite still.
func tap(at: Vector2, drift := Vector2(2, 5)) -> void:
	await down(at)
	await move(at + drift, 2)
	await up()

func drag(from: Vector2, to: Vector2) -> void:
	await down(from)
	await move(to)
	await up()

static func middle(control: Control) -> Vector2: return control.get_global_rect().get_center()

# What can be pressed inside of a node and is seen, by what it says.
static func button(inside: Node, text: String) -> Button:
	for item in inside.find_children("*", "Button", true, false):
		if item.is_visible_in_tree() and item.text == text: return item
	return null
