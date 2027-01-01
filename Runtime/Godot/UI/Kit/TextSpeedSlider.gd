@tool
class_name NovelicaTextSpeedSlider
extends "res://Runtime/Godot/UI/Kit/KitControl.gd"
## Lets the player choose how fast texts are typed in Segments which advance by
## Click. The right end shows them at once.

const Settings = preload("res://Runtime/Godot/Settings/PlayerSettings.gd")
const STEP := 5.0

## Characters per second at the left end.
@export_range(5, 50, 5) var slowest := 5:
	set(value):
		slowest = value
		_changed()
## Characters per second just before the right end.
@export_range(10, 500, 5) var fastest := 100:
	set(value):
		fastest = value
		_changed()
## {value} is replaced with the characters per second.
@export var format := "{value} 文字/秒":
	set(value):
		format = value
		_changed()
@export var at_once_text := "一度に表示":
	set(value):
		at_once_text = value
		_changed()
## The height which takes presses, around the middle of the slider. It can be more
## than one sees, for fingers on small screens. 0 is only what one sees.
@export_range(0.0, 200.0, 1.0, "or_greater", "suffix:px") var grab_height := GrabSlider.USUAL:
	set(value):
		grab_height = value
		_changed()

var _slider: HSlider
var _readout: Label

func _element() -> String: return "TextSpeedSlider"
func _has_buttons() -> bool: return false

func _body_part() -> String: return "control"

func _build() -> void:
	_readout = _label()
	_body.add_child(_readout)
	_slider = GrabSlider.make(grab_height)
	_slider.min_value = slowest
	_slider.max_value = maxf(slowest, fastest) + STEP
	_slider.step = STEP
	_slider.focus_mode = _screen_focus()
	_part(_slider, "slider")
	_slider.set_value_no_signal(_position(_current()))
	_slider.value_changed.connect(_choose)
	_body.add_child(_slider)
	_show_speed(_current())

func _current() -> float:
	return Settings.authored_text_speed() if Engine.is_editor_hint() else Settings.shared().text_speed

func _position(speed: float) -> float:
	return _slider.max_value if speed <= 0.0 else clampf(snappedf(speed, STEP), slowest, _slider.max_value - STEP)

func _choose(value: float) -> void:
	var speed := 0.0 if value >= _slider.max_value else value
	if not Engine.is_editor_hint(): Settings.shared().text_speed = speed
	_show_speed(speed)

func _show_speed(speed: float) -> void:
	var text := _said(at_once_text) if speed <= 0.0 else _said(format).replace("{value}", str(roundi(speed)))
	if _readout.text != text: _readout.text = text

func _process(_delta: float) -> void:
	if Engine.is_editor_hint(): return
	var speed := _current()
	if not is_equal_approx(_slider.value, _position(speed)): _slider.set_value_no_signal(_position(speed))
	_show_speed(speed)

func _get_configuration_warnings() -> PackedStringArray:
	return PackedStringArray() if fastest > slowest else PackedStringArray(["Fastest must be greater than Slowest."])
