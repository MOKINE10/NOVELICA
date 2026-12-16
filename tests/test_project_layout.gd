extends SceneTree

const Text = preload("res://Runtime/Godot/Text/BookText.gd")
const Values = preload("res://Runtime/Godot/Text/Values.gd")
const Paths = preload("res://Runtime/Godot/Text/Paths.gd")
var failures := 0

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
	check(scene.text_sync_hashes == Text.hashes(files), "Sync hashes for " + folder)
	var id: String = scene.book_id
	check(not id.is_empty(), "Book ID for " + folder)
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
		check(restored.get_node("UILayer").has_method("capture_state"), "Legacy UILayer resolves")
		var exported := io.export_files(restored)
		check(io.error.is_empty(), "Re-export " + folder + " " + io.error)
		for key in ["Database/Characters.json", "Direction/Blocks.json"]:
			check(exported.has(key) and not str(exported[key]).contains("res://Runtime/Godot/"), "Stable schema 1 type IDs in " + key)
		restored.free()

func _initialize() -> void:
	check_book("res://Examples/BookDemo.tscn", "res://Books/BookDemo")
	check_book("res://Books/SuKawaii.tscn", "res://Books/SuKawaii")
	var codec := Values.new()
	var invalid = codec.decode({"$type": "DataResource", "script": "res://Runtime/Godot/Book/Book.gd"})
	check(invalid == null and not codec.error.is_empty(), "Reject unlisted scripts")
	print("Project layout: ", "PASS" if failures == 0 else "FAIL")
	quit(0 if failures == 0 else 1)
