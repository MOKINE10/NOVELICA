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

## One picture for each of the seven speeds, shown beside its name. An empty name
## shows the picture alone.
@export var icons: Array[Texture2D] = []:
	set(value):
		icons = value
		_changed()
## Shows only a button with the speed. A press opens the slider, which goes away
## after this time without use. 0 always shows the slider.
@export_range(0.0, 30.0, 0.1, "or_greater", "suffix:s") var hide_after := 0.0:
	set(value):
		hide_after = value
		_changed()

var _slider: HSlider
var _readout: Label
var _icon: TextureRect
var _opener: Button
var _idle := 0.0
var _slider_open := true

func _element() -> String: return "SpeedSlider"

func _body_part() -> String: return "control"

func _build() -> void:
	_readout = null
	_icon = null
	_opener = null
	if hide_after > 0.0:
		_opener = _button("", "submit")
		_opener.autowrap_mode = TextServer.AUTOWRAP_OFF
		_opener.focus_mode = _screen_focus()
		_opener.add_theme_constant_override("icon_max_width", int(_frame.icon.min_size[0]))
		_opener.pressed.connect(func(): show_slider(not _slider_open))
		_body.add_child(_opener)
	else:
		if not icons.is_empty():
			_icon = _picture(null, "icon")
			_body.add_child(_icon)
		_readout = _label()
		_body.add_child(_readout)
	_slider = HSlider.new()
	_slider.min_value = -Speed.LIMIT
	_slider.max_value = Speed.LIMIT
	_slider.step = 1.0
	_slider.tick_count = Speed.LIMIT * 2 + 1
	_slider.ticks_on_borders = true
	_slider.focus_mode = _screen_focus()
	_part(_slider, "slider")
	_slider.value_changed.connect(_choose)
	_slider.gui_input.connect(func(_event): _idle = 0.0)
	_body.add_child(_slider)
	_show_level(0)
	show_slider(_opener == null or Engine.is_editor_hint())

# Its place stays, so that the button does not move.
func show_slider(value: bool) -> void:
	_slider_open = value
	_idle = 0.0
	_slider.modulate.a = 1.0 if value else 0.0
	_slider.editable = value
	_slider.mouse_filter = MOUSE_FILTER_STOP if value else MOUSE_FILTER_IGNORE
	_slider.focus_mode = _screen_focus() if value else FOCUS_NONE

func _has_buttons() -> bool: return hide_after > 0.0

func _choose(value: float) -> void:
	_idle = 0.0
	if not Engine.is_editor_hint(): Settings.shared().speed_level = roundi(value)
	_show_level(roundi(value))

func _show_level(level: int) -> void:
	var index := level + Speed.LIMIT
	var text := _said(names[index]) if index < names.size() else str(level)
	var icon: Texture2D = icons[index] if index < icons.size() else null
	if _opener != null:
		_opener.text = text
		_opener.icon = icon
		return
	if _icon != null: _icon.texture = icon
	_readout.text = text
	_show_part(_readout, not text.is_empty() or icon == null)

func _process(delta: float) -> void:
	if Engine.is_editor_hint(): return
	if _opener != null and _slider_open:
		_idle += delta
		if _idle >= hide_after: show_slider(false)
	var level := Settings.shared().speed_level
	if roundi(_slider.value) == level: return
	_slider.set_value_no_signal(level)
	_show_level(level)

func _get_configuration_warnings() -> PackedStringArray:
	return PackedStringArray() if names.size() == Speed.LIMIT * 2 + 1 else PackedStringArray(["Names needs seven entries."])
