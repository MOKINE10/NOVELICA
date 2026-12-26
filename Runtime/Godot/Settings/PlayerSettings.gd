@tool
class_name NovelicaSettings
extends RefCounted
# What the person who reads or plays has chosen. There is one for the whole
# game: every Book follows it, and it also exists where there is no Book.
const Speed = preload("res://Core/Book/PlaybackSpeed.gd")
const TextSpeed = preload("res://Core/Text/TextSpeed.gd")
const Overrides = preload("res://Core/Block/Overrides.gd")
const ScreenFit = preload("res://Core/Layout/ScreenFit.gd")
const Mixer = preload("res://Runtime/Godot/Audio/Mixer.gd")
const DataFile = preload("res://Runtime/Godot/Settings/DataFile.gd")
const StartLanguage = preload("res://Core/Text/StartLanguage.gd")
const PATH := "user://novelica/settings.json"
const PERCENT := {"value": 100.0, "type": TYPE_FLOAT, "hint": PROPERTY_HINT_RANGE, "hint_string": "0,100,1,suffix:%"}
const INITIAL := {
	"text_speed": {"name": "novelica/settings/text_speed", "value": TextSpeed.INITIAL, "type": TYPE_FLOAT, "hint": PROPERTY_HINT_RANGE, "hint_string": "0,100,1,or_greater"},
	"speed_level": {"name": "novelica/settings/playback_speed", "value": 0, "type": TYPE_INT, "hint": PROPERTY_HINT_RANGE, "hint_string": "-3,3,1"},
	"language": {"name": "novelica/settings/language", "value": "", "type": TYPE_STRING, "hint": PROPERTY_HINT_NONE, "hint_string": ""},
	# For "auto": first the original, last the one for all other devices.
	"auto_languages": {"name": "novelica/settings/auto_languages", "value": "ja, en", "type": TYPE_STRING, "hint": PROPERTY_HINT_NONE, "hint_string": ""},
	"volume_Master": {"name": "novelica/settings/volume_master"},
	"volume_BGM": {"name": "novelica/settings/volume_bgm"},
	"volume_Ambient": {"name": "novelica/settings/volume_ambient"},
	"volume_Voice": {"name": "novelica/settings/volume_voice"},
	"volume_SE": {"name": "novelica/settings/volume_se"},
	"volume_Video": {"name": "novelica/settings/volume_video"},
}

signal language_changed(language: String)
signal speed_changed(level: int)
signal text_speed_changed(characters: float)
signal volume_changed(kind: String, percent: float)
signal overrides_changed
signal fullscreen_changed(value: bool)
signal ui_scale_changed(percent: float)
# After every one of the above.
signal changed

const HOLDER := &"novelica_settings"

# Empty for the original.
var language := "":
	set(value):
		if value == language: return
		language = value
		language_changed.emit(value)
		_note()
# -3 is slowest, 0 is as authored.
var speed_level := 0:
	set(value):
		value = Speed.normalized(value)
		if value == speed_level: return
		speed_level = value
		speed_changed.emit(value)
		_note()
# Characters per second in Segments which advance by Click. 0 shows them at once.
var text_speed := TextSpeed.INITIAL:
	set(value):
		value = TextSpeed.normalized(value)
		if value == text_speed: return
		text_speed = value
		text_speed_changed.emit(value)
		_note()
# {kind: {property: value}}, see Core/Block/Overrides.gd.
var overrides := {}:
	set(value):
		value = Overrides.normalized(value)
		if value == overrides: return
		overrides = value
		overrides_changed.emit()
		_note()
var fullscreen := false:
	set(value):
		if value == fullscreen: return
		fullscreen = value
		if not Engine.is_editor_hint() and not _following:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if value else DisplayServer.WINDOW_MODE_WINDOWED)
		fullscreen_changed.emit(value)
		_note()
# In percent of what the author has chosen for texts and buttons.
var ui_scale := 100.0:
	set(value):
		value = clampf(value, ScreenFit.PLAYER[0], ScreenFit.PLAYER[1]) if is_finite(value) else 100.0
		if value == ui_scale: return
		ui_scale = value
		ui_scale_changed.emit(value)
		_note()
var last_error := ""
var _volumes := {}
var _path := ""
var _unsaved := false
var _loading := false
var _following := false

static func shared() -> NovelicaSettings:
	# Kept by the running game and not by the script, so that it is gone before
	# the scripts themselves are when the game ends.
	var game := Engine.get_main_loop()
	if not game.has_meta(HOLDER):
		var settings := NovelicaSettings.new()
		settings.reset()
		game.set_meta(HOLDER, settings)
	return game.get_meta(HOLDER)

# The authored starting value from Project Settings.
static func initial(setting: String) -> Variant:
	var item := _item(setting)
	var value: Variant = ProjectSettings.get_setting(item.name, item.value)
	if setting == "language" and str(value).strip_edges().to_lower() == StartLanguage.AUTO: return StartLanguage.choose(initial("auto_languages"), OS.get_locale())
	return type_convert(value, item.type)

# Segments which advance on their own always type at this speed, so that their
# length does not depend on the player.
static func authored_text_speed() -> float:
	return TextSpeed.normalized(initial("text_speed"))

func reset() -> void:
	# The editor starts with the original language, whatever the game starts with.
	language = "" if Engine.is_editor_hint() else initial("language")
	speed_level = initial("speed_level")
	text_speed = authored_text_speed()
	overrides = {}
	fullscreen = _starts_fullscreen()
	ui_scale = 100.0
	for kind in Mixer.KINDS: set_volume(kind, initial("volume_" + kind))

# The window has been changed by other means than this setting.
func follow_window() -> void:
	if DisplayServer.get_name() == "headless": return
	_following = true
	fullscreen = DisplayServer.window_get_mode() in [DisplayServer.WINDOW_MODE_FULLSCREEN, DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN]
	_following = false

static func _starts_fullscreen() -> bool:
	return not Engine.is_editor_hint() and int(ProjectSettings.get_setting("display/window/size/mode", 0)) in [DisplayServer.WINDOW_MODE_FULLSCREEN, DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN]

# Master, BGM, Ambient, Voice, SE or Video, in percent of the authored volume.
func get_volume(kind: String) -> float:
	return _volumes.get(kind, 100.0)

func set_volume(kind: String, percent: float) -> void:
	if kind not in Mixer.KINDS or not is_finite(percent): return
	percent = clampf(percent, 0.0, 100.0)
	if _volumes.get(kind) == percent: return
	_volumes[kind] = percent
	Mixer.set_volume(kind, percent)
	volume_changed.emit(kind, percent)
	_note()

# Shows one property of all objects of a kind differently, from the next Block
# on. The work itself, its timing and its files stay as they are.
func set_override(kind: String, property: String, value: Variant) -> bool:
	if value is Color: value = value.to_html()
	last_error = Overrides.problem(kind, property, value)
	if not last_error.is_empty(): return false
	overrides = Overrides.set_value(overrides, kind, property, value)
	return true

func clear_override(kind: String, property: String) -> void:
	overrides = Overrides.clear(overrides, kind, property)

# Null when nothing is overridden.
func get_override(kind: String, property: String) -> Variant:
	return overrides.get(kind, {}).get(property)

# Only what differs from the start, so that others follow an updated game.
func capture() -> Dictionary:
	var result := {"version": 1}
	for setting in ["text_speed", "speed_level", "language"]:
		if get(setting) != initial(setting): result[setting] = get(setting)
	if fullscreen != _starts_fullscreen(): result.fullscreen = fullscreen
	if ui_scale != 100.0: result.ui_scale = ui_scale
	var volumes := {}
	for kind in Mixer.KINDS:
		if get_volume(kind) != initial("volume_" + kind): volumes[kind] = get_volume(kind)
	if not volumes.is_empty(): result.volumes = volumes
	if not overrides.is_empty(): result.overrides = overrides.duplicate(true)
	return result

# Leaves out whatever a damaged or foreign file has wrong.
func restore(data: Dictionary) -> void:
	reset()
	for setting in ["text_speed", "speed_level"]:
		if data.get(setting) is float or data.get(setting) is int: set(setting, type_convert(data[setting], typeof(get(setting))))
	if data.get("language") is String: language = data.language
	if data.get("fullscreen") is bool: fullscreen = data.fullscreen
	if data.get("ui_scale") is float or data.get("ui_scale") is int: ui_scale = data.ui_scale
	if data.get("volumes") is Dictionary:
		for kind in data.volumes:
			if data.volumes[kind] is float or data.volumes[kind] is int: set_volume(kind, data.volumes[kind])
	overrides = Overrides.normalized(data.get("overrides"))

# Reads the choices of the last time and saves every change from now on.
# NovelicaPlayer calls it. A game with a Book alone may call it as well.
func keep(path := PATH) -> void:
	if Engine.is_editor_hint(): return
	flush()
	_path = path
	_loading = true
	restore(DataFile.read(path))
	_loading = false
	var root: Window = Engine.get_main_loop().root
	if not root.tree_exiting.is_connected(flush): root.tree_exiting.connect(flush)

func _note() -> void:
	changed.emit()
	if _path.is_empty() or _loading or _unsaved: return
	_unsaved = true
	# A slider changes many times in a row.
	Engine.get_main_loop().create_timer(0.5).timeout.connect(flush)

func flush() -> void:
	if not _unsaved: return
	_unsaved = false
	DataFile.write(_path, capture())

static func _item(setting: String) -> Dictionary:
	return INITIAL[setting].merged(PERCENT)

# Lists the starting values in Project Settings.
static func register() -> void:
	for setting in INITIAL:
		var item := _item(setting)
		if not ProjectSettings.has_setting(item.name): ProjectSettings.set_setting(item.name, item.value)
		ProjectSettings.set_initial_value(item.name, item.value)
		ProjectSettings.set_as_basic(item.name, true)
		ProjectSettings.add_property_info({"name": item.name, "type": item.type, "hint": item.hint, "hint_string": item.hint_string})
