@tool
class_name NovelicaLanguageButtons
extends "res://Runtime/Godot/UI/Kit/KitControl.gd"
## Lets the player choose the language of the story.

const Settings = preload("res://Runtime/Godot/Settings/PlayerSettings.gd")

## One language per line, as "Name | code". No code is the original language.
@export_multiline var languages := "日本語 |\nEnglish | en":
	set(value):
		languages = value
		_changed()

var _buttons := {}

func _element() -> String: return "LanguageButtons"

func _body_part() -> String: return "options"

func _build() -> void:
	_buttons.clear()
	for line in languages.split("\n", false):
		var code := line.get_slice("|", 1).strip_edges() if line.contains("|") else ""
		var button := _button(line.get_slice("|", 0).strip_edges(), "option")
		if not _designed(): button.autowrap_mode = TextServer.AUTOWRAP_OFF
		# A language is always named in itself.
		button.auto_translate_mode = AUTO_TRANSLATE_MODE_DISABLED
		button.toggle_mode = true
		button.focus_mode = _screen_focus()
		button.pressed.connect(func():
			if not Engine.is_editor_hint(): Settings.shared().language = code
			_follow())
		_body.add_child(button)
		_buttons[code] = button
	_follow()

func _follow() -> void:
	var language := "" if Engine.is_editor_hint() else Settings.shared().language
	for code in _buttons: _buttons[code].set_pressed_no_signal(code == language)

func _process(_delta: float) -> void:
	if not Engine.is_editor_hint(): _follow()
