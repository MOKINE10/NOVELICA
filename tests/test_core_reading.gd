extends SceneTree

const Inline = preload("res://Core/Text/InlineText.gd")
const Typing = preload("res://Core/Text/Typing.gd")
const Reading = preload("res://Core/Text/Reading.gd")
const Playback = preload("res://Core/Segment/SegmentPlayback.gd")
const State = preload("res://Core/Audio/AudioState.gd")
const Plan = preload("res://Core/Audio/AudioPlan.gd")
const Parser = preload("res://Core/Text/ScenarioParser.gd")
const Manifest = preload("res://Core/Text/BookManifest.gd")
var failures := 0

func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)

func plan(text: String, speed := 10.0, share := 1.0) -> Dictionary:
	return Typing.schedule(Inline.parse(text, {}), speed, share)

func near(a: float, b: float) -> bool: return absf(a - b) < 0.00001

func _initialize() -> void:
	check_typing()
	check_reading()
	check_segment()
	check_audio()
	check_files()
	print("Core reading ", "PASS" if failures == 0 else "FAIL")
	quit(0 if failures == 0 else 1)

func check_typing() -> void:
	var simple := plan("あいう\nえ")
	check(near(Typing.duration(simple), 0.4), "A line break takes no time")
	check(Typing.shown(simple, 0.0) == 0 and Typing.shown(simple, 0.1) == 1 and Typing.shown(simple, 0.3) == 4 and Typing.shown(simple, 9.0) == 5, "Characters appear one by one")
	check(near(Typing.duration(plan("あい", 10.0, 0.5)), 0.4), "Share of the window")
	check(near(Typing.duration(plan("あ[speed=200%]いう[/speed]え", 10.0, 0.5)), 0.5), "A tag replaces the share of the window")
	check(near(Typing.duration(plan("あ[nowait]いう[/nowait]え")), 0.2), "A part at once")
	check(Typing.duration(plan("あいう", 0.0)) == 0.0 and Typing.shown(plan("あいう", 0.0), 0.0) == 3, "Speed 0 shows everything")
	check(Typing.duration(plan("")) == 0.0, "No text")
	check(Inline.plain("あ[click]い", {}) == "あ[click]い", "A click has its own Segment, so this is no tag any more")
	check(Inline.plain("[speed=50%]あ[/speed][nowait]い[/nowait]", {}) == "あい", "Tags are never shown")
	check(Inline.plain("[speed=0%]あ[/speed]", {}) != "あ", "An impossible speed stays visible as a mistake")
	check(not Inline.valid_name("nowait") and not Inline.valid_name("speed"), "Names of tags are taken")
	check(Inline.opens_text("[speed=50%]あ[/speed]") and Inline.opens_text("[nowait]あ[/nowait]"), "Tags open a line of text")

func check_reading() -> void:
	var reading := Reading.new()
	check(not reading.active() and not reading.finish() and reading.complete(), "Nothing to read")
	reading.start([{"start": 0.5, "plan": plan("あいうえお")}])
	reading.advance(0.4, 0.4)
	check(not reading.finish() and reading.shown(0) == 0 and not reading.complete(), "It has not appeared")
	reading.advance(0.6, 0.2)
	check(reading.shown(0) == 1 and not reading.complete(), "Starts with its text")
	check(reading.finish() and reading.shown(0) == 5 and reading.complete() and not reading.finish(), "All at once")
	reading.start([{"start": 0.0, "plan": plan("あい")}, {"start": 0.0, "plan": plan("あいうえ")}])
	reading.advance(0.2, 0.2)
	check(reading.shown(0) == 2 and reading.shown(1) == 2 and not reading.complete(), "The longer one decides")
	reading.advance(0.4, 0.2)
	check(reading.complete(), "Both")
	reading.start([{"start": 0.0, "plan": plan("あいう")}])
	reading.advance(0.2, 0.2)
	reading.replace([{"start": 0.0, "plan": plan("abcdefgh")}])
	check(reading.shown(0) == 8 and reading.complete(), "Another language shows the whole text")
	# In a hurry
	reading.start([{"start": 0.5, "plan": plan("あいう")}])
	reading.hurried = true
	reading.advance(0.4, 0.4)
	check(reading.shown(0) == 0 and not reading.complete(), "In a hurry it still appears in its time")
	reading.advance(0.5, 0.1)
	check(reading.shown(0) == 3 and reading.complete(), "Then at once")
	reading.hurried = false
	reading.start([{"start": 0.0, "plan": plan("あいう")}])
	reading.advance(0.1, 0.1)
	check(reading.shown(0) == 1, "Typed again")

# A Segment which is read by clicks. Every Block lasts one second. The last one
# types five characters in half a second and has other effects for 0.2 seconds.
func segment(count: int, videos: Array = []) -> Dictionary:
	var blocks := []
	for i in count:
		blocks.append({"block_id": "b%d" % i, "objects": [{"label": "Main", "layer": 20}]})
		if i in videos: blocks[i].objects.append({"label": "Movie", "layer": 1, "skip": ""})
	blocks.back().merge({"hold": true, "read": true})
	return {"segment_id": "s", "blocks": blocks, "click": true}

func drain(core: RefCounted, data: Dictionary, settled := 0.2) -> Array:
	var kinds := []
	for i in 100:
		var command: Dictionary = core.next_command()
		if command.is_empty(): return kinds
		kinds.append(command)
		match command.kind:
			"start_block": core.acknowledge(command.token, 1.0, [{"start": 0.0, "plan": plan("あいうえお")}] if data.blocks[command.index].get("read", false) else [], settled)
			"advance_block": core.acknowledge(command.token)
	check(false, "Too many commands")
	return kinds

func step(core: RefCounted, data: Dictionary, delta: float, settled := 0.2) -> Array:
	core.begin_frame(delta)
	return drain(core, data, settled)

func check_segment() -> void:
	var data := segment(3)
	var core := Playback.new()
	check(core.start(data), "Start " + core.last_error)
	drain(core, data)
	step(core, data, 1.4)
	check(core.current_index == 1 and near(core.elapsed, 1.4) and not core.waiting_for_click(), "Blocks go by time, however many there are")
	step(core, data, 0.9)
	check(core.current_index == 2 and core.reading.shown(0) == 3 and not core.waiting_for_click(), "The last one types")
	core.next_rate = 2.0
	step(core, data, 5.0)
	check(near(core.elapsed, 3.0) and core.elapsed < 3.0 and near(core.total_elapsed, 7.3) and core.waiting_for_click(), "And waits before its end")
	check(core.click() and not core.click(), "Leave once")
	step(core, data, 0.1)
	check(core.completed and near(core.total_elapsed, 7.3), "It takes no time")
	# A click on the way
	core.start(data)
	drain(core, data)
	step(core, data, 0.25)
	check(core.current_index == 0 and near(core.elapsed, 0.5) and near(core.total_elapsed, 0.25), "The playback speed %f" % core.elapsed)
	check(core.click() and not core.click(), "Once is enough")
	var commands := step(core, data, 0.1)
	check(core.current_index == 2 and near(core.elapsed, 3.0) and core.reading.shown(0) == 5 and core.waiting_for_click(), "To the end of the Segment")
	check(near(core.total_elapsed, 0.35) and commands.filter(func(command): return command.get("hurried", false)).size() == 3, "The time in between is not spent %f" % core.total_elapsed)
	check(commands.filter(func(command): return command.kind == "start_block").map(func(command): return command.index) == [1, 2], "Through all Blocks")
	check(core.click() and step(core, data, 0.0).size() > 0 and core.completed, "The next one leaves")
	# Read before the time to type, which the timeline knows, is over
	core.next_rate = 1.0
	core.start(segment(1))
	drain(core, segment(1))
	step(core, segment(1), 0.5)
	check(core.elapsed < 0.6 and core.waiting_for_click(), "Nothing more comes, so the first click leaves")
	core.start(segment(1))
	drain(core, segment(1), 0.8)
	step(core, segment(1), 0.5)
	check(core.reading.complete() and not core.waiting_for_click() and core.click(), "An effect goes on")
	step(core, segment(1), 0.0)
	check(near(core.elapsed, 1.0) and core.waiting_for_click(), "Now it is over")
	# In a hurry the effects are not waited for
	core.start(segment(1))
	core.reading.hurried = true
	drain(core, segment(1), 0.8)
	check(core.waiting_for_click(), "One click for every Segment")
	core.reading.hurried = false
	# Videos
	data = segment(3, [1])
	core.start(data)
	drain(core, data)
	core.click()
	step(core, data, 0.3)
	check(core.current_index == 1 and near(core.elapsed, 1.3), "A click for the text before does not pass over a video")
	check(not core.click() and not core.can_skip(), "Nor does one in it")
	data = segment(1, [0])
	core.start(data)
	drain(core, data, 5.0)
	step(core, data, 0.1)
	check(core.click() and core.reading.shown(0) == 5 and near(core.elapsed, 0.1) and core.waiting_for_click(), "Next to a video only the text is completed")
	# Without a text it waits as well
	data = segment(2)
	data.blocks[1].erase("read")
	core.start(data)
	drain(core, data)
	step(core, data, 9.0)
	check(core.current_index == 1 and core.waiting_for_click(), "Every such Segment ends with a click")
	core.stop()
	check(not core.click() and not core.waiting_for_click(), "Stop ends the reading")
	# Steps of any size lead to the same state.
	data = segment(3)
	for size in [0.01, 0.05, 0.5]:
		core.start(data)
		drain(core, data)
		for i in roundi(4.0 / size): step(core, data, size)
		check(near(core.total_elapsed, 4.0) and core.waiting_for_click(), "Frames of %s" % size)

func check_audio() -> void:
	var blocks := [{"id": "a", "hold_start": 0.9, "wait": 0.1, "click": true}, {"id": "b", "hold_start": 1.0, "wait": 0.0}]
	var operations := [
		{"track": "BGM", "action": "Play", "asset": "bgm"},
		{"track": "Voice", "action": "Play", "asset": "voice"},
		{"track": "SE", "action": "Play", "asset": "late", "offset": 0.8},
		{"track": "Voice", "channel": 1, "action": "Play", "asset": "early", "block_id": "b", "offset": -0.4}]
	for i in operations.size(): operations[i] = operations[i].merged({"block_id": "a", "offset": 0.0})
	var made: Dictionary = Plan.build(blocks, operations, {"bgm": 30.0, "voice": 30.0, "late": 5.0, "early": 5.0})
	check(made.errors.is_empty() and made.blocks[0].click, "Plan " + str(made.errors))
	var early: Array = made.events.filter(func(event): return event.asset == "early")
	check(early.size() == 1 and near(early[0].at, 1.0), "Nothing of the next Block sounds before the click")
	var state := State.new()
	state.start(made)
	state.advance_to(0.5)
	state.hold(3.0)
	check(near(state.tracks.values().filter(func(track): return track.asset == "bgm")[0].position, 3.5), "Music goes on while waiting")
	check(state.tracks.values().any(func(track): return track.asset == "voice"), "The voice may finish while waiting")
	state.skip_to(0.95, -1.0, true)
	check(state.tracks.values().any(func(track): return track.asset == "voice") and not state.tracks.values().any(func(track): return track.asset == "late"), "At the end of the Segment the voice goes on")
	state.skip_to(1.0)
	check(not state.tracks.values().any(func(track): return track.asset in ["voice", "late"]), "Leaving stops the voice and leaves out what did not start")
	check(state.tracks.values().any(func(track): return track.asset == "bgm") and state.tracks.values().any(func(track): return track.asset == "early"), "The next Block begins with its sounds")

func check_files() -> void:
	var parser := Parser.new()
	var found := parser.parse("[Segment s]\n[Block a]\n[太郎]\n[W Main] [Append]NewLine\nあ\n[/W]\n", "t")
	check(parser.error.is_empty() and found[0].blocks[0].items[0].operations.any(func(item): return item.get("key") == "append" and item.value == "New Line"), "Read Append " + parser.error)
	parser.parse("[Segment s]\n[Block a]\n[W Main] [Append]Later\nあ\n[/W]\n", "t")
	check(not parser.error.is_empty(), "Refuse an unknown Append")
	parser.parse("[Segment s]\n[Block a]\n[O Note] [Type]Text [Append]NewLine\n", "t")
	check(not parser.error.is_empty(), "Append needs a window")
	parser = Parser.new()
	found = parser.parse("[Segment s]\n[Block a]\nあ\n[nowait]い[/nowait]\n", "t", {"Main": {}})
	check(parser.error.is_empty() and found[0].blocks[0].items[0].text == "あ\n[nowait]い[/nowait]", "A tag inside the short form " + parser.error)
