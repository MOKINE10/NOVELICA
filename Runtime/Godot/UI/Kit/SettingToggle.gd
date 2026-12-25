@tool
class_name NovelicaSettingToggle
extends "res://Runtime/Godot/UI/Kit/KitControl.gd"
## One on/off button for the settings of the player: Fullscreen, or an Override
## of how objects look, such as the Quake of every Main Text.

const Settings = preload("res://Runtime/Godot/Settings/PlayerSettings.gd")
const Overrides = preload("res://Core/Block/Overrides.gd")

@export_enum("Fullscreen", "Override") var setting := "Fullscreen":
	set(value):
		setting = value
		notify_property_list_changed()
		_changed()
@export var on_text := "オン":
	set(value):
		on_text = value
		_changed()
@export var off_text := "オフ":
	set(value):
		off_text = value
		_changed()
@export_group("Override")
@export_enum("all", "main_text", "sub_text", "character", "image", "video", "general") var kind := "main_text":
	set(value):
		kind = value
		_changed()
@export var property := "quake_enabled":
	set(value):
		property = value
		_changed()
## false, true, a number, or a color such as ffcc00.
@export var value := "false":
	set(next):
		value = next
		_changed()
## The position of the button which uses the value. The other one is as authored.
@export_enum("Off", "On") var apply_when := "Off":
	set(next):
		apply_when = next
		_changed()

var _toggle: Button

func _validate_property(info: Dictionary) -> void:
	super(info)
	if info.name == "property":
		info.hint = PROPERTY_HINT_ENUM
		info.hint_string = ",".join(Overrides.PROPERTIES.keys())
	if info.name in ["kind", "property", "value", "apply_when"] and setting != "Override": info.usage &= ~PROPERTY_USAGE_EDITOR

func _element() -> String: return "SettingToggle"

func _body_part() -> String: return "options"

func _build() -> void:
	_toggle = _button("", "option")
	_toggle.toggle_mode = true
	_toggle.focus_mode = _screen_focus()
	_toggle.toggled.connect(_choose)
	_body.add_child(_toggle)
	_follow()

func _wanted() -> Variant:
	return value.trim_prefix("#") if Overrides.PROPERTIES.get(property, [""])[0] == "Color" else Rules.literal(value)

func _is_on() -> bool:
	if Engine.is_editor_hint(): return setting == "Override" and apply_when == "Off"
	var settings := Settings.shared()
	if setting == "Fullscreen": return settings.fullscreen
	return (settings.get_override(kind, property) != null) == (apply_when == "On")

func _choose(on: bool) -> void:
	if not Engine.is_editor_hint():
		var settings := Settings.shared()
		if setting == "Fullscreen": settings.fullscreen = on
		elif on != (apply_when == "On"): settings.clear_override(kind, property)
		elif not settings.set_override(kind, property, _wanted()): push_warning(settings.last_error)
	_follow()

func _follow() -> void:
	var on := _is_on()
	_toggle.set_pressed_no_signal(on)
	var marks: Array = _frame.option.marks
	var text: String = marks[1] + _said(on_text) if on else marks[0] + _said(off_text)
	if _toggle.text != text: _toggle.text = text

func _process(_delta: float) -> void:
	if not Engine.is_editor_hint(): _follow()

func _get_configuration_warnings() -> PackedStringArray:
	var problem := Overrides.problem(kind, property, _wanted()) if setting == "Override" else ""
	return PackedStringArray() if problem.is_empty() else PackedStringArray([problem])
