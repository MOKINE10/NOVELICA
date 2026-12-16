extends SceneTree
var failures := 0
func _initialize() -> void: call_deferred("run")
func check(ok: bool, message: String) -> void:
	if not ok:
		failures+=1
		push_error(message)
func settle() -> void:
	for i in 5: await process_frame
func mouse_button(position: Vector2, pressed: bool) -> void:
	var event:=InputEventMouseButton.new()
	event.position=position
	event.global_position=position
	event.button_index=MOUSE_BUTTON_LEFT
	event.pressed=pressed
	root.push_input(event)
func run() -> void:
	var book=load("res://Examples/BookDemo.tscn").instantiate()
	book.autoplay=false
	root.add_child(book)
	book.set_process(false)
	await settle()
	book.play()
	book.advance(0.7)
	await settle()
	var section=book.get_current_section()
	var ui=book.get_ui_layer()
	var bar=ui.seek_bar
	check(bar.value==0.0,"Runtime slider stays at Segment 1 boundary")
	var at: Vector2=bar.global_position+Vector2(bar.size.x-4,bar.size.y/2)
	mouse_button(at,true)
	check(ui.is_seeking(),"Pointer down starts slider interaction")
	var before: float=book.elapsed
	book._process(5.0)
	check(book.elapsed==before,"Book pauses while choosing Segment")
	mouse_button(at,false)
	await settle()
	check(section.current_index==1 and book.playing,"Real slider input jumps to Segment 2")
	book.advance(0.3)
	await settle()
	check(bar.value==1.0,"Runtime slider stays at final Segment boundary")
	if DisplayServer.get_name()!="headless":root.get_texture().get_image().save_png("/tmp/novelica-ui-runtime.png")
	at=bar.global_position+Vector2(4,bar.size.y/2)
	mouse_button(at,true)
	mouse_button(at,false)
	await settle()
	check(section.current_index==0,"Slider can seek backward")
	book.advance(100.0)
	check(book.completed,"Book route still completes after seeking")
	book.queue_free()
	await process_frame
	print("UI runtime checks: %s (%d failures)"%["PASS" if failures==0 else "FAIL",failures])
	quit(0 if failures==0 else 1)
