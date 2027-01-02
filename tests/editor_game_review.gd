@tool
extends EditorPlugin
# A game with screens of its own and the parts of the screens in the editor.
const Inside = preload("res://tests/helpers/Inside.gd")
const Settings = preload("res://Runtime/Godot/Settings/PlayerSettings.gd")
var failures := 0

func check(ok: bool, message: String) -> void:
	if ok: return
	failures += 1
	push_error(message)

func _enter_tree() -> void: run.call_deferred()

func settle(frames := 20) -> void:
	for i in frames: await get_tree().process_frame

func run() -> void:
	while EditorInterface.get_resource_filesystem().is_scanning(): await get_tree().process_frame
	await settle()
	var buses := AudioServer.bus_count
	EditorInterface.open_scene_from_path("res://tests/fixtures/CustomGame.tscn")
	await settle()
	var game := EditorInterface.get_edited_scene_root()
	check(game != null and game.name == "CustomGame", "Open the game")
	var toggle: Control = game.get_node("Config/Reading/Quake")
	EditorInterface.edit_node(toggle)
	await settle()
	toggle._toggle.pressed.emit()
	toggle._choose(false)
	Inside.slider(game.get_node("Config/Volumes/SE")).value = 10.0
	check(Settings.shared().overrides.is_empty() and Settings.shared().get_volume("SE") == 100.0 and AudioServer.bus_count == buses, "The editor keeps its own sound and settings")
	check(toggle._get_configuration_warnings().is_empty(), "Valid override")
	toggle.value = "x"
	check(not toggle._get_configuration_warnings().is_empty(), "Warn about the value")
	toggle.value = "false"
	var menu: Control = game.get_node("Title/Buttons/Config")
	check(menu._get_configuration_warnings().is_empty() and menu.visible, "Button")
	menu.screen = ""
	check(not menu._get_configuration_warnings().is_empty(), "Warn about the screen")
	check(Inside.cards(game.get_node("Load/List")).size() == 13 and Inside.cards(game.get_node("Save/List")).size() == 12, "Slots are shown")
	game.get_node("Load/List").slots = 3
	check(Inside.cards(game.get_node("Load/List")).size() == 4, "Change the slots")
	check(not FileAccess.file_exists("user://novelica/settings.json") or Settings.shared()._path.is_empty(), "Nothing is saved from the editor")
	var entry := NovelicaBookEntry.new()
	entry.title = "Second"
	for item in game.books.slice(1): game.remove_child(item)
	game.add_child(entry)
	await settle(4)
	check(Inside.cards(game.get_node("Books/List")).size() == 2, "The Books of the game are shown")
	entry.title = "Third"
	await settle(4)
	check(game.get_node("Books/List")._shown[1][0] == "Third", "Follow the title")
	print("Editor game ", "PASS" if failures == 0 else "FAIL")
	get_tree().quit(0 if failures == 0 else 1)
