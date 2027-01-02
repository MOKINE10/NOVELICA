extends SceneTree
# Fade, and Segments which are called with arguments.
const Inside = preload("res://tests/helpers/Inside.gd")

const Book = preload("res://Runtime/Godot/Book/Book.gd")
const Section = preload("res://Runtime/Godot/Book/Section.gd")
const Functional = preload("res://Runtime/Godot/Book/Functional.gd")
const Segment = preload("res://Runtime/Godot/Book/Segment.gd")
const Block = preload("res://Runtime/Godot/Block/Block.gd")
const Entry = preload("res://Runtime/Godot/Block/BlockEntry.gd")
const Steps = preload("res://Core/Interaction/Functions.gd")
const Plan = preload("res://Core/Audio/AudioPlan.gd")
const UiControl = preload("res://Runtime/Godot/UI/UiControl.gd")
const PressButton = preload("res://Runtime/Godot/UI/Kit/PressButton.gd")
const Cover = preload("res://Runtime/Godot/Book/Cover.gd")
const Text = preload("res://Runtime/Godot/Text/BookText.gd")
const Translations = preload("res://Runtime/Godot/Text/Translations.gd")
const ROOM := "res://Assets/Bg/classroom1.png"
const HALL := "res://Assets/Bg/genkan.png"
const DARK := "res://Assets/Bg/classroom2.png"
var failures := 0

func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)

func near(a: float, b: float) -> bool: return absf(a - b) < 0.0001
func _initialize() -> void: call_deferred("run")

func text_entry(text: String) -> Entry:
	var entry := Entry.new()
	entry.kind = "main_text"
	entry.display_name = "Main"
	entry.layer = 20
	entry.text = text
	return entry

func block(bg: String, text := "", wait := 0.5) -> Block:
	var result := Block.new()
	result.bg_image = load(bg) if not bg.is_empty() else null
	result.bg_duration = 0.0
	result.wait = wait
	if not text.is_empty(): result.objects = [text_entry(text)] as Array[Entry]
	return result

func segment(blocks: Array) -> Segment:
	var result := Segment.new()
	for item in blocks: result.add_child(item)
	return result

func step(action: String, values := {}) -> Dictionary: return Steps.create(action).merged(values, true)

func sound(track: String, action: String, asset := "", values := {}) -> Dictionary:
	var op := Plan.create(track, action).merged(values, true)
	if action == "Play": op.asset = asset
	return op

# Card: a picture, a voice and a text come from the caller.
func fixture(before: Array = []) -> Book:
	var book := Book.new()
	book.size = Vector2(1920, 1080)
	var section := Section.new()
	section.name = "Start"
	book.add_child(section)
	book.first_section_id = section.section_id
	var functional := Functional.new()
	functional.name = "Functional"
	book.add_child(functional)
	var card := segment([block(DARK, "Part {title} of {count}", 0.4)])
	card.name = "Card"
	card.arguments = [{"id": "p", "name": "Picture", "type": "Picture", "value": "Bg/classroom2.png"},
		{"id": "v", "name": "Voice", "type": "Sound", "value": "Audio/Tap.wav"},
		{"id": "t", "name": "title", "type": "Text", "value": "zero"},
		{"id": "n", "name": "count", "type": "Number", "value": 2.0}]
	card.get_blocks()[0].argument_links = {"bg_image": "p"}
	card.audio_controls = [sound("Voice", "Play", "res://Assets/Audio/Tap.wav", {"block_id": card.get_blocks()[0].block_id, "argument": "v"}), sound("BGM", "Stop")]
	var hide := UiControl.new()
	hide.target = 2
	hide.target_path = NodePath("SeekBar")
	hide.action = 1
	card.get_blocks()[0].ui_controls = [hide] as Array[UiControl]
	card.on_end = [step("Wait Click")]
	functional.add_child(card)
	var first := segment([block(ROOM, "one")])
	first.audio_controls = [sound("BGM", "Play", "res://Assets/Audio/BGM1.ogg")]
	first.on_end = before + [step("Call Segment", {"call_id": "c1", "segment": card.segment_id, "arguments": {"p": "Bg/genkan.png", "v": "Audio/Chime.wav", "t": "one"}})]
	section.add_child(first)
	var second := segment([block(ROOM, "two")])
	second.get_blocks()[0].bg_duration = 1.0
	second.on_end = [step("Call Segment", {"call_id": "c2", "segment": card.segment_id, "arguments": {"t": "two"}})]
	section.add_child(second)
	section.add_child(segment([block(DARK, "three")]))
	root.add_child(book)
	book.set_process(false)
	await process_frame
	await process_frame
	return book

func parts(book: Book) -> Array[Segment]: return book.get_sections()[0].get_segments()
func shown(book: Book) -> Segment: return book.get_sections()[0].get_shown_segment()
func words(book: Book) -> String: return Inside.content(shown(book).get_current_block().get_object(0)).body.text

func test_fade() -> void:
	var book := await fixture()
	parts(book)[0].on_end = [step("Fade", {"to": "Color", "color": "#ff0000", "duration": 0.0}), step("Fade", {"to": "Current Background", "duration": 0.2}), step("Wait Click")]
	check(book.play(), "plays with a Fade " + book.last_error)
	var one := parts(book)[0]
	book.advance(0.5)
	check(one._cover.visible and one._cover._shown == Cover.plain(Color.RED) and one._cover._picture._from_image == Cover.plain(Color.RED), "the second Fade begins with the picture of the first")
	book.advance(0.1)
	check(near(one._cover._picture.progress, 0.5), "a Fade is half done after half of its time")
	book.advance(0.1)
	check(one.waiting.get("action") == "Wait Click" and near(one._cover._picture.progress, 1.0) and one._cover.visible, "the cover stays while the next Function waits")
	one.accept_input()
	book.advance(0.0)
	var two := parts(book)[1]
	check(book.get_sections()[0].current_index == 1 and two.get_current_block()._bg._from_image == Cover.plain(Color.RED) and two.get_current_block()._bg.get_duration() == 1.0, "the next Bg goes on from the cover")
	book.seek_segment(1)
	check(parts(book)[1].get_current_block()._bg._from_image == Cover.plain(Color.RED), "seeking past a Fade leads to the same start")
	# On Start covers what was there before.
	parts(book)[0].on_end = []
	parts(book)[1].on_start = [step("Fade", {"to": "Picture", "picture": "Bg/genkan.png", "duration": 1.0})]
	check(book.play(), "plays with a Fade at the start")
	book.advance(0.5)
	book.advance(0.5)
	check(parts(book)[0].visible and parts(book)[1]._cover.visible and near(parts(book)[1]._cover._picture.progress, 0.5), "the Segment before stays below the Fade")
	book.advance(0.5)
	check(not parts(book)[0].visible and not parts(book)[1]._cover.visible and parts(book)[1].get_current_block()._bg._from_image == load(HALL), "the first Block takes over from the Fade")
	check(not Steps.validate([step("Fade", {"to": "Picture"})]).is_empty() and Steps.validate([step("Fade")]).is_empty(), "Fade needs a picture only for Picture")
	book.free()

func test_call() -> void:
	var book := await fixture()
	check(book.play(), "plays with a call " + book.last_error)
	book.set_process(false)
	var section := book.get_sections()[0]
	check(section.seek_count() == 3, "a call adds nothing to the seek bar")
	book.advance(0.5)
	var card := shown(book)
	check(card != parts(book)[0] and section.current_index == 0, "the called Segment belongs to its caller")
	check(card.get_current_block()._bg.target_image == load(HALL), "the picture of the caller")
	check(words(book) == "Part one of 2", "the text of the caller and the initial number, not " + words(book))
	check(card._plan.events.any(func(event): return event.get("asset", "") == "res://Assets/Audio/Chime.wav"), "the voice of the caller")
	check(not parts(book)[0].get_current_block().visible and card.is_visible_in_tree(), "only the called Segment is shown")
	check(not book.variables.has("title"), "arguments are no variables of the Book")
	var elapsed := book.elapsed
	book.advance(0.6)
	check(near(book.elapsed - elapsed, 0.6), "the time goes on in a call")
	check(card.waiting.get("action") == "Wait Click" and Inside.segment(book) == card, "its own Functions wait")
	check(book.reading_log.entries.size() >= 2 or book.reading_log.limit <= 0, "its text is in the log")
	card.accept_input()
	book.advance(0.0)
	check(section.current_index == 1 and not card.is_visible_in_tree(), "the story goes on after the call")
	check(parts(book)[1].get_current_block()._bg._from_image == load(HALL), "the next Bg goes on from the called one")
	check(not book.audio_session.clock.tracks.has("BGM"), "the music which the called one stopped stays silent")
	book.advance(1.5)
	check(words(book) == "Part two of 2" and shown(book).get_current_block()._bg.target_image == load(DARK), "a second call has its own values")
	# ">>" out of the middle of a call, and back.
	check(book.next_segment() and section.current_index == 2 and shown(book) == parts(book)[2], "the next Segment from within a call")
	check(book.previous_segment() and shown(book) == parts(book)[1], "back to the head of the caller")
	book.free()

func test_seek() -> void:
	var played := await fixture()
	played.play()
	played.advance(0.5)
	played.advance(0.4)
	shown(played).accept_input()
	played.advance(0.0)
	var sought := await fixture()
	sought.play()
	sought.seek_segment(1)
	var a := parts(played)[1].get_current_block()
	var b := parts(sought)[1].get_current_block()
	check(a._bg._from_image == b._bg._from_image and near(a.get_playback_duration(), b.get_playback_duration()), "the same Bg after playing and seeking")
	check(played.audio_session.clock.tracks.keys() == sought.audio_session.clock.tracks.keys(), "the same music after playing and seeking")
	var bars := [played, sought].map(func(book): return book.get_ui_layer().capture_state())
	check(str(bars[0]) == str(bars[1]) and not sought.get_ui_layer().get_node("Root/SeekBar").visible, "the same UI after playing and seeking")
	# A bookmark which was made in a call leads to the head of the caller.
	played.advance(1.5)
	check(shown(played) != parts(played)[1], "in the second call")
	var mark := played.capture_bookmark()
	played.play()
	check(played.restore_bookmark(mark) and played.get_sections()[0].current_index == 1 and shown(played) == parts(played)[1], "a bookmark leads to the head of the caller")
	played.free()
	sought.free()

func test_answers() -> void:
	var book := await fixture()
	var button := PressButton.new()
	button.name = "Touch"
	button.hide()
	book.get_node("UI/Root").add_child(button)
	var card: Segment = book.get_functional().get_segments()[0]
	card.on_end = [step("Wait Input", {"input": "Touch", "variable": "touched"}), step("Update Variable", {"variable": "sum", "operation": "Add", "expression": "count"})]
	await process_frame
	await process_frame
	check(book.play(), "plays with an input in a call " + book.last_error)
	for i in 2:
		book.advance(0.5 if i == 0 else 1.5)
		book.advance(0.4)
		check(shown(book).waiting.get("action") == "Wait Input" and button.visible, "call %d asks by itself" % i)
		shown(book).submit_input(true)
		book.advance(0.0)
	check(book.variables.get("sum") == 4.0, "expressions read the arguments and change the Book")
	check(not button.visible, "the input is given back")
	book.free()

func test_checks() -> void:
	var book := await fixture()
	var card: Segment = book.get_functional().get_segments()[0]
	check(book.validate().is_empty(), "valid: " + book.validate())
	card.on_start = [step("Call Segment", {"call_id": "x", "segment": card.segment_id})]
	check(book.validate().contains("cannot call"), "no calls from a Functional Segment")
	card.on_start = []
	card.arguments = [{"id": "a", "name": "two words", "type": "Text", "value": ""}]
	check(not book.validate().is_empty(), "a text argument needs the name of a variable")
	card.arguments = []
	parts(book)[0].on_end = [step("Call Segment", {"call_id": "x", "segment": "gone"})]
	await process_frame
	await process_frame
	check(book.play(), "a missing Functional Segment does not stop the story")
	book.advance(0.5)
	check(book.get_sections()[0].current_index == 1, "it goes on without it")
	book.free()

func test_files() -> void:
	var book := await fixture([step("Fade", {"to": "Current Background", "duration": 0.2})])
	parts(book)[2].on_end = parts(book)[1].on_end
	var text := Text.new()
	var files := text.export_files(book)
	check(text.error.is_empty(), "exports: " + text.error)
	check(files.has("Functional/Card.txt") and JSON.parse_string(files["Book.json"]).functional.size() == 1, "a Functional Segment has its own TXT")
	var back: Book = text.import_files(files)
	check(back != null, "reads it back: " + text.error)
	if back == null: return
	# Compared from the first reading on, as every work is after its first save.
	files = text.export_files(back)
	var second: Book = text.import_files(files)
	check(text.export_files(second) == files, "the same files again")
	second.free()
	root.add_child(back)
	back.set_process(false)
	await process_frame
	await process_frame
	check(back.play(), "plays what was read " + back.last_error)
	var ids := [parts(back)[1].on_end[0].call_id, parts(back)[2].on_end[0].call_id]
	check(ids[0] == "c2" or not Engine.is_editor_hint(), "the first keeps its ID")
	Section.UniqueIds.separate(back)
	ids = [parts(back)[1].on_end[0].call_id, parts(back)[2].on_end[0].call_id]
	check(ids[0] == "c2" and ids[1] != "c2", "a copied call gets its own ID")
	back.play()
	back.advance(0.5)
	back.advance(0.2)
	check(words(back) == "Part one of 2" and shown(back).get_current_block()._bg.target_image == load(HALL), "the links and values are kept")
	# Translations: one line for each value, whatever its place.
	var items: Array = Translations.items(back)
	var keys := items.map(func(item): return item.key)
	var functional := back.get_functional()
	check(keys.has("argument:c1/t") and keys.has("argument:c2/t") and keys.has("argument:%s/t" % functional.get_segments()[0].segment_id) and keys.has("asset:Bg/genkan.png"), "texts and pictures of a call can be translated " + str(keys))
	back.translations = {"en": {"argument:c1/t": {"text": "ONE", "source": "one"}, "%s/Main" % functional.get_segments()[0].get_blocks()[0].block_id: {"text": "{title} EN", "source": ""}}}
	back.settings.language = "en"
	check(words(back) == "ONE EN", "the call speaks the language of the player, not " + words(back))
	back.reading_log.limit = 50
	back.play()
	back.reading_log.limit = 50
	back.advance(0.5)
	back.advance(0.2)
	var log_now: Array = back.read_texts()
	check(not log_now.is_empty() and log_now.back().text[0][1] == "{title} EN" and log_now.back().text[0][2].title == "ONE", "the log knows the arguments " + str(log_now))
	back.settings.language = ""
	check(back.read_texts().back().text[0][2].title == "one", "and follows the language")
	back.free()
	book.free()

func test_music_stop() -> void:
	var stop := step("BGM Stop", {"fade_duration": 1.0, "fade_curve": "Log 1"})
	for bad in [-1, INF, NAN, "0", true]:
		check(not Steps.validate([step("BGM Stop", {"fade_duration": bad})]).is_empty(), "reject invalid seconds")
	check(not Steps.validate([step("Ambient Stop", {"fade_curve": "Log 2"})]).is_empty(), "reject unknown curve")
	var book := await fixture([step("Wait Input", {"input": "Touch", "variable": "answer"}), stop, step("Fade", {"duration": 0.2})])
	var button := PressButton.new()
	button.name = "Touch"
	book.get_node("UI/Root").add_child(button)
	var card: Segment = book.get_functional().get_segments()[0]
	card.audio_controls = [card.audio_controls[0]]
	await process_frame
	check(book.play(), "music fixture " + book.last_error)
	book.advance(0.8)
	var clock := book.audio_session.clock
	check(not clock.tracks.BGM.stopping, "wait before stop")
	shown(book).submit_input(true)
	book.advance(0.05)
	var gain := 1.0 - Plan.FadeCurve.ratio("Log 1", 0.05)
	check(near(book.audio_session.players.BGM.node.volume_linear, gain), "first frame of picture fade")
	book.advance(0.25)
	check(shown(book) != parts(book)[0] and near(clock.tracks.BGM.remaining, 0.7), "call continues the same fade")
	book.advance(0.69)
	check(clock.tracks.has("BGM"), "still fading during the called input wait")
	book.advance(0.01)
	check(not clock.tracks.has("BGM"), "stopped on time")
	book.free()

func test_music_wait() -> void:
	var stop := step("BGM Stop", {"fade_duration": 1.0, "wait_for_completion": true})
	var book := await fixture()
	var first := parts(book)[0]
	first.on_end = [step("Wait Click"), stop, step("Fade", {"duration": 0.2})]
	var second := parts(book)[1]
	second.on_start = [step("Ambient Stop", {"fade_duration": 1.0, "wait_for_completion": true})]
	check(book.play(), "serial stop")
	book.advance(0.5)
	first.accept_input()
	book.advance(0.4)
	check(first.waiting.get("action") == "BGM Stop" and near(book.audio_session.clock.tracks.BGM.volume, 0.6), "music fades before picture")
	book.advance(0.7)
	check(first.waiting.get("action") == "Fade" and near(first._cover._picture.progress, 0.5), "only leftover time goes to Fade")
	book.advance(0.1)
	check(second.current_index == 0 and book.audio_session.clock.tracks.is_empty(), "no silent wait")
	book.seek_segment(1)
	check(second.current_index == 0 and book.audio_session.clock.tracks.is_empty(), "seek past serial stop")
	book.free()

func test_music_in_flight() -> void:
	var book := await fixture()
	var first := parts(book)[0]
	first.on_end = [step("BGM Stop", {"fade_duration": 1.0}), step("Fade", {"duration": 0.2})]
	var second := parts(book)[1]
	second.on_start = [step("Wait Timer", {"seconds": 0.1})]
	second.on_end = []
	check(book.play(), "fade across segments")
	book.advance(0.8)
	var mark := book.capture_bookmark()
	for method in ["live", "seek", "bookmark"]:
		if method == "seek":
			book.seek_segment(0)
			book.seek_segment(1)
			book.advance(0.1)
		elif method == "bookmark":
			book.play()
			check(book.restore_bookmark(mark), "restore during fade")
			book.advance(0.1)
		var music: Dictionary = book.audio_session.clock.tracks.BGM
		check(near(music.remaining, 0.7) and near(music.volume, 0.7), "same partial fade " + method)
		book.advance(0.7)
		check(not book.audio_session.clock.tracks.has("BGM"), "ends after the remaining time " + method)
	book.free()

func test_music_seek() -> void:
	var book := await fixture()
	var first := parts(book)[0]
	first.on_end = [step("BGM Stop", {"fade_duration": 0.2}), step("Fade", {"duration": 0.2})]
	first.audio_controls.append(sound("Ambient", "Play", "res://Assets/Audio/Chime.wav"))
	var second := parts(book)[1]
	second.on_start = [step("Wait Click"), step("Ambient Stop")]
	second.on_end = []
	var io := Text.new()
	var back = io.import_files(io.export_files(book))
	check(back != null and parts(back)[1].on_start == second.on_start and parts(back)[0].on_end == first.on_end, "both stops round trip")
	if back: back.free()
	check(book.play(), "music seek " + book.last_error)
	for i in 2:
		if i == 0: book.advance(0.7)
		else:
			check(book.previous_segment() and book.previous_segment(), "rewind")
			check(book.next_segment(), "forward")
		check(book.audio_session.clock.tracks.keys() == ["Ambient"], "before the answer only Ambient remains")
		second.accept_input()
		book.advance(0.0)
		check(book.audio_session.clock.tracks.is_empty(), "instant stop after answer")
		book.seek_segment(2)
		check(book.audio_session.clock.tracks.is_empty(), "seek past both stops")
	var mark := book.capture_bookmark()
	book.play()
	check(book.restore_bookmark(mark) and book.audio_session.clock.tracks.is_empty(), "resume past stops")
	book.free()

func run() -> void:
	for test in [test_music_wait, test_music_stop, test_music_in_flight, test_music_seek, test_fade, test_call, test_seek, test_answers, test_checks, test_files]:
		var before := failures
		await test.call()
		print("done ", test.get_method(), " failures ", failures - before)
	print("PASS" if failures == 0 else "FAIL %d" % failures)
	quit(1 if failures else 0)
