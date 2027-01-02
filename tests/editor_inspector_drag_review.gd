@tool
extends "res://tests/editor_inspector_order_review.gd"

func mouse_motion(viewport: Viewport, position: Vector2, relative: Vector2, held: bool) -> void:
	var event := InputEventMouseMotion.new()
	event.position = position
	event.global_position = position
	event.relative = relative
	event.button_mask = MOUSE_BUTTON_MASK_LEFT if held else 0
	viewport.push_input(event, true)

func mouse_button(viewport: Viewport, position: Vector2, pressed: bool) -> void:
	var event := InputEventMouseButton.new()
	event.position = position
	event.global_position = position
	event.button_index = MOUSE_BUTTON_LEFT
	event.button_mask = MOUSE_BUTTON_MASK_LEFT if pressed else 0
	event.pressed = pressed
	viewport.push_input(event, true)

func _run() -> void:
	await settle(40)
	EditorInterface.open_scene_from_path("res://Examples/BlockDemo.tscn")
	await settle(20)
	var block = EditorInterface.get_edited_scene_root()
	EditorInterface.edit_node(block)
	await settle(10)
	var list = find_panel(EditorInterface.get_inspector(), "res://addons/novelica_block/InspectorObjects.gd")
	var panel = find_panel(EditorInterface.get_base_control())
	block.inspector_order = PackedInt32Array()
	for card in list.cards:
		Inside.header(card).button_pressed = false
	await settle()
	EditorInterface.get_inspector().ensure_control_visible(Inside.header(list.cards[0]))
	await settle()
	var viewport: Viewport = list.get_viewport()
	var initial: PackedInt32Array = block.get_inspector_order()
	var source: Control = Inside.header(list.cards[0])
	var target: Control = Inside.header(list.cards[-1])
	var start := source.get_global_rect().get_center()
	check(EditorInterface.save_scene() == OK, "Save isolated scene before preview")
	block.play()
	block.set_process(false)
	block.advance(0.25)
	var rendered: Array = block.get_node("Objects").get_children()
	mouse_motion(viewport, start, Vector2.ZERO, false)
	mouse_button(viewport, start, true)
	mouse_motion(viewport, start + Vector2(0, 24), Vector2(0, 24), true)
	await settle()
	check(viewport.gui_is_dragging(), "Dragging the header must start native drag and drop")
	# The expanded demo may have more cards than fit in the visible Inspector.
	EditorInterface.get_inspector().ensure_control_visible(target)
	EditorInterface.get_inspector().scroll_vertical += roundi(target.size.y * 2.0)
	await settle()
	var finish := Vector2(target.get_global_rect().get_center().x, target.get_global_rect().end.y - 2)
	mouse_motion(viewport, finish, finish - start, true)
	await settle()
	check(list._drop_marker.visible, "Valid drop must show an insertion line")
	if DisplayServer.get_name() != "headless":
		viewport.get_texture().get_image().save_png("/tmp/novelica-inspector-drag.png")
	else:
		# The headless display reports the OS cursor at (0, 0) even for push_input.
		# Deliver the simulated position through the same header drop callback.
		var drop_point := target.get_global_transform().affine_inverse() * finish
		var payload: Variant = viewport.gui_get_drag_data()
		check(list.cards[-1]._can_drop_from(drop_point, payload, target), "Last header accepts the drag")
		list.cards[-1]._drop_from(drop_point, payload, target)
		viewport.gui_cancel_drag()
	mouse_button(viewport, finish, false)
	await settle()
	var expected := initial.duplicate()
	expected.remove_at(0)
	expected.append(0)
	check(visual_order(list) == expected, "Dropping a header at the bottom must move the card there")
	check(not viewport.gui_is_dragging() and not list._drop_marker.visible, "Dropping must clear drag feedback")
	check(not list.cards[0]._body.visible, "Dragging must not toggle the card fold state")
	check(block.playing and is_equal_approx(block.elapsed, 0.25) and block.get_node("Objects").get_children() == rendered, "Drag reordering must not reset playback or draw order")
	var undo: UndoRedo = panel.history.get_history_undo_redo(panel.history.get_object_history_id(block))
	undo.undo()
	await settle()
	check(visual_order(list) == initial, "A single Undo must reverse the drag")
	undo.redo()
	await settle()
	check(visual_order(list) == expected, "Redo must restore the drag")
	# Return from the bottom to the top and reject foreign or stale drag data.
	var data: Dictionary = list.begin_card_drag(0)
	var top: Vector2 = list.cards[1].get_global_rect().position + Vector2(8, 1)
	var local: Vector2 = list.get_global_transform().affine_inverse() * top
	check(list._can_drop_data(local, data), "Dragging upward must accept the first insertion slot")
	list._drop_data(local, data)
	await settle()
	check(visual_order(list) == initial, "Dropping at the top must restore initial visual order")
	var foreign := data.duplicate()
	foreign.list_id = -1
	check(not list._can_drop_data(local, foreign), "A different Block Inspector must not accept the drag")
	var stale := data.duplicate()
	stale.card_id = -1
	check(not list._can_drop_data(local, stale), "Stale source cards must be rejected")
	# Native drag cancellation must leave order and fold state unchanged.
	EditorInterface.get_inspector().ensure_control_visible(source)
	await settle()
	start = Inside.header(list.cards[0]).get_global_rect().get_center()
	mouse_motion(viewport, start, Vector2.ZERO, false)
	mouse_button(viewport, start, true)
	mouse_motion(viewport, start + Vector2(0, 24), Vector2(0, 24), true)
	await settle()
	var escape := InputEventKey.new()
	escape.keycode = KEY_ESCAPE
	escape.pressed = true
	viewport.push_input(escape, true)
	await settle()
	mouse_button(viewport, start, false)
	check(not viewport.gui_is_dragging() and visual_order(list) == initial and not list._drop_marker.visible, "Escape must cancel the drag without changing order")
	# Expanded properties can exceed the viewport; edge hovering must scroll the Inspector.
	list.cards[0].expand()
	await settle()
	var inspector := EditorInterface.get_inspector()
	inspector.ensure_control_visible(Inside.header(list.cards[0]))
	await settle()
	start = Inside.header(list.cards[0]).get_global_rect().get_center()
	mouse_motion(viewport, start, Vector2.ZERO, false)
	mouse_button(viewport, start, true)
	mouse_motion(viewport, start + Vector2(0, 24), Vector2(0, 24), true)
	await settle()
	var scroll_before := inspector.scroll_vertical
	var edge := Vector2(start.x, inspector.get_global_rect().end.y - 8)
	mouse_motion(viewport, edge, edge - start, true)
	await settle(30)
	check(inspector.scroll_vertical > scroll_before, "Dragging near the bottom must auto-scroll long Inspectors")
	viewport.push_input(escape, true)
	mouse_button(viewport, edge, false)
	await settle()
	check(visual_order(list) == initial and not list._drop_marker.visible, "Canceling after auto-scroll must preserve order")
	print("Inspector drag editor checks: ", "PASS" if failures == 0 else "FAIL (%d)" % failures)
	get_tree().quit(0 if failures == 0 else 1)
