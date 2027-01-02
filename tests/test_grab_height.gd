extends SceneTree
# Sliders and the seek bar take presses a little beside what one sees.
const Inside = preload("res://tests/helpers/Inside.gd")
const GrabSlider = preload("res://Runtime/Godot/UI/GrabSlider.gd")
const Elements = preload("res://Runtime/Godot/UI/UiElements.gd")
const File = preload("res://Core/UI/UiFile.gd")
const Text = preload("res://Runtime/Godot/Text/BookText.gd")
const Wheel = preload("res://Runtime/Godot/UI/Wheel.gd")
var failures := 0
# What nothing in the interface has taken.
var missed := 0

class Below extends Node:
	var test: SceneTree
	func _unhandled_input(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.pressed: test.missed += 1

func check(ok: bool, message: String) -> void:
	if ok: return
	failures += 1
	push_error(message)

func _initialize() -> void: run.call_deferred()

func send(at: Vector2, down: bool, button := MOUSE_BUTTON_LEFT) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = button
	event.button_mask = MOUSE_BUTTON_MASK_LEFT if down and button == MOUSE_BUTTON_LEFT else 0
	event.pressed = down
	event.position = at
	event.global_position = at
	root.push_input(event, true)

func move(at: Vector2, mask := 0) -> void:
	var event := InputEventMouseMotion.new()
	event.position = at
	event.global_position = at
	event.button_mask = mask
	root.push_input(event, true)

func click(at: Vector2, button := MOUSE_BUTTON_LEFT) -> void:
	move(at)
	send(at, true, button)
	send(at, false, button)
	await process_frame

func slider(at: Rect2, height: float, parent: Node) -> HSlider:
	var made := GrabSlider.make(height)
	made.position = at.position
	parent.add_child(made)
	made.size = at.size
	return made

func check_slider() -> void:
	var layer := CanvasLayer.new()
	root.add_child(layer)
	var area := Control.new()
	area.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(area)
	area.size = Vector2(1000, 600)
	var bar := slider(Rect2(100, 300, 400, 16), 96.0, area)
	await process_frame
	check(bar.size.y == 16.0, "It looks as before: %s" % bar.size)
	for y in [262.0, 308.0, 354.0]:
		bar.value = 0.0
		await click(Vector2(300, y))
		check(absf(bar.value - 50.0) < 3.0 and missed == 0, "A press at %s: %s" % [y, bar.value])
	for at in [Vector2(300, 255), Vector2(300, 361), Vector2(45, 308), Vector2(555, 308)]:
		bar.value = 10.0
		missed = 0
		await click(at)
		check(bar.value == 10.0 and missed == 1, "Too far away: %s" % at)
	missed = 0
	await click(Vector2(540, 308))
	check(bar.value == 100.0, "A finger beside the right end")
	# A drag goes on, wherever it leads.
	move(Vector2(300, 340))
	send(Vector2(300, 340), true)
	move(Vector2(200, 500), MOUSE_BUTTON_MASK_LEFT)
	send(Vector2(200, 500), false)
	check(absf(bar.value - 25.0) < 3.0, "Drag: %s" % bar.value)
	# The wheel belongs to the story beside what one sees.
	bar.value = 50.0
	await click(Vector2(300, 340), MOUSE_BUTTON_WHEEL_UP)
	check(bar.value == 50.0 and missed == 1, "The wheel beside it: %s %d" % [bar.value, missed])
	await click(Vector2(300, 308), MOUSE_BUTTON_WHEEL_UP)
	check(bar.value == 51.0, "The wheel over it: %s" % bar.value)
	# A button keeps its place, before and after the slider in the scene.
	for first in [true, false]:
		var button := Button.new()
		var pressed := [0]
		button.pressed.connect(func(): pressed[0] += 1)
		button.position = Vector2(280, 320)
		area.add_child(button)
		button.size = Vector2(60, 40)
		if first: area.move_child(button, 0)
		bar.value = 10.0
		await click(Vector2(300, 340))
		check(pressed[0] == 1 and bar.value == 10.0, "The button answers")
		await click(Vector2(400, 340))
		check(pressed[0] == 1 and bar.value > 70.0, "And the slider beside the button")
		button.hide()
		bar.value = 10.0
		await click(Vector2(300, 340))
		check(pressed[0] == 1 and bar.value > 40.0, "A hidden button takes nothing")
		button.free()
	# The nearer one of two, in both orders.
	var other := slider(Rect2(100, 350, 400, 16), 96.0, area)
	for turn in 2:
		for pair in [[330.0, bar, other], [337.0, other, bar]]:
			bar.value = 0.0
			other.value = 0.0
			await click(Vector2(300, pair[0]))
			check(pair[1].value > 40.0 and pair[2].value == 0.0, "The nearer slider at %s" % pair[0])
		area.move_child(other, 0)
	other.free()
	bar.grab = 0.0
	bar.value = 10.0
	missed = 0
	await click(Vector2(300, 320))
	check(bar.value == 10.0 and missed == 1, "0 is only what one sees")
	bar.grab = 96.0
	bar.editable = false
	missed = 0
	await click(Vector2(300, 340))
	check(missed == 1, "One which cannot be moved takes nothing beside itself")
	layer.free()

# The sliders of the kit keep the setting, and only write what is not usual.
func check_kit() -> void:
	var ui: Node = load(Text.STANDARD_UI).instantiate()
	root.add_child(ui)
	var elements := Elements.new()
	var source := '{"ui_version": 1, "elements": [{"name": "SeekBar", "type": "SeekBar", "settings": {"follow_text_window": false%s}, "place": {"from": "top_left", "distance": [100, 500], "size": [800, 16]}}, {"name": "Number", "type": "Slider", "settings": {"sizing": "Fit Node"%s}, "place": {"from": "top_left", "distance": [100, 100], "size": [900, 128]}}]}'
	check(elements.apply(ui, source % ["", ""]), elements.error)
	await process_frame
	var bar: HSlider = ui.get_node("Root/SeekBar")
	var number: Control = ui.get_node("Root/Number")
	check(ui.seek_grab_height == 96.0 and bar.grab == 96.0 and number.grab_height == 48.0 and Inside.slider(number).grab == 48.0, "Usual heights")
	check(Elements.type_of(bar) == "SeekBar", "Still the seek bar")
	check(not File.write(elements.export_elements(ui)).contains("grab_height"), "Older works stay as they are")
	check(elements.apply(ui, source % [', "grab_height": 120', ', "grab_height": 70']), elements.error)
	await process_frame
	check(bar.grab == 120.0 and Inside.slider(number).grab == 70.0, "Own heights")
	var written := File.write(elements.export_elements(ui))
	check(written.contains('"grab_height": 120') and written.contains('"grab_height": 70'), "Written: " + written)
	# The seek bar is moved while the story plays, so only the place is asked here.
	bar.editable = true
	check(bar._has_point(Vector2(400, 60)) and not bar._has_point(Vector2(400, 70)), "The place of the seek bar")
	check(elements.apply(ui, source % ["", ""]) and ui.seek_grab_height == 96.0 and number.grab_height == 48.0, "Usual again")
	ui.free()

func run() -> void:
	root.size = Vector2i(1152, 648)
	var below := Below.new()
	below.test = self
	root.add_child(below)
	await check_slider()
	await check_kit()
	print("Grab height: ", "PASS" if failures == 0 else "FAIL")
	quit(0 if failures == 0 else 1)
