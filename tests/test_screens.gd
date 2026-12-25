extends SceneTree
# The screens of a game which Screens.json describes.
const Screens = preload("res://Core/UI/UiScreens.gd")
const Builder = preload("res://Runtime/Godot/Game/ScreenBuilder.gd")
const SettingsList = preload("res://Runtime/Godot/UI/Kit/SettingsList.gd")
const DEMO := "res://Examples/GameDemo.tscn"
var failures := 0
var folder := "user://test_screens_%d" % OS.get_process_id()

func check(ok: bool, message: String) -> void:
	if ok: return
	failures += 1
	push_error(message)

func _initialize() -> void: call_deferred("run")

func plan(more: String) -> Dictionary:
	var reader := Screens.new()
	var result := reader.read('{"ui_version": 1%s}' % (", " + more if not more.is_empty() else ""))
	last = reader.error
	return result
var last := ""

func opens(buttons: Array) -> Array: return buttons.map(func(item): return item.get("open", item.get("item")))

func check_file() -> void:
	var one := '"books": [{"book": "A"}]'
	var data := plan(one)
	check(last.is_empty() and data.screens.keys() == ["Title", "Menu"], "The least a game has: %s %s" % [last, data.get("screens", {}).keys()])
	check(opens(data.screens.Title.buttons) == ["Start", "Quit"] and data.screens.Title.buttons[0].text == "はじめから" and opens(data.screens.Menu.buttons) == ["Back", "Title"], "No buttons to screens which are left out")
	data = plan(one + ', "screens": {"Load": {}, "Save": {"slots": 5}, "Config": {"items": ["BGM", {"item": "Speed", "text": "はやさ"}]}}')
	check(opens(data.screens.Title.buttons) == ["Start", "Load", "Config", "Quit"] and opens(data.screens.Menu.buttons) == ["Back", "Save", "Load", "Config", "Title"], "Buttons to the used ones")
	check(data.screens.Save.slots == 5 and data.screens.Load.slots == 12 and data.screens.Config.items == [{"item": "BGM", "text": "BGM"}, {"item": "Speed", "text": "はやさ"}], "Settings")
	check(data.screens.Menu.buttons[4].question == Screens.TITLE_QUESTION and data.screens.Menu.design == 2, "Leaving the story asks")
	data = plan('"books": [{"book": "A"}, {"book": "B"}], "screens": {"Title": {"buttons": ["Config", {"open": "Start", "text": "読む"}, "Load"]}, "Load": {}}')
	check(data.screens.has("Books") and data.screens.Title.buttons.map(func(item): return item.text) == ["読む", "つづきから"], "Own order and texts, without the unused one")
	check(plan('"books": [{"book": "A"}, {"book": "B"}]').screens.Title.buttons[0].text == "話を選ぶ", "Several Books are chosen from")
	check(not plan(one + ', "screens": {"Books": {}}').screens.has("Books"), "One is not")
	check(plan(one + ', "screens": {"Title": {"buttons": []}}').screens.Title.buttons == [], "No buttons at all")
	for bad in ['"screens": {"Album": {}}', '"screens": {"Save": {}}', '"screens": {"Title": {"buttons": ["Save"]}}', '"screens": {"Title": {"buttons": ["Quit", "Quit"]}}', '"screens": {"Title": {"design": 3}}', '"screens": {"Title": {"color": 1}}', '"screens": {"Load": {"slots": 0}}',
			'"screens": {"Load": []}', '"books": [{}]', '"books": [{"book": "A", "while_locked": "x"}]', '"story_buttons": {"corner": "middle"}', '"story_buttons": {"buttons": ["Save"]}', '"story_buttons": {"distance": [1]}', '"dialog": {"yes": 1}', '"transition": "a"', '"autosave": 1', '"screens": {"Startup": {"slides": [{"image": ""}]}}', '"music": ""']:
		plan(bad)
		check(not last.is_empty(), "Reject " + bad)
	data = plan(one + ', "pages": [{"name": "HowTo", "title": "遊び方"}, {"name": "Staff"}], "ending_page": "Staff", "screens": {"Gallery": {"items": [{"picture": "Img/a.png"}, {"label": "b", "actions": [{"do": "Open", "target": "Staff"}]}]}, "Encyclopedia": {"entries": [{"name": "c"}]}}')
	check(last.is_empty() and opens(data.screens.Title.buttons) == ["Start", "Gallery", "Encyclopedia", "HowTo", "Quit"] and data.screens.Title.buttons[3].text == "遊び方", "Buttons to pages: %s %s" % [last, opens(data.get("screens", {}).get("Title", {}).get("buttons", []))])
	check(opens(data.screens.Menu.buttons) == ["Back", "Encyclopedia", "Title"] and data.screens.Staff.kind == "Page", "The menu")
	check(data.screens.Gallery.items[0].actions == [{"do": "ShowImage", "picture": "Img/a.png"}] and data.screens.Encyclopedia.while_locked == "Unknown", "What a press does")
	check(opens(plan(one + ', "pages": [{"name": "A"}], "screens": {"Menu": {"buttons": ["A", "Back"]}, "Title": {"buttons": ["Start"]}}').screens.Menu.buttons) == ["A", "Back"], "A page only in the menu")
	for bad in ['"pages": [{}]', '"pages": [{"name": "Title"}]', '"pages": [{"name": "a/b"}]', '"pages": [{"name": "A"}, {"name": "A"}]', '"ending_page": "A"', '"pages": [{"name": "A", "parts": [{"image": ""}]}]', '"screens": {"Title": {"buttons": ["A"]}}',
			'"screens": {"Gallery": {"items": [{}]}}', '"screens": {"Gallery": {"items": [{"label": "a"}]}}', '"screens": {"Gallery": {"items": [{"label": "a", "actions": [{"do": "Open", "target": "Encyclopedia"}]}]}}', '"screens": {"Gallery": {"items": [{"label": "a", "actions": [{"do": "Jump"}]}]}}',
			'"screens": {"Gallery": {"while_locked": "x"}}', '"screens": {"Encyclopedia": {"entries": [{}]}}', '"screens": {"Encyclopedia": {"entries": [{"name": "a", "condition": "a +"}]}}']:
		plan(bad)
		check(not last.is_empty(), "Reject " + bad)
	Screens.new().read("[")
	for file in [Builder.STANDARD, "res://Assets/UI/GameDemo/GameDemo.json"]:
		var source := FileAccess.get_file_as_string(file)
		check(Screens.write(JSON.parse_string(source)) == source, "The usual form of " + file)
	check(Screens.files(plan('"books": [{"book": "A", "picture": "Img/a.png"}], "screens": {"Title": {"music": "Audio/b.ogg"}}')) == [["books/1/picture", "Img/a.png"], ["screens/Title/music", "Audio/b.ogg"]], "The files a game needs")
	check(SettingsList.order(5, 2) == [0, 3, 1, 4, 2] and SettingsList.order(4, 3) == [0, 2, -1, 1, 3] and SettingsList.order(3, 1) == [0, 1, 2], "Settings read down the columns: %s" % [SettingsList.order(4, 3)])

func open(file := "") -> Node:
	var game = load(DEMO).instantiate()
	game.save_folder = folder
	if not file.is_empty():
		var path := folder + "/Screens.json"
		DirAccess.make_dir_recursive_absolute(folder)
		FileAccess.open(path, FileAccess.WRITE).store_string(file)
		game.screens_file = path
	root.add_child(game)
	game.transition = 0.0
	return game

func settle(game: Node) -> void:
	for i in 600:
		await process_frame
		if not game._busy: break
	for i in 3: await process_frame
	if game.in_story(): game.book.set_process(false)

func find(game: Node, screen: String, name: String) -> Control:
	var found: Array = game.get_node(screen).find_children(name, "Control", true, false)
	return found[0] if not found.is_empty() else null

func press(game: Node, screen: String, name: String) -> void:
	var button := find(game, screen, name)
	# The title of the sample wants a second press.
	var twice: bool = "allow" in button and button.allow.is_valid()
	button._button_node.pressed.emit()
	if twice: button._button_node.pressed.emit()

func answer(game: Node, text: String) -> void:
	for item in game._dialog.find_children("*", "Button", true, false):
		if item.text == text: item.pressed.emit(); return
	check(false, "No answer " + text)

# The function which opens a screen, without any screen.
func check_function() -> void:
	var steps = preload("res://Core/Interaction/Functions.gd").new()
	var list := [{"action": "Open Screen", "screen": "Album"}, {"action": "Wait Click"}]
	check(steps.validate(list).is_empty() and not steps.validate([{"action": "Open Screen", "screen": ""}]).is_empty(), "Validation")
	steps.start(list)
	check(steps.step(0.1, {}) == {"kind": "screen", "screen": "Album"}, "Asks the host")
	check(steps.step(0.1, {}).kind == "wait" and steps.waiting.action == "Wait Click", "Goes on without a screen")
	steps.start(list)
	steps.step(0.1, {})
	steps.hold_screen(true)
	check(steps.step(0.1, {}).kind == "wait" and steps.waiting.action == "Open Screen" and steps.step(5.0, {}).kind == "wait", "Waits for the screen")
	steps.hold_screen(false)
	steps.step(0.1, {})
	check(steps.waiting.action == "Wait Click", "Goes on when it is closed")

func click(button := MOUSE_BUTTON_LEFT, at := Vector2(5, 5)) -> void:
	for pressed in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = button
		event.pressed = pressed
		event.position = at
		event.global_position = at
		root.push_input(event)
	await process_frame

# Pages, the gallery, the encyclopedia, and what the story opens.
func check_contents() -> void:
	var game := open()
	await settle(game)
	game.settings.set_volume("Master", 100.0)
	await game.show_title()
	press(game, "Title", "HowTo")
	await process_frame
	check(game.current_screen() == "HowTo" and find(game, "HowTo", "List").parts.size() == 2, "A page")
	var page := find(game, "HowTo", "List")
	page.parts = [{"text": "long\n".repeat(200), "picture": null}]
	page._rebuild()
	for i in 3: await process_frame
	Input.action_press("ui_down")
	for i in 30: await process_frame
	Input.action_release("ui_down")
	check(page._text.get_parent().scroll_vertical > 0, "Keys move a long page")
	await click(MOUSE_BUTTON_RIGHT)
	check(game.current_screen() == "Title", "A right click goes back")
	press(game, "Title", "Gallery")
	var gallery := find(game, "Gallery", "List")
	check(gallery._cards.size() == 3 and gallery._cards[2].disabled and not gallery._cards[0].disabled, "Gallery")
	gallery._cards[0].pressed.emit()
	check(game.has_dialog() and game._viewing, "A large picture")
	await click()
	check(not game.has_dialog() and game.current_screen() == "Gallery", "A press closes only the picture")
	game.back()
	press(game, "Title", "Encyclopedia")
	var words := find(game, "Encyclopedia", "List")
	check(words.chosen == 0 and words._buttons[3].disabled and words._buttons[3].text == "？？？", "Encyclopedia")
	words._buttons[2].pressed.emit()
	check(words.chosen == 2 and words._text.get_child_count() == 3 and words._buttons[2].button_pressed and not words._buttons[0].button_pressed, "Another entry")
	game.shared.demo_cleared = true
	await process_frame
	await process_frame
	check(not words._buttons[3].disabled and words._buttons[3].text == "玄関" and words.chosen == 2, "Unlocked, with the same entry on the page")
	game.shared.clear()
	game.back()
	# The second Book unlocks an entry and opens the encyclopedia at its end.
	await game.new_game(game.books[1])
	await settle(game)
	game.book.set_process(true)
	Engine.time_scale = 20.0
	for i in 3000:
		await process_frame
		if game.current_screen() == "Encyclopedia": break
		var segment = game.book._playing_segment() if game.in_story() else null
		if segment != null: segment.click()
	Engine.time_scale = 1.0
	check(game.current_screen() == "Encyclopedia" and game.book.paused and game.book.playing and game.shared.demo_cleared == true, "The story opens a screen")
	for i in 5: await process_frame
	check(game.book.wanted_screen() == "Encyclopedia" and not find(game, "Encyclopedia", "List")._buttons[3].disabled, "And waits")
	press(game, "Encyclopedia", "Back")
	for i in 600:
		await process_frame
		if game.current_screen() == "Staff" and not game._busy: break
	check(game.current_screen() == "Staff" and not game.in_story() and game.can_go_back(), "Then the page after the story")
	press(game, "Staff", "Back")
	check(game.current_screen() == "Title", "Which leads to the title")
	game.queue_free()
	await process_frame
	# Without a game nothing waits.
	var book = load("res://Examples/BookmarkDemoLunch.tscn").instantiate()
	root.add_child(book)
	book.play_new()
	var ended := [false]
	book.book_finished.connect(func(_id): ended[0] = true)
	for i in 400:
		book.advance(0.2)
		var segment = book._playing_segment()
		if segment != null: segment.click()
		if ended[0]: break
	check(ended[0], "The Book alone goes on")
	book.queue_free()
	await process_frame

# What F5 and an exported game begin with.
func check_opening() -> void:
	check(ProjectSettings.get_setting("application/run/main_scene") == "res://NovelicaProject.tscn", "The first scene")
	# The window has 64 pixels without a display.
	var before := root.size
	root.size = Vector2i(1920, 1080)
	var game = load("res://NovelicaProject.tscn").instantiate()
	game.save_folder = folder
	root.add_child(game)
	game.transition = 0.0
	await settle(game)
	await game.show_title()
	check(game.books.map(func(entry): return entry.title) == ["スウかわいい", "放課後の行き先", "消えたお弁当"], "Stories to choose from")
	check(ScreenTranslations.new().entries(Builder.STANDARD, "en").has("screen:スウかわいい"), "Also in English")
	press(game, "Title", "Start")
	check(game.current_screen() == "Books", "One press is enough")
	var list := find(game, "Books", "List")
	await process_frame
	check(list._cards.all(func(card): return list.get_global_rect().encloses(card.get_global_rect())) and list.size.x <= 1800.0, "Three cards fit side by side")
	find(game, "Books", "List")._cards[0].pressed.emit()
	await settle(game)
	check(game.in_story() and game.book.name == "SuKawaii", "The first one")
	var ui: Control = game.book.get_ui_layer().ui_root
	check(ui.has_node("SpeedSlider") and ui.has_node("PlaybackButtons"), "With the playback controls")
	var menu := find(game, "StoryButtons", "Buttons").get_global_rect()
	check(not menu.intersects(ui.get_node("SpeedSlider").get_global_rect()), "Nothing covers the menu")
	game.queue_free()
	await process_frame
	root.size = before

func check_title() -> void:
	var game := open()
	await settle(game)
	await game.show_title()
	var gallery := find(game, "Title", "Gallery")
	var config := find(game, "Title", "Config")
	var pictures := func(button): return button.get_children().filter(func(child): return child is TextureRect)
	check(pictures.call(gallery).is_empty(), "No picture at first")
	gallery._button_node.pressed.emit()
	check(game.current_screen() == "Title" and pictures.call(gallery).size() == 1, "The first press selects")
	config._button_node.pressed.emit()
	await process_frame
	check(game.current_screen() == "Title" and pictures.call(gallery).is_empty() and pictures.call(config).size() == 1, "Another one")
	config._button_node.pressed.emit()
	check(game.current_screen() == "Config", "The second press opens")
	press(game, "Config", "Back")
	await process_frame
	check(pictures.call(config).is_empty(), "Nothing is selected after coming back")
	config._button_node.pressed.emit()
	check(game.current_screen() == "Title", "Two presses again")
	game.queue_free()
	await process_frame
	game = open('{"ui_version": 1, "books": [{"book": "BookmarkDemo", "scene": "res://Examples/BookmarkDemoBook.tscn"}], "screens": {"Config": {}}}')
	await settle(game)
	find(game, "Title", "Config")._button_node.pressed.emit()
	check(game.current_screen() == "Config", "One press unless told otherwise")
	game.queue_free()
	await process_frame
	for bad in ['"press_twice": 1', '"icons": "a"', '"icons": [1]', '"select_sound": 1']:
		plan('"books": [{"book": "A"}], "screens": {"Title": {%s}}' % bad)
		check(not last.is_empty(), "Reject " + bad)

const ScreenTexts = preload("res://Core/UI/ScreenTexts.gd")
const ScreenTranslations = preload("res://Runtime/Godot/Text/ScreenTranslations.gd")

func sources(more: String) -> Array: return ScreenTexts.items(plan(more)).map(func(item): return item.source)

func check_languages() -> void:
	var one := '"books": [{"book": "A", "title": "題"}]'
	check(sources(one).has("題") and sources(one).has(Screens.TITLE_QUESTION) and not sources(one).has("オン") and not sources(one).has("自動"), "Only what this game shows")
	var all := sources(one + ', "pages": [{"name": "P", "title": "頁", "text": "文", "parts": [{"text": "部"}]}], "screens": {"Config": {}, "Load": {}, "Gallery": {"items": [{"label": "絵", "actions": [{"do": "OpenLink", "link": "https://a.b"}]}]}, "Encyclopedia": {"entries": [{"name": "人", "category": "類", "text": "説"}]}}')
	for text in ["頁", "文", "部", "絵", "人", "類", "説", "オン", "{value} 文字/秒", "まだありません", ScreenTexts.LEAVE, ScreenTexts.RESET]: check(all.has(text), "Item " + text)
	check(not all.has("？？？") and not all.has("English") and not all.has("日本語") and all.size() == all.reduce(func(seen, text): return seen if text in seen else seen + [text], []).size(), "Once each, without names of languages")
	# The table for translators, beside a file of its own.
	var home := folder + "/lang"
	DirAccess.make_dir_recursive_absolute(home)
	var file := home + "/Screens.json"
	var tools := ScreenTranslations.new()
	var report := tools.update_screens(file, plan(one), "en")
	check(tools.error.is_empty() and report.untranslated == report.total and ScreenTranslations.languages(file) == ["en"], "New language " + tools.error)
	var table := home + "/Translations/en.csv"
	var csv := FileAccess.get_file_as_string(table)
	check(FileAccess.get_file_as_string(table + ".import").contains("skip"), "Godot leaves the table alone")
	FileAccess.open(table, FileAccess.WRITE).store_string(csv.replace("題,未翻訳,,題,,", "題,未翻訳,,題,Title,"))
	report = tools.update_screens(file, plan(one), "en")
	check(report.translated == 1 and tools.translation(file, "en").get_message("題") == "Title" and tools.translation(file, "ko") == null, "Taken from the table: %s" % report)
	# The text at the same place has changed: the translation is looked at again.
	report = tools.update_screens(file, plan(one.replace("題", "新しい題")), "en")
	var moved: Dictionary = tools.entries(file, "en")
	check(report.review == 1 and moved["screen:新しい題"].text == "Title" and moved["screen:新しい題"].source == "題" and not moved.has("screen:題"), "Follows the text: %s" % report)
	var shown: Dictionary = ScreenTexts.replaced(plan(one.replace("題", "新しい題")), moved)
	check(shown.books[0].title == "Title" and shown.screens.Title.buttons[0].text == "はじめから", "A preview")
	for name in DirAccess.get_files_at(home + "/Translations"): DirAccess.remove_absolute(home + "/Translations/" + name)
	DirAccess.remove_absolute(home + "/Translations")
	DirAccess.remove_absolute(home)
	# In the game, live and only in its own language.
	var game := open()
	await settle(game)
	await game.show_title()
	var label := func(name): var button: Button = find(game, "Title", name)._button_node; return button.atr(button.text)
	check(label.call("Config") == "コンフィグ", "Original")
	game.settings.language = "en"
	await process_frame
	await process_frame
	check(label.call("Config") == "Settings" and tr("はい") == "Yes", "English: " + label.call("Config"))
	press(game, "Title", "Config")
	await process_frame
	var speed := find(game, "Config", "TextSpeed")
	check(speed.find_children("*", "Label", true, false).any(func(l): return l.text.contains("chars/s") or l.text == "All at once"), "Texts with a value: %s" % [speed.find_children("*", "Label", true, false).map(func(l): return l.text)])
	game.settings.language = ""
	TranslationServer.set_locale("en")
	await process_frame
	check(label.call("Config") == "コンフィグ", "The original on an English computer")
	await process_frame
	check(speed.find_children("*", "Label", true, false).any(func(l): return l.text.contains("文字/秒") or l.text == "一度に表示"), "And back again")
	game.queue_free()
	await process_frame

func run() -> void:
	check_file()
	check_function()
	await check_contents()
	await check_title()
	await check_opening()
	await check_languages()
	var game := open()
	await settle(game)
	check(game.current_screen() == "Startup" and game.books.size() == 2 and game._screens().size() == 13, "All screens %s" % [game._screens()])
	var slides := find(game, "Startup", "Slides")
	check(slides.get_child(0).visible and slides.get_child(1).design == 2, "Slides")
	slides.skip()
	slides.skip()
	await settle(game)
	check(game.current_screen() == "Title" and game._music.playing and game._backdrop.visible, "Title with music")
	check(find(game, "Title", "Load")._button_node.disabled, "Nothing to continue")
	press(game, "Title", "Config")
	find(game, "Config", "SE")._slider.value = 30.0
	find(game, "Config", "Quake")._toggle.button_pressed = false
	check(game.settings.get_volume("SE") == 30.0 and game.settings.get_override("main_text", "quake_enabled") == false, "Config")
	press(game, "Config", "Reset")
	answer(game, "はい")
	check(game.settings.get_volume("SE") == 100.0, "Reset")
	press(game, "Config", "Back")
	press(game, "Title", "Start")
	check(game.current_screen() == "Books", "Choose a Book")
	find(game, "Books", "List")._cards[1].pressed.emit()
	await settle(game)
	check(game.in_story() and game.current_screen() == "" and game.get_node("StoryButtons").visible and not game._backdrop.visible and game._entry == game.books[1], "The chosen Book runs")
	press(game, "StoryButtons", "Hide")
	check(game.book.interface_hidden and not game.get_node("StoryButtons").visible, "Hide")
	game.book.show_interface()
	press(game, "StoryButtons", "Menu")
	check(game.current_screen() == "Menu" and game.book.paused, "Menu")
	press(game, "Menu", "Save")
	find(game, "Save", "List")._cards["2"].button.pressed.emit()
	check(game.bookmarks.has("2"), "Save")
	press(game, "Save", "Back")
	press(game, "Menu", "Load")
	await process_frame
	check(not find(game, "Load", "Delete").visible, "No deletion during the story")
	press(game, "Load", "Back")
	press(game, "Menu", "Title")
	answer(game, "はい")
	await settle(game)
	check(game.current_screen() == "Title" and not game.in_story(), "To the title")
	press(game, "Title", "Load")
	await process_frame
	await process_frame
	check(find(game, "Load", "Delete").visible, "Deletion from the title")
	press(game, "Load", "Delete")
	check(find(game, "Load", "List").deleting, "Delete mode")
	await click(MOUSE_BUTTON_RIGHT)
	check(not find(game, "Load", "List").deleting and game.current_screen() == "Load", "A right click first ends the delete mode")
	find(game, "Load", "List")._cards["2"].button.pressed.emit()
	await settle(game)
	check(game.in_story() and game._entry == game.books[1], "Load")
	game.queue_free()
	await process_frame

	# A small game: one Book, two screens left out, and an own screen of Godot.
	var small := '{"ui_version": 1, "books": [{"book": "BookmarkDemo", "scene": "res://Examples/BookmarkDemoBook.tscn"}], "autosave": false, "dialog": {"yes": "うん"}, "story_buttons": {"buttons": ["Menu"], "corner": "bottom_right", "distance": [20, 10]}, "screens": {"Title": {"design": 2}}}'
	game = open(small)
	await settle(game)
	check(game.current_screen() == "Title" and game.get_node_or_null("Load") == null and find(game, "Title", "Load") == null and not game.autosave and game.yes_text == "うん", "A small game")
	press(game, "Title", "Start")
	await settle(game)
	check(game.in_story() and find(game, "StoryButtons", "Hide") == null, "Starts without choosing")
	var over := find(game, "StoryButtons", "Buttons")
	check(over.get_global_rect().end == root.get_visible_rect().size - Vector2(20, 10), "In the corner: %s" % over.get_global_rect())
	game.queue_free()
	await process_frame
	var own := NovelicaScreen.new()
	own.name = "Title"
	game = load(DEMO).instantiate()
	game.save_folder = folder
	game.add_child(own)
	root.add_child(game)
	await settle(game)
	check(game.get_node("Title") == own and own.get_child_count() == 0 and game.get_node_or_null("Load") != null, "An own screen takes the place")
	game.queue_free()
	await process_frame
	game = open('{"ui_version": 1, "screens": {"Album": {}}}')
	await settle(game)
	check(game._dialog != null and not game.in_story(), "A mistake is shown")
	game.queue_free()
	await process_frame
	NovelicaGame.Settings.shared().flush()
	for path in [folder + "/bookmarks", folder]:
		if not DirAccess.dir_exists_absolute(path): continue
		for name in DirAccess.get_files_at(path): DirAccess.remove_absolute(path.path_join(name))
		DirAccess.remove_absolute(path)
	print("Screens ", "PASS" if failures == 0 else "FAIL")
	quit(0 if failures == 0 else 1)
