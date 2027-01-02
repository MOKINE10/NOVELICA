extends SceneTree

const Speed = preload("res://Core/Book/PlaybackSpeed.gd")
const Playback = preload("res://Core/Segment/SegmentPlayback.gd")
const Plan = preload("res://Core/Audio/AudioPlan.gd")
const State = preload("res://Core/Audio/AudioState.gd")
const Stretch = preload("res://Core/Audio/TimeStretch.gd")
const Routes = preload("res://Core/Interaction/Routes.gd")
const RATE := 22050
var failures := 0
var finished := 0

func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)

# Play through and return the real seconds until the end.
func run(rate: float, frame: float, fixed := false, gate := false) -> Dictionary:
	var core := Playback.new()
	core.next_rate = rate
	var blocks := [{"block_id": "a", "objects": []}, {"block_id": "b", "objects": []}]
	if fixed: blocks[0].fixed_speed = true
	var data := {"segment_id": "s", "blocks": blocks}
	if gate: data.on_end = [{"action": "Wait Timer", "seconds": 1.0}]
	check(core.start(data), "Start " + core.last_error)
	var frames := 0
	while true:
		while true:
			var command := core.next_command()
			if command.is_empty() or command.kind == "finished": break
			core.acknowledge(command.token, 1.2 if command.kind == "start_block" else 0.0)
		if not core.playing or frames > 10000: break
		core.begin_frame(frame)
		frames += 1
	return {"story": core.elapsed, "real": core.total_elapsed}

func check_time() -> void:
	check(Speed.rate(0) == 1.0 and Speed.rate(3) == 2.0 and is_equal_approx(Speed.rate(-3), 1 / 1.5) and Speed.rate(99) == 2.0, "Seven speeds")
	for level in range(-3, 4):
		for frame in [1.0 / 60, 1.0 / 144, 0.37, 9.0]:
			var result := run(Speed.rate(level), frame)
			check(is_equal_approx(result.story, 2.4), "Story time is the same at every speed")
			check(is_equal_approx(result.real, 2.4 * Speed.DURATIONS[level + 3]), "Real time is scaled, for any frame length")
	check(run(1.0, 0.1).real == run(1.0, 0.1).story, "No rounding at the authored speed")
	check(is_equal_approx(run(2.0, 0.1, true).real, 1.8), "Only the Block with a video keeps its speed")
	check(is_equal_approx(run(2.0, 0.1, false, true).real, 2.2), "Timers outside Blocks use real time")
	var core := Playback.new()
	core.start({"segment_id": "s", "blocks": [{"block_id": "a", "objects": []}, {"block_id": "b", "objects": []}]})
	core.acknowledge(core.next_command().token, 1.0)
	core.acknowledge(core.next_command().token)
	core.next_rate = 2.0
	core.begin_frame(0.5)
	core.acknowledge(core.next_command().token)
	check(core.rate == 1.0 and core.elapsed == 0.5, "A change waits for the next Block")
	core.begin_frame(0.75)
	core.acknowledge(core.next_command().token)
	core.acknowledge(core.next_command().token, 1.0)
	core.acknowledge(core.next_command().token)
	check(core.rate == 2.0 and is_equal_approx(core.elapsed, 1.5), "The rest of the frame runs at the new speed")
	finished += 1

func check_audio() -> void:
	var blocks := [{"id": "a", "hold_start": 4.0, "wait": 0.0}]
	var lengths := {"voice": 3.0, "se": 1.0, "music": 10.0}
	var plan := Plan.build(blocks, [
		{"track": "BGM", "action": "Play", "asset": "music", "fade_duration": 2.0},
		{"track": "Voice", "action": "Play", "asset": "voice", "offset": 1.0},
		{"track": "SE", "action": "Play", "asset": "se", "offset": 2.9},
		{"track": "SE", "action": "Play", "asset": "se", "channel": 1, "offset": 3.5}], lengths)
	var state := State.new()
	state.rate = 2.0
	state.start(plan)
	state.advance_to(2.0)
	check(is_equal_approx(state.tracks["Voice 0"].position, 1.0), "Voice follows the story")
	check(is_equal_approx(state.tracks.BGM.position, 1.0) and state.tracks.BGM.volume == 1.0, "Music keeps its own speed, its fade follows the story")
	state.advance_to(3.9)
	check(is_equal_approx(state.tracks["SE 0"].position, 0.5), "Effects start with the story and sound at their own speed")
	state.advance_to(4.0)
	check(not state.tracks.has("Voice 0") and not state.tracks.has("SE 1"), "Voice and an effect authored to be cut end with the Segment")
	check(state.tracks.has("SE 0") and state.tracks["SE 0"].ringing, "An effect which had enough time rings out")
	var serial: int = state.serial
	var next := Plan.build(blocks, [], lengths, {"BGM": state.tracks.BGM.duplicate()}, serial)
	next.initial.BGM.position = 4.0
	state.rate = 1.0
	state.start(next)
	check(is_equal_approx(state.tracks.BGM.position, 2.0) and state.tracks.BGM.serial == 1 and state.serial == serial, "Music goes on from what is heard")
	state.advance_to(0.4)
	check(state.tracks.has("SE 0"), "Still ringing")
	state.advance_to(0.6)
	check(not state.tracks.has("SE 0"), "Rings only once")
	var normal := State.new()
	normal.start(plan)
	normal.advance_to(4.0)
	check(normal.persistent_tracks().size() == 1 and normal.tracks.size() == 1, "The authored speed cuts as before")
	normal.start(next)
	check(is_equal_approx(normal.tracks.BGM.position, 4.0), "The authored speed uses the plan as before")
	finished += 1

func tone(seconds: float, hertz: float) -> PackedFloat32Array:
	var result := PackedFloat32Array()
	result.resize(int(seconds * RATE))
	for i in result.size():
		var t := i * hertz / RATE
		result[i] = 0.4 * sin(TAU * t) + 0.2 * sin(TAU * 2 * t + 1)
	return result

func hertz(samples: PackedFloat32Array) -> float:
	var crossings := 0
	var from := samples.size() / 5
	var to := samples.size() * 4 / 5
	for i in range(from, to):
		if samples[i - 1] < 0.0 and samples[i] >= 0.0: crossings += 1
	return crossings * float(RATE) / (to - from)

func check_stretch() -> void:
	var source := tone(0.8, 210)
	for level in [-3, -1, 2, 3]:
		var speed := Speed.rate(level)
		var result: Array = Stretch.stretch([source], RATE, speed)
		var output: PackedFloat32Array = result[0]
		check(output.size() == roundi(source.size() / speed), "Length at speed %d" % level)
		check(absf(hertz(output) - 210) < 6, "Pitch at speed %d is %.1f" % [level, hertz(output)])
		var power := 0.0
		for value in output: power += value * value
		check(absf(sqrt(power / output.size()) - 0.316) < 0.03, "Loudness at speed %d is %.3f" % [level, sqrt(power / output.size())])
	var quiet := PackedFloat32Array()
	for value in source: quiet.append(value * 0.25)
	var stereo: Array = Stretch.stretch([source, quiet], RATE, 2.0)
	var same := true
	for i in stereo[0].size(): same = same and absf(stereo[0][i] * 0.25 - stereo[1][i]) < 1e-5
	check(same, "Both channels are cut at the same places")
	check(Stretch.stretch([PackedFloat32Array()], RATE, 2.0).is_empty() and Stretch.stretch([source], RATE, 0.0).is_empty(), "Reject unusable input")
	check(Stretch.stretch([PackedFloat32Array([0.1, 0.2])], RATE, 0.5)[0].size() == 4, "Very short input")
	check(Stretch.stretch([source], RATE, 2.0, func(): return true).is_empty(), "Cancel")
	finished += 1

func check_routes() -> void:
	var routes := Routes.new()
	routes.build([{"kind": "segment", "index": 0},
		{"kind": "group", "mode": "Average", "name": "G", "length": 1},
		{"kind": "route", "condition": "", "name": "A"}, {"kind": "segment", "index": 1}, {"kind": "/route", "parent": 1},
		{"kind": "route", "condition": "", "name": "B"}, {"kind": "segment", "index": 2}, {"kind": "/route", "parent": 1},
		{"kind": "/group", "parent": 0}, {"kind": "segment", "index": 3}])
	check(routes.error.is_empty() and routes.following(0) == [1, 2], "Every Route may follow a choice")
	check(routes.following(1) == [3] and routes.following(2) == [3] and routes.following(3) == [], "Routes join again")
	# Two choices in a row which were passed by a jump, and one after the next Segment.
	var events: Array = [{"kind": "segment", "index": 0}]
	for i in 3:
		if i == 2: events.append({"kind": "segment", "index": 1})
		var at := events.size()
		events.append_array([{"kind": "group", "mode": "Average", "name": "G%d" % i, "length": 1},
			{"kind": "route", "condition": "", "name": "A"}, {"kind": "segment", "index": 2 + i}, {"kind": "/route", "parent": at}, {"kind": "/group", "parent": 0}])
	routes = Routes.new()
	routes.build(events)
	check(routes.error.is_empty() and routes.frontier == 1 and routes.gaps.is_empty(), "Wait at the first choice " + routes.error)
	routes.skipped = {1: true, 6: true}
	routes._project()
	check(routes.prefix == [0, 1] and routes.gaps == {1: 1} and routes.resets.has(1) and routes.frontier == 12, "The first of the skipped choices comes back first: %s %s" % [routes.gaps, routes.frontier])
	routes.skipped = {6: true}
	routes._project()
	check(routes.prefix == [0] and routes.gaps.is_empty() and routes.frontier == 1, "Nothing behind an open choice: %s" % routes.gaps)
	finished += 1

func _initialize() -> void:
	check_time()
	check_audio()
	check_stretch()
	check_routes()
	check(finished == 4, "Every part ran to its end")
	print("Core speed ", "PASS" if failures == 0 else "FAIL")
	quit(0 if failures == 0 else 1)
