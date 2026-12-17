@tool
extends "res://tests/editor_block_review.gd"
func _run() -> void:
	await settle(40)
	EditorInterface.open_scene_from_path("res://tests/fixtures/Section.tscn")
	await settle(20)
	var section = EditorInterface.get_edited_scene_root()
	var original_name: StringName = section.name
	EditorInterface.edit_node(section)
	await settle(10)
	var actions = find_panel(EditorInterface.get_inspector(),"res://addons/novelica_block/SectionActions.gd")
	check(actions != null,"Section Inspector exposes editing actions")
	if actions == null:
		get_tree().quit(1)
		return
	var count: int = section.get_segments().size()
	var first = section.get_segments()[0]
	var undo: UndoRedo = actions.history.get_history_undo_redo(actions.history.get_object_history_id(section))
	actions.selected = 0
	actions._duplicate()
	await settle()
	var copy = section.get_segments()[1]
	check(section.get_segments().size()==count+1 and copy.segment_id!=first.segment_id,"Duplicate inserts with new Segment identity")
	check(copy.get_blocks()[0].block_id!=first.get_blocks()[0].block_id and copy.get_blocks()[0].objects[0]!=first.get_blocks()[0].objects[0],"Duplicate isolates Block identity and settings")
	actions.selected = 1
	actions._down()
	await settle()
	check(section.get_segments()[2]==copy,"Down reorders Segment")
	undo.undo()
	await settle()
	check(section.get_segments()[1]==copy,"Undo restores ordering")
	actions.selected = 1
	actions._remove()
	check(actions.dialog.visible and copy.get_parent()==section,"Removal requires confirmation")
	actions.dialog.confirmed.emit()
	actions.dialog.hide()
	await settle()
	check(section.get_segments().size()==count,"Remove deletes selected Segment")
	undo.undo()
	await settle()
	check(section.get_segments()[1]==copy,"Undo restores removed Segment")
	actions.selected = 0
	actions._add()
	await settle()
	check(section.get_segments()[1].get_blocks().size()==1,"Add inserts an empty editable Block in a new Segment")
	for i in section.get_segments().size():check(str(section.get_segments()[i].name)=="Segment%d"%(i+1),"Names remain sequential")
	check(section.name == original_name,"Section name is preserved")
	section.title="Test Title"
	section.memo="Test Memo"
	var packed := PackedScene.new()
	packed.pack(section)
	var restored = packed.instantiate()
	check(restored.title=="Test Title" and restored.memo=="Test Memo","Title and Memo persist")
	restored.free()
	check(EditorInterface.save_scene() == OK, "Save the isolated demo before playback")
	await settle()
	check(section.play(),"Modified Section remains playable")
	section.stop()
	print("Section actions checks: %s (%d failures)" % ["PASS" if failures==0 else "FAIL",failures])
	get_tree().quit(0 if failures==0 else 1)
