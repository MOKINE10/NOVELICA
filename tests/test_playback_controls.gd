extends SceneTree
const Inside = preload("res://tests/helpers/Inside.gd")

const Book = preload("res://Runtime/Godot/Book/Book.gd")
const Section = preload("res://Runtime/Godot/Book/Section.gd")
const Segment = preload("res://Runtime/Godot/Book/Segment.gd")
const Block = preload("res://Runtime/Godot/Block/Block.gd")
const Entry = preload("res://Runtime/Godot/Block/BlockEntry.gd")
const Buttons = preload("res://Runtime/Godot/UI/Kit/PlaybackButtons.gd")
const SpeedSlider = preload("res://Runtime/Godot/UI/Kit/SpeedSlider.gd")
const VOICE := "res://Assets/Audio/PlaceholderVoice1.wav"
const TONE := "res://Assets/Audio/Chime.wav"
var failures := 0
var finished := 0

func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)

func _initialize() -> void: call_deferred("run")

# One Section of three Segments, one Block of two seconds each.
func fixture() -> Book:
	var book := Book.new()
	book.size = Vector2(1920, 1080)
	var section := Section.new()
	book.add_child(section)
	book.first_section_id = section.section_id
	for i in 3:
		var segment := Segment.new()
		var block := Block.new()
		block.wait = 2.0
		segment.add_child(block)
		section.add_child(segment)
	var segments := section.get_children()
	segments[0].audio_controls = [
		{"track": "BGM", "action": "Play", "asset": TONE},
		{"track": "Voice", "action": "Play", "asset": VOICE, "pan": 0.5}]
	segments[1].audio_controls = [{"track": "Voice", "action": "Play", "asset": VOICE}]
	return book

func add(book: Book) -> void:
	root.add_child(book)
	book.set_process(false)
	await process_frame
	await process_frame

func voices_ready(book: Book) -> void:
	for i in 600:
		if Inside.voices(book).find(VOICE, book.playback_rate()) != null: return
		await create_timer(0.02).timeout
	check(false, "Voice preparation timed out")

func click(at: Vector2) -> void:
	for pressed in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = pressed
		event.position = at
		event.global_position = at
		root.push_input(event, true)
		await process_frame

func check_speed() -> void:
	# The buses of the kinds stay once they are made.
	preload("res://Runtime/Godot/Audio/Mixer.gd").bus("SE")
	var buses := AudioServer.bus_count
	var book := fixture()
	await add(book)
	var levels := []
	book.settings.speed_changed.connect(func(level): levels.append(level))
	check(book.settings.speed_level == 0 and book.play(), "Start " + book.last_error)
	var section := book.get_current_section()
	var first := section.get_current_segment()
	var player: AudioStreamPlayer = book.audio_session.players["Voice 0"].node
	check(player.pitch_scale == 1.0 and AudioServer.bus_count == buses + 1 and Inside.voices(book)._jobs.is_empty(), "Nothing changes at the authored speed")
	book.settings.speed_level = 9
	check(book.settings.speed_level == 3 and levels == [3], "Limit and report the speed")
	book.advance(0.5)
	check(is_equal_approx(first.elapsed, 0.5) and book.audio_session.players["Voice 0"].node == player, "Finish the current Block at its speed")
	check(book.next_segment() and section.current_index == 1, "Next Segment")
	# The first Segment has the same voice, so ask for one which cannot be ready.
	var second := section.get_current_segment()
	await voices_ready(book)
	Inside.voices(book).clear()
	check(book.restart_segment() and not book.audio_session.players.has("Voice 0") and book.audio_session.players.has("BGM"), "A missing voice is not replaced by another sound")
	book.advance(0.5)
	check(second.elapsed == 0.0 and book.playing, "The story waits for its voice")
	check(not book.audio_session.players.BGM.node.stream_paused, "Music goes on while waiting")
	book.pause()
	check(not book.audio_session.players.BGM.node.stream_paused, "Music goes on in a pause while waiting")
	book.resume()
	check(not book.audio_session.players.BGM.node.stream_paused and second.elapsed == 0.0, "Continue waiting")
	await voices_ready(book)
	var item: Dictionary
	book.advance(0.5)
	check(is_equal_approx(section.get_current_segment().elapsed, 1.0) and is_equal_approx(book.elapsed, 0.5), "Twice as fast")
	await voices_ready(book)
	check(book.restart_segment(), "Restart")
	item = book.audio_session.players["Voice 0"]
	var length: float = load(VOICE).get_length()
	check(item.node.pitch_scale == 1.0 and item.bus == "" and absf(item.node.stream.get_length() - length / 2.0) < 0.01, "Use the prepared voice, without an effect")
	check(item.node.stream.stereo, "Prepared voices keep their stereo image")
	book.advance(0.5)
	check(is_equal_approx(book.audio_session.clock.tracks["Voice 0"].position, 1.0), "Voice clock")
	var bgm: AudioStreamPlayer = book.audio_session.players.BGM.node
	check(bgm.pitch_scale == 1.0, "Music keeps its speed")
	book.advance(0.6)
	check(section.current_index == 2 and book.audio_session.players.BGM.node == bgm, "Music continues over the Segment head")
	check(book.previous_segment() and section.current_index == 1, "Previous Segment")
	book.advance(0.1)
	var current: AudioStreamPlayer = book.audio_session.players["Voice 0"].node
	book.settings.speed_level = 0
	check(Inside.voices(book)._jobs.size() == 1, "Keep the voice of the Block which is still fast")
	book.advance(0.1)
	check(book.audio_session.players["Voice 0"].node == current, "And let it finish")
	book.advance(1.2)
	check(book.playback_rate() == 1.0 and section.current_index == 2 and Inside.voices(book)._jobs.is_empty(), "Release voices which are no longer needed")
	book.settings.speed_level = 2
	book.stop()
	check(section.play() and section.get_current_segment().current_rate() == 1.0 and section.audio_session.players.has("Voice 0"), "Playing only a Section keeps the authored speed")
	section.stop()
	book.free()
	check(AudioServer.bus_count == buses, "Release every bus")
	finished += 1

func check_pause() -> void:
	var book := fixture()
	var section: Section = book.get_child(0)
	var spinner := PackedScene.new()
	var node := Control.new()
	var animation := AnimationPlayer.new()
	animation.name = "Animation"
	node.add_child(animation)
	animation.owner = node
	var library := AnimationLibrary.new()
	var clip := Animation.new()
	clip.length = 100.0
	library.add_animation("spin", clip)
	animation.add_animation_library("", library)
	animation.autoplay = "spin"
	spinner.pack(node)
	book.settings.reset()
	node.free()
	var entry := Entry.new()
	entry.kind = "general"
	entry.scene = spinner
	entry.display_name = "Spinner"
	section.get_child(0).get_child(0).objects = [entry] as Array[Entry]
	section.get_child(1).on_start = [{"action": "Wait Click"}]
	section.get_child(2).on_start = [{"action": "Wait Input", "input": "Slider", "variable": "answer", "save_answer": true, "time_limit": 5.0, "timeout_value": ""}]
	await add(book)
	var slider := NovelicaSlider.new()
	slider.name = "Slider"
	slider.position = Vector2(200, 300)
	slider.size = Vector2(800, 120)
	book.get_ui_layer().ui_root.add_child(slider)
	var buttons := Buttons.new()
	buttons.position = Vector2(1000, 20)
	buttons.size = Vector2(800, 80)
	book.get_ui_layer().ui_root.add_child(buttons)
	var speeds := SpeedSlider.new()
	speeds.position = Vector2(100, 20)
	speeds.size = Vector2(400, 90)
	book.get_ui_layer().ui_root.add_child(speeds)
	await process_frame
	check(not book.can_pause(), "Nothing to pause before playback")
	book.pause()
	check(not book.paused and book.play(), "Start " + book.last_error)
	var changes := []
	book.paused_changed.connect(func(value): changes.append(value))
	var spin: AnimationPlayer = section.get_child(0).get_child(0).get_object(0).find_child("Animation", true, false)
	book.set_process(true)
	for i in 5: await process_frame
	check(spin != null and spin.is_playing() and spin.current_animation_position > 0.0, "The General scene moves")
	await click(Inside.pause(buttons).get_global_rect().get_center())
	check(book.paused and book.playing and changes == [true], "The button pauses")
	await process_frame
	check(Inside.pause(buttons).text == "再開" and Inside.previous(buttons).disabled and not Inside.next(buttons).disabled, "Show what is possible")
	var at := section.get_child(0).elapsed as float
	var spun := spin.current_animation_position
	var player: AudioStreamPlayer = book.audio_session.players["Voice 0"].node
	var music: AudioStreamPlayer = book.audio_session.players.BGM.node
	var heard: float = book.audio_session.clock.tracks.BGM.position
	check(player.stream_paused and not music.stream_paused, "Voices pause, music goes on")
	for i in 10: await process_frame
	check(book.audio_session.clock.tracks.BGM.position > heard, "Its position is kept")
	book.music_paused = true
	heard = book.audio_session.clock.tracks.BGM.position
	for i in 3: await process_frame
	check(music.stream_paused and book.audio_session.clock.tracks.BGM.position == heard, "Music stops when asked")
	book.music_paused = false
	check(not music.stream_paused and player.stream_paused, "Only the music starts again")
	book.advance(1.0)
	check(section.get_child(0).elapsed == at and spin.current_animation_position == spun, "Time and animations stand still")
	await click(Inside.pause(buttons).get_global_rect().get_center())
	check(not book.paused and changes == [true, false] and not player.stream_paused, "Continue")
	for i in 3: await process_frame
	check(section.get_child(0).elapsed > at and section.get_child(0).elapsed < at + 1.0 and spin.current_animation_position > spun, "From the same place")
	check(book.audio_session.players["Voice 0"].node == player, "With the same voice")
	check(book.audio_session.players.BGM.node == music, "With the same music")
	var bar: Range = book.get_ui_layer().seek_bar
	bar.drag_started.emit()
	await process_frame
	await process_frame
	check(book.get_ui_layer().is_seeking() and player.stream_paused and not music.stream_paused, "Music goes on while the seek bar is held")
	bar.drag_ended.emit(false)
	await process_frame
	await process_frame
	check(not book.paused and book.audio_session.players.BGM.node == music and not music.stream_paused, "The same music after letting go")

	book.pause()
	await process_frame
	await click(Inside.next(buttons).get_global_rect().get_center())
	check(not book.paused and section.current_index == 1 and not book.audio_session.is_paused(), "Moving continues playback")
	check(not section.get_child(1).waiting.is_empty(), "Wait for a click")
	book.pause()
	await click(Vector2(900, 900))
	check(not section.get_child(1).accept_input() and not section.get_child(1).waiting.is_empty(), "No click while paused")
	book.resume()
	await process_frame
	check(not section.get_child(1).waiting.is_empty(), "A paused click is not kept")
	await click(Vector2(900, 900))
	await process_frame
	check(section.get_child(1).waiting.is_empty(), "Click after the pause")

	check(book.next_segment() and slider.is_open(), "Open the input")
	for i in 20: await process_frame
	book.pause()
	var submit: Button = slider._body.get_child(1)
	var sent := []
	slider.submitted.connect(func(value): sent.append(value))
	var left: float = section.get_child(2)._core_playback.functions.time_left()
	await click(submit.get_global_rect().get_center())
	for i in 10: await process_frame
	check(sent.is_empty(), "Inputs do not react while paused")
	check(slider.is_open() and book.variables.is_empty() and section.get_child(2)._core_playback.functions.time_left() == left, "No answer and no time limit while paused")
	check(Inside.next(buttons).disabled and not book.next_segment() and book.paused, "Stay in this Section")
	book.resume()
	await click(submit.get_global_rect().get_center())
	await process_frame
	await process_frame
	check(book.variables.get("answer") == 50 and not slider.is_open(), "Answer after the pause")
	check(slider.process_mode == Node.PROCESS_MODE_INHERIT, "Restore the input")

	Inside.slider(speeds).value = -2
	check(book.settings.speed_level == -2 and Inside.readout(speeds).text == "おそい", "Choose a speed")
	book.settings.speed_level = 1
	await process_frame
	check(Inside.slider(speeds).value == 1 and Inside.readout(speeds).text == "はやめ", "Follow the Book")
	# The name is beside the picture, and a picture alone needs no number.
	var faces: Array[Texture2D] = []
	for i in 7: faces.append(load("res://Assets/UI/Face1.svg"))
	speeds.icons = faces
	await process_frame
	check(Inside.readout(speeds).visible and Inside.readout(speeds).text == "はやめ" and speeds._icon.texture == faces[0], "A name and its picture")
	var words: Array[String] = []
	for i in 7: words.append("")
	speeds.names = words
	await process_frame
	check(not Inside.readout(speeds).visible and speeds._icon.visible, "Only the picture")
	check(Inside.pause(buttons).focus_mode == Control.FOCUS_NONE and Inside.slider(speeds).focus_mode == Control.FOCUS_NONE, "Leave the confirm key to the story")
	book.pause()
	book.stop()
	check(not book.paused and changes.back() == false, "Stop ends the pause")
	check(book.play() and section.process_mode == Node.PROCESS_MODE_INHERIT, "Play again")
	book.free()
	finished += 1

# A video of the story stands still together with it.
func check_video() -> void:
	var book := fixture()
	var movie := Entry.new()
	movie.kind = "video"
	movie.display_name = "Movie"
	movie.video = load("res://Assets/Video/Motion.ogv")
	movie.video_mute = true
	var block: Block = book.get_sections()[0].get_child(0).get_child(0)
	block.objects = [movie] as Array[Entry]
	await add(book)
	check(book.play(), "Start " + book.last_error)
	book.advance(0.2)
	var display: VideoStreamPlayer = Inside.content(block.get_object(0))
	check(display.is_playing() and not display.paused, "The video plays")
	book.pause()
	check(display.paused, "A pause holds the video")
	book.resume()
	check(not display.paused, "And it goes on")
	book.free()
	finished += 1

func run() -> void:
	root.size = Vector2i(1920, 1080)
	await check_speed()
	await check_pause()
	await check_video()
	check(finished == 3, "Every part ran to its end")
	# Let the audio mixer retire stopped stream playbacks before exiting.
	await create_timer(1.0).timeout
	print("Playback controls ", "PASS" if failures == 0 else "FAIL")
	quit(0 if failures == 0 else 1)
