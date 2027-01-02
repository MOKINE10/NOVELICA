extends "res://tests/test_choice.gd"

const Press = preload("res://Core/Interaction/Press.gd")
const Gauge = preload("res://Runtime/Godot/UI/Kit/Gauge.gd")

func run() -> void:
	check_rules()
	check_press()
	check_limit()
	await check_controls()
	await check_gauge()
	await check_kit_storage()
	print("Input kit ", "PASS" if failures == 0 else "FAIL")
	quit(0 if failures == 0 else 1)

func check_rules() -> void:
	var source := "[x] 春 | spring\n[ ] 夏 | summer\n秋 | fall"
	check(Rules.toggles(source).map(func(t): return t.on) == [true, false, false], "Initial toggles")
	check(Rules.validate_toggles(source).is_empty() and Rules.validate_toggles("一つ").is_empty(), "Valid toggles")
	for bad in ["", "a\nb", "a | x\nb | x", "a | 日本", "| x"]:
		check(not Rules.validate_toggles(bad).is_empty(), "Reject toggles: " + bad)
	check(Rules.toggle_answer("一つ", [true]) == true, "One toggle is a boolean")
	var values := {}
	Rules.store(values, "season", Rules.toggle_answer(source, [true, false, true]))
	check(values == {"season_spring": true, "season_summer": false, "season_fall": true, "season": 2}, "Toggles become variables")
	check(Rules.text_answer("  藍 ", false, false) == "藍" and Rules.text_answer(" ", false, false) == null and Rules.text_answer("", false, true) == "", "Text answers")
	check(Rules.text_answer("−４．５", true, false) == -4.5 and Rules.text_answer("42", true, false) is int, "Full-width numbers")
	for bad in ["", "abc", "1x"]: check(Rules.text_answer(bad, true, true) == null, "Not a number: " + bad)
	check(Rules.number(3.0) is int and Rules.number(0.30000000000000004) == 0.3, "Tidy numbers")
	check(Rules.ratio(5, 0, 10) == 0.5 and Rules.ratio(true, 0, 1) == 1.0 and Rules.ratio("x", 0, 1) == 0.0 and Rules.ratio(1, 2, 2) == 0.0, "Gauge ratio")
	check(not Rules.valid_answer({}) and not Rules.valid_answer({"a b": 1}) and not Rules.valid_answer(NAN) and not Rules.valid_answer({"a": []}), "Reject malformed answers")

func check_press() -> void:
	var press := Press.new()
	press.start(Press.Mode.HOLD, 1.0)
	press.press()
	press.advance(0.4)
	check(is_equal_approx(press.value(), 0.4) and not press.done, "Hold progress")
	press.release()
	check(press.value() == 0.0 and not press.done, "Early release starts over")
	press.press()
	press.advance(0.6)
	press.advance(0.6)
	check(press.done and press.value() == 1.0, "Hold completes")
	press.start(Press.Mode.HOLD, 1.0, true)
	press.press()
	press.advance(0.25)
	press.release()
	check(press.done and press.value() == 0.25, "Release answers with the ratio")
	press.start(Press.Mode.REPEAT, 3)
	for i in 3:
		check(not press.done, "Needs three presses")
		press.press()
		press.press()
		press.release()
	check(press.done and press.value() == 3, "One count per press")
	press.start(Press.Mode.REPEAT, 0)
	for i in 20:
		press.press()
		press.release()
	check(not press.done and press.value() == 20, "Count without a goal")

func limited(limit: float, value := "", ask_again := false) -> Dictionary:
	return wait_input(ask_again).merged({"time_limit": limit, "timeout_value": value})

func check_limit() -> void:
	check(Steps.validate([limited(2.0)]).is_empty(), "Valid limit")
	for bad in [limited(-1.0), limited(INF), wait_input().merged({"timeout_value": 1})]: check(not Steps.validate([bad]).is_empty(), "Reject invalid limits")
	var steps := Steps.new()
	var values := {}
	steps.start([limited(1.0, "3")], "a")
	check(steps.step(0.4, values).kind == "wait" and is_equal_approx(steps.time_left(), 0.6), "Time runs")
	check(steps.step(1.0, values).is_empty() and values.chosen == 3 and is_equal_approx(steps.consumed, 0.6), "Timeout value and leftover time")
	steps.start([limited(1.0, "3")], "a")
	check(steps.step(0.0, values).is_empty(), "A timed out answer is remembered")
	steps.start([limited(1.0)], "b")
	steps.step(0.5, values)
	steps.draft = 0.7
	steps.step(0.5, values)
	check(values.chosen == 0.7, "Use the current value")
	steps.start([limited(1.0)], "c")
	steps.step(1.0, values)
	check(values.chosen == false, "Nothing chosen answers false")
	steps.start([limited(1.0, "x")], "d")
	steps.step(0.5, values)
	steps.submit("in time")
	steps.step(1.0, values)
	check(values.chosen == "in time", "Answer before the limit")
	steps.start([wait_input()], "e")
	steps.step(99.0, values)
	check(steps.waiting.action == "Wait Input" and steps.time_left() == -1.0, "No limit by default")

func open_with(control: Control, step := {}) -> Array:
	var book := fixture()
	var intro := book.get_sections()[0].get_segments()[0]
	control.name = "Pick"
	control.fade_duration = 0.0
	control.size = Vector2(1000, 120)
	book.get_ui_layer().ui_root.add_child(control)
	intro.on_start = [wait_input().merged(step, true)]
	await process_frame
	await process_frame
	check(book.play() and control.is_open(), "Open " + control.get_script().resource_path.get_file() + " " + book.last_error)
	return [book, intro]

func check_controls() -> void:
	var slider := NovelicaSlider.new()
	slider.max_value = 10
	slider.initial_value = 4
	slider.format = "{value}度"
	var opened: Array = await open_with(slider)
	var book: Book = opened[0]
	check(Inside.readout(slider).text == "4度", "Slider readout")
	Inside.slider(slider).value = 7
	check(Inside.readout(slider).text == "7度" and slider.current_value() == 7, "Slider value")
	slider._body.get_child(1).pressed.emit()
	book.advance(0.01)
	check(is_same(book.variables.chosen, 7) and not slider.is_open(), "Slider answer")
	book.play()
	check(slider.current_value() == 4, "Slider starts over")
	book.free()

	var toggle := NovelicaToggle.new()
	toggle.toggles = "[x] A | a\nB | b"
	opened = await open_with(toggle)
	book = opened[0]
	toggle._items[1].button_pressed = true
	toggle._body.get_child(2).pressed.emit()
	book.advance(0.01)
	check(book.variables.chosen == 2 and book.variables.chosen_a and book.variables.chosen_b, "Toggle answer")
	book.play()
	check(toggle.current_value() == {"a": true, "b": false}, "Toggles start over")
	book.free()

	var field := NovelicaTextInput.new()
	field.numeric = true
	opened = await open_with(field)
	book = opened[0]
	check(Inside.submit(field).disabled and root.gui_get_focus_owner() == Inside.field(field), "Type at once, submit only a valid answer")
	check(Inside.field(field).is_editing() and Inside.submit(field).focus_mode == Control.FOCUS_NONE, "Keep the keyboard in the field")
	Inside.field(field).text_submitted.emit("")
	check(field.is_open(), "Enter does not submit an empty answer")
	Inside.field(field).text = "４２"
	Inside.field(field).text_submitted.emit("４２")
	book.advance(0.01)
	check(is_same(book.variables.chosen, 42) and root.gui_get_focus_owner() == null, "Number answer")
	book.free()

	var button := NovelicaPressButton.new()
	opened = await open_with(button)
	book = opened[0]
	button._main.pressed.emit()
	book.advance(0.01)
	check(book.variables.chosen == true, "Press answer")
	book.free()

	button = NovelicaPressButton.new()
	button.mode = Press.Mode.HOLD
	opened = await open_with(button)
	book = opened[0]
	button._main.button_down.emit()
	button._tick(0.5)
	check(is_equal_approx(button._progress.value, 0.5) and button.is_open(), "Hold progress bar")
	button._tick(0.6)
	book.advance(0.01)
	check(book.variables.chosen == 1.0 and not button.is_open(), "Hold answer")
	book.free()

	button = NovelicaPressButton.new()
	button.mode = Press.Mode.REPEAT
	button.press_count = 0
	opened = await open_with(button, {"time_limit": 1.0})
	book = opened[0]
	check(button._timer.visible and not button._progress.visible, "Show the time limit, and no progress without a goal")
	for i in 5:
		button._main.button_down.emit()
		button._main.button_up.emit()
	book.advance(0.5)
	check(is_equal_approx(button._timer.value, 0.5) and button.is_open(), "Time bar")
	book.advance(0.75)
	check(is_same(book.variables.chosen, 5) and not button.is_open() and is_equal_approx(opened[1].elapsed, 0.25), "Count until time is up and carry the rest")
	book.free()

func check_gauge() -> void:
	var book := fixture()
	var gauge := Gauge.new()
	gauge.variable = "score"
	gauge.label = "好感度"
	gauge.format = "{value}点"
	gauge.smoothing = 0.0
	gauge.initial_value = 10
	book.get_ui_layer().ui_root.add_child(gauge)
	await process_frame
	await process_frame
	check(gauge._value.text == "10点" and is_equal_approx(gauge._fill.value, 0.1), "Gauge initial value")
	check(gauge.size.y > 0 and gauge.size.x > 0, "Gauge keeps its contents visible at its minimum size")
	book.play()
	book.variables.score = 75.0
	await process_frame
	await process_frame
	check(gauge._value.text == "75点" and is_equal_approx(gauge._fill.value, 0.75), "Gauge follows the variable")
	book.variables.score = "藍"
	await process_frame
	await process_frame
	check(gauge._value.text == "藍点" and gauge._fill.value == 0.0, "Gauge shows text")
	book.free()

func check_kit_storage() -> void:
	var book := fixture()
	var ui := book.get_ui_layer()
	for control in [NovelicaSlider.new(), NovelicaToggle.new(), NovelicaTextInput.new(), NovelicaPressButton.new(), Gauge.new()]:
		control.name = control.get_script().resource_path.get_file().get_basename()
		ui.ui_root.add_child(control)
		control.owner = ui
	ui.ui_root.get_node("PressButton").mode = Press.Mode.REPEAT
	book.get_sections()[0].get_segments()[0].on_end = [limited(3.0, "x", true)]
	await process_frame
	await process_frame
	var io := Text.new()
	var files := io.export_files(book)
	for type in ["Button", "HSlider", "LineEdit", "ProgressBar"]:
		check(files["UI.tscn"].count('type="%s"' % type) == (1 if type == "HSlider" else 0), "Generated %s is not saved" % type)
	var loaded = io.import_files(files)
	check(loaded != null, "Import kit " + io.error)
	if loaded != null:
		check(loaded.get_node("UI/Root/PressButton").mode == Press.Mode.REPEAT and loaded.get_node("UI/Root").has_node("Gauge"), "Restore kit")
		check(loaded.get_sections()[0].get_segments()[0].on_end[0].time_limit == 3.0, "Restore limit")
		loaded.free()
	book.free()
