extends SceneTree
# Run with --main-pack <exported NOVELICA sample pack> --script <absolute path to this file>.
# Pass the original project directory after -- to compare the actual file contents.
func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() != 1 or not args[0].is_absolute_path():
		push_error("Expected absolute source project directory after --")
		quit(1)
		return
	var failed := false
	for file in ["UI/Screens.json", "UI/Style.json", "UI/Translations/en.json", "UI/GameDemo/GameDemo.json",
			"UI/GameDemo/Translations/en.json", "Books/InputKitDemo/Style.json", "Books/InteractionDemo/Style.json",
			"Books/SuKawaii/Style.json", "Books/UiPartsDemo/Style.json"]:
		var source := args[0].path_join("Assets").path_join(file)
		var packed: String = "res://Assets/" + file
		if not FileAccess.file_exists(source) or not FileAccess.file_exists(packed) or FileAccess.get_sha256(source) != FileAccess.get_sha256(packed):
			push_error("Missing or changed: " + packed)
			failed = true
	for file in ["Bell.txt", "Book.json", "UI.json", "Direction/Blocks.json"]:
		if FileAccess.file_exists("res://Assets/Books/BookDemo/" + file):
			push_error("Editor file in pack: " + file)
			failed = true
	print("Export files ", "FAIL" if failed else "PASS")
	quit(1 if failed else 0)
