@tool
class_name NovelicaSpeedSlider
extends "res://Runtime/Godot/UI/Kit/KitControl.gd"
## Lets the player choose one of seven playback speeds. A change takes effect
## from the next Block.

const Speed = preload("res://Core/Book/PlaybackSpeed.gd")
const Settings = preload("res://Runtime/Godot/Settings/PlayerSettings.gd")

## Names of the seven speeds, from the slowest to the fastest.
@export var names := PackedStringArray(["鬼おそ", "おそい", "おそめ", "ふつう", "はやめ", "はやい", "鬼はや"]):
	set(value):
		names = value
		_changed()

var _slider: HSlider
var _readout: Label

func _build() -> void:
	_body.vertical = true
	_readout = _label()
	_body.add_child(_readout)
	_slider = HSlider.new()
	_slider.min_value = -Speed.LIMIT
	_slider.max_value = Speed.LIMIT
	_slider.step = 1.0
	_slider.tick_count = Speed.LIMIT * 2 + 1
	_slider.ticks_on_borders = true
	_slider.custom_minimum_size.y = 44.0
	_slider.focus_mode = _screen_focus()
	_style(_slider, &"InputSlider")
	_slider.value_changed.connect(_choose)
	_body.add_child(_slider)
	_show_level(0)

func _choose(value: float) -> void:
	if not Engine.is_editor_hint(): Settings.shared().speed_level = roundi(value)
	_show_level(roundi(value))

func _show_level(level: int) -> void:
	var index := level + Speed.LIMIT
	var text := names[index] if index < names.size() else str(level)
	if _readout.text != text: _readout.text = text

func _process(_delta: float) -> void:
	if Engine.is_editor_hint(): return
	var level := Settings.shared().speed_level
	if roundi(_slider.value) == level: return
	_slider.set_value_no_signal(level)
	_show_level(level)

func _get_configuration_warnings() -> PackedStringArray:
	return PackedStringArray() if names.size() == Speed.LIMIT * 2 + 1 else PackedStringArray(["Names needs seven entries."])
