extends SceneTree
const Inside = preload("res://tests/helpers/Inside.gd")

const Book = preload("res://Runtime/Godot/Book/Book.gd")
const Section = preload("res://Runtime/Godot/Book/Section.gd")
const Segment = preload("res://Runtime/Godot/Book/Segment.gd")
const Block = preload("res://Runtime/Godot/Block/Block.gd")
const Entry = preload("res://Runtime/Godot/Block/BlockEntry.gd")
const Text = preload("res://Runtime/Godot/Text/BookText.gd")
const SkipButton = preload("res://Runtime/Godot/UI/Kit/SkipButton.gd")
const Buttons = preload("res://Runtime/Godot/UI/Kit/PlaybackButtons.gd")
const CLIP := "res://Assets/Video/Motion.ogv"
const TONE := "res://Assets/Audio/Chime.wav"
var failures := 0
var finished := 0

func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)

func _initialize() -> void: call_deferred("run")

func movie(skip: String, condition := "") -> Entry:
	var entry := Entry.new()
	entry.kind = "video"
	entry.display_name = "Movie"
	entry.layer = 5
	entry.video = load(CLIP)
	entry.skip = skip
	entry.skip_condition = condition
	return entry

func fixture(entries: Array) -> Book:
	var book := Book.new()
	book.size = Vector2(1920, 1080)
	var section := Section.new()
	section.name = "Start"
	book.add_child(section)
	book.first_section_id = section.section_id
	for list in entries:
		var segment := Segment.new()
		for entry in list:
			var block := Block.new()
			block.wait = 1.0
			if entry != null: block.objects = [entry] as Array[Entry]
			segment.add_child(block)
		section.add_child(segment)
	root.add_child(book)
	book.set_process(false)
	await process_frame
	await process_frame
	return book

func click(at := Vector2(900, 500)) -> void:
	for pressed in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = pressed
		event.position = at
		event.global_position = at
		root.push_input(event, true)
		await process_frame

func key(code: Key) -> void:
	for pressed in [true, false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.physical_keycode = code
		event.pressed = pressed
		root.push_input(event, true)
		await process_frame

func check_play() -> void:
	var book := await fixture([[movie("Condition", "seen"), null], [null]])
	var segments: Array = book.get_sections()[0].get_segments()
	segments[0].audio_controls = [
		{"track": "SE", "action": "Play", "asset": TONE, "block_id": segments[0].get_blocks()[0].block_id, "offset": 0.9}]
	segments[0].on_end = [{"action": "Update Variable", "variable": "seen", "operation": "Set", "expression": "true", "run_again": false}]
	var button := SkipButton.new()
	button.position = Vector2(100, 100)
	button.size = Vector2(300, 80)
	var others := Buttons.new()
	others.position = Vector2(100, 300)
	others.size = Vector2(800, 80)
	book.get_ui_layer().ui_root.add_child(button)
	book.get_ui_layer().ui_root.add_child(others)
	check(book.play(), "Play " + book.last_error)
	book.advance(1.0)
	await click()
	book.advance(0.01)
	check(not book.can_skip_video() and segments[0].current_index == 0 and not button._body.visible, "The first time has to be watched")
	for i in 3: book.advance(1.1)
	check(book.variables.get("seen") == true and segments[1].playing, "Watched")
	check(book.seek_segment(0), "Watch again")
	book.advance(0.3)
	await click()
	check(not book.can_skip_video() and not segments[0]._core_playback._leaving, "A click for the previous text")
	book.advance(0.7)
	button._process(0.0)
	check(book.can_skip_video() and button._body.visible, "The second time it may be left")
	check(book.audio_session.players.size() == 1, "The effect sounds")
	await process_frame
	await click(Inside.pause(others).get_global_rect().get_center())
	check(book.paused, "Another button works")
	await click()
	button._process(0.0)
	check(not book.can_skip_video() and not button._body.visible, "Not during a pause")
	book.resume()
	check(book.can_skip_video(), "Neither the button nor the pause skipped")
	var display: VideoStreamPlayer = Inside.content(segments[0].get_blocks()[0].get_object(0))
	await click()
	book.advance(0.01)
	await process_frame
	check(segments[0].current_index == 1 and not is_instance_valid(display) and book.audio_session.players.is_empty(), "A click ends the picture and the sound")
	check(not button._body.visible, "Nothing more to skip")
	for how in ["key", "button", "script"]:
		book.seek_segment(0)
		book.advance(1.0)
		button._process(0.0)
		await process_frame
		match how:
			"key": await key(KEY_ENTER)
			"button": await click(Inside.button(button).get_global_rect().get_center())
			"script": check(book.skip_video() and not book.skip_video(), "Once")
		book.advance(0.01)
		check(segments[0].current_index == 1, "Skip by " + how)
	book.free()
	# The last Block of a Segment still runs On End.
	book = await fixture([[movie("On")], [null]])
	segments = book.get_sections()[0].get_segments()
	segments[0].on_end = [{"action": "Update Variable", "variable": "seen", "operation": "Set", "expression": "true", "run_again": false}]
	book.play()
	book.advance(1.0)
	await click()
	book.advance(0.01)
	check(book.variables.get("seen") == true and segments[1].playing, "On End runs after a skip")
	book.free()
	finished += 1

func check_reading() -> void:
	var text := Entry.new()
	text.kind = "main_text"
	text.display_name = "Main"
	text.layer = 20
	text.text = "あいう"
	var book := await fixture([[movie("On")], [null]])
	var segment: Segment = book.get_sections()[0].get_segments()[0]
	segment.advance_mode = "Click"
	segment.get_blocks()[0].objects.append(text)
	book.play()
	book.advance(0.6)
	check(segment.waiting_for_click() and not book.can_skip_video(), "The text takes the clicks")
	await click()
	book.advance(0.01)
	check(segment.completed, "And goes on")
	book.free()
	finished += 1

func check_saving() -> void:
	var book := await fixture([[movie("On"), movie("Condition", 'count > 0 and name == "a"'), movie("Off", "unused"), movie("Condition")]])
	var io := Text.new()
	var files := io.export_files(book)
	check(io.error.is_empty(), "Export " + io.error)
	check(files["Start.txt"].count("[Skip]") == 3 and files["Start.txt"].contains("[Skip]true"), "In the scenario")
	check(not files["Direction/Blocks.json"].contains("skip"), "Only there")
	var loaded = io.import_files(files)
	check(loaded != null, "Import " + io.error)
	if loaded != null:
		var entries: Array = loaded.get_sections()[0].get_segments()[0].get_blocks().map(func(block): return block.objects[0])
		check(entries.map(func(entry): return entry.skip) == ["On", "Condition", "Off", "Condition"], "Restore Skip")
		check(entries[1].skip_condition == 'count > 0 and name == "a"' and entries[3].skip_condition == "", "Restore the condition")
		check(io.export_files(loaded)["Start.txt"] == files["Start.txt"], "Save the same again")
		loaded.free()
	book.get_sections()[0].get_segments()[0].get_blocks()[1].objects[0].skip_condition = "count >"
	check(book.validate().contains("Skip") and io.export_files(book).is_empty(), "Report a broken condition " + book.validate())
	book.free()
	finished += 1

func run() -> void:
	root.size = Vector2i(1920, 1080)
	await check_play()
	await check_reading()
	await check_saving()
	check(finished == 3, "Every part ran to its end")
	await create_timer(0.3).timeout
	print("Video skip ", "PASS" if failures == 0 else "FAIL")
	quit(0 if failures == 0 else 1)
