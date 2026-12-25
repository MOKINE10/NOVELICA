@tool
extends "res://tests/editor_block_review.gd"
# Run only as a temporary plugin in an isolated project copy.
const Text = preload("res://Runtime/Godot/Text/BookText.gd")
const Sections = preload("res://addons/novelica_block/SectionActions.gd")
const CHIME := "res://Resources/Assets/Audio/Chime.wav"

func _run() -> void:
	await settle(40)
	EditorInterface.open_scene_from_path("res://Examples/BookDemo.tscn")
	await settle(15)
	var book = EditorInterface.get_edited_scene_root()
	var segment = book.get_sections()[1].get_segments()[0]
	EditorInterface.edit_node(segment)
	await settle(10)
	var panel = find_panel(EditorInterface.get_base_control(), "res://addons/novelica_block/SegmentPlayback.gd")
	var controls = find_panel(EditorInterface.get_inspector(), "res://addons/novelica_block/AudioControls.gd")
	check(controls != null and panel.segment == segment, "Inspect Segment audio")
	controls._add(9)
	await settle()
	controls._file(0, "")
	await settle()
	var dialog: FileDialog = controls.get_child(-1)
	check(dialog.current_dir.trim_suffix("/") == "res://Resources/Assets/Audio", "Audio chooser")
	dialog.file_selected.emit(CHIME)
	dialog.hide()
	await settle()
	controls._edit(segment.get_blocks()[0].block_id, 0, "block_id")
	controls._edit(true, 0, "wait_for_completion")
	await settle()
	var timeline = panel.timeline
	check(timeline.plan.blocks[0].hold == 1.0, "Audio wait in timeline")
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	click.position = Vector2(108, 65) * timeline._scale
	timeline._gui_input(click)
	var drag := InputEventMouseMotion.new()
	drag.position = click.position + Vector2(46,0) * timeline._scale
	timeline._gui_input(drag)
	click.pressed = false
	timeline._gui_input(click)
	await settle()
	check(segment.audio_controls[0].offset == 0.5, "Drag changes offset")
	var undo: UndoRedo = controls.history.get_history_undo_redo(controls.history.get_object_history_id(segment))
	undo.undo()
	check(segment.audio_controls[0].offset == 0, "Undo audio")
	undo.redo()
	var clone := Sections.clone_segment(segment)
	check(clone.audio_controls[0].block_id == clone.get_blocks()[0].block_id and clone.get_blocks()[0].block_id != segment.get_blocks()[0].block_id, "Remap duplicate")
	clone.free()
	var actions = find_panel(EditorInterface.get_inspector(), "res://addons/novelica_block/SegmentActions.gd")
	actions._copy()
	actions.segment = book.get_sections()[1].get_segments()[1]
	actions._pending = actions.clipboard
	actions._paste_confirmed()
	check(actions.segment.audio_controls[0].block_id == actions.segment.get_blocks()[0].block_id, "Remap paste")
	undo.undo()
	actions.segment = segment
	await settle()
	check(EditorInterface.save_scene() == OK and book.text_sync_error.is_empty(), "Save scene and TXT")
	await settle(10)
	var saved = ResourceLoader.load(book.scene_file_path, "PackedScene", ResourceLoader.CACHE_MODE_IGNORE).instantiate()
	var io := Text.new()
	var loaded = io.load_book(book.text_data_directory)
	for copy in [saved, loaded]:
		check(copy != null and copy.get_sections()[1].get_segments()[0].audio_controls == segment.audio_controls, "Reload operations " + io.error)
		if copy != null: copy.free()
	controls._add(0)
	await settle()
	controls._edit("res://Resources/Assets/Audio/Riano.ogg", 1, "asset")
	controls._edit(2.5, 1, "loop_start")
	controls._edit(8.125, 1, "loop_end")
	await settle()
	var labels: Array = controls.find_children("*", "Label", true, false).filter(func(label): return label.text in ["Loop Start", "Loop End"] and label.is_visible_in_tree()).map(func(label): return label.text)
	check(segment.audio_controls[1].loop and segment.audio_controls[1].loop_end == 8.125 and labels == ["Loop Start", "Loop End"], "Edit the loop range")
	var ranged := io.import_files(io.export_files(book))
	check(ranged != null and ranged.get_sections()[1].get_segments()[0].audio_controls[1] == segment.audio_controls[1], "Keep the loop range in Book.json " + io.error)
	if ranged != null: ranged.free()
	controls._edit(CHIME, 1, "asset")
	check(segment.audio_controls[1].loop_start == 0.0 and segment.audio_controls[1].loop_end == 0.0, "Another file starts with its whole length")
	for step in 5: undo.undo()
	await settle()
	check(segment.audio_controls.size() == 1, "Undo the loop range")
	var capture := AudioEffectCapture.new()
	capture.buffer_length = 5.0
	AudioServer.add_bus_effect(0, capture)
	panel._play_segment()
	check(segment.playing, "Play Segment from panel")
	# The SE starts at 0.5 s. Wait on playback time because headless frames run faster than 60 fps.
	while segment.playing and segment.elapsed < 0.7:
		await get_tree().process_frame
	check(segment.playing and segment.audio_session != null and segment.audio_session.players.has("SE 0"), "Play SE in editor")
	AudioServer.remove_bus_effect(0, AudioServer.get_bus_effect_count(0) - 1)
	if DisplayServer.get_name() != "headless":
		var peak := 0.0
		for frame in capture.get_buffer(capture.get_frames_available()): peak = maxf(peak, frame.length())
		check(peak > 0.001, "Mixer receives SE")
		print("Audio editor peak ", peak)
		EditorInterface.get_base_control().get_viewport().get_texture().get_image().save_png(ProjectSettings.globalize_path("res://audio-review.png"))
	panel._stop_segment()
	check(segment.audio_session == null, "Stop editor audio")
	print("Audio editor ", "PASS" if failures == 0 else "FAIL")
	get_tree().quit(0 if failures == 0 else 1)
