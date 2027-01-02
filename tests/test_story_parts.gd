extends SceneTree
# Panels, lists, maps, forms, messages and what buttons do in a story.
const Inside = preload("res://tests/helpers/Inside.gd")
const Core = preload("res://Core/UI/UiLinks.gd")
const FormRules = preload("res://Core/Interaction/FormRules.gd")
const Rules = preload("res://Core/Interaction/InputRules.gd")
const Steps = preload("res://Core/Interaction/Functions.gd")
const UiTexts = preload("res://Core/UI/UiTexts.gd")
const UiFile = preload("res://Core/UI/UiFile.gd")
const Actions = preload("res://Runtime/Godot/UI/Actions.gd")
const Elements = preload("res://Runtime/Godot/UI/UiElements.gd")
const Translations = preload("res://Runtime/Godot/Text/Translations.gd")
const DEMO := "res://Examples/UiPartsDemo.tscn"
var failures := 0

func check(ok: bool, message: String) -> void:
	if ok: return
	failures += 1
	push_error(message)

func _initialize() -> void: call_deferred("run")
func run() -> void:
	root.size = Vector2i(1920, 1080)
	check_links()
	check_form_rules()
	check_texts()
	check_file()
	await check_story()
	await check_rebuilt()
	await check_game()
	await check_panel()
	await check_form()
	await check_form_size()
	await check_lists()
	await check_scene_question()
	await check_sounds()
	await check_options()
	print("Story parts ", "PASS" if failures == 0 else "FAIL")
	quit(0 if failures == 0 else 1)

func check_links() -> void:
	var types := {"Phone": "Panel", "Level": "Slider"}
	for good in [[], [{"do": "Show", "target": "Phone"}, {"do": "ToggleShown", "target": "Phone"}], [{"do": "SetVariable", "variable": "a", "expression": "a + 1", "operation": "Add"}], [{"do": "SetValue", "target": "Level", "value": "3.0", "when": "a > 1"}], [{"do": "ShowToast", "text": ""}]]:
		check(Core.validate({"pressed": good}, "Button", types).is_empty(), "Accept %s: %s" % [good, Core.validate({"pressed": good}, "Button", types)])
	for bad in [{}, [1], [{"do": "Jump"}], [{"do": "Show"}], [{"do": "Show", "target": ""}], [{"do": "SetValue", "target": "Phone", "value": "1"}], [{"do": "SetVariable", "variable": "a b", "expression": "1"}], [{"do": "SetVariable", "variable": "a", "expression": "1 +"}],
			[{"do": "SetVariable", "variable": "a", "expression": "1", "operation": "Power"}], [{"do": "SetValue", "target": "Level"}], [{"do": "SetValue", "target": "Level", "value": 1}], [{"do": "Show", "target": "Phone", "when": "("}], [{"do": "Show", "target": "Phone", "value": "1"}]]:
		check(not Core.validate({"pressed": bad}, "Button", types).is_empty(), "Reject %s" % [bad])
	check(not Core.validate({"pressed": []}, "Slider", types).is_empty() and not Core.validate({"reached": [{"do": "Hide", "target": "Phone"}]}, "Slider", types).is_empty() and Core.validate({"reached": [{"do": "Hide", "target": "Phone", "at": 5}]}, "Slider", types).is_empty(), "Events of an element")
	check(Core.is_address("https://a.b") and not Core.is_address("file:///etc") and not Core.is_address("javascript:1"), "Addresses")
	check(Core.fill_link("https://a.b/{x}?q={y}&z={none}&x={x}", {"x": 3, "y": "あ &"}) == "https://a.b/3?q=%E3%81%82%20%26&z={none}&x=3", "Values in a link: " + Core.fill_link("https://a.b/{x}?q={y}&z={none}&x={x}", {"x": 3, "y": "あ &"}))

func q(name_of: String, type: String, more := {}) -> Dictionary: return FormRules.QUESTION.merged({"name": name_of, "type": type, "options": "a | 1\nb | 2"}, true).merged(more, true)

func check_form_rules() -> void:
	var pages := [{"title": "", "questions": [q("one", "Choice"), q("many", "Toggle", {"options": "x | k\ny | l", "required": false})]}, {"title": "", "questions": [q("age", "Text", {"numeric": true, "required": false}), q("level", "Slider"), q("place", "Dropdown")]}]
	check(FormRules.validate(pages).is_empty(), "A form: " + FormRules.validate(pages))
	for bad in [[], [{"questions": [q("", "Text")]}], [{"questions": [q("a", "Text"), q("a", "Text")]}], [{"questions": [q("a", "Choice", {"options": ""})]}], [{"questions": [q("a", "Slider", {"max_value": 0.0})]}], [{"questions": [q("名前", "Text")]}]]:
		check(not FormRules.validate(bad).is_empty(), "Reject form %s" % [bad])
	var values := {}
	for page in pages:
		for item in page.questions: values[item.name] = FormRules.initial(item)
	check(values == {"one": null, "many": [false, false], "age": "", "level": 50, "place": null}, "Nothing is chosen at first: %s" % [values])
	check(FormRules.missing(pages[0], values) == ["one"] and FormRules.missing(pages[1], values) == ["place"], "Required ones")
	values.age = "x"
	check(FormRules.missing(pages[1], values) == ["age", "place"], "A text which is no number")
	values.merge({"one": 2, "many": [false, true], "age": "１２", "place": 1}, true)
	var stored := {"age": 5}
	Rules.store(stored, "f", FormRules.answer(pages, values))
	check(stored.f_one == 2 and stored.f_many_k == false and stored.f_many_l == true and stored.f_age == 12 and stored.f_place == 1 and stored.f_level == 50, "Answers become variables: %s" % [stored])
	values.age = ""
	check(not FormRules.answer(pages, values).has("age"), "No answer leaves the variable alone")
	check(Rules.valid_answer(FormRules.sample(pages)), "A sample for the editor")

	var scenes := [{"title": "", "questions": [q("scene", "Scene", {"options": "1位\n2位\n3位 | third"}), q("one", "Scene", {"options": "これ"})]}]
	check(FormRules.validate(scenes, true).is_empty() and FormRules.places("a\nb | x").map(func(p): return p.key) == ["1", "x"] and FormRules.places("a")[0].key == "", "Places")
	check(not FormRules.validate([{"questions": [q("a", "Scene", {"options": "x | k\ny | k"})]}]).is_empty() and not FormRules.validate([{"questions": [q("a", "Scene", {"options": ""})]}]).is_empty(), "Reject places")
	check(not FormRules.validate([{"questions": [q("cancelled", "Text")]}], true).is_empty() and FormRules.validate([{"questions": [q("cancelled", "Text")]}]).is_empty(), "The name which tells of leaving")
	values = {"scene": FormRules.initial(scenes[0].questions[0]), "one": FormRules.initial(scenes[0].questions[1])}
	check(FormRules.missing(scenes[0], values) == ["scene", "one"], "No scene yet")
	values = {"scene": [4, null, 9], "one": [2]}
	stored = {}
	Rules.store(stored, "f", FormRules.answer(scenes, values, true))
	check(FormRules.answer(scenes, values, true) == {"scene_1": 4, "scene_third": 9, "one": 2, "cancelled": false} and stored.f_scene_1 == 4 and stored.f_scene_third == 9 and stored.f_one == 2 and stored.f_cancelled == false and not stored.has("f_scene_2"), "Numbers of scenes: %s" % [stored])

func check_texts() -> void:
	var data := [{"title": "T", "text": "", "questions": [{"name": "n", "type": "Choice", "label": "L", "options": "はい | true\nいいえ | 2"}, {"name": "m", "type": "Toggle", "label": "", "options": "[x] 絵 | art"}]}]
	check(UiTexts.collect("pages", data) == [["pages/0/title", "T"], ["pages/0/questions/n/label", "L"], ["pages/0/questions/n/options/true", "はい"], ["pages/0/questions/n/options/2", "いいえ"], ["pages/0/questions/m/options/art", "絵"]], "Texts to translate: %s" % [UiTexts.collect("pages", data)])
	var other := UiTexts.replaced("pages", data, {"pages/0/title": "Title", "pages/0/questions/n/options/true": "yes", "pages/0/questions/m/options/art": "Art"})
	check(other[0].title == "Title" and Rules.options(other[0].questions[0].options).map(func(o): return [o.text, o.value]) == [["yes", true], ["いいえ", 2]] and Rules.toggles(other[0].questions[1].options)[0] == Rules.toggles("[x] Art | art")[0], "Values stay the same")
	var same := [{"name": "s", "type": "Choice", "options": "a | 0\nb | 1\nc | 0"}]
	check(UiTexts.collect("p", same).map(func(line): return line[0]) == ["p/s/options/0", "p/s/options/1", "p/s/options/0#2"], "Lines with the same value")
	check(UiTexts.replaced("p", same, {"p/s/options/0": "A", "p/s/options/0#2": "C"})[0].options == "A | 0\nb | 1\nC | 0", "Each has its own text")
	check(data[0].title == "T", "The source is not touched")

func check_file() -> void:
	var file := UiFile.new()
	var read := func(item: String) -> String:
		file.read('{"ui_version": 1, "elements": [{"name": "SeekBar", "type": "SeekBar"}, %s]}' % item)
		return file.error
	check(read.call('{"name": "P", "type": "Panel", "condition": "a > 1", "children": [{"name": "L", "type": "List", "children": []}, {"name": "B", "type": "Button", "condition": "b", "actions": [{"do": "Close"}, {"do": "Back"}]}]}').is_empty(), "Panel with elements: " + file.error)
	check(file.events.variables_changed.size() == 2, "Conditions become events: %s" % [file.events])
	for bad in ['{"name": "P", "type": "Panel", "condition": "a >"}', '{"name": "P", "type": "Form", "children": []}', '{"name": "B", "type": "Button", "events": {"pressed": [{"do": "Jump"}]}}', '{"name": "B", "type": "Button", "events": {"opened": []}}']:
		check(not read.call(bad).is_empty(), "Reject " + bad)
	check(Steps.validate([Steps.create("Show Toast").merged({"text": "a"}, true)]).is_empty() and not Steps.validate([{"action": "Show Toast", "text": 1}]).is_empty(), "Show Toast")

func frames(count := 2) -> void:
	for i in count: await process_frame

func until(done: Callable, message: String) -> void:
	for i in 900:
		if done.call(): return
		await process_frame
	check(false, "Never came: " + message)

func buttons(node: Node) -> Array: return node.find_children("*", "Button", true, false).filter(func(b): return b.is_visible_in_tree())

func begin() -> Node:
	var book = load(DEMO).instantiate()
	root.add_child(book)
	await frames(3)
	return book

func check_story() -> void:
	var book: Node = await begin()
	var layer: Node = book.get_ui_layer()
	var ui: Control = layer.ui_root
	var elements := Elements.new()
	var saved := FileAccess.get_file_as_string("res://Assets/Books/UiPartsDemo/UI.json")
	check(not ui.get_node("Phone").visible and not ui.get_node("Ready").visible, "Panels begin closed")
	check(ui.get_node("Messages")._shown.size() == 1 and ui.get_node("Messages")._shown[0].text == "新着メッセージ：3件", "Show Toast with a variable")
	# The player opens a panel. The story waits.
	ui.get_node("OpenPhone").press()
	await frames()
	check(ui.get_node("Phone").is_open() and book.paused and is_same(book.variables.unread, 0), "Open and Set Variable, one after the other")
	check(not layer.capture_state().current.get("Phone", {"visible": false}).visible if layer.capture_state().has("current") else true, "Not part of the story")
	var key := InputEventAction.new()
	key.action = "ui_cancel"; key.pressed = true
	root.push_input(key)
	check(not ui.get_node("Phone").is_open() and not book.paused, "The cancel key closes it")
	var section: Node = book.get_current_section()
	var playing := func(): return section.get_current_segment()
	await until(func(): playing.call().accept_input(); return ui.get_node("Map").is_open(), "Map")
	var map: Node = ui.get_node("Map")
	check(map._buttons.size() == 3 and buttons(map)[2].text.is_empty() and not map._buttons[2].disabled, "Condition of a spot")
	book.set_variable("unread", 2)
	await frames()
	check(map._buttons[2].disabled and map._buttons[2].find_children("*", "Label", true, false)[0].text == "？？？", "Unknown again")
	map.press(2)
	check(map.is_open(), "A locked spot does nothing")
	map._buttons[0].pressed.emit()
	await until(func(): return ui.get_node("Ready").is_open(), "Input Panel")
	check(book.variables.place == "窓ぎわ", "The label is the answer")
	var ready: Node = ui.get_node("Ready")
	check(ready.suggestions().map(func(s): return s.value) == [true], "Answers of a panel")
	ready.get_node("No").press()
	check(ready.is_open() and ui.get_node("Messages")._shown.any(func(item): return item.text == "待っています。"), "A button which does not answer")
	ready.get_node("Yes").press()
	await until(func(): return ui.get_node("Quiz").is_open(), "Quiz")
	check(is_same(book.variables.ready, true) and not ready.is_open(), "Submit answers and closes")
	var quiz: Node = ui.get_node("Quiz")
	quiz._turn(1)
	check(quiz.page == 0 and quiz._missing.modulate.a == 1.0, "An answer is needed")
	for i in 5:
		buttons(quiz).filter(func(b): return b.toggle_mode)[1].pressed.emit()
		if i < 4: quiz._turn(1)
	check(quiz.page == 4, "Last question")
	check(buttons(quiz).filter(func(b): return b.toggle_mode and b.button_pressed).size() == 1, "One choice is marked, although others give the same points")
	check(quiz._problem().is_empty(), "Points may be the same: " + quiz._problem())
	quiz._turn(-1)
	check(quiz.page == 3 and quiz.values.q4 == 0 and buttons(quiz).filter(func(b): return b.toggle_mode)[1].button_pressed, "The answer is still there")
	buttons(quiz).filter(func(b): return b.toggle_mode)[3].pressed.emit()
	quiz._turn(1)
	quiz._turn(1)
	await until(func(): return ui.get_node("Score").is_open(), "Score")
	check(book.variables.score == 60, "Points: %s" % [book.variables])
	var gauge: Node = ui.get_node("Score/Value")
	var seen := {}
	var widths := {}
	for i in 40:
		await process_frame
		seen[gauge._revealed(60, 0.02)] = true
		if i > 3: widths[gauge._fill.size.x] = true
	check(widths.size() == 1, "The bar keeps its length: %s" % [widths.keys()])
	check(gauge._fill.value == 0.0 or not gauge._revealing, "The bar waits")
	check(seen.size() > 3, "The points are shuffled first: %s" % [seen.keys()])
	gauge._age = 99.0
	check(gauge._revealed(60, 0.0) == 60, "Then the real ones")
	await until(func(): playing.call().accept_input(); return ui.get_node("Survey").is_open(), "Survey")
	check(not ui.get_node("Score").is_open(), "The condition closes the panel")
	# Back to an earlier place: everything the player has opened is gone.
	book.seek_segment(0)
	await frames()
	check(not ui.get_node("Survey").is_open() and not ui.get_node("Score").visible and not ui.get_node("Phone").visible, "Seeking closes it")
	check(ui.get_node("Messages")._shown.size() <= 1, "Old messages are gone")
	# Buttons which are only there while the story is stopped.
	var usual: Dictionary = layer.events
	layer.events = {"pause_changed": ["Skip", "Score"].map(func(path): return {"target": NodePath("Root/" + path), "do": "SetShown", "value": "story_paused"})}
	layer._paused = null
	await frames()
	check(not ui.get_node("Skip").visible and not ui.get_node("Score").is_open(), "Not while it plays")
	book.pause()
	await frames()
	check(ui.get_node("Skip").visible and ui.get_node("Score").is_open(), "While it is stopped")
	book.resume()
	await frames()
	check(not ui.get_node("Skip").visible and not ui.get_node("Score").is_open(), "And gone again")
	layer.events = usual
	# A question of an action holds the story.
	book.set_variable("ready", true)
	ui.get_node("Skip").press()
	await frames()
	var host: Node = layer.get_node("NovelicaActionHost")
	check(host.has_dialog() and book.paused, "Asks first")
	buttons(host._window)[1].pressed.emit()
	await frames(3)
	check(not book.paused and section.current_index == 0, "No stays here")
	ui.get_node("Skip").press()
	await frames()
	buttons(host._window)[0].pressed.emit()
	await frames(3)
	check(section.current_index == 6 and not book.paused, "Go To Segment: %d" % section.current_index)
	book.set_variable("score", 60)
	await frames()
	ui.get_node("Link").press()
	await frames()
	check(host.has_dialog() and host._window.find_children("*", "Label", true, false)[0].text.contains("https://example.com/?score=60"), "A link is shown before it opens")
	root.push_input(key)
	await frames(3)
	check(not host.has_dialog() and not book.paused, "Not opened")
	var keys: Array = Translations.items(book).map(func(item): return item.key)
	check("message:待っています。" in keys and "ui:Quiz:pages/0/questions/q1/label" in keys, "Texts for translators")
	book.stop()
	check(elements.apply(layer, saved), "The file fits the scene: " + elements.error)
	book.free()

# A UI which is built from the file alone.
func check_rebuilt() -> void:
	var book: Node = load(DEMO).instantiate()
	var layer: Node = book.get_node("UI")
	var source := FileAccess.get_file_as_string("res://Assets/Books/UiPartsDemo/UI.json")
	book.autoplay = false
	root.add_child(book)
	for node in layer.ui_root.get_children():
		if node.name != &"SeekBar": node.free()
	var elements := Elements.new()
	var changed: Dictionary = JSON.parse_string(source)
	for item in changed.elements:
		if item.name == "OpenPhone": item.events.pressed = [item.events.pressed[0]]
		if item.name == "Link":
			item.settings.press_sound = "Audio/Chime.wav"
			item.events = {"pressed": [{"target": "Phone", "do": "Show"}]}
	check(elements.apply(layer, JSON.stringify(changed)), "Builds every new element: " + elements.error)
	await frames()
	var written := Elements.new()
	var again := Elements.plain(written.export_elements(layer))
	for i in again.size(): if again[i].type in ["Form", "FreeMap", "Toast", "LinkButton"]: check(JSON.stringify(again[i], "", true) == JSON.stringify(changed.elements[i], "", true), "Nothing is lost: " + JSON.stringify(again[i]))
	check(written.only_godot.is_empty(), "Everything is in the file: %s" % [written.only_godot])
	check(layer.ui_root.get_node("Survey").pages[0].questions.size() == 4 and layer.ui_root.get_node("Map").spots[1].position.is_equal_approx(Vector2(0.62, 0.3)), "Questions and places")
	layer.ui_root.get_node("OpenPhone").press()
	await frames()
	check(layer.ui_root.get_node("Phone").is_open(), "A link finds the panel too")
	book.free()

# The same parts below a NovelicaPlayer, which asks the questions there.
func check_game() -> void:
	var folder := "user://test_story_parts_%d" % OS.get_process_id()
	DirAccess.make_dir_recursive_absolute(folder)
	FileAccess.open(folder + "/Screens.json", FileAccess.WRITE).store_string('{"ui_version": 1, "books": [{"book": "UiPartsDemo", "scene": "res://Examples/UiPartsDemo.tscn"}], "screens": {"Title": {}, "Staff": {}, "Gallery": {"elements": [{"name": "List", "type": "Gallery", "settings": {"pictures": [{"label": "a", "on_press": "Open Link", "link": "https://example.com/"}]}}]}}}')
	var game = load("res://Examples/GameDemo.tscn").instantiate()
	game.save_folder = folder
	game.screens_file = folder + "/Screens.json"
	root.add_child(game)
	game.transition = 0.0
	await frames(3)
	game.open_screen("Gallery")
	await frames()
	var gallery: Node = game.find_children("*", "Control", true, false).filter(func(n): return n.has_method("press") and "while_locked" in n and n.is_visible_in_tree())[0]
	gallery.press(0)
	await frames()
	check(game.has_dialog(), "The gallery asks before a link")
	game._close_dialog()
	await frames()
	game.new_game()
	await until(func(): return game.book != null and game.book.playing, "The story in a game")
	await frames(3)
	var book: Node = game.book
	var ui: Control = book.get_ui_layer().ui_root
	ui.get_node("OpenPhone").press()
	await frames()
	var key := InputEventAction.new()
	key.action = "ui_cancel"; key.pressed = true
	root.push_input(key)
	await frames()
	check(not ui.get_node("Phone").is_open() and game.current_screen().is_empty() and not book.paused, "The cancel key closes the panel before it opens the menu")
	book.set_variable("ready", true)
	ui.get_node("Skip").press()
	await frames()
	check(game.has_dialog() and book.paused, "The game asks")
	buttons(Inside.dialog(game))[0].pressed.emit()
	await frames(3)
	check(book.get_current_section().current_index == 6 and not book.paused and not game.has_dialog(), "And goes on")
	game.free()

func check_panel() -> void:
	var box := Control.new()
	box.size = Vector2(1920, 1080)
	root.add_child(box)
	var panel := NovelicaPanel.new()
	panel.position = Vector2(500, 200)
	panel.size = Vector2(400, 300)
	panel.motion = "Down"
	panel.duration = 0.1
	box.add_child(panel)
	check(not panel.visible, "Closed at first")
	for i in 3:
		panel.open_by_player()
		await process_frame
		panel.close_by_player()
		await process_frame
	panel.open_by_player()
	await until(func(): return panel._tween == null, "End of the way")
	check(panel.position == Vector2(500, 200) and panel.modulate.a == 1.0 and panel.is_open(), "Always comes back to its place: %s" % [panel.position])
	check(panel.story_state().visible == false, "The story does not know of it")
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT; click.pressed = true; click.position = Vector2(600, 300)
	root.push_input(click)
	check(panel.is_open(), "A click inside")
	click = click.duplicate()
	click.position = Vector2(50, 50)
	root.push_input(click)
	check(not panel.is_open(), "A click beside it")
	box.free()

# Pages with a long title stay in the frame, also when they are as tall as the one before.
func check_form_size() -> void:
	for text in ["題", "授業を受けて分かったことと、まだよく分からなかったこと", "授業を受けて分かったことと、まだよく分からなかったことを、それぞれ教えてください。どんなことでもかまいません。"]:
		var form := NovelicaForm.new()
		# With this button the pages need the same width, too.
		form.cancel_text = "答えずに進む"
		for i in 3:
			var page := NovelicaFormPage.new()
			page.title = text
			var question := NovelicaFormQuestion.new()
			question.name = "q%d" % i
			question.type = "Text"
			question.required = false
			page.questions.append(question)
			form.pages.append(page)
		form.offset_right = 1600
		form.offset_bottom = 960
		root.add_child(form)
		for time in 2:
			form.reset()
			form.is_shown = true
			for i in 3:
				await frames()
				var next: Button = buttons(form).back()
				check(Inside.frame(form).size == Vector2(1600, 960) and form.size == Vector2(1600, 960) and form.get_global_rect().encloses(next.get_global_rect()), "Page %d with %d letters stays in the frame: %s %s" % [i + 1, text.length(), Inside.frame(form).size, next.get_global_rect()])
				if i < 2: form._turn(1)
			form._reset()
		form.free()

func check_form() -> void:
	var form := NovelicaForm.new()
	form.size = Vector2(1400, 900)
	var page := NovelicaFormPage.new()
	for item in [["free", "Text", {"lines": 4, "max_length": 5, "required": false}], ["land", "Dropdown", {"options": "\n".join(range(200).map(func(i): return "国%d | %d" % [i, i]))}]]:
		var question := NovelicaFormQuestion.new()
		question.name = item[0]; question.type = item[1]
		for key in item[2]: question.set(key, item[2][key])
		page.questions.append(question)
	form.pages.append(page)
	root.add_child(form)
	var got := []
	form.submitted.connect(func(value): got.append(value))
	form.reset()
	form.is_shown = true
	await frames()
	var edit: TextEdit = form.find_children("*", "TextEdit", true, false)[0]
	edit.text = "あいうえおかき"
	edit.text_changed.emit()
	check(edit.text == "あいうえお" and form.values.free == "あいうえお", "The longest text: " + edit.text)
	var drop: Button = buttons(form).filter(func(b): return b.has_method("open"))[0]
	drop.open()
	await frames(3)
	var panel: Control = drop._shade.get_child(0)
	check(panel.get_global_rect().end.y <= 1080 and panel.size.y <= 1080 * 0.6 + 1 and buttons(panel).size() == 200, "A long list stays on the screen: %s" % [panel.get_global_rect()])
	buttons(panel)[150].pressed.emit()
	await frames()
	check(form.values.land == 150 and not drop.is_open() and drop.text.begins_with("国150"), "Chosen from the list")
	form._turn(1)
	check(got == [{"free": "あいうえお", "land": 150}], "One answer: %s" % [got])
	form.reset()
	form.is_shown = true
	check(form.values.land == null, "Asks from the beginning")
	# What an input method leaves when the player clicks elsewhere comes without a signal.
	edit = form.find_children("*", "TextEdit", true, false)[0]
	edit.insert_text_at_caret("あいうえおか")
	await frames()
	check(form.values.free == "あいうえお" and edit.text == "あいうえお", "A composed text counts: %s" % [form.values])
	page.questions[0].required = true
	page.questions[0].lines = 1
	page.questions[0].numeric = true
	page.questions[1].label = "国"
	form._rebuild()
	form.size.y = 480
	form._set_value("land", 1)
	await frames(3)
	var line: LineEdit = form.find_children("*", "LineEdit", true, false)[0]
	line.clear()
	line.insert_text_at_caret("20歳")
	form._turn(1)
	check(form._missing.text == form.number_text and form._missing.modulate.a == 1.0, "Says that a number is needed")
	line.clear()
	line.insert_text_at_caret("２０")
	form._turn(1)
	check(got.back() == {"free": 20, "land": 1}, "Read at once when the page is left: %s" % [got])
	form.reset()
	form.is_shown = true
	await frames(3)
	drop = buttons(form).filter(func(b): return b.has_method("open"))[0]
	Inside.scroll(form).ensure_control_visible(drop)
	await frames()
	var before := Inside.scroll(form).scroll_vertical
	drop.open()
	await frames(4)
	check(Inside.scroll(form).scroll_vertical == before and before > 0, "The list does not move the form: %d %d" % [before, Inside.scroll(form).scroll_vertical])
	drop.close()
	check(Inside.scroll(form).follow_focus, "And focus moves it again")
	form._set_value("free", "1")
	form._fields.free.text = "1"
	await frames(3)
	Inside.scroll(form).scroll_vertical = 0
	form._turn(1)
	await frames(3)
	check(Inside.scroll(form).get_global_rect().encloses(buttons(form).filter(func(b): return b.has_method("open"))[0].get_global_rect()), "The open question comes into view: %s %s" % [Inside.scroll(form).get_global_rect(), buttons(form).filter(func(b): return b.has_method("open"))[0].get_global_rect()])
	check(form._labels.land.get_theme_color("font_color") == form._missing.get_theme_color("font_color"), "And is marked")
	var text := NovelicaTextInput.new()
	root.add_child(text)
	text.is_shown = true
	Inside.field(text).insert_text_at_caret("スウ")
	await frames(3)
	check(not Inside.submit(text).disabled and text.value == "スウ", "The same for a single field")
	text.free()
	form.free()

func check_lists() -> void:
	var list := NovelicaList.new()
	list.size = Vector2(300, 200)
	list.gap = 10
	list.begins_at = "End"
	root.add_child(list)
	for i in 5:
		var item := ColorRect.new()
		item.custom_minimum_size = Vector2(0, 60)
		list.add_child(item)
	await frames(3)
	check(list.get_child(4).position.y == 140.0 and list.get_child(0).position.y == -140.0, "Begins with the last one: %s" % [list.get_child(4).position])
	list.scroll_by(-1000)
	await frames()
	check(list.get_child(0).position.y == 0.0, "Scrolls")
	# Who reads further up is not taken to the end by what is new.
	var late := ColorRect.new()
	late.custom_minimum_size = Vector2(0, 60)
	list.add_child(late)
	await frames(3)
	check(list.get_child(0).position.y == 0.0, "New items do not move it: %s" % list.get_child(0).position)
	list.hide()
	list.show()
	late.custom_minimum_size.y = 70
	await frames(3)
	check(late.position.y == 130.0, "Opened again it begins with the last one: %s" % late.position)
	list.begins_at = "Start"
	list.direction = "Row"
	await frames(3)
	check(list.get_child(1).position.x == 10.0 and list.get_child(0).size.y >= 180.0, "A row: %s" % [list.get_child(1).position])
	list.free()
	var toast := NovelicaToast.new()
	toast.size = Vector2(600, 400)
	toast.most = 2
	root.add_child(toast)
	for text in ["a", "b", "c"]: toast.show_toast(text)
	check(toast._shown.map(func(item): return item.text) == ["b", "c"], "The oldest one goes")
	toast._process(10.0)
	check(toast._shown.is_empty(), "Goes by itself")
	toast.free()

# The scenes before the question, the confirmation and leaving without answers.
func check_scene_question() -> void:
	var book: Node = await begin()
	var survey: Node = book.get_ui_layer().ui_root.get_node("Survey")
	book.seek_segment(5)
	await until(func():
		if Inside.segment(book) != null: Inside.segment(book).accept_input()
		return survey.is_open(), "Survey")
	var before: int = book.variables.size()
	survey.page = 2
	survey._rebuild()
	await frames(3)
	var view: Dictionary = survey._views[0]
	check(view.scenes.size() > 3 and view.slider.max_value == view.scenes.size() and not view.scenes.has(Inside.segment(book)), "Scenes until now: %d" % view.scenes.size())
	check(not view.text.text.is_empty() and view.number.text == "1", "The first text: " + view.text.text)
	var ranks: Array = buttons(survey).filter(func(b): return b.text.contains("位"))
	view.slider.value = 3
	ranks[0].pressed.emit()
	view.slider.value = 2
	ranks[2].pressed.emit()
	check(survey.values.scene == [3, null, 2] and ranks[0].text == "1位　3" and view.number.text == "2", "Ranks: %s" % [survey.values.scene])
	ranks[2].pressed.emit()
	check(survey.values.scene == [3, null, null] and ranks[2].text == "3位", "Taken back")
	survey._turn(-1)
	survey._turn(1)
	check(survey._views[0].slider.value == 2.0 and buttons(survey).filter(func(b): return b.text == "1位　3").size() == 1, "Kept when the page changes")
	# Everything required, then the question before sending.
	survey.values.merge({"agree": true, "name": "A", "region": 1}, true)
	survey._turn(1)
	await frames()
	var ask := func(text: String) -> Button:
		for button in root.find_children("*", "Button", true, false):
			if button.is_visible_in_tree() and button.text == text and not button.get_parent().get_parent() is NovelicaForm: return button
		return null
	check(survey.is_open() and ask.call("はい") != null and ask.call("修正する") != null, "Asks before sending")
	survey._turn(1)
	ask.call("修正する").pressed.emit()
	await frames()
	check(survey.is_open() and survey.values.scene[0] == 3 and survey.page == 2 and ask.call("はい") == null, "Keeps the answers")
	survey._turn(1)
	await frames()
	ask.call("はい").pressed.emit()
	await frames()
	check(survey.is_open() and ask.call("OK") != null, "Tells that it is sent")
	ask.call("OK").pressed.emit()
	await frames(4)
	check(not survey.is_open() and book.variables.survey_scene_1 == 3 and book.variables.survey_cancelled == false and book.variables.survey_name == "A" and book.variables.size() > before, "Sent: %s" % [book.variables])
	# Again, and out of it with everything empty.
	book.queue_free()
	await frames()
	book = await begin()
	survey = book.get_ui_layer().ui_root.get_node("Survey")
	book.seek_segment(5)
	await until(func():
		if Inside.segment(book) != null: Inside.segment(book).accept_input()
		return survey.is_open(), "Survey again")
	survey.cancel_question = "やめますか？"
	survey._cancel()
	await frames()
	check(ask.call("やめますか？") == null and ask.call("いいえ") != null, "Asks before leaving")
	ask.call("いいえ").pressed.emit()
	await frames()
	check(survey.is_open(), "Stays")
	survey.cancel_question = ""
	buttons(survey).filter(func(b): return b.text == "答えない")[0].pressed.emit()
	await frames(4)
	check(not survey.is_open() and book.variables.survey_cancelled == true, "Left without answers")
	book.queue_free()
	await frames()

func heard() -> Array: return root.get_children().filter(func(node): return node is AudioStreamPlayer and not node.is_queued_for_deletion()).map(func(node): return node.stream)

func check_sounds() -> void:
	var tap: AudioStream = load("res://Assets/Audio/Tap.wav")
	for node in root.get_children(): if node is AudioStreamPlayer: node.free()
	var button := NovelicaButton.new()
	root.add_child(button)
	await frames()
	Inside.button(button).pressed.emit()
	check(heard().is_empty(), "Silent unless told otherwise")
	button.press_sound = tap
	await frames()
	Inside.button(button).pressed.emit()
	check(heard() == [tap] and root.get_children().filter(func(n): return n is AudioStreamPlayer)[0].bus == preload("res://Runtime/Godot/Audio/Mixer.gd").bus("SE"), "One sound for one press: %s" % [heard()])
	for node in root.get_children(): if node is AudioStreamPlayer: node.free()
	button.queue_free()
	var book: Node = await begin()
	var ui: Control = book.get_ui_layer().ui_root
	ui.get_node("OpenPhone").press()
	await frames()
	for node in root.get_children(): if node is AudioStreamPlayer: node.free()
	buttons(ui.get_node("Phone")).filter(func(b): return b.text == "×")[0].pressed.emit()
	check(heard() == [tap], "The style of the Book gives the sound: %s" % [heard()])
	for node in root.get_children(): if node is AudioStreamPlayer: node.free()
	var gauge := NovelicaGauge.new()
	gauge.reveal = "Count Up"
	gauge.reveal_seconds = 0.2
	gauge.reveal_sound = tap
	root.add_child(gauge)
	gauge.set_process(false)
	gauge._age = 0.0
	gauge._revealed(50, 0.1)
	check(heard().is_empty(), "Not while it runs")
	gauge._revealed(50, 0.2)
	gauge._revealed(50, 0.2)
	check(heard() == [tap], "Once at the end: %s" % [heard()])
	for node in root.get_children(): if node is AudioStreamPlayer: node.free()
	gauge.queue_free()
	book.queue_free()
	await frames()

func check_options() -> void:
	const Model = preload("res://Core/UI/SeekPreview.gd")
	check(is_equal_approx(Model.knob_scale(2.6, 0.083), 2.0) and is_equal_approx(Model.knob_scale(2.6, 0.5), 2.6) and Model.knob_scale(2.6, 9.0) == 2.6 and Model.knob_scale(1.0, 0.3) == 1.0, "The knob grows")
	var speed := NovelicaSpeedSlider.new()
	root.add_child(speed)
	await frames()
	check(speed._opener == null and Inside.slider(speed).modulate.a == 1.0, "Always there")
	speed.hide_after = 0.3
	await frames()
	check(speed._opener != null and Inside.slider(speed).modulate.a == 0.0 and Inside.slider(speed).mouse_filter == Control.MOUSE_FILTER_IGNORE, "Only a button")
	speed._opener.pressed.emit()
	check(Inside.slider(speed).modulate.a == 1.0 and Inside.slider(speed).editable, "A press opens the slider")
	speed._process(0.2)
	Inside.slider(speed).value = 1
	speed._process(0.2)
	check(speed._slider_open and speed._opener.text == "はやめ", "Used a moment ago")
	speed._process(0.4)
	check(not speed._slider_open, "Gone without use")
	speed.Settings.shared().speed_level = 0
	speed.queue_free()
	# Nothing of this is written unless it is used.
	var saved: String = FileAccess.get_file_as_string("res://Assets/Books/InputKitDemo/UI.json")
	for word in ["knob_zoom", "press_sound", "reveal_sound", "hide_after", "icons", "confirm_text", "cancel_text", "sections"]:
		check(not saved.contains(word), "No " + word)
	await frames()
