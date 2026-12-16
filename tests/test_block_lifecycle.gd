extends SceneTree

const Book = preload("res://Runtime/Godot/Book/Book.gd")
const Section = preload("res://Runtime/Godot/Book/Section.gd")
const Segment = preload("res://Runtime/Godot/Book/Segment.gd")
const Block = preload("res://Runtime/Godot/Block/Block.gd")
const Entry = preload("res://Runtime/Godot/Block/BlockEntry.gd")

var failures := 0
var created := 0

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)

func count_viewports(node: Node) -> void:
	if node is SubViewport:
		created += 1
		check(node.render_target_update_mode == SubViewport.UPDATE_WHEN_VISIBLE, "Only update visible textures")

func check_display(book: Book, target: Block) -> void:
	var views := book.find_children("*", "SubViewport", true, false)
	check(views.size() == 1 and target.is_ancestor_of(views[0]), "Only the selected Block owns a viewport")
	check(book.find_children("Bg", "", true, false).size() == 1 and target.has_node("Bg"), "Only one Bg")
	check(book.find_children("Objects", "", true, false).size() == 1 and target.has_node("Objects"), "Only one object root")

func run() -> void:
	var book := Book.new()
	var blocks: Array[Block] = []
	for i in 2:
		var section := Section.new()
		book.add_child(section)
		for j in 10:
			var segment := Segment.new()
			section.add_child(segment)
			for k in 5:
				var block := Block.new()
				block.objects.assign([Entry.new()])
				block.wait = 0.5
				segment.add_child(block)
				blocks.append(block)
	var sections := book.get_sections()
	book.first_section_id = sections[1].section_id
	sections[1].next_section_id = sections[0].section_id
	node_added.connect(count_viewports)
	root.add_child(book)
	book.set_process(false)
	await process_frame
	check(created == 1, "No temporary rendering of the other 99 Blocks during load")
	check_display(book, blocks[50])
	blocks[4].objects[0].obj_pos_x = 100
	await process_frame
	check(created == 1 and blocks[4].get_object(0) == null, "An inactive edit does not allocate a display")
	var old := blocks[50].get_object(0)
	blocks[6].wait = 0.6
	blocks[4].play()
	check_display(book, blocks[4])
	check(created == 2 and not is_instance_valid(old), "Direct Play replaces the preview exactly once")
	check(blocks[4].get_object(0).obj_pos_x == 100, "Inactive edits appear at playback")
	await process_frame
	await process_frame
	check(blocks[4].playing and blocks[4].elapsed > 0, "Pending changes elsewhere do not stop direct Play")
	blocks[6].wait = 0.5
	await process_frame
	check(book.seek_segment(9), "Seek skips intermediate displays")
	check_display(book, blocks[45])
	check(created == 3, "Seek builds just the destination")
	book.stop()
	check_display(book, blocks[45])
	book.play()
	book.advance(51.0)
	check(book.completed and is_equal_approx(book.elapsed, 50.0), "Cross both Sections in one advance")
	check_display(book, blocks[49])
	check(blocks[45].playback_entries().is_empty(), "Inactive snapshots are released")
	root.remove_child(book)
	check(book.find_children("*", "SubViewport", true, false).is_empty(), "Detached tree has no displays")
	created = 0
	root.add_child(book)
	await process_frame
	check(created == 1, "Restoring an existing tree builds only the selected preview")
	check_display(book, blocks[50])
	blocks[50].objects[0].obj_pos_x = -40
	await process_frame
	check(blocks[50].get_object(0).obj_pos_x == -40, "Resource edits reconnect on re-entry")
	book.hide()
	check(blocks[50].get_object(0) == null, "Hidden preview released")
	book.show()
	await process_frame
	check_display(book, blocks[50])
	book.free()
	print("Block lifecycle checks: %s (%d failures)" % ["PASS" if failures == 0 else "FAIL", failures])
	quit(0 if failures == 0 else 1)
