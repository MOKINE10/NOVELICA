@tool
class_name NovelicaGauge
extends "res://Runtime/Godot/UI/Kit/KitControl.gd"
## Shows a playback variable as a bar, a value or both. It takes no input, and
## UI Controls can show, hide and fade it like other elements.

enum Display { BAR_AND_VALUE, BAR, VALUE }

@export var variable := "score"
@export var label := "":
	set(value):
		label = value
		_changed()
@export var display := Display.BAR_AND_VALUE:
	set(value):
		display = value
		_changed()
@export var min_value := 0.0:
	set(value):
		min_value = value
		update_configuration_warnings()
@export var max_value := 100.0:
	set(value):
		max_value = value
		update_configuration_warnings()
## {value} is replaced with the variable.
@export var format := "{value}"
## Time constant of the bar movement. 0 follows the variable at once.
@export_range(0.0, 2.0, 0.01, "or_greater", "suffix:s") var smoothing := 0.15
## Shown in the editor while nothing is played, and until the variable is set.
@export var initial_value := 0.0

var _fill: ProgressBar
var _value: Label
var _snap := true

func _build() -> void:
	_body.vertical = false
	if not label.is_empty(): _body.add_child(_label(label))
	_fill = _bar(&"InputBar", 22.0)
	_fill.size_flags_vertical = SIZE_SHRINK_CENTER
	_fill.visible = display != Display.VALUE
	_body.add_child(_fill)
	_value = _label()
	_value.visible = display != Display.BAR
	_body.add_child(_value)
	_snap = true

func shown_value() -> Variant:
	var segment := _playing_segment()
	var book := _find_book()
	var source: Dictionary = segment.variables if segment != null else (book.variables if book != null and not Engine.is_editor_hint() else {})
	var value: Variant = source.get(variable, initial_value)
	return Rules.number(value) if value is float and is_finite(value) else value

func _process(delta: float) -> void:
	var value: Variant = shown_value()
	var text := format.replace("{value}", str(value))
	if _value.text != text: _value.text = text
	var target := Rules.ratio(value, min_value, max_value)
	_fill.value = target if _snap or smoothing <= 0.0 else lerpf(target, _fill.value, exp(-delta / smoothing))
	_snap = false

func _get_configuration_warnings() -> PackedStringArray:
	return PackedStringArray() if max_value > min_value else PackedStringArray(["Max Value must be greater than Min Value."])
