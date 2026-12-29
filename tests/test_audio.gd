extends SceneTree

const Book = preload("res://Runtime/Godot/Book/Book.gd")
const Section = preload("res://Runtime/Godot/Book/Section.gd")
const Segment = preload("res://Runtime/Godot/Book/Segment.gd")
const Block = preload("res://Runtime/Godot/Block/Block.gd")
const Text = preload("res://Runtime/Godot/Text/BookText.gd")
const Session = preload("res://Runtime/Godot/Audio/AudioSession.gd")
const TONE := "res://Assets/Audio/Chime.wav"
const TAP := "res://Assets/Audio/Tap.wav"
var failures := 0

func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)

func _initialize() -> void:
	call_deferred("run")

func check_copy(copy: Node, original: Node) -> void:
	check(copy.audio_controls[0].block_id == copy.get_blocks()[1].block_id and copy.get_blocks()[1].block_id != original.get_blocks()[1].block_id, "The copied cue follows its own Block")
	check(original.audio_controls[0].block_id == original.get_blocks()[1].block_id, "Original cue stays")

func run() -> void:
	var sample = load("res://Examples/BookDemo.tscn").instantiate()
	var target = sample.get_sections()[1].get_segments()[0]
	target.audio_controls = [{"track":"SE","action":"Play","asset":TAP,"block_id":target.get_blocks()[1].block_id,"channel":42,"wait_for_completion":true}]
	var io := Text.new()
	var files := io.export_files(sample)
	check(io.error.is_empty(), "Export audio " + io.error)
	var restored = io.import_files(files)
	check(restored != null, "Import audio " + io.error)
	if restored:
		var saved = restored.get_sections()[1].get_segments()[0]
		check(saved.audio_controls == target.audio_controls, "Retain operations in Book.json")
		check(saved.audio_timeline().events[0].key == "SE 42", "Resolve channel from JSON")
		restored.free()
	var path: String = str(target.get_parent().name) + ".txt"
	var txt: String = files[path]
	var start := txt.find("[Segment " + target.segment_id)
	var end := txt.find("[Segment ", start + 1)
	if end < 0: end = txt.length()
	files[path] = txt.insert(end, "\n" + txt.substr(start, end - start) + "\n")
	restored = io.import_files(files)
	check(restored != null, "Copied Segment in TXT " + io.error)
	if restored:
		check_copy(restored.get_sections()[1].get_segments()[1], target)
		restored.free()
	var copy = target.duplicate()
	copy.segment_id = target.segment_id
	for i in target.get_blocks().size(): copy.get_blocks()[i].block_id = target.get_blocks()[i].block_id
	target.get_parent().add_child(copy)
	var ids = preload("res://Runtime/Godot/Book/UniqueIds.gd")
	ids.separate(sample)
	check_copy(copy, target)
	var repeat = target.get_blocks()[1].duplicate()
	repeat.block_id = target.get_blocks()[1].block_id
	target.add_child(repeat)
	ids.separate(sample)
	check(target.audio_controls[0].block_id == target.get_blocks()[1].block_id, "Copying only the Block keeps the cue")
	sample.free()
	check(Session.source("res://Resources/../Tap.wav") == null, "Restrict audio folder")
	# The buses of the kinds stay once they are made.
	preload("res://Runtime/Godot/Audio/Mixer.gd").bus("SE")
	var buses := AudioServer.bus_count
	var book := Book.new()
	book.autoplay = false
	var section := Section.new()
	var other := Section.new()
	book.add_child(section)
	book.add_child(other)
	book.first_section_id = section.section_id
	section.next_section_id = other.section_id
	var first := Segment.new()
	var second := Segment.new()
	var last := Segment.new()
	section.add_child(first)
	section.add_child(second)
	other.add_child(last)
	for seg in [first, second, last]:
		var block := Block.new()
		block.wait = 0.2
		seg.add_child(block)
	for asset in [TONE, "res://Assets/Audio/Riano.ogg", "res://Assets/Audio/AfterSchool.mp3"]:
		var session := Session.new(root)
		session.start(preload("res://Core/Audio/AudioPlan.gd").build([{"id":"a","hold_start":0.0,"wait":5.0}],
			[{"track":"BGM","action":"Play","asset":asset,"loop_start":0.25,"loop_end":0.75}], Session.lengths([{"asset":asset}])))
		var stream: AudioStream = session.players.BGM.node.stream
		if stream is AudioStreamWAV: check(stream.loop_begin == roundi(0.25 * stream.mix_rate) and stream.loop_end == roundi(0.75 * stream.mix_rate), "WAV loop range")
		else: check(stream.loop and stream.loop_offset == 0.25 and is_equal_approx(stream.beat_count * 60.0 / stream.bpm, 0.75), "Loop range of " + asset)
		session.close()
	var sound := {"track":"BGM","action":"Play","asset":TONE,"fade_duration":1.0}
	first.audio_controls = [sound, {"track":"SE","action":"Play","asset":TAP,"pan":0.5,"wait_for_completion":true,"block_id":first.get_child(0).block_id}]
	second.audio_controls = [sound, {"track":"Voice","action":"Play","asset":TONE,"channel":1}]
	root.add_child(book)
	book.set_process(false)
	await process_frame
	check(book.play(), "Start " + book.last_error)
	if book.audio_session == null:
		book.free()
		quit(1)
		return
	var player: AudioStreamPlayer = book.audio_session.players.BGM.node
	check(player.playing and AudioServer.bus_count == buses + 1, "Start actual streams and pan")
	book.advance(0.4)
	check(first.playing and is_equal_approx(first.elapsed,0.4), "Automatic wait with authored Wait")
	book.advance(0.1)
	check(second.playing and book.audio_session.players.BGM.node == player and is_equal_approx(player.volume_linear,0.5), "No music restart at Segment boundary")
	check(AudioServer.bus_count == buses, "Remove pan bus")
	book.advance(0.2)
	check(last.playing and not book.audio_session.players.has("Voice 1"), "Unwaited Voice stops at Segment end")
	var heard: float = book.audio_session.clock.tracks.BGM.position
	check(book.seek_segment(0), "Seek in next Section")
	check(is_equal_approx(book.audio_session.clock.tracks.BGM.position, heard) and book.audio_session.players.BGM.node == player and player.playing, "The same music plays on")
	book.play()
	check(book.seek_segment(1), "Seek to second Segment")
	check(is_equal_approx(book.audio_session.clock.tracks.BGM.position, 0.0) and book.audio_session.players.has("Voice 1"), "Keep music, start target voice")
	check(book.seek_segment(0) and not book.audio_session.players.has("Voice 1"), "Reverse seek releases old voice")
	var resumed: AudioStreamPlayer = book.audio_session.players.BGM.node
	book.advance(0.7)
	check(last.playing and book.audio_session.players.BGM.node == resumed, "Continue through Section boundary")
	book.advance(0.3)
	check(book.completed and book.audio_session == null and not resumed.playing, "Stop on completion")
	check(book.seek_segment(0) and is_equal_approx(book.audio_session.clock.tracks.BGM.position, 0.65), "Without playing music, recall the Section entry")
	book.stop()
	check(second.play() and is_equal_approx(second.audio_session.clock.tracks.BGM.position,0.45), "Segment preview reconstructs head")
	second.stop()
	check(first.play(), "Standalone playback")
	root.remove_child(book)
	check(first.audio_session == null and AudioServer.bus_count == buses, "Leaving the tree releases players and bus")
	root.add_child(book)
	await process_frame
	first.audio_controls = [{"track":"SE","action":"Play","asset":"res://Resources/absent.wav"}]
	check(not book.play(), "Missing clip rejects playback")
	book.free()
	# Let the audio mixer retire stopped stream playbacks before exiting.
	await create_timer(1.0).timeout
	print("Audio playback ", "PASS" if failures == 0 else "FAIL")
	quit(0 if failures == 0 else 1)
