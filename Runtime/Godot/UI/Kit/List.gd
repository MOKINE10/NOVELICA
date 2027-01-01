@tool
class_name NovelicaList
extends Container
## Places the elements below it one after the other, and scrolls what does not fit.

const Shown = preload("res://Runtime/Godot/UI/Shown.gd")

## Whether it is shown. The box in the Inspector says with what the game begins,
## and a script can read and change it at any time.
var is_shown: bool:
	get: return Shown.of(self)
	set(value): Shown.put(self, value)
signal shown_changed(value: bool)

@export_enum("Column", "Row") var direction := "Column":
	set(value):
		direction = value
		queue_sort()
@export_range(0, 200, 1, "or_greater", "suffix:px") var gap := 16.0:
	set(value):
		gap = value
		queue_sort()
## End begins with the last element, like messages on a phone, and follows new ones.
@export_enum("Start", "End") var begins_at := "Start"

const FingerScroll = preload("res://Runtime/Godot/UI/Kit/FingerScroll.gd")
const SPEED := 80.0
const BAR := 12.0
var _bar: ScrollBar
var _length := 0.0
var _at_end := true
var _touched := false
# How far the finger has moved since it came down.
var _finger := 0.0

# Always so, and never a setting of the work.
func _validate_property(property: Dictionary) -> void:
	if property.name == "clip_contents": property.usage = PROPERTY_USAGE_NONE

func _ready() -> void:
	clip_contents = true
	mouse_filter = MOUSE_FILTER_PASS
	if _bar != null: return
	_make_bar()
	if not Engine.is_editor_hint(): get_viewport().gui_focus_changed.connect(_follow)

# Keys can choose an element which is out of sight.
func _follow(control: Control) -> void:
	if not is_inside_tree() or not is_ancestor_of(control) or not _bar.visible: return
	var axis := _axis()
	var place := control.get_global_rect()
	var above: float = place.position[axis] - global_position[axis]
	var below: float = place.end[axis] - global_position[axis] - size[axis]
	if above < 0.0: scroll_by(above)
	elif below > 0.0: scroll_by(below)

func _make_bar() -> void:
	if _bar != null: _bar.queue_free()
	_bar = VScrollBar.new() if direction == "Column" else HScrollBar.new()
	_bar.top_level = false
	add_child(_bar, false, INTERNAL_MODE_BACK)
	_bar.value_changed.connect(func(_value):
		_at_end = _bar.value >= _bar.max_value - _bar.page - 1.0
		_arrange())

func _items() -> Array:
	return get_children().filter(func(child): return child is Control and child.visible and not child.top_level)

var _was_shown := true

func _notification(what: int) -> void:
	if what == NOTIFICATION_VISIBILITY_CHANGED and visible != _was_shown:
		_was_shown = visible
		if is_node_ready(): shown_changed.emit(visible)
	if what == NOTIFICATION_SORT_CHILDREN and is_node_ready(): _measure()
	elif what == NOTIFICATION_VISIBILITY_CHANGED and is_visible_in_tree(): _touched = false

func _axis() -> int: return 1 if direction == "Column" else 0

func _measure() -> void:
	if (_bar is VScrollBar) != (direction == "Column"): _make_bar()
	var axis := _axis()
	var items := _items()
	_length = gap * maxi(0, items.size() - 1)
	for item in items: _length += item.get_combined_minimum_size()[axis]
	var follow: bool = begins_at == "End" and (_at_end or not _touched)
	_bar.max_value = _length
	_bar.page = size[axis]
	_bar.visible = _length > size[axis]
	if follow: _bar.set_value_no_signal(_length)
	elif not _touched: _bar.set_value_no_signal(0.0)
	_arrange()

func _arrange() -> void:
	var axis := _axis()
	var across: float = size[1 - axis] - (BAR + 4.0 if _bar.visible else 0.0)
	var at := -roundf(_bar.value) if _bar.visible else 0.0
	for item in _items():
		var least: Vector2 = item.get_combined_minimum_size()
		var place := Vector2.ZERO
		var extent := Vector2.ZERO
		place[axis] = at
		extent[axis] = least[axis]
		extent[1 - axis] = maxf(across, least[1 - axis])
		fit_child_in_rect(item, Rect2(place, extent))
		at += least[axis] + gap
	var bar := Rect2(Vector2(size.x - BAR, 0), Vector2(BAR, size.y)) if axis == 1 else Rect2(Vector2(0, size.y - BAR), Vector2(size.x, BAR))
	fit_child_in_rect(_bar, bar)

func scroll_by(distance: float) -> void:
	_touched = true
	_bar.value += distance

func _gui_input(event: InputEvent) -> void:
	if Engine.is_editor_hint() or not _bar.visible: return
	if event is InputEventMouseButton and event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		scroll_by(SPEED * (-1.0 if event.button_index == MOUSE_BUTTON_WHEEL_UP else 1.0))
		accept_event()
	elif event is InputEventScreenTouch and event.pressed: _finger = 0.0
	elif event is InputEventScreenDrag:
		# From here on it scrolls, and the button below the finger is not pressed.
		var before := _finger
		_finger += absf(event.relative[_axis()])
		if before <= FingerScroll.SLACK and _finger > FingerScroll.SLACK: propagate_notification(NOTIFICATION_SCROLL_BEGIN)
		scroll_by(-event.relative[_axis()])
		accept_event()
	elif event is InputEventPanGesture:
		scroll_by(event.delta[_axis()] * SPEED * 0.5)
		accept_event()
