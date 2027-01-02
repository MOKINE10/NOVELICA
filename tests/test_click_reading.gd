extends SceneTree
const Inside = preload("res://tests/helpers/Inside.gd")

const Book = preload("res://Runtime/Godot/Book/Book.gd")
const Section = preload("res://Runtime/Godot/Book/Section.gd")
const Segment = preload("res://Runtime/Godot/Book/Segment.gd")
const Block = preload("res://Runtime/Godot/Block/Block.gd")
const Entry = preload("res://Runtime/Godot/Block/BlockEntry.gd")
const Text = preload("res://Runtime/Godot/Text/BookText.gd")
const Settings = preload("res://Runtime/Godot/Settings/PlayerSettings.gd")
const Mark = preload("res://Runtime/Godot/UI/Kit/ClickMark.gd")
const TextSpeedSlider = preload("res://Runtime/Godot/UI/Kit/TextSpeedSlider.gd")
const SpeedSlider = preload("res://Runtime/Godot/UI/Kit/SpeedSlider.gd")
const PressButton = preload("res://Runtime/Godot/UI/Kit/PlaybackButtons.gd")
const HeldKey = preload("res://Runtime/Godot/Book/HeldKey.gd")
const TONE := "res://Assets/Audio/Chime.wav"
var failures := 0
var finished := 0

func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)

func near(a: float, b: float) -> bool: return absf(a - b) < 0.0001
func _initialize() -> void: call_deferred("run")

func window(text: String, append := "Off", speaker := "") -> Entry:
	var entry := Entry.new()
	entry.kind = "main_text"
	entry.display_name = "Main"
	entry.layer = 20
	entry.text = text
	entry.append = append
	entry.speaker = speaker
	return entry

# apart: every entry has its own Segment, as every click does.
func fixture(mode: String, entries: Array, apart := false) -> Book:
	var book := Book.new()
	book.size = Vector2(1920, 1080)
	var section := Section.new()
	section.name = "Start"
	book.add_child(section)
	book.first_section_id = section.section_id
	var segment: Segment
	for entry in entries:
		if segment == null or apart:
			segment = Segment.new()
			segment.advance_mode = mode
			section.add_child(segment)
		var block := Block.new()
		if entry != null: block.objects = [entry] as Array[Entry]
		else: block.wait = 0.5
		segment.add_child(block)
	root.add_child(book)
	book.set_process(false)
	await process_frame
	await process_frame
	return book

func body(book: Book, block: int, segment := 0) -> Control:
	return Inside.content(book.get_sections()[0].get_segments()[segment].get_blocks()[block].get_object(0)).body

func press(event: InputEvent) -> void:
	root.push_input(event, true)
	await process_frame

# As a reader who takes the time, however fast the test is.
func calm() -> void: HeldKey._clicks = 0

func click(at := Vector2(900, 500)) -> void:
	calm()
	for pressed in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = pressed
		event.position = at
		event.global_position = at
		await press(event)

func key(code: Key, echo := false) -> void:
	calm()
	for pressed in [true, false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.physical_keycode = code
		event.pressed = pressed
		event.echo = echo and pressed
		await press(event)

func check_click() -> void:
	Settings.shared().reset()
	var book := await fixture("Click", [window("あいうえおかきくけこ"), window("さしすせそ"), window("たちつてと", "Same Line"), window("なに", "New Line")], true)
	var mark := Mark.new()
	mark.size = Vector2(32, 24)
	book.get_ui_layer().ui_root.add_child(mark)
	var segments: Array = book.get_sections()[0].get_segments()
	var segment: Segment = segments[0]
	check(book.play(), "Play " + book.last_error)
	var text := body(book, 0)
	check(Inside.revealed(text) == 0, "Nothing is typed yet")
	book.advance(0.08)
	check(Inside.revealed(text) == 2, "25 characters per second %d" % Inside.revealed(text))
	await click()
	book.advance(0.0)
	check(Inside.revealed(text) == 10 and segment.waiting_for_click(), "A click shows the whole text")
	mark._process(0.1)
	check(mark._shown and not segment.text_goes_on(), "The mark is shown")
	book.advance(9.0)
	check(segment.playing, "Wait at the end of the Segment")
	await key(KEY_ENTER, true)
	check(segment.waiting_for_click(), "Holding the key does nothing")
	book.pause()
	await click()
	check(segment.waiting_for_click(), "No clicks during a pause")
	book.resume()
	await key(KEY_ENTER)
	mark._process(0.1)
	check(not segment.waiting_for_click() and not mark._shown, "Go on by key")
	book.advance(0.01)
	check(segments[1].playing, "The next Segment")
	Settings.shared().text_speed = 0.0
	book.restart_segment()
	book.advance(0.01)
	check(segments[1].waiting_for_click() and segments[1].text_goes_on(), "At once by the setting of the player")
	Settings.shared().text_speed = 10.0
	await key(KEY_SPACE)
	book.advance(0.01)
	text = body(book, 0, 2)
	check(segments[2].playing and text._kept == 5 and text.get_text_height() > 0.0, "Keep the text of the Segment before")
	book.advance(1.0)
	await click()
	book.advance(0.1)
	text = body(book, 0, 3)
	check(segments[3].playing and text._kept == 11 and Inside.revealed(text) == 1, "Only the added part is typed %d %d" % [text._kept, Inside.revealed(text)])
	check(book.seek_segment(1) and book.seek_segment(3) and body(book, 0, 3)._kept == 11, "The same after a seek")
	book.advance(1.0)
	await click()
	book.advance(0.01)
	check(book.completed, "Read to the end")
	book.free()
	# Several Blocks in one Segment
	book = await fixture("Click", [window("あいうえおかきくけこ"), null, window("さしすせそ")])
	var blocks: Array = book.get_sections()[0].get_segments()[0].get_blocks()
	blocks[0].wait = 0.6
	await process_frame
	await process_frame
	segment = book.get_sections()[0].get_segments()[0]
	check(book.play(), "Play " + book.last_error)
	book.advance(0.2)
	check(Inside.revealed(body(book, 0)) == 5 and not segment.waiting_for_click(), "Typed by time %d" % Inside.revealed(body(book, 0)))
	book.advance(0.7)
	check(segment.current_index == 0, "Its Wait")
	book.advance(0.2)
	check(segment.current_index == 1, "Goes on by itself")
	book.advance(0.5)
	check(segment.current_index == 2, "To the last one")
	book.advance(5.0)
	check(segment.playing and segment.waiting_for_click(), "Where it waits")
	check(book.capture_bookmark().block_id == "", "A bookmark names the Segment")
	book.play()
	book.advance(0.2)
	await click()
	book.advance(0.01)
	check(segment.current_index == 2 and Inside.revealed(body(book, 2)) == 5 and segment.waiting_for_click(), "A click on the way leads to its end")
	await click()
	book.advance(0.01)
	check(book.completed, "And one more to the next")
	book.free()
	# Buttons keep their clicks.
	book = await fixture("Click", [window("あ"), window("い")], true)
	var buttons := PressButton.new()
	buttons.position = Vector2(100, 100)
	buttons.size = Vector2(800, 80)
	book.get_ui_layer().ui_root.add_child(buttons)
	book.play()
	book.advance(1.0)
	await process_frame
	await click(Inside.pause(buttons).get_global_rect().get_center())
	check(book.paused and book.get_sections()[0].get_segments()[0].waiting_for_click(), "A button does not go on")
	book.free()
	finished += 1

func check_auto() -> void:
	Settings.shared().reset()
	var entry := window("あいうえおかきくけこ")
	entry.text_speed = 50
	var book := await fixture("Auto", [entry, window("次")])
	var block: Block = book.get_sections()[0].get_segments()[0].get_blocks()[0]
	check(block.sequence_timing(null, []).duration == 0.0, "Without typing nothing changes")
	book.play()
	check(Inside.revealed(body(book, 1)) == -1, "Shown at once")
	book.stop()
	entry.typewriter = "On"
	check(near(block.sequence_timing(null, []).duration, 0.8) and near(block.timeline_timing().entry_durations[0], 0.8), "The time to type is the duration %f" % block.sequence_timing(null, []).duration)
	Settings.shared().text_speed = 100.0
	check(near(block.sequence_timing(null, []).duration, 0.8), "The player does not change the length")
	book.play()
	book.advance(0.4)
	check(Inside.revealed(body(book, 0)) == 5, "Half of the text %d" % Inside.revealed(body(book, 0)))
	# A longer translation takes the same time.
	book.stop()
	book.translations = {"en": {block.block_id + "/Main": {"text": "abcdefghijklmnopqrst", "source": entry.text}}}
	Settings.shared().language = "en"
	check(near(block.sequence_timing(null, []).duration, 0.8), "Same length in every language")
	book.play()
	book.advance(0.4)
	check(Inside.revealed(body(book, 0)) == 10, "Half of the translation %d" % Inside.revealed(body(book, 0)))
	book.advance(0.4)
	check(book.completed, "On time")
	book.stop()
	Settings.shared().reset()
	entry.window_fade_enabled = true
	entry.window_fade_duration = 0.5
	check(near(block.sequence_timing(null, []).duration, 1.3), "Type after the window has appeared")
	entry.window_fade_enabled = false
	entry.typewriter = "Off"
	book.get_sections()[0].get_segments()[0].advance_mode = "Click"
	check(near(block.sequence_timing(null, []).duration, block.wait), "Off shows the text at once")
	block = book.get_sections()[0].get_segments()[0].get_blocks()[1]
	block.objects[0].typewriter = "Off"
	await process_frame
	await process_frame
	check(near(block.sequence_timing(null, []).duration, Block.CLICK_WAIT), "The last one waits for its click")
	book.play()
	book.advance(0.2)
	check(book.get_sections()[0].get_segments()[0].waiting_for_click(), "And waits")
	book.free()
	finished += 1

func check_append() -> void:
	var book := await fixture("Click", [window("一行目{ふりがな}[b]太字", "Off", "太郎"), window("[ruby=に]二[/ruby]行目", "New Line"), window("おわり", "Same Line", "花子")])
	var blocks: Array = book.get_sections()[0].get_segments()[0].get_blocks()
	check(blocks[1]._speaker(blocks[1].objects[0]) == "太郎" and blocks[2]._speaker(blocks[2].objects[0]) == "花子", "Keep who is speaking")
	check(blocks[2]._continued_texts(blocks[2].objects[0]).size() == 2, "Continue a continued text")
	check(blocks[2].text_fits(blocks[2].objects[0]), "Fits")
	blocks[2].objects[0].text = "\n".join(range(30).map(func(i): return str(i)))
	check(not blocks[2].text_fits(blocks[2].objects[0]), "Too long")
	# The joined text looks like one text.
	var whole := window("一行目\n二行目つづき")
	var joined := preload("res://Runtime/Godot/Display/MainTextDisplay.gd").new()
	joined.configure(window("つづき"), {}, {}, [["", "一行目"], ["\n", "二行目"]], "")
	var single := preload("res://Runtime/Godot/Display/MainTextDisplay.gd").new()
	single.configure(whole)
	check(joined.body._texts == single.body._texts and joined.body.get_text_height() == single.body.get_text_height(), "Same layout as one text")
	# Over the border of Segments
	var apart := await fixture("Click", [window("一", "Off", "太郎"), null, window("二", "New Line")], true)
	var last: Block = apart.get_sections()[0].get_segments()[2].get_blocks()[0]
	check(last._speaker(last.objects[0]) == "太郎" and last._continued_texts(last.objects[0]) == [["", "一"]], "Continue the Segment before")
	apart.free()
	joined.free()
	single.free()
	book.free()
	finished += 1

func check_saving() -> void:
	var book := await fixture("Click", [window("一"), window("二", "New Line"), window("三", "Same Line")])
	var segment: Segment = book.get_sections()[0].get_segments()[0]
	segment.get_blocks()[1].objects[0].typewriter = "Off"
	segment.get_blocks()[1].objects[0].text_speed = 50
	segment.get_blocks()[1].objects[0].show_in_log = false
	var io := Text.new()
	var files := io.export_files(book)
	check(io.error.is_empty(), "Export " + io.error)
	var all := "".join(files.values())
	check(all.contains("[Append]NewLine") and all.contains("[Append]SameLine") and not all.contains('"append"'), "Append belongs to the scenario")
	check(all.contains('"advance_mode": "Click"') and all.count('"typewriter"') == 1 and all.count('"text_speed"') == 1 and all.count('"show_in_log"') == 1, "Save only what differs")
	var loaded = io.import_files(files)
	check(loaded != null, "Import " + io.error)
	if loaded != null:
		var copy: Segment = loaded.get_sections()[0].get_segments()[0]
		check(copy.advance_mode == "Click" and copy.get_blocks().map(func(block): return block.objects[0].append) == ["Off", "New Line", "Same Line"], "Restore Advance and Append")
		check(copy.get_blocks()[1].objects[0].typewriter == "Off" and copy.get_blocks()[1].objects[0].text_speed == 50, "Restore the typing")
		check(copy.get_blocks().map(func(block): return block.objects[0].show_in_log) == [true, false, true], "Restore Show in Log")
		var again := io.export_files(loaded)
		check(again["Start.txt"] == files["Start.txt"], "Save the same scenario again")
		var twice = io.import_files(again)
		var last := io.export_files(twice)
		for path in ["Start.txt", "Book.json", "Direction/Blocks.json", "Database/Windows.json"]: check(last[path] == again[path], "Stable file " + path)
		twice.free()
		loaded.free()
	# Works of earlier versions still list Auto Advance.
	segment.advance_mode = "Auto"
	files = io.export_files(book)
	check(not "".join(files.values()).contains("advance"), "Automatic Segments save nothing new")
	for path in files:
		if not path.ends_with("Book.json"): continue
		var data: Dictionary = JSON.parse_string(files[path])
		data.book.auto_advance = false
		for section in data.sections: section.properties.auto_advance = true
		files[path] = JSON.stringify(data)
	loaded = io.import_files(files)
	check(loaded != null, "Read a work with Auto Advance " + io.error)
	if loaded != null: loaded.free()
	book.free()
	finished += 1

func check_settings() -> void:
	Settings.shared().reset()
	check(Settings.shared().text_speed == 25.0 and Settings.shared().speed_level == 0, "Initial values")
	# Sliders work without any Book, for example on a title screen.
	var slider := TextSpeedSlider.new()
	var speed := SpeedSlider.new()
	root.add_child(slider)
	root.add_child(speed)
	check(Inside.slider(slider).value == 25.0 and Inside.readout(slider).text == "25 文字/秒", "Show the setting")
	Inside.slider(slider).value = Inside.slider(slider).max_value
	check(Settings.shared().text_speed == 0.0 and Inside.readout(slider).text == "一度に表示", "The right end shows everything at once")
	Settings.shared().text_speed = 40.0
	Inside.slider(speed).value = 2
	slider._process(0.0)
	check(Inside.slider(slider).value == 40.0 and Settings.shared().speed_level == 2, "Follow and set")
	slider.free()
	speed.free()
	Settings.shared().text_speed = NAN
	check(is_finite(Settings.shared().text_speed), "Refuse no number")
	ProjectSettings.set_setting("novelica/settings/text_speed", 50)
	Settings.shared().reset()
	check(Settings.shared().text_speed == 50.0 and Settings.authored_text_speed() == 50.0, "Initial values of the project")
	ProjectSettings.set_setting("novelica/settings/text_speed", null)
	Settings.shared().reset()
	finished += 1

func run() -> void:
	root.size = Vector2i(1920, 1080)
	await check_click()
	await check_auto()
	await check_append()
	await check_saving()
	check_settings()
	check(finished == 5, "Every part ran to its end")
	await create_timer(0.5).timeout
	print("Click reading ", "PASS" if failures == 0 else "FAIL")
	quit(0 if failures == 0 else 1)
