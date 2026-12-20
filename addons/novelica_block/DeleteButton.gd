@tool
extends Button

const Block = preload("res://Runtime/Godot/Block/Block.gd")
const Segment = preload("res://Runtime/Godot/Book/Segment.gd")
const Route = preload("res://Runtime/Godot/Book/Route.gd")
const Section = preload("res://Runtime/Godot/Book/Section.gd")

var dialog := ConfirmationDialog.new()
var _target: Node
var _history: EditorUndoRedoManager
var _remove: Callable
var _insert: Callable

func setup(target: Node, history: EditorUndoRedoManager, remove: Callable, insert: Callable) -> void:
	_target = target
	_history = history
	_remove = remove
	_insert = insert
	text = "Delete"
	disabled = not _can_delete()
	dialog.title = "Delete Block" if target is Block else "Delete Segment"
	dialog.ok_button_text = "Delete"
	dialog.confirmed.connect(_confirmed, CONNECT_DEFERRED)
	add_child(dialog)
	pressed.connect(_prompt)

func _can_delete() -> bool:
	var root := EditorInterface.get_edited_scene_root()
	if not is_instance_valid(_target) or root == null or _target == root or not root.is_ancestor_of(_target):
		return false
	var parent := _target.get_parent()
	return (_target is Block and parent is Segment) or (_target is Segment and (parent is Section or parent is Route))

func _prompt() -> void:
	if not _can_delete(): return
	var path := EditorInterface.get_edited_scene_root().get_path_to(_target)
	dialog.dialog_text = "Delete %s?" % path
	if _target is Segment:
		var count: int = _target.get_blocks().size()
		dialog.dialog_text += "\nThis also deletes %d %s." % [count, "Block" if count == 1 else "Blocks"]
	dialog.popup_centered()
	dialog.get_cancel_button().grab_focus()

func _confirmed() -> void:
	if not _can_delete(): return
	var parent := _target.get_parent()
	var siblings: Array = parent.get_blocks() if _target is Block else parent.get_segments()
	var index := siblings.find(_target)
	var next := parent
	if index + 1 < siblings.size():
		next = siblings[index + 1]
	elif index > 0:
		next = siblings[index - 1]
	var restore := _insert.bind(parent, _target, _target.get_index(), _target.owner)
	_history.create_action(dialog.title, UndoRedo.MERGE_DISABLE, parent)
	_history.add_do_method(get_script(), "apply_change", _remove.bind(parent, _target), next)
	_history.add_undo_method(get_script(), "apply_change", restore, _target)
	_history.add_undo_reference(_target)
	_history.commit_action()

# The Inspector button itself goes away on selection change. History only retains static methods.
static func apply_change(change: Callable, focus: Node) -> void:
	change.call()
	# Let Segment and Section update their lists and renumber before previewing the selection.
	select_node.call_deferred(focus)

static func select_node(node: Node) -> void:
	var root := EditorInterface.get_edited_scene_root()
	if not is_instance_valid(node) or root == null or (node != root and not root.is_ancestor_of(node)):
		return
	var selection := EditorInterface.get_selection()
	selection.clear()
	selection.add_node(node)
	EditorInterface.edit_node(node)
