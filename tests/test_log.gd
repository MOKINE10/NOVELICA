extends "res://tests/test_click_reading.gd"
# The Log: what is kept of the texts, how it is shown, and reading on by held
# keys and the wheel.
const ReadingLog = preload("res://Core/Text/ReadingLog.gd")
const Elements = preload("res://Runtime/Godot/UI/UiElements.gd")
const UiFile = preload("res://Core/UI/UiFile.gd")
const Bookmark = preload("res://Core/Book/Bookmark.gd")

func item(text: String, after := "", logged := true, window := "Main", speaker := "") -> Dictionary:
	return {"window": window, "speaker": speaker, "text": text, "after": after, "logged": logged, "values": {}}

func blocks(log: ReadingLog) -> Array: return log.entries.map(func(entry): return "+".join(entry.parts.map(func(part): return part.block)))

func check_core() -> void:
	var log := ReadingLog.new()
	log.show("A", "a1", [item("x")])
	check(log.entries.is_empty(), "Nothing is kept without a limit")
	log.forget_shown()
	log.limit = 4
	log.begin(["a1", "a2", "a3", "a4"])
	log.show("A", "a1", [item("One", "", true, "Main", "S")])
	log.show("A", "a2", [item("O ne", "", true, "Main", "S")])
	log.show("A", "a3", [item("two", "a2")])
	log.show("A", "a4", [item(""), item("note", "", true, "Sub")])
	check(blocks(log) == ["a1+a3", "a4"], "One text which stays, one which is continued %s" % [blocks(log)])
	log.begin(["a1", "a2", "a3", "a4"])
	log.show("A", "a1", [item("One", "", true, "Main", "S")])
	check(blocks(log) == ["a1"], "Read again at once, it replaces itself %s" % [blocks(log)])
	log.begin(["b1"])
	log.show("B", "b1", [item("three")])
	log.forget_shown()
	log.begin(["a1", "a2", "a3", "a4"])
	log.show("A", "a1", [item("One")])
	check(blocks(log) == ["a1", "b1", "a1"], "Read again later, it is told again")
	log.show("A", "a2", [item("staff", "", false)])
	log.show("A", "a3", [item("more", "a2")])
	check(blocks(log) == ["a1", "b1", "a1", "a3"], "A text which is left out is not continued %s" % [blocks(log)])
	log.show("A", "a4", [item("last")])
	check(blocks(log) == ["b1", "a1", "a3", "a4"], "The oldest go first")
	log.begin(["a4"])
	check(blocks(log) == ["b1", "a1", "a3"], "A bookmark in the middle of a Segment")
	# A text which goes on in the next Segment
	var long := ReadingLog.new()
	long.limit = 9
	long.begin(["a1", "a2"])
	long.show("A", "a1", [item("one")])
	long.show("A", "a2", [item("note", "", true, "Sub")])
	long.begin(["b1"])
	long.show("B", "b1", [item("two", "a1")])
	check(blocks(long) == ["a1+b1", "a2"], "One entry %s" % [blocks(long)])
	long.begin(["b1"])
	long.show("B", "b1", [item("two", "a1")])
	check(blocks(long) == ["a1+b1", "a2"], "Read again at once %s" % [blocks(long)])
	long.forget_shown()
	long.begin(["a1", "a2"])
	long.show("A", "a1", [item("one")])
	check(blocks(long) == ["a1+b1", "a1"], "Back to where it began %s" % [blocks(long)])
	long.begin(["c1"])
	long.show("C", "c1", [item("three")])
	long.forget_shown()
	long.begin(["b1"])
	long.show("B", "b1", [item("two", "a1")])
	check(blocks(long) == ["a1+b1", "a1", "c1", "b1"], "After a move it does not join another text %s" % [blocks(long)])
	var other := ReadingLog.new()
	other.limit = 2
	other.restore(JSON.parse_string(JSON.stringify(log.capture())) + [3, {"segment": "A"}, {"segment": "A", "window": "W", "parts": [{"block": 1, "values": {}}]}, {"segment": "A", "window": "W", "parts": [{"block": "b", "values": {"x": []}}]}])
	check(blocks(other) == ["a1", "a3"], "Restore what is sound %s" % [blocks(other)])
	other.restore("x")
	check(other.entries.is_empty(), "A damaged log")

# The Block of the n-th text, whether it has its own Segment or not.
func block_at(book: Book, index: int) -> Block:
	var blocks := []
	for segment in book.get_sections()[0].get_segments(): blocks.append_array(segment.get_blocks())
	return blocks[index]

# By clicks every text has its own Segment. By time the first four share one.
func make(mode := "Click") -> Book:
	Settings.shared().reset()
	var book := await fixture(mode, [window("はじめ{score}点 x^{2}", "Off", "名"), window("つづき", "New Line"), window("なし"), window("おわり")], mode == "Click")
	block_at(book, 2).objects[0].show_in_log = false
	for n in 2:
		var next := Segment.new()
		next.advance_mode = mode
		var block := Block.new()
		block.objects = [window("次%d" % n)] as Array[Entry]
		next.add_child(block)
		book.get_sections()[0].add_child(next)
	book.variable_definitions = [{"name": "score", "type": "Number", "initial": 3}]
	var panel := NovelicaStoryPanel.new()
	panel.name = "LogWindow"
	panel.motion = "None"
	panel.size = Vector2(1000, 260)
	book.get_ui_layer().ui_root.add_child(panel)
	var log := NovelicaLog.new()
	log.name = "Log"
	log.size = panel.size
	panel.add_child(log)
	await process_frame
	await process_frame
	return book

func read_all(book: Book) -> Array:
	return book.read_texts().map(func(entry): return "/".join(entry.text.map(func(part): return part[1])))

func forward(book: Book, clicks: int) -> void:
	for i in clicks:
		book.advance(9.0)
		Inside.segment(book).click()
		book.advance(0.001)

# A Segment tells its texts as soon as it begins, also those which appear later.
func check_delayed() -> void:
	var book := await make("Auto")
	var blocks := book.get_sections()[0].get_segments()[0].get_blocks()
	blocks[0].objects[0].offset = 4.0
	for i in 2: await process_frame
	check(book.play(), "Play delayed text " + book.last_error)
	book.advance(0.2)
	check(read_all(book) == ["はじめ{score}点 x^{2}/つづき", "おわり"], "All of the Segment, before the first text appears %s" % [read_all(book)])
	check(book.seek_segment(2) and read_all(book) == ["はじめ{score}点 x^{2}/つづき", "おわり", "次1"], "What was left in the middle stays, what was passed over is not told %s" % [read_all(book)])
	book.free()

func check_book() -> void:
	var book := await make()
	var log: NovelicaLog = book.get_ui_layer().ui_root.get_node("LogWindow/Log")
	var panel: NovelicaStoryPanel = log.get_parent()
	check(book.play() and book.reading_log.limit == 300, "The Log says how many")
	check(read_all(book) == ["はじめ{score}点 x^{2}"] and book.capture_bookmark().log.size() == 1, "A text is kept as soon as its Segment begins")
	book.set_variable("score", 9)
	forward(book, 1)
	check(read_all(book) == ["はじめ{score}点 x^{2}/つづき"], "Continued %s" % [read_all(book)])
	check(book.read_texts()[0].text[0][2] == {"score": 3} and book.read_texts()[0].speaker[0][1] == "名", "The value of that moment")
	forward(book, 3)
	check(read_all(book) == ["はじめ{score}点 x^{2}/つづき", "おわり", "次0"], "Show in Log %s" % [read_all(book)])
	# On the screen
	panel.open_by_player()
	check(book.paused, "The story waits")
	for i in 6: await process_frame
	var lines: Array = log._list.find_children("*", "Label", true, false)
	check(lines.size() == 4 and lines[1]._drawn.text == "はじめ3点 x2\nつづき", "What is drawn")
	check(lines[1].size.y >= lines[1]._drawn.get_text_height() and lines[1]._drawn.get_line_count() == 2, "Room for every line")
	var bar: VScrollBar = Inside.scroll(log).get_v_scroll_bar()
	check(bar.max_value > bar.page and is_equal_approx(bar.value, bar.max_value - bar.page), "Begins with the latest %s" % [[bar.value, bar.max_value, bar.page]])
	Inside.scroll(log).scroll_vertical = 0
	await process_frame
	check(bar.value == 0.0, "Can be scrolled")
	panel.close_by_player()
	check(not book.paused, "Goes on")
	# Another language
	var key := "main:"
	key = preload("res://Core/Text/Localization.gd").dialogue_key(book.get_sections()[0].get_segments()[3].get_blocks()[0].block_id, "Main")
	book.translations = {"en": {key: {"text": "The end", "source": "おわり"}}}
	Settings.shared().language = "en"
	check(read_all(book)[1] == "The end", "In the language of the player")
	Settings.shared().language = ""
	# Again, back and a bookmark
	book.restart_segment()
	check(read_all(book).size() == 3, "Again does not tell twice")
	var mark: Dictionary = JSON.parse_string(JSON.stringify(book.capture_bookmark()))
	check(mark.log.size() == 3, "In the bookmark")
	book.previous_segment()
	check(read_all(book).size() == 4, "An earlier scene is told again %s" % [read_all(book)])
	check(book.restore_bookmark(mark) and read_all(book) == ["はじめ{score}点 x^{2}/つづき", "おわり", "次0"], "Restore %s" % [read_all(book)])
	check(is_same(typeof(book.reading_log.entries[0].parts[0].values.score), TYPE_INT), "Whole numbers stay whole")
	mark.erase("log")
	check(book.restore_bookmark(mark) and read_all(book) == ["次0"], "A bookmark of an older version")
	mark.log = 5
	check(book.restore_bookmark(mark), "A damaged log does not keep the story from going on")
	check(book.play() and read_all(book).size() == 1, "A new start is empty")
	forward(book, 3)
	mark = book.capture_bookmark()
	check(book.restore_bookmark(mark) and read_all(book) == ["はじめ{score}点 x^{2}/つづき", "おわり"], "Continue %s" % [read_all(book)])
	# Data
	var reader := Elements.new()
	var data: Array = reader.capture(book.get_ui_layer().ui_root) if reader.has_method("capture") else []
	if not data.is_empty():
		var file := UiFile.new()
		file.read(UiFile.write(data))
		check(file.error.is_empty() and JSON.stringify(data).contains('"type":"Log"'), "UI.json " + file.error)
	log.free()
	check(book.play() and book.reading_log.limit == 0 and not book.capture_bookmark().has("log"), "Works without a Log keep nothing")
	book.free()

func wheel(button: MouseButton, at := Vector2(900, 900)) -> void:
	calm()
	for pressed in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = button
		event.pressed = pressed
		event.position = at
		event.global_position = at
		await press(event)

func pan(way: float) -> void:
	var event := InputEventPanGesture.new()
	event.delta = Vector2(0, way)
	event.position = Vector2(900, 900)
	await press(event)

func hold(event: InputEvent, pressed: bool) -> void:
	event.pressed = pressed
	Input.parse_input_event(event)
	Input.flush_buffered_events()
	await process_frame

func at(book: Book) -> Array: return [book.get_sections()[0].current_index, Inside.segment(book).current_index] if book.playing else ["end"]

func check_keys() -> void:
	var key := InputEventKey.new()
	key.keycode = KEY_SPACE
	key.physical_keycode = KEY_SPACE
	var middle := InputEventMouseButton.new()
	middle.button_index = MOUSE_BUTTON_MIDDLE
	middle.position = Vector2(900, 900)
	for held in [key, middle]:
		calm()
		var book := await make()
		check(book.play(), "Play")
		await hold(held, true)
		book.advance(0.01)
		check(at(book) == [0, 0] and Inside.segment(book).waiting_for_click(), "The first press shows the text %s" % [at(book)])
		await create_timer(0.1).timeout
		book.advance(0.01)
		check(at(book) == [0, 0], "A usual press clicks once")
		var began := Time.get_ticks_msec()
		var clicks := 0
		while book.playing and Time.get_ticks_msec() - began < 3000:
			await process_frame
			book.advance(0.01)
		check(not book.playing, "Held, it reads on through all Segments %s" % [at(book)])
		check(Time.get_ticks_msec() - began > 500, "Not all at once: %d ms" % (Time.get_ticks_msec() - began))
		await hold(held, false)
		check(book.play(), "Play again")
		await create_timer(0.4).timeout
		book.advance(0.01)
		check(at(book) == [0, 0] and not Inside.segment(book).waiting_for_click(), "Released, it clicks no more")
		book.free()
	var book := await make()
	var panel: NovelicaStoryPanel = book.get_ui_layer().ui_root.get_node("LogWindow")
	book.play()
	await create_timer(0.12).timeout
	await wheel(MOUSE_BUTTON_WHEEL_DOWN)
	book.advance(0.0)
	check(Inside.segment(book).waiting_for_click(), "The wheel shows the text")
	await wheel(MOUSE_BUTTON_WHEEL_DOWN)
	book.advance(0.01)
	check(at(book) == [0, 0], "Not faster than a held key")
	await create_timer(0.12).timeout
	await pan(0.6)
	book.advance(0.01)
	check(at(book) == [0, 0], "A small movement on a trackpad")
	await pan(0.6)
	book.advance(0.01)
	check(at(book) == [1, 0], "Two fingers read on %s" % [at(book)])
	await wheel(MOUSE_BUTTON_WHEEL_UP)
	check(panel.is_open() and book.paused, "The wheel opens the Log")
	await wheel(MOUSE_BUTTON_WHEEL_DOWN)
	check(at(book) == [1, 0], "The story waits behind it")
	panel.close_by_player()
	panel.get_node("Log").open_with_wheel = false
	await wheel(MOUSE_BUTTON_WHEEL_UP)
	check(not panel.is_open(), "Open with Wheel off")
	book.free()
	# A Segment which goes on by itself, with a Wait Click at its end
	book = await make("Auto")
	var segment: Segment = book.get_sections()[0].get_segments()[0]
	segment.on_end = [{"action": "Wait Click"}]
	for block in segment.get_blocks(): block.wait = 0.5
	# Blocks which are edited stop the story.
	await process_frame
	await process_frame
	check(book.play(), "Play by itself " + book.last_error)
	await create_timer(0.12).timeout
	await wheel(MOUSE_BUTTON_WHEEL_DOWN)
	check(at(book) == [0, 0], "The wheel does nothing where the story goes on by itself %s" % [at(book)])
	for i in 4: book.advance(9.0)
	check(segment.waiting.get("action") == "Wait Click", "Waits")
	await self.key(KEY_ENTER)
	book.advance(0.01)
	check(segment.waiting.is_empty() and at(book) != [0, 3], "Enter also ends a Wait Click %s" % [at(book)])
	book.free()

# Clicking again and again, or holding a key: the texts do not type any more.
func tap() -> void:
	for pressed in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = pressed
		event.position = Vector2(900, 900)
		event.global_position = event.position
		root.push_input(event, true)

func check_hurry() -> void:
	calm()
	var book := await make()
	book.play()
	var segment: Segment = book.get_sections()[0].get_segments()[0]
	tap()
	book.advance(0.001)
	check(at(book) == [0, 0] and segment.waiting_for_click(), "The first click completes the text")
	tap()
	book.advance(0.001)
	check(at(book) == [1, 0] and not Inside.segment(book).waiting_for_click(), "After two quick clicks the next text is typed")
	tap()
	book.advance(0.001)
	tap()
	book.advance(0.001)
	check(at(book) == [2, 0] and Inside.segment(book).waiting_for_click(), "From the third on it is there at once %s" % [at(book)])
	tap()
	book.advance(0.001)
	check(at(book) == [3, 0] and Inside.segment(book).waiting_for_click(), "One click for every text")
	await create_timer(0.35).timeout
	tap()
	book.advance(0.001)
	check(at(book) == [4, 0] and not Inside.segment(book).waiting_for_click(), "After a pause it is typed again")
	book.free()
	# A held key
	book = await make()
	book.play()
	var event := InputEventKey.new()
	event.keycode = KEY_ENTER
	event.physical_keycode = KEY_ENTER
	calm()
	await hold(event, true)
	var seen := {}
	var typed := []
	var began := Time.get_ticks_msec()
	while book.playing and Time.get_ticks_msec() - began < 3000:
		await process_frame
		book.advance(0.001)
		if not book.playing: break
		if not seen.has(str(at(book))) and Inside.segment(book).reads_by_click() and not Inside.segment(book).waiting_for_click(): typed.append(at(book))
		seen[str(at(book))] = true
	check(not book.playing and seen.size() == 6, "Held, it shows every text %s" % [seen.keys()])
	check(typed.is_empty(), "And types none of them %s" % [typed])
	await hold(event, false)
	calm()
	book.play()
	book.advance(0.001)
	check(not Inside.segment(book).waiting_for_click(), "Released, texts are typed")
	book.free()

# Opening three hundred of them.
func check_many() -> void:
	var book := await make()
	book.play()
	var id: String = block_at(book, 3).block_id
	for i in 300: book.reading_log.entries.append({"segment": "s", "window": "Main", "parts": [{"block": id, "values": {}}]})
	book.reading_log.version += 1
	var began := Time.get_ticks_usec()
	book.get_ui_layer().ui_root.get_node("LogWindow").open_by_player()
	for i in 4: await process_frame
	var spent := (Time.get_ticks_usec() - began) / 1000.0
	print("300 entries: %.0f ms" % spent)
	var log: NovelicaLog = book.get_ui_layer().ui_root.get_node("LogWindow/Log")
	var bar: VScrollBar = Inside.scroll(log).get_v_scroll_bar()
	check(log._list.get_child_count() == 301 and is_equal_approx(bar.value, bar.max_value - bar.page), "Many entries end at the latest")
	book.free()

# Styles made before this element existed.
func check_look() -> void:
	const Styles = preload("res://Runtime/Godot/UI/UiStyles.gd")
	var style: Dictionary = Styles.standard().data.duplicate(true)
	for i in [1, 2]:
		style.designs["Log%d" % i] = {"body": {}, "entry": {}, "speaker": {}, "text": {}}
	Styles._lend(style)
	for i in [1, 2]:
		var made: Dictionary = style.designs["Log%d" % i]
		check(made.entry.look == style.designs["Toast%d" % i].toast.look and made.text.look.text_align == "start" and made.speaker.has("look"), "The look of a Toast")
		check(style.designs["Toast%d" % i].text.look.text_align == "center", "The Toast itself stays")

# What a work can choose for its Log: few texts at the bottom, the room of a missing
# name, the letters, the scroll bar and what lies behind.
func check_choices() -> void:
	const Styles = preload("res://Runtime/Godot/UI/UiStyles.gd")
	const UiStyle = preload("res://Core/UI/UiStyle.gd")
	for ok in [{"text": {"look": {"letter_spacing": 3, "line_spacing": -4}}}, {"scroll_bar": {"min_size": [30, 0], "look": {"track": {"color": "#ffffff"}, "handle_hover": {"image": "UI/a.png"}}}}]:
		check(UiStyle.new().problem_of(ok, "Log").is_empty(), "Style.json takes %s" % [ok])
	for bad in [{"text": {"look": {"letter_spacing": "3"}}}, {"entry": {"look": {"letter_spacing": 3}}}, {"scroll_bar": {"look": {"knob": {}}}}]:
		check(not UiStyle.new().problem_of(bad, "Log").is_empty(), "Style.json refuses %s" % [bad])
	for at in ["auto", "start", "center", "end"]: check(UiStyle.new().problem_of({"text": {"look": {"vertical_align": at}}}, "Page").is_empty(), "A text stands at " + at)
	check(not UiStyle.new().problem_of({"text": {"look": {"vertical_align": "top"}}}, "Page").is_empty() and not UiStyle.new().problem_of({"button": {"look": {"vertical_align": "end"}}}, "Button").is_empty(), "Only a text, and only these")
	check(not UiStyle.new().problem_of({"button": {"look": {"line_spacing": 3}}}, "Button").is_empty(), "Only a text has lines")
	var book := await make()
	var root: Control = book.get_ui_layer().ui_root
	var panel: NovelicaStoryPanel = root.get_node("LogWindow")
	var log: NovelicaLog = panel.get_node("Log")
	var behind := ColorRect.new()
	root.add_child(behind)
	root.move_child(behind, 0)
	var front := ColorRect.new()
	root.add_child(front)
	panel.size.y = 900
	log.size.y = 900
	book.play()
	forward(book, 4)
	panel.open_by_player()
	for i in 6: await process_frame
	var bar: VScrollBar = Inside.scroll(log).get_v_scroll_bar()
	var usual := VScrollBar.new()
	root.add_child(usual)
	check(bar.get_combined_minimum_size().x == usual.get_combined_minimum_size().x, "The bar is as wide as before")
	for item in ["scroll", "grabber", "grabber_highlight", "grabber_pressed"]:
		var now: StyleBoxFlat = bar.get_theme_stylebox(item)
		var was: StyleBoxFlat = usual.get_theme_stylebox(item)
		check(absf(now.bg_color.r - was.bg_color.r) < 0.01 and absf(now.bg_color.a - was.bg_color.a) < 0.01 and now.corner_radius_top_left == was.corner_radius_top_left, "The bar looks as before: " + item)
	var entries: Array = log._list.get_children()
	check(entries[0].position.y == 0.0 and entries.back().get_rect().end.y < Inside.scroll(log).size.y, "A few texts begin at the top")
	var texts := func() -> Array: return log._list.get_children().map(func(entry): return entry.get_child(0).get_children().back())
	check(texts.call()[1].position.y == 0.0, "Without a name the text moves up")
	check(behind.visibility_layer == 1, "Nothing is hidden at first")
	log.changes = {"body": {"align": ["stretch", "end"], "padding": [0, 20, 0, 40]}, "text": {"look": {"letter_spacing": 6, "line_spacing": 20}}, "scroll_bar": {"min_size": [30, 0], "look": {"track": {"color": "#ff0000"}, "handle": {"color": "#00ff00"}}}}
	log.keep_speaker_space = true
	log.hide_others = "Always"
	for i in 8: await process_frame
	bar = Inside.scroll(log).get_v_scroll_bar()
	check(bar.get_combined_minimum_size().x == 30.0 and bar.get_theme_stylebox("scroll").bg_color == Color.RED and bar.get_theme_stylebox("grabber").bg_color == Color.GREEN, "Another scroll bar")
	entries = log._list.get_children()
	check(is_equal_approx(entries.back().get_rect().end.y, Inside.scroll(log).size.y - 40.0) and entries[0].position.y > 100.0, "A few texts lie at the bottom %s" % [[entries.back().get_rect(), Inside.scroll(log).size]])
	check(texts.call()[0].position.y > 10.0 and texts.call()[1].position.y == texts.call()[0].position.y, "All texts at the same height %s" % [texts.call().map(func(text): return text.position.y)])
	var drawn: Control = texts.call()[1]._drawn
	var plain: Control = load("res://Runtime/Godot/UI/Kit/LogLine.gd").DialogueText.new()
	var style := Entry.new()
	style.font = Styles.unspaced(texts.call()[1].get_theme_font("font"))
	plain.configure("おわり", style, drawn.font_size)
	check(drawn._entry.letter_spacing == 6 and drawn._entry.line_spacing == 20 and is_equal_approx(Inside.paragraphs(drawn)[0].get_line_width(0) - Inside.paragraphs(plain)[0].get_line_width(0), 12.0), "Letters and lines %s" % [[Inside.paragraphs(drawn)[0].get_line_width(0), Inside.paragraphs(plain)[0].get_line_width(0)]])
	plain.free()
	var story: Array = book.shown_texts()
	check(story.size() == 1 and story[0].visibility_layer == 0 and behind.visibility_layer == 0 and front.visibility_layer == 1 and panel.visibility_layer == 1, "Always hides what lies behind")
	check(story[0].visible and behind.visible, "To the story they are still shown")
	panel.close_by_player()
	await process_frame
	check(story[0].visibility_layer == 1 and behind.visibility_layer == 1, "And shows it again")
	log.hide_others = "Opened with Wheel"
	panel.open_by_player()
	await process_frame
	check(behind.visibility_layer == 1, "Opened by a button it stays")
	panel.close_by_player()
	await process_frame
	await wheel(MOUSE_BUTTON_WHEEL_UP)
	await process_frame
	check(panel.is_open() and behind.visibility_layer == 0, "Opened by the wheel it is hidden")
	log.free()
	check(behind.visibility_layer == 1, "A Log which goes shows it again")
	book.free()

func run() -> void:
	root.size = Vector2i(1920, 1080)
	check_core()
	check_look()
	await check_book()
	await check_delayed()
	await check_keys()
	await check_hurry()
	await check_many()
	await check_choices()
	Settings.shared().reset()
	print("LOG TEST ", "PASS" if failures == 0 else "FAIL")
	quit(failures)
