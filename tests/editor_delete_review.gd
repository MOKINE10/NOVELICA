@tool
extends "res://tests/editor_block_review.gd"

const Paths = preload("res://Runtime/Godot/Text/Paths.gd")
const Text = preload("res://Runtime/Godot/Text/BookText.gd")
const DELETE_PATH = "res://addons/novelica_block/DeleteButton.gd"

func button_for(target: Node) -> Node:
	EditorInterface.edit_node(target)
	await settle(8)
	return find_panel(EditorInterface.get_inspector(), DELETE_PATH)

func confirm(button: Node) -> void:
	button.pressed.emit()
	button.dialog.get_ok_button().pressed.emit()
	await settle(10)

func check_focus(target: Node) -> void:
	check(EditorInterface.get_inspector().get_edited_object() == target, "Inspector follows " + str(target.name))
	check(EditorInterface.get_selection().get_selected_nodes() == [target], "Tree follows " + str(target.name))

func _run() -> void:
	await settle(40)
	EditorInterface.open_scene_from_path("res://Examples/BookDemo.tscn")
	await settle(25)
	Paths.set_root("/tmp/novelica-delete-test-"+Crypto.new().generate_random_bytes(6).hex_encode())
	var book = EditorInterface.get_edited_scene_root()
	var section = book.get_node("Bell")
	var segment = section.get_segments()[0]
	var next_segment = section.get_segments()[1]
	var first = segment.get_blocks()[0]
	var second = segment.get_blocks()[1]
	var first_id: String = first.block_id
	var segment_id: String = segment.segment_id
	var button = await button_for(first)
	check(button != null and not button.disabled, "Block Delete is enabled")
	if button == null:
		get_tree().quit(1)
		return
	var history: EditorUndoRedoManager = button._history
	var undo := history.get_history_undo_redo(history.get_object_history_id(book))
	var version := undo.get_version()
	button.pressed.emit()
	await settle()
	check(button.dialog.visible and button.dialog.dialog_text.contains("Bell/Segment1/Block1"), "Confirm exact Block")
	button.dialog.get_cancel_button().pressed.emit()
	await settle()
	check(not button.dialog.visible and segment.get_blocks() == [first, second] and undo.get_version() == version, "Cancel preserves Block and history")
	await confirm(button)
	check(segment.get_blocks() == [second] and second.name == "Block1", "Delete and renumber Blocks")
	check_focus(second)
	undo.undo()
	await settle(10)
	check_focus(first)
	check(segment.get_blocks() == [first,second] and first.block_id == first_id and first.owner == book, "Undo restores original Block")
	undo.redo()
	await settle(10)
	check_focus(second)
	button = await button_for(second)
	await confirm(button)
	check(segment.get_blocks().is_empty(), "Delete last Block")
	check_focus(segment)
	undo.undo()
	await settle(10)
	undo.undo()
	await settle(10)
	button = await button_for(segment)
	button.pressed.emit()
	await settle()
	check(button.dialog.visible and button.dialog.dialog_text.contains("Bell/Segment1") and button.dialog.dialog_text.contains("2 Blocks"), "Confirm Segment and child count")
	button.dialog.get_cancel_button().pressed.emit()
	await settle()
	check(section.get_segments().size() == 2 and segment.get_blocks().size() == 2, "Cancel preserves Segment")
	await confirm(button)
	check(section.get_segments() == [next_segment] and next_segment.name == "Segment1", "Delete and renumber Segments")
	check_focus(next_segment)
	undo.undo()
	await settle(10)
	check_focus(segment)
	check(segment.segment_id == segment_id and segment.get_blocks() == [first,second] and first.owner == book and second.owner == book, "Undo restores Segment, contents and ownership")
	check(first.get_node("Bg").owner == null and first.configuration_changed.is_connected(segment._block_edited), "Undo restores edit notifications without serializing previews")
	undo.redo()
	await settle(10)
	check_focus(next_segment)
	var other = book.get_node("Sprint/Segment2")
	var last = other.get_blocks().back()
	var remaining = other.get_blocks().front()
	button = await button_for(last)
	await confirm(button)
	check_focus(remaining)
	check(EditorInterface.save_scene() == OK and book.text_sync_error.is_empty(), "Save after both deletions")
	await settle(8)
	var io := Text.new()
	var restored = io.load_book(Paths.directory_for(book))
	check(restored != null, "Reload TXT: " + io.error)
	if restored != null:
		check(restored.get_node("Bell").get_segments().size() == 1 and restored.get_node("Sprint").get_segments()[1].get_blocks().size() == 1, "Deleted items absent from TXT")
		restored.free()
	check(book.play(), "Book starts after deletion")
	book.set_process(false)
	book.advance(100.0)
	check(book.completed, "Playback finishes")
	for path in ["res://tests/fixtures/Segment.tscn", "res://Examples/BlockDemo.tscn"]:
		EditorInterface.open_scene_from_path(path)
		await settle(20)
		button = await button_for(EditorInterface.get_edited_scene_root())
		check(button != null and button.disabled, "Scene root cannot be deleted")
	print("Delete checks: %s (%d failures)" % ["PASS" if failures == 0 else "FAIL", failures])
	get_tree().quit(0 if failures == 0 else 1)
