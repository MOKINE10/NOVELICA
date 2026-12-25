extends SceneTree

const Playback = preload("res://Core/Segment/SegmentPlayback.gd")
const State = preload("res://Core/Audio/AudioState.gd")
const Plan = preload("res://Core/Audio/AudioPlan.gd")
const Parser = preload("res://Core/Text/ScenarioParser.gd")
var failures := 0

func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)

func near(a: float, b: float) -> bool: return absf(a - b) < 0.00001

func _initialize() -> void:
	check_segment()
	check_audio()
	check_files()
	print("Core skip ", "PASS" if failures == 0 else "FAIL")
	quit(0 if failures == 0 else 1)

func segment(skips: Array) -> Dictionary:
	var objects := []
	for i in skips.size(): objects.append({"label": "V%d" % i, "layer": i, "skip": skips[i]})
	return {"segment_id": "s", "blocks": [{"block_id": "a", "objects": objects, "fixed_speed": true}, {"block_id": "b", "objects": []}]}

func drain(core: RefCounted) -> Array:
	var commands := []
	for i in 20:
		var command: Dictionary = core.next_command()
		if command.is_empty(): break
		commands.append(command)
		core.acknowledge(command.token, 10.0)
	return commands

func started(skips: Array, variables := {}, time := 1.0) -> RefCounted:
	var core := Playback.new()
	core.variables = variables
	check(core.start(segment(skips)), "Start " + core.last_error)
	drain(core)
	core.begin_frame(time)
	drain(core)
	return core

func check_segment() -> void:
	check(not started([""]).can_skip() and started(["true"]).can_skip() and not started([]).can_skip(), "Off, On and no video")
	check(not started(["true", ""]).can_skip() and started(["true", "true"]).can_skip(), "Every video has to allow it")
	check(not started(["true"], {}, 0.49).can_skip() and started(["true"], {}, 0.5).can_skip(), "Not at once")
	var values := {}
	var core := started(["seen"], values)
	check(not core.can_skip() and not core.skip(), "Not before the variable is set")
	values.seen = true
	check(core.can_skip() and core.skip() and not core.skip(), "Skip once")
	core.begin_frame(0.25)
	var commands := drain(core)
	check(commands[0].skipped and near(commands[0].delta, 9.0) and near(commands[0].cut_from, 0.0), "Leave the Block %s" % commands[0])
	check(core.current_index == 1 and near(core.elapsed, 10.25) and near(core.total_elapsed, 1.25), "The rest takes no time %f" % core.total_elapsed)
	check(not core.can_skip(), "The next Block has no video")
	core.start(segment(["true"]))
	check(not core.can_skip(), "Nothing is left from before")
	check(not Playback.new().start(segment(["seen =="])), "Refuse a broken condition")

func track(state: RefCounted, asset: String) -> Dictionary:
	for item in state.tracks.values():
		if item.asset == asset: return item
	return {}

func check_audio() -> void:
	var blocks := [{"id": "z", "hold_start": 1.0, "wait": 0.0}, {"id": "a", "hold_start": 60.0, "wait": 0.0}, {"id": "b", "hold_start": 5.0, "wait": 0.0}]
	var operations := [
		{"block_id": "z", "track": "BGM", "asset": "bgm"},
		{"block_id": "z", "track": "SE", "channel": 1, "asset": "before"},
		{"block_id": "a", "track": "SE", "channel": 2, "asset": "during", "offset": 0.5},
		{"block_id": "a", "track": "SE", "channel": 3, "asset": "late", "offset": 20.0},
		{"block_id": "a", "track": "Voice", "asset": "voice", "offset": 0.0},
		{"block_id": "b", "track": "Voice", "channel": 1, "asset": "next", "offset": -0.4}]
	for i in operations.size(): operations[i] = {"action": "Play", "offset": 0.0}.merged(operations[i], true)
	var made: Dictionary = Plan.build(blocks, operations, {"bgm": 50.0, "before": 30.0, "during": 30.0, "late": 5.0, "voice": 30.0, "next": 3.0})
	check(made.errors.is_empty(), "Plan " + str(made.errors))
	for cut in [1.0, -1.0]:
		var state := State.new()
		state.start(made)
		state.advance_to(3.0)
		state.skip_to(61.0, cut)
		check(near(track(state, "bgm").get("position", -1.0), 3.0), "Music goes on from where it is %s" % track(state, "bgm"))
		check(near(track(state, "before").get("position", -1.0), 3.0), "An earlier effect rings out")
		check(track(state, "during").is_empty() == (cut >= 0.0), "Effects of the video end with it")
		check(track(state, "late").is_empty() and track(state, "voice").is_empty(), "Nothing else of the Block")
		check(near(track(state, "next").get("position", -1.0), 0.0), "The next voice starts from its head")
		state.advance_to(62.0)
		check(near(track(state, "next").position, 1.0) and near(track(state, "bgm").position, 4.0), "Everything goes on")
	var late := State.new()
	late.start(made)
	late.advance_to(60.8)
	late.skip_to(61.0, 1.0)
	check(near(track(late, "next").get("position", -1.0), 0.2), "A voice which already leads into the next Block stays")

func operations_of(text: String) -> Dictionary:
	var parser := Parser.new()
	var found := parser.parse("[Segment s]\n[Block a]\n[O Movie] [Type]Video [Video]Motion " + text + "\n", "t")
	if not parser.error.is_empty(): return {"error": parser.error}
	var result := {}
	for item in found[0].blocks[0].items[0].operations:
		if item.has("key"): result[item.key] = item.value
	return result

func check_files() -> void:
	check(operations_of("[Skip]true").skip == "On" and operations_of("[Skip]False").skip == "Off", "Fixed values")
	var found := operations_of('[Skip]"count > 0 and lang == \\"ja\\""')
	check(found.get("skip") == "Condition" and found.get("skip_condition") == 'count > 0 and lang == "ja"', "Condition %s" % found)
	check(operations_of("[Skip]count > 0").get("skip_condition") == "count > 0", "Without quotes")
	check(operations_of("[Skip]").has("error") and operations_of("[Skip]count >").has("error"), "Refuse mistakes")
	var parser := Parser.new()
	parser.parse("[Segment s]\n[Block a]\n[O A] [Type]Img [Skip]true\n", "t")
	check(not parser.error.is_empty(), "Only for videos")
