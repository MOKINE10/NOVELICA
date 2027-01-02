extends SceneTree
# Every element says with is_shown whether it is shown, and can be used on its
# own. Functions of the story only use it and give it back.
const Inside = preload("res://tests/helpers/Inside.gd")
const Segment = preload("res://Runtime/Godot/Book/Segment.gd")
const Shown = preload("res://Runtime/Godot/UI/Shown.gd")
const Elements = preload("res://Runtime/Godot/UI/UiElements.gd")
const UiFile = preload("res://Core/UI/UiFile.gd")
const BookScript = preload("res://Runtime/Godot/Book/Book.gd")
const Section = preload("res://Runtime/Godot/Book/Section.gd")
const Block = preload("res://Runtime/Godot/Block/Block.gd")
var failures := 0

func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)

func _initialize() -> void: run.call_deferred()

func frames(count := 2) -> void:
	for i in count: await process_frame

func make_book() -> Node:
	var book := BookScript.new()
	book.size = Vector2(1920, 1080)
	var section := Section.new()
	section.name = "One"
	book.add_child(section)
	book.first_section_id = section.section_id
	for i in 3:
		var segment := Segment.new()
		segment.name = "S%d" % i
		segment.segment_id = "s%d" % i
		section.add_child(segment)
		var block := Block.new()
		block.wait = 1.0
		segment.add_child(block)
	return book

func ask(input: String) -> Dictionary: return {"action": "Wait Input", "input": input, "variable": "answer", "save_answer": false, "time_limit": 0.0, "timeout_value": ""}

func check_alone() -> void:
	# A note which is always there, without any story.
	var note := NovelicaTextInput.new()
	note.start_open = true
	var got := []
	note.submitted.connect(func(value): got.append(value))
	root.add_child(note)
	await frames()
	check(note.is_shown and note.is_visible_in_tree(), "Shown from the start")
	Inside.field(note).text = "買い物"
	note._refresh()
	check(note.value == "買い物", "Its value can be read at any time")
	Inside.submit(note).pressed.emit()
	check(got == ["買い物"], "And it tells when it is decided")
	var changes := []
	note.shown_changed.connect(func(value): changes.append(value))
	note.is_shown = false
	note.is_shown = false
	note.is_shown = true
	check(changes == [false, true] and note.value == "買い物", "Hiding keeps the text: %s" % [changes])
	note.reset()
	check(note.value == null, "Empty again")
	note.free()
	# Pressed again and again.
	var press := NovelicaPressButton.new()
	press.start_open = true
	var count := []
	press.submitted.connect(func(value): count.append(value))
	root.add_child(press)
	press._main.pressed.emit()
	press._main.pressed.emit()
	check(count == [true, true], "A button which stays: %s" % [count])
	press.free()
	var later := NovelicaChoice.new()
	root.add_child(later)
	check(not later.is_shown and not later.visible, "Hidden unless the author says so")
	later.free()

func check_story() -> void:
	var book := make_book()
	root.add_child(book)
	var ui: NovelicaUI = book.get_ui_layer()
	var choice := NovelicaTextInput.new()
	choice.name = "Ask"
	choice.fade_duration = 0.0
	var note := NovelicaTextInput.new()
	note.name = "Note"
	note.start_open = true
	var panel := NovelicaPanel.new()
	panel.name = "Panel"
	panel.duration = 0.1
	var text := Label.new()
	text.name = "Text"
	for node in [choice, note, panel, text]: ui.ui_root.add_child(node)
	var segments: Array = book.get_sections()[0].get_segments()
	segments[1].on_end = [ask("Ask")]
	segments[2].on_start = [ask("Note")]
	book.set_process(false)
	await frames()
	check(ui.is_shown("Note") and ui.is_shown("Text") and not ui.is_shown("Ask") and not ui.is_shown("Panel"), "As the author has it")
	# Before the story, a script decides how it begins.
	ui.set_shown("Text", false)
	check(book.play() and not text.visible, "The story begins so: " + book.last_error)
	ui.set_shown("Text", true)
	panel.is_shown = true
	check(text.visible and panel.is_shown and not book.paused, "A script shows them")
	book.advance(1.0)
	check(segments[1] == book.get_sections()[0].get_current_segment() and text.visible, "They stay in the next Segment")
	book.advance(1.0)
	check(choice.is_shown and Inside.field(choice).has_focus() and segments[1].input_control() == choice, "Wait Input shows it")
	check(not ui.capture_state().Ask.visible, "That is not a state of the story")
	Inside.field(choice).text = "はい"
	choice._refresh()
	ui.set_shown("Ask", false)
	check(not choice.visible and book.playing and segments[1].waiting.get("action") == "Wait Input", "Hidden by a script, the story still waits")
	ui.set_shown("Ask", true)
	check(choice.value == "はい", "With what was entered")
	var order := []
	choice.shown_changed.connect(func(value): order.append([value, choice.value]))
	Inside.submit(choice).pressed.emit()
	check(order == [[false, "はい"]] and choice.value == null, "First out of sight, then empty: %s" % [order])
	book.advance(0.1)
	check(book.variables.get("answer") == "はい", "The answer is stored: %s" % [book.variables])
	check(segments[2].input_control() == note and note.is_shown, "The next one was there already")
	Inside.field(note).text = "メモ"
	note._refresh()
	Inside.submit(note).pressed.emit()
	book.advance(0.1)
	check(book.variables.answer == "メモ" and note.is_shown and note.value == "メモ", "And stays as it is")
	# Moving to another place takes back what scripts and functions did.
	check(book.seek_segment(0) and not text.visible and not panel.is_shown and note.is_shown and not choice.is_shown, "Back at the beginning: %s" % [ui.capture_state()])
	ui.set_shown("Text", true, 0.05)
	check(text.visible and text.modulate.a == 0.0, "Fades in")
	await create_timer(0.2).timeout
	check(text.modulate.a == 1.0, "Until it is there")
	ui.set_shown("Text", false, 0.05)
	await create_timer(0.2).timeout
	check(not ui.is_shown("Text"), "And out")
	# A window which fades is emptied only when nobody can see it any more.
	var window := NovelicaInputPanel.new()
	window.duration = 0.2
	var inside := NovelicaTextInput.new()
	inside.answer_name = "name"
	window.add_child(inside)
	ui.ui_root.add_child(window)
	await frames()
	ui.lend(window)
	await create_timer(0.3).timeout
	Inside.field(inside).text = "あ"
	inside._refresh()
	ui.take_back(window)
	await frames()
	check(window.visible and not window.is_shown and inside.value == "あ", "Still there while it fades: %s" % [[window.visible, window.is_shown, inside.value]])
	await create_timer(0.4).timeout
	check(not window.visible and inside.value == null, "Then empty: %s" % [inside.value])
	book.free()

# The same elements on a screen, which has no story.
func check_screen() -> void:
	var player := NovelicaPlayer.new()
	player.save_folder = "user://test_shown_%d" % OS.get_process_id()
	player.transition = 0.0
	for title in ["Title", "Notes"]:
		var screen := NovelicaScreen.new()
		screen.name = title
		player.add_child(screen)
	var note := NovelicaTextInput.new()
	note.name = "Note"
	note.start_open = true
	var closed := NovelicaPanel.new()
	closed.name = "Closed"
	player.get_node("Notes").add_child(note)
	player.get_node("Notes").add_child(closed)
	root.add_child(player)
	await frames(4)
	var notes: NovelicaScreen = player.get_node("Notes")
	check(player.get_node("Title").is_shown and not notes.is_shown, "The title")
	notes.is_shown = true
	await frames(4)
	check(notes.is_shown and player.current_screen() == "Notes" and note.is_visible_in_tree() and not closed.is_shown, "A script opens a screen")
	Inside.field(note).text = "a"
	check(note.value == "a", "And its input can be used")
	closed.is_shown = true
	check(closed.visible, "Like a panel on it")
	notes.is_shown = false
	await frames(4)
	check(not notes.is_shown and player.current_screen() == "Title" and note.is_shown and note.value == null and not closed.is_shown, "Closed, and as at first")
	player.free()

func check_file() -> void:
	var book := make_book()
	root.add_child(book)
	var ui: Node = book.get_ui_layer()
	var elements := Elements.new()
	var choice := NovelicaChoice.new()
	choice.name = "Ask"
	ui.ui_root.add_child(choice)
	var written := elements.export_elements(ui)
	var ask_of := func(list): return list.filter(func(item): return item.name == "Ask")[0]
	check(not ask_of.call(written).settings.has("start_open") and not ask_of.call(written).has("visible"), "The files of older works stay as they are")
	ask_of.call(written).settings.start_open = true
	check(elements.apply(ui, UiFile.write(written)) and Shown.authored(ui.ui_root.get_node("Ask")), "Read " + elements.error)
	check(ask_of.call(elements.export_elements(ui)).settings.start_open == true, "And written")
	book.free()

func run() -> void:
	root.size = Vector2i(1920, 1080)
	await check_alone()
	await check_story()
	await check_screen()
	check_file()
	print("Shown checks: %s (%d failures)" % ["PASS" if failures == 0 else "FAIL", failures])
	quit(0 if failures == 0 else 1)
