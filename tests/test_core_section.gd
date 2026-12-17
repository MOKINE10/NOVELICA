extends SceneTree

const Playback = preload("res://Core/Section/SectionPlayback.gd")
const Model = preload("res://Core/Section/SectionModel.gd")
var failures := 0
var child_elapsed := 0.0

func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)

func model(count: int, automatic := true) -> Dictionary:
	var segments: Array = []
	for i in count:
		segments.append({"segment_id": "segment-%d" % i, "blocks": [{"block_id": "block-%d" % i, "objects": [{"label": "Main", "layer": 20}]}]})
	return {"section_id": "section", "auto_advance": automatic, "segments": segments}

func values_only(value: Variant) -> bool:
	if value is Object: return false
	if value is Array:
		for item in value:
			if not values_only(item): return false
	if value is Dictionary:
		for key in value:
			if not values_only(value[key]): return false
	return true

func drain(core: RefCounted, durations: Array) -> Array:
	var result: Array = []
	for i in 1000:
		var command: Dictionary = core.next_command()
		if command.is_empty(): return result
		check(values_only(command), "Core outputs must contain no engine objects")
		result.append(command)
		if command.kind == "start_segment":
			child_elapsed = 0.0
			check(core.acknowledge_start(command.token), "Acknowledge Segment start once")
		elif command.kind == "advance_segment":
			var consumed := minf(command.delta, maxf(0.0, durations[command.index] - child_elapsed))
			child_elapsed += consumed
			var done: bool = child_elapsed >= durations[command.index]
			check(core.acknowledge_advance(command.token, consumed, not done, done), "Acknowledge actual Segment time consumption")
	check(false, "Zero-duration sequence must terminate")
	return result

func _initialize() -> void:
	var core := Playback.new()
	var data := model(3)
	check(core.start(data), "Start a Section without Nodes")
	data.segments[0].segment_id = "edited"
	var commands := drain(core, [0.5, 0.0, 1.0])
	check(commands[0].segment_id == "segment-0", "Identity snapshot must be isolated from authoring edits")
	check(not core.request_next(false), "Next before completion does nothing")
	for delta in [-1.0, INF, NAN]: check(not core.begin_frame(delta) and core.elapsed == 0.0, "Invalid delta leaves clock unchanged")
	core.begin_frame(0.75)
	commands = drain(core, [0.5, 0.0, 1.0])
	check(core.current_index == 2 and core.elapsed == 0.75 and child_elapsed == 0.25, "Carry overshoot through an empty Segment")
	core.begin_frame(100.0)
	commands = drain(core, [0.5, 0.0, 1.0])
	check(core.completed and not core.playing and core.current_index == 2 and core.elapsed == 1.5, "Completion retains final index and only consumed time")
	check(commands[-1].kind == "finished" and core.next_command().is_empty(), "Completion is emitted once")
	core.stop()
	check(not core.completed and core.elapsed == 1.5, "Stop clears completion but freezes time")

	core.start(model(3, false))
	drain(core, [0.5, 0.0, 1.0])
	core.begin_frame(100.0)
	drain(core, [0.5, 0.0, 1.0])
	check(core.playing and not core.completed and core.current_index == 0 and core.elapsed == 0.5, "Manual progression waits at completed Segment")
	core.begin_frame(10.0)
	drain(core, [0.5, 0.0, 1.0])
	check(core.elapsed == 0.5 and core.current_index == 0, "Waiting never accumulates wall-clock time")
	check(core.request_next(true), "Explicit Next releases the manual wait")
	drain(core, [0.5, 0.0, 1.0])
	check(core.current_index == 1 and core.playing, "One Next stops even at an empty Segment")
	core.auto_advance = true
	core.begin_frame(0.0)
	drain(core, [0.5, 0.0, 1.0])
	check(core.current_index == 2 and child_elapsed == 0.0, "Live automatic mode resumes from the waiting Segment")

	data = model(4)
	data.segments[1].blocks.clear()
	check(core.start(data, 2), "Seek starts at the selected index")
	var start := core.next_command()
	check(start.index == 2 and not start.inherit_previous and start.background_source == {"segment_index": 0, "block_index": 0}, "Seek skips empty predecessors when selecting the last background source")
	start.background_source.segment_index = 999
	core.acknowledge_start(start.token)
	core.stop()
	check(not core.acknowledge_start(start.token), "Stopped run rejects stale start acknowledgements")
	check(Model.background_before(data, 0).segment_index == -1, "First Segment inherits the host's initial background")
	data.segments[0].blocks.append({"block_id": "clear-bg", "objects": []})
	check(Model.background_before(data, 2).block_index == 1, "Last preceding Block wins even if its adapter image is null")
	core.start(model(1))
	drain(core, [1.0])
	core.begin_frame(0.4)
	var step := core.next_command()
	check(not core.begin_frame(9.0) and core.next_command().is_empty(), "Reentrant frame cannot overwrite a pending command")
	check(not core.acknowledge_advance(step.token, NAN, true, false), "Reject nonfinite consumed time")
	core.stop()
	check(not core.acknowledge_advance(step.token, 0.4, true, false) and core.elapsed == 0.0, "Stop prevents stale time consumption")
	core.start(model(2, false))
	drain(core, [0.5, 1.0])
	core.begin_frame(10.0)
	step = core.next_command()
	check(not core.request_next(true), "Completion callback queues Next until its step is acknowledged")
	core.acknowledge_advance(step.token, 0.5, false, true)
	commands = drain(core, [0.5, 1.0])
	check(core.current_index == 1 and child_elapsed == 0.0 and core.elapsed == 0.5, "Queued Next consumes the completed step and discards old overshoot")
	core.select_preview(1, 2, false)
	check(core.current_index == 1 and core.elapsed == 0.5 and not core.playing, "Child playback claim preserves Section elapsed time")
	core.select_preview(0, 2)
	check(core.elapsed == 0.0, "Layout preview resets Section elapsed time")
	core.start(model(1))
	drain(core, [1.0])
	core.begin_frame(1.0)
	step = core.next_command()
	core.acknowledge_advance(step.token, 0.2, false, false)
	check(core.next_command().kind == "stopped" and not core.playing and not core.completed, "Child cancellation stops the Section without completing it")
	core.start(model(0))
	check(drain(core, []).size() == 1 and core.completed, "Empty Section completes once")
	var zeroes: Array = []
	for i in 200: zeroes.append(0.0)
	core.start(model(200))
	check(drain(core, zeroes).size() == 401 and core.completed, "200 zero-duration Segments terminate")
	for kind in ["segment_id", "block_id", "label"]:
		var invalid := model(2)
		match kind:
			"segment_id": invalid.segments[1].segment_id = invalid.segments[0].segment_id
			"block_id": invalid.segments[1].blocks[0].block_id = invalid.segments[0].blocks[0].block_id
			"label": invalid.segments[0].blocks[0].objects[0].label = ""
		check(not core.start(invalid) and not core.last_error.is_empty(), "Validation includes child and cross-Segment identity: " + kind)
	check(not core.start(model(1), 2), "Out-of-range Core start is rejected")
	print("Core Section checks: %s (%d failures)" % ["PASS" if failures == 0 else "FAIL", failures])
	quit(0 if failures == 0 else 1)
