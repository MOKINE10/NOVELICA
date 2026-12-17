extends SceneTree

const Segment = preload("res://Runtime/Godot/Book/Segment.gd")
const Block = preload("res://Runtime/Godot/Block/Block.gd")
const Entry = preload("res://Runtime/Godot/Block/BlockEntry.gd")
var failures := 0

func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)

func _initialize() -> void: call_deferred("run")

func fixture(offset := 0.0) -> Control:
	var segment := Segment.new()
	for i in 2:
		var block := Block.new()
		block.block_id = "block-%d" % i
		var entry := Entry.new()
		entry.display_name = "Image"
		entry.offset = offset
		entry.fade_enabled = true
		entry.fade_duration = 0.5
		block.objects.assign([entry])
		segment.add_child(block)
	root.add_child(segment)
	segment.set_process(false)
	for i in 3: await process_frame
	return segment

func run() -> void:
	var segment = await fixture()
	var starts: Array = []
	var replayed := [false]
	segment.block_started.connect(func(index: int, _id: String):
		starts.append(index)
		if index == 1 and not replayed[0]:
			replayed[0] = true
			segment.play())
	segment.play()
	segment.advance(10.0)
	check(starts == [0, 1, 0] and segment.playing and segment.current_index == 0 and segment.elapsed == 0.0, "Restart from block_started discards the old overshoot")
	check(segment.get_current_block().elapsed == 0.0, "Old frame must not advance the restarted Block")
	segment.free()

	segment = await fixture(0.2)
	var first = segment.get_blocks()[0]
	first.object_started.connect(func(_index: int, _at: float): segment.stop())
	segment.play()
	segment.advance(10.0)
	check(not segment.playing and not segment.completed and segment.current_index == 0 and segment.elapsed == 0.0, "Object-start callback cancels the in-flight Segment step")
	segment.free()

	segment = await fixture()
	starts = []
	segment.block_started.connect(func(index: int, _id: String): starts.append(index))
	first = segment.get_blocks()[0]
	first.object_started.connect(func(_index: int, _at: float): segment.stop())
	segment.play()
	check(not segment.playing and starts.is_empty(), "Stop during Block initialization must not emit a stale block_started event")
	segment.free()

	segment = await fixture()
	var finishes := [0]
	segment.segment_finished.connect(func(_id: String):
		finishes[0] += 1
		if finishes[0] == 1: segment.play())
	segment.play()
	segment.advance(10.0)
	check(finishes[0] == 1 and segment.playing and segment.elapsed == 0.0, "Restart from completion must survive the outer call")
	segment.advance(0.1)
	check(is_equal_approx(segment.elapsed, 0.1), "Restarted completion listener leaves a usable clock")
	segment.free()
	await process_frame
	print("Segment reentrancy checks: %s (%d failures)" % ["PASS" if failures == 0 else "FAIL", failures])
	quit(0 if failures == 0 else 1)
