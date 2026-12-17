extends SceneTree

const Segment = preload("res://Runtime/Godot/Book/Segment.gd")
const Block = preload("res://Runtime/Godot/Block/Block.gd")
const Entry = preload("res://Runtime/Godot/Block/BlockEntry.gd")
const Demo = preload("res://tests/fixtures/Segment.tscn")
var failures := 0
var starts: Array[int] = []
var finishes := 0

func _initialize() -> void:
	call_deferred("run")

func check(value: bool, message: String) -> void:
	if not value:
		failures += 1
		push_error(message)

func settle() -> void:
	for i in 3:
		await process_frame

func make_block(seconds: float, label: String) -> Block:
	var block := Block.new()
	block.name = label
	var entry := Entry.new()
	entry.kind = "main_text"
	entry.display_name = "Main"
	entry.layer = 20
	entry.text = label
	entry.fade_enabled = seconds > 0.0
	entry.fade_duration = maxf(0.1, seconds)
	block.objects.assign([entry])
	return block

func run() -> void:
	var segment := Segment.new()
	segment.size = Vector2(1920, 1080)
	var a := make_block(1.0, "First")
	var b := make_block(0.5, "Second")
	b.objects[0].offset = 0.2
	b.objects[0].window_fade_enabled = true
	b.objects[0].window_fade_duration = 2.0
	var c := make_block(0.0, "Third")
	c.objects[0].quake_enabled = true
	c.objects[0].q_decay_enabled = false
	c.objects[0].q_duration_x = 0.64
	c.objects[0].q_frequency_x = 2.0
	c.objects[0].q_duration_y = 0.0
	var d := make_block(0.0, "Last")
	for block in [a,b,c,d]:
		block.autoplay = true # Managed children must not independently autoplay.
		segment.add_child(block)
	root.add_child(segment)
	segment.set_process(false)
	await settle()
	check(not a.playing and not b.playing, "Managed Block autoplay must be suppressed")
	check(a.visible and not b.visible, "Only the preview Block must be visible")
	segment.block_started.connect(func(index: int, _id: String): starts.append(index))
	segment.segment_finished.connect(func(_id: String): finishes += 1)
	check(segment.play(), "Valid Segment must play")
	check(starts == [0], "Play starts only the first timed Block")
	await settle()
	check(a.elapsed == 0.0, "Managed Block must not advance itself between Segment ticks")
	segment.advance(0.4)
	var body: Control = a.get_object(0).get_node("VP/DrawRoot").get_child(0).text_root
	check(is_equal_approx(body.modulate.a, 0.4), "Segment clock must drive visible Main Text Fade")
	segment.advance(0.8)
	check(starts == [0,1] and is_equal_approx(b.elapsed, 0.2), "Overshoot must carry into the next Block")
	check(not a.visible and b.visible and not a.playing, "Completed Block must stop and be replaced")
	check(is_equal_approx(b.get_playback_duration(), 2.2), "Offset and Window Fade determine the Block span")
	segment.advance(2.0)
	check(segment.current_index == 2 and is_equal_approx(c.get_playback_duration(), 0.75), "Undamped Quake uses its actual zero-crossing endpoint")
	segment.advance(0.75)
	check(starts == [0,1,2,3] and finishes == 1 and not segment.playing, "All Blocks including zero-duration last Block finish once in order")
	check(d.visible and not c.visible, "Segment completion retains the final image")
	check(is_equal_approx(segment.elapsed, 3.95), "Segment duration must not accumulate frame overshoot")
	segment.advance(100.0)
	check(finishes == 1, "Finished Segment must not finish repeatedly")
	segment.play()
	segment.advance(0.25)
	segment.stop()
	segment.advance(10.0)
	check(segment.current_index == 0 and is_equal_approx(a.elapsed, 0.25), "Stop freezes playback")
	segment.play()
	check(a.elapsed == 0.0 and a.get_object(0).get_node("VP/DrawRoot").get_child(0).text_root.modulate.a == 0.0, "Replay restores original settings")
	segment.advance(NAN)
	segment.advance(-1.0)
	check(a.elapsed == 0.0, "Invalid deltas must be ignored")
	segment.advance(100.0)
	check(finishes == 2 and segment.current_index == 3, "One long frame must traverse every Block exactly once")
	# Editor preview/Timeline use remains available independently of the Segment clock.
	segment.preview_block(1)
	check(b.visible and not d.visible and b.is_processing() and not segment.playing, "Selecting a Block restores its standalone preview")
	# Stable IDs survive saving and ordering changes.
	var original_ids := [a.block_id,b.block_id,c.block_id,d.block_id]
	for block in [a,b,c,d]: block.owner = segment
	var packed := PackedScene.new()
	check(packed.pack(segment) == OK, "Segment must pack without generated display data")
	check(ResourceSaver.save(packed, "/tmp/novelica-segment-test.tscn") == OK, "Segment must save")
	var restored: Control = load("/tmp/novelica-segment-test.tscn").instantiate()
	check(restored.segment_id == segment.segment_id, "Segment ID survives serialization")
	for i in 4: check(restored.get_child(i).block_id == original_ids[i], "Block IDs survive serialization")
	check(restored.get_child(0).get_child_count() == 0, "Runtime composites must not be serialized")
	restored.free()
	segment.move_child(d, 0)
	await settle()
	check(d.block_id == original_ids[3] and segment.get_blocks()[0] == d, "Reorder changes playback order without changing identity")
	segment.play()
	check(starts[-2] == 0 and starts[-1] == 1 and segment.get_current_block() == a, "Zero-duration first Block passes immediately to the next Block")
	# Invalid imports are rejected, never silently reassigned.
	segment.stop()
	b.block_id = a.block_id
	check(not segment.play() and not segment.last_error.is_empty(), "Duplicate Block IDs must fail validation")
	b.block_id = original_ids[1]
	var duplicate := b.objects[0].duplicate() as Entry
	b.objects.append(duplicate)
	check(not segment.play(), "Duplicate object labels/Layers must fail validation")
	duplicate.display_name = "Aside"
	check(not segment.play(), "Distinct labels must not allow duplicate Layers")
	duplicate.layer = -1
	check(not segment.play(), "Negative Layers must fail validation")
	duplicate.layer = 21
	check(segment.play(), "Valid unique label/Layer must restore playback")
	segment.stop()
	# Editing during playback cancels the running sequence rather than skipping a Block.
	segment.play()
	a.objects[0].text = "Edited"
	await settle()
	check(not segment.playing, "Editing a Block cancels Segment playback")
	segment.queue_free()
	await settle()
	# Empty Segment and bg-only Block.
	var empty := Segment.new()
	root.add_child(empty)
	empty.set_process(false)
	var empty_finished := [0]
	empty.segment_finished.connect(func(_id: String): empty_finished[0] += 1)
	empty.play()
	empty.advance(1.0)
	check(empty_finished[0] == 1 and empty.get_current_block() == null, "Empty Segment finishes exactly once")
	var bg := Block.new()
	var image := Image.create(4,4,false,Image.FORMAT_RGBA8)
	image.fill(Color.RED)
	bg.bg_image = ImageTexture.create_from_image(image)
	bg.bg_duration = 1.5
	empty.add_child(bg)
	await settle()
	empty.play()
	empty.advance(1.4)
	check(empty.playing, "Bg transition must be included even without objects")
	empty.advance(0.1)
	check(not empty.playing and bg.get_node("Bg").progress == 1.0, "Bg transition reaches its destination before completion")
	empty.queue_free()
	await settle()
	# Reentrant signal handlers may stop without the outer tick continuing.
	var guarded := Segment.new()
	guarded.add_child(make_block(0.5, "Guarded"))
	root.add_child(guarded)
	guarded.set_process(false)
	guarded.block_started.connect(func(_index: int, _id: String): guarded.stop())
	guarded.play()
	check(not guarded.playing and guarded.elapsed == 0.0, "Block-start listener can stop playback safely")
	guarded.queue_free()
	await settle()
	var demo := Demo.instantiate()
	demo.autoplay = false
	root.add_child(demo)
	demo.set_process(false)
	check(demo.play(), "Demo must be valid")
	demo.advance(100.0)
	check(not demo.playing and demo.current_index == demo.get_blocks().size() - 1, "Demo must play all demo Blocks automatically")
	demo.queue_free()
	await settle()
	print("Segment tests: %s (%d failures)" % ["PASS" if failures == 0 else "FAIL", failures])
	quit(0 if failures == 0 else 1)
