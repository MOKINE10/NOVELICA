extends SceneTree

const Book = preload("res://Runtime/Godot/Book/Book.gd")
const Section = preload("res://Runtime/Godot/Book/Section.gd")
const Segment = preload("res://Runtime/Godot/Book/Segment.gd")
const Block = preload("res://Runtime/Godot/Block/Block.gd")
const Entry = preload("res://Runtime/Godot/Block/BlockEntry.gd")
const Command = preload("res://Runtime/Godot/UI/UiControl.gd")
const Text = preload("res://Runtime/Godot/Text/BookText.gd")
const Actions = preload("res://addons/novelica_block/BlockActions.gd")
var failures := 0

func _initialize() -> void: call_deferred("run")

func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)

func run() -> void:
	var book := Book.new()
	var section := Section.new()
	section.name = "Scene"
	book.add_child(section)
	book.first_section_id = section.section_id
	var segment := Segment.new()
	section.add_child(segment)
	var first := Block.new()
	var last := Block.new()
	segment.add_child(first)
	segment.add_child(last)
	var main := Entry.new()
	main.kind = "main_text"
	main.display_name = "Main"
	main.text = "間を取る"
	main.offset = 0.5
	main.window_fade_enabled = true
	main.window_fade_duration = 0.5
	first.objects.assign([main])
	var command := Command.new()
	command.action = Command.Action.FADE_IN
	command.fade_duration = 0.5
	command.sync_text_window_appearance = true
	first.ui_controls.assign([command])
	first.wait = 1.004
	last.wait = 0.5
	root.add_child(book)
	book.set_process(false)
	for i in 3: await process_frame
	check(first.wait == 1.0 and first.timeline_timing().hold_start == 1.5, "Preview uses the synchronized UI endpoint and Wait in hundredths")
	check(book.play(), "Book starts")
	book.advance(2.4)
	check(segment.get_current_block() == first and first.get_playback_duration() == 2.5, "Wait follows Window and UI animation")
	check(first.get_object(0).visible and first.get_object(0).get_node("Output").modulate.a == 1.0, "Final picture is held")
	book.advance(0.25)
	check(segment.get_current_block() == last and is_equal_approx(last.elapsed, 0.15), "Excess time carries into an empty Block with Wait")
	book.advance(0.35)
	check(book.completed and is_equal_approx(book.elapsed, 3.0), "Final Wait delays Book completion")
	var copy := Block.new()
	Actions.apply_data(copy, Actions.snapshot(first))
	check(copy.wait == first.wait, "Block copy preserves Wait")
	copy.free()
	var io := Text.new()
	var files := io.export_files(book)
	var path := "Scene.txt"
	check(files.has(path) and files[path].count("[Wait]") == 2, "Each positive Wait has one TXT line")
	var restored = io.import_files(files)
	check(restored != null and restored.get_sections()[0].get_segments()[0].get_blocks()[0].wait == 1.0, "TXT round trip: " + io.error)
	if restored != null: restored.free()
	var original: String = files[path]
	for bad in ["[Wait]-1", "[Wait]bad", "[Wait]0.5\n[Wait]1.0"]:
		files[path] = original.replace("[Wait]1.0", bad)
		var invalid = io.import_files(files)
		check(invalid == null and io.error.contains(path + ":"), "Reject malformed Wait with source location")
		if invalid != null: invalid.free()
	files[path] = original.replace("[Wait]1.0", "")
	restored = io.import_files(files)
	check(restored != null and restored.get_sections()[0].get_segments()[0].get_blocks()[0].wait == 0.0, "Removing Wait restores old behavior")
	if restored != null: restored.free()
	first.wait = 0.98
	check(first.wait == 0.98, "Wait has two decimal places")
	first.wait = 12.5
	last.wait = -1.0
	check(first.wait == 12.5 and last.wait == 0.0, "Wait allows long holds and clamps negative input")
	first.wait = 0.5
	var image := Actions.new_entry(first, "image", "Image")
	image.layer = 1
	image.offset = 2.5
	image.slide_enabled = true
	image.slide_duration = 0.5
	first.objects.append(image)
	var clock := first.timeline_timing()
	check(clock.gaps == [Vector2(0.0, 0.5), Vector2(1.5, 2.5)], "Leading and internal gaps skip Window and UI fades")
	check(clock.hold_start == 3.0 and clock.duration == 3.5, "Idle spans add no extra time")
	check(first.timeline_timing(1, 1.2).gaps == [Vector2(0.0, 0.5)] and image.offset == 2.5, "Dragging previews overlap without changing the offset")
	var bg_clock := Block.Timing.new([image, main], 0.75, [command], 0.0)
	check(bg_clock.gaps == [Vector2(1.5, 2.5)], "Unsorted, overlapping spans and Bg merge")
	var instant := Entry.new()
	instant.offset = 4.0
	var idle := Block.Timing.new([instant], 0.0, [], 0.3)
	check(idle.gaps == [Vector2(0.0, 4.0)] and idle.duration == 4.3, "An instant appearance ends a gap and starts the final hold")
	check(book.play(), "Replay with a gap")
	book.advance(2.49)
	check(not first.get_object(1).visible, "Offset is relative to the Block")
	book.advance(0.01)
	check(first.get_object(1).visible, "Gap ends at the configured offset")
	book.advance(0.9)
	check(segment.get_current_block() == first, "Final Wait remains active")
	book.advance(0.1)
	check(book.completed and is_equal_approx(book.elapsed, 3.5), "No extra pause is inserted")
	files = io.export_files(book)
	check(not files[path].contains("[Type]Wait") and files[path].count("[Wait]") == 1, "Only the final hold is saved")
	files[path] += "[O Pause] [Type]Wait [T]0.5 [Duration]1.0\n"
	var unsupported = io.import_files(files)
	check(unsupported == null and io.error.contains(path + ":"), "Unsupported object types are reported with their location")
	if unsupported != null: unsupported.free()
	book.free()
	print("Wait checks: %s (%d failures)" % ["PASS" if failures == 0 else "FAIL", failures])
	quit(0 if failures == 0 else 1)
