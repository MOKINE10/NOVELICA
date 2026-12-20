@tool
extends "res://tests/editor_block_review.gd"
# Run only as a temporary plugin on a project copy.
const CLIP := "res://Resources/Assets/Video/Motion.ogv"
const MP4 := "res://Resources/Assets/Video/MotionAudio.mp4"

func capture(block: Control, index: int, suffix: String) -> String:
	if DisplayServer.get_name() == "headless": return ""
	var frame: Image = block.get_object(index).get_node("VP").get_texture().get_image()
	frame.resize(480, 270)
	frame.save_png(ProjectSettings.globalize_path("res://.godot/" + suffix + ".png"))
	check(frame.get_pixel(60, 90).a > 0.9, "Full-size opaque video frame " + suffix)
	return frame.get_data().hex_encode().sha256_text()

func _run() -> void:
	await settle(45)
	EditorInterface.open_scene_from_path("res://Examples/BookDemo.tscn")
	await settle(15)
	var book = EditorInterface.get_edited_scene_root()
	var block = book.get_node("Bell/Segment1/Block1")
	EditorInterface.edit_node(block)
	await settle(10)
	var objects = find_panel(EditorInterface.get_inspector(), "res://addons/novelica_block/InspectorObjects.gd")
	var timeline = find_panel(EditorInterface.get_base_control())
	var index: int = block.objects.size()
	objects._kind.select(objects.KINDS.find("video"))
	objects._add()
	await settle()
	var card = objects.cards[index]
	var picker = card.editors.video
	var clip := MP4 if "--mp4" in OS.get_cmdline_user_args() else CLIP
	check(picker.dialog.filters[0].contains("*." + clip.get_extension()), "Video file dialog includes clip type")
	check(picker._can_drop_data(Vector2.ZERO, {"type":"files", "files":[clip]}), "Video file drop")
	check(picker._select_path(clip), "Choose video")
	EditorInterface.get_inspector().ensure_control_visible(card.editors.video_mute)
	await settle(8)
	var entry = block.objects[index]
	check(entry.video != null and entry.video_duration == 2.0, "Duration from clip")
	check(card.editors.video_duration.is_read_only(), "Read-only duration")
	check(timeline.canvas.entry_span(index) == 2.0, "Timeline duration")
	var undo = objects.history.get_history_undo_redo(objects.history.get_object_history_id(block))
	undo.undo()
	await settle()
	check(entry.video == null, "Undo selection")
	undo.redo()
	await settle()
	check(entry.video != null, "Redo selection")
	check(EditorInterface.save_scene() == OK and book.text_sync_error.is_empty(), "Save Book")
	await settle(10)
	var copy = ResourceLoader.load(book.scene_file_path, "PackedScene", ResourceLoader.CACHE_MODE_IGNORE).instantiate()
	check(copy.get_node("Bell/Segment1/Block1").objects[index].video_duration == 2.0, "Scene round trip")
	copy.free()
	var io = preload("res://Runtime/Godot/Text/BookText.gd").new()
	var restored = io.load_book(book.text_data_directory)
	check(restored != null, "Load video from Book " + io.error)
	if restored != null:
		var restored_entry = restored.get_sections()[1].get_segments()[0].get_blocks()[0].objects[index]
		check(restored_entry.video.resource_path == clip and restored_entry.video_duration == 2.0, "TXT video path and duration")
		restored.free()
	var initial := capture(block, index, "initial")
	var capture_audio := AudioEffectCapture.new()
	if clip == MP4:
		capture_audio.buffer_length = 3.0
		AudioServer.add_bus_effect(0, capture_audio)
	timeline._play()
	await get_tree().create_timer(0.82).timeout
	check(block.playing and block.get_object(index)._obj_child.stream_position > 0.5, "Editor advances movie")
	if clip == MP4:
		AudioServer.remove_bus_effect(0, AudioServer.get_bus_effect_count(0) - 1)
		var peak := 0.0
		for frame in capture_audio.get_buffer(capture_audio.get_frames_available()):
			peak = maxf(peak, frame.length())
		check(peak > 0.001, "AAC audio reaches the mixer")
	var middle := capture(block, index, "middle")
	if DisplayServer.get_name() != "headless":
		var screen := EditorInterface.get_base_control().get_viewport().get_texture().get_image()
		screen.resize(1450, roundi(1450.0 * screen.get_height()/screen.get_width()))
		screen.save_png(ProjectSettings.globalize_path("res://.godot/video-editor.png"))
		check(middle != initial, "Frames change during Play")
	await get_tree().create_timer(1.4).timeout
	var final := capture(block, index, "final")
	if DisplayServer.get_name() != "headless":
		check(final != initial and final != middle, "Retain final frame")
	timeline._reset()
	await settle()
	check(initial == capture(block, index, "reset"), "Reset restores poster")
	print("Video editor ", "PASS" if failures == 0 else "FAIL")
	get_tree().quit(0 if failures == 0 else 1)
