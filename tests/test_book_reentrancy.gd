extends SceneTree
const Book = preload("res://Runtime/Godot/Book/Book.gd")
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

func fixture(zero := false) -> Control:
	var book := Book.new()
	book.first_section_id = "section-0"
	for i in 3:
		var section := Section.new()
		section.section_id = "section-%d" % i
		section.next_section_id = "section-%d" % (i + 1) if i < 2 else ""
		for j in 2:
			var segment := Segment.new()
			var block := Block.new()
			var entry := Entry.new()
			entry.display_name = "Image"
			entry.fade_enabled = not zero
			entry.fade_duration = 0.25
			block.objects.assign([entry])
			segment.add_child(block)
			section.add_child(segment)
		book.add_child(section)
	root.add_child(book)
	book.set_process(false)
	for i in 3: await process_frame
	return book

func run() -> void:
	var book = await fixture()
	var starts: Array = []
	var once := [false]
	book.section_started.connect(func(index: int, _id: String):
		starts.append(index)
		if index == 1 and not once[0]:
			once[0] = true
			book.play())
	book.play()
	book.advance(10.0)
	check(starts == [0, 1, 0] and book.playing and book.elapsed == 0.0, "Restart from section_started discards old Book overshoot")
	book.free()

	book = await fixture()
	starts = []
	book.section_started.connect(func(index: int, _id: String): starts.append(index))
	book.get_sections()[0].segment_started.connect(func(_index: int, _id: String): book.stop())
	book.play()
	check(starts.is_empty() and not book.playing and book.elapsed == 0.0, "Stop during child initialization suppresses stale section_started")
	book.free()

	book = await fixture()
	once = [false]
	book.section_started.connect(func(index: int, _id: String):
		if index == 1 and not once[0]:
			once[0] = true
			book.seek_segment(1))
	book.play()
	book.advance(10.0)
	check(book.current_index == 1 and book.elapsed == 0.0 and book.playing and book.get_current_section().current_index == 1, "Seek from start listener replaces old frame")
	book.advance(0.1)
	check(is_equal_approx(book.elapsed, 0.1), "Seek leaves a usable clock")
	book.free()

	book = await fixture()
	var finishes := [0]
	book.book_finished.connect(func(_id: String):
		finishes[0] += 1
		if finishes[0] == 1: book.play())
	book.play()
	book.advance(10.0)
	check(finishes[0] == 1 and book.playing and book.elapsed == 0.0, "Replay from completion retains new time zero")
	book.free()

	book = await fixture()
	var errors: Array = []
	book.playback_failed.connect(func(message: String): errors.append(message))
	book.play()
	book.get_sections()[1].get_segments()[0].get_blocks()[0].block_id = ""
	book.advance(10.0)
	check(errors.size() == 1 and not book.playing and not book.completed and book.elapsed == 0.5, "Late child validation failure stops Book and reports error")
	book.free()

	await process_frame
	print("Book reentrancy checks: %s (%d failures)" % ["PASS" if failures == 0 else "FAIL", failures])
	quit(0 if failures == 0 else 1)
