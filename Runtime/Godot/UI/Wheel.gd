@tool
extends RefCounted
# Reads the wheel of a mouse and two fingers on a trackpad as single steps.
const STEP := 1.0
const REST := 300
var _way := 0.0
var _last := 0

# 1 for a step down, -1 for a step up, 0 for none.
func turned(event: InputEvent) -> int:
	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_DOWN: return 1
		if event.button_index == MOUSE_BUTTON_WHEEL_UP: return -1
	if not event is InputEventPanGesture or absf(event.delta.x) > absf(event.delta.y): return 0
	var now := Time.get_ticks_msec()
	if now - _last > REST or signf(_way) != signf(event.delta.y): _way = 0.0
	_last = now
	_way += event.delta.y
	if absf(_way) < STEP: return 0
	var step := int(signf(_way))
	_way = 0.0
	return step

# Whether something which can be scrolled lies below the mouse. It is not over
# when it has reached its end.
static func is_taken(viewport: Viewport) -> bool:
	var control := viewport.gui_get_hovered_control()
	while control != null:
		# Beside a slider the wheel is still for what lies there.
		if control.has_method("is_over") and not control.is_over():
			control = control.get_parent() as Control
			continue
		if control is ScrollContainer or control is TextEdit or control is ItemList or control is Tree or control is Range or control is NovelicaList: return true
		control = control.get_parent() as Control
	return false
