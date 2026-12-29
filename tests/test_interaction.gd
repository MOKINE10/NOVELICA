extends SceneTree

const Book = preload("res://Runtime/Godot/Book/Book.gd")
const Section = preload("res://Runtime/Godot/Book/Section.gd")
const Segment = preload("res://Runtime/Godot/Book/Segment.gd")
const Group = preload("res://Runtime/Godot/Book/Group.gd")
const Route = preload("res://Runtime/Godot/Book/Route.gd")
const Block = preload("res://Runtime/Godot/Block/Block.gd")
const Text = preload("res://Runtime/Godot/Text/BookText.gd")
const Formula = preload("res://Core/Interaction/Formula.gd")
const Steps = preload("res://Core/Interaction/Functions.gd")
var failures := 0

func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)

func _initialize() -> void: call_deferred("run")

func add(parent: Node, id: String, duration := 1.0) -> Segment:
	var segment := Segment.new()
	segment.segment_id = id
	var block := Block.new()
	block.wait = duration
	segment.add_child(block)
	parent.add_child(segment)
	return segment

func route(group: Node, title: String, condition := "") -> Route:
	var child := Route.new()
	child.name = title
	child.condition = condition
	group.add_child(child)
	return child

func jump(id: String, priority := false, fallback := "") -> Dictionary:
	return {"action":"Set Next Segment","segment_id":id,"jump_priority":priority,"fallback":fallback}

func fixture() -> Book:
	var book := Book.new()
	var section := Section.new()
	section.name = "Start"
	book.add_child(section)
	book.first_section_id = section.section_id
	add(section, "intro")
	var group := Group.new()
	group.name = "Decision"
	section.add_child(group)
	var a := route(group, "First", "score >= 2")
	add(a, "a")
	var inner := Group.new()
	inner.name = "Nested"
	a.add_child(inner)
	add(route(inner, "Yes", "chosen"), "inner")
	add(route(inner, "No"), "else")
	var b := route(group, "Second")
	add(b, "b")
	add(section, "join")
	add(section, "last")
	var other := Section.new()
	other.name = "Other"
	book.add_child(other)
	add(other, "other")
	root.add_child(book)
	book.set_process(false)
	return book

func run() -> void:
	await check_group_names()
	check(Formula.new('ready and (x + 1 >= 3) and name == "藍"').matches({"x": 2, "ready":true, "name":"藍"}), "Expression language")
	for bad in ["load(1)", "x.call()", "self.queue_free()", "x[1]", "foo = 1", "1 +"]:
		check(not Formula.new(bad).error.is_empty(), "Reject " + bad)
	var book := fixture()
	var section := book.get_sections()[0]
	var intro := section.get_segments()[0]
	var text := NovelicaBlockEntry.new()
	text.kind = "main_text"
	text.text = "Click to continue"
	intro.get_blocks()[0].objects = [text]
	intro.on_start = [{"action":"Send Message","message":"start","payload":'{"id":3}'}, {"action":"Wait Timer","seconds":0.5}, {"action":"Update Variable","variable":"score","expression":"1 + 1"}]
	intro.on_end = [Steps.create("Wait Click"), {"action":"Wait Until","expression":"chosen"}]
	var messages := []
	book.game_message.connect(func(key, data): messages.append([key, data.id]))
	check(book.play(), "Start " + book.last_error)
	book.advance(0.25)
	check(section.seek_count() == 5 and intro.current_index == -1 and intro.playing, "Placeholder and start timer")
	check(not book.seek_segment(1) and book.playing and intro.playing, "Deny sealed seek")
	book.advance(1.25)
	check(intro.waiting.get("action") == "Wait Click" and messages.size() == 1 and messages[0][1] == 3, "Wait after exact timer and play time, one message")
	var ui := book.get_ui_layer()
	ui._request_seek(4)
	await process_frame
	await process_frame
	check(ui.seek_bar.value == 0 and intro.playing and messages.size() == 1, "Slider snaps back")
	var click := InputEventMouseButton.new()
	click.pressed = true
	click.button_index = MOUSE_BUTTON_LEFT
	click.position = Vector2(10,10)
	root.push_input(click)
	book.advance(0.1)
	check(intro.waiting.get("action") == "Wait Until", "Click passes through Main Text and releases one gate")
	book.variables.chosen = true
	book.advance(0.1)
	check(section.get_current_segment().segment_id == "a" and section.routes.prefix == [0,1], "First true Route, still sealed inner")
	book.advance(1)
	check(section.get_current_segment().segment_id == "inner" and section.routes.prefix == [0,1,2,5,6], "Nested route")
	book.variables.score = 0
	book.variables.chosen = false
	check(book.seek_segment(1) and section.get_current_segment().segment_id == "a", "Rewind retains path")
	book.advance(1.1)
	check(section.get_current_segment().segment_id == "inner" and messages.size() == 1, "No skipped side effects")
	book.advance(1.0)
	check(section.get_current_segment().segment_id == "join" and section.routes.head(4) == 3, "Independent join")
	var io := Text.new()
	var files := io.export_files(book)
	check(io.error.is_empty(), "Export " + io.error)
	if files.has("Start.txt"):
		var loaded = io.import_files(files)
		check(loaded != null, "Import " + io.error)
		if loaded != null:
			check(loaded.get_node("Start/Group1 Decision/First/Group1 Nested/Yes").condition == "chosen", "Nested condition")
			check(loaded.get_sections()[0].get_segments()[0].on_end == intro.on_end, "Functions in Book.json")
			check(io.export_files(loaded)["Start.txt"] == files["Start.txt"], "Stable TXT structure")
			loaded.free()
	book.free()

	for priority in [false, true]:
		book = fixture()
		section = book.get_sections()[0]
		section.get_segments()[4].on_end = [jump("inner", priority, "last")]
		check(book.play(), "Jump start")
		book.advance(2.05)
		check(section.get_current_segment().segment_id == ("inner" if priority else "last"), "Priority / fallback")
		book.free()

	book = fixture()
	section = book.get_sections()[0]
	section.get_segments()[0].on_start = [jump("join")]
	section.get_segments()[5].on_end = [jump("unknown")]
	section.get_segments()[6].on_end = [jump("other")]
	book.play()
	book.advance(1.0)
	check(section.get_current_segment().segment_id == "join" and section.routes.positions == [0,3,4], "Jump over sealed Group leaves gap")
	check(section.routes.at_position(1) == -1 and section.routes.at_position(4) == 2, "Skipped ticks locked")
	check(not book.seek_segment(1) and book.seek_segment(3), "Public seek uses visible ticks")
	book.advance(1.0)
	check(section.get_current_segment().segment_id == "last", "Missing target skipped")
	book.advance(1.0)
	check(book.get_current_section().name == "Other" and book.playing, "Cross Section jump")
	book.free()

	book = fixture()
	section = book.get_sections()[0]
	intro = section.get_segments()[0]
	intro.on_start = [Steps.create("Wait Button")]
	book.play()
	var event := InputEventAction.new()
	event.action = "ui_accept"
	event.pressed = true
	root.push_input(event)
	book.advance(1.1)
	check(section.get_current_segment().segment_id == "b" and section.seek_count() == 4, "Input action, fallback Route and shorter length")
	book.free()
	book = fixture()
	intro = book.get_sections()[0].get_segments()[0]
	intro.get_blocks()[0].wait = 0
	intro.on_end = [jump("intro")]
	book.play()
	check(not book.playing and book.last_error.contains("cycle"), "Detect zero-time jumps")
	book.free()
	book = fixture()
	section = book.get_sections()[0]
	intro = section.get_segments()[0]
	var button := Button.new()
	button.name = "Continue"
	book.get_ui_layer().ui_root.add_child(button)
	intro.on_end = [{"action":"Wait Button","button":"Continue"}]
	var choice = section.get_node("Group1 Decision")
	choice.get_node("Second").condition = "allowed"
	choice.seek_length_mode = "Fixed"
	choice.fixed_length = 9
	await process_frame
	await process_frame
	book.play()
	book.advance(1.1)
	check(section.seek_count() == 12 and intro.waiting.get("button") == "Continue", "Fixed length and custom button")
	button.pressed.emit()
	book.advance(1.0)
	check(intro.completed and section.playing and section.current_index == 0, "Wait when no Route matches")
	book.variables.allowed = true
	book.advance(0.1)
	check(section.get_current_segment().segment_id == "b", "Reevaluate pending branch")
	book.free()

	book = fixture()
	section = book.get_sections()[0]
	var b := section.get_segments()[4]
	var hide := preload("res://Runtime/Godot/UI/UiControl.gd").new()
	hide.action = hide.Action.HIDE
	b.get_blocks()[0].ui_controls.assign([hide])
	var music := preload("res://Core/Audio/AudioPlan.gd").create("BGM", "Play")
	music.asset = "res://Assets/Audio/Chime.wav"
	b.audio_controls = [music]
	section.get_segments()[0].audio_controls = [music.merged({"track":"Ambient"}, true)]
	section.get_segments()[1].on_end = [Steps.create("Ambient Stop")]
	book.play()
	book.advance(1.1)
	check(not book.get_ui_layer().seek_bar.visible and not book.audio_session.players.is_empty(), "Route effects")
	book.advance(1.9)
	check(section.get_current_segment() == b and b.visible and section.fading_out(), "Hold last frame during default exit fade")
	check(is_equal_approx(book.audio_session.clock.tracks.BGM.volume, 0.5), "Default two-second fade")
	book.advance(1.0)
	check(book.get_ui_layer().seek_bar.visible and book.audio_session.players.is_empty(), "Join resets UI and audio")
	check(book.seek_segment(1) and not book.get_ui_layer().seek_bar.visible, "Rewind into route")
	check(book.audio_session.clock.tracks.has("Ambient"), "Stop on the other Route is not replayed")
	check(book.seek_segment(3) and book.get_ui_layer().seek_bar.visible and book.audio_session.players.is_empty(), "Seek past join excludes earlier effects")
	book.free()

	book = fixture()
	section = book.get_sections()[0]
	intro = section.get_segments()[0]
	intro.on_start = [Steps.create("Send Message"), Steps.create("Update Variable")]
	book.game_message.connect(func(_key, _payload): book.stop())
	book.play()
	check(not book.playing and not book.variables.has("ready"), "Stop on game message cancels stale functions")
	book.free()

	book = fixture()
	section = book.get_sections()[0]
	intro = section.get_segments()[0]
	b = section.get_segments()[4]
	b.on_start = [Steps.create("Wait Click")]
	book.play()
	book.advance(1.1)
	check(intro.is_visible_in_tree() and b.current_index == -1, "Keep frame during next On Start wait")
	b.accept_input()
	book.advance(0.1)
	check(not intro.visible and b.get_current_block().visible, "Release previous frame")
	book.free()
	await check_group_exit(music)
	# Let the audio mixer release stopped WAV playbacks before teardown.
	await create_timer(0.15).timeout
	print("Interaction ", "PASS" if failures == 0 else "FAIL")
	quit(0 if failures == 0 else 1)

func check_group_names() -> void:
	var book := fixture()
	var section := book.get_sections()[0]
	var first := section.get_node("Group1 Decision") as Group
	check(first.label == "Decision", "Use legacy Group name as label")
	var second := Group.new()
	second.label = "Decision"
	add(route(second, "Again"), "again")
	section.add_child(second)
	await process_frame
	check(second.name == "Group2 Decision" and section.has_node("Segment3"), "Group count ignores Segments")
	section.move_child(second, 0)
	await process_frame
	check(second.name == "Group1 Decision" and first.name == "Group2 Decision", "Swap duplicate labels")
	check(first.has_node("First/Group1 Nested"), "Inner Route starts a new sequence")
	second.name = "Group9 分岐 A"
	await process_frame
	check(second.label == "分岐 A" and second.name == "Group1 分岐 A", "Manual rename preserves only the label")
	second.label = ""
	await process_frame
	check(second.name == "Group1", "Remove a label")
	second.free()
	await process_frame
	check(first.name == "Group1 Decision", "Close numbering gap after deletion")
	book.free()

func check_group_exit(music: Dictionary) -> void:
	var book := fixture()
	var section := book.get_sections()[0]
	var group = section.get_node("Group1 Decision")
	group.bgm_fade_out = 0.5
	group.ambient_fade_out = 1.5
	var ambient := music.duplicate()
	ambient.track = "Ambient"
	var b := section.get_segments()[4]
	b.audio_controls = [music, ambient]
	await process_frame
	await process_frame
	var io := Text.new()
	var files := io.export_files(book)
	var loaded = io.import_files(files)
	check(loaded != null and loaded.get_node("Start/Group1 Decision").ambient_fade_out == 1.5 and loaded.get_node("Start/Group1 Decision").bgm_fade_out == 0.5, "Group fade TXT roundtrip " + io.error)
	if loaded != null: loaded.free()
	book.play()
	book.advance(2.25)
	var sound = book.audio_session
	check(section.fading_out() and sound.players.size() == 2 and is_equal_approx(sound.players.BGM.node.volume_linear, 0.5), "Parallel exit volumes")
	book.advance(0.5)
	check(not sound.players.has("BGM") and is_equal_approx(sound.players.Ambient.node.volume_linear, 0.5), "Shorter track stops first")
	book.advance(1.0)
	check(section.get_current_segment().segment_id == "join" and is_equal_approx(section.get_current_segment().elapsed, 0.25), "Carry leftover time into join")
	book.seek_segment(1)
	book.advance(1.2)
	check(section.fading_out() and book.seek_segment(2) and book.audio_session.players.is_empty(), "User seek cancels fade")
	b.on_end = [jump("other")]
	book.play()
	book.advance(2.5)
	check(section.fading_out() and book.get_current_section() == section, "Wait before leaving Group through author jump")
	book.advance(1.0)
	check(book.get_current_section().name == "Other" and book.audio_session == null, "Jump after fade")
	book.free()

	book = fixture()
	section = book.get_sections()[0]
	book.variables.merge({"score": 2, "chosen": true})
	section.get_node("Group1 Decision/First/Group1 Nested").bgm_fade_out = 0.5
	section.get_segments()[2].audio_controls = [music]
	await process_frame
	await process_frame
	book.play()
	book.advance(3.5)
	check(section.get_current_segment().segment_id == "join", "Nested end only waits for the inner fade")
	book.free()

	book = fixture()
	section = book.get_sections()[0]
	section.get_segments()[4].audio_controls = [music]
	section.get_segments().back().free()
	section.get_segments().back().free()
	await process_frame
	await process_frame
	book.play()
	book.advance(3.0)
	check(not book.completed and section.fading_out(), "Hold last Group at Section end")
	book.advance(1.0)
	check(book.completed, "Finish after exit fade")
	section.get_node("Group1 Decision").bgm_fade_out = 0.0
	await process_frame
	await process_frame
	book.play()
	book.advance(2.0)
	check(book.completed, "Zero fade stops immediately")
	book.free()
