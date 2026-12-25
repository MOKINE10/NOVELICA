extends SceneTree

const Block = preload("res://Runtime/Godot/Block/Block.gd")
const Entry = preload("res://Runtime/Godot/Block/BlockEntry.gd")
const Segment = preload("res://Runtime/Godot/Book/Segment.gd")
const Section = preload("res://Runtime/Godot/Book/Section.gd")
const Book = preload("res://Runtime/Godot/Book/Book.gd")
const Transition = preload("res://Runtime/Godot/Block/CharacterTransition.gd")
var failures := 0

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, message: String) -> void:
	if ok: return
	failures += 1
	push_error(message)

func character(expression: String) -> Entry:
	var entry := Entry.new()
	entry.kind = "character"
	entry.display_name = "Su"
	entry.character_id = "su"
	entry.base_name = "su"
	entry.expression_name = expression
	entry.obj_scale = 0.5
	return entry

func make_block(parent: Node, entry: Entry) -> Block:
	var block := Block.new()
	block.objects.assign([entry])
	parent.add_child(block)
	return block

func alpha(block: Block, old: float, incoming: float) -> void:
	var previous = block.get_node_or_null("Objects/Previous_0/Output")
	check(previous != null and is_equal_approx(previous.modulate.a,old), "Previous opacity at %s" % block.elapsed)
	check(is_equal_approx(block.get_object(0).get_node("Output").modulate.a,incoming), "Incoming opacity at %s" % block.elapsed)

func run() -> void:
	var a := character("su_defo")
	var b := character("su_smile")
	var same := a.duplicate()
	same.layer = 4
	same.offset = 0.2
	same.slide_enabled = true
	same.quake_enabled = true
	check(Transition.changes([same],[a],null).is_empty(), "Layer, offset and effects alone do not trigger a change")
	for key in Entry.TRANSFORM_PROPERTIES:
		var moved := a.duplicate()
		moved.set(key,true if key.begins_with("flip") else 1.0)
		check(Transition.changes([moved],[a],null).has(0),"Transform "+key)
	for key in ["base_name","expression_name","accessory_name"]:
		var changed := a.duplicate()
		changed.set(key,"different")
		check(Transition.changes([changed],[a],null).has(0), "Material "+key)
	var different := b.duplicate()
	different.character_id = "eiko"
	check(Transition.changes([different],[a],null).is_empty(), "Different character")
	different.character_id = "su"
	different.display_name = "Other"
	check(Transition.changes([different],[a],null).is_empty(), "Different object name")
	for inward in [true,false]:
		var manual := b.duplicate()
		manual.fade_enabled = true
		manual.fade_in = inward
		check(Transition.changes([manual],[a],null).is_empty(), "Manual Fade wins")
	var gone := a.duplicate()
	gone.fade_enabled = true
	gone.fade_in = false
	check(Transition.changes([b],[gone],null).is_empty(), "A faded-out character stays gone")
	var segment := Segment.new()
	var first := make_block(segment,a)
	first.wait = 0.3
	b.offset = 0.2
	b.obj_pos_x = 80.0
	var next := make_block(segment,b)
	next.wait = 0.5
	var top := Entry.new()
	top.layer = 5
	top.display_name = "Top"
	next.objects.append(top)
	root.add_child(segment)
	segment.set_process(false)
	for i in 3: await process_frame
	check(is_equal_approx(next.timeline_timing().entry_durations[0],0.25), "Timeline includes overlapping fades")
	check(segment.play(), "Starts")
	segment.advance(0.3)
	check(segment.current_index == 1 and is_equal_approx(next.get_playback_duration(),0.95), "Offset + transition + Wait")
	var old = next.get_node("Objects/Previous_0")
	check(old.obj_pos_x == 0.0 and old.get_index()+1 == next.get_object(0).get_index() and next.get_object(1).get_index() > next.get_object(0).get_index(), "Old pose directly below new layer")
	check(old.get_node("VP/DrawRoot").get_child(0).expression_name == "su_defo", "Original expression preserved")
	check(not next.get_object(0).visible and old.visible, "Old image visible before offset")
	segment.advance(0.2)
	alpha(next,1.0,0.0)
	segment.advance(0.05)
	alpha(next,1.0,0.25)
	segment.advance(0.05)
	alpha(next,1.0,0.5)
	segment.advance(0.05)
	alpha(next,1.0,0.75)
	segment.advance(0.025)
	alpha(next,0.75,0.875)
	segment.advance(0.025)
	alpha(next,0.5,1.0)
	segment.advance(0.05)
	alpha(next,0.0,1.0)
	check(not old.visible and old.is_queued_for_deletion() and next._transitions.is_empty(), "Old image released 0.25 seconds after offset")
	segment.advance(0.5)
	check(segment.completed and is_equal_approx(segment.elapsed,1.25), "Wait follows the entire change")
	await process_frame
	check(not next.has_node("Objects/Previous_0"), "No leftover after Wait")
	segment.preview_block(1)
	next.play()
	next.advance(0.3)
	alpha(next,1.0,0.5)
	next.reset_preview()
	check(not next.has_node("Objects/Previous_0") and next._transitions.is_empty(), "Reset removes temporary layers")
	b.fade_enabled = true
	b.fade_duration = 1.0
	next.play()
	next.advance(0.7)
	check(next._transitions.is_empty() and is_equal_approx(next.get_object(0).get_node("Output").modulate.a,0.5),"Authored Fade In is unchanged")
	b.fade_enabled = false
	b.slide_enabled = true
	b.slide_duration = 1.0
	b.slide_from_x = -80.0
	next.play()
	next.advance(0.4)
	alpha(next,0.5,1.0)
	check(is_equal_approx(next.get_playback_duration(),1.7) and next.get_object(0).obj_pos_x < 0.0,"Slide in parallel uses max duration")
	segment.free()
	var book := Book.new()
	var s1 := Section.new()
	var s2 := Section.new()
	book.add_child(s1)
	book.add_child(s2)
	book.first_section_id = s1.section_id
	s1.next_section_id = s2.section_id
	var x := Segment.new()
	var y := Segment.new()
	var z := Segment.new()
	s1.add_child(x)
	s1.add_child(Segment.new())
	s1.add_child(y)
	s2.add_child(z)
	make_block(x,character("su_defo")).wait = 0.1
	var smile := make_block(y,character("su_smile"))
	var final := make_block(z,character("su_smile_o"))
	root.add_child(book)
	book.set_process(false)
	for i in 3: await process_frame
	check(book.play(), "Book starts")
	book.advance(0.2)
	check(book.get_current_section() == s1 and y.get_current_block() == smile, "Cross Segment including empty Segment")
	alpha(smile,1.0,0.5)
	book.advance(0.35)
	check(book.get_current_section() == s2, "Cross Section")
	alpha(final,0.5,1.0)
	book.advance(100.0)
	check(book.completed and is_equal_approx(book.elapsed,0.6), "Automatic transitions count once")
	book.play()
	check(x.get_current_block()._transitions.is_empty(), "Replay has no stale previous pose")
	check(book.seek_segment(2), "Seek to expression change")
	alpha(smile,1.0,0.0)
	book.stop()
	check(y.play(), "Standalone Segment preview starts")
	y.advance(0.1)
	alpha(smile,1.0,0.5)
	book.free()
	# The same labels, but the variables choose another picture.
	book = Book.new()
	var db: Resource = load("res://Runtime/Godot/Character/CharacterSettings.tres").duplicate(true)
	var su: Resource = db.find_character("su")
	var wet: Resource = su.ex[0].duplicate()
	wet.label_name = "su_defo"
	wet.condition = "rain"
	wet.material = su.resolve_material("ex", "su_smile")
	var dry: String = su.resolve_material("ex", "su_defo")
	var rows: Array = su.ex.duplicate()
	rows.push_front(wet)
	su.ex.assign(rows)
	book.character_database = db
	book.variable_definitions = [{"name":"rain","type":"Bool","initial":false,"save_in":"Bookmark"}]
	var section := Section.new()
	book.add_child(section)
	book.first_section_id = section.section_id
	var p := Segment.new()
	var q := Segment.new()
	section.add_child(p)
	section.add_child(q)
	q.on_start = [{"action":"Update Variable","variable":"rain","operation":"Set","expression":"true"}] as Array[Dictionary]
	var before := make_block(p, character("su_defo"))
	before.wait = 0.5
	var after := make_block(q, character("su_defo"))
	after.wait = 0.5
	var third := make_block(q, character("su_defo"))
	third.wait = 0.5
	root.add_child(book)
	book.set_process(false)
	for i in 3: await process_frame
	check(book.play(), "Book with conditions starts " + book.last_error)
	check(before.character_paths(before._snapshots[0]).ex == dry, "The condition is false")
	book.set_variable("rain", true)
	check(before.character_paths(before._snapshots[0]).ex == dry, "The picture stays until the next Block")
	book.set_variable("rain", false)
	book.advance(0.55)
	check(p.completed and after.character_paths(after._snapshots[0]).ex == wet.material, "The condition is true")
	alpha(after, 1.0, 0.25)
	check(after.get_node("Objects/Previous_0").find_children("*", "TextureRect", true, false).any(func(node): return node.texture != null and node.texture.resource_path == dry), "The former picture fades out")
	book.advance(0.75)
	check(third.playing and third._transitions.is_empty(), "The same picture does not blend")
	book.free()
	await process_frame
	print("Character transition checks: %s (%d failures)" % ["PASS" if failures == 0 else "FAIL",failures])
	quit(0 if failures == 0 else 1)
