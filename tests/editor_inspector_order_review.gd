@tool
extends "res://tests/editor_block_review.gd"
# Run only as a temporary editor plugin in an isolated project copy.

func visual_order(list: Control) -> PackedInt32Array:
	var result := PackedInt32Array()
	for card in list._list.get_children():
		result.append(card.index)
	return result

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
	block.objects[0].layer = 0
	block.objects[1].layer = 0
	await settle()
	var original: Array = block.objects.duplicate()
	var initial := PackedInt32Array(range(original.size()))
	var moved_up := initial.duplicate()
	moved_up[0] = 1
	moved_up[1] = 0
	var moved_down := moved_up.duplicate()
	moved_down[1] = 2
	moved_down[2] = 0
	var layers: Array = original.map(func(entry: Resource): return entry.layer)
	list.cards[1].expand()
	panel.select_entry(1)
	await settle()
	check(EditorInterface.save_scene() == OK, "Save isolated scene before preview")
	block.play()
	block.set_process(false)
	block.advance(0.35)
	var rendered: Array = block.get_node("Objects").get_children()
	var same_card: Control = list.cards[1]
	list.cards[1]._move_up.pressed.emit()
	await settle()
	check(visual_order(list) == moved_up, "Move Up must reorder the visible Inspector cards")
	check(list.cards[1] == same_card and same_card._body.visible, "Reordering must retain the card and folding state")
	check(list.cards[1]._move_up.disabled and list.cards.back()._move_down.disabled, "Boundary arrows must be disabled")
	check(block.objects == original and layers == block.objects.map(func(entry: Resource): return entry.layer), "UI reordering must not change object array or Layers")
	check(block.get_node("Objects").get_children() == rendered, "UI reordering must not recreate objects or change same-layer drawing")
	check(block.playing and is_equal_approx(block.elapsed, 0.35), "UI reordering must not reset playback")
	check(panel.selected == 1 and panel.canvas.selected == 1, "Timeline selection must still address the same object")
	var undo: UndoRedo = panel.history.get_history_undo_redo(panel.history.get_object_history_id(block))
	undo.undo()
	await settle()
	check(visual_order(list) == initial, "Undo must restore Inspector order")
	undo.redo()
	await settle()
	check(visual_order(list) == moved_up, "Redo must restore Inspector order")
	list.cards[0]._move_down.pressed.emit()
	await settle()
	check(visual_order(list) == moved_down, "Move Down must operate on the visual position")
	var before_remove: PackedInt32Array = block.get_inspector_order()
	var after_remove := PackedInt32Array()
	for index in before_remove:
		if index != 2:
			after_remove.append(index - 1 if index > 2 else index)
	list._remove(2)
	await settle()
	check(visual_order(list) == after_remove and list._list.get_child(0).entry == original[1], "Removal must preserve the relative visual order of survivors")
	undo.undo()
	await settle()
	check(block.objects == original and visual_order(list) == before_remove, "Undo removal must restore the original visual slot")
	panel.select_entry(1)
	panel._remove_selected()
	await settle()
	undo.undo()
	await settle()
	check(visual_order(list) == before_remove, "Timeline removal Undo must also restore Inspector order")
	var after_add := before_remove.duplicate()
	after_add.append(original.size())
	list._add()
	await settle()
	check(visual_order(list) == after_add, "New objects must appear last in the Inspector")
	undo.undo()
	await settle()
	check(visual_order(list) == before_remove, "Undo adding must retain the existing UI order")
	# A packed scene roundtrip must retain presentation order without changing array order.
	var packed := PackedScene.new()
	check(packed.pack(block) == OK, "Block scene must pack")
	var path := "res://tests/inspector_order_roundtrip.tscn"
	check(ResourceSaver.save(packed, path) == OK, "Block scene must save")
	var loaded = ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_IGNORE).instantiate()
	check(loaded.get_inspector_order() == before_remove, "Inspector order must survive scene reload")
	check(loaded.objects[0].display_name == original[0].display_name, "Saved object array must keep its original order")
	loaded.free()
	DirAccess.remove_absolute(path)
	var normalized := PackedInt32Array([2])
	for index in original.size():
		if index != 2:
			normalized.append(index)
	block.inspector_order = PackedInt32Array([99, -1, 2, 2])
	check(visual_order(list) == normalized, "Stale or duplicate UI indices must normalize safely")
	print("Inspector order editor checks: ", "PASS" if failures == 0 else "FAIL (%d)" % failures)
	get_tree().quit(0 if failures == 0 else 1)
