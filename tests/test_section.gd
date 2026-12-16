extends SceneTree
const Section = preload("res://Runtime/Godot/Book/Section.gd")
const Segment = preload("res://Runtime/Godot/Book/Segment.gd")
const Block = preload("res://Runtime/Godot/Block/Block.gd")
const Entry = preload("res://Runtime/Godot/Block/BlockEntry.gd")
var failures := 0
func _initialize() -> void: call_deferred("run")
func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)
func make_segment() -> Segment:
	var segment := Segment.new()
	segment.autoplay = true
	var block := Block.new()
	var entry := Entry.new()
	entry.display_name = "Main"
	entry.kind = "main_text"
	entry.layer = 20
	entry.fade_enabled = true
	entry.fade_duration = 1.0
	block.objects.assign([entry])
	segment.add_child(block)
	return segment
func run() -> void:
	var section := Section.new()
	var a := make_segment()
	var empty := Segment.new()
	var b := make_segment()
	var image := Image.create(4,4,false,Image.FORMAT_RGBA8)
	image.fill(Color.RED)
	var bg := ImageTexture.create_from_image(image)
	a.get_child(0).bg_image = bg
	a.get_child(0).bg_duration = 0.5
	b.get_child(0).bg_image = bg
	b.get_child(0).bg_duration = 10.0
	for s in [a,empty,b]:section.add_child(s)
	root.add_child(section)
	section.set_process(false)
	await process_frame
	await process_frame
	check(not a.playing and not b.playing, "Section suppresses child autoplay")
	var starts: Array[int] = []
	var finished := [0]
	section.segment_started.connect(func(index: int,_id: String): starts.append(index))
	section.section_finished.connect(func(_id: String): finished[0]+=1)
	check(section.play(), "Section starts")
	await process_frame
	check(a.elapsed == 0.0, "Section owns the only active clock")
	section.advance(1.25)
	check(starts == [0,1,2] and is_equal_approx(b.elapsed,0.25), "Carry overshoot through empty Segment")
	check(b.get_current_block().get_node("Bg").material.get_shader_parameter("from_image") == bg, "Bg carries across Segment boundary and empty Segment")
	check(b.get_current_block().get_playback_duration() == 1.0, "Same Bg does not restart across Segments")
	section.advance(0.75)
	check(section.completed and finished[0]==1 and b.visible and not a.visible, "Section completes once and retains final display")
	section.advance(5.0)
	check(finished[0]==1, "Completed Section does not repeat notification")
	section.play()
	section.advance(0.2)
	section.stop()
	section.advance(10.0)
	check(not section.playing and is_equal_approx(a.elapsed,0.2), "Stop freezes all children")
	section.auto_advance = false
	section.play()
	section.advance(10.0)
	check(section.playing and a.completed and section.current_index==0, "Manual condition mode waits after Segment completion")
	section.next_segment()
	check(section.current_index==1 and empty.completed, "Explicit next advances when waiting")
	section.next_segment()
	section.advance(1.0)
	section.next_segment()
	check(section.completed, "Explicit progression can finish Section")
	section.auto_advance = true
	section.play()
	b.play()
	check(not section.playing and b.playing and b.visible and not a.visible, "Standalone Segment playback claims control")
	section.play()
	a.get_child(0).objects[0].text = "Edit"
	for i in 3: await process_frame
	check(not section.playing, "Editing a child stops Section")
	section.move_child(b,0)
	for i in 3: await process_frame
	section.play()
	check(section.get_current_segment()==b, "Reordering changes next playback order")
	section.advance(100.0)
	check(section.completed and not section.playing, "Moving the final Segment to the front must still complete the whole Section")
	section.stop()
	var original_id: String = b.segment_id
	b.segment_id = a.segment_id
	check(not section.play(), "Duplicate Segment IDs reject playback")
	b.segment_id = original_id
	section.queue_free()
	await process_frame
	var blank := Section.new()
	root.add_child(blank)
	blank.play()
	check(blank.completed, "Empty Section completes immediately")
	blank.queue_free()
	await process_frame
	print("Section tests: %s (%d failures)" % ["PASS" if failures == 0 else "FAIL",failures])
	quit(0 if failures == 0 else 1)
