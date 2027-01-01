@tool
class_name NovelicaSlider
extends "res://Runtime/Godot/UI/Kit/InputControl.gd"
## A slider which answers the Wait Input function with a number.

@export var min_value := 0.0:
	set(value):
		min_value = value
		_changed()
@export var max_value := 100.0:
	set(value):
		max_value = value
		_changed()
@export_range(0.0, 100.0, 0.001, "or_greater") var step := 1.0:
	set(value):
		step = value
		_changed()
@export var initial_value := 50.0:
	set(value):
		initial_value = value
		_changed()
## Text above the slider. {value} is replaced with the number.
@export var format := "{value}":
	set(value):
		format = value
		_changed()
@export var submit_text := "決定":
	set(value):
		submit_text = value
		_changed()
## The height which takes presses, around the middle of the slider. It can be more
## than one sees, for fingers on small screens. 0 is only what one sees.
@export_range(0.0, 200.0, 1.0, "or_greater", "suffix:px") var grab_height := GrabSlider.USUAL:
	set(value):
		grab_height = value
		_changed()

signal reached(value: float)
signal dropped(value: float)

var _slider: HSlider
var _readout: Label

func _element() -> String: return "Slider"

func _build() -> void:
	var column := _box("control")
	_body.add_child(column)
	_readout = _label()
	column.add_child(_readout)
	_slider = GrabSlider.make(grab_height)
	_slider.min_value = min_value
	_slider.max_value = maxf(min_value, max_value)
	_slider.step = step
	_part(_slider, "slider")
	_slider.value_changed.connect(_show_value)
	column.add_child(_slider)
	var submit := _button(submit_text, "submit")
	submit.pressed.connect(func(): _send(current_value()))
	_body.add_child(submit)
	_reset()

func _reset() -> void:
	_slider.set_value_no_signal(initial_value)
	_show_value(_slider.value)

func _show_value(_value: float) -> void:
	_readout.text = format.replace("{value}", str(current_value()))

func _can_be_held() -> bool: return true
func held_question() -> Dictionary: return super().merged({"type": "Slider", "min_value": min_value, "max_value": max_value}, true)
func current_value() -> Variant: return Rules.number(_slider.value)

func set_value(next: Variant) -> void:
	if next is float or next is int: _slider.value = next
	else: push_warning("%s needs a number." % name)

func add_value(by: Variant) -> void: set_value(_slider.value + by if by is float or by is int else by)

# Links to these events say at which number.
func _value_changed(before: Variant, now: Variant) -> void:
	super(before, now)
	for event in ["reached", "dropped"]:
		var up: bool = event == "reached"
		if (now > before) == up: Links.tell(self, event, now, false, func(link): return before < link.at and now >= link.at if up else before > link.at and now <= link.at)

func suggestions() -> Array:
	return [min_value, initial_value, max_value].map(func(v): return {"text": str(Rules.number(v)), "value": Rules.number(v)})

func _focus_target() -> Control: return _slider
func _problem() -> String: return "" if max_value > min_value else "Max Value must be greater than Min Value."
