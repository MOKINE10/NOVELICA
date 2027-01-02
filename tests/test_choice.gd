extends "res://tests/test_interaction.gd"
const Inside = preload("res://tests/helpers/Inside.gd")

const Choice = preload("res://Runtime/Godot/UI/Kit/Choice.gd")
const Rules = preload("res://Core/Interaction/InputRules.gd")
const Routes = preload("res://Core/Interaction/Routes.gd")

func run() -> void:
	check_core()
	await check_playback(false)
	await check_playback(true)
	await check_consecutive()
	await check_storage()
	print("Choice ", "PASS" if failures == 0 else "FAIL")
	quit(0 if failures == 0 else 1)

func wait_input(ask_again := false, variable := "chosen") -> Dictionary:
	return {"action": "Wait Input", "input": "Pick", "variable": variable, "ask_again": ask_again}

func add_choice(book: Book, options := "はい | true\nいいえ | false") -> Choice:
	var choice := Choice.new()
	choice.name = "Pick"
	choice.options = options
	choice.fade_duration = 0.0
	choice.size = Vector2(800, 100)
	book.get_ui_layer().ui_root.add_child(choice)
	return choice

func press(choice: Choice, index: int) -> void:
	choice._body.get_child(index).pressed.emit()

func check_core() -> void:
	var parsed := Rules.options('はい | true\n\n二 | 2\n1.5 | 1.5\n文字 | "2"\n押す')
	check(parsed.map(func(o): return o.value) == [true, 2, 1.5, "2", "押す"], "Typed option values")
	check(parsed[0].text == "はい" and parsed[4].text == "押す", "Option text")
	check(Rules.validate_options("a\nb").is_empty() and Rules.validate_options('a | 2\nb | "2"').is_empty(), "Valid options")
	for bad in ["", "a\na", "a | 1\nb | 1", "| 1", "a |"]:
		check(not Rules.validate_options(bad).is_empty(), "Reject options: " + bad)
	check(Steps.validate([wait_input()]).is_empty(), "Valid Wait Input")
	var older := wait_input()
	older.erase("ask_again")
	check(Steps.validate([older]).is_empty(), "Ask Again is optional")
	for bad in [Steps.create("Wait Input"), wait_input(false, "1x"), wait_input().merged({"ask_again": 1}, true)]:
		check(not Steps.validate([bad]).is_empty(), "Reject invalid Wait Input")
	# Portable rule: no nodes are involved in remembering or changing an answer.
	var steps := Steps.new()
	var values := {}
	steps.start([wait_input()], "s/on_end")
	check(steps.step(0.1, values).kind == "wait" and not steps.accept(), "Click does not answer")
	check(not steps.submit([]) and steps.submit(true) and not steps.submit(false), "Accept one scalar")
	check(steps.step(0.1, values).is_empty() and values.chosen == true, "Store the answer")
	values.chosen = false
	steps.start([wait_input()], "s/on_end")
	check(steps.step(0.1, values).is_empty() and values.chosen == true, "Reuse and restore the answer")
	steps.start([wait_input()], "other/on_end")
	check(steps.step(0.1, values).kind == "wait", "Answers belong to one step")
	steps.start([wait_input(true)], "s/on_end")
	check(steps.step(0.1, values).kind == "wait", "Ask again")
	steps.submit(true)
	check(steps.step(0.1, values).is_empty(), "Same answer keeps the path")
	steps.start([wait_input(true), {"action": "Update Variable", "variable": "after", "expression": "1"}], "s/on_end")
	steps.step(0.1, values)
	steps.submit("text")
	check(steps.step(0.1, values).kind == "reroute" and values.chosen == "text", "Different type counts as a change")
	check(steps.step(0.1, values).is_empty() and values.after == 1, "Continue after rerouting")

# fixture(): intro, Group(First[a, Group(Yes/No)], Second[b]), join, last
func check_playback(ask_again: bool) -> void:
	var book := fixture()
	var section := book.get_sections()[0]
	section.get_node("Group1 Decision/First").condition = "chosen"
	section.get_segments()[0].on_end = [wait_input(ask_again)]
	var choice := add_choice(book)
	await process_frame
	await process_frame
	check(book.play(), "Play " + book.last_error)
	book.advance(0.5)
	check(not choice.is_shown and not choice.visible, "Hidden before the wait")
	press(choice, 0)
	check(not book.variables.has("chosen"), "Ignore input while closed")
	book.advance(0.6)
	check(choice.is_shown and Inside.frame(choice).is_visible_in_tree(), "Shown while waiting")
	check(not book.seek_segment(1), "Cannot seek past an unopened Group")
	press(choice, 0)
	check(not choice.is_open(), "Hidden after the answer")
	book.advance(0.1)
	check(section.get_current_segment().segment_id == "a" and book.variables.chosen == true, "Answer selects the Route")
	book.advance(1.0)
	check(section.get_current_segment().segment_id == "inner", "Nested Route opened")
	check(book.seek_segment(0), "Rewind")
	book.advance(1.1)
	if not ask_again:
		check(not choice.is_open() and section.get_current_segment().segment_id == "a", "Reuse the previous answer")
	else:
		check(choice.is_open() and section.get_current_segment().segment_id == "intro", "Ask again after rewinding")
		check(book.seek_segment(1) and not choice.is_open(), "Seeking away closes the input and keeps the path")
		check(section.get_current_segment().segment_id == "a" and book.variables.chosen == true, "Old answer stays without a new one")
		book.seek_segment(0)
		book.advance(1.1)
		press(choice, 0)
		book.advance(0.1)
		check(section.routes.frontier == -1 and section.get_current_segment().segment_id == "a", "Same answer keeps opened Routes")
		book.seek_segment(0)
		book.advance(1.1)
		press(choice, 1)
		book.advance(0.1)
		check(section.get_current_segment().segment_id == "b" and section.routes.choices.size() == 1, "New answer switches the Route")
		check(section.seek_count() == 4 and book.playing, "Seek range follows the new Route")
		book.advance(1.0)
		check(section.get_current_segment().segment_id == "join", "Continue through the join")
	book.play()
	book.advance(1.1)
	check(choice.is_open(), "Playing from the start asks again even though variables remain")
	book.stop()
	check(not choice.is_open(), "Stop closes the input")
	book.free()

func check_consecutive() -> void:
	var book := fixture()
	var intro := book.get_sections()[0].get_segments()[0]
	intro.on_start = [wait_input(false, "first"), wait_input(false, "second")]
	var choice := add_choice(book, "A\nB")
	await process_frame
	await process_frame
	book.play()
	check(choice.is_open(), "On Start input")
	press(choice, 0)
	book.advance(0.1)
	check(choice.is_open() and book.variables.first == "A" and not book.variables.has("second"), "Same control serves the next input")
	press(choice, 1)
	book.advance(0.1)
	check(not choice.is_open() and book.variables.second == "B" and intro.current_index == 0, "Both answers stored")
	# Arrow keys focus an option only on request.
	book.play()
	check(root.gui_get_focus_owner() == null, "Nothing is focused at first")
	var key := InputEventAction.new()
	key.action = "ui_down"
	key.pressed = true
	choice._unhandled_key_input(key)
	check(root.gui_get_focus_owner() == choice._body.get_child(0), "Focus with arrow keys")
	choice.is_shown = false
	book.play()
	check(choice.is_visible_in_tree(), "Show an input hidden by its author")
	press(choice, 0)
	check(not choice.visible, "Restore its visibility")
	# A Theme on an ancestor which styles the kit replaces the default.
	var drawn: Control = choice._body.get_child(0)
	check(drawn.theme != null and drawn.get_theme_stylebox("normal") == Choice.Styles.standard().theme.get_stylebox("normal", drawn.theme_type_variation), "Default Theme")
	var theme := Theme.new()
	theme.set_type_variation("InputButton", "Button")
	theme.set_stylebox("normal", "InputButton", StyleBoxEmpty.new())
	book.get_ui_layer().ui_root.theme = theme
	await process_frame
	check(choice._body.get_child(0).theme == null and choice._body.get_child(0).get_theme_stylebox("normal") is StyleBoxEmpty, "Inherited Theme")
	book.free()

func check_storage() -> void:
	var book := fixture()
	var intro := book.get_sections()[0].get_segments()[0]
	intro.on_end = [wait_input(true)]
	var choice := add_choice(book, "春 | 1\n秋 | 2")
	choice.owner = book.get_ui_layer()
	choice.vertical = true
	await process_frame
	await process_frame
	var io := Text.new()
	var files := io.export_files(book)
	check(io.error.is_empty() and not files["UI.tscn"].contains('type="Button"'), "Generated buttons are not saved " + io.error)
	var loaded = io.import_files(files)
	check(loaded != null, "Import " + io.error)
	if loaded != null:
		check(loaded.get_sections()[0].get_segments()[0].on_end == intro.on_end, "Wait Input in Book.json")
		var restored = loaded.get_node("UI/Root/Pick")
		check(restored.options == choice.options and restored.vertical, "Choice in UI.tscn")
		loaded.free()
	book.free()
