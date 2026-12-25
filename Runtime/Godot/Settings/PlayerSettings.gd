@tool
class_name NovelicaSettings
extends RefCounted
# What the person who reads or plays has chosen. There is one for the whole
# game: every Book follows it, and it also exists where there is no Book.
const Speed = preload("res://Core/Book/PlaybackSpeed.gd")
const TextSpeed = preload("res://Core/Text/TextSpeed.gd")
const INITIAL := {
	"text_speed": {"name": "novelica/settings/text_speed", "value": TextSpeed.INITIAL, "type": TYPE_FLOAT, "hint": PROPERTY_HINT_RANGE, "hint_string": "0,100,1,or_greater"},
	"speed_level": {"name": "novelica/settings/playback_speed", "value": 0, "type": TYPE_INT, "hint": PROPERTY_HINT_RANGE, "hint_string": "-3,3,1"},
	"language": {"name": "novelica/settings/language", "value": "", "type": TYPE_STRING, "hint": PROPERTY_HINT_NONE, "hint_string": ""},
}

signal language_changed(language: String)
signal speed_changed(level: int)
signal text_speed_changed(characters: float)

const HOLDER := &"novelica_settings"

# Empty for the original.
var language := "":
	set(value):
		if value == language: return
		language = value
		language_changed.emit(value)
# -3 is slowest, 0 is as authored.
var speed_level := 0:
	set(value):
		value = Speed.normalized(value)
		if value == speed_level: return
		speed_level = value
		speed_changed.emit(value)
# Characters per second in Segments which advance by Click. 0 shows them at once.
var text_speed := TextSpeed.INITIAL:
	set(value):
		value = TextSpeed.normalized(value)
		if value == text_speed: return
		text_speed = value
		text_speed_changed.emit(value)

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
	var item: Dictionary = INITIAL[setting]
	var value: Variant = ProjectSettings.get_setting(item.name, item.value)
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

# Lists the starting values in Project Settings.
static func register() -> void:
	for setting in INITIAL:
		var item: Dictionary = INITIAL[setting]
		if not ProjectSettings.has_setting(item.name): ProjectSettings.set_setting(item.name, item.value)
		ProjectSettings.set_initial_value(item.name, item.value)
		ProjectSettings.set_as_basic(item.name, true)
		ProjectSettings.add_property_info({"name": item.name, "type": item.type, "hint": item.hint, "hint_string": item.hint_string})
