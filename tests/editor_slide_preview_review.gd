@tool
extends "res://tests/editor_inspector_drag_review.gd"

const PREVIEW = "res://addons/novelica_block/SlidePreview.gd"

func pose(obj: Control) -> Vector4:
	return Vector4(obj.obj_pos_x, obj.obj_pos_y, obj.obj_scale, obj.obj_rotation)

func start(entry: Resource) -> Vector4:
	return Vector4(entry.slide_from_x, entry.slide_from_y, entry.slide_from_scale, entry.slide_from_rotation)

func expand_slide(card: Control) -> void:
	card.expand()
	for child in card._body.get_children():
		if child is Button and child.text == "Slide":
			child.button_pressed = true

func _run() -> void:
	await settle(40)
	EditorInterface.open_scene_from_path("res://Examples/BlockDemo.tscn")
	await settle(25)
	var block = EditorInterface.get_edited_scene_root()
	EditorInterface.edit_node(block)
	await settle(10)
	var list = find_panel(EditorInterface.get_inspector(),"res://addons/novelica_block/InspectorObjects.gd")
	var card = list.cards[1]
	expand_slide(card)
	await settle()
	var preview = find_panel(card, PREVIEW)
	var entry = card.entry
	var end := pose(block.get_object(1))
	var other := pose(block.get_object(0))
	var undo: UndoRedo = card.history.get_history_undo_redo(card.history.get_object_history_id(block))
	var version := undo.get_version()
	check(preview != null and preview.is_visible_in_tree(), "Slide offers Preview From")
	if preview == null: get_tree().quit(1); return
	preview.button_pressed = true
	check(pose(block.get_object(1)) == start(entry), "Pinned preview shows all start values")
	check(pose(block.get_object(0)) == other and undo.get_version() == version, "Preview is isolated and does not dirty the scene")
	preview.button_pressed = false
	check(pose(block.get_object(1)) == end, "Toggle restores end pose")
	# Exercise native editor events as well as each individual field's connections.
	var spin = card.editors.slide_from_x.find_children("*","EditorSpinSlider",true,false)[0]
	EditorInterface.get_inspector().ensure_control_visible(card.editors.slide_duration)
	await settle(12)
	var viewport: Viewport = spin.get_viewport()
	var rect: Rect2 = spin.get_global_rect()
	var pos := rect.get_center()
	pos.y = rect.end.y - 3
	mouse_motion(viewport,pos,Vector2.ZERO,false)
	await settle()
	mouse_button(viewport,pos,true)
	await settle()
	mouse_motion(viewport,pos+Vector2(25,0),Vector2(25,0),true)
	await settle()
	check(pose(block.get_object(1)) == start(entry), "Native drag shows the starting pose")
	mouse_button(viewport,pos+Vector2(25,0),false)
	await settle()
	check(pose(block.get_object(1)) == end, "Native release restores the ending pose")
	pos = rect.get_center()-Vector2(0,4)
	mouse_motion(viewport,pos,Vector2.ZERO,false)
	mouse_button(viewport,pos,true)
	mouse_button(viewport,pos,false)
	await settle()
	check(pose(block.get_object(1)) == start(entry), "Native numeric input shows the starting pose")
	preview.grab_focus()
	await settle()
	check(pose(block.get_object(1)) == end, "Leaving numeric input restores the ending pose")
	for key in ["slide_from_x","slide_from_y","slide_from_scale","slide_from_rotation"]:
		var editor = card.editors[key]
		var sliders = editor.find_children("*","EditorSpinSlider",true,false)
		check(sliders.size() == 1, key+" uses one native editor")
		if sliders.is_empty(): continue
		var slider = sliders[0]
		slider.grabbed.emit()
		check(pose(block.get_object(1)) == start(entry), key+" drag begins")
		var value: float = 1.25 if key=="slide_from_scale" else 33.0
		editor.emit_changed(key,value,"",true)
		await settle()
		check(pose(block.get_object(1)) == start(entry) and entry.get(key) == value, key+" tracks changes through preview rebuild")
		slider.ungrabbed.emit()
		check(pose(block.get_object(1)) == end, key+" release restores end pose")
		slider.value_focus_entered.emit()
		check(pose(block.get_object(1)) == start(entry), key+" typing begins")
		slider.value_focus_exited.emit()
		check(pose(block.get_object(1)) == end, key+" typing ends")
	preview.button_pressed = true
	undo.undo()
	await settle()
	check(pose(block.get_object(1)) == start(entry), "Pin survives Undo")
	undo.redo()
	await settle()
	check(pose(block.get_object(1)) == start(entry), "Pin survives Redo")
	check(EditorInterface.save_scene()==OK,"Save during preview")
	await settle()
	var saved = ResourceLoader.load(block.scene_file_path,"PackedScene",ResourceLoader.CACHE_MODE_IGNORE).instantiate()
	check(saved.objects[1].obj_pos_x == end.x and saved.objects[1].slide_from_x == entry.slide_from_x, "Only authored values saved")
	saved.free()
	block.play()
	block.set_process(false)
	check(block.playing and not preview.button_pressed, "Playback clears pin")
	block.advance(4.0)
	check(pose(block.get_object(1)).is_equal_approx(end), "Playback uses the real destination")
	block.reset_preview()
	preview.button_pressed = true
	block.reset_preview()
	check(not preview.button_pressed and pose(block.get_object(1)) == end, "Reset clears pin")
	preview.button_pressed = true
	Inside.header(card).button_pressed = false
	check(pose(block.get_object(1)) == end and not preview.button_pressed, "Collapsing restores the layout")
	var main_card = list.cards[4]
	expand_slide(main_card)
	await settle()
	var main_preview = find_panel(main_card, PREVIEW)
	var content = block.get_object(4).get_node("VP/DrawRoot").get_child(0)
	var window_position: Vector2 = content.window.position
	var body_position: Vector2 = content.text_root.position
	main_preview.button_pressed = true
	check(content.window.position == window_position and content.text_root.position != body_position, "Main Text moves only the body")
	EditorInterface.inspect_object(null)
	await settle()
	check(content.text_root.position == body_position, "Leaving the Inspector restores the body")
	print("Slide preview checks: %s (%d failures)" % ["PASS" if failures == 0 else "FAIL",failures])
	get_tree().quit(0 if failures == 0 else 1)
