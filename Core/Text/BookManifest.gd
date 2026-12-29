@tool
extends RefCounted

const Parser = preload("res://Core/Text/ScenarioParser.gd")
const CharacterData = preload("res://Core/Text/CharacterData.gd")
const BookModel = preload("res://Core/Book/BookModel.gd")
const VariableFile = preload("res://Core/Text/VariableFile.gd")
const VERSION := 1
const TRANSIENT := ["play_trigger", "reset_trigger", "text_data_directory",
	"text_subdirectory", "text_window_defaults", "sync_text_on_save", "character_database", "variable_source", "translations"]
# Removed settings. Older works still list them.
const RETIRED := ["auto_advance"]
const FILES := ["Book.json", "Direction/Blocks.json", "Database/Windows.json", "Database/Characters.json", "UI.tscn"]

# The UI of the Book lies beside its Sections, formerly as UILayer.
const FUNCTIONAL := "Functional"
const RESERVED := ["UI", "UILayer", FUNCTIONAL]

var error := ""
var line_number := 0

func fail(message: String) -> void:
	if error.is_empty(): error = message

# Book.json without what it no longer needs to say. Works with such leftovers
# are read as they are and need no new save.
static func current(manifest: Variant) -> Variant:
	if not manifest is Dictionary: return manifest
	var holders := [manifest.get("book")]
	if manifest.get("sections") is Array:
		for section in manifest.sections: holders.append(section.get("properties") if section is Dictionary else null)
	for holder in holders:
		if holder is Dictionary:
			for key in RETIRED: holder.erase(key)
	return manifest

func json(text: String, file: String) -> Variant:
	var parser := JSON.new()
	if parser.parse(text) != OK:
		fail("%s:%d: %s" % [file, parser.get_error_line(), parser.get_error_message()])
		return null
	return parser.data

static func scenario_path(section_name: String) -> String:
	var filename := section_name.validate_filename().strip_edges()
	while filename.ends_with(".") or filename.ends_with(" "): filename = filename.left(-1)
	if filename.is_empty(): filename = "Section"
	var stem := filename.get_slice(".", 0).to_upper()
	if stem in ["CON", "PRN", "AUX", "NUL", "COM1", "COM2", "COM3", "COM4", "COM5", "COM6", "COM7", "COM8", "COM9",
			"LPT1", "LPT2", "LPT3", "LPT4", "LPT5", "LPT6", "LPT7", "LPT8", "LPT9"]:
		filename = "_" + filename
	return "%s.txt" % filename

static func safe_relative(path: String) -> bool:
	return not path.is_empty() and not path.is_absolute_path() and not path.contains(":") and not path.contains("\\") and ".." not in path.split("/")

# Discover managed files without opening any of them or decoding their contents.
func paths(text: String, file: String) -> Array:
	error = ""
	var manifest: Variant = json(text, file)
	if not manifest is Dictionary or not manifest.get("sections") is Array:
		fail("Invalid Book.json.")
		return []
	return _paths(manifest)

func _paths(manifest: Dictionary) -> Array:
	var result := FILES.duplicate()
	if not manifest.get("functional", []) is Array:
		fail("Malformed Functional Segments.")
		return []
	for section in manifest.sections + manifest.get("functional", []):
		if not section is Dictionary or not section.get("scenario") is String or not safe_relative(section.scenario):
			fail("Invalid scenario path.")
			return []
		if section.scenario in result:
			fail("Duplicate scenario path: " + section.scenario)
			return []
		result.append(section.scenario)
	return result

func _validate_details(details: Dictionary, windows: Dictionary) -> String:
	for id in details:
		var item: Variant = details[id]
		if not item is Dictionary or not item.get("properties", {}) is Dictionary or not item.get("objects", {}) is Dictionary or not item.get("inspector_order", []) is Array:
			return "Direction/Blocks.json: malformed Block " + id
		for label in item.get("objects", {}):
			if not item.objects[label] is Dictionary: return "Malformed object details: " + label
		for key in item.get("properties", {}):
			if key in ["objects", "block_id", "inspector_order"] or key in TRANSIENT: return "Reserved Block detail property: " + key
	for label in windows:
		if not windows[label] is Dictionary: return "Invalid window defaults: " + label
		for key in windows[label]:
			if key not in Parser.WINDOW_STATIC: return "Window defaults must be static: " + key
	return ""

# TXT owns hierarchy and order. Segment settings are local to this Section,
# while a Block keeps its detail even if moved between Sections.
func parse_section(text: String, source: String, ids: Dictionary, settings: Dictionary, details: Dictionary, windows: Dictionary = {}) -> Dictionary:
	error = ""
	var parser := Parser.new()
	parser.used_ids = ids
	var segments := parser.parse(text, source, windows)
	line_number = parser.line_number
	if not parser.error.is_empty():
		fail(parser.error)
		return {}
	for segment in segments:
		# A copy starts with what the original has.
		var key: String = segment.get("copy_of", segment.id)
		var values: Variant = settings.get(key, {}) if not key.is_empty() else {}
		if not values is Dictionary:
			fail("Malformed Segment metadata: " + segment.id)
			return {}
		segment["properties"] = values.duplicate(segment.has("copy_of"))
		segment.properties.erase("segment_id")
		for block in segment.blocks:
			key = block.get("copy_of", block.id)
			block["detail"] = details.get(key, {}) if not key.is_empty() else {}
			if block.has("copy_of"): block.detail = block.detail.duplicate(true)
	var result := {"segments": segments, "source": source, "end_line": parser.line_number}
	if parser.structure.size() != segments.size(): result.structure = parser.structure
	return result

# Build the complete ordered hierarchy before the adapter decodes Resources.
# All explicit IDs share one registry. The host allocates omitted IDs, and those
# which another part has already.
func parse(files: Dictionary, folder := "") -> Dictionary:
	error = ""
	var manifest: Variant = current(json(files.get("Book.json", ""), folder.path_join("Book.json")))
	var details: Variant = json(files.get("Direction/Blocks.json", ""), folder.path_join("Direction/Blocks.json"))
	var windows: Variant = json(files.get("Database/Windows.json", ""), folder.path_join("Database/Windows.json"))
	var characters: Variant = json(files.get("Database/Characters.json", ""), folder.path_join("Database/Characters.json"))
	if not error.is_empty(): return {}
	if (not manifest is Dictionary or manifest.get("schema_version") not in [VERSION, float(VERSION)]
			or not manifest.get("sections") is Array or not manifest.get("book") is Dictionary
			or not details is Dictionary or not windows is Dictionary):
		fail("Unsupported or malformed Book text schema.")
		return {}
	var validation := _validate_details(details, windows)
	if not validation.is_empty():
		fail(validation)
		return {}
	if _paths(manifest).is_empty(): return {}
	var catalog := CharacterData.parse(characters)
	if catalog.has("error"):
		fail(catalog.error)
		return {}
	var book: Dictionary = manifest.book
	if files.has(VariableFile.PATH):
		var variables := VariableFile.new()
		book.variable_definitions = variables.parse(files[VariableFile.PATH])
		if not variables.error.is_empty():
			fail(folder.path_join(variables.error))
			return {}
	for key in ["book_id", "first_section_id"]:
		if not book.get(key, "") is String:
			fail("Invalid property type: " + key)
			return {}
	var ids := {}
	if book.has("book_id"): ids[book.book_id] = true
	var names := {}
	var section_ids := {}
	var sections := []
	# Routes lead to Sections, so these keep their IDs before what is in the TXT.
	for data in manifest.sections:
		var id: Variant = data.properties.get("section_id") if data.get("properties") is Dictionary else null
		if id is String and not id.is_empty(): ids[id] = true
	for data in manifest.sections:
		if not data.get("properties") is Dictionary or not data.get("segments", {}) is Dictionary or not data.get("name") is String or not files.get(data.scenario) is String:
			fail("Malformed Section metadata.")
			return {}
		if data.name.is_empty() or str(data.name).validate_node_name() != data.name or names.has(data.name) or data.name in RESERVED:
			fail("Invalid or duplicate Section name: " + data.name)
			return {}
		names[data.name] = true
		var properties: Dictionary = data.properties
		# The host gives a new ID to a Section which has that of an earlier one.
		if properties.get("section_id") is String and (properties.section_id.is_empty() or section_ids.has(properties.section_id) or properties.section_id == book.get("book_id")):
			properties = properties.duplicate()
			properties.erase("section_id")
		for key in ["section_id", "next_section_id"]:
			if not properties.get(key, "") is String:
				fail("Invalid property type: " + key)
				return {}
		if properties.has("section_id"):
			var id: String = properties.section_id
			section_ids[id] = true
		var section := parse_section(files[data.scenario], folder.path_join(data.scenario), ids, data.get("segments", {}), details, windows)
		if not error.is_empty(): return {}
		section["name"] = data.name
		section["scenario"] = data.scenario
		section["properties"] = properties
		section["next_section_id"] = properties.get("next_section_id", "")
		sections.append(section)
	var functional := []
	names = {}
	for data in manifest.get("functional", []):
		if not data.get("name") is String or data.name.is_empty() or str(data.name).validate_node_name() != data.name or names.has(data.name) or not data.get("properties", {}) is Dictionary or not data.get("segment_id") is String or not files.get(data.scenario) is String:
			fail("Malformed Functional Segment: " + str(data.get("name")))
			return {}
		names[data.name] = true
		var record := parse_section(files[data.scenario], folder.path_join(data.scenario), ids, {data.segment_id: data.get("properties", {})}, details, windows)
		if not error.is_empty(): return {}
		if record.segments.size() != 1 or record.has("structure"):
			fail("%s must have one Segment." % data.scenario)
			return {}
		record.name = data.name
		functional.append(record)
	validation = BookModel.validate_routes(book.get("first_section_id", ""), sections, section_ids)
	if not validation.is_empty():
		fail(validation)
		return {}
	return {"book": book, "sections": sections, "functional": functional, "used_ids": ids, "windows": windows,
		"characters": characters, "catalog": catalog}

# Inverse mapping for export. The caller captures properties in tree order.
func build(book: Dictionary, sections: Array, functional: Array = []) -> Dictionary:
	error = ""
	if not book.has("book_id"):
		fail("Missing Book ID.")
		return {}
	var ids := {book.book_id: true}
	var paths_seen := {}
	var records := []
	var details := {}
	for section in sections:
		if not _register(ids, section.properties.get("section_id", "")): return {}
		var settings := {}
		for segment in section.segments:
			if not _register(ids, segment.id): return {}
			settings[segment.id] = segment.properties.merged({"segment_id": segment.id}, true)
			for block in segment.blocks:
				if not _register(ids, block.id): return {}
				details[block.id] = block.detail
		var path := scenario_path(section.name)
		if paths_seen.has(path.to_lower()):
			fail("Section names produce the same TXT filename: %s. Rename one of the Sections." % path)
			return {}
		paths_seen[path.to_lower()] = true
		records.append({"name": section.name, "properties": section.properties, "segments": settings, "scenario": path})
	var called := []
	for segment in functional:
		if not _register(ids, segment.id): return {}
		for block in segment.blocks:
			if not _register(ids, block.id): return {}
			details[block.id] = block.detail
		var path := FUNCTIONAL.path_join(scenario_path(segment.name))
		if paths_seen.has(path.to_lower()):
			fail("Functional Segments produce the same TXT filename: %s. Rename one of them." % path)
			return {}
		paths_seen[path.to_lower()] = true
		called.append({"name": segment.name, "segment_id": segment.id, "properties": segment.properties, "scenario": path})
	var manifest := {"schema_version": VERSION, "book": book, "sections": records}
	# Works without them keep their file as it was.
	if not called.is_empty(): manifest.functional = called
	return {"manifest": manifest, "details": details}

func _register(ids: Dictionary, id: String) -> bool:
	if id.is_empty():
		fail("Assign missing IDs before export.")
		return false
	if ids.has(id):
		fail("Duplicate ID: " + id)
		return false
	ids[id] = true
	return true
