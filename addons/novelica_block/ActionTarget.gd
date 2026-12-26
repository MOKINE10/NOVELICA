@tool
extends EditorProperty
# Where an action of a button leads: a Segment, or a Panel or screen to open.
# A screen of another game can be typed.
const Builder = preload("res://Runtime/Godot/Game/ScreenBuilder.gd")
var line := LineEdit.new()
var choose := MenuButton.new()
var _values := []

func _init() -> void:
	var row := HBoxContainer.new()
	line.size_flags_horizontal = SIZE_EXPAND_FILL
	line.text_submitted.connect(func(_text): line.release_focus())
	line.focus_exited.connect(func():
		if line.editable and get_edited_object() != null and line.text != get_edited_object().get(get_edited_property()): emit_changed(get_edited_property(), line.text))
	row.add_child(line)
	choose.text = "▼"
	choose.flat = false
	choose.get_popup().index_pressed.connect(func(index: int): emit_changed(get_edited_property(), _values[index]))
	row.add_child(choose)
	add_child(row)
	add_focusable(line)

func _add(text: String, value: String) -> void:
	choose.get_popup().add_item(text)
	_values.append(value)

func _update_property() -> void:
	var object := get_edited_object()
	if object == null: return
	var value: String = object.get(get_edited_property())
	var book := _find_book(EditorInterface.get_edited_scene_root())
	choose.get_popup().clear()
	_values.clear()
	line.text = value
	if get_edited_property() == "segment":
		line.editable = false
		line.placeholder_text = "Select Segment"
		if book != null:
			for section in book.get_sections():
				for segment in section.get_segments():
					_add(str(section.name) + " / " + str(section.get_path_to(segment)).replace("/", " / "), segment.segment_id)
					if segment.segment_id == value: line.text = choose.get_popup().get_item_text(_values.size() - 1)
		if line.text == value and not value.is_empty(): line.text = "(Missing) " + value
		line.tooltip_text = line.text
	else:
		line.placeholder_text = "The Panel around it" if object.action == "Close" else "Select Panel or Screen"
		var layer: Node = book.get_ui_layer() if book != null else null
		if layer != null:
			for node in layer.ui_root.find_children("*", "Control", true, false):
				if node is NovelicaPanel and not node is NovelicaInputPanel: _add(str(layer.ui_root.get_path_to(node)), str(layer.ui_root.get_path_to(node)))
		var builder := Builder.new()
		if object.action == "Open" and builder.read(Builder.STANDARD):
			for screen in builder.data.screens.keys().filter(func(name): return builder.data.screens[name].role == "Screen" and name not in ["Startup", "Loading", "Title"]):
				if screen not in _values: _add("Screen: " + screen, screen)
	choose.disabled = _values.is_empty()

func _find_book(node: Node) -> Node:
	if node == null or node.has_method("get_ui_layer"): return node
	for child in node.get_children():
		var found := _find_book(child)
		if found != null: return found
	return null
