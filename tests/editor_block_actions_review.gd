@tool
extends "res://tests/editor_block_review.gd"

func check_names(segment: Control) -> void:
	var blocks: Array = segment.get_blocks()
	for i in blocks.size():
		check(str(blocks[i].name) == "Block%d" % (i + 1), "Block names must follow scene order without gaps")

func _run() -> void:
	await settle(40)
	EditorInterface.open_scene_from_path("res://tests/fixtures/Segment.tscn")
	await settle(20)
	var segment = EditorInterface.get_edited_scene_root()
	var initial_count: int = segment.get_blocks().size()
	var original = segment.get_child(0)
	EditorInterface.edit_node(original)
	await settle(10)
	var actions = find_panel(EditorInterface.get_inspector(), "res://addons/novelica_block/BlockActions.gd")
	var history: UndoRedo = actions.history.get_history_undo_redo(actions.history.get_object_history_id(original))
	var main = original.objects[0]
	main.offset = 0.7
	main.slide_enabled = true
	main.slide_from_x = -222
	main.slide_from_scale = 0.5
	main.quake_enabled = true
	main.q_gain_x = 75
	main.q_jitter = true
	main.obj_pos_x = 48
	main.obj_pos_y = 56
	main.obj_scale = 1.25
	main.obj_rotation = 15
	main.flip_h = true
	main.flip_v = true
	main.window_position = Vector2(300, 740)
	original.wait = 0.8
	original.bg_mask = original.bg_image
	original.bg_mask_channel = 1
	original.bg_softness = 0.7
	original.inspector_order = PackedInt32Array([2,0,1])
	original.ui_controls.append(preload("res://Runtime/Godot/UI/UiControl.gd").new())
	await settle()
	var add = find_panel(actions, "res://addons/novelica_block/AddNewButton.gd")
	var menu = add.options.get_popup()
	check(menu.get_item_text(0) == "Objects Only" and menu.get_item_text(1) == "Duplicate All", "Both duplication modes available")
	actions._copy()
	add.options.show_popup()
	await settle(10)
	menu.set_focused_item(1)
	var event := InputEventKey.new()
	event.keycode = KEY_ENTER
	event.pressed = true
	if menu.is_embedded():
		add.get_viewport().push_input(event, true)
	else:
		menu.id_pressed.emit(menu.get_item_id(1))
		menu.hide()
	await settle()
	check(not menu.visible, "Menu item activated")
	await settle()
	var all = segment.get_child(1)
	check(all.wait == 0.8 and all.bg_mask == original.bg_mask and all.bg_duration == original.bg_duration, "Full copy keeps Block timing")
	check(all.objects[0].slide_from_x == -222 and all.objects[0].q_jitter and all.objects[0].window_fade_enabled, "Full copy retains effects")
	check(all.ui_controls.size()==1 and all.ui_controls[0]!=original.ui_controls[0], "UI commands are independent")
	history.undo()
	await settle()
	add.primary.pressed.emit()
	await settle()
	var added = segment.get_child(1)
	check_names(segment)
	check(added.bg_duration == 0.0 and added.bg_mask == null and added.bg_mask_channel == 0 and is_equal_approx(added.bg_softness,0.05), "Objects Only clears Bg transitions")
	check(added.wait == 0.0 and added.ui_controls.is_empty(), "Objects Only clears Block timing")
	check(added.inspector_order == original.inspector_order and added.objects[0].window_position == main.window_position, "Layout and order retained")
	var defaults = preload("res://Runtime/Godot/Block/BlockEntry.gd").new()
	for i in original.objects.size():
		var item = added.objects[i]
		var source = original.objects[i]
		for key in ["obj_pos_x","obj_pos_y","obj_scale","obj_rotation","flip_h","flip_v","layer","display_name","kind","character_id","base_name","expression_name","accessory_name","text","speaker","editor_visible"]:
			check(item.get(key) == source.get(key), "Objects Only preserves " + key)
		for key in defaults.TIMING_PROPERTIES:
			check(item.get(key) == defaults.get(key), "Objects Only resets " + key)
	check(main.slide_from_x == -222 and main.q_gain_x == 75 and original.wait == 0.8 and original.bg_mask != null, "Source unaffected")
	check(segment.get_blocks().size() == initial_count + 1 and added.block_id != original.block_id, "Add creates a new identity directly after source")
	check(added.objects[0] != original.objects[0] and added.objects[0].text == original.objects[0].text and added.bg_image == original.bg_image, "Copy isolates entries and preserves settings/assets")
	history.undo()
	await settle()
	check_names(segment)
	check(segment.get_blocks().size() == initial_count, "Undo removes inserted Block")
	history.redo()
	await settle()
	check_names(segment)
	check(segment.get_child(1) == added, "Redo restores same inserted Block")
	EditorInterface.edit_node(added)
	await settle(10)
	actions = find_panel(EditorInterface.get_inspector(), "res://addons/novelica_block/BlockActions.gd")
	added.objects[0].text = "Before paste"
	var id: String = added.block_id
	actions._confirm_paste()
	check(actions.dialog.visible and added.objects[0].text == "Before paste", "Paste requires confirmation")
	actions.dialog.canceled.emit()
	actions.dialog.hide()
	check(added.objects[0].text == "Before paste", "Cancel preserves target")
	actions._confirm_paste()
	actions.dialog.confirmed.emit()
	actions.dialog.hide()
	await settle()
	check(added.wait == 0.8 and added.objects[0].slide_from_x == -222 and added.ui_controls.size() == 1, "Clipboard always retains effects")
	check(added.objects[0].text == original.objects[0].text and added.block_id == id, "Paste overwrites settings but preserves identity")
	history.undo()
	await settle()
	check(added.objects[0].text == "Before paste", "Undo restores overwritten settings")
	history.redo()
	await settle()
	check(added.objects[0].text == original.objects[0].text, "Redo restores paste")
	var ids := {}
	for item in segment.get_blocks(): ids[item] = item.block_id
	segment.move_child(added, 0)
	await settle()
	check_names(segment)
	segment.remove_child(added)
	await settle()
	check_names(segment)
	segment.add_child(added)
	added.owner = segment
	await settle()
	check_names(segment)
	added.name = "CustomName"
	await settle()
	check_names(segment)
	for item in segment.get_blocks(): check(item.block_id == ids[item], "Renumbering must preserve stable IDs")
	check(EditorInterface.save_scene() == OK, "Save the isolated demo before playback")
	await settle()
	check(segment.play(), "Duplicated Segment remains playable")
	segment.stop()
	print("Block actions checks: %s (%d failures)" % ["PASS" if failures == 0 else "FAIL", failures])
	get_tree().quit(0 if failures == 0 else 1)
