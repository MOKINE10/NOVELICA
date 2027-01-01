@tool
extends HSlider
# A slider which also takes presses a little above, below and beside itself, so
# that a finger finds it on a small screen. It looks as before.
const USUAL := 48.0

# The height of the place which takes presses, around the middle of the slider.
var grab := USUAL

static func make(height := USUAL) -> HSlider:
	var slider := new()
	slider.grab = height
	return slider

# The whole length takes presses already. Beside it there is only room for a
# finger on the knob at either end.
static func place(slider: Control, height: float) -> Rect2:
	var own := Rect2(Vector2.ZERO, slider.size)
	if height <= 0.0: return own
	var more := maxf(0.0, height - own.size.y) * 0.5
	return own.grow_individual(height * 0.5, more, height * 0.5, more)

# Whether the mouse is over what one sees of it.
func is_over() -> bool: return Rect2(Vector2.ZERO, size).has_point(get_local_mouse_position())

func _has_point(point: Vector2) -> bool:
	if Rect2(Vector2.ZERO, size).has_point(point): return true
	if Engine.is_editor_hint() or not editable or not place(self, grab).has_point(point): return false
	var top: Node = self
	while top.get_parent() is CanvasItem: top = top.get_parent()
	var at := get_global_transform() * point
	return not _taken(top.get_parent() if top.get_parent() is CanvasLayer else top, at, _distance(self, at))

static func _distance(control: Control, at: Vector2) -> float:
	var transform := control.get_global_transform()
	return at.distance_to(transform * (transform.affine_inverse() * at).clamp(Vector2.ZERO, control.size))

# Buttons and fields keep their own place, and the nearer of two sliders answers.
func _taken(node: Node, at: Vector2, distance: float) -> bool:
	if node is CanvasItem and not node.visible: return false
	if node is Control:
		var inside := Rect2(Vector2.ZERO, node.size).has_point(node.get_global_transform().affine_inverse() * at)
		if node.clip_contents and not inside: return false
		if node != self and (node is BaseButton or node is Range or node is LineEdit or node is TextEdit) and node.get_mouse_filter_with_override() != MOUSE_FILTER_IGNORE:
			if inside: return true
			if node.get_script() == get_script() and node.editable and _distance(node, at) < distance and place(node, node.grab).has_point(node.get_global_transform().affine_inverse() * at): return true
	# What the parts of NOVELICA are made of is internal.
	for child in node.get_children(true):
		if child is CanvasItem and _taken(child, at, distance): return true
	return false

# Only over the slider itself does the wheel change it, as before.
func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]: scrollable = Rect2(Vector2.ZERO, size).has_point(event.position)
