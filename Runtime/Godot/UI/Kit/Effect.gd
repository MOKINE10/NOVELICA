@tool
class_name NovelicaEffect
extends Control
## Lets the elements below it appear softly or pulse. It draws nothing itself.
const Motion = preload("res://Core/UI/UiMotion.gd")

const Shown = preload("res://Runtime/Godot/UI/Shown.gd")

## Whether it is shown. The box in the Inspector says with what the game begins,
## and a script can read and change it at any time.
var is_shown: bool:
	get: return Shown.of(self)
	set(value): Shown.put(self, value)
signal shown_changed(value: bool)

## How long the elements take to appear each time they are shown.
@export_range(0.0, 10.0, 0.05, "or_greater", "suffix:s") var appear := 0.0
## They begin to appear after this time.
@export_range(0.0, 10.0, 0.05, "or_greater", "suffix:s") var delay := 0.0
@export_group("Pulse", "pulse_")
## The strength goes from here to the other one and back. The same for both keeps it still.
@export_range(0.0, 1.0, 0.005) var pulse_from := 1.0
@export_range(0.0, 1.0, 0.005) var pulse_to := 1.0
## The time for the way there and back.
@export_range(0.1, 20.0, 0.1, "or_greater", "suffix:s") var pulse_seconds := 2.0

var _age := 0.0
var _drawn := 1.0

func _init() -> void: mouse_filter = MOUSE_FILTER_IGNORE

# Its elements are placed on the screen as if they were beside it.
func is_group() -> bool: return true

var _was_shown := true

func _notification(what: int) -> void:
	if what == NOTIFICATION_VISIBILITY_CHANGED and visible != _was_shown:
		_was_shown = visible
		if is_node_ready(): shown_changed.emit(visible)
	if what != NOTIFICATION_VISIBILITY_CHANGED or Engine.is_editor_hint() or not is_visible_in_tree(): return
	_age = 0.0
	_draw_strength()

# The strength with which the elements are drawn now.
func strength() -> float: return _drawn

func _process(delta: float) -> void:
	if Engine.is_editor_hint() or not is_visible_in_tree(): return
	_age += delta
	_draw_strength()

# Only drawn so. The color of the node stays, which the story can change.
func _draw_strength() -> void:
	_drawn = Motion.appear(_age, appear, delay) * Motion.pulse(maxf(0.0, _age - delay), pulse_from, pulse_to, pulse_seconds)
	RenderingServer.canvas_item_set_modulate(get_canvas_item(), Color(modulate, modulate.a * _drawn))
