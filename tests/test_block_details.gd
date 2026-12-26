extends SceneTree
# A click in the middle of an Auto Segment, parts of sounds, the padding of the
# text window, and the details of the UI.
const Book = preload("res://Runtime/Godot/Book/Book.gd")
const Section = preload("res://Runtime/Godot/Book/Section.gd")
const Segment = preload("res://Runtime/Godot/Book/Segment.gd")
const Block = preload("res://Runtime/Godot/Block/Block.gd")
const Entry = preload("res://Runtime/Godot/Block/BlockEntry.gd")
const Text = preload("res://Runtime/Godot/Text/BookText.gd")
const Buttons = preload("res://Runtime/Godot/UI/Kit/PlaybackButtons.gd")
const SpeedSlider = preload("res://Runtime/Godot/UI/Kit/SpeedSlider.gd")
const Mark = preload("res://Runtime/Godot/UI/Kit/ClickMark.gd")
const UiText = preload("res://Runtime/Godot/UI/UiText.gd")
const Plan = preload("res://Core/Audio/AudioPlan.gd")
const State = preload("res://Core/Audio/AudioState.gd")
const TONE := "res://Assets/Audio/Chime.wav"
var failures := 0
var finished := 0

func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)

func near(a: float, b: float) -> bool: return absf(a - b) < 0.0001
func _initialize() -> void: call_deferred("run")

func click() -> void:
	for pressed in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = pressed
		event.position = Vector2(900, 500)
		event.global_position = event.position
		root.push_input(event, true)
		await process_frame

# Three Blocks of one second. The second waits for a click.
func fixture() -> Book:
	var book := Book.new()
	book.size = Vector2(1920, 1080)
	var section := Section.new()
	section.name = "Scene"
	book.add_child(section)
	book.first_section_id = section.section_id
	var segment := Segment.new()
	section.add_child(segment)
	for i in 3:
		var block := Block.new()
		block.wait = 1.0
		block.wait_for_click = i == 1
		segment.add_child(block)
	var last: String = segment.get_child(2).block_id
	segment.audio_controls = [{"track": "BGM", "action": "Play", "asset": TONE, "loop": true},
		{"track": "SE", "action": "Play", "asset": TONE, "block_id": last, "play_from": 0.1, "play_to": 0.3}]
	root.add_child(book)
	book.set_process(false)
	await process_frame
	await process_frame
	return book

func check_click() -> void:
	for level in [0, 3]:
		var book := await fixture()
		var mark := Mark.new()
		book.get_ui_layer().get_node("Root").add_child(mark)
		book.settings.speed_level = level
		var rate: float = book.playback_rate()
		check(book.play(), book.last_error)
		var segment := book.get_current_section().get_current_segment()
		var blocks := segment.get_blocks()
		book.advance(1.0 / rate + 0.3)
		check(segment.get_current_block() == blocks[1] and near(blocks[1].elapsed, 0.3 * rate), "The Block plays at the chosen speed: %s" % blocks[1].elapsed)
		await click()
		check(segment.get_current_block() == blocks[1] and not segment.waiting_for_click(), "A click before the end does nothing")
		book.advance(5.0)
		check(segment.get_current_block() == blocks[1] and segment.waiting_for_click() and near(blocks[1].elapsed, 1.0), "Stay at the end")
		check(book.audio_session.clock.tracks.keys() == ["BGM"], "Music goes on and the next sound has not begun")
		check(near(segment.total_elapsed, 1.0 / rate + 5.3), "Real time goes on: %s" % segment.total_elapsed)
		await click()
		book.advance(0.1)
		check(segment.get_current_block() == blocks[2] and near(blocks[2].elapsed, 0.1 * rate), "A click leaves: %s" % blocks[2].elapsed)
		book.advance(1.0)
		check(book.completed, "The rest plays by itself")
		book.settings.speed_level = 0
		book.free()
	finished += 1

func check_files() -> void:
	var book := await fixture()
	var blocks: Array = book.get_sections()[0].get_segments()[0].get_blocks()
	blocks[2].wait_for_click = true
	blocks[2].wait = 0.0
	var entry := Entry.new()
	entry.kind = "main_text"
	entry.display_name = "Main"
	entry.layer = 20
	entry.text = "本文"
	entry.window_padding_left = 157.0
	blocks[0].objects = [entry] as Array[Entry]
	for i in 3: await process_frame
	var display: Node = blocks[0].get_object(0)._obj_child
	check(near(display.body.position.x, 157.0), "Padding moves the text: %s" % display.body.position)
	var io := Text.new()
	var files := io.export_files(book)
	check(io.error.is_empty() and files["Scene.txt"].contains("[Wait]1.0 [Click]true") and files["Scene.txt"].contains("[Wait]0.0 [Click]true") and files["Scene.txt"].count("[Click]") == 2, "TXT: " + files.get("Scene.txt", io.error))
	var restored = io.import_files(files)
	check(restored != null, "Read: " + io.error)
	if restored != null:
		var found: Array = restored.get_sections()[0].get_segments()[0].get_blocks()
		check(found.map(func(block): return block.wait_for_click) == [false, true, true], "Clicks survive")
		check(found[0].objects[0].window_padding_left == 157.0 and found[0].objects[0].window_padding_right == 28.0, "Padding survives")
		restored.free()
	files["Scene.txt"] = files["Scene.txt"].replace("[Click]true", "[Click]maybe")
	check(io.import_files(files) == null and io.error.contains("[Click]true"), "Reject another value: " + io.error)
	book.free()
	finished += 1

func check_audio() -> void:
	var play := {"track": "SE", "action": "Play", "asset": "a", "block_id": "b"}
	var blocks := [{"id": "b", "hold_start": 0.0, "wait": 5.0}]
	var plan := Plan.build(blocks, [play.merged({"play_from": 0.4, "play_to": 1.0, "pitch": 2.0})], {"a": 3.0})
	check(plan.errors.is_empty() and near(plan.events[0].span, 0.3), "Length of a part: %s" % [plan.errors])
	var state := State.new()
	state.start(plan)
	state.advance_to(0.1)
	check(near(state.tracks["SE 0"].position, 0.6), "Starts within the file: %s" % state.tracks)
	state.advance_to(0.35)
	check(state.tracks.is_empty(), "Ends within the file")
	var music := {"track": "BGM", "action": "Play", "asset": "a", "loop": true, "play_from": 1.0, "loop_start": 0.5}
	state = State.new()
	state.start(Plan.build(blocks, [music], {"a": 3.0}))
	state.advance_to(2.25)
	check(near(state.tracks.BGM.position, 0.75), "Music starts later and repeats from Loop Start: %s" % state.tracks)
	for bad in [play.merged({"play_from": 1.0, "play_to": 0.5}), play.merged({"play_from": -1.0}), music.merged({"play_to": 2.0}, true)]:
		check(not Plan.validate(bad, {"b": true}).is_empty(), "Reject %s" % bad)
	for bad in [play.merged({"play_from": 3.0}), play.merged({"play_to": 4.0}), music.merged({"loop_end": 0.9})]:
		check(Plan.build(blocks, [bad], {"a": 3.0}).errors.size() == 1, "Reject beyond the file %s" % bad)
	finished += 1

func check_ui() -> void:
	var book := await fixture()
	var ui: Control = book.get_ui_layer().get_node("Root")
	var buttons := Buttons.new()
	var slider := SpeedSlider.new()
	var label := Label.new()
	label.text = "答え {C1} {none}"
	for node in [buttons, slider, label]:
		ui.add_child(node)
		node.owner = ui.owner if ui.owner != null else ui
	buttons.name = "Buttons"
	slider.name = "Speed"
	label.name = "Answer"
	var texts := UiText.new()
	texts.remember(ui)
	var keys: Array = UiText.items(ui).map(func(item): return item.key)
	check(keys.has("ui:Speed:names:0") and keys.has("ui:Speed:names:6"), "Names can be translated: %s" % [keys])
	texts.fill({"C1": 2.0})
	check(label.text == "答え 2 {none}", "Shows a variable: " + label.text)
	texts.fill({"C1": "{none}", "none": 5})
	check(label.text == "答え {none} 5", "A value is not read again: " + label.text)
	var entries := {}
	for item in [["ui:Speed:names:0", slider.names[0], "Slowest"], ["ui:Answer:text", "答え {C1} {none}", "Answer {C1}"]]: entries[item[0]] = {"source": item[1], "text": item[2]}
	var old := slider.names
	texts.apply(ui, entries)
	texts.fill({"C1": 3})
	check(slider.names[0] == "Slowest" and slider.names[1] == old[1] and label.text == "Answer 3", "Another language: %s %s" % [slider.names, label.text])
	texts.apply(ui, {})
	texts.fill({"C1": 4})
	check(slider.names == old and label.text == "答え 4 {none}", "Back again: " + label.text)
	label.text = "script"
	texts.fill({"C1": 5})
	check(label.text == "script", "A text of a script stays")
	book.free()
	finished += 1

func run() -> void:
	await check_click()
	await check_files()
	check_audio()
	await check_ui()
	check(finished == 4, "Every check ran to its end")
	print("Block detail checks: %s (%d failures)" % ["PASS" if failures == 0 else "FAIL", failures])
	quit(0 if failures == 0 else 1)
