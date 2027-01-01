@tool
class_name NovelicaSpeedSlider
extends "res://Runtime/Godot/UI/Kit/KitControl.gd"
## Lets the player choose one of seven playback speeds. A change takes effect
## from the next Block.

const Speed = preload("res://Core/Book/PlaybackSpeed.gd")
const Model = preload("res://Core/UI/SeekPreview.gd")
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

## The picture of the speed is the knob of the slider.
@export var knob_icon := false:
	set(value):
		knob_icon = value
		_changed()
## The name stands beside the slider, or below its knob and moves with it.
@export_enum("Beside", "Knob") var name_place := "Beside":
	set(value):
		name_place = value
		_changed()
## The height which takes presses, around the middle of the slider. It can be more
## than one sees, for fingers on small screens. 0 is only what one sees.
@export_range(0.0, 200.0, 1.0, "or_greater", "suffix:px") var grab_height := GrabSlider.USUAL:
	set(value):
		grab_height = value
		_changed()

# Between the knob and the name below it.
const NAME_GAP := 4.0
var _slider: HSlider
# The picture which stands for the knob.
var _knob: TextureRect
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
	_knob = null
	if hide_after > 0.0:
		_opener = _button("", "submit")
		_opener.autowrap_mode = TextServer.AUTOWRAP_OFF
		_opener.focus_mode = _screen_focus()
		_opener.add_theme_constant_override("icon_max_width", int(_frame.icon.min_size[0]))
		_opener.pressed.connect(func(): show_slider(not _slider_open))
		_body.add_child(_opener)
	else:
		if not icons.is_empty() and not knob_icon:
			_icon = _picture(null, "icon")
			_body.add_child(_icon)
		_readout = _label()
		if name_place == "Beside": _body.add_child(_readout)
	_slider = GrabSlider.make(grab_height)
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
	if knob_icon and not icons.is_empty(): _use_icons()
	if _readout != null and name_place == "Knob":
		_readout.mouse_filter = MOUSE_FILTER_IGNORE
		_slider.add_child(_readout)
	if not _slider.resized.is_connected(_follow_knob): _slider.resized.connect(_follow_knob)
	_show_level(0)
	show_slider(_opener == null or Engine.is_editor_hint())

# The slider keeps the way of its knob, which is only drawn by the picture.
func _use_icons() -> void:
	# A picture does not grow.
	if _slider.has_node("Knob"): _slider.get_node("Knob").free()
	var size_of := Vector2(_frame.icon.min_size[0], _frame.icon.min_size[1])
	var empty := GradientTexture2D.new()
	empty.width = int(size_of.x)
	empty.height = 1
	empty.gradient = Gradient.new()
	empty.gradient.colors = PackedColorArray([Color.TRANSPARENT, Color.TRANSPARENT])
	for item in ["grabber", "grabber_highlight", "grabber_disabled"]: _slider.add_theme_icon_override(item, empty)
	_knob = TextureRect.new()
	_knob.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_knob.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_knob.mouse_filter = MOUSE_FILTER_IGNORE
	_slider.add_child(_knob)
	_knob.size = size_of

func _follow_knob() -> void:
	var usual := _slider.get_theme_icon("grabber")
	var wide: float = _knob.size.x if _knob != null else float(usual.get_width())
	var high: float = _knob.size.y if _knob != null else float(usual.get_height())
	var center := Vector2(Model.knob_center(_slider.value + Speed.LIMIT, _slider.size.x, wide, Speed.LIMIT * 2), _slider.size.y * 0.5 + _slider.get_theme_constant("grabber_offset"))
	if _knob != null: _knob.position = center - _knob.size * 0.5
	if _readout == null or name_place != "Knob": return
	_readout.size = _readout.get_combined_minimum_size()
	_readout.position = center + Vector2(-_readout.size.x * 0.5, high * 0.5 + NAME_GAP)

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
	# A knob is always seen, also with fewer pictures than speeds.
	if _knob != null: _knob.texture = icons[mini(index, icons.size() - 1)]
	_readout.text = text
	_show_part(_readout, not text.is_empty() or icon == null)
	_follow_knob()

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
