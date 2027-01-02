extends "res://tests/test_input_kit.gd"
# Several inputs in one Input Panel, its pages, and the mark behind the text.

func run() -> void:
	await check_collecting()
	await check_pages()
	await check_picker()
	await check_values()
	check_sizing()
	await check_mark()
	print("Input panel ", "PASS" if failures == 0 else "FAIL")
	quit(0 if failures == 0 else 1)

# A button directly below the Panel, with one function of it.
func button(text: String, function: String) -> Node:
	var result := NovelicaButton.new()
	result.name = text
	result.text = text
	result.events = {"pressed": [{"target": ^"..", "do": function}]}
	return result

const Entry = preload("res://Runtime/Godot/Block/BlockEntry.gd")

func text_input(answer_name: String, required := true) -> NovelicaTextInput:
	var result := NovelicaTextInput.new()
	result.name = answer_name
	result.answer_name = answer_name
	result.required = required
	return result

func open_panel(panel: Control) -> Array:
	var book := fixture()
	var intro := book.get_sections()[0].get_segments()[0]
	panel.name = "Pick"
	panel.duration = 0.0
	panel.size = Vector2(1400, 800)
	book.get_ui_layer().ui_root.add_child(panel)
	# The Book looks for texts with values when it begins.
	panel.owner = book
	for node in panel.get_children(): node.owner = book
	book._ui_text.remember(book.get_ui_layer().ui_root)
	intro.on_start = [wait_input()]
	await process_frame
	await process_frame
	check(book.play() and panel.is_open(), "Open the panel: " + book.last_error)
	return [book, intro]

func check_collecting() -> void:
	var panel := NovelicaInputPanel.new()
	var dropdown := NovelicaDropdown.new()
	dropdown.name = "Region"; dropdown.answer_name = "region"; dropdown.options = "北 | 1\n南 | 2"
	var slider := NovelicaSlider.new()
	slider.name = "Level"; slider.answer_name = "level"; slider.max_value = 10; slider.initial_value = 4
	var toggle := NovelicaToggle.new()
	toggle.name = "Agree"; toggle.answer_name = "agree"; toggle.toggles = "はい"
	var missing := Label.new()
	missing.name = "Missing"
	for item in [text_input("name"), text_input("note", false), dropdown, slider, toggle, missing, button("Send", "Submit")]: panel.add_child(item)
	panel.missing_element = "Missing"
	var opened: Array = await open_panel(panel)
	var book: Node = opened[0]
	check(panel._inputs(panel).size() == 5 and panel.get_node("name").is_visible_in_tree(), "Its inputs are held")
	check(not missing.visible, "Nothing is said at first")
	check(panel.get_node("name").find_children("*", "Button", true, false).all(func(item): return not item.is_visible_in_tree()), "Without buttons of their own")
	panel.get_node("Send").press()
	await process_frame
	check(panel.is_open() and missing.visible and book.get_ui_layer().get_node_or_null("NovelicaActionHost") == null or not book.get_ui_layer().get_node("NovelicaActionHost").has_dialog(), "A missing answer is told")
	Inside.field(panel.get_node("name")).text = "藍"
	Inside.dropdown(dropdown).selected = 1
	toggle._items[0].button_pressed = true
	check(panel.collected() == {"name": "藍", "region": 2, "level": 4, "agree": true}, "Collected: %s" % [panel.collected()])
	panel.submit(panel.collected())
	book.advance(0.01)
	await process_frame
	await process_frame
	check(book.variables.get("chosen_name") == "藍" and book.variables.get("chosen_region") == 2 and is_same(book.variables.get("chosen_agree"), true) and not panel.is_open(), "Stored like those of a form: %s" % [book.variables])
	check(not panel.get_node("name").is_visible_in_tree() and panel.get_node("name").held_value() == "", "Closed with it, and empty again")
	book.free()

func check_pages() -> void:
	var panel := NovelicaInputPanel.new()
	panel.paged = true
	for i in 3:
		var page := NovelicaPanel.new()
		page.name = "Page%d" % (i + 1)
		page.duration = 0.0
		page.size = Vector2(1000, 500)
		page.add_child(text_input("t%d" % (i + 1), i != 1))
		panel.add_child(page)
	var number := Label.new()
	number.name = "Number"; number.text = "{page} / {pages}"
	for item in [number, button("Next", "NextPage"), button("Back", "PreviousPage"), button("Send", "Submit")]: panel.add_child(item)
	panel.events = {"page_changed": [{"target": ^"Send", "do": "SetShown", "value": "page == pages"}]}
	var opened: Array = await open_panel(panel)
	var book: Node = opened[0]
	await process_frame
	var shown := func(): return panel.pages().map(func(page): return page.visible)
	check(shown.call() == [true, false, false] and number.text == "1 / 3" and not panel.get_node("Send").visible, "The first page: %s %s" % [shown.call(), number.text])
	panel.get_node("Next").press()
	check(panel.page == 0, "An answer is needed")
	Inside.field(panel.get_node("Page1/t1")).text = "a"
	panel.get_node("Next").press()
	await process_frame
	await process_frame
	check(shown.call() == [false, true, false] and number.text == "2 / 3", "The second page: %s %s" % [shown.call(), number.text])
	panel.get_node("Next").press()
	panel.get_node("Back").press()
	panel.get_node("Next").press()
	panel.get_node("Next").press()
	check(panel.page == 2 and panel.get_node("Send").visible and Inside.field(panel.get_node("Page1/t1")).text == "a", "Kept while turning")
	check(not book.paused, "Pages do not stop the story")
	Inside.field(panel.get_node("Page3/t3")).text = "c"
	Inside.field(panel.get_node("Page1/t1")).text = ""
	panel.get_node("Send").press()
	await process_frame
	check(panel.is_open() and panel.page == 0, "Back to the page with the missing answer")
	Inside.field(panel.get_node("Page1/t1")).text = "a"
	panel.get_node("Send").press()
	book.advance(0.01)
	await process_frame
	await process_frame
	check(book.variables.get("chosen_t1") == "a" and book.variables.get("chosen_t3") == "c" and not panel.is_open(), "All pages in one answer: %s" % [book.variables])
	book.free()

func check_picker() -> void:
	var panel := NovelicaInputPanel.new()
	var picker := NovelicaScenePicker.new()
	picker.name = "Scenes"; picker.answer_name = "scene"; picker.size = Vector2(1300, 600)
	panel.add_child(picker)
	panel.add_child(button("Send", "Submit"))
	var opened: Array = await open_panel(panel)
	var book: Node = opened[0]
	check(picker._ranks.size() == 3 and picker._ranks[0].disabled, "No scene has been seen yet")
	check(panel.is_open() and not panel._complete(panel), "Needed")
	picker._view.scenes = [book.get_sections()[0].get_segments()[0]]
	picker.shown_text = "All"
	picker.lines = 5
	check(picker._view.whole and picker._ranks.size() == 3, "All texts of a scene")
	picker._view.scenes = [book.get_sections()[0].get_segments()[0]]
	picker._take(1)
	check(picker.held_value() == [null, 1, null] and picker._ranks[1].text.ends_with("1"), "Taken: %s" % [picker.held_value()])
	picker._take(1)
	check(picker.held_value() == [null, null, null], "Taken back")
	check(picker._view.text.vertical_alignment == VERTICAL_ALIGNMENT_TOP and picker._view.number.vertical_alignment == VERTICAL_ALIGNMENT_CENTER, "As usual")
	picker.changes = {"text": {"look": {"vertical_align": "center"}}, "value": {"look": {"vertical_align": "end"}}}
	await process_frame
	check(picker._view.text.vertical_alignment == VERTICAL_ALIGNMENT_CENTER and picker._view.number.vertical_alignment == VERTICAL_ALIGNMENT_BOTTOM, "Where the text stands")
	check(picker._view.text.horizontal_alignment == HORIZONTAL_ALIGNMENT_LEFT, "The other direction stays")
	picker.changes = {}
	await process_frame
	check(picker._view.text.vertical_alignment == VERTICAL_ALIGNMENT_TOP, "As usual again")
	book.free()

func value_text(title: String, answer_name := "", required := true) -> NovelicaValueText:
	var result := NovelicaValueText.new()
	result.name = title; result.answer_name = answer_name; result.required = required
	return result

# A slider for the scenes, ordinary buttons and texts which keep the numbers.
func check_values() -> void:
	var panel := NovelicaInputPanel.new()
	panel.paged = true
	var page := NovelicaPanel.new()
	page.name = "Page"; page.duration = 0.0; page.size = Vector2(1300, 700)
	var other := NovelicaPanel.new()
	other.name = "Other"; other.duration = 0.0; other.size = page.size
	var picker := NovelicaScenePicker.new()
	picker.name = "Scenes"; picker.buttons = ""; picker.start_open = true; picker.size = Vector2(1300, 600)
	var first := value_text("First", "fun_1")
	first.format = "{value}番"; first.empty_text = "なし"
	var second := value_text("Second", "fun_2", false)
	var mirror := value_text("Mirror")
	var take := NovelicaButton.new()
	take.name = "Take"
	take.events = {"pressed": [{"target": ^"../First", "do": "SetValue", "from": ^"../Scenes", "value": "value"}]}
	picker.events = {"value_changed": [{"target": ^"../Mirror", "do": "SetValue", "value": "value"}]}
	for node in [picker, first, second, mirror, take]: page.add_child(node)
	panel.add_child(page)
	panel.add_child(other)
	for node in [button("Send", "Submit"), button("Next", "NextPage"), button("Back", "PreviousPage")]: panel.add_child(node)
	var opened: Array = await open_panel(panel)
	var book: Node = opened[0]
	for node in page.get_children(): node.owner = book
	check(picker._ranks.is_empty() and picker.is_visible_in_tree() and picker.current_value() == null and not picker.is_held() and picker._problem().is_empty(), "Only the slider, and no scene yet")
	check(panel._get_configuration_warnings().is_empty(), "Nothing to warn of: %s" % [panel._get_configuration_warnings()])
	check(first.text == "なし" and mirror.text == "", "Empty at first: " + first.text)
	take.press()
	check(first.value == null, "No scene, so nothing is taken")
	panel.get_node("Send").press()
	check(panel.is_open() and panel._misses, "The first one is needed")
	var segment: Node = book.get_sections()[0].get_segments()[0]
	var seen := func():
		picker._view.scenes = [segment, segment, segment]
		picker._view.slider.max_value = 3
		picker._view.slider.editable = true
	seen.call()
	picker._view.slider.value = 2
	await process_frame
	await process_frame
	check(is_same(picker.current_value(), 2) and mirror.text == "2", "Tells its number: %s %s" % [picker.current_value(), mirror.text])
	take.press()
	check(is_same(first.value, 2) and first.text == "2番", "Taken from the slider: " + first.text)
	picker.set_value(9)
	check(picker.current_value() == 3 and first.value == 2, "Moved from outside, and no further than the last")
	picker.set_value(-1)
	check(picker.current_value() == 1, "Nor before the first")
	picker.set_value(3.0)
	picker._rebuild()
	check(picker._number == 3, "Kept when it is built again")
	check(panel.collected() == {"fun_1": 2}, "Without the ones which only show something: %s" % [panel.collected()])
	second.set_value("")
	check(panel.collected() == {"fun_1": 2, "fun_2": ""}, "An empty text is a value")
	second.reset()
	second.add_value(1.5)
	second.add_value(0.5)
	check(is_same(second.value, 2), "Counts from 0: %s" % [second.value])
	second.set_value(true)
	check(second.text == "true" and second.held_value() == true, "True and false")
	second.reset()
	panel.get_node("Next").press()
	await process_frame
	await process_frame
	check(panel.page == 1, "Turned")
	panel.get_node("Back").press()
	await process_frame
	check(panel.page == 0 and first.value == 2 and picker._number == 3, "Kept while turning")
	book._ui_text.fill({"value": "x"})
	check(first.text == "2番", "No variable of the story")
	panel.get_node("Send").press()
	book.advance(0.01)
	await process_frame
	await process_frame
	check(is_same(book.variables.get("chosen_fun_1"), 2) and not book.variables.has("chosen_fun_2") and not panel.is_open(), "Stored: %s" % [book.variables])
	check(first.value == null and mirror.value == null and picker._number == 1, "Empty again with the Panel")
	picker.answer_name = "scene"
	seen.call()
	check(picker.is_held() and picker.held_value() == 1 and panel.collected() == {"scene": 1}, "The number itself is the answer: %s" % [panel.collected()])
	check(panel.suggestions()[0].value.scene == 1, "A sample: %s" % [panel.suggestions()])
	# In another language.
	var texts := preload("res://Runtime/Godot/UI/UiText.gd").new()
	var ui: Node = book.get_ui_layer().ui_root
	var keys: Array = texts.items(ui).map(func(item): return item.key).filter(func(key): return key.contains("/First"))
	check(keys == ["ui:Pick/Page/First:format", "ui:Pick/Page/First:empty_text"], "What is translated: %s" % [keys])
	book.free()

# Both sizes of an element come back from a saved scene, whichever it begins with.
func check_sizing() -> void:
	for type in [NovelicaScenePicker, NovelicaForm, NovelicaFreeMap, NovelicaToast, NovelicaChoice]:
		for sizing in ["Fit Node", "Design"]:
			var element: Node = type.new()
			element.sizing = sizing
			var scene := PackedScene.new()
			scene.pack(element)
			var opened: Node = scene.instantiate()
			var copy: Node = element.duplicate()
			check(opened.sizing == sizing and copy.sizing == sizing, "%s keeps %s: %s, %s" % [element.get_script().get_global_name(), sizing, opened.sizing, copy.sizing])
			# Saved once more, as it was opened.
			scene.pack(opened)
			var again: Node = scene.instantiate()
			check(again.sizing == sizing, "Saved again")
			for node in [element, opened, copy, again]: node.free()
	check(NovelicaScenePicker.new().sizing == "Design" and NovelicaChoice.new().sizing == "Fit Node", "What they begin with")

# {"book", "segment", "mark"} with a mark behind the text.
func check_mark() -> void:
	var book := fixture()
	var segment := book.get_sections()[0].get_segments()[0]
	var first := Block.new()
	first.objects = [spoken("あいうえお\nかきく")] as Array[Entry]
	var second := Block.new()
	second.objects = [spoken("けこ")] as Array[Entry]
	second.objects[0].append = "Same Line"
	for old in segment.get_blocks():
		segment.remove_child(old)
		old.free()
	await process_frame
	await process_frame
	var next := Segment.new()
	next.advance_mode = "Click"
	segment.add_sibling(next)
	segment.add_child(first)
	next.add_child(second)
	var mark := NovelicaClickMark.new()
	mark.size = Vector2(30, 20)
	mark.place_at = "Text End"
	mark.gap = 6.0
	mark.image = ImageTexture.create_from_image(Image.create(8, 8, false, Image.FORMAT_RGBA8))
	mark.image_last = ImageTexture.create_from_image(Image.create(9, 9, false, Image.FORMAT_RGBA8))
	mark.pulse_to = 0.4
	book.get_ui_layer().ui_root.add_child(mark)
	segment.advance_mode = "Click"
	await process_frame
	await process_frame
	check(book.play(), book.last_error)
	for i in 400:
		book.advance(0.05)
		await process_frame
		if mark._shown: break
	check(mark._shown and segment.playing, "Waits after the first Segment")
	var body: Control = Inside.content(Inside.objects(first)[0]).body
	var end: Vector2 = body.end_point()
	check(is_equal_approx(end.x, body._line_x(Inside.paragraphs(body)[1].get_line_width(0) + 2.0 * body._margin) + body._margin + Inside.paragraphs(body)[1].get_line_width(0)) and end.y > body.get_baseline(0) + body._margin, "Behind the last character of the last line: %s" % end)
	body.reveal(2)
	check(body.end_point().x < end.x or body.end_point().y < end.y, "Only as far as the text is shown: %s" % body.end_point())
	body.reveal(-1)
	await process_frame
	var at: Vector2 = mark.get_global_transform_with_canvas() * mark._at
	check(absf(at.x - (body.get_global_transform_with_canvas() * end).x - 6.0) < 0.5, "The mark is there: %s" % at)
	check(segment.text_goes_on() and mark._picture_now == mark.image, "More of the text follows")
	segment.click()
	for i in 400:
		book.advance(0.05)
		await process_frame
		if mark._shown and next.playing: break
	await process_frame
	check(next.playing and not next.text_goes_on() and mark._picture_now == mark.image_last, "The next click leaves the window")
	book.free()

func spoken(text: String) -> Entry:
	var entry := Entry.new()
	entry.kind = "main_text"
	entry.display_name = "Main"
	entry.text = text
	return entry
