@tool
extends VBoxContainer
# Look at an element itself. All elements with the same design change with it.
const Design = preload("res://addons/novelica_block/Design.gd")
const LookPanel = preload("res://addons/novelica_block/LookPanel.gd")
const Styles = preload("res://Runtime/Godot/UI/UiStyles.gd")

# {folder/design: whether the shared design is edited}
static var _shared := {}
var _scene: Node
var _design := ""
var _folder := ""
var _history: EditorUndoRedoManager
var _inside: VBoxContainer
var _note: Label

func setup(scene: Node, design: String, folder: String, history: EditorUndoRedoManager) -> void:
	_scene = scene
	_design = design
	_folder = folder
	_history = history
	var row := HBoxContainer.new()
	var label := Label.new()
	label.text = "Applies to"
	row.add_child(label)
	var choose := OptionButton.new()
	if not folder.is_empty(): choose.add_item("Only " + folder.get_file())
	choose.add_item("All Books and screens")
	choose.select(choose.item_count - 1 if _shared.get(folder + "/" + design, false) else 0)
	choose.size_flags_horizontal = SIZE_EXPAND_FILL
	choose.item_selected.connect(func(index):
		_shared[folder + "/" + design] = index == choose.item_count - 1
		_show())
	row.add_child(choose)
	add_child(row)
	_note = Label.new()
	_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(_note)
	_inside = VBoxContainer.new()
	add_child(_inside)
	_show()

func _show() -> void:
	for child in _inside.get_children():
		_inside.remove_child(child)
		child.queue_free()
	var shared: bool = _folder.is_empty() or _shared.get(_folder + "/" + _design, false)
	var count := _scene.find_children("*", "Control", true, false).filter(func(node): return node.has_method("design_name") and node.design_name() == _design).size()
	_note.text = "Used by %d elements in this scene. " % count if count > 1 else ""
	_note.text += "Saving the scene saves it."
	if shared and not _folder.is_empty() and _has_own(): _note.text += " This Book has values of its own, which stay."
	var look := LookPanel.new()
	look.history = _history
	look.setup(Design.hidden_in(_scene, _design, "" if shared else _folder), [])
	_inside.add_child(look)

func _has_own() -> bool:
	var path := _folder.path_join("Style.json")
	if not FileAccess.file_exists(path): return false
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	return data is Dictionary and data.get("designs", {}).has(_design)
