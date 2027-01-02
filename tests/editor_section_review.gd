@tool
extends "res://tests/editor_block_review.gd"
func _run() -> void:
	await settle(40)
	EditorInterface.open_scene_from_path("res://tests/fixtures/Section.tscn")
	await settle(25)
	var section = EditorInterface.get_edited_scene_root()
	EditorInterface.edit_node(section)
	await settle(10)
	var panels: Array = []
	_find_panels(EditorInterface.get_base_control(),panels)
	var panel: Control
	for item in panels:
		if item.section_mode: panel = item
	check(panel != null and panel.segment == section and panel._list.item_count == 5, "Section selection binds its panel")
	Inside.play(panel).pressed.emit()
	section.set_process(false)
	section.advance(2.0)
	await settle(10)
	check(section.playing and section.current_index == 0, "Editor Section playback drives first Segment")
	var block = section.get_current_segment().get_current_block()
	check(block.objects.size() == 3 and block.objects[1].kind == "character", "Story demo has two characters and text")
	var fg = block.get_object(1).get_node("VP/DrawRoot").get_child(0)
	check(fg.texture != null, "Character material resolves from the database")
	if DisplayServer.get_name() != "headless":
		EditorInterface.get_base_control().get_viewport().get_texture().get_image().save_png("/tmp/novelica-section-editor.png")
	panel._stop.pressed.emit()
	check(not section.playing, "Section Stop works")
	panel._reset.pressed.emit()
	check(section.current_index == 0, "Section Reset returns to first Segment")
	panel._list.item_selected.emit(1)
	await settle(10)
	check(not section.playing and section.current_index == 1, "Selecting Segment previews it independently")
	EditorInterface.edit_node(section)
	await settle()
	Inside.play(panel).pressed.emit()
	section.set_process(false)
	section.advance(100.0)
	check(section.completed and section.current_index == 4, "Section automatically completes all five conversation Segments")
	for child in section.get_segments():
		check(child.owner == section and child.scene_file_path.is_empty(), "Segments must be local nodes editable from Section")
		check(child.get_blocks().size() == 2, "Demo conversation unit contains two turns")
		for item in child.get_blocks():
			check(item.owner == section and item.scene_file_path.is_empty(), "Blocks must be local nodes editable from Section")
	var target = section.get_segments()[2].get_blocks()[1]
	EditorInterface.edit_node(target)
	await settle(10)
	var inspector = find_panel(EditorInterface.get_inspector(), "res://addons/novelica_block/InspectorObjects.gd")
	check(inspector != null and inspector.block == target, "Selecting a nested Block directly exposes its component Inspector")
	var old_text: String = target.objects[0].text
	target.objects[0].text = "Edited from Section"
	await settle()
	var packed := PackedScene.new()
	check(packed.pack(section) == OK, "Section with inline descendants packs")
	check(ResourceSaver.save(packed, "/tmp/novelica-section-inline-roundtrip.tscn") == OK, "Section saves descendants together")
	var restored = load("/tmp/novelica-section-inline-roundtrip.tscn").instantiate()
	check(restored.get_segments()[2].get_blocks()[1].objects[0].text == "Edited from Section", "Nested Block edit survives Section save/reload")
	restored.free()
	target.objects[0].text = old_text
	print("Section editor checks: %s (%d failures)" % ["PASS" if failures == 0 else "FAIL",failures])
	get_tree().quit(0 if failures == 0 else 1)
func _find_panels(node: Node, found: Array) -> void:
	var script = node.get_script()
	if script != null and script.resource_path == "res://addons/novelica_block/SegmentPlayback.gd":found.append(node)
	for child in node.get_children():_find_panels(child,found)
