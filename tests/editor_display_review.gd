@tool
extends "res://tests/editor_block_review.gd"
# Run only as a temporary plugin in an isolated project copy.
# The order of a design, and the
# preview of a Block on screens of other shapes.
const Data = preload("res://addons/novelica_block/DesignData.gd")
const Links = preload("res://addons/novelica_block/DesignLinks.gd")
const Styles = preload("res://Runtime/Godot/UI/UiStyles.gd")
const View = preload("res://Runtime/Godot/Game/ScreenView.gd")

func text(path: String) -> String: return FileAccess.get_file_as_string(path)

func save() -> void:
	EditorInterface.save_scene()
	await settle()

func check_design() -> void:
	var before := text(Styles.STANDARD)
	Links.open("PlaybackButtons1", "")
	await settle(10)
	var root: Control = EditorInterface.get_edited_scene_root()
	check(root.get("body/order") == PackedStringArray(["previous", "restart", "pause", "next"]), "The usual values are shown: %s" % [root.get("body/order")])
	var places := func(): return root.TREES.PlaybackButtons.slice(1).map(func(part): return root._copies[part][0].position.x)
	var first: Array = places.call()
	check(first[0] < first[1] and first[1] < first[2] and first[2] < first[3], "The usual order: %s" % [first])
	root.set("body/order", PackedStringArray(["next", "pause", "restart", "previous"]))
	await settle()
	var second: Array = places.call()
	check(second[0] > second[1] and second[1] > second[2] and second[2] > second[3], "The preview follows: %s" % [second])
	await save()
	var design: Dictionary = Styles.standard().data.designs.PlaybackButtons1
	check(design.body.order == ["next", "pause", "restart", "previous"], "Written to Style.json: %s" % [design.body])
	root.set("body/order", PackedStringArray(["next", "nothing"]))
	await save()
	check(Styles.standard().data.designs.PlaybackButtons1.body.order.size() == 4, "An unknown part is not saved")
	root.set("body/order", PackedStringArray(["previous", "restart", "pause", "next"]))
	await save()
	var file := FileAccess.open(Styles.STANDARD, FileAccess.WRITE)
	file.store_string(before)
	file.close()
	Styles.renew()

# What the 2D view shows at a place of the Block.
func at(block: Control, place: Vector2) -> Color:
	var view := EditorInterface.get_editor_viewport_2d()
	var spot := view.get_global_canvas_transform() * (block.get_global_transform() * place)
	return view.get_texture().get_image().get_pixelv(Vector2i(spot))

func check_block() -> void:
	EditorInterface.open_scene_from_path("res://Books/SuKawaii.tscn")
	await settle(20)
	var root: Control = EditorInterface.get_edited_scene_root()
	var block: Control = null
	for section in root.get_sections():
		for segment in section.get_segments():
			for item in segment.get_blocks():
				if block == null and item.objects.any(func(entry): return entry != null and entry.kind == "main_text"):
					block = item
					EditorInterface.edit_node(segment)
	await settle(10)
	EditorInterface.edit_node(block)
	await settle(10)
	var index: int = block.objects.find_custom(func(entry): return entry != null and entry.kind == "main_text")
	var obj: Control = block.get_object(index)
	check(obj != null, "A Block with a text is shown")
	if obj == null: return
	var usual: Vector2 = Inside.content(obj).window.position
	View.shared().show_preview(Vector2(1920, 1440), {"fit": "Responsive"}, "4:3")
	await settle()
	obj = block.get_object(index)
	check(Inside.content(obj).window.position.is_equal_approx(usual + Vector2(0, 360)) and is_equal_approx(obj.scale.x, 0.75), "The text window on 4:3: %s %s" % [Inside.content(obj).window.position, obj.scale])
	check(is_instance_valid(block._edge) and is_equal_approx(block.get_node("Bg").position.x, 240.0), "The screen has a line around it: %s" % block.get_node("Bg").position)
	check(not block.get_children().has(block._edge) and block._edge.owner == null, "The line is not a part of the scene")
	if DisplayServer.get_name() != "headless":
		# A picture which is wider than the screen ends at the line.
		var wide := ColorRect.new()
		wide.color = Color.MAGENTA
		wide.position = Vector2(-200, 300)
		wide.size = Vector2(2400, 200)
		block.get_node("Objects").add_child(wide)
		await settle(6)
		var inside_of := at(block, Vector2(960, 400))
		var outside := at(block, Vector2(120, 400))
		check(inside_of.is_equal_approx(Color.MAGENTA), "Drawn inside: %s" % inside_of)
		check(not outside.is_equal_approx(Color.MAGENTA) and not outside.is_equal_approx(Color("#202428")), "Neither drawn nor painted outside: %s" % outside)
		check(at(block, Vector2(238, 250)).is_equal_approx(block.EDGE) and at(block, Vector2(960, -2)).is_equal_approx(block.EDGE), "The line, also above the Block: %s %s" % [at(block, Vector2(238, 250)), at(block, Vector2(960, -2))])
		View.shared().show_preview(Vector2.ZERO)
		await settle(6)
		check(at(block, Vector2(120, 400)).is_equal_approx(Color.MAGENTA), "Whole again")
		wide.free()
	View.shared().show_preview(Vector2.ZERO)
	await settle()
	obj = block.get_object(index)
	check(Inside.content(obj).window.position == usual and obj.scale == Vector2.ONE and not is_instance_valid(block._edge), "As edited again")
	var packed := PackedScene.new()
	packed.pack(root)
	check(packed.can_instantiate(), "The scene can still be saved")

# Where an element is drawn, in the units of the Book.
func drawn(layer: CanvasLayer, path: String) -> Rect2:
	return layer.transform * layer.ui_root.get_node(path).get_global_rect()

func copies(layer: Node) -> Array: return layer.get_children(true).filter(func(node): return node is NovelicaUI)

# The elements of a Book on the previewed screen, which is a copy of them.
func check_ui() -> void:
	var root: Control = EditorInterface.get_edited_scene_root()
	var layer: NovelicaUI = root.get_ui_layer()
	var button := NovelicaButton.new()
	button.name = "Corner"
	layer.ui_root.add_child(button)
	button.owner = root
	button.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	button.offset_left = -380.0
	button.offset_top = -120.0
	button.offset_right = -20.0
	button.offset_bottom = -20.0
	await settle(10)
	var before := var_to_str(_places(layer.ui_root))
	var usual := drawn(layer, "Corner")
	var bar := drawn(layer, "SeekBar")
	check(usual.end.is_equal_approx(Vector2(1900, 1060)), "The usual place: %s" % usual)
	View.shared().show_preview(Vector2(1920, 1440), {"fit": "Responsive"}, "4:3")
	await settle(15)
	var found := copies(layer)
	check(found.size() == 1 and root.get_ui_layer() == layer, "One copy, and the Book keeps its own: %s" % [found])
	if found.is_empty(): return
	var copy: NovelicaUI = found[0]
	var outer := 0.75
	var scale: float = copy.transform.get_scale().x
	check(scale <= outer + 0.001 and scale > 0.3, "As large as there is room: %s" % scale)
	check(drawn(copy, "Corner").end.distance_to(Vector2(1680, 1080) - Vector2(20, 20) * scale) < 1.0, "In the corner of 4:3: %s" % drawn(copy, "Corner"))
	check(Rect2(239, 0, 1442, 1080).encloses(drawn(copy, "SeekBar")), "The seek bar goes with the text: %s" % drawn(copy, "SeekBar"))
	check(var_to_str(_places(layer.ui_root)) == before, "The elements of the scene stay")
	button.hide()
	await settle(4)
	check(not copy.ui_root.get_node("Corner").visible, "The eye counts")
	button.show()
	var history := EditorInterface.get_editor_undo_redo()
	history.create_action("Move", UndoRedo.MERGE_DISABLE, root)
	history.add_do_property(button, "offset_top", -170.0)
	history.add_do_property(button, "offset_bottom", -70.0)
	history.add_undo_property(button, "offset_top", -120.0)
	history.add_undo_property(button, "offset_bottom", -20.0)
	history.commit_action()
	await get_tree().create_timer(0.8).timeout
	found = copies(layer)
	check(found.size() == 1 and absf(drawn(found[0], "Corner").end.y - (1080.0 - 70.0 * scale)) < 1.0, "A change is seen at once: %s" % drawn(found[0], "Corner"))
	history.get_history_undo_redo(history.get_object_history_id(root)).undo()
	# As the editor says after Undo.
	history.version_changed.emit()
	await get_tree().create_timer(0.8).timeout
	var packed := PackedScene.new()
	packed.pack(root)
	var state := packed.get_state()
	check(range(state.get_node_count()).all(func(i): return state.get_node_name(i) != &"ControllerUI"), "The copy is not saved")
	View.shared().show_preview(Vector2(2560, 1080), {"fit": "Responsive"}, "21:9")
	await settle(10)
	scale = copies(layer)[0].transform.get_scale().x
	check(drawn(copies(layer)[0], "Corner").end.distance_to(Vector2(1920, 945) - Vector2(20, 20) * scale) < 1.0, "In the corner of 21:9: %s" % drawn(copies(layer)[0], "Corner"))
	View.shared().show_preview(Vector2.ZERO)
	await settle(6)
	check(copies(layer).is_empty() and View.shared().elements == 0.0, "No copy without a preview")
	check(var_to_str(_places(layer.ui_root)) == before and drawn(layer, "SeekBar").is_equal_approx(bar), "As before")
	button.free()
	await settle()

func _find_plugin() -> Node:
	for node in get_tree().root.find_children("*", "EditorPlugin", true, false):
		if node.has_method("preview_text"): return node
	return null

# The text over the 2D view.
func check_name() -> void:
	var plugin := _find_plugin()
	check(plugin != null, "The plugin is there")
	if plugin == null: return
	for index in range(1, plugin._shape.item_count):
		plugin._show_shape(index)
		var shape: String = plugin.desk.shape
		check(plugin.preview_text().begins_with(shape + " in preview"), "The name: " + plugin.preview_text())
	plugin._show_shape(0)

func _places(root: Node) -> Array:
	return root.get_children().filter(func(node): return node is Control).map(func(node): return [node.name, node.offset_left, node.offset_top, node.offset_right, node.offset_bottom, node.anchor_left, node.anchor_bottom])

func _run() -> void:
	await check_design()
	await check_block()
	await check_ui()
	check_name()
	print("Editor display review: %s (%d failures)" % ["PASS" if failures == 0 else "FAIL", failures])
	get_tree().quit(0 if failures == 0 else 1)
