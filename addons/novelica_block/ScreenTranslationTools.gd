@tool
extends "res://addons/novelica_block/TranslationTools.gd"
# The same for the screens of a game. screens is the ScreenDesk.
const ScreenTranslations = preload("res://Runtime/Godot/Text/ScreenTranslations.gd")

var screens: Node

func _subject() -> String: return "game"
func _ready_to_show() -> bool: return is_instance_valid(screens) and is_instance_valid(screens.player)
func _languages() -> Array: return ScreenTranslations.languages(screens.file)
func _entries(language: String) -> Dictionary: return ScreenTranslations.new().entries(screens.file, language)
func _items() -> Array:
	var plan: Dictionary = screens._plan()
	return ScreenTranslations.ScreenTexts.items(plan) if not plan.is_empty() else []
func _folder() -> String: return ScreenTranslations.folder_of(screens.file)
func _previewed() -> String: return screens.language
func _preview(language: String) -> void: screens.language = language
func _preview_tip() -> String: return "Show the texts of Screens.json in this language. Not saved."

func update(language: String) -> bool:
	_say("")
	var plan: Dictionary = screens._plan()
	if plan.is_empty():
		_say("Correct the mistake in the screens first.", true)
		return false
	var tools := ScreenTranslations.new()
	var report := tools.update_screens(screens.file, plan, language)
	_refresh()
	if not tools.error.is_empty():
		_say(tools.error, true)
		return false
	EditorInterface.get_resource_filesystem().update_file(ScreenTranslations.stored_path(screens.file, language))
	screens.refresh()
	_say(summary(language, report), ["conflicts", "notation"].any(func(name): return not report[name].is_empty()))
	return true

func _remove(language: String) -> void:
	# Everything in it is also in the CSV file, which stays.
	var path := ScreenTranslations.stored_path(screens.file, language)
	if DirAccess.remove_absolute(path) != OK: _say("Cannot remove " + path, true); return
	EditorInterface.get_resource_filesystem().update_file(path)
	if screens.language == language: screens.language = ""
	_say("Removed %s. Add the language again to take it back from the CSV file." % language)
