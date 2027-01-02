extends SceneTree
# A finger scrolls lists by their entries, and still chooses with a small movement.
const Inside = preload("res://tests/helpers/Inside.gd")
var failures := 0

func check(ok: bool, message: String) -> void:
	if ok: return
	failures += 1
	push_error(message)

func _initialize() -> void: run.call_deferred()

func send(event: InputEvent, at: Vector2) -> void:
	event.position = at
	Input.parse_input_event(event)
	Input.flush_buffered_events()

func tap(at: Vector2, drift := Vector2.ZERO) -> void:
	var touch := InputEventScreenTouch.new()
	touch.pressed = true
	send(touch, at)
	await process_frame
	for i in 6 if drift != Vector2.ZERO else 0:
		var drag := InputEventScreenDrag.new()
		drag.relative = drift / 6.0
		send(drag, at + drift * (i + 1) / 6.0)
		await process_frame
	touch = InputEventScreenTouch.new()
	send(touch, at + drift)
	for i in 4: await process_frame

func middle(control: Control) -> Vector2: return control.get_global_rect().get_center()

func check_dropdown(area: Control) -> void:
	var dropdown := NovelicaDropdown.new()
	dropdown.start_open = true
	dropdown.options = "\n".join(range(30).map(func(i): return "項目%d | %d" % [i, i]))
	dropdown.position = Vector2(50, 20)
	area.add_child(dropdown)
	dropdown.size = Vector2(700, 90)
	for i in 4: await process_frame
	var box: Button = Inside.dropdown(dropdown)
	await tap(middle(box), Vector2(0, 6))
	check(box.is_open(), "Opens")
	if not box.is_open(): return
	var entries: Array = box._shade.find_children("*", "Button", true, false)
	var scroll: ScrollContainer = entries[0].get_parent().get_parent()
	await tap(middle(entries[4]), Vector2(0, -200))
	check(scroll.scroll_vertical > 100 and box.is_open() and box.selected == -1, "Scrolls and chooses nothing: %d %d" % [scroll.scroll_vertical, box.selected])
	for i in 30: await process_frame
	var wanted := -1
	for i in entries.size():
		if wanted < 0 and scroll.get_global_rect().encloses(entries[i].get_global_rect()): wanted = i
	check(wanted > 0, "Others have come into sight")
	await tap(middle(entries[wanted]), Vector2(0, 8))
	check(not box.is_open() and box.selected == wanted, "A small movement chooses: %d, not %d" % [box.selected, wanted])
	dropdown.free()

func check_list(area: Control) -> void:
	var list := NovelicaList.new()
	list.position = Vector2(50, 20)
	area.add_child(list)
	list.size = Vector2(400, 300)
	var pressed := [0]
	for i in 12:
		var button := NovelicaButton.new()
		button.custom_minimum_size = Vector2(300, 100)
		list.add_child(button)
		button.pressed.connect(func(): pressed[0] += 1)
	for i in 4: await process_frame
	await tap(Vector2(200, 250), Vector2(0, -150))
	check(list._bar.value > 100.0 and pressed[0] == 0, "A list scrolls by its buttons: %s %s" % [list._bar.value, pressed[0]])
	await tap(Vector2(200, 180), Vector2(0, 5))
	check(pressed[0] == 1, "And they can be pressed: %s" % pressed[0])
	list.free()

func check_missing(area: Control) -> void:
	var panel := NovelicaInputPanel.new()
	panel.paged = true
	panel.missing_element = "First/Missing"
	var first := NovelicaPanel.new()
	first.name = "First"
	var one := NovelicaDropdown.new()
	var two := NovelicaDropdown.new()
	one.answer_name = "one"
	two.answer_name = "two"
	var missing := Label.new()
	missing.name = "Missing"
	for item in [one, two, missing]: first.add_child(item)
	panel.add_child(first)
	panel.add_child(NovelicaPanel.new())
	area.add_child(panel)
	await process_frame
	panel.open() if panel.has_method("open") else panel.appear(true)
	await process_frame
	panel.turn_page(1)
	check(missing.visible and panel.page == 0, "Says that answers are missing")
	one.set_value("春")
	for i in 2: await process_frame
	check(missing.visible, "One is still missing")
	two.set_value("夏")
	for i in 2: await process_frame
	check(not missing.visible, "None is missing any more")
	panel.turn_page(1)
	check(panel.page == 1, "Goes on")
	panel.free()

func run() -> void:
	root.size = Vector2i(1152, 648)
	Input.emulate_touch_from_mouse = true
	var area := Control.new()
	root.add_child(area)
	area.size = Vector2(1152, 648)
	await check_dropdown(area)
	await check_list(area)
	await check_missing(area)
	print("Finger scroll: ", "PASS" if failures == 0 else "FAIL")
	quit(0 if failures == 0 else 1)
