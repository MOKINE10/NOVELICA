extends SceneTree

# No Block, Resource, Control, Texture or SceneTree objects enter Core.
const Playback = preload("res://Core/Block/BlockPlayback.gd")
const Transition = preload("res://Core/Block/CharacterTransition.gd")
const Effects = preload("res://Core/Effects/ObjectEffects.gd")
var failures := 0

func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)

func entry(label: String, offset: float) -> Dictionary:
	return {
		"label": label, "offset": offset, "layer": 0, "kind": "main_text",
		"obj_pos_x": 100.0, "obj_pos_y": 0.0, "obj_scale": 1.0, "obj_rotation": 0.0,
		"flip_h": false, "flip_v": false,
		"fade_enabled": true, "fade_in": true, "fade_type": 0, "fade_duration": 1.0,
		"slide_enabled": true, "slide_type": 0, "slide_from_x": -100.0, "slide_from_y": 0.0,
		"slide_from_scale": 1.0, "slide_from_rotation": 0.0, "slide_duration": 1.0,
		"quake_enabled": true, "q_decay_enabled": false, "q_duration_x": 0.61,
		"q_duration_y": 0.64, "q_gain_x": 10.0, "q_gain_y": 10.0,
		"q_frequency_x": 2.0, "q_frequency_y": 2.0, "q_jitter": false, "q_jitter_amount": 1.0,
		"window_fade_enabled": true, "window_fade_type": 0, "window_fade_in": true, "window_fade_duration": 0.5
	}

func command(label: String, sync := true) -> Dictionary:
	return {"action": 2, "fade_duration": 0.4, "sync_text_window_appearance": sync, "text_window_label": label}

func check_values_only(value: Variant) -> void:
	check(not value is Object, "Core boundary must contain no engine objects")
	if value is Dictionary:
		for key in value: check_values_only(value[key])
	elif value is Array:
		for item in value: check_values_only(item)

func _initialize() -> void:
	var data := {"block_id": "block-fixture", "objects": [entry("A", 0.3), null, entry("B", 0.3)],
		"bg_duration": 0.2, "ui_commands": [command("A"), command("", false), command("B"), command("missing")]}
	var core := Playback.new()
	core.start(data)
	check_values_only(data)
	check(is_equal_approx(core.duration, 1.3), "Duration must include objects and UI, exclude unresolved Window labels")
	data.objects[0].obj_pos_x = 999.0
	data.objects[0].offset = 99.0
	data.ui_commands[0].fade_duration = 999.0
	var frame := core.advance(0.0)
	check(frame.started.is_empty() and frame.ui.size() == 1 and frame.ui[0].index == 1 and frame.ui[0].begin, "Only unsynchronized UI begins at zero")
	check_values_only(frame)
	for delta in [-1.0, INF, NAN]:
		check(core.advance(delta).is_empty() and core.elapsed == 0.0, "Invalid delta must leave the clock unchanged")
	frame = core.advance(0.3)
	check(frame.started.size() == 2 and frame.started[0].label == "A" and frame.started[1].label == "B", "Equal offsets start together in author order")
	check(frame.started[0].block_id == "block-fixture" and frame.started[1].index == 2, "Use Block ID and label, retain original indices including holes")
	frame = core.advance(0.625)
	check(is_equal_approx(frame.objects[0].state.obj_pos_x, 25.0), "Runtime must use its isolated authoring snapshot")
	check(frame.objects[0].state.quake_x == 0.0 and is_equal_approx(frame.objects[0].state.quake_y, 10.0), "Independent Quake endpoints must use zero-crossing rounding")
	check(frame.ui.size() == 3 and frame.ui[0].index == 1 and frame.ui[1].index == 0 and frame.ui[2].index == 2, "UI order must be chronological and stable at equal times")
	check(not frame.ui[0].begin and frame.ui[1].begin and frame.ui[2].begin, "Each UI command begins once")
	frame.objects[0].state.obj_pos_x = -999.0
	frame = core.advance(100.0)
	check(frame.started.is_empty() and frame.objects[0].state.obj_pos_x == 100.0 and frame.objects[0].state.quake_y == 0.0, "Large delta must settle and returned state must not mutate playback")
	check(frame.bg_progress == 1.0 and frame.objects.size() == 2, "Completed effects keep their final visible state")

	var consistent := {"block_id": "repeat", "objects": [entry("A", 0.3)], "bg_duration": 0.0, "ui_commands": []}
	core.start(consistent)
	var once := core.advance(0.925)
	var divided := Playback.new()
	divided.start(consistent)
	divided.advance(0.29)
	divided.advance(0.01)
	divided.advance(0.25)
	var split := divided.advance(0.375)
	for key in once.objects[0].state:
		var a = once.objects[0].state[key]
		var b = split.objects[0].state[key]
		check(is_equal_approx(a, b) if a is float else a == b, "Non-Jitter state must be independent of frame partition: " + key)
	core.start(consistent)
	check(core.elapsed == 0.0 and core.advance(0.3).started.size() == 1, "Restart clears the clock and start flags")
	core.start({"block_id": "empty", "objects": [null], "bg_duration": 0.0, "ui_commands": []})
	check(core.duration == 0.0 and core.advance(100.0).objects.is_empty(), "Empty Block remains safe")
	var hidden := entry("hidden", 0.3)
	hidden.window_fade_in = false
	core.start({"block_id": "hide", "objects": [hidden], "bg_duration": 0.0, "ui_commands": [command("hidden")]})
	check(core.advance(10.0).ui.is_empty(), "Window fade-out cannot satisfy appearance synchronization")
	check_overlap()
	print("Core Block checks: ", "PASS" if failures == 0 else "FAIL (%d)" % failures)
	quit(0 if failures == 0 else 1)

func check_overlap() -> void:
	var old := {"label": "A", "character_id": "su", "pose": [0.0], "materials": ["base", "neutral"],
		"fade_enabled": false, "fade_in": true}
	var next := old.duplicate(true)
	next.materials[1] = "smile"
	var changes := Transition.changes([next], [null, old])
	check(changes == {0: 1}, "Match previous index using label and character identity")
	old.fade_enabled = true
	old.fade_in = false
	check(Transition.changes([next], [old]).is_empty(), "Never recover an exited character")
	var item := entry("A", 0.3)
	item.kind = "character"
	item.slide_enabled = false
	item.fade_enabled = false
	item.quake_enabled = false
	var clock := Playback.new()
	clock.start({"block_id": "test", "objects": [item], "ui_commands": [], "bg_duration": 0.1,
		"changes": changes, "wait": 0.804})
	changes.clear()
	check(clock.gaps == [[0.1, 0.3]] and is_equal_approx(clock.hold_start, 0.55)
		and is_equal_approx(clock.duration, 1.35), "Wait follows exact transition endpoint only once")
	var frame := clock.advance(0.475)
	check_values_only(frame)
	check(is_equal_approx(frame.objects[0].state.alpha, 0.875)
		and is_equal_approx(frame.transitions[0].outgoing, 0.75), "Overlap at 175 ms after offset")
	frame = clock.advance(0.075)
	check(frame.transitions[0].finished and is_zero_approx(frame.transitions[0].outgoing), "Release at 250 ms")
	check(clock.advance(0.8).transitions.is_empty(), "No further release during the hold")
