@tool
extends ScrollContainer
# A long text which can also be read with keys and a controller, although there
# is nothing in it to choose.

const SPEED := 1200.0
# Also the arrows, where nothing else needs them.
var arrows := false
var _rest := 0.0

func _process(delta: float) -> void:
	if Engine.is_editor_hint() or not is_visible_in_tree(): return
	var way := float(Input.is_action_pressed("ui_page_down")) - float(Input.is_action_pressed("ui_page_up"))
	if arrows: way += Input.get_axis("ui_up", "ui_down")
	var stick := Input.get_joy_axis(0, JOY_AXIS_RIGHT_Y)
	if absf(stick) > 0.2: way += stick
	if way == 0.0:
		_rest = 0.0
		return
	# Whole pixels move, and the rest is kept for the next frame.
	_rest += clampf(way, -1.0, 1.0) * SPEED * delta
	scroll_vertical += int(_rest)
	_rest -= int(_rest)
