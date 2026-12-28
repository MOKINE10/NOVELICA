@tool
extends VBoxContainer
# All elements of the UI of a Book or of a screen at a glance. A press leads to
# the element. Is Shown is the same value as in the Inspector of the element.
const Elements = preload("res://Runtime/Godot/UI/UiElements.gd")
const Shown = preload("res://Runtime/Godot/UI/Shown.gd")
const ShownEditor = preload("res://addons/novelica_block/ShownEditor.gd")
# Types which have another name for the author.
const NAMES := {"Press": "PressButton"}
const ROW := 26
# What is folded in, by the paths in the scene. {path: true}
static var _folded := {}

var history: EditorUndoRedoManager
# The node which holds the elements.
var root: Node
var tree := Tree.new()
var _drawn := []
var _since := 0.0

func setup(of: Node) -> void:
	root = of
	var title := Label.new()
	title.text = "Elements"
	title.theme_type_variation = &"HeaderSmall"
	add_child(title)
	tree.columns = 3
	tree.hide_root = true
	tree.column_titles_visible = true
	for i in 3: tree.set_column_title(i, ["Name", "Kind", "Is Shown"][i])
	tree.set_column_expand_ratio(0, 3)
	tree.set_column_expand_ratio(1, 2)
	tree.set_column_expand(2, false)
	tree.select_mode = Tree.SELECT_ROW
	tree.item_edited.connect(func():
		var item := tree.get_edited()
		var node := instance_from_id(item.get_metadata(0)) as Control
		if node != null: ShownEditor.put(node, item.is_checked(2), history))
	tree.item_mouse_selected.connect(func(at, button):
		if button == MOUSE_BUTTON_LEFT and tree.get_column_at_position(at) < 2: open.call_deferred(tree.get_selected()))
	tree.item_activated.connect(func(): open.call_deferred(tree.get_selected()))
	tree.item_collapsed.connect(func(item):
		var node := instance_from_id(item.get_metadata(0)) as Node if item.get_metadata(0) != null else null
		if node != null: _folded[str(node.get_path())] = item.collapsed)
	add_child(tree)

func _ready() -> void:
	tree.set_column_custom_minimum_width(2, int(90 * EditorInterface.get_editor_scale()))
	refresh()

func _process(delta: float) -> void:
	_since += delta
	if _since < 0.25 or not is_visible_in_tree(): return
	_since = 0.0
	refresh()

# What the author has placed, as [node, depth], from the top of the scene tree.
static func placed(from: Node, depth := 0) -> Array:
	var result := []
	for child in from.get_children():
		if not child is Control or child.owner == null: continue
		result.append([child, depth])
		result.append_array(placed(child, depth + 1))
	return result

static func kind_of(node: Node) -> String:
	var type := Elements.type_of(node)
	return NAMES.get(type, type)

func open(item: TreeItem) -> void:
	if item == null: return
	var node := instance_from_id(item.get_metadata(0)) as Node
	if node != null: EditorInterface.edit_node(node)

func refresh() -> void:
	if not is_instance_valid(root) or not root.is_inside_tree(): return
	var now := placed(root).map(func(entry): return [entry[0].get_instance_id(), entry[1], str(entry[0].name), kind_of(entry[0]), Shown.authored(entry[0])])
	if now == _drawn and tree.get_root() != null: return
	_drawn = now
	tree.clear()
	var parents := [tree.create_item()]
	for entry in now:
		parents.resize(entry[1] + 1)
		var item := tree.create_item(parents[-1])
		parents.append(item)
		item.set_metadata(0, entry[0])
		item.set_text(0, entry[2])
		item.set_text(1, entry[3])
		item.set_cell_mode(2, TreeItem.CELL_MODE_CHECK)
		item.set_checked(2, entry[4])
		item.set_editable(2, true)
		item.set_tooltip_text(2, "The game begins with this element shown.")
	for item in _items(tree.get_root()):
		var path := str((instance_from_id(item.get_metadata(0)) as Node).get_path())
		item.set_collapsed(_folded.get(path, true) and item.get_first_child() != null)
	tree.custom_minimum_size.y = ROW * clampi(root.get_child_count() + 2, 4, 14) * EditorInterface.get_editor_scale()

static func _items(from: TreeItem) -> Array:
	var result := []
	for item in from.get_children():
		result.append(item)
		result.append_array(_items(item))
	return result
