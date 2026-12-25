extends SceneTree
const Bookmark = preload("res://Core/Book/Bookmark.gd")
const Playback = preload("res://Core/Segment/SegmentPlayback.gd")
const State = preload("res://Core/Audio/AudioState.gd")
const Plan = preload("res://Core/Audio/AudioPlan.gd")
const Model = preload("res://Core/Book/BookModel.gd")
var failures := 0

func check(ok: bool, message: String) -> void:
	if ok: return
	failures += 1
	push_error(message)

func example() -> Dictionary:
	return {"book_id": "b", "section_id": "s", "segment_id": "g", "block_id": "", "block_index": 0, "path": ["f", "g"],
		"variables": {"score": 10, "ratio": 10.0, "half": 0.1, "name": "3", "seen": true},
		"answers": {"g/on_end/0": {"a": true, "b": 2}, "result:f/on_start/0": {"value": 4.0, "repeat": false}, "f/on_end/1": "x"},
		"entry": {"block": "", "audio": {}, "serial": 3}, "ui": {"SeekBar": {"visible": false, "modulate": [1.0, 0.5, 1.0, 0.25]}}}

func through_file(value: Dictionary) -> Dictionary:
	return JSON.parse_string(JSON.stringify(value, "", false, true))

func check_format() -> void:
	var state := example()
	var saved := through_file(Bookmark.pack(state))
	check(Bookmark.problem(saved, "b").is_empty(), "Valid " + Bookmark.problem(saved, "b"))
	var back := Bookmark.unpack(saved)
	check(var_to_str(back) == var_to_str(state), "Same values, types and order %s" % [back])
	check(not Bookmark.problem(saved, "other").is_empty() and not Bookmark.problem({}, "b").is_empty(), "Another Book")
	check(Bookmark.problem(saved.merged({"version": 2.0}, true), "b").contains("newer"), "Newer")
	for field in Bookmark.FIELDS:
		check(not Bookmark.problem(saved.merged({field: null}, true), "b").is_empty(), "Damaged " + field)
	check(not Bookmark.problem(saved.merged({"entry": {"block": "", "serial": 1.0, "audio": {"BGM": {"asset": "x"}}}}, true), "b").is_empty(), "Damaged music")
	saved.variables.bad = [1.0]
	saved.answers["result:x"] = 3.0
	saved.ui.Bad = {"visible": 1.0}
	check(var_to_str(Bookmark.unpack(saved)) == var_to_str(state), "Leave out single values")

func check_place() -> void:
	var block := func(id): return {"block_id": id}
	var book := {"sections": [{"section_id": "a", "segments": [{"segment_id": "1", "blocks": []}]}, {"section_id": "s", "segments": [{"segment_id": "f", "blocks": []}, {"segment_id": "g", "blocks": [block.call("x"), block.call("y"), block.call("z")]}]}]}
	var data := example()
	check(Bookmark.locate(data, book) == {"section": 1, "segment": 1, "block": 0}, "Segment")
	data.merge({"block_index": 1, "block_id": "z"}, true)
	check(Bookmark.locate(data, book).block == 2, "The Block has moved")
	data.merge({"block_index": 9, "block_id": "gone"}, true)
	check(Bookmark.locate(data, book).block == 2, "The Block is gone")
	data.segment_id = "gone"
	check(Bookmark.locate(data, book) == {"section": 1, "segment": 0, "block": 0}, "The Segment is gone")
	data.segment_id = "1"
	check(Bookmark.locate(data, book).section == 0, "The Segment is in another Section")
	data.merge({"segment_id": "gone", "section_id": "gone"}, true)
	check(Bookmark.locate(data, book).is_empty(), "Nothing is left")

func check_system() -> void:
	var steps := [{"action": "Update Variable", "variable": "clears", "operation": "Add", "expression": "1", "run_again": false},
		{"action": "Update Variable", "variable": "score", "operation": "Add", "expression": "1", "run_again": false}]
	var core := Playback.new()
	core.system_variables = {"clears": true}
	core.variables = {"clears": 4, "score": 0}
	var before := {}
	core.start({"segment_id": "g", "blocks": [], "on_start": steps})
	while not core.next_command().is_empty(): pass
	check(core.variables == {"clears": 5, "score": 1}, "Count once")
	var answers := Bookmark.merge_done(before, core.answers)
	check(answers.size() == 1, "Only what stays is known %s" % [answers])
	core.answers = answers
	core.variables = {"clears": 9, "score": 0}
	core.start({"segment_id": "g", "blocks": [], "on_start": steps})
	while not core.next_command().is_empty(): pass
	check(core.variables == {"clears": 9, "score": 1}, "A bookmark does not count again %s" % [core.variables])

func check_blocks() -> void:
	var core := Playback.new()
	var steps := [{"action": "Update Variable", "variable": "n", "operation": "Set", "expression": "1", "run_again": true}]
	core.variables = {}
	check(core.start({"segment_id": "g", "blocks": [{"block_id": "a", "objects": []}, {"block_id": "b", "objects": []}], "on_start": steps}, 1), "Start later")
	var command := core.next_command()
	check(command.kind == "start_block" and command.index == 1 and command.previous_index == 0 and core.variables.is_empty(), "On Start does not run again")
	var ui := func(id): return {"target_id": id, "start_time": 0.0}
	var section := {"segments": [{"blocks": [{"ui_commands": [ui.call("a")]}]}, {"blocks": [{"ui_commands": [ui.call("b")]}, {"ui_commands": [ui.call("c")]}]}]}
	check(Model.seek_commands(section, 1).map(func(item): return item.target_id) == ["a"], "UI before the Segment")
	check(Model.seek_commands(section, 1, 1).map(func(item): return item.target_id) == ["a", "b"], "UI before the Block")

func check_audio() -> void:
	var event := func(key, at, offset, persistent): return {"key": key, "action": "Play", "at": at, "offset": offset, "asset": key, "length": 60.0, "volume": 1.0, "fade_duration": 0.0,
		"loop": persistent, "pitch": 1.0, "loop_start": 0.0, "loop_end": 60.0, "pan": 0.0, "persistent": persistent}
	var plan := {"initial": {}, "serial": 0, "duration": 20.0, "events": [event.call("BGM", 1.0, 0.0, true), event.call("SE 0", 2.0, 0.0, false), event.call("Voice 0", 9.0, -1.0, false), event.call("SE 1", 10.0, 0.0, false), event.call("SE 2", 11.0, 0.0, false)]}
	var state := State.new()
	state.enter(plan, 10.0)
	check(state.tracks.keys() == ["BGM", "Voice 0", "SE 1"] and is_equal_approx(state.tracks.BGM.position, 9.0) and is_equal_approx(state.tracks["Voice 0"].position, 1.0), "Enter in the middle %s" % [state.tracks.keys()])
	state.advance_to(11.5)
	check(state.tracks.has("SE 2"), "Later sounds follow")
	# Loading in the middle, where the song changes: what counts is the song there.
	var other: Dictionary = event.call("BGM", 5.0, 0.0, true)
	other.merge({"asset": "Second", "volume": 0.5}, true)
	var turn := {"initial": {}, "serial": 0, "duration": 20.0, "events": [event.call("BGM", 1.0, 0.0, true), other]}
	for at in [4.0, 10.0]:
		var live := State.new()
		live.start(turn)
		live.advance_to(6.0)
		live.play_on(7.0)
		var song: Dictionary = live.tracks.BGM.duplicate()
		live.carry()
		live.enter(turn, at)
		if at > 5.0: check(live.tracks.BGM.serial == song.serial and is_equal_approx(live.tracks.BGM.position, 8.0) and live.tracks.BGM.volume == 0.5, "The same song plays on %s" % live.tracks)
		else: check(live.tracks.BGM.asset == "BGM" and live.tracks.BGM.serial != song.serial and is_equal_approx(live.tracks.BGM.position, 3.0), "Another song starts %s" % live.tracks)
	# In a pause only the music moves.
	var paused := State.new()
	paused.enter(plan, 10.0)
	paused.play_on(3.0)
	check(is_equal_approx(paused.tracks.BGM.position, 12.0) and paused.tracks["SE 1"].position == 0.0 and paused.elapsed == 10.0, "Pause")

func _init() -> void:
	check_format()
	check_place()
	check_system()
	check_blocks()
	check_audio()
	print("Core bookmark ", "PASS" if failures == 0 else "FAIL")
	quit(0 if failures == 0 else 1)
