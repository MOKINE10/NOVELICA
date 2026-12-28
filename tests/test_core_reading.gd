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
	check(near(Typing.duration(simple), 0.4) and simple.stops == [5], "A line break takes no time")
	check(Typing.shown(simple, 0.0) == 0 and Typing.shown(simple, 0.1) == 1 and Typing.shown(simple, 0.3) == 4 and Typing.shown(simple, 9.0) == 5, "Characters appear one by one")
	check(near(Typing.duration(plan("あい", 10.0, 0.5)), 0.4), "Share of the window")
	check(near(Typing.duration(plan("あ[speed=200%]いう[/speed]え", 10.0, 0.5)), 0.5), "A tag replaces the share of the window")
	check(near(Typing.duration(plan("あ[nowait]いう[/nowait]え")), 0.2), "A part at once")
	check(Typing.duration(plan("あいう", 0.0)) == 0.0 and Typing.shown(plan("あいう", 0.0), 0.0) == 3, "Speed 0 shows everything")
	check(Typing.duration(plan("")) == 0.0 and plan("").stops == [0], "No text")
	check(plan("あ[click]い[click][click]う").stops == [1, 2, 3], "Stops, and repeated ones only once")
	check(plan("[click]あ").stops == [1] and plan("あ[click]").stops == [1] and plan("あ[click]\n ").stops == [3], "No stop without anything new to read")
	check(Inline.plain("あ[click]い", {}) == "あい" and Inline.plain("[speed=50%]あ[/speed][nowait]い[/nowait]", {}) == "あい", "Tags are never shown")
	check(Inline.plain("[speed=0%]あ[/speed]", {}) != "あ", "An impossible speed stays visible as a mistake")
	check(not Inline.valid_name("click") and not Inline.valid_name("nowait") and not Inline.valid_name("speed"), "Names of tags are taken")
	check(Inline.opens_text("[click]つづき") and Inline.opens_text("[speed=50%]あ[/speed]") and Inline.opens_text("[nowait]あ[/nowait]"), "Tags open a line of text")

func check_reading() -> void:
	var reading := Reading.new()
	check(not reading.active() and reading.click() == Reading.NOTHING, "Nothing to read")
	reading.start([{"start": 0.5, "plan": plan("あいう[click]えお")}])
	reading.advance(0.4, 0.4)
	check(reading.click() == Reading.NOTHING and reading.shown(0) == 0, "A text which has not appeared is never skipped")
	reading.advance(0.6, 0.2)
	check(reading.shown(0) == 1 and not reading.waiting(), "Starts with its text")
	check(reading.click() == Reading.COMPLETED and reading.shown(0) == 3 and reading.waiting(), "A click completes the part")
	reading.advance(5.0, 4.4)
	check(reading.shown(0) == 3, "Stay at the stop")
	check(reading.click() == Reading.CONTINUED and not reading.waiting(), "Go on after the stop")
	reading.advance(5.1, 0.1)
	check(reading.shown(0) == 4, "Continue without a jump")
	reading.advance(9.0, 3.9)
	check(reading.shown(0) == 5 and reading.waiting() and reading.click() == Reading.LEFT, "Leave after the last part")
	reading.start([{"start": 0.0, "plan": plan("あい")}, {"start": 0.0, "plan": plan("あいうえ[click]お")}])
	reading.advance(0.2, 0.2)
	check(reading.shown(0) == 2 and reading.shown(1) == 2 and not reading.waiting(), "Two texts at the same time")
	reading.click()
	check(reading.waiting() and reading.click() == Reading.CONTINUED and reading.click() == Reading.COMPLETED and reading.click() == Reading.LEFT, "The longer one decides")
	reading.start([{"start": 0.0, "plan": plan("あいう")}])
	reading.advance(0.2, 0.2)
	reading.replace([{"start": 0.0, "plan": plan("abcdefgh")}])
	check(reading.shown(0) == 8 and reading.waiting(), "Another language shows the whole part")
	# In a hurry
	reading.start([{"start": 0.5, "plan": plan("あいう[click]えお")}])
	reading.hurried = true
	reading.advance(0.4, 0.4)
	check(reading.shown(0) == 0 and not reading.waiting(), "In a hurry it still appears in its time")
	reading.advance(0.5, 0.1)
	check(reading.shown(0) == 3 and reading.waiting(), "Then at once, up to the stop")
	check(reading.click() == Reading.CONTINUED, "Every part has its click")
	reading.advance(0.5, 0.0)
	check(reading.shown(0) == 5 and reading.waiting(), "The next part at once")
	reading.hurried = false
	reading.start([{"start": 0.0, "plan": plan("あいう")}])
	reading.advance(0.1, 0.1)
	check(reading.shown(0) == 1, "Typed again")

func segment(click: Array) -> Dictionary:
	var blocks := []
	for i in click.size():
		blocks.append({"block_id": "b%d" % i, "objects": [{"label": "Main", "layer": 20}]})
		if click[i]: blocks[i].click = true
	return {"segment_id": "s", "blocks": blocks}

# Every Block lasts one second and types five characters in half a second.
func drain(core: RefCounted, data: Dictionary) -> Array:
	var kinds := []
	for i in 100:
		var command: Dictionary = core.next_command()
		if command.is_empty(): return kinds
		kinds.append(command)
		match command.kind:
			"start_block": core.acknowledge(command.token, 1.0, [{"start": 0.0, "plan": plan("あいうえお")}] if data.blocks[command.index].get("click", false) else [])
			"advance_block": core.acknowledge(command.token)
	check(false, "Too many commands")
	return kinds

func step(core: RefCounted, data: Dictionary, delta: float) -> Array:
	core.begin_frame(delta)
	return drain(core, data)

func check_segment() -> void:
	var data := segment([true, false, true])
	var core := Playback.new()
	check(core.start(data), "Start " + core.last_error)
	drain(core, data)
	check(not core.waiting_for_click(), "Typing")
	step(core, data, 0.3)
	check(core.reading.shown(0) == 3 and near(core.total_elapsed, 0.3), "Type along the clock")
	core.next_rate = 2.0
	step(core, data, 5.0)
	check(core.current_index == 0 and core.elapsed < 1.0 and near(core.elapsed, 1.0) and near(core.total_elapsed, 5.3) and core.waiting_for_click(), "Wait before the end of the Block")
	check(core.click() and not core.click() and core.current_index == 0, "Leave once")
	step(core, data, 0.4)
	check(core.current_index == 1 and near(core.elapsed, 1.8) and near(core.total_elapsed, 5.7), "Blocks without a click follow the playback speed %f %f" % [core.elapsed, core.total_elapsed])
	step(core, data, 0.2)
	check(core.current_index == 2 and near(core.total_elapsed, 5.9), "Reach the next click")
	core.next_rate = 1.0
	core.click()
	check(core.waiting_for_click() and core.current_index == 2, "Complete the text early")
	check(core.click(), "Leave early")
	var commands := step(core, data, 0.1)
	check(core.completed and near(core.elapsed, 3.0) and near(core.total_elapsed, 5.9) and commands.any(func(command): return command.get("skipped", false)), "The skipped rest takes no time %f" % core.total_elapsed)
	core.start(data)
	drain(core, data)
	core.stop()
	check(not core.click() and not core.waiting_for_click(), "Stop ends the reading")
	# Steps of any size lead to the same state.
	for size in [0.01, 0.05, 0.5]:
		core.start(data)
		drain(core, data)
		for i in roundi(2.0 / size): step(core, data, size)
		check(near(core.total_elapsed, 2.0) and core.waiting_for_click(), "Frames of %s" % size)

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
	found = parser.parse("[Segment s]\n[Block a]\nあ\n[click]い\n", "t", {"Main": {}})
	check(parser.error.is_empty() and found[0].blocks[0].items[0].text == "あ\n[click]い", "A click inside the short form " + parser.error)
