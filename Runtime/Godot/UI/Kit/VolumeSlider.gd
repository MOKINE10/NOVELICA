@tool
class_name NovelicaVolumeSlider
extends "res://Runtime/Godot/UI/Kit/KitControl.gd"
## Lets the player choose the volume of the whole game or of one kind of sound.

const Settings = preload("res://Runtime/Godot/Settings/PlayerSettings.gd")

@export_enum("Master", "BGM", "Ambient", "Voice", "SE", "Video") var kind := "Master"
## {value} is replaced with the volume in percent.
@export var format := "{value}%":
	set(value):
		format = value
		_changed()

var _slider: HSlider
var _readout: Label

func _element() -> String: return "VolumeSlider"
func _has_buttons() -> bool: return false

func _body_part() -> String: return "control"

func _build() -> void:
	_readout = _label()
	_body.add_child(_readout)
	_slider = HSlider.new()
	_slider.max_value = 100.0
	_slider.step = 5.0
	_slider.focus_mode = _screen_focus()
	_part(_slider, "slider")
	_slider.value_changed.connect(func(value):
		if not Engine.is_editor_hint(): Settings.shared().set_volume(kind, value)
		_show_volume(value))
	_body.add_child(_slider)
	_follow()

func _follow() -> void:
	var volume: float = Settings.initial("volume_" + kind) if Engine.is_editor_hint() else Settings.shared().get_volume(kind)
	_slider.set_value_no_signal(volume)
	_show_volume(volume)

func _show_volume(volume: float) -> void:
	var text := format.replace("{value}", str(roundi(volume)))
	if _readout.text != text: _readout.text = text

func _process(_delta: float) -> void:
	if not Engine.is_editor_hint(): _follow()
