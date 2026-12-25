@tool
extends "res://Runtime/Godot/Text/Translations.gd"
# The translations of the screens of a game, beside Screens.json:
# Translations/<language>.csv is the working copy for translators, and
# <language>.json keeps what has been taken from it. The game reads the latter.
const ScreenTexts = preload("res://Core/UI/ScreenTexts.gd")

static func folder_of(screens_file: String) -> String: return screens_file.get_base_dir()
static func stored_path(screens_file: String, language: String) -> String: return folder_of(screens_file).path_join(file_for(language))

static func languages(screens_file: String) -> Array:
	var folder := folder_of(screens_file).path_join(FOLDER)
	if not DirAccess.dir_exists_absolute(folder): return []
	var result := Array(DirAccess.get_files_at(folder)).filter(func(file): return file.ends_with(".json") and Localization.valid_language(file.trim_suffix(".json"))).map(func(file): return file.trim_suffix(".json"))
	result.sort()
	return result

func entries(screens_file: String, language: String) -> Dictionary:
	error = ""
	var path := stored_path(screens_file, language)
	if language.is_empty() or not FileAccess.file_exists(path): return {}
	var core := Localization.new()
	var result := core.decode(FileAccess.get_file_as_string(path), language)
	if not core.error.is_empty(): error = "%s: %s" % [path, core.error]
	return result

# What Godot needs to show the screens in this language, or null.
func translation(screens_file: String, language: String) -> Translation:
	var found := entries(screens_file, language)
	if found.is_empty(): return null
	var result := Translation.new()
	result.locale = language
	for key in found:
		if not Localization.blank(found[key].text): result.add_message(key.trim_prefix(ScreenTexts.key("")), found[key].text)
	return result

# data: of the screens, as UiScreens gives it.
func update_screens(screens_file: String, data: Dictionary, language: String) -> Dictionary:
	error = ""
	if not Localization.valid_language(language): error = "Enter a language code such as en, ko or zh_TW."
	for other in languages(screens_file):
		if other != language and other.to_lower() == language.to_lower(): error = "This language already exists as " + other
	if not error.is_empty(): return {}
	var folder := folder_of(screens_file)
	var path := table_path(folder, language)
	var source := _read_table(path)
	if not error.is_empty(): return {}
	var stored := entries(screens_file, language)
	if not error.is_empty(): return {}
	var core := Localization.new()
	var found := ScreenTexts.items(data)
	var result := core.update(found, stored, source)
	if not core.error.is_empty():
		error = "%s: %s" % [path.get_file(), core.error]
		return {}
	DirAccess.make_dir_recursive_absolute(folder.path_join(FOLDER))
	# Godot would import the table as its own kind of translation.
	if not FileAccess.file_exists(path + ".import") and not _replace(path + ".import", "[remap]\n\nimporter=\"skip\"\n"): return {}
	# Store the texts before the table which they came from is written again.
	var text := Localization.encode(language, result.entries)
	var file := stored_path(screens_file, language)
	if (not FileAccess.file_exists(file) or FileAccess.get_file_as_string(file) != text) and not _replace(file, text): return {}
	if result.csv != source and not _replace(path, result.csv): return {}
	var report: Dictionary = result.report
	report.places = {}
	for item in found: report.places[item.key] = "%s  %s" % [item.place, item.source.replace("\n", " ").left(24)]
	return report
