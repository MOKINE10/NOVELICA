@tool
extends "res://tests/editor_controller_review.gd"
# Mouse and keyboard input in a real, non-headless editor.

func press(view: Viewport, point: Vector2) -> void:
	var move := InputEventMouseMotion.new()
	move.position = point
	move.global_position = point
	view.push_input(move, true)
	for down in [true,false]:
		var event := InputEventMouseButton.new()
		event.position = point
		event.global_position = point
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		event.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
		view.push_input(event, true)
	await settle(2)

func _run() -> void:
	if DisplayServer.get_name() == "headless":
		print("Controller mouse SKIP (requires a window)")
		get_tree().quit()
		return
	await settle(30)
	await open_demo("BookDemo")
	await baseline()
	await play_book()
	await settle(10)
	var view := get_tree().root
	var canvas := EditorInterface.get_editor_viewport_2d()
	# Button release checks the window's hover state. Synthetic motion alone
	# does not enter a macOS window when the pointer is outside.
	if view.gui_get_hovered_control() == null: view.notify_mouse_entered()
	var focus := view.gui_get_focus_owner()
	await press(view, pad.pause.get_global_rect().get_center())
	check(book.paused and view.gui_get_focus_owner() == focus, "Mouse pauses without taking focus")
	var title: Control = pad.get_child(0).get_child(0).get_child(0)
	var origin: Vector2 = title.get_global_rect().get_center()
	var before: Vector2 = pad.position
	var delta := Vector2(32, 34)
	for down in [true, false]:
		var event := InputEventMouseButton.new()
		event.position = origin if down else origin + delta
		event.global_position = event.position
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		event.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
		view.push_input(event, true)
		if down:
			var drag := InputEventMouseMotion.new()
			drag.button_mask = MOUSE_BUTTON_MASK_LEFT
			drag.position = origin + delta
			drag.global_position = drag.position
			drag.relative = delta
			view.push_input(drag, true)
		await settle(2)
	var moved: Vector2 = pad.position
	check(moved.is_equal_approx(before + delta), "Drag the title: %s to %s" % [before, moved])
	await press(view, title.get_parent().get_child(2).get_global_rect().get_center())
	check(book.playing and not pad.visible, "Close by mouse")
	panel._controller_button.pressed.emit()
	await settle(5)
	check(pad.position == moved, "Reopen at the last position")
	if DisplayServer.get_name() != "headless":
		var shot := view.get_texture().get_image()
		shot.resize(1050, roundi(1050.0 * shot.get_height() / shot.get_width()))
		shot.save_png("res://.godot/controller.png")
	EditorInterface.get_selection().clear()
	await settle(10)
	var point: Vector2 = canvas.get_parent().get_global_transform_with_canvas() * (canvas.get_global_canvas_transform() * Vector2(970, 250))
	print("Mouse point ", point, " pad ", pad.get_global_rect(), " canvas ", canvas.get_parent().get_global_rect())
	await press(view, point)
	check(not EditorInterface.get_selection().get_selected_nodes().is_empty(), "2D selection " + str(point))
	var key := InputEventKey.new()
	key.keycode = KEY_ESCAPE
	key.pressed = true
	view.push_input(key, true)
	await settle(10)
	check(EditorInterface.get_selection().get_selected_nodes().is_empty() and pad.visible and book.playing, "Escape still belongs to 2D")
	await press(view, pad.pause.get_global_rect().get_center())
	print("Resume ", pad.pause.get_global_rect(), " hovered ", view.gui_get_hovered_control(), " pause ", book.paused)
	check(not book.paused, "Resume with mouse")
	await press(view, title.get_parent().get_child(1).get_global_rect().get_center())
	check(not book.playing and not pad.visible, "Stop with mouse")
	await compare_files("Mouse and keyboard")
	await local_playback(view)
	print("Controller mouse PASS" if failures == 0 else "Controller mouse FAIL")
	get_tree().quit(failures)

func local_playback(view: Viewport) -> void:
	var plugin = find_panel(get_tree().root, "res://addons/novelica_block/plugin.gd")
	var section = book.get_node("Bell")
	var segments = section.get_segments()
	book.set_process(true)
	for item in segments: item.get_blocks()[0].wait = 10.0
	await settle()
	await baseline()
	for scope in [section, segments[0]]:
		EditorInterface.edit_node(scope)
		await settle(10)
		var local = plugin.section_panel if scope == section else plugin.segment_panel
		Inside.play_segment(local)
		await settle(8)
		check(pad.current() == segments[0] and not pad.next.disabled and pad.speed.disabled, "Local controls")
		await press(view, pad.pause.get_global_rect().get_center())
		var at = segments[0].elapsed
		await settle(6)
		check(at > 0.0 and segments[0].elapsed == at and pad.pause.text == "Resume", "Mouse pauses " + scope.name)
		await compare_files("Mouse pause " + scope.name)
		await press(view, pad.pause.get_global_rect().get_center())
		await settle()
		check(segments[0].elapsed > at, "Mouse resumes " + scope.name)
		await press(view, pad.next.get_global_rect().get_center())
		await settle(6)
		check(pad.current() == segments[1] and pad.next.disabled, "Mouse next")
		await press(view, pad.pause.get_global_rect().get_center())
		var shot := view.get_texture().get_image()
		shot.resize(1050, roundi(1050.0 * shot.get_height() / shot.get_width()))
		shot.save_png("res://.godot/" + str(scope.name) + ".png")
		if scope != section: check(local.timeline.segment == segments[1], "Timeline tracks current Segment")
		await press(view, pad.restart.get_global_rect().get_center())
		check(pad.current() == segments[1] and pad.pause.text == "Pause", "Mouse restart")
		await press(view, pad.previous.get_global_rect().get_center())
		check(pad.current() == segments[0], "Mouse previous")
		await press(view, pad.seek.get_global_rect().get_center())
		await settle()
		check(pad.current() == segments[1], "Mouse seek " + scope.name)
		await press(view, pad.get_child(0).get_child(0).get_child(1).get_global_rect().get_center())
		check(not segments[1].playing and not pad.visible, "Mouse stops local playback")
		await compare_files("Mouse stop " + scope.name)
