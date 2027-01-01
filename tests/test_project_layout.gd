extends SceneTree

const Text = preload("res://Runtime/Godot/Text/BookText.gd")
const Values = preload("res://Runtime/Godot/Text/Values.gd")
const Paths = preload("res://Runtime/Godot/Text/Paths.gd")
var failures := 0
var book_ids := []

func check(ok: bool, message: String) -> void:
	if not ok:
		push_error(message)
		failures += 1

func check_book(scene_path: String, folder: String) -> void:
	var scene = load(scene_path).instantiate()
	var io := Text.new()
	var files := io.read_files(folder)
	check(io.error.is_empty(), folder + " " + io.error)
	check(scene.text_data_directory == folder, "Scene links to " + folder)
	check(Paths.book_name(scene) == folder.get_file(), "Book Name for " + folder)
	var id: String = scene.book_id
	check(not id.is_empty(), "Book ID for " + folder)
	check(id not in book_ids, "Sample Book IDs must be distinct")
	book_ids.append(id)
	var manifest: Dictionary = JSON.parse_string(files["Book.json"])
	for record in manifest.sections:
		check(record.scenario == record.name + ".txt" and files.has(record.scenario), "Section TXT beside Book.json")
	if folder.get_file() == "SuKawaii":
		var defaults: Dictionary = JSON.parse_string(files["Database/Windows.json"])
		check(defaults.has("Main Text 1") and not defaults.has("Main Text 2"), "Single numbered window preset")
		check(not files["HelloSu.txt"].contains("Main Text 2"), "Use the same window throughout HelloSu")
		for section in scene.get_sections():
			for segment in section.get_segments():
				for block in segment.get_blocks():
					for entry in block.objects:
						if entry.kind == "main_text":
							check(entry.display_name == "Main Text 1", "Consistent main text in the scene")
	check(scene.autoplay, "F6 starts " + scene_path)
	# An instance next to saved children gives every part of the UI twice.
	check(scene.get_node("UI").scene_file_path.is_empty() and scene.get_node("UI").get_child_count() == 1, "One UI in " + scene_path)
	var count: int = scene.get_sections().size()
	scene.free()
	if files.is_empty(): return
	# Simulate a schema 1 UI from before the move, without relying on the UID cache.
	var ui: String = files["UI.tscn"]
	files["UI.tscn"] = ui.replace(' uid="uid://dg8p22n62laod"', '').replace("res://Runtime/Godot/UI/UILayer.gd", "res://UI/UILayer.gd")
	var restored = io.import_files(files, folder)
	check(restored != null, "Read legacy UI and data " + folder + " " + io.error)
	if restored != null:
		check(restored.book_id == id and restored.get_sections().size() == count, "Book identity and sections")
		check(restored.get_node("UI").has_method("capture_state"), "Legacy UILayer resolves")
		var exported := io.export_files(restored)
		check(io.error.is_empty(), "Re-export " + folder + " " + io.error)
		for record in manifest.sections + manifest.get("functional", []):
			var path: String = record.scenario
			check(exported.has(path) and exported[path] == files[path], "Sample TXT re-exports without changes: " + path)
		for key in files:
			if key != "UI.tscn": check(not files[key].contains("res://") and not str(exported.get(key)).contains("res://"), "Nothing of Godot in " + folder.path_join(key))
		restored.free()
	# Assets alone are enough. The standard UI takes the place of the one for Godot.
	files.erase("UI.tscn")
	var alone = io.import_files(files, folder)
	check(alone != null and alone.get_node_or_null("UI/Root/SeekBar") != null, "Read without UI.tscn " + io.error)
	if alone != null: alone.free()

# An exported game has no editor classes. One such name keeps the whole script from loading.
func check_scripts(folder: String) -> void:
	var names := RegEx.create_from_string("\\b(EditorInterface|Editor(Plugin|Script|Settings|FileDialog|FileSystem|Inspector|InspectorPlugin|Property|Selection|UndoRedoManager|ResourcePicker|ResourcePreview))\\b")
	for file in DirAccess.get_files_at(folder):
		if file.get_extension() != "gd": continue
		var number := 0
		for line in FileAccess.get_file_as_string(folder.path_join(file)).split("\n"):
			number += 1
			if line.strip_edges().begins_with("#"): continue
			for found in names.search_all(line):
				check(line.substr(maxi(0, found.get_start() - 2), 2) == "&\"", "Use Engine.get_singleton() for %s in %s:%d" % [found.get_string(), folder.path_join(file), number])
	for child in DirAccess.get_directories_at(folder): check_scripts(folder.path_join(child))

# The phones have the version of the engine in their own settings.
func check_versions() -> void:
	var version: String = ProjectSettings.get_setting("application/config/version")
	for file in ["res://README.md", "res://docs/README.md"]:
		check(FileAccess.get_file_as_string(file).contains("`v%s`" % version), "%s names v%s" % [file, version])
	var presets := ConfigFile.new()
	check(presets.load("res://export_presets.cfg") == OK, "Export presets")
	var short := version.get_slice("-", 0)
	var number := version.get_slice("alpha.", 1) if version.contains("alpha.") else ""
	for section in presets.get_sections():
		if not section.ends_with(".options"): continue
		var platform: String = presets.get_value(section.trim_suffix(".options"), "platform", "")
		if platform == "Android":
			check(presets.get_value(section, "version/name", "") == version, "Android has v" + version)
			if not number.is_empty(): check(presets.get_value(section, "version/code", 0) == int(number), "Android Version Code " + number)
		elif platform == "iOS":
			check(presets.get_value(section, "application/short_version", "") == short, "iOS has v" + short)
			if not number.is_empty(): check(presets.get_value(section, "application/version", "") == number, "iOS Version " + number)

func _initialize() -> void:
	check_versions()
	check_scripts("res://Core")
	check_scripts("res://Runtime")
	check_book("res://Examples/BookDemo.tscn", "res://Assets/Books/BookDemo")
	check_book("res://Examples/InteractionDemo.tscn", "res://Assets/Books/InteractionDemo")
	check_book("res://Examples/InputKitDemo.tscn", "res://Assets/Books/InputKitDemo")
	check_book("res://Examples/PlaybackDemo.tscn", "res://Assets/Books/PlaybackDemo")
	check_book("res://Examples/FunctionalDemo.tscn", "res://Assets/Books/FunctionalDemo")
	check_book("res://Books/SuKawaii.tscn", "res://Assets/Books/SuKawaii")
	var codec := Values.new()
	var invalid = codec.decode({"$type": "DataResource", "script": "res://Runtime/Godot/Book/Book.gd"})
	check(invalid == null and not codec.error.is_empty(), "Reject unlisted scripts")
	print("Project layout: ", "PASS" if failures == 0 else "FAIL")
	quit(0 if failures == 0 else 1)
