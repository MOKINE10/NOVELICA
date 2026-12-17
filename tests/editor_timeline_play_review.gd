@tool
extends "res://tests/editor_block_review.gd"

# Real editor frames, rather than manual Block.advance(), exercise the clock.
func _run() -> void:
	await settle(40)
	EditorInterface.open_scene_from_path("res://Examples/BookDemo.tscn")
	await settle(25)
	var book = EditorInterface.get_edited_scene_root()
	var block = book.get_node("Bell/Segment1/Block1")
	EditorInterface.edit_node(block)
	await settle(10)
	var panel = find_panel(EditorInterface.get_base_control())
	check(panel != null and panel.block == block, "Selected Block must bind the Timeline")
	var guard = find_panel(EditorInterface.get_base_control().get_tree().root, "res://addons/novelica_block/PlaybackGuard.gd")
	if panel == null or guard == null:
		check(false, "Timeline and playback guard must exist")
		get_tree().quit(1)
		return
	var starts: Array = []
	block.object_started.connect(func(index: int, at: float): starts.append([index, at]))
	var play_button: Button = panel.get_child(0).get_child(0)
	check(play_button.text == "Play", "Use the Timeline Play button")
	play_button.pressed.emit()
	if guard.dialog.visible:
		guard.dialog.hide()
		guard._save_and_play()
	var at_start: float = block.elapsed
	print("Timeline start: playing=%s processing=%s can_process=%s" % [block.playing, block.is_processing(), block.can_process()])
	await get_tree().create_timer(0.5).timeout
	check(block.playing, "Block remains playing after real editor frames")
	check(block.is_processing() and block.can_process(), "Block clock must be enabled through all ancestors")
	check(block.elapsed > at_start + 0.1, "Timeline Play must advance without manual calls to advance()")
	check(not starts.is_empty(), "Timeline Play starts objects")
	check(not book.playing and not block.get_parent().playing, "Timeline plays only the selected Block")
	print("Timeline after frames: elapsed=%s playing=%s processing=%s can_process=%s" % [block.elapsed, block.playing, block.is_processing(), block.can_process()])
	play_button.pressed.emit()
	check(block.elapsed == 0.0, "Pressing Play again must restart the clock")
	await get_tree().create_timer(0.3).timeout
	check(block.playing and block.elapsed > 0.1, "Repeated Play must continue on real editor frames")
	panel.get_child(0).get_child(1).pressed.emit()
	check(not block.playing and block.elapsed == 0.0, "Timeline Reset returns to preview")
	play_button.pressed.emit()
	await get_tree().create_timer(0.3).timeout
	check(block.playing and block.elapsed > 0.1, "Play after Reset must enable the clock again")
	block.objects[0].offset += 0.1
	await settle(5)
	check(not block.playing, "Actual authoring edits must still stop playback")
	print("Timeline real-frame checks: %s (%d failures)" % ["PASS" if failures == 0 else "FAIL", failures])
	get_tree().quit(0 if failures == 0 else 1)
