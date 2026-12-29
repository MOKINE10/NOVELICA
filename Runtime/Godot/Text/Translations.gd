@tool
extends RefCounted
# Connects one Book with its tables: Translations/<language>.csv is the working
# copy for translators, <language>.json keeps what has been taken from it.
const Localization = preload("res://Core/Text/Localization.gd")
const Inline = preload("res://Core/Text/InlineText.gd")
const Variables = preload("res://Core/Interaction/Variables.gd")
const Layout = preload("res://Core/Layout/TextLayout.gd")
const LayoutData = preload("res://Runtime/Godot/Display/LayoutData.gd")
const DialogueText = preload("res://Runtime/Godot/Display/DialogueText.gd")
const UiText = preload("res://Runtime/Godot/UI/UiText.gd")
const GodotAssets = preload("res://Runtime/Godot/Text/GodotAssets.gd")
const Calls = preload("res://Runtime/Godot/Book/Calls.gd")
const FOLDER := "Translations"

var error := ""

static func file_for(language: String) -> String:
	return "%s/%s.json" % [FOLDER, language]

static func language_of(path: String) -> String:
	var code := path.trim_prefix(FOLDER + "/").trim_suffix(".json")
	return code if path == file_for(code) and Localization.valid_language(code) else ""

static func table_path(folder: String, language: String) -> String:
	return folder.path_join(FOLDER).path_join(language + ".csv")

static func asset_key(path: String) -> String:
	return "asset:" + GodotAssets.stored_path(path)

# The picture or video of a language, or nothing when it is shared.
static func asset_path(entries: Dictionary, path: String) -> String:
	return GodotAssets.runtime_path(Localization.text(entries, asset_key(path), Localization.text(entries, "asset:" + path, "")))

# Everything that can differ between languages, in the order of the scenario.
static func items(book: Node) -> Array:
	var speakers := {}
	var seek := {}
	var messages := {}
	var texts := []
	var assets := {}
	for section in book.get_all_sections():
		for segment in section.get_segments():
			for step in segment.on_start + segment.on_end:
				if not step is Dictionary: continue
				if step.get("action") == "Show Toast": messages[step.text] = true
				if step.get("action") == "Fade" and step.get("to") == "Picture": assets[GodotAssets.runtime_path(step.picture)] = true
				if step.get("action") == "Call Segment": _arguments(book.functional_segment(step.segment), step, "%s / %s" % [section.name, section.get_path_to(segment)], texts, assets)
			_arguments(segment, {}, "%s / %s" % [section.name, section.get_path_to(segment)], texts, assets)
			for text in [segment.chapter, segment.seek_label]:
				if not Localization.blank(text): seek[text] = true
			if segment.seek_preview == "Image" and segment.seek_image != null: assets[segment.seek_image.resource_path] = true
			for block in segment.get_blocks():
				if block.bg_image != null: assets[block.bg_image.resource_path] = true
				for entry in block.objects:
					if entry == null: continue
					var speaker: String = entry.speaker if entry.kind == "main_text" else ""
					if not Localization.blank(speaker): speakers[speaker] = true
					if entry.kind in ["main_text", "sub_text"] and not Localization.blank(entry.text):
						texts.append({"key": Localization.dialogue_key(block.block_id, entry.display_name), "kind": "text", "speaker": speaker, "source": entry.text,
							"place": "%s / %s / %s" % [section.name, section.get_path_to(segment), block.name]})
					for asset in _assets(entry): assets[asset.resource_path] = true
	var result := []
	for speaker in speakers: result.append({"key": "speaker:" + speaker, "kind": "speaker", "speaker": "", "source": speaker})
	result.append_array(texts)
	for text in seek: result.append({"key": "seek:" + text, "kind": "ui", "speaker": "", "source": text})
	var ui: Node = book.get_node_or_null("UI/Root" if book.has_node("UI") else "UILayer/Root")
	if ui != null:
		result.append_array(UiText.items(ui))
		messages.merge(UiText.messages(ui))
	for text in messages:
		if not Localization.blank(text): result.append({"key": "message:" + text, "kind": "ui", "speaker": "", "source": text})
	for path in assets:
		if path.begins_with("res://") and not path.contains("::"): result.append({"key": asset_key(path), "kind": "asset", "speaker": "", "source": GodotAssets.stored_path(path)})
	return result

# What a call gives to a Functional Segment, or without a step its initial values.
static func _arguments(source: Node, step: Dictionary, place: String, texts: Array, assets: Dictionary) -> void:
	for argument in source.arguments if source != null else []:
		if not step.is_empty() and not step.get("arguments", {}).has(argument.id): continue
		var value: Variant = Calls.value_of(argument, step)
		if argument.type == "Picture" and not value.is_empty(): assets[GodotAssets.runtime_path(value)] = true
		if argument.type == "Text" and not Localization.blank(value):
			texts.append({"key": Calls.text_key(step.get("call_id", source.segment_id), argument.id), "kind": "text", "speaker": "", "source": value, "place": "%s / %s" % [place, argument.name]})

static func _assets(entry: Resource) -> Array:
	var found := []
	match entry.kind:
		"image": found = [entry.image]
		"video": found = [entry.video]
		"main_text": found = [entry.speaker_image, entry.window_image]
	return found.filter(func(asset): return asset != null)

# The Book, its files and the table together. The Book must be linked to its
# folder, because the stored file is saved with the other TXT data.
func update(book: Node, language: String, save: Callable) -> Dictionary:
	error = ""
	if not Localization.valid_language(language):
		error = "Enter a language code such as en, ko or zh_TW."
		return {}
	for other in book.translations:
		if other != language and other.to_lower() == language.to_lower():
			error = "This language already exists as " + other
			return {}
	var folder: String = book.text_data_directory
	var path := table_path(folder, language)
	var source := _read_table(path)
	if not error.is_empty(): return {}
	var core := Localization.new()
	var found := items(book)
	var former: Dictionary = book.translations
	var result := core.update(found, former.get(language, {}), source)
	if not core.error.is_empty():
		error = "%s: %s" % [path.get_file(), core.error]
		return {}
	if not _prepare_folder(folder): return {}
	var next := former.duplicate()
	next[language] = result.entries
	book.translations = next
	# Store the texts before the table which they came from is written again.
	var problem: String = save.call()
	if not problem.is_empty():
		book.translations = former
		error = problem
		return {}
	if result.csv != source and not _replace(path, result.csv): return {}
	var report: Dictionary = result.report
	report.missing = _missing(found, result.entries)
	report.overflow = _overflow(book, result.entries)
	report.places = {}
	for item in found: report.places[item.key] = "%s  %s" % [item.get("place", item.key), item.source.replace("\n", " ").left(24)]
	return report

func _read_table(path: String) -> String:
	if not FileAccess.file_exists(path): return ""
	var bytes := FileAccess.get_file_as_bytes(path)
	if FileAccess.get_open_error() != OK: error = "Cannot read " + path
	elif not _is_utf8(bytes): error = "%s is not UTF-8. Save it as \"CSV UTF-8\"." % path.get_file()
	else: return bytes.get_string_from_utf8()
	return ""

static func _is_utf8(bytes: PackedByteArray) -> bool:
	var i := 0
	while i < bytes.size():
		var first := bytes[i]
		var more := 0 if first < 0x80 else (1 if first >= 0xC2 and first < 0xE0 else (2 if first >= 0xE0 and first < 0xF0 else (3 if first >= 0xF0 and first < 0xF5 else -1)))
		if more < 0 or i + more >= bytes.size(): return false
		for j in more:
			if bytes[i + 1 + j] & 0xC0 != 0x80: return false
		i += more + 1
	return true

# Godot would import every CSV as its own kind of translation.
func _prepare_folder(folder: String) -> bool:
	var target := folder.path_join(FOLDER)
	var status := DirAccess.make_dir_recursive_absolute(target)
	var marker := target.path_join(".gdignore")
	if status == OK and not FileAccess.file_exists(marker):
		var file := FileAccess.open(marker, FileAccess.WRITE)
		if file == null: status = FileAccess.get_open_error()
	if status != OK: error = "Cannot prepare " + target
	return status == OK

func _replace(path: String, text: String) -> bool:
	var staged := path + ".novelica"
	var file := FileAccess.open(staged, FileAccess.WRITE)
	var written := file != null
	if written:
		file.store_string(text)
		written = file.get_error() == OK
		file.close()
	if not written or DirAccess.rename_absolute(staged, path) != OK:
		if FileAccess.file_exists(staged): DirAccess.remove_absolute(staged)
		error = "The translations were taken, but %s could not be written. Close it in other programs and update again." % path.get_file()
		return false
	return true

static func _missing(found: Array, entries: Dictionary) -> Array:
	var result := []
	for item in found:
		if item.kind != "asset": continue
		var path := GodotAssets.runtime_path(Localization.text(entries, item.key, ""))
		if not path.is_empty() and not ResourceLoader.exists(path): result.append(item.key)
	return result

# Dialogue which needs more lines than its window has, and more than the original.
static func _overflow(book: Node, entries: Dictionary) -> Array:
	var result := []
	var values: Dictionary = Variables.initial(book.variable_definitions)
	var label := DialogueText.new()
	for section in book.get_all_sections():
		for segment in section.get_segments():
			for block in segment.get_blocks():
				var known: Dictionary = segment.with_locals(values)
				for entry in block.objects:
					if entry == null or entry.kind != "main_text": continue
					var key := Localization.dialogue_key(block.block_id, entry.display_name)
					var text := Localization.text(entries, key, "")
					if text.is_empty(): continue
					var size := LayoutData.vector(Layout.regions(LayoutData.pair(entry.window_size), entry.font_size, entry.window_padding(), entry.speaker_font_size, entry.speaker_gap).body_size)
					if label.fits(text, entry, size, known, book.text_names()): continue
					var lines := label.get_line_count()
					if not label.fits(entry.text, entry, size, known, book.text_names()) and lines <= label.get_line_count(): continue
					result.append(key)
	label.free()
	return result
