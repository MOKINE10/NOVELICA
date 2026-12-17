extends SceneTree

const Section = preload("res://Runtime/Godot/Book/Section.gd")
const Segment = preload("res://Runtime/Godot/Book/Segment.gd")
const Block = preload("res://Runtime/Godot/Block/Block.gd")
const Entry = preload("res://Runtime/Godot/Block/BlockEntry.gd")
var failures := 0
func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)
func _initialize() -> void: call_deferred("run")
func fixture() -> Control:
	var section := Section.new()
	for i in 3:
		var segment := Segment.new()
		var block := Block.new()
		var entry := Entry.new()
		entry.display_name = "Image"
		entry.fade_enabled = true
		entry.fade_duration = 0.5
		block.objects.assign([entry])
		segment.add_child(block)
		section.add_child(segment)
	root.add_child(section)
	section.set_process(false)
	for i in 3: await process_frame
	return section
func run() -> void:
	var section = await fixture()
	var starts: Array = []
	var once := [false]
	section.segment_started.connect(func(index: int, _id: String):
		starts.append(index)
		if index == 1 and not once[0]:
			once[0] = true
			section.play())
	section.play()
	section.advance(10.0)
	check(starts == [0, 1, 0] and section.playing and section.elapsed == 0.0, "Restart from segment_started discards old Section overshoot")
	section.free()

	section = await fixture()
	starts = []
	section.segment_started.connect(func(index: int, _id: String): starts.append(index))
	section.get_segments()[0].block_started.connect(func(_index: int, _id: String): section.stop())
	section.play()
	check(starts.is_empty() and not section.playing and section.elapsed == 0.0, "Stop during child initialization suppresses stale segment_started")
	section.free()

	section = await fixture()
	section.auto_advance = false
	section.get_segments()[0].segment_finished.connect(func(_id: String): section.next_segment())
	section.play()
	section.advance(10.0)
	check(section.current_index == 1 and section.playing and section.elapsed == 0.5 and section.get_current_segment().elapsed == 0.0, "Manual Next from completion callback is honored once without old overshoot")
	section.free()

	section = await fixture()
	once = [false]
	section.segment_started.connect(func(index: int, _id: String):
		if index == 1 and not once[0]:
			once[0] = true
			section.seek_segment(2))
	section.play()
	section.advance(10.0)
	check(section.current_index == 2 and section.elapsed == 0.0 and section.playing, "Seek from a start listener replaces the old frame")
	section.free()

	section = await fixture()
	var finishes := [0]
	section.section_finished.connect(func(_id: String):
		finishes[0] += 1
		if finishes[0] == 1: section.play())
	section.play()
	section.advance(10.0)
	check(finishes[0] == 1 and section.playing and section.elapsed == 0.0, "Replay from completion remains at its new initial time")
	section.advance(0.1)
	check(is_equal_approx(section.elapsed, 0.1), "Replay retains a usable Section clock")
	section.free()

	section = await fixture()
	var errors: Array = []
	section.playback_failed.connect(func(message: String): errors.append(message))
	section.play()
	section.get_segments()[1].get_blocks()[0].block_id = ""
	section.advance(10.0)
	check(errors.size() == 1 and not section.playing and not section.completed and section.elapsed == 0.5, "Late child validation failure stops Section and reports the error")
	section.free()
	await process_frame
	print("Section reentrancy checks: %s (%d failures)" % ["PASS" if failures == 0 else "FAIL", failures])
	quit(0 if failures == 0 else 1)
