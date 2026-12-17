@tool
extends "res://tests/editor_section_review.gd"

# Isolated copy only: this test saves modified authoring data.
func start_from_button(button: Button, guard: Node) -> void:
	button.pressed.emit()
	if guard.dialog.visible:
		guard.dialog.hide()
		guard._save_and_play()

func _run() -> void:
	get_tree().create_timer(90.0).timeout.connect(func():
		push_error("Core Book editor check timed out")
		get_tree().quit(1))
	await settle(40)
	EditorInterface.open_scene_from_path("res://Examples/BookDemo.tscn")
	await settle(25)
	print("Book editor: scene opened")
	var book = EditorInterface.get_edited_scene_root()
	var sections: Array = book.get_sections()
	var expected := [sections[1].section_id, sections[2].section_id, sections[0].section_id]
	var names := sections.map(func(section): return str(section.name))
	for section in sections:
		for segment in section.get_segments():
			for block in segment.get_blocks():
				var entry = load("res://Runtime/Godot/Block/BlockEntry.gd").new()
				entry.kind = "main_text"
				entry.display_name = "Main Text"
				entry.layer = 20
				entry.text = str(section.name) + "/" + str(segment.name) + "/" + str(block.name)
				entry.fade_enabled = true
				entry.fade_duration = 0.15
				block.objects.assign([entry])
				block.bg_image = null
				block.bg_duration = 0.0
				block.ui_controls.clear()
				block.rebuild_preview()
	await settle(8)
	EditorInterface.edit_node(book)
	await settle(10)
	var panels: Array = []
	_find_panels(EditorInterface.get_base_control(), panels)
	var panel: Control
	var section_panel: Control
	for item in panels:
		if item.book_mode: panel = item
		elif item.section_mode: section_panel = item
	var guard = find_panel(EditorInterface.get_base_control().get_tree().root, "res://addons/novelica_block/PlaybackGuard.gd")
	check(panel != null and panel.segment == book and section_panel != null and guard != null, "Book panel and Save guard bind")
	if panel == null or guard == null or section_panel == null:
		get_tree().quit(1)
		return
	var picker = find_property_editor(EditorInterface.get_inspector(), "first_section_id")
	check(picker != null and picker.choose.item_count == 4, "First Section dropdown remains editable")
	var actions = find_panel(EditorInterface.get_inspector(), "res://addons/novelica_block/SectionActions.gd")
	var undo: UndoRedo = actions.history.get_history_undo_redo(actions.history.get_object_history_id(book))
	actions.selected = 0
	actions._duplicate()
	await settle(5)
	check(book.get_sections().size() == 4 and book.validate().is_empty(), "Duplicate Section regenerates valid descendant IDs")
	undo.undo()
	await settle(5)
	check(book.get_sections().size() == 3, "Undo restores authored Sections")
	var starts: Array = []
	book.section_started.connect(func(_index: int, id: String): starts.append(id))
	print("Book editor: automatic route")
	start_from_button(panel._play, guard)
	check(book.playing and book.is_processing() and book.can_process(), "Book owns an active editor clock")
	await get_tree().create_timer(2.4).timeout
	check(book.completed and not book.playing and is_equal_approx(book.elapsed, 1.8), "Actual frames complete all Sections without adding overshoot")
	check(starts == expected, "Core follows First/Next IDs independently of tree order")
	check(sections[0].visible and not sections[1].visible and not sections[2].visible, "Final Section display is retained")
	start_from_button(panel._play, guard)
	panel._stop.pressed.emit()
	var frozen: float = book.elapsed
	await get_tree().create_timer(0.2).timeout
	check(not book.playing and book.elapsed == frozen, "Stop freezes the Book clock")
	panel._reset.pressed.emit()
	check(book.current_index == 1 and book.elapsed == 0.0, "Reset previews First Section")
	print("Book editor: manual route")
	book.auto_advance = false
	start_from_button(panel._play, guard)
	await get_tree().create_timer(0.9).timeout
	check(book.playing and book.current_index == 1 and is_equal_approx(book.elapsed, 0.6), "Manual mode waits at the completed Section")
	book.next_trigger = true
	await get_tree().create_timer(0.9).timeout
	check(book.current_index == 2 and book.get_current_section().completed, "Next follows the configured route")
	book.next_trigger = true
	await get_tree().create_timer(0.9).timeout
	check(book.current_index == 0 and book.playing, "Last Section waits for final Next")
	book.next_trigger = true
	await settle(3)
	check(book.completed, "Final Next finishes Book")
	print("Book editor: slider and scope switching")
	book.auto_advance = true
	start_from_button(panel._play, guard)
	var ui = book.get_ui_layer()
	ui.seek_bar.drag_started.emit()
	frozen = book.elapsed
	await get_tree().create_timer(0.2).timeout
	check(book.elapsed == frozen and ui.is_seeking(), "Slider drag pauses Book progression")
	ui.seek_bar.set_value_no_signal(1.0)
	ui.seek_bar.drag_ended.emit(true)
	await settle(2)
	check(book.playing and book.get_current_section() == sections[1] and sections[1].current_index == 1, "Slider release seeks to selected Segment")
	await get_tree().create_timer(2.0).timeout
	check(book.completed and is_equal_approx(book.elapsed, 1.5), "Seek resumes actual frames and follows remaining route")
	panel._list.item_selected.emit(2)
	await settle(8)
	check(section_panel.segment == sections[2], "Book selection opens the Section panel")
	start_from_button(section_panel._play, guard)
	check(not book.playing and sections[2].playing, "Standalone Section claims playback")
	await get_tree().create_timer(0.9).timeout
	check(sections[2].completed, "Standalone Section clock remains active")
	print("Book editor: reorder and save")
	book.move_child(sections[2], 0)
	await settle(8)
	EditorInterface.edit_node(book)
	await settle(8)
	starts.clear()
	start_from_button(panel._play, guard)
	await get_tree().create_timer(2.4).timeout
	check(book.completed and starts == expected, "Reordering Sections preserves routing")
	check(sections.map(func(section): return str(section.name)) == names, "Section names remain unchanged")
	check(EditorInterface.save_scene() == OK, "Book and routes remain saveable")
	var saved := FileAccess.get_file_as_string(book.scene_file_path)
	check(not saved.contains('name="Objects"') and not saved.contains("Core/Book"), "Core state and generated Nodes must not serialize")
	panel._reset.pressed.emit()
	if DisplayServer.get_name() != "headless":
		await settle(5)
		EditorInterface.get_base_control().get_viewport().get_texture().get_image().save_png("/tmp/novelica-core-book-editor.png")
	print("Core Book editor checks: %s (%d failures)" % ["PASS" if failures == 0 else "FAIL", failures])
	get_tree().quit(0 if failures == 0 else 1)
