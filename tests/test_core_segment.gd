extends SceneTree

const Playback = preload("res://Core/Segment/SegmentPlayback.gd")
const Model = preload("res://Core/Segment/SegmentModel.gd")
var failures := 0

func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)

func data(ids: Array) -> Dictionary:
	var blocks: Array = []
	for id in ids: blocks.append({"block_id": id, "objects": [{"label": "Main", "layer": 20}]})
	return {"segment_id": "segment", "blocks": blocks}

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
	var commands: Array = []
	for i in 1000:
		var command: Dictionary = core.next_command()
		if command.is_empty(): return commands
		check(values_only(command), "Core commands must contain values, not engine objects")
		commands.append(command)
		if command.kind != "finished":
			check(core.acknowledge(command.token, durations[command.index] if command.kind == "start_block" else 0.0), "Issued command must be accepted once")
	check(false, "Zero-duration sequence must terminate")
	return commands

func _initialize() -> void:
	var core := Playback.new()
	var model := data(["A", "B", "C", "D"])
	check(values_only(model) and core.start(model), "Core accepts a logical Segment without Nodes")
	model.blocks[0].block_id = "Edited"
	var commands := drain(core, [0.0, 0.5, 0.0, 0.25])
	check(commands[0].block_id == "A" and core.current_index == 1 and core.elapsed == 0.0, "Order/identity snapshot is isolated and initial zero Block passes immediately")
	check(core.begin_frame(0.6), "Accept a new frame")
	commands = drain(core, [0.0, 0.5, 0.0, 0.25])
	check(core.current_index == 3 and is_equal_approx(core.elapsed, 0.6), "Overshoot crosses zero-duration Blocks into the next timed Block")
	check(commands[-1].kind == "advance_block" and is_equal_approx(commands[-1].delta, 0.1), "Only the remaining delta reaches the next Block")
	for invalid in [-1.0, INF, NAN]:
		check(not core.begin_frame(invalid) and core.elapsed == 0.6, "Invalid deltas leave the clock untouched")
	core.begin_frame(100.0)
	commands = drain(core, [0.0, 0.5, 0.0, 0.25])
	check(core.completed and not core.playing and core.current_index == 3 and is_equal_approx(core.elapsed, 0.75), "Completion retains final index and excludes unused delta")
	check(commands[-1].kind == "finished" and commands[-1].segment_id == "segment", "Finish includes stable Segment identity")
	check(core.next_command().is_empty() and not core.begin_frame(1.0), "Finish is emitted exactly once")
	core.stop()
	check(not core.completed and is_equal_approx(core.elapsed, 0.75), "Stop clears completion while preserving the frozen time")

	core.start(data(["A"]))
	var start := core.next_command()
	check(core.next_command().is_empty(), "Do not issue another command before acknowledgement")
	check(not core.acknowledge(start.token, NAN), "Reject nonfinite Block duration")
	check(core.acknowledge(start.token, 1.0), "Duration is supplied when the Block has actually started")
	check(not core.acknowledge(start.token, 1.0), "Duplicate acknowledgements cannot advance twice")
	drain(core, [1.0])
	core.begin_frame(0.4)
	var step := core.next_command()
	step.delta = 999.0
	check(not core.begin_frame(5.0), "A reentrant frame must not replace in-flight time")
	core.acknowledge(step.token)
	check(is_equal_approx(core.elapsed, 0.4), "Mutating a returned command cannot mutate the pending step")
	core.begin_frame(0.2)
	step = core.next_command()
	core.stop()
	check(not core.acknowledge(step.token) and is_equal_approx(core.elapsed, 0.4), "Stop invalidates an in-flight step without committing its elapsed time")
	core.start(data(["New"]))
	var restarted := core.next_command()
	check(not core.acknowledge(step.token) and restarted.block_id == "New" and core.elapsed == 0.0, "Restart rejects stale commands from the previous run")
	core.preview(2, 3)
	check(core.current_index == 2 and not core.playing and not core.completed and core.elapsed == 0.0, "Preview has no running clock")
	check(not core.acknowledge(restarted.token), "Preview cancels pending playback")
	core.preview(3, 3)
	check(core.current_index == -1, "Out-of-range preview selects nothing")

	core.start(data([]))
	commands = drain(core, [])
	check(commands.size() == 1 and core.completed and core.current_index == -1, "Empty Segment finishes once without inventing a Block")
	var ids: Array = []
	var zeroes: Array = []
	for i in 200:
		ids.append("block-%d" % i)
		zeroes.append(0.0)
	core.start(data(ids))
	commands = drain(core, zeroes)
	check(commands.size() == 401 and core.completed and core.elapsed == 0.0, "A long zero-duration chain must terminate in finite steps")

	for kind in ["segment_id", "block_id", "duplicate_id", "null", "label", "duplicate_label", "layer", "duplicate_layer"]:
		var invalid := data(["A", "B"])
		match kind:
			"segment_id": invalid.segment_id = " "
			"block_id": invalid.blocks[0].block_id = ""
			"duplicate_id": invalid.blocks[1].block_id = "A"
			"null": invalid.blocks[0].objects.append(null)
			"label": invalid.blocks[0].objects[0].label = " "
			"duplicate_label": invalid.blocks[0].objects.append({"label": "Main", "layer": 21})
			"layer": invalid.blocks[0].objects[0].layer = -1
			"duplicate_layer": invalid.blocks[0].objects.append({"label": "Aside", "layer": 20})
		check(not core.start(invalid) and not core.last_error.is_empty() and not core.playing and not core.completed, "Reject invalid authoring identity/layer: " + kind)
	print("Core Segment checks: %s (%d failures)" % ["PASS" if failures == 0 else "FAIL", failures])
	quit(0 if failures == 0 else 1)
