extends SceneTree
# A whole game with fingers only, on a screen as wide as that of a phone. Nothing
# is called in place of a touch, so that what lies in the way is noticed.
const Inside = preload("res://tests/helpers/Inside.gd")
const Finger = preload("res://tests/helpers/Finger.gd")
const Settings = preload("res://Runtime/Godot/Settings/PlayerSettings.gd")
var failures := 0
var finished := 0
var finger: Finger
var folder := "user://test_touch_%d" % OS.get_process_id()

func check(ok: bool, message: String) -> bool:
	if ok: return true
	failures += 1
	push_error(message)
	return false

func _initialize() -> void: run.call_deferred()

func settle(game: Node) -> void:
	for i in 600:
		await process_frame
		if not Inside.busy(game): break
	await finger.frames()
	if game.in_story(): game.book.set_process(false)

func screen(game: Node) -> Node: return game.get_node(NodePath(game.current_screen())) if game.current_screen() != "" else game

func touch(game: Node, text: String) -> void:
	var button := Finger.button(screen(game), text)
	if not check(button != null, "No button %s on %s" % [text, game.current_screen()]): return
	var twice: bool = screen(game).get("press_twice") == true
	var before: String = game.current_screen()
	await finger.tap(Finger.middle(button))
	await settle(game)
	if not twice: return
	# The first touch only chooses on such a screen.
	check(game.current_screen() == before, "One touch chooses " + text)
	await finger.tap(Finger.middle(button))
	await settle(game)

# The n-th entry of the list on this screen.
func entry(game: Node, index: int) -> Button:
	var list: Node = screen(game).get_node("List")
	return list.find_children("*", "ScrollContainer", true, false)[0].find_children("*", "Button", true, false)[index]

func start() -> Node:
	var game = load("res://Examples/GameDemo.tscn").instantiate()
	game.save_folder = folder
	root.add_child(game)
	game.transition = 0.0
	await settle(game)
	for i in 30:
		if game.current_screen() != "Startup": break
		await finger.tap(Vector2(960, 540))
		await settle(game)
	check(game.current_screen() == "Title", "Touches skip the first pictures: " + game.current_screen())
	return game

func check_game() -> void:
	var game := await start()
	await touch(game, "コンフィグ")
	check(game.current_screen() == "Config", "Opens the settings")
	var volume: HSlider = screen(game).get_node("BGM").find_children("*", "HSlider", true, false)[0]
	var bar := volume.get_global_rect()
	await finger.drag(Vector2(bar.position.x + 5, bar.get_center().y + 20), Vector2(bar.get_center().x, bar.get_center().y + 60))
	check(absf(Settings.shared().get_volume("BGM") - 50.0) <= 5.0, "A slider follows the finger: %s" % Settings.shared().get_volume("BGM"))
	await touch(game, "戻る")
	await touch(game, "話を選ぶ")
	await finger.tap(Finger.middle(entry(game, 0)))
	await settle(game)
	if not check(game.in_story() and game.current_screen() == "", "A story begins: " + game.current_screen()): return
	var book = game.book
	# The seek bar is thin, and a finger comes down beside it.
	var seek: HSlider = book.get_ui_layer().seek_bar
	var section = book.get_current_section()
	var line := seek.get_global_rect()
	var moved := []
	section.segment_started.connect(func(_a = null, _b = null, _c = null): moved.append(section.current_index))
	await finger.down(Vector2(line.position.x + 4, line.end.y + 30))
	check(book.get_ui_layer().is_seeking(), "Takes hold of the bar")
	# A place before the first choice, behind which nothing is decided yet.
	var ticks: int = section.routes.positions.back()
	check(ticks > 0, "There is a place to go to")
	await finger.move(Vector2(line.position.x + line.size.x * ticks / seek.max_value, line.end.y + 90))
	check(moved.is_empty(), "Dragging only shows the place")
	await finger.up()
	check(not book.get_ui_layer().is_seeking() and section.current_index > 0, "Lets go of it there: %s" % section.current_index)
	# Save, go on, and load it again.
	var saved: String = section.get_current_segment().segment_id
	await touch(game, "メニュー")
	check(book.paused, "The menu holds the story")
	await touch(game, "セーブ")
	await finger.tap(Finger.middle(entry(game, 5)))
	await settle(game)
	check(DirAccess.get_files_at(folder + "/bookmarks").size() >= 1, "Saved by a touch")
	await touch(game, "戻る")
	await touch(game, "続ける")
	check(game.current_screen() == "" and not book.paused, "And the story goes on")
	# The interface goes away by its button, and comes back by any touch.
	await touch(game, "隠す")
	check(book.interface_hidden, "Hidden")
	await finger.tap(Vector2(960, 400))
	check(not book.interface_hidden and section.get_current_segment().segment_id == saved, "The touch only brings it back")
	await touch(game, "メニュー")
	await touch(game, "タイトルへ")
	if game.has_dialog():
		var yes: Button = Inside.dialog(game).find_children("*", "Button", true, false)[0]
		await finger.tap(Finger.middle(yes))
		await settle(game)
	check(game.current_screen() == "Title", "Leaves the story: " + game.current_screen())
	await touch(game, "つづきから")
	var used: Array = screen(game).get_node("List").find_children("*", "ScrollContainer", true, false)[0].find_children("*", "Button", true, false).filter(func(item): return not item.disabled)
	if check(not used.is_empty(), "Something can be loaded"):
		await finger.tap(Finger.middle(used.back()))
		await settle(game)
		check(game.in_story() and game.book.get_current_section().get_current_segment().segment_id == saved, "Loads the same place")
	game.free()
	await finger.frames()
	finished += 1

func answer(book: Node, title: String) -> Control:
	for i in 400:
		var segment = book.get_current_section().get_current_segment()
		var control: Control = segment.input_control()
		if control != null and control.name == title:
			await finger.frames()
			return control
		book.advance(0.1)
		await process_frame
	check(false, "The story does not get to " + title)
	return null

func inner(control: Control, kind: String, index := 0) -> Control: return control.find_children("*", kind, true, false)[index]

func check_inputs() -> void:
	var book = load("res://Examples/InputKitDemo.tscn").instantiate()
	root.add_child(book)
	book.set_process(false)
	await finger.frames()
	check(book.play(), book.last_error)
	var values: Dictionary = book.variables
	var name := await answer(book, "Name")
	var field: LineEdit = inner(name, "LineEdit")
	check(not field.virtual_keyboard_enabled or field.virtual_keyboard_show_on_focus, "The keyboard of the phone comes up with the field")
	await finger.tap(Finger.middle(field))
	check(field.has_focus() and field.is_editing(), "A touch begins to write")
	for letter in "あお":
		for pressed in [true, false]:
			var key := InputEventKey.new()
			key.unicode = letter.unicode_at(0)
			key.pressed = pressed
			Input.parse_input_event(key)
		Input.flush_buffered_events()
	await finger.frames()
	await finger.tap(Finger.middle(Finger.button(name, "決定")))
	var season := await answer(book, "Season")
	check("あお" in values.values(), "The name is taken: %s" % values)
	await finger.tap(Finger.middle(Finger.button(season, "秋")))
	var energy := await answer(book, "Energy")
	check("秋" in values.values(), "An answer is chosen: %s" % values)
	var slider: HSlider = inner(energy, "HSlider")
	var place := slider.get_global_rect()
	await finger.drag(Vector2(place.position.x + 6, place.get_center().y), Vector2(place.end.x - 4, place.get_center().y + 40))
	check(slider.value == slider.max_value, "To the end: %s" % slider.value)
	await finger.tap(Finger.middle(Finger.button(energy, "決定")))
	var items := await answer(book, "Items")
	check(roundi(slider.max_value) in values.values(), "The number is taken: %s" % values)
	var toggles := items.find_children("*", "Button", true, false)
	var said: String = toggles[1].text
	await finger.tap(Finger.middle(toggles[1]))
	check(toggles[1].text != said, "Switches: %s" % toggles[1].text)
	await finger.tap(Finger.middle(Finger.button(items, "決定")))
	# Another app comes up while the finger is down. Nothing may stay pressed.
	var charge := await answer(book, "Charge")
	var hold: Button = inner(charge, "Button")
	var gauge: ProgressBar = inner(charge, "ProgressBar")
	await finger.down(Finger.middle(hold))
	await create_timer(0.3).timeout
	check(gauge.value > 0.0, "Holding fills the gauge")
	await finger.up(true)
	await finger.frames()
	check(gauge.value == 0.0 and not hold.button_pressed, "The system took the finger away: %s" % gauge.value)
	await finger.down(Finger.middle(hold))
	for i in 600:
		if not charge.is_open(): break
		await create_timer(0.02).timeout
	check(not charge.is_open(), "Held to the end")
	await finger.up()
	var taps := await answer(book, "Taps")
	for i in 7: await finger.tap(Finger.middle(inner(taps, "Button")), Vector2.ZERO)
	for i in 600:
		if not taps.is_open(): break
		await create_timer(0.02).timeout
	var finish := await answer(book, "Finish")
	check(7 in values.values(), "Every quick touch counts: %s" % values)
	await finger.tap(Finger.middle(inner(finish, "Button")))
	check(not finish.is_open(), "The end")
	book.free()
	await finger.frames()
	finished += 1

func away(game: Node) -> void:
	for what in [NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_APPLICATION_PAUSED]: root.propagate_notification(what)
	await finger.frames(2)
	for what in [NOTIFICATION_APPLICATION_RESUMED, NOTIFICATION_APPLICATION_FOCUS_IN]: root.propagate_notification(what)

# The player goes to another app in the middle of it all, and comes back.
func check_return() -> void:
	var game := await start()
	game.new_game(game.books[0])
	await settle(game)
	var book = game.book
	var layer = book.get_ui_layer()
	var section = book.get_current_section()
	var line: Rect2 = layer.seek_bar.get_global_rect()
	await finger.down(line.get_center())
	check(layer.is_seeking(), "Holds the seek bar")
	await finger.up(true)
	await away(game)
	check(not layer.is_seeking() and book.playing and not book.paused, "The story is not held for ever")
	var size := root.content_scale_size
	var index: int = section.current_index
	var elapsed: float = section.get_current_segment().elapsed
	# The system gives another shape for a moment.
	root.size_changed.disconnect(NovelicaPlayer.ScreenView.shared()._update)
	root.content_scale_size = size + Vector2i(0, 200)
	root.size_changed.connect(NovelicaPlayer.ScreenView.shared()._update)
	await away(game)
	await finger.frames(8)
	check(root.content_scale_size == size, "The shape is right again: %s" % root.content_scale_size)
	check(section.current_index == index and section.get_current_segment().elapsed == elapsed, "The story stands where it was")
	await touch(game, "メニュー")
	await away(game)
	await finger.frames()
	check(game.current_screen() == "Menu" and book.paused, "An open menu stays")
	await touch(game, "続ける")
	check(game.current_screen() == "" and not book.paused, "And touches still reach it")
	game.free()
	await finger.frames()
	finished += 1

# Without a touchscreen. Arrows and the cross of a gamepad begin with the first
# element. They do not get to the next one on a screen of elements yet, and Godot
# gives the other buttons of a gamepad no meaning unless the project does.
func send(event: InputEvent) -> void:
	for pressed in [true, false]:
		event.pressed = pressed
		Input.parse_input_event(event.duplicate())
		Input.flush_buffered_events()
		await process_frame
	await finger.frames()

func pad(button: JoyButton) -> void:
	var event := InputEventJoypadButton.new()
	event.button_index = button
	await send(event)

func key(code: Key) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	await send(event)

func check_keys() -> void:
	var game := await start()
	root.gui_release_focus()
	await pad(JOY_BUTTON_DPAD_DOWN)
	check(root.gui_get_focus_owner() == Finger.button(screen(game), "話を選ぶ"), "The cross begins with the first button: %s" % root.gui_get_focus_owner())
	# As with a finger the first press only chooses.
	for i in 2: await key(KEY_ENTER)
	await settle(game)
	check(game.current_screen() == "Books", "Enter opens it: " + game.current_screen())
	await key(KEY_ESCAPE)
	await settle(game)
	check(game.current_screen() == "Title", "Esc goes back: " + game.current_screen())
	game.new_game(game.books[0])
	await settle(game)
	game.book.hide_interface()
	await pad(JOY_BUTTON_A)
	check(not game.book.interface_hidden, "Any button of a gamepad shows the interface again")
	game.free()
	await finger.frames()
	finished += 1

func run() -> void:
	root.size = Vector2i(1600, 720)
	finger = Finger.new(root)
	await check_game()
	await check_inputs()
	await check_return()
	await check_keys()
	check(finished == 4, "Every part ran to its end")
	print("Touch: ", "PASS" if failures == 0 else "FAIL (%d)" % failures)
	quit(0 if failures == 0 else 1)
