@tool
extends "res://tests/editor_block_review.gd"
# Run only as a temporary plugin in an isolated project copy.
# A NovelicaPlayer in the editor: its screens, the places of the elements, the
# size of the screen, and what is written to Screens.json.
const NewScreen = preload("res://addons/novelica_block/NewScreen.gd")
const NewUi = preload("res://addons/novelica_block/NewUi.gd")
const Shown = preload("res://Runtime/Godot/UI/Shown.gd")
const NewPlayer = preload("res://addons/novelica_block/NewPlayer.gd")
const ScreenSize = preload("res://addons/novelica_block/ScreenSize.gd")
const Actions = preload("res://addons/novelica_block/BlockActions.gd")
const Desk = preload("res://addons/novelica_block/ScreenDesk.gd")
const Places = preload("res://Runtime/Godot/UI/UiPlaces.gd")
const FILE := "res://Assets/UI/GameDemo/GameDemo.json"
const TOOLS := "res://addons/novelica_block/"

var player: Control
var desk: Node
var manager: EditorUndoRedoManager

func text() -> String: return FileAccess.get_file_as_string(FILE)
func data() -> Dictionary: return JSON.parse_string(text())
func save() -> void:
	EditorInterface.mark_scene_as_unsaved()
	EditorInterface.save_scene()
	await settle()
func element(file: Dictionary, screen: String, name_of: String) -> Dictionary: return file.screens[screen].elements.filter(func(item): return item.name == name_of)[0]
# Use the editor shortcut so the manager and the scene history advance together.
func history_step(redo := false) -> void:
	EditorInterface.get_base_control().get_viewport().gui_release_focus()
	for pressed in [true, false]:
		var event := InputEventKey.new()
		event.keycode = KEY_Z
		event.command_or_control_autoremap = true
		event.shift_pressed = redo
		event.pressed = pressed
		get_tree().root.push_input(event, true)
	await settle(2)
func tool(name_of: String) -> Node: return find_panel(EditorInterface.get_inspector(), TOOLS + name_of + ".gd")
func select(node: Node) -> void:
	EditorInterface.get_selection().clear()
	EditorInterface.get_selection().add_node(node)
	EditorInterface.edit_node(node)
	await settle(25)
func seen() -> Array: return player._screens().filter(func(screen): return screen.visible).map(func(screen): return str(screen.name))
func press(panel: Node, title: String) -> bool:
	for button in panel.find_children("*", "Button", true, false):
		if button.text == title:
			button.pressed.emit()
			return true
	return false

func find_desk(node: Node) -> Node:
	if node is Desk: return node
	for child in node.get_children(true):
		var found := find_desk(child)
		if found != null: return found
	return null

func open(path: String) -> void:
	EditorInterface.open_scene_from_path(path)
	await settle(25)
	player = EditorInterface.get_edited_scene_root()

func _run() -> void:
	desk = find_desk(get_tree().root)
	manager = get_undo_redo()
	check(desk != null, "The desk of the plugin")
	await check_screens()
	await check_elements()
	await check_size()
	await check_outside()
	await check_book()
	await check_new()
	print("PLAYER REVIEW ", "PASS" if failures == 0 else "FAIL")
	get_tree().quit(0 if failures == 0 else 1)

func check_screens() -> void:
	var before := text()
	await open("res://Examples/GameDemo.tscn")
	check(player.problem.is_empty() and not player.conflict and player.books.size() == 2, "Open: " + player.problem)
	await save()
	check(text() == before, "Saving without a change leaves the file as it is")
	for screen in player._screens():
		await select(screen)
		check(seen() == [str(screen.name)], "Only %s is seen: %s" % [screen.name, seen()])
		check(player.problem.is_empty() and not is_instance_valid(desk._picture) and not screen.elements().is_empty(), "Its elements are seen: %s %s" % [screen.name, player.problem])
		check(tool("ScreenTools") != null, "The buttons of the screen")
	await save()
	check(not FileAccess.get_file_as_string("res://Examples/GameDemo.tscn").contains("visible = false"), "Hiding is not saved")
	var title: Node = player.get_node("Title")
	await select(title)
	check(is_instance_valid(title._picture) and title._picture.z_index < 0, "The background does not cover the elements")
	check(title.press_twice and title.icons.size() == 3 and title.select_sound != null, "Options of the title")
	desk.language = "en"
	await settle(25)
	check(desk._picture.find_children("*", "Button", true, false).any(func(b): return b.text == "Settings"), "Preview in English")
	desk.language = ""
	desk.shape = "4:3"
	await settle(25)
	var game: Rect2 = desk._picture.get_child(2).get_rect()
	check(is_equal_approx(game.size.x / game.size.y, 16.0 / 9.0) and game.size.x < 1920.0, "In a window of 4:3: %s" % game)
	desk.shape = ""
	check(title.elements().all(func(node): return node.owner == player) and title.get_node("Start").text == "話を選ぶ", "Every element is a node of the scene")
	await settle(25)
	check(not is_instance_valid(desk._picture) and seen() == ["Title"], "The elements again")
	title.get_node("Title").text = "新しい題"
	title.get_node("Load").text = "続きを読む"
	title.press_twice = false
	player.books[0].title = "変えた題"
	player.get_node("Gallery/List").pictures[0].label = "変えた絵"
	await save()
	var now := data()
	check(element(now, "Title", "Title").settings.text == "新しい題" and element(now, "Title", "Load").settings.text == "続きを読む" and not now.screens.Title.has("press_twice"), "Saved: %s" % now.screens.Title)
	check(now.books[0].title == "変えた題" and now.books[0].book == "BookmarkDemo" and element(now, "Gallery", "List").settings.pictures[0].label == "変えた絵", "Books and lists")
	# A button may be made before its screen.
	title.get_node("Load").screen = "Album"
	await save()
	check(player.problem.is_empty() and element(data(), "Title", "Load").settings.screen == "Album", "Written all the same: " + player.problem)
	await select(title)
	check("\n".join(player._get_configuration_warnings()).contains("Album") and "\n".join(title.get_node("Load")._get_configuration_warnings()).contains("Album"), "But it is told: %s" % [player._get_configuration_warnings()])
	title.get_node("Load").screen = "Load"
	await save()
	await select(title)
	check(player.warnings.is_empty() and title.get_node("Load")._get_configuration_warnings().is_empty(), "Until it leads somewhere: %s" % [player.warnings])
	# What cannot be written is told, and the file stays.
	before = text()
	player.get_node("Encyclopedia/List").items[0].condition = "a +"
	await save()
	check(not player.problem.is_empty() and text() == before, "A mistake is told and not written: " + player.problem)
	player.get_node("Encyclopedia/List").items[0].condition = ""
	await save()
	check(player.problem.is_empty(), "Put right: " + player.problem)
	await select(player)
	var languages := tool("ScreenTranslationTools")
	check(languages != null and languages._languages() == ["en"], "Languages")
	check(languages.update("ko") and FileAccess.file_exists("res://Assets/UI/GameDemo/Translations/ko.csv"), "A new language")
	languages._remove("ko")
	await select(player.books[0])
	var button := tool("ScreenTools")
	check(button != null and button.get_child(0).text == "Open Book" and not button.get_child(0).disabled, "Open Book")

func check_elements() -> void:
	var title: Node = player.get_node("Title")
	await select(title)
	check(not press(tool("ScreenTools"), "Place Elements") and not press(tool("ScreenTools"), "Use Usual Frame"), "Nothing to choose between a frame and elements")
	var button: Control = title.get_node("Start")
	await select(button)
	check(seen() == ["Title"], "The screen of the element is seen")
	var place := tool("PlaceEditor")
	check(place != null and place._points.size() == 9 and place._window == null, "Where it is measured from")
	var was := button.get_global_rect()
	place.choose("bottom_right", "")
	await settle()
	check(Places.from_of(button) == "bottom_right" and button.get_global_rect().is_equal_approx(was), "It does not move: %s %s" % [was, button.get_global_rect()])
	place = tool("PlaceEditor")
	place._write("distance", 0, 100.0)
	await settle()
	check(is_equal_approx(button.get_global_rect().end.x, 1820.0), "100 px from the right: %s" % button.get_global_rect())
	await save()
	var item: Dictionary = data().screens.Title.elements.filter(func(e): return e.name == "Start")[0]
	check(item.place.from == "bottom_right" and item.place.distance[0] == 100.0, "Written: %s" % item.place)
	await history_step()
	await history_step()
	await settle()
	check(button.get_global_rect().is_equal_approx(was) and Places.from_of(button) == "center", "Undone: %s" % Places.from_of(button))
	# A node which another runtime does not know.
	var own := Tree.new()
	own.name = "Own"
	title.add_child(own)
	own.owner = player
	await save()
	check(title.only_godot == PackedStringArray(["Own"]) and player.problem.is_empty(), "Only in Godot: %s" % title.only_godot)
	own.free()
	# New screens.
	var made := NewScreen.create(player, "Empty", "Extra", manager)
	await settle(25)
	check(made != null and made.owner == player and made.elements().size() == 1 and made.elements()[0].owner == player, "An empty screen")
	check(NewScreen.create(player, "Empty", "Extra", manager) == null and NewScreen.create(player, "Empty", "Config", manager) == null and not NewScreen.problem_of(player, "a/b").is_empty(), "No name twice, and none which a node cannot have")
	await save()
	check(data().screens.Extra.elements.size() == 1, "Written: " + player.problem)
	await history_step()
	await settle()
	check(not player.has_node("Extra"), "One step back")
	await history_step(true)
	await settle()
	check(player.has_node("Extra") and player.get_node("Extra").elements()[0].owner == player, "And again")
	await history_step()
	await settle()
	for kind in NewScreen.Templates.KINDS:
		made = NewScreen.create(player, kind, "New" + kind, manager)
		await settle(4)
		check(made != null and made.elements().size() > 0 and made.elements().all(func(node): return node.owner == player), "Template " + kind)
	await save()
	check(player.problem.is_empty() and player.warnings.is_empty() and NewScreen.Templates.KINDS.keys().all(func(kind): return data().screens.has("New" + kind)), "Saved: %s %s" % [player.problem, player.warnings])
	for kind in NewScreen.Templates.KINDS: await history_step()
	await settle()
	var window := NewScreen.new()
	window.parent = player
	window.history = manager
	EditorInterface.get_base_control().add_child(window)
	await settle(4)
	check(window._kind.item_count == NewScreen.Templates.KINDS.size() and window.get_ok_button().disabled, "The window asks for a name")
	window._kind.select(NewScreen.Templates.KINDS.keys().find("Config"))
	window._show()
	check(window._name.text.is_empty(), "Config is there already")
	window._name.text = "Config"
	window._check()
	check(window._message.text.contains("already"), "It says why: " + window._message.text)
	window.queue_free()
	await save()
	check(player.problem.is_empty(), "Saved: " + player.problem)

func check_size() -> void:
	var button: Control = player.get_node("Title/Start")
	var was := button.get_global_rect()
	ScreenSize.apply(player, Vector2i(3840, 2160), manager)
	await settle(25)
	var now := button.get_global_rect()
	check(now.position.is_equal_approx(was.position * 2.0) and now.size.is_equal_approx(was.size * 2.0), "Everything twice as large: %s %s" % [was, now])
	check(ProjectSettings.get_setting("display/window/size/viewport_width") == 3840 and player.min_window == Vector2(640, 360), "The window goes with it")
	await history_step()
	await settle(25)
	check(button.get_global_rect().is_equal_approx(was) and ProjectSettings.get_setting("display/window/size/viewport_width") == 1920, "Back again: %s" % button.get_global_rect())
	ScreenSize.apply(player, Vector2i(1080, 1920), manager)
	await settle(25)
	now = button.get_global_rect()
	check(now.size == was.size and is_equal_approx(now.get_center().y - 960.0, was.get_center().y - 540.0) and is_equal_approx(now.get_center().x, 540.0), "On a tall screen it stays in the middle: %s" % now)
	await save()
	check(data().display == {"size": [1080.0, 1920.0]}, "Written: %s" % data().get("display"))
	await history_step()
	await settle(25)
	await save()
	check(not data().has("display") and button.get_global_rect().is_equal_approx(was), "The usual size is not written")

func check_outside() -> void:
	var outside := text().replace("新しい題", "外の題")
	FileAccess.open(FILE, FileAccess.WRITE).store_string(outside)
	await save()
	check(player.conflict and text() == outside, "A change from outside is not lost")
	await select(player)
	var buttons := tool("ScreenTools")
	check(buttons.find_children("*", "Button", true, false).map(func(b): return b.text) == ["Use GameDemo.json", "Keep This Scene"], "Which one to keep")
	press(buttons, "Use GameDemo.json")
	await settle(25)
	check(not player.conflict and player.get_node("Title/Title").text == "外の題", "Taken over")
	await save()
	check(ScreenFileSame(outside), "Saved without another change")
	FileAccess.open(FILE, FileAccess.WRITE).store_string(outside.replace("外の題", "もう一つ"))
	await save()
	await select(player)
	press(tool("ScreenTools"), "Keep This Scene")
	await save()
	check(element(data(), "Title", "Title").settings.text == "外の題", "Or the scene is kept")

func ScreenFileSame(other: String) -> bool: return player.ScreenFile.same(text(), other)

func check_book() -> void:
	EditorInterface.open_scene_from_path("res://Examples/BookmarkDemoBook.tscn")
	await settle(25)
	var book: Control = EditorInterface.get_edited_scene_root()
	var ui: Node = book.get_ui_layer()
	var frame: Node = ui.get_node("Root")
	player = book
	# A new text window in a Book for a tall screen.
	var block: Control = book.get_sections()[0].get_segments()[0].get_blocks()[0]
	check(Actions.new_entry(block, "main_text", "Main").window_position == Vector2(240, 780), "The usual text window")
	book.screen_size = Vector2i(1080, 1920)
	var entry = Actions.new_entry(block, "main_text", "Main")
	check(entry.window_position == Vector2(135, 1620) and entry.window_size == Vector2(810, 260), "Fitted to the Book: %s %s" % [entry.window_position, entry.window_size])
	book.screen_size = Vector2i(1920, 1080)
	await select(ui)
	check(tool("ScreenTools") != null and not press(tool("ScreenTools"), "+ New Screen"), "No screens in a Book")
	var one := NewUi.create(frame, "Panel", "One", manager)
	var two := NewUi.create(frame, "Text", "Two", manager)
	await settle()
	await select(one)
	check(one.owner == book and one.visible and two.visible and one.size == Vector2(960, 540) and one.position == Vector2(480, 270), "Several at a time: %s" % [one.get_rect()])
	var box := tool("ShownEditor")
	check(box != null and not box.button_pressed and not one.is_shown, "A panel begins hidden")
	box.choose(true)
	check(one.is_shown and one.visible, "Chosen")
	await history_step()
	check(not one.is_shown, "And back")
	await select(two)
	box = tool("ShownEditor")
	check(box != null and box.button_pressed, "A text begins shown")
	box.choose(false)
	check(two.visible and not Shown.authored(two), "The eye stays")
	frame.get_node("ClickMark").visible = false
	await save()
	check(two.visible and one.visible and not frame.get_node("ClickMark").visible and not Shown.authored(two), "The eyes stay after saving")
	var file: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://Assets/Books/BookmarkDemo/UI.json"))
	var hidden: Array = file.elements.filter(func(item): return item.has("visible")).map(func(item): return item.name)
	check(hidden == ["Two"], "Only what the author has decided is written: %s" % [hidden])
	var scene: Node = ResourceLoader.load("res://Examples/BookmarkDemoBook.tscn", "PackedScene", ResourceLoader.CACHE_MODE_IGNORE).instantiate()
	check(scene.get_node("UI/Root/ClickMark").visible and not scene.get_node("UI/Root/Two").visible and not scene.get_node("UI/Root/Two").has_meta(Shown.KEPT), "Also into the scene")
	scene.free()
	# What plays here begins like the game.
	two.visible = true
	check(book.play(), "Play " + book.last_error)
	check(not two.visible and frame.get_node("ClickMark").visible, "Without the eyes")
	book.stop()
	await settle(3)
	check(two.visible and not frame.get_node("ClickMark").visible, "Which come back")
	await select(frame.get_node("ClickMark"))
	var place := tool("PlaceEditor")
	check(place._window != null and place._window.button_pressed, "Goes with the text window")
	await select(frame.get_node("SeekBar"))
	place = tool("PlaceEditor")
	check(place != null and place._points.is_empty(), "The seek bar follows the text window")

func check_new() -> void:
	var path := NewPlayer.make("Tall", Vector2i(1080, 1920), "Usual Screens")
	check(path == "res://Tall.tscn" and FileAccess.file_exists("res://Assets/UI/Tall.json"), "A new player")
	EditorInterface.get_resource_filesystem().update_file(path)
	await open(path)
	check(player.screen_size == Vector2i(1080, 1920) and player.problem.is_empty() and not player.conflict and player.has_node("StoryButtons") and player.has_node("Title"), "Its screens: %s" % [player._screens()])
	check(ProjectSettings.get_setting("display/window/size/viewport_height") == 1920, "Its window")
	await save()
	check(player.problem.is_empty(), "Saved: " + player.problem)
	check(player.warnings.is_empty() and player.get_node("Title").elements().size() > 4, "With elements which lead somewhere: %s" % [player.warnings])
	path = NewPlayer.make("Bare", Vector2i(1920, 1080), "None")
	EditorInterface.get_resource_filesystem().update_file(path)
	await open(path)
	check(player.problem.is_empty() and player._screens().is_empty(), "No screens: %s %s" % [player.problem, player._screens()])
