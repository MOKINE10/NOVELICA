@tool
extends "res://Runtime/Godot/UI/Kit/KitControl.gd"
# Lets the player choose how large the texts and the buttons over the story are.
# Only the settings of a game show it.

const Settings = preload("res://Runtime/Godot/Settings/PlayerSettings.gd")
const ScreenFit = preload("res://Core/Layout/ScreenFit.gd")

var _slider: HSlider
var _readout: Label

# Looks like the other sliders of the settings.
func _element() -> String: return "VolumeSlider"
func _has_buttons() -> bool: return false
func _body_part() -> String: return "control"

func _build() -> void:
	_readout = _label()
	_body.add_child(_readout)
	_slider = HSlider.new()
	_slider.min_value = ScreenFit.PLAYER[0]
	_slider.max_value = ScreenFit.PLAYER[1]
	_slider.step = 5.0
	_slider.focus_mode = _screen_focus()
	_part(_slider, "slider")
	_slider.value_changed.connect(func(value):
		if not Engine.is_editor_hint(): Settings.shared().ui_scale = value
		_show(value))
	_body.add_child(_slider)
	_follow()

func _follow() -> void:
	var percent: float = 100.0 if Engine.is_editor_hint() else Settings.shared().ui_scale
	_slider.set_value_no_signal(percent)
	_show(percent)

func _show(percent: float) -> void:
	var text := "%d%%" % roundi(percent)
	if _readout.text != text: _readout.text = text

func _process(_delta: float) -> void:
	if not Engine.is_editor_hint(): _follow()
