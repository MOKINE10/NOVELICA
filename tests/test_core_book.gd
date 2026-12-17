extends SceneTree
const Playback = preload("res://Core/Book/BookPlayback.gd")
const Model = preload("res://Core/Book/BookModel.gd")
var failures := 0
var child_elapsed := 0.0

func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)

func data(automatic := true) -> Dictionary:
	var sections: Array = []
	for id in ["c", "a", "b"]:
		sections.append({"section_id": id, "name": "Section_" + id,
			"next_section_id": "b" if id == "a" else ("c" if id == "b" else ""), "auto_advance": true,
			"segments": [{"segment_id": id + "-segment", "blocks": [{"block_id": id + "-block", "objects": []}]}]})
	return {"book_id": "book", "first_section_id": "a", "auto_advance": automatic, "sections": sections}

func values_only(value: Variant) -> bool:
	if value is Object: return false
	if value is Array:
		for item in value:
			if not values_only(item): return false
	if value is Dictionary:
		for key in value:
			if not values_only(key) or not values_only(value[key]): return false
	return true

func drain(core: RefCounted, durations: Array, next_on_finish := false) -> Array:
	var result: Array = []
	for i in 1000:
		var command: Dictionary = core.next_command()
		if command.is_empty(): return result
		check(values_only(command), "Core outputs contain values only")
		result.append(command)
		match command.kind:
			"start_section":
				child_elapsed = 0.0
				check(core.acknowledge_start(command.token), "Start is acknowledged once")
			"advance_section":
				var consumed := minf(command.delta, maxf(0.0, durations[command.index] - child_elapsed))
				child_elapsed += consumed
				var done: bool = child_elapsed >= durations[command.index]
				if next_on_finish and done: core.request_next(true)
				check(core.acknowledge_advance(command.token, consumed, not done, done), "Time consumption is acknowledged")
	check(false, "Route must terminate or yield within the command budget")
	return result

func _initialize() -> void:
	var core := Playback.new()
	var source := data()
	check(core.start(source), "Valid Book starts without Nodes")
	source.sections[1].next_section_id = ""
	var commands := drain(core, [0.2, 0.5, 0.0])
	check(commands[0].index == 1 and commands[0].section_id == "a", "First Section is independent of tree order")
	for delta in [-1.0, INF, NAN]: check(not core.begin_frame(delta), "Invalid delta rejected")
	core.begin_frame(0.6)
	commands = drain(core, [0.2, 0.5, 0.0])
	check(core.current_index == 0 and is_equal_approx(core.elapsed, 0.6) and is_equal_approx(child_elapsed, 0.1), "Route snapshot carries overshoot through a zero-time Section")
	core.begin_frame(100.0)
	commands = drain(core, [0.2, 0.5, 0.0])
	check(core.completed and is_equal_approx(core.elapsed, 0.7) and commands[-1].kind == "finished", "Completion excludes unused time")
	check(core.next_command().is_empty(), "Completion is emitted once")
	core.stop()
	check(not core.completed and is_equal_approx(core.elapsed, 0.7), "Stop preserves elapsed time")

	core.start(data(false))
	drain(core, [0.2, 0.5, 0.0])
	core.begin_frame(100.0)
	drain(core, [0.2, 0.5, 0.0])
	core.begin_frame(10.0)
	drain(core, [0.2, 0.5, 0.0])
	check(core.playing and core.current_index == 1 and core.elapsed == 0.5, "Manual wait excludes wall-clock time")
	check(core.request_next(true), "Next releases manual wait")
	drain(core, [0.2, 0.5, 0.0])
	check(core.current_index == 2, "One Next stops at a completed zero-time Section")
	core.auto_advance = true
	core.begin_frame(0.0)
	drain(core, [0.2, 0.5, 0.0])
	check(core.current_index == 0 and child_elapsed == 0.0, "Live auto mode resumes routing")
	core.select_preview(2, 3, false)
	check(core.current_index == 2 and core.elapsed == 0.5 and not core.playing, "Child claim freezes Book clock")
	core.select_preview(0, 3)
	check(core.elapsed == 0.0, "Preview resets clock")

	source = data()
	source.sections[2].next_section_id = "a"
	core.start(source)
	commands = drain(core, [0.0, 0.0, 0.0])
	check(not core.playing and not core.completed and core.last_error == "Section cycle without elapsed time." and commands[-1].kind == "failed", "Zero-time cycles fail instead of hanging")
	source.auto_advance = false
	core.start(source)
	commands = drain(core, [0.0, 0.0, 0.0], true)
	check(commands[-1].kind == "failed", "Next from child completion cannot evade cycle detection")
	source.auto_advance = true
	core.start(source)
	drain(core, [0.0, 0.5, 0.5])
	core.begin_frame(2.25)
	drain(core, [0.0, 0.5, 0.5])
	check(core.playing and core.elapsed == 2.25 and child_elapsed == 0.25, "Positive-time loops remain legal")
	var current := core.current_index
	check(not core.start_seek(source, current, 8) and core.playing and core.elapsed == 2.25, "Invalid seek preserves current playback")

	source = data()
	var section: Dictionary = source.sections[1]
	section.segments[0].blocks[0].ui_commands = [
		{"start_time": 0.5, "duration": 0.2}, null, {"start_time": 0.0, "duration": 0.0},
		{"start_time": -1.0, "duration": 0.1}, {"start_time": 0.5, "duration": 0.3}]
	section.segments.append({"segment_id": "destination", "blocks": []})
	check(core.start_seek(source, 1, 1), "Seek starts from the current Section")
	var command := core.next_command()
	check(command.kind == "seek_segment" and command.ui_commands.map(func(c): return c.command_index) == [2, 0, 4], "Seek skips disabled/null commands and preserves equal-time order")
	command.ui_commands[0].duration = 999.0
	check(not core.begin_frame(1.0), "Pending seek cannot be overwritten by a frame")
	check(core.acknowledge_seek(command.token, true) and core.next_command().is_empty() and core.elapsed == 0.0, "Seek waits for the next frame before following a route")
	check(not core.acknowledge_seek(command.token, true), "Duplicate acknowledgement rejected")
	core.begin_frame(0.2)
	command = core.next_command()
	check(not core.acknowledge_advance(command.token, NAN, true, false), "Nonfinite consumption rejected")
	core.stop()
	check(not core.acknowledge_advance(command.token, 0.2, true, false), "Stale time consumption rejected")
	core.start(data(false))
	drain(core, [1.0, 0.5, 1.0])
	core.begin_frame(10.0)
	command = core.next_command()
	check(not core.request_next(true), "Next during completion is deferred")
	core.acknowledge_advance(command.token, 0.5, false, true)
	drain(core, [1.0, 0.5, 1.0])
	check(core.current_index == 2 and core.elapsed == 0.5 and child_elapsed == 0.0, "Deferred Next consumes current time and discards old overshoot")
	core.begin_frame(0.1)
	command = core.next_command()
	core.acknowledge_advance(command.token, 0.1, false, false)
	check(core.next_command().kind == "stopped" and not core.completed, "Child cancellation stops Book")

	for kind in ["first", "next", "duplicate", "child"]:
		source = data()
		match kind:
			"first": source.first_section_id = "missing"
			"next": source.sections[1].next_section_id = "missing"
			"duplicate": source.sections[0].section_id = "a"
			"child": source.sections[0].segments[0].segment_id = ""
		check(not core.start(source) and not core.last_error.is_empty(), "Validation rejects " + kind)
	check(Model.preview_index(data()) == 1, "Preview follows First Section")
	source = data()
	source.first_section_id = "missing"
	check(Model.preview_index(source) == 0, "Invalid route previews first authored Section without silently repairing playback")
	source.sections.clear()
	check(core.start(source) and drain(core, []).size() == 1 and core.completed, "Empty Book completes")
	print("Core Book checks: %s (%d failures)" % ["PASS" if failures == 0 else "FAIL", failures])
	quit(0 if failures == 0 else 1)
