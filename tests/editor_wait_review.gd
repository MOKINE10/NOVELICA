@tool
extends "res://tests/editor_block_review.gd"

func _run() -> void:
	await settle(40)
	EditorInterface.open_scene_from_path("res://Examples/BookDemo.tscn")
	await settle(25)
	var book=EditorInterface.get_edited_scene_root()
	var folder := "/tmp/novelica-wait-review-"+Crypto.new().generate_random_bytes(6).hex_encode()
	preload("res://Runtime/Godot/Text/Paths.gd").set_root(folder)
	var block=book.get_node("Bell/Segment1/Block1")
	EditorInterface.edit_node(block)
	await settle(10)
	var inspector=EditorInterface.get_inspector()
	var list=find_panel(inspector,"res://addons/novelica_block/InspectorObjects.gd")
	var panel=find_panel(EditorInterface.get_base_control())
	var hold=find_property_editor(inspector,"wait")
	check(hold!=null,"Block exposes Wait")
	hold.emit_changed("wait",1.5)
	check(not list.KINDS.has("wait") and not panel.KINDS.has("wait"),"Both menus offer display objects only")
	list._kind.selected=list.KINDS.find("image")
	list._add()
	await settle()
	var idx: int = block.objects.size()-1
	var entry=block.objects[idx]
	panel.select_entry(idx)
	await settle()
	var start: float=ceilf(block.timeline_timing().hold_start) + 1.0
	panel._offset.value=start
	await settle()
	var clock=block.timeline_timing()
	check(entry.offset==start and clock.duration==start+1.5,"Offset and final hold change the timeline")
	check(not clock.gaps.is_empty() and clock.gaps.back().y==start,"The gap ends at the image")
	var canvas=panel.canvas
	var point=Vector2(canvas.LEFT+start*canvas.pixels_per_second+1,canvas.TOP+(idx+1.5)*canvas.ROW)*canvas.display_scale()
	var mouse:=InputEventMouseButton.new()
	mouse.button_index=MOUSE_BUTTON_LEFT
	mouse.pressed=true
	mouse.position=point
	canvas._gui_input(mouse)
	var move:=InputEventMouseMotion.new()
	move.position=point+Vector2(0.2*canvas.pixels_per_second*canvas.display_scale(),0)
	canvas._gui_input(move)
	check(is_equal_approx(canvas._timing.gaps.back().y,start+0.2),"Gap follows the drag preview")
	mouse.pressed=false
	canvas._gui_input(mouse)
	await settle()
	check(is_equal_approx(entry.offset,start+0.2),"Dragging across a gap uses Block time")
	var undo:UndoRedo=panel.history.get_history_undo_redo(panel.history.get_object_history_id(block))
	undo.undo()
	await settle()
	check(is_equal_approx(entry.offset,start),"Undo restores timing")
	check(EditorInterface.save_scene()==OK and book.text_sync_error.is_empty(),"Save timing with scene and Book TXT")
	await settle(8)
	var saved=ResourceLoader.load(book.scene_file_path,"PackedScene",ResourceLoader.CACHE_MODE_IGNORE).instantiate()
	var saved_block=saved.get_node("Bell/Segment1/Block1")
	check(saved_block.wait==1.5 and saved_block.objects[idx].offset==start,"Wait settings survive native save")
	saved.free()
	panel._play()
	block.set_process(false)
	check(block.playing and is_equal_approx(block.get_playback_duration(),block.timeline_timing().duration),"Timeline Play uses the saved schedule")
	print("Wait editor checks: %s (%d failures)" % ["PASS" if failures==0 else "FAIL",failures])
	get_tree().quit(0 if failures==0 else 1)
