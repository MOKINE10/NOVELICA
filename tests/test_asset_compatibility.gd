extends SceneTree

const Text = preload("res://Runtime/Godot/Text/BookText.gd")
const Scenario = preload("res://Runtime/Godot/Text/Scenario.gd")
const Section = preload("res://Runtime/Godot/Book/Section.gd")
const FIXTURE := "res://tests/fixtures/asset_references_4_6_1.json"

func scenario_case(body: String) -> String:
	var parser := Scenario.new()
	var section := Section.new()
	for segment in parser.parse("[Segment s]\n[Block b]\n" + body + "\n", "refs.txt"):
		section.add_child(segment)
	var result: String = parser.error if not parser.error.is_empty() else parser.write(section)
	section.free()
	return result

func database_case(original: Dictionary, change: String) -> String:
	var files := original.duplicate()
	var data: Dictionary = JSON.parse_string(files["Database/Characters.json"])
	var profiles: Array = data.properties.characters
	var profile: Dictionary = profiles[0].properties
	var row: Dictionary = profile.base[0].properties
	match change:
		"empty": profile.character_id = ""
		"duplicate": profiles.append(profiles[0])
		"null": profiles.append(null)
		"label": row.label_name = ""
		"null_row": profile.ac.append(null)
		"missing": row.material = "res://Resources/absent.png"
		"conditional_missing":
			row.condition = "future"
			row.material = "res://Resources/absent.png"
		"empty_path": row.material = ""
		"blank": row.condition = " \n"
		"unresolved": row.condition = "future"
	files["Database/Characters.json"] = JSON.stringify(data)
	var text := Text.new()
	var book := text.import_files(files)
	if book == null: return text.error
	var restored: Resource = book.character_database.characters[0]
	var path: String = restored.resolve_material("base", row.label_name)
	book.free()
	return "path=" + path

# The records name the places of that time. The same files are now in Assets.
func current(record: Variant) -> Variant:
	if not record is String: return record
	record = record.replace("Assets/BasicImages/", "Assets/Img/").replace("Assets/Image/", "Assets/Img/")
	# Scenarios and errors.
	if record.contains("[Segment s]"): return record.replace("res://Resources/Assets/", "").replace("res://Resources/mplus", "Font/mplus")
	return (record.replace("res://Resources/Assets/", "res://Assets/").replace("res://Resources/absent.ttf", "res://Assets/Font/absent.ttf")
		.replace("Asset must be under Resources", "Asset must be under Assets"))

func _initialize() -> void:
	var results := {}
	for body in [
		'[Bg]classroom1 [BM]Assets/BasicImages/clear',
		'[Bg]"" [BM]""', '[Bg]@detail', '[Bg]unknown_bg',
		'[Bg]res://Resources/CharacterSettings.tres',
		'[Bg]classroom1 [BM]res://Resources/CharacterSettings.tres',
		'[O A] [Type]Img [Img]unknown_img', '[O A] [Type]Img [Img]@detail',
		'[O A] [Type]Img [Img]res://Resources/Assets/BasicImages/clear.png',
		'[O A] [Type]Img [Img]res://Scenes/Display/TextureDisplay.tscn',
		'[O A] [Type]Text [Font]absent.ttf', '[O A] [Type]Text [Font]Assets/BasicImages/clear',
		'[O A] [Type]General [Scene]Display/TextureDisplay.tscn',
		'[O A] [Type]General [Scene]absent', '[O A] [Type]General [Scene]res://Resources/Assets/BasicImages/clear.png']:
		# The settings are not an asset any more. A font is as wrong for a picture.
		results[body] = scenario_case(body.replace("res://Resources/CharacterSettings.tres", "res://Resources/mplus-1c-regular.ttf"))
	var book = load("res://Examples/BookDemo.tscn").instantiate()
	var files := Text.new().export_files(book)
	book.free()
	for change in ["empty", "duplicate", "null", "label", "null_row", "missing", "conditional_missing", "empty_path", "blank", "unresolved"]:
		results[change] = database_case(files, change)
	if "--record" in OS.get_cmdline_user_args():
		if FileAccess.file_exists("res://Core/Assets/CharacterCatalog.gd"):
			push_error("Record only in the pre-extraction copy")
			quit(1)
			return
		FileAccess.open(FIXTURE, FileAccess.WRITE).store_string(JSON.stringify(results, "\t") + "\n")
		print("Recorded asset cases: ", results.size())
		quit(0)
		return
	var expected: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(FIXTURE))
	for key in expected: expected[key] = current(expected[key])
	for key in results:
		if results[key] != expected.get(key): push_error("%s: %s / expected %s" % [key, results[key], expected.get(key)])
	print("Asset compatibility checks: ", "PASS" if results == expected else "FAIL")
	quit(0 if results == expected else 1)
