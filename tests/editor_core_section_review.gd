@tool
extends "res://tests/editor_section_review.gd"

# Run only in an isolated project; use actual editor frames, not advance().
func start_from_button(button: Button, guard: Node) -> void:
	button.pressed.emit()
	if guard.dialog.visible:
		guard.dialog.hide()
		guard._save_and_play()

func _run() -> void:
	get_tree().create_timer(90.0).timeout.connect(func():
		push_error("Core Section editor check timed out")
		get_tree().quit(1))
	await settle(40)
	EditorInterface.open_scene_from_path("res://Examples/BookDemo.tscn")
	await settle(25)
	print("Section editor: scene opened")
	var book = EditorInterface.get_edited_scene_root()
	var section = book.get_node("Bell")
	var segments: Array = section.get_segments()
	var original_section_name: String = section.name
	for segment in segments:
		for block in segment.get_blocks():
			var entry = load("res://Runtime/Godot/Block/BlockEntry.gd").new()
			entry.kind = "main_text"
			entry.display_name = "Main Text"
			entry.layer = 20
			entry.text = str(segment.name) + "/" + str(block.name)
			entry.fade_enabled = true
			entry.fade_duration = 0.15
			block.objects.assign([entry])
			block.bg_image = null
			block.bg_duration = 0.0
			block.ui_controls.clear()
			block.rebuild_preview()
	await settle(8)
	EditorInterface.edit_node(section)
	await settle(10)
	var panels: Array = []
	_find_panels(EditorInterface.get_base_control(), panels)
	var panel: Control
	var segment_panel: Control
	for item in panels:
		if item.section_mode: panel = item
		elif not item.book_mode: segment_panel = item
	var guard = find_panel(EditorInterface.get_base_control().get_tree().root, "res://addons/novelica_block/PlaybackGuard.gd")
	check(panel != null and panel.segment == section and guard != null, "Section panel and Save guard must bind")
	if panel == null or guard == null:
		get_tree().quit(1)
		return
	var starts: Array = []
	section.segment_started.connect(func(_index: int, id: String): starts.append(id))
	print("Section editor: automatic playback")
	start_from_button(panel._play, guard)
	check(section.playing and section.is_processing() and section.can_process() and not book.playing, "Section owns the active editor clock")
	await get_tree().create_timer(1.0).timeout
	check(section.completed and not section.playing and is_equal_approx(section.elapsed, 0.6), "Actual frames traverse all Segments and discard overshoot")
	check(starts == [segments[0].segment_id, segments[1].segment_id], "Core starts Segments in authored order")
	check(segments[1].visible and not segments[0].visible, "Completion retains the final Segment display")
	start_from_button(panel._play, guard)
	panel._stop.pressed.emit()
	var frozen: float = section.elapsed
	await get_tree().create_timer(0.2).timeout
	check(not section.playing and section.elapsed == frozen, "Stop freezes actual time")
	panel._reset.pressed.emit()
	check(section.current_index == 0 and section.elapsed == 0.0, "Reset restores the first Segment")
	print("Section editor: manual progression")
	section.auto_advance = false
	start_from_button(panel._play, guard)
	await get_tree().create_timer(0.7).timeout
	check(section.playing and section.current_index == 0 and is_equal_approx(section.elapsed, 0.3), "Manual mode waits without adding wall-clock time")
	section.next_trigger = true
	await get_tree().create_timer(0.7).timeout
	check(section.current_index == 1 and section.playing and segments[1].completed, "Next trigger advances one Segment then waits")
	section.next_trigger = true
	await settle(4)
	check(section.completed, "Explicit Next completes the Section")
	section.auto_advance = true
	start_from_button(panel._play, guard)
	check(section.seek_segment(1), "Section seek accepts a valid destination")
	await get_tree().create_timer(0.6).timeout
	check(section.completed and is_equal_approx(section.elapsed, 0.3), "Seek clock measures only playback from the destination")
	print("Section editor: lower-scope playback")
	panel._list.item_selected.emit(1)
	await settle(8)
	check(segment_panel.segment == segments[1], "Section list selection opens the Segment panel")
	start_from_button(segment_panel._play, guard)
	check(not section.playing and segments[1].playing, "Segment claims playback from its Section")
	await get_tree().create_timer(0.6).timeout
	check(segments[1].completed, "Selected Segment still advances on actual frames")
	segment_panel._list.item_selected.emit(0)
	await settle(8)
	var timeline = find_panel(EditorInterface.get_base_control())
	start_from_button(timeline.get_child(0).get_child(0), guard)
	await get_tree().create_timer(0.3).timeout
	check(timeline.block.playing and timeline.block.elapsed > 0.1 and not section.playing and not segments[1].playing, "Block Timeline retains its independent editor clock")
	timeline._reset()
	print("Section editor: reorder and save")
	section.move_child(segments[1], 0)
	await settle(8)
	EditorInterface.edit_node(section)
	await settle(8)
	starts.clear()
	start_from_button(panel._play, guard)
	await get_tree().create_timer(1.0).timeout
	check(section.completed and starts == [segments[1].segment_id, segments[0].segment_id], "Reorder changes sequence while retaining stable IDs")
	check(str(section.name) == original_section_name, "Free Section name must not be renumbered")
	check(EditorInterface.save_scene() == OK, "Section and nested authoring data remain saveable")
	var saved := FileAccess.get_file_as_string(book.scene_file_path)
	check(not saved.contains('name="Objects"') and not saved.contains("Core/Section"), "Runtime Core state and generated nodes must not serialize")
	panel._reset.pressed.emit()
	if DisplayServer.get_name() != "headless":
		await settle(5)
		EditorInterface.get_base_control().get_viewport().get_texture().get_image().save_png("/tmp/novelica-core-section-editor.png")
	print("Core Section editor checks: %s (%d failures)" % ["PASS" if failures == 0 else "FAIL", failures])
	get_tree().quit(0 if failures == 0 else 1)
