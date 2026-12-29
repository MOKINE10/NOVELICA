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
## How the value comes when the gauge appears: Count Up runs from the least value
## to it, Shuffle shows random values first,
## and the bar rises when they stop.
@export_enum("None", "Count Up", "Shuffle") var reveal := "None":
	set(value):
		reveal = value
		notify_property_list_changed()
@export_range(0.1, 20.0, 0.1, "or_greater", "suffix:s") var reveal_seconds := 3.0
## Played when the value has come to rest.
@export var reveal_sound: AudioStream
## Shown in the editor while nothing is played, and until the variable is set.
@export var initial_value := 0.0

var _fill: ProgressBar
var _value: Label
var _snap := true
# Seconds since it has appeared.
var _age := 0.0
var _random := 0
var _step := -1
var _revealing := false

func _validate_property(property: Dictionary) -> void:
	super(property)
	if property.name in ["reveal_seconds", "reveal_sound"] and reveal == "None": property.usage &= ~PROPERTY_USAGE_EDITOR

func _notification(what: int) -> void:
	super(what)
	if what == NOTIFICATION_VISIBILITY_CHANGED and is_visible_in_tree():
		_age = 0.0
		_step = -1
		_revealing = false

func _element() -> String: return "Gauge"

# The value on its way to the real one.
func _revealed(value: Variant, delta: float) -> Variant:
	var running := _revealing
	_revealing = false
	if reveal == "None" or (Engine.is_editor_hint() and not Links.preview(self)) or not (value is int or value is float): return value
	var book := _find_book()
	if Engine.is_editor_hint():
		if not Links.Actions.layer_of(self).story_paused(): _age += delta
	elif book == null or not book.paused: _age += delta
	if _age >= reveal_seconds:
		if running and not Engine.is_editor_hint(): UiSound.play(reveal_sound, get_tree())
		return value
	_revealing = true
	if reveal == "Count Up": return Rules.number(roundf(lerpf(min_value, value, _age / reveal_seconds)))
	# Twenty numbers a second can still be read as numbers.
	if int(_age * 20.0) != _step:
		_step = int(_age * 20.0)
		_random = randi_range(ceili(min_value), maxi(ceili(min_value), floori(max_value)))
	return _random

func _build() -> void:
	if not label.is_empty(): _body.add_child(_label(label, "name"))
	_fill = _bar()
	_show_part(_fill, display != Display.VALUE)
	_body.add_child(_fill)
	_value = _label()
	_show_part(_value, display != Display.BAR)
	_body.add_child(_value)
	_snap = true

func shown_value() -> Variant:
	var segment := _playing_segment()
	var book := _find_book()
	var source: Dictionary = segment.variables if segment != null else (book.variables if book != null and not Engine.is_editor_hint() else {})
	var value: Variant = source.get(variable, initial_value)
	return Rules.number(value) if value is float and is_finite(value) else value

# Room for the longest number, so that the bar keeps its length while they change.
func _keep_width() -> void:
	var shown := _value.text
	for limit in [min_value, max_value]:
		_value.text = format.replace("{value}", str(Rules.number(limit)))
		_value.custom_minimum_size.x = maxf(_value.custom_minimum_size.x, _value.get_minimum_size().x)
	_value.text = shown

func _process(delta: float) -> void:
	if _snap and reveal != "None": _keep_width()
	var value: Variant = _revealed(shown_value(), delta)
	var text := format.replace("{value}", str(value))
	if _value.text != text: _value.text = text
	# A bar which follows random values only flickers.
	var target := 0.0 if reveal == "Shuffle" and _revealing else Rules.ratio(value, min_value, max_value)
	if _revealing and reveal == "Shuffle": _fill.value = 0.0
	_fill.value = target if _snap or smoothing <= 0.0 else lerpf(target, _fill.value, exp(-delta / smoothing))
	_snap = false

func _get_configuration_warnings() -> PackedStringArray:
	return PackedStringArray() if max_value > min_value else PackedStringArray(["Max Value must be greater than Min Value."])
