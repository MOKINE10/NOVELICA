@tool
extends EditorProperty

const Block = preload("res://Runtime/Godot/Block/Block.gd")
var choose := OptionButton.new()
var _block: Block

func _init() -> void:
	add_child(choose)
	add_focusable(choose)
	choose.fit_to_longest_item = false
	choose.item_selected.connect(func(index: int):
		emit_changed(get_edited_property(), choose.get_item_metadata(index)))

func _find_block(node: Node, command: Resource) -> Block:
	if node is Block:
		return node if node.ui_controls.has(command) else null
	if node != null:
		for child in node.get_children():
			var found := _find_block(child, command)
			if found != null: return found
	return null

func _owner_block(command: Resource) -> Block:
	# A shared command can occur in several Blocks. Prefer the enclosing inspector.
	var parent := get_parent()
	while parent != null:
		if parent is EditorInspector:
			var owner_object = parent.get_edited_object()
			if owner_object is Block and owner_object.ui_controls.has(command): return owner_object
		parent = parent.get_parent()
	for node in EditorInterface.get_selection().get_selected_nodes():
		if node is Block and node.ui_controls.has(command): return node
	return _find_block(EditorInterface.get_edited_scene_root(), command)

func _update_property() -> void:
	var command := get_edited_object() as Resource
	if command == null: return
	if not is_instance_valid(_block) or not _block.ui_controls.has(command):
		_disconnect_block()
		_block = _owner_block(command)
		if _block != null: _block.configuration_changed.connect(_refresh)
	_refresh()

func _refresh() -> void:
	var command := get_edited_object()
	if command == null: return
	var value: String = command.get(get_edited_property())
	choose.clear()
	choose.add_item("[First Main Text]")
	choose.set_item_metadata(0, "")
	var selected := 0
	if is_instance_valid(_block):
		for entry in _block.objects:
			if entry == null or entry.kind != "main_text" or entry.display_name.is_empty(): continue
			choose.add_item(entry.display_name)
			choose.set_item_metadata(choose.item_count - 1, entry.display_name)
			if entry.display_name == value: selected = choose.item_count - 1
	if choose.item_count == 1: choose.set_item_text(0, "[First Main Text] (None)")
	if selected == 0 and not value.is_empty():
		choose.add_item("(Missing) " + value)
		selected = choose.item_count - 1
		choose.set_item_metadata(selected, value)
	choose.select(selected)

func _disconnect_block() -> void:
	if is_instance_valid(_block) and _block.configuration_changed.is_connected(_refresh):
		_block.configuration_changed.disconnect(_refresh)
	_block = null

func _exit_tree() -> void:
	_disconnect_block()
