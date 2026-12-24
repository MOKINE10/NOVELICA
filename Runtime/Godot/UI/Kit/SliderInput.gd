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

var _slider: HSlider
var _readout: Label

func _build() -> void:
	_body.vertical = false
	var column := VBoxContainer.new()
	column.mouse_filter = MOUSE_FILTER_IGNORE
	column.size_flags_horizontal = SIZE_EXPAND_FILL
	column.size_flags_stretch_ratio = 3.0
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	_body.add_child(column)
	_readout = _label()
	column.add_child(_readout)
	_slider = HSlider.new()
	_slider.min_value = min_value
	_slider.max_value = maxf(min_value, max_value)
	_slider.step = step
	_slider.custom_minimum_size.y = 44.0
	_style(_slider, &"InputSlider")
	_slider.value_changed.connect(_show_value)
	column.add_child(_slider)
	var submit := _button(submit_text)
	submit.pressed.connect(func(): _send(current_value()))
	_body.add_child(submit)
	_reset()

func _reset() -> void:
	_slider.set_value_no_signal(initial_value)
	_show_value(_slider.value)

func _show_value(_value: float) -> void:
	_readout.text = format.replace("{value}", str(current_value()))

func current_value() -> Variant: return Rules.number(_slider.value)

func suggestions() -> Array:
	return [min_value, initial_value, max_value].map(func(v): return {"text": str(Rules.number(v)), "value": Rules.number(v)})

func _focus_target() -> Control: return _slider
func _problem() -> String: return "" if max_value > min_value else "Max Value must be greater than Min Value."
