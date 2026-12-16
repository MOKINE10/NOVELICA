@tool
extends EditorProperty

var choose := OptionButton.new()

func _init() -> void:
	add_child(choose)
	add_focusable(choose)
	choose.item_selected.connect(func(index: int):
		emit_changed(get_edited_property(), choose.get_item_metadata(index)))

func _update_property() -> void:
	var object := get_edited_object()
	if object == null: return
	choose.clear()
	choose.add_item("[Select UI Element]")
	choose.set_item_metadata(0, NodePath())
	var scene := EditorInterface.get_edited_scene_root()
	var ui := _find_ui(scene)
	if ui != null: _append_controls(ui.ui_root, ui.ui_root)
	var value: NodePath = object.get(get_edited_property())
	var selected := 0
	for i in range(1, choose.item_count):
		if choose.get_item_metadata(i) == value: selected = i
	if selected == 0 and not value.is_empty():
		choose.add_item("(Missing) " + str(value))
		selected = choose.item_count - 1
		choose.set_item_metadata(selected, value)
	choose.select(selected)

func _find_ui(node: Node) -> Node:
	if node == null: return null
	if node.has_method("get_ui_layer"): return node.get_ui_layer()
	for child in node.get_children():
		var found := _find_ui(child)
		if found != null: return found
	return null

func _append_controls(node: Node, root: Control) -> void:
	if node is Control:
		var path := root.get_path_to(node)
		choose.add_item("Root" if node == root else str(path))
		choose.set_item_metadata(choose.item_count - 1, path)
	for child in node.get_children(): _append_controls(child, root)
