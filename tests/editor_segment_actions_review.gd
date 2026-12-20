@tool
extends "res://tests/editor_block_review.gd"

const Paths = preload("res://Runtime/Godot/Text/Paths.gd")
const Text = preload("res://Runtime/Godot/Text/BookText.gd")
const Block = preload("res://Runtime/Godot/Block/Block.gd")
const ACTIONS_PATH = "res://addons/novelica_block/SegmentActions.gd"

func select_segment(target: Node) -> Node:
	EditorInterface.edit_node(target)
	await settle(8)
	return find_panel(EditorInterface.get_inspector(), ACTIONS_PATH)

func paste(actions: Node) -> void:
	actions._confirm_paste()
	actions.dialog.confirmed.emit()
	actions.dialog.hide()
	await settle()

func _run() -> void:
	await settle(40)
	EditorInterface.open_scene_from_path("res://Examples/BookDemo.tscn")
	await settle(25)
	Paths.set_root("/tmp/novelica-segment-review-"+Crypto.new().generate_random_bytes(6).hex_encode())
	var book = EditorInterface.get_edited_scene_root()
	var section = book.get_node("Bell")
	var source = section.get_segments()[0]
	var original = source.get_blocks()[0]
	original.wait = 0.6
	original.inspector_order = PackedInt32Array([2, 1, 0])
	source.clip_contents = true
	var actions = await select_segment(source)
	check(actions != null, "Segment Inspector offers actions")
	if actions == null:
		get_tree().quit(1)
		return
	var undo: UndoRedo = actions.history.get_history_undo_redo(actions.history.get_object_history_id(source))
	check(actions.get_child(0).primary.text == "Add New Segment" and actions._paste.disabled, "Initial buttons")
	var add_group = actions.get_child(1)
	check(add_group.text == "Add Group" and not add_group.disabled, "Segment offers Add Group")
	add_group.pressed.emit()
	await settle()
	var group = section.get_node("Group1")
	check(group.get_index() == source.get_index() + 1 and group.owner == book, "Group follows selected Segment")
	check(group.get_node("RouteA").condition == "choice" and group.get_node("RouteB").condition == "", "Default Routes")
	check(group.get_node("RouteA/Segment1/Block1").owner == book and group.has_node("RouteB/Segment1/Block1"), "New Blocks belong to scene")
	undo.undo()
	await settle()
	check(group.get_parent() == null, "Undo Add Group")
	undo.redo()
	await settle()
	check(group.get_parent() == section and group.name == "Group1", "Redo Add Group")
	undo.undo()
	await settle()
	actions.get_child(2).pressed.emit()
	check(not actions._paste.disabled, "Copy enables Paste")
	var add = actions.get_child(0)
	add.primary.pressed.emit()
	await settle()
	var layout = section.get_segments()[1]
	check(layout.get_blocks().size() == source.get_blocks().size(), "Objects Only keeps all Blocks")
	for i in layout.get_blocks().size():
		var block = layout.get_blocks()[i]
		check(block.wait == 0.0 and block.ui_controls.is_empty() and block.bg_duration == 0.0, "Every Block resets timing")
		check(block.bg_image == source.get_blocks()[i].bg_image, "Segment keeps backgrounds")
		for entry in block.objects:
			check(entry.animation_duration() == 0.0 and entry.offset == 0.0, "Every object starts immediately without effects")
	var codec := Text.new()
	var files := codec.export_files(book)
	var imported = codec.import_files(files)
	check(imported != null, "Objects Only round trip: " + codec.error)
	if imported != null:
		var copy = imported.get_node("Bell").get_segments()[1].get_blocks()[0]
		check(copy.wait == 0.0 and copy.ui_controls.is_empty() and copy.bg_duration == 0.0, "TXT retains reset timing")
		check(copy.get_inspector_order() == original.get_inspector_order(), "TXT retains Inspector order")
		for item in copy.objects:
			check(item.offset == 0.0 and item.animation_duration() == 0.0, "No effects restored after reload")
		imported.free()
	undo.undo()
	await settle()
	check(section.get_segments().size() == 2 and original.wait == 0.6, "Undo Objects Only leaves source unchanged")
	add.options.get_popup().id_pressed.emit(1)
	await settle()
	var added = section.get_segments()[1]
	var first = added.get_blocks()[0]
	check(section.get_segments().size() == 3 and added.segment_id != source.segment_id and added.clip_contents, "Insert independent Segment after source")
	check(added.get_blocks().size() == 2 and first.block_id != original.block_id and first.wait == 0.6, "All Blocks copied with new IDs")
	check(first.objects[0] != original.objects[0] and first.ui_controls[0] != original.ui_controls[0] and first.inspector_order == original.inspector_order, "Entries, commands and order copied")
	check(first.owner == book and not first.has_node("Bg") and not first.has_node("Objects"), "Inactive copy contains only authored nodes")
	added.preview_block(0)
	check(first.get_node("Bg").owner == null and first.get_node("Objects").owner == null, "Generated nodes have no owner")
	undo.undo()
	await settle()
	check(section.get_segments().size() == 2, "Undo insertion")
	undo.redo()
	await settle()
	check(section.get_segments()[1] == added and first.configuration_changed.is_connected(added._block_edited), "Redo restores node and edit tracking")
	for i in section.get_segments().size():
		check(str(section.get_segments()[i].name) == "Segment%d" % (i+1), "Sequential names")
	original.wait = 2.0
	var target = book.get_node("Sprint/Segment1")
	var extra := Block.new()
	target.add_child(extra)
	extra.owner = book
	var id: String = target.segment_id
	var existing = target.get_blocks()[0]
	var block_id: String = existing.block_id
	actions = await select_segment(target)
	actions._confirm_paste()
	check(actions.dialog.visible and extra.get_parent() == target, "Confirm before removing Blocks")
	actions.dialog.canceled.emit()
	actions.dialog.hide()
	check(target.get_blocks().size() == 3 and not target.clip_contents, "Cancel keeps settings")
	await paste(actions)
	check(target.get_blocks().size() == 2 and target.clip_contents and existing.wait == 0.6, "Paste uses copy-time values across Sections")
	check(target.segment_id == id and existing.block_id == block_id and existing.objects[0] != first.objects[0], "Keep target identity and isolate settings")
	undo.undo()
	await settle()
	check(extra.get_parent() == target and extra.owner == book and not target.clip_contents, "Undo restores removed Block and settings")
	undo.redo()
	await settle()
	check(target.get_blocks().size() == 2 and target.clip_contents, "Redo paste")
	var short_target = book.get_node("Sprint/Segment2")
	var detached = short_target.get_blocks()[1]
	short_target.remove_child(detached)
	detached.queue_free()
	actions = await select_segment(short_target)
	await paste(actions)
	var appended = short_target.get_blocks()[1]
	check(appended.owner == book and appended.block_id != source.get_blocks()[1].block_id, "Paste creates missing Blocks with fresh IDs")
	undo.undo()
	await settle()
	check(short_target.get_blocks().size() == 1, "Undo drops added Block")
	undo.redo()
	await settle()
	check(short_target.get_blocks()[1] == appended and book.validate().is_empty(), "Redo preserves IDs")
	check(EditorInterface.save_scene() == OK and book.text_sync_error.is_empty(), "Save edited Book and TXT")
	await settle(10)
	var scene = ResourceLoader.load(book.scene_file_path,"PackedScene",ResourceLoader.CACHE_MODE_IGNORE).instantiate()
	check(scene.get_node("Bell/Segment2/Block1").get_child_count() == 0, "Generated previews are absent from saved scene")
	check(scene.get_node("Sprint/Segment2/Block2").block_id == appended.block_id, "Saved scene retains pasted Blocks")
	scene.free()
	var io := Text.new()
	var restored = io.load_book(Paths.directory_for(book))
	check(restored != null and restored.validate().is_empty(), "TXT reload: " + io.error)
	if restored != null:
		check(restored.get_node("Sprint").get_segments()[0].get_blocks()[0].wait == 0.6, "TXT retains pasted contents")
		restored.free()
	check(book.play(), "Saved Book starts")
	book.set_process(false)
	book.advance(100.0)
	check(book.completed, "Saved Book plays through copied Segments")
	print("Segment actions checks: %s (%d failures)" % ["PASS" if failures == 0 else "FAIL", failures])
	get_tree().quit(0 if failures == 0 else 1)
