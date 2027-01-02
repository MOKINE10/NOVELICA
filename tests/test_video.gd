extends SceneTree
const Inside = preload("res://tests/helpers/Inside.gd")

const Block = preload("res://Runtime/Godot/Block/Block.gd")
const Entry = preload("res://Runtime/Godot/Block/BlockEntry.gd")
const Segment = preload("res://Runtime/Godot/Book/Segment.gd")
const Text = preload("res://Runtime/Godot/Text/BookText.gd")
const Scenario = preload("res://Runtime/Godot/Text/Scenario.gd")
const OGV := "res://Assets/Video/Motion.ogv"
const VideoFile = preload("res://Runtime/Godot/Display/VideoFile.gd")
const MP4 := "res://Assets/Video/MotionAudio.mp4"
var failures := 0

func check(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		push_error(message)

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var path := MP4 if "--mp4" in OS.get_cmdline_user_args() else OGV
	if "--webm" in OS.get_cmdline_user_args(): path = "res://Assets/Video/Motion.webm"
	var clip := load(path) as VideoStream
	if clip == null:
		push_error("Video loader unavailable for " + path)
		quit(1)
		return
	var entry := Entry.new()
	entry.kind = "video"
	entry.display_name = "Movie"
	entry.offset = 0.3
	entry.layer = 40
	entry.video_mute = true
	check(entry.animation_duration() == 0.0, "Empty video has no duration")
	entry.video = clip
	entry.fade_enabled = true
	entry.fade_duration = 1.0
	check(is_equal_approx(entry.animation_duration(), 2.0), "File duration includes concurrent short effects")
	entry.fade_duration = 3.0
	check(entry.animation_duration() == 3 and entry.video_duration == 2, "Longer effect outlasts video")
	entry.fade_duration = 1.0
	var segment := Segment.new()
	segment.size = Vector2(960,540)
	var block := Block.new()
	block.objects.assign([entry])
	block.wait = 0.4
	var next := Block.new()
	next.wait = 1.0
	segment.add_child(block)
	segment.add_child(next)
	root.add_child(segment)
	segment.set_process(false)
	await process_frame
	check(is_equal_approx(segment.audio_timeline().blocks[1].at, 2.7), "Audio sync includes video, offset and Wait")
	check(segment.play(), "Segment starts")
	var obj := block.get_object(0)
	var display: VideoStreamPlayer = Inside.content(obj)
	check((not display.is_playing() or display.paused) and not obj.visible, "Wait until Start Offset")
	check(display.size == segment.size and obj.get_node("Output").size == segment.size, "Full Block layer")
	segment.size = Vector2(800,450)
	check(display.size == segment.size, "Follow Block resize")
	segment.advance(0.8)
	check(display.is_playing() and not display.paused and display.volume == 0, "Play muted clip")
	check(is_equal_approx(display.stream_position, 0.5) and is_equal_approx(obj.get_node("Output").modulate.a, 0.5), "Overshoot and shared Fade")
	segment.stop()
	check(display.paused, "Stop freezes video")
	segment.play()
	segment.advance(2.4)
	display = Inside.content(block.get_object(0))
	check(display.paused and display.stream_position > (1.90 if path.ends_with(".webm") else 1.95) and block.visible, "Wait retains final frame")
	segment.advance(0.3)
	check(next.playing and not is_instance_valid(display), "Next Block releases decoder")
	segment.free()
	var sample = load("res://Examples/BookDemo.tscn").instantiate()
	var demo = sample.get_node("Bell/Segment1/Block1")
	demo.objects.append(entry)
	var io := Text.new()
	check(not io.export_files(sample)["Direction/Blocks.json"].contains("video_fit"), "Omit legacy defaults")
	for mode in ["Contain", "Cover"]:
		entry.video_fit = mode
		entry.video_bars = "Color"
		entry.video_bars_color = Color.RED
		var preview := Block.new()
		preview.size = Vector2(400,400)
		preview.objects.assign([entry])
		root.add_child(preview)
		preview.play()
		preview.advance(0.4)
		await process_frame
		var player: VideoStreamPlayer = Inside.content(preview.get_object(0))
		var frame := player.get_parent() as Control
		check(player.size.x > player.size.y and (player.position + player.size * 0.5).is_equal_approx(frame.size * 0.5), "Centered " + mode)
		if mode == "Contain":
			check(player.size.x == 400 and frame.get_child(0).color == Color.RED, "Colored bars")
		else:
			check(player.size.y == 400 and frame.get_child_count() == 1, "Cropped")
		preview.size = Vector2(600,600)
		check(is_equal_approx(player.size.x if mode == "Contain" else player.size.y, 600), "Resize " + mode)
		preview.free()
	entry.video_fit = "Contain"
	var files := io.export_files(sample)
	check(io.error.is_empty() and files["Bell.txt"].contains("[Type]Video") and files["Bell.txt"].contains("[Mute]true"), "Video TXT " + io.error)
	check(not files["Direction/Blocks.json"].contains("video_duration"), "Do not serialize derived duration")
	var copy = io.import_files(files)
	check(copy != null, "Read Book with video " + io.error)
	if copy != null:
		var restored = copy.get_sections()[1].get_segments()[0].get_blocks()[0].objects.back()
		check(restored.video == clip and restored.video_mute and restored.layer == 40, "Restore video and options")
		check(restored.video_fit == "Contain" and restored.video_bars == "Color" and restored.video_bars_color == Color.RED, "Restore fit")
		copy.free()
	sample.free()
	var parser := Scenario.new()
	var token := "Motion" if path == OGV else path.get_file()
	var parsed := parser.parse("[Segment]\n[Block]\n[O Movie] [Type]Video [Video]%s\n" % token, "Video.txt")
	check(parsed.size() == 1 and parsed[0].get_blocks()[0].objects[0].video == clip, "Short path " + parser.error)
	for node in parsed: node.free()
	# An exported game plays a copy, because the decoder cannot read its pack.
	var folder := "user://test_video_cache_%d" % OS.get_process_id()
	var unpacked := VideoFile.unpack(MP4, folder)
	check(FileAccess.get_md5(unpacked) == FileAccess.get_md5(MP4) and VideoFile.unpack(MP4, folder) == unpacked, "Same bytes, once")
	var stale := unpacked.get_base_dir().path_join(unpacked.get_file().get_slice("-", 0) + "-1-old.mp4")
	DirAccess.rename_absolute(unpacked, stale)
	check(VideoFile.unpack(MP4, folder) == unpacked and not FileAccess.file_exists(stale), "Another version takes its place")
	check(VideoFile.playable(clip) == clip, "A project folder needs no copy")
	for name in DirAccess.get_files_at(folder): DirAccess.remove_absolute(folder.path_join(name))
	DirAccess.remove_absolute(folder)
	print("Video ", "PASS" if failures == 0 else "FAIL")
	quit(0 if failures == 0 else 1)
