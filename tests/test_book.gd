extends SceneTree
const Book = preload("res://Runtime/Godot/Book/Book.gd")
const Section = preload("res://Runtime/Godot/Book/Section.gd")
var failures := 0
func _initialize() -> void:call_deferred("run")
func check(ok: bool, message: String) -> void:
	if not ok:
		failures+=1
		push_error(message)
func run() -> void:
	var book = load("res://Examples/BookDemo.tscn").instantiate()
	book.autoplay=false
	root.add_child(book)
	book.set_process(false)
	for i in 3:await process_frame
	var order: Array[String] = []
	book.section_started.connect(func(_index: int,id: String):order.append(id))
	var sections: Array = book.get_sections()
	var first=sections[1]
	var second=sections[2]
	var last=sections[0]
	check(book.play(),"Book validates")
	book.advance(100.0)
	check(book.completed and order==[first.section_id,second.section_id,last.section_id],"Routing follows IDs rather than tree order")
	book.move_child(second,0)
	second.name="RenamedSection"
	for i in 3:await process_frame
	order.clear()
	book.play()
	book.advance(100.0)
	check(book.completed and order==[first.section_id,second.section_id,last.section_id],"Reorder and rename preserve route")
	check(second.name=="RenamedSection","Section must not auto-rename")
	first.next_section_id="missing"
	check(not book.play(),"Dangling route rejected")
	first.next_section_id=second.section_id
	book.first_section_id="missing"
	check(not book.play(),"Missing start rejected")
	book.first_section_id=first.section_id
	book.play()
	book.advance(0.1)
	book.stop()
	book.advance(100.0)
	check(not book.completed,"Stop does not finish Book")
	book.play()
	second.play()
	check(not book.playing and second.playing,"Standalone Section playback claims control")
	book.queue_free()
	await process_frame
	var cycle:=Book.new()
	var a:=Section.new()
	var b:=Section.new()
	cycle.add_child(a)
	cycle.add_child(b)
	cycle.first_section_id=a.section_id
	a.next_section_id=b.section_id
	b.next_section_id=a.section_id
	root.add_child(cycle)
	cycle.set_process(false)
	cycle.play()
	check(not cycle.playing and not cycle.last_error.is_empty(),"Zero-time cycle stops without freezing")
	cycle.queue_free()
	await process_frame
	print("Book tests: %s (%d failures)"%["PASS" if failures==0 else "FAIL",failures])
	quit(0 if failures==0 else 1)
