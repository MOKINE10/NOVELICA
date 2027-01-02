extends SceneTree
# The screens of a game which Screens.json describes.
const Inside = preload("res://tests/helpers/Inside.gd")
const Screens = preload("res://Core/UI/UiScreens.gd")
const Builder = preload("res://Runtime/Godot/Game/ScreenBuilder.gd")
const Templates = preload("res://Core/UI/ScreenTemplates.gd")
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

# The names of the elements of a screen which are buttons.
func buttons(screen: Dictionary) -> Array: return screen.elements.filter(func(item): return item.type.ends_with("Button")).map(func(item): return item.name)

func check_file() -> void:
	var one := '"books": [{"book": "A"}]'
	var data := plan(one)
	check(last.is_empty() and data.screens.is_empty(), "No screen comes by itself: " + last)
	data = plan(one + ', "screens": {"Title": {}, "Extra": {"role": "Story"}}')
	check(data.screens.Title == Screens.SCREEN and data.screens.Extra.role == "Story", "What the file leaves out: %s" % data.get("screens"))
	for bad in ['"screens": {"a/b": {}}', '"screens": {"": {}}', '"screens": {"Title": {"design": 3}}', '"screens": {"Title": {"color": 1}}', '"screens": {"Title": {"role": "Page"}}', '"screens": {"Title": {"over": 1}}', '"screens": {"Title": {"icon_size": [1]}}',
			'"screens": {"Load": []}', '"books": [{}]', '"books": [{"book": "A", "while_locked": "x"}]', '"pages": []', '"story_buttons": {}', '"dialog": {"yes": 1}', '"dialog": {"design": 3}', '"transition": "a"', '"autosave": 1', '"story_right_click": "Hide"', '"music": ""']:
		plan(bad)
		check(not last.is_empty(), "Reject " + bad)
	# The larger elements with their entries.
	var with := func(type: String, settings: String) -> Array:
		var reader := Screens.new()
		reader.read('{"ui_version": 1, "screens": {"Title": {}, "P": {"elements": [{"name": "A", "type": "%s", "settings": %s}]}}}' % [type, settings])
		return [reader.error, reader.warnings.size()]
	for good in [["Gallery", '{"pictures": [{"label": "a", "on_press": "Open Screen", "screen": "P", "condition": "a > 1"}]}'], ["Encyclopedia", '{"items": [{"name": "a"}]}'], ["PageText", '{"text": "a", "parts": [{"text": "b"}]}'], ["Slides", '{"slides": [{"text": "a"}]}'], ["HideButton", "{}"], ["UiScaleSlider", "{}"]]:
		check(with.call(good[0], good[1]) == ["", 0], "Accept %s: %s" % [good, with.call(good[0], good[1])])
	for bad in [["Gallery", '{"pictures": [1]}'], ["Gallery", '{"pictures": 1}'], ["Encyclopedia", '{"items": [{"name": "a", "condition": "a +"}]}']]:
		check(not with.call(bad[0], bad[1])[0].is_empty(), "Reject %s" % [bad])
	# What leads nowhere is told, but keeps nothing from being saved.
	check(with.call("Gallery", '{"pictures": [{"label": "a", "on_press": "Open Screen", "screen": "Q"}]}') == ["", 1] and with.call("Slides", '{"next_screen": "Q"}') == ["", 1], "Warnings")
	var reader := Screens.new()
	reader.read('{"ui_version": 1, "ending_screen": "X", "screens": {"Title": {"elements": [{"name": "A", "type": "Button", "actions": [{"do": "Open", "target": "Over"}]}]}, "Over": {"role": "Story"}}}')
	check(reader.error.is_empty() and reader.warnings.size() == 2, "Neither a missing screen nor one over the story can be opened: %s" % [reader.warnings])
	Screens.new().read("[")
	for file in [Builder.STANDARD, "res://Assets/UI/GameDemo/GameDemo.json"]:
		var source := FileAccess.get_file_as_string(file)
		check(Screens.write(JSON.parse_string(source)) == source, "The usual form of " + file)
		var builder := Builder.new()
		check(builder.read(file) and builder.warnings.is_empty(), "Every button leads somewhere: %s %s" % [builder.error, builder.warnings])
		check(builder.for_story() == ["Save", "Gallery", "Encyclopedia", "HowTo", "Staff"], "What the story can open: %s" % [builder.for_story()])
	check(Screens.files(plan('"books": [{"book": "A", "picture": "Img/a.png"}], "screens": {"Title": {"music": "Audio/b.ogg", "elements": [{"name": "G", "type": "Gallery", "settings": {"pictures": [{"picture": "Img/c.png", "image": "Img/d.png"}]}}]}}')).map(func(item): return item[1]) == ["Img/a.png", "Audio/b.ogg", "Img/c.png", "Img/d.png"], "The files a game needs")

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
		if not Inside.busy(game): break
	for i in 3: await process_frame
	if game.in_story(): game.book.set_process(false)

func find(game: Node, screen: String, name: String) -> Control:
	var found: Array = game.get_node(screen).find_children(name, "Control", true, false)
	return found[0] if not found.is_empty() else null

func press(game: Node, screen: String, name: String) -> void:
	var button := find(game, screen, name)
	# The title of the sample wants a second press.
	var twice: bool = "allow" in button and button.allow.is_valid()
	Inside.button(button).pressed.emit()
	if twice: Inside.button(button).pressed.emit()

func answer(game: Node, text: String) -> void:
	for item in Inside.dialog(game).find_children("*", "Button", true, false):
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

# What a right click does during the story, and that Esc and the screens stay as they are.
func check_right_click(game: Node) -> void:
	check(game.story_right_click == "Open Menu", "The menu by default")
	await click(MOUSE_BUTTON_RIGHT)
	check(game.current_screen() == "Menu" and game.book.paused, "A right click opens the menu")
	await click(MOUSE_BUTTON_RIGHT)
	check(game.current_screen() == "" and not game.book.paused, "And closes it")
	game.story_right_click = "Hide Interface"
	await click(MOUSE_BUTTON_RIGHT)
	check(game.book.interface_hidden and game.book.paused and game.current_screen() == "", "A right click leaves only the picture")
	await click(MOUSE_BUTTON_RIGHT)
	check(not game.book.interface_hidden and not game.book.paused and game.current_screen() == "", "And brings the rest back")
	for choice in ["Hide Interface", "Nothing"]:
		game.story_right_click = choice
		var key := InputEventAction.new()
		key.action = "ui_cancel"
		key.pressed = true
		root.push_input(key)
		await process_frame
		check(game.current_screen() == "Menu", "Esc opens the menu with " + choice)
		await click(MOUSE_BUTTON_RIGHT)
		check(game.current_screen() == "" and not game.book.interface_hidden, "A right click goes back with " + choice)
	await click(MOUSE_BUTTON_RIGHT)
	check(game.current_screen() == "" and not game.book.interface_hidden and not game.book.paused, "Nothing")
	game.story_right_click = "Open Menu"

# Pages, the gallery, the encyclopedia, and what the story opens.
func check_contents() -> void:
	var game := open()
	await settle(game)
	game.settings.set_volume("Master", 100.0)
	await game.show_title()
	press(game, "Title", "HowTo")
	await process_frame
	check(game.current_screen() == "HowTo" and find(game, "HowTo", "Text").parts.size() == 1, "A page")
	var page := find(game, "HowTo", "Text")
	page.text = "long\n".repeat(200)
	for i in 3: await process_frame
	Input.action_press("ui_down")
	for i in 30: await process_frame
	Input.action_release("ui_down")
	check(page._text.get_parent().scroll_vertical > 0, "Keys move a long page")
	await click(MOUSE_BUTTON_RIGHT)
	check(game.current_screen() == "Title", "A right click goes back")
	press(game, "Title", "Gallery")
	var gallery := find(game, "Gallery", "List")
	check(Inside.cards(gallery).size() == 3 and Inside.cards(gallery)[2].disabled and not Inside.cards(gallery)[0].disabled, "Gallery")
	Inside.cards(gallery)[0].pressed.emit()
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
		var segment = Inside.segment(game.book) if game.in_story() else null
		if segment != null: segment.click()
	Engine.time_scale = 1.0
	check(game.current_screen() == "Encyclopedia" and game.book.paused and game.book.playing and game.shared.demo_cleared == true, "The story opens a screen")
	for i in 5: await process_frame
	check(game.book.wanted_screen() == "Encyclopedia" and not find(game, "Encyclopedia", "List")._buttons[3].disabled, "And waits")
	press(game, "Encyclopedia", "Back")
	for i in 600:
		await process_frame
		if game.current_screen() == "Staff" and not Inside.busy(game): break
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
		var segment = Inside.segment(book)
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
	check(Inside.cards(list).all(func(card): return list.get_global_rect().encloses(card.get_global_rect())) and list.size.x <= 1800.0, "Three cards fit side by side")
	Inside.cards(find(game, "Books", "List"))[0].pressed.emit()
	await settle(game)
	check(game.in_story() and game.book.name == "SuKawaii", "The first one")
	var ui: Control = game.book.get_ui_layer().ui_root
	check(ui.has_node("SpeedSlider") and ui.has_node("PlaybackButtons"), "With the playback controls")
	var menu := find(game, "StoryButtons", "Menu").get_global_rect().merge(find(game, "StoryButtons", "Hide").get_global_rect())
	check(not menu.intersects(ui.get_node("SpeedSlider").get_global_rect()), "Nothing covers the menu")
	game.queue_free()
	await process_frame
	root.size = before

# A game of templates around one Book.
func small(kinds: Array, more := {}) -> String:
	return Screens.write({"ui_version": 2, "books": [{"book": "BookmarkDemo", "scene": "res://Examples/BookmarkDemoBook.tscn"}], "screens": Templates.new().several(kinds)}.merged(more, true))

func check_title() -> void:
	var game := open()
	await settle(game)
	await game.show_title()
	var gallery := find(game, "Title", "Gallery")
	var config := find(game, "Title", "Config")
	var pictures := func(button): return button.get_children(true).filter(func(child): return child is TextureRect)
	check(pictures.call(gallery).is_empty(), "No picture at first")
	Inside.button(gallery).pressed.emit()
	check(game.current_screen() == "Title" and pictures.call(gallery).size() == 1, "The first press selects")
	Inside.button(config).pressed.emit()
	await process_frame
	check(game.current_screen() == "Title" and pictures.call(gallery).is_empty() and pictures.call(config).size() == 1, "Another one")
	Inside.button(config).pressed.emit()
	check(game.current_screen() == "Config", "The second press opens")
	press(game, "Config", "Back")
	await process_frame
	check(pictures.call(config).is_empty(), "Nothing is selected after coming back")
	Inside.button(config).pressed.emit()
	check(game.current_screen() == "Title", "Two presses again")
	game.queue_free()
	await process_frame
	game = open(small(["Title", "Config"]))
	await settle(game)
	Inside.button(find(game, "Title", "Config")).pressed.emit()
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
	var one := '"books": [{"book": "A", "title": "題"}], "screens": {"Title": {"elements": [{"name": "B", "type": "Button", "settings": {"text": "押す", "active_text": "やめる"}, "actions": [{"do": "Title", "question": "戻る？"}]}]}}'
	check(sources(one).has("題") and sources(one).has("押す") and sources(one).has("戻る？") and not sources(one).has("やめる"), "Only what this game shows: %s" % [sources(one)])
	var all := []
	# The title and its buttons stand below each other, in the middle together.
	var column: Array = Templates.new().make("Title", "題").elements.slice(1)
	var spans := column.map(func(item): return [item.place.distance[1] - item.place.size[1] * 0.5, item.place.distance[1] + item.place.size[1] * 0.5])
	check(range(1, spans.size()).all(func(i): return spans[i][0] >= spans[i - 1][1]) and is_equal_approx(spans[0][0], -spans.back()[1]), "Title screen: %s" % [spans])
	var data := {"ui_version": 2, "screens": Templates.new().several(["Config", "Load", "Save"])}
	var file_text := func(value: Dictionary) -> Dictionary: return Screens.new().resolve(JSON.parse_string(JSON.stringify(value)))
	data.screens.Extra = {"elements": [{"name": "P", "type": "PageText", "settings": {"text": "文", "parts": [{"text": "部"}]}}, {"name": "S", "type": "Slides", "settings": {"slides": [{"text": "絵札"}]}},
		{"name": "G", "type": "Gallery", "settings": {"unknown": "？？？", "pictures": [{"label": "絵", "on_press": "Open Link", "link": "https://a.b"}]}}, {"name": "E", "type": "Encyclopedia", "settings": {"items": [{"name": "人", "category": "類", "text": "説"}]}},
		{"name": "L", "type": "BookmarkList", "settings": {"mode": "Load", "load_guide": "読む", "save_guide": "残す"}}, {"name": "Lang", "type": "LanguageButtons", "settings": {"languages": "日本語"}}]}
	for item in ScreenTexts.items(file_text.call(data)): all.append(item.source)
	for text in ["文", "部", "絵札", "絵", "人", "類", "説", "読む", "全体", Templates.RESET_QUESTION, ScreenTexts.LEAVE]: check(all.has(text), "Item " + text)
	check(not all.has("？？？") and not all.has("残す") and not all.has("日本語") and all.size() == all.reduce(func(seen, text): return seen if text in seen else seen + [text], []).size(), "Once each, without names of languages")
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
	check(shown.books[0].title == "Title" and shown.screens.Title.elements[0].settings.text == "押す", "A preview")
	for name in DirAccess.get_files_at(home + "/Translations"): DirAccess.remove_absolute(home + "/Translations/" + name)
	DirAccess.remove_absolute(home + "/Translations")
	DirAccess.remove_absolute(home)
	# In the game, live and only in its own language.
	var game := open()
	await settle(game)
	await game.show_title()
	var label := func(name): var button: Button = Inside.button(find(game, "Title", name)); return button.atr(button.text)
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
	check(slides._pages[0].visible and slides._pages[1].design == 2, "Slides")
	slides.skip()
	slides.skip()
	await settle(game)
	check(game.current_screen() == "Title" and Inside.music(game).playing and game._backdrop.visible, "Title with music")
	check(Inside.button(find(game, "Title", "Load")).disabled, "Nothing to continue")
	press(game, "Title", "Config")
	Inside.slider(find(game, "Config", "SE")).value = 30.0
	find(game, "Config", "Quake")._toggle.button_pressed = false
	check(game.settings.get_volume("SE") == 30.0 and game.settings.get_override("main_text", "quake_enabled") == false, "Config")
	press(game, "Config", "Reset")
	answer(game, "はい")
	await process_frame
	await process_frame
	check(game.settings.get_volume("SE") == 100.0, "Reset")
	press(game, "Config", "Back")
	press(game, "Title", "Start")
	check(game.current_screen() == "Books", "Choose a Book")
	Inside.cards(find(game, "Books", "List"))[1].pressed.emit()
	await settle(game)
	check(game.in_story() and game.current_screen() == "" and game.get_node("StoryButtons").visible and not game._backdrop.visible and game._entry == game.books[1], "The chosen Book runs")
	press(game, "StoryButtons", "Hide")
	check(game.book.interface_hidden and not game.get_node("StoryButtons").visible, "Hide")
	game.book.show_interface()
	await check_right_click(game)
	press(game, "StoryButtons", "Menu")
	check(game.current_screen() == "Menu" and game.book.paused, "Menu")
	press(game, "Menu", "Save")
	Inside.cards(find(game, "Save", "List"))["2"].button.pressed.emit()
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
	Inside.cards(find(game, "Load", "List"))["2"].button.pressed.emit()
	await settle(game)
	check(game.in_story() and game._entry == game.books[1], "Load")
	game.queue_free()
	await process_frame

	# A small game: one Book and few screens.
	game = open(small(["Title", "StoryButtons"], {"autosave": false, "dialog": {"yes": "うん"}}))
	await settle(game)
	check(game.current_screen() == "Title" and game.get_node_or_null("Load") == null and find(game, "Title", "Load") == null and not game.autosave and game.yes_text == "うん", "A small game")
	game.open_screen("StoryButtons")
	check(game.current_screen() == "Title", "What lies over the story is no screen to open")
	press(game, "Title", "Start")
	await settle(game)
	check(game.in_story() and game.get_node("StoryButtons").visible, "Starts without choosing")
	# Larger texts and buttons keep their distance from the side they belong to.
	var over := find(game, "StoryButtons", "Menu")
	NovelicaPlayer.Places.put(over, [1, 1, 1, 1], Rect2(root.get_visible_rect().size - Vector2(260, 90), Vector2(240, 80)), root.get_visible_rect().size)
	var view = NovelicaPlayer.ScreenView.shared()
	view.hold_elements(game.get_node("StoryButtons"))
	var before: float = view.display.ui_scale
	view.set_elements(0.0)
	view.display.ui_scale = 150.0
	view.changed.emit()
	await process_frame
	var end: Vector2 = over.get_global_transform_with_canvas() * over.size
	check(end.is_equal_approx(root.get_visible_rect().size - Vector2(20, 10) * view.story_scale()), "In the corner: %s of %s at %s" % [end, root.get_visible_rect().size, view.story_scale()])
	view.display.ui_scale = before
	view.changed.emit()
	game.queue_free()
	await process_frame
	# What only Godot knows lies on a screen like any other element.
	game = load(DEMO).instantiate()
	game.save_folder = folder
	var own := Tree.new()
	own.name = "Own"
	game.get_node("Title").add_child(own)
	root.add_child(game)
	await settle(game)
	check(own in game.get_node("Title").elements() and find(game, "Title", "Start") != null, "Own nodes beside the others")
	game.queue_free()
	await process_frame
	game = open('{"ui_version": 1, "screens": {"Album": {"color": 1}}}')
	await settle(game)
	check(Inside.dialog(game) != null and not game.in_story(), "A mistake is shown")
	game.queue_free()
	await process_frame
	NovelicaPlayer.Settings.shared().flush()
	for path in [folder + "/bookmarks", folder]:
		if not DirAccess.dir_exists_absolute(path): continue
		for name in DirAccess.get_files_at(path): DirAccess.remove_absolute(path.path_join(name))
		DirAccess.remove_absolute(path)
	print("Screens ", "PASS" if failures == 0 else "FAIL")
	quit(0 if failures == 0 else 1)
