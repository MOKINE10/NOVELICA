extends SceneTree
# Goes through a whole game: start, save, leave, continue, load and finish. Its
# screens are nodes, so it also covers games with screens of their own.
const Inside = preload("res://tests/helpers/Inside.gd")
const Settings = preload("res://Runtime/Godot/Settings/PlayerSettings.gd")
const DataFile = preload("res://Runtime/Godot/Settings/DataFile.gd")
const DEMO := "res://tests/fixtures/CustomGame.tscn"
var failures := 0
var folder := "user://test_game_%d" % OS.get_process_id()

func check(ok: bool, message: String) -> void:
	if ok: return
	failures += 1
	push_error(message)

func _initialize() -> void: call_deferred("run")

func open() -> Node:
	var game = load(DEMO).instantiate()
	game.save_folder = folder
	game.transition = 0.0
	root.add_child(game)
	return game

func settle(game: Node) -> void:
	for i in 600:
		await process_frame
		if not Inside.busy(game): break
	for i in 3: await process_frame
	if game.in_story(): game.book.set_process(false)

func segment(game: Node) -> Node: return game.book.get_current_section().get_current_segment()

func button(game: Node, path: String) -> void: Inside.button(game.get_node(path)).pressed.emit()

func answer(game: Node, text: String) -> void:
	if Inside.dialog(game) == null:
		check(false, "No question for " + text)
		return
	for item in Inside.dialog(game).find_children("*", "Button", true, false):
		if item.text == text:
			item.pressed.emit()
			return
	check(false, "No answer " + text)

func until(game: Node, done: Callable) -> void:
	for i in 400:
		if done.call(): return
		if segment(game).reads_by_click(): segment(game).click()
		game.book.advance(0.1)
		await process_frame
	check(false, "The story does not get there")

func run() -> void:
	var game := open()
	await settle(game)
	check(game.current_screen() == "Startup" and game.get_node("Startup").visible and not game.get_node("Title").visible, "Start up")
	var slides = game.get_node("Startup/Slides")
	slides.slides[0].se = load("res://Assets/Audio/Chime.wav")
	slides.slides[0].se_offset = 0.5
	slides.slides[0].se_volume = 50.0
	slides.begin_again()
	slides._process(0.25)
	check(slides._se_player == null, "Wait for slide offset")
	slides._process(0.25)
	check(slides._se_player.playing and slides._se_player.bus == &"NOVELICA_SE" and is_equal_approx(slides._se_player.volume_linear, 0.5), "Play on SE bus")
	slides._se_player.stop()
	slides._process(0.1)
	check(not slides._se_player.playing, "Only once")
	slides.begin_again()
	slides._process(0.5)
	check(slides._se_player.playing, "Replay when reopened")
	slides.skip()
	check(not slides._se_player.playing, "Stop on skip")
	check(slides._pages[1].visible and not slides._pages[0].visible, "Next page")
	slides.skip()
	await settle(game)
	check(game.current_screen() == "Title" and Inside.music(game).playing and not game.can_continue(), "Title with music")
	check(Inside.button(game.get_node("Title/Buttons/Continue")).disabled, "Nothing to continue")
	button(game, "Title/Buttons/Config")
	check(game.current_screen() == "Config" and not game.get_node("Title").visible and Inside.music(game).playing, "Config from the title")
	var quake = game.get_node("Config/Reading/Quake")
	check(quake._toggle.button_pressed, "Quake as authored")
	quake._toggle.button_pressed = false
	check(game.settings.get_override("main_text", "quake_enabled") == false, "One button for all texts")
	Inside.slider(game.get_node("Config/Volumes/SE")).value = 30.0
	check(game.settings.get_volume("SE") == 30.0, "Volume")
	button(game, "Config/Buttons/Back")
	check(game.current_screen() == "Title" and not game.can_go_back(), "Back to the title")

	button(game, "Title/Buttons/Books")
	var choice = game.get_node("Books/List")
	check(game.current_screen() == "Books" and Inside.cards(choice).size() == 2, "Choose a Book")
	Inside.cards(choice)[0].pressed.emit()
	await settle(game)
	check(game.in_story() and game.book.playing and game.current_screen() == "" and game.get_node("StoryButtons").visible, "The story runs")
	check(not game.bookmarks.has("auto"), "The first scene does not replace the last place")
	game.book.advance(0.2)
	button(game, "StoryButtons/Menu")
	check(game.current_screen() == "Menu" and game.book.paused and not game.get_node("StoryButtons").visible, "The menu stops the story")
	var music: Node = game.book.audio_session.players.BGM.node
	check(not music.stream_paused, "But not its music")
	game.get_node("Save").music = game.get_node("Title").music
	button(game, "Menu/Buttons/Save")
	check(music.stream_paused and Inside.music(game).playing, "A screen with its own music takes over")
	button(game, "Save/Back")
	check(not music.stream_paused, "The music of the story comes back")
	game.get_node("Save").music = null
	button(game, "Menu/Buttons/Save")
	button(game, "Save/Back")
	check(game.current_screen() == "Menu" and game.book.paused, "One step back")
	button(game, "Menu/Buttons/Back")
	check(not game.book.paused and game.current_screen() == "", "Go on")
	game.book.pause()
	game.open_screen("Menu")
	game.back()
	check(game.book.paused, "The player had stopped it before")
	game.book.resume()

	await until(game, func(): return segment(game).waiting.get("action") == "Wait Input")
	check(game.bookmarks.has("auto"), "Saved by itself")
	segment(game).submit_input("library")
	await until(game, func(): return game.book.get_variable("score") == 10 and segment(game).get_blocks()[0].objects[0].text.begins_with("途中で保存"))
	var place: String = segment(game).segment_id
	game.open_screen("Save")
	var list = game.get_node("Save/List")
	check(not Inside.cards(list).has("auto") and not list.can_delete(), "Only saving")
	Inside.cards(list)["2"].button.pressed.emit()
	check(game.bookmarks.has("2") and game.bookmarks.info("2").chapter == "図書室" and game.bookmarks.info("2").speaker == "エーコ", "Save %s" % game.bookmarks.info("2"))
	check(Inside.cards(list)["2"].text.text.contains("途中で保存") and not Inside.cards(list)["3"].button.disabled, "Shown in the list")
	Inside.cards(list)["2"].button.pressed.emit()
	answer(game, "いいえ")
	game.back()
	game.open_screen("Load")
	list = game.get_node("Load/List")
	list.deleting = true
	await process_frame
	check(not list.deleting and not game.get_node("Load/Delete").visible, "No deletion during the story")
	check(not Inside.cards(list)["2"].button.disabled and Inside.cards(list)["3"].button.disabled and not Inside.cards(list)["auto"].button.disabled, "What can be loaded")
	game.back()

	await until(game, func(): return game.book.get_variable("clears") == 1)
	await until(game, func(): return not game.in_story() or game.book.completed)
	await settle(game)
	check(game.current_screen() == "Title" and not game.in_story() and not game.bookmarks.has("auto"), "Back at the title after the end")
	check(game.can_continue() and game.bookmarks.newest() == "2", "The own bookmark is left")
	game.queue_free()
	await process_frame

	# As after the next start of the program.
	Settings.shared().keep(folder + "/other.json")
	game = open()
	await settle(game)
	check(game.settings.get_volume("SE") == 30.0 and game.settings.get_override("main_text", "quake_enabled") == false, "The settings are still there")
	game.show_title()
	await settle(game)
	game.continue_game()
	await settle(game)
	check(game.in_story() and segment(game).segment_id == place, "Continue at the head of the Segment")
	check(game.book.get_variable("score") == 10 and game.book.get_variable("place") == "library" and game.book.get_variable("clears") == 1, "Its values, and those of the game %s" % game.book.variables)
	check(segment(game).get_current_block()._looks.size() > 0 or not segment(game).get_current_block().objects[0].quake_enabled, "Overrides")
	await until(game, func(): return game.book.get_variable("clears") == 2)
	game.open_screen("Load")
	list = game.get_node("Load/List")
	Inside.cards(list)["2"].button.pressed.emit()
	answer(game, "はい")
	await settle(game)
	check(game.book.audio_session.players.has("BGM"), "The song of the loaded scene")
	music = game.book.audio_session.players.BGM.node
	game.open_screen("Load")
	Inside.cards(list)["2"].button.pressed.emit()
	answer(game, "はい")
	await settle(game)
	check(is_instance_valid(music) and game.book.audio_session.players.BGM.node == music and not music.stream_paused, "Loading does not interrupt the same song")
	check(segment(game).segment_id == place and game.book.playing and not game.book.paused and game.book.get_variable("clears") == 2, "Load in the story, without taking back the whole game")

	# A bookmark which cannot be read leaves the story alone.
	var file := FileAccess.open(folder + "/bookmarks/2.json", FileAccess.WRITE)
	file.store_string("{")
	file.close()
	game.open_screen("Load")
	game.load_bookmark("2")
	check(Inside.dialog(game) != null and game.in_story() and game.current_screen() == "Load", "Tell that it is damaged")
	answer(game, "閉じる")
	game.back()
	game.open_screen("Menu")
	button(game, "Menu/Buttons/Title")
	answer(game, "はい")
	await settle(game)
	check(not game.in_story() and game.current_screen() == "Title" and game.can_continue(), "To the title, and the place is kept")

	# Deleting: from the title only, as a mode of the list.
	var cancel := InputEventAction.new()
	cancel.action = "ui_cancel"
	cancel.pressed = true
	await process_frame
	button(game, "Title/Buttons/Continue")
	var remove = game.get_node("Load/Delete")
	await process_frame
	check(game.current_screen() == "Load" and Inside.button(remove).visible and not Inside.button(remove).disabled, "Offered from the title")
	button(game, "Load/Delete")
	await process_frame
	check(list.deleting and Inside.button(remove).text == "削除をやめる" and list._guide.text == list.delete_guide and Inside.cards(list)["2"].button.theme_type_variation == &"LookBookmarkList1DeleteCard", "Delete mode")
	Inside.cards(list)["2"].button.pressed.emit()
	answer(game, "いいえ")
	check(game.bookmarks.has("2") and list.deleting, "Keep it")
	Inside.cards(list)["2"].button.pressed.emit()
	answer(game, "はい")
	check(not game.bookmarks.has("2") and not FileAccess.file_exists(folder + "/bookmarks/2.json") and list.deleting and not game.in_story(), "Delete, and stay in the mode")
	root.push_input(cancel)
	check(not list.deleting and game.current_screen() == "Load", "Escape leaves the mode first")
	button(game, "Load/Delete")
	button(game, "Load/Back")
	check(not list.deleting and game.current_screen() == "Title", "Leaving ends the mode")
	button(game, "Title/Buttons/Continue")
	button(game, "Load/Delete")
	Inside.cards(list)["auto"].button.pressed.emit()
	answer(game, "はい")
	button(game, "Load/Back")
	await process_frame
	check(not list.deleting and Inside.button(game.get_node("Title/Buttons/Continue")).disabled, "Nothing is left")
	game.new_game()
	await settle(game)
	check(game.book.get_variable("score") == 0 and game.book.get_variable("clears") == 2, "A new story starts from the initial values")

	# Another Book: its bookmark opens it again, also from the first one.
	var first_id: String = game.book.book_id
	game.new_game(game.books[1])
	await settle(game)
	check(game.in_story() and game.book.book_id != first_id and game.book.playing and game.book.get_variable("score") == null, "Leave one Book for another")
	await until(game, func(): return segment(game).reads_by_click() and segment(game).name == "Segment2")
	var second := [game.book.book_id, segment(game).segment_id]
	game.open_screen("Save")
	check(game.save_bookmark("4") and game.bookmarks.info("4").book == game.books[1].title, "Named in the list")
	game.new_game(game.books[0])
	await settle(game)
	check(game.book.book_id == first_id and game.book.get_variable("clears") == 2, "The values of the whole game belong to their Book")
	game.load_bookmark("4")
	await settle(game)
	check([game.book.book_id, segment(game).segment_id] == second and game.current_screen() == "", "Load across Books")
	# The scene was renamed after saving: the Book is found by its ID.
	var moved: Dictionary = game.bookmarks.read("4")
	moved.scene = "res://moved.tscn"
	DataFile.write(folder + "/bookmarks/4.json", moved)
	game.show_title()
	await settle(game)
	game.load_bookmark("4")
	await settle(game)
	check(game.in_story() and game.book.book_id == second[0], "Found by the ID")
	moved.state.book_id = "unknown"
	DataFile.write(folder + "/bookmarks/4.json", moved)
	game.load_bookmark("4")
	await settle(game)
	check(not game.in_story() and game.current_screen() == "Title" and Inside.dialog(game) != null, "The Book is not in the game any more")
	answer(game, "閉じる")
	game.new_game()
	await settle(game)
	check(game.book.book_id == first_id, "The first Book by default")
	game.settings.language = "en"
	check(TranslationServer.get_locale() == "en", "Language of the screens")
	game.settings.reset()
	check(TranslationServer.get_locale() == game._locale, "And back")
	# Only the picture, until the next click.
	var texts: Array = Inside.block(game.book).main_texts()
	check(not texts.is_empty(), "A text to hide")
	button(game, "StoryButtons/Hide")
	check(game.book.interface_hidden and game.book.paused and not game.book.get_ui_layer().visible and not game.get_node("StoryButtons").visible and not texts[0].visible, "Only the picture is left")
	check(not game.book.audio_session.players.BGM.node.stream_paused, "The music goes on")
	for quiet in [KEY_SHIFT, KEY_META]:
		var key := InputEventKey.new()
		key.keycode = quiet
		key.pressed = true
		root.push_input(key)
	check(game.book.interface_hidden, "Keys of the system do not count")
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_RIGHT
	click.pressed = true
	root.push_input(click)
	check(not game.book.interface_hidden and not game.book.paused and game.book.get_ui_layer().visible and game.get_node("StoryButtons").visible and texts[0].visible and game.current_screen() == "", "Back, without opening the menu")
	game.book.pause()
	game.book.hide_interface()
	game.book.show_interface()
	check(game.book.paused, "The player had stopped it before")
	game.book.resume()
	game.book.hide_interface()
	game.open_screen("Menu")
	check(not game.book.interface_hidden and game.current_screen() == "Menu", "A screen ends it")
	game.back()
	check(not game.book.paused, "And the story goes on")
	game.book.hide_interface()
	check(game.save_bookmark("5") and game.bookmarks.read("5").state.ui == game.book.capture_bookmark().ui, "Saved while it is hidden")
	check(game.book.restart_segment() and game.book.playing and not game.book.interface_hidden and game.book.get_ui_layer().visible, "Moving ends it")
	game.book.set_process(false)

	# One value for all Books decides which of them can be chosen.
	var entry: Node = game.books[1]
	entry.condition = "cleared_first"
	entry.locked_description = "最初の作品を読み終えると選べます。"
	game.open_screen("Books")
	var offer = game.get_node("Books/List")
	offer._process(0.0)
	check(Inside.cards(offer).size() == 2 and Inside.cards(offer)[1].disabled and not Inside.cards(offer)[0].disabled, "Locked")
	check(Inside.cards(offer)[1].find_children("*", "Label", true, false).any(func(label): return label.text == entry.locked_description), "What to do for it")
	entry.while_locked = "Hidden"
	offer._process(0.0)
	check(Inside.cards(offer).size() == 1, "Hidden")
	game.back()
	game.book.variable_definitions = game.book.variable_definitions + [{"name":"cleared_first","type":"Bool","initial":false,"save_in":"Shared"}]
	game.book.set_variable("cleared_first", true)
	game.show_title()
	await settle(game)
	game.open_screen("Books")
	offer._process(0.0)
	check(game.shared.get("cleared_first") == true and Inside.cards(offer).size() == 2 and not Inside.cards(offer)[1].disabled, "Open %s" % game.shared)
	check(not game._system.values().any(func(values): return values.has("cleared_first")), "Kept in one place")
	game.queue_free()
	await process_frame
	game = open()
	await settle(game)
	check(game.shared.get("cleared_first") == true, "Still there after the next start")
	game.new_game(game.books[1])
	await settle(game)
	check(not game.book.variables.has("cleared_first"), "Not for a Book which does not list it")
	game.new_game(game.books[0])
	await settle(game)

	# Escape opens the menu and leaves it.
	game._unhandled_input(cancel)
	check(game.current_screen() == "Menu", "Escape")
	game._unhandled_input(cancel)
	check(game.current_screen() == "" and game.book.playing, "Escape again")
	game.queue_free()
	await process_frame
	Settings.shared().flush()
	for path in [folder + "/bookmarks", folder]:
		for name in DirAccess.get_files_at(path): DirAccess.remove_absolute(path.path_join(name))
		DirAccess.remove_absolute(path)
	print("Game ", "PASS" if failures == 0 else "FAIL")
	quit(0 if failures == 0 else 1)
