@tool
extends "res://tests/editor_block_review.gd"

# Run only in an isolated editor project. No manual advance() calls: the actual
# editor clock must drive Segment and the standalone Block Timeline.
func start_from_button(button: Button, guard: Node) -> void:
	button.pressed.emit()
	if guard.dialog.visible:
		guard.dialog.hide()
		guard._save_and_play()

func _run() -> void:
	get_tree().create_timer(90.0).timeout.connect(func():
		push_error("Core Segment editor check timed out")
		get_tree().quit(1))
	await settle(40)
	EditorInterface.open_scene_from_path("res://Examples/BookDemo.tscn")
	await settle(25)
	print("Segment editor: scene opened")
	var book = EditorInterface.get_edited_scene_root()
	var segment = book.get_node("Bell/Segment1")
	var blocks: Array = segment.get_blocks()
	for block in blocks:
		var entry = load("res://Runtime/Godot/Block/BlockEntry.gd").new()
		entry.kind = "main_text"
		entry.display_name = "Main Text"
		entry.layer = 20
		entry.text = str(block.name)
		entry.fade_enabled = true
		entry.fade_duration = 0.25
		block.objects.assign([entry])
		block.bg_image = null
		block.bg_duration = 0.0
		block.ui_controls.clear()
		block.rebuild_preview()
	print("Segment editor: waiting for authoring changes")
	await settle(8)
	EditorInterface.edit_node(segment)
	await settle(10)
	var panel = find_panel(EditorInterface.get_base_control(), "res://addons/novelica_block/SegmentPlayback.gd")
	var guard = find_panel(EditorInterface.get_base_control().get_tree().root, "res://addons/novelica_block/PlaybackGuard.gd")
	check(panel != null and panel.segment == segment and guard != null, "Segment panel and Save guard must bind")
	if panel == null or guard == null:
		get_tree().quit(1)
		return
	var starts: Array = []
	segment.block_started.connect(func(_index: int, id: String): starts.append(id))
	print("Segment editor: Play Segment")
	start_from_button(panel._play, guard)
	check(segment.playing and segment.is_processing() and segment.can_process(), "Play Segment enables the Core clock through its ancestors")
	check(not book.playing and not segment.get_parent().playing, "Segment playback owns only the selected scope")
	await get_tree().create_timer(0.8).timeout
	print("Segment editor: first sequence finished")
	check(segment.completed and not segment.playing and is_equal_approx(segment.elapsed, 0.5), "Real editor frames complete the two-Block sequence without overshoot")
	check(starts == [blocks[0].block_id, blocks[1].block_id], "Blocks start in authored order")
	check(blocks[1].visible and not blocks[0].visible and not blocks[1].is_processing(), "Completion retains final display with no competing Block clock")
	var body = blocks[1].get_object(0).get_node("VP/DrawRoot").get_child(0).text_root
	check(is_equal_approx(body.modulate.a, 1.0), "Completed Main Text reaches its rendered alpha")
	print("Segment editor: Play Segment")
	start_from_button(panel._play, guard)
	panel._stop.pressed.emit()
	var frozen: float = segment.elapsed
	await get_tree().create_timer(0.2).timeout
	check(not segment.playing and segment.elapsed == frozen, "Stop freezes the actual clock")
	panel._reset.pressed.emit()
	check(segment.current_index == 0 and segment.elapsed == 0.0 and blocks[0].visible, "Reset restores first Block preview")
	panel._list.item_selected.emit(1)
	await settle(8)
	var timeline = find_panel(EditorInterface.get_base_control())
	check(timeline.block == blocks[1], "Selecting a Block opens its Timeline")
	print("Segment editor: Play Block Timeline")
	start_from_button(timeline.get_child(0).get_child(0), guard)
	await get_tree().create_timer(0.3).timeout
	check(blocks[1].playing and blocks[1].elapsed > 0.1 and not segment.playing, "Block Timeline still plays independently with real frames")
	timeline._reset()
	segment.move_child(blocks[1], 0)
	print("Segment editor: waiting for authoring changes")
	await settle(8)
	EditorInterface.edit_node(segment)
	await settle(8)
	starts.clear()
	print("Segment editor: Play Segment")
	start_from_button(panel._play, guard)
	await get_tree().create_timer(0.8).timeout
	check(segment.completed and starts == [blocks[1].block_id, blocks[0].block_id], "Reorder changes the Core sequence without changing Block identity")
	check(EditorInterface.save_scene() == OK, "Segment state remains saveable")
	var saved := FileAccess.get_file_as_string(book.scene_file_path)
	check(not saved.contains('name="Objects"') and not saved.contains("Core/Segment"), "Core runtime state and generated displays must not serialize")
	print("Segment editor: Play Segment")
	start_from_button(panel._play, guard)
	blocks[1].objects[0].text = "Edited while playing"
	await settle(5)
	check(not segment.playing, "Authoring changes still cancel Segment playback")
	panel._reset.pressed.emit()
	print("Segment editor: assertions complete")
	if DisplayServer.get_name() != "headless":
		await settle(5)
		EditorInterface.get_base_control().get_viewport().get_texture().get_image().save_png("/tmp/novelica-core-segment-editor.png")
	print("Core Segment editor checks: %s (%d failures)" % ["PASS" if failures == 0 else "FAIL", failures])
	get_tree().quit(0 if failures == 0 else 1)
