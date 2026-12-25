@tool
extends "res://tests/editor_block_review.gd"
# Run only as a temporary plugin in an isolated project copy.
const Segments = preload("res://addons/novelica_block/SegmentActions.gd")
const Sections = preload("res://addons/novelica_block/SectionActions.gd")
const KEYS := ["chapter", "seek_label", "seek_preview", "seek_image"]

func fields() -> Array:
	return EditorInterface.get_inspector().find_children("*", "EditorProperty", true, false).filter(
		func(node): return str(node.get_edited_property()) in KEYS and node.is_inside_tree()).map(func(node): return str(node.get_edited_property()))

func values(segment: Node) -> Array:
	return KEYS.map(func(key): return segment.get(key))

func _run() -> void:
	await settle(40)
	EditorInterface.open_scene_from_path("res://Examples/BookDemo.tscn")
	await settle(20)
	var book = EditorInterface.get_edited_scene_root()
	var segment = book.get_node("Bell/Segment1")
	EditorInterface.edit_node(segment)
	await settle(12)
	check(fields() == ["chapter", "seek_label", "seek_preview"], "Settings of a Segment %s" % [fields()])
	segment.seek_preview = "Image"
	await settle(12)
	check(fields() == KEYS, "The image appears with Image %s" % [fields()])
	segment.chapter = "はじまり"
	segment.seek_label = "Opening"
	segment.seek_image = load("res://Resources/Assets/Bg/genkan.png")
	var copy = Sections.clone_segment(segment)
	check(values(copy) == values(segment), "Duplicate")
	copy.free()
	var panel = find_panel(EditorInterface.get_inspector(), "res://addons/novelica_block/SegmentActions.gd")
	panel._copy()
	var target = book.get_sections()[0].get_segments()[-1]
	check(target != segment, "Another Segment")
	EditorInterface.edit_node(target)
	await settle(12)
	panel = find_panel(EditorInterface.get_inspector(), "res://addons/novelica_block/SegmentActions.gd")
	var history: EditorUndoRedoManager = panel.history
	panel._confirm_paste()
	panel.dialog.hide()
	panel._paste_confirmed()
	await settle(12)
	check(values(target) == values(segment), "Paste %s" % [values(target)])
	var undo: UndoRedo = history.get_history_undo_redo(history.get_object_history_id(target))
	undo.undo()
	await settle(12)
	check(values(target) == ["", "", "Auto", null], "Undo %s" % [values(target)])
	if DisplayServer.get_name() != "headless":
		EditorInterface.edit_node(segment)
		await settle(30)
		EditorInterface.get_base_control().get_viewport().get_texture().get_image().save_png("res://seek_editor.png")
	check(EditorInterface.save_scene() == OK and book.text_sync_error.is_empty(), "Save " + book.text_sync_error)
	await settle(10)
	var stored: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://Books/BookDemo/Book.json"))
	var records := {}
	for section in stored.sections: records.merge(section.segments)
	check(records[segment.segment_id].chapter == "はじまり" and not records[target.segment_id].has("chapter"), "Stored in Book.json")
	check(not book.get_node("UILayer").has_node("Root/SeekPreview") and not FileAccess.get_file_as_string("res://Books/BookDemo/UI.tscn").contains("seek_preview"), "The UI file is unchanged")
	print("Seek preview editor ", "PASS" if failures == 0 else "FAIL")
	get_tree().quit(0 if failures == 0 else 1)
