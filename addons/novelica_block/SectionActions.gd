@tool
extends VBoxContainer
const Section = preload("res://Runtime/Godot/Book/Section.gd")
var book_mode := false
const Segment = preload("res://Runtime/Godot/Book/Segment.gd")
const Block = preload("res://Runtime/Godot/Block/Block.gd")
const Actions = preload("res://addons/novelica_block/BlockActions.gd")
var section: Control
var history: EditorUndoRedoManager
var list: ItemList
var selected := -1
var dialog: ConfirmationDialog
var _pending: Node

func _ready() -> void:
	var row := HBoxContainer.new()
	add_child(row)
	for item in [["Add Section" if book_mode else "Add Segment",_add],["Duplicate",_duplicate],["↑",_up],["↓",_down],["Remove",_remove]]:
		var button := Button.new()
		button.text = item[0]
		button.pressed.connect(item[1])
		row.add_child(button)
	list = ItemList.new()
	list.custom_minimum_size.y = 160
	list.item_selected.connect(func(index: int): selected = index)
	add_child(list)
	dialog = ConfirmationDialog.new()
	dialog.title = "Remove Section" if book_mode else "Remove Segment"
	dialog.dialog_text = "Remove this item and all its contents?"
	dialog.confirmed.connect(_confirm_remove)
	add_child(dialog)
	section.configuration_changed.connect(_refresh)
	_refresh()

func _refresh() -> void:
	list.clear()
	for segment in _items():list.add_item(str(segment.name))
	selected = mini(selected,list.item_count-1)
	if selected >= 0:list.select(selected)

static func insert(parent: Node, child: Node, index: int, owner_node: Node) -> void:
	# Segment disconnects its Block signals on exit. Queue a sync for reattachment.
	if child is Segment:
		child._queue_sync()
	parent.add_child(child,true)
	parent.move_child(child,mini(index,parent.get_child_count()-1))
	child.owner = owner_node
	_own_children(child,owner_node)

static func remove(parent: Node, child: Node) -> void:
	parent.remove_child(child)
	if child is Segment:
		for block in child.get_blocks():
			block.request_ready()

func _insert(segment: Node) -> void:
	var segments: Array = _items()
	var index: int = segments[selected].get_index()+1 if selected >= 0 else section.get_child_count()
	history.create_action("Insert Section" if book_mode else "Insert Segment",UndoRedo.MERGE_DISABLE,section)
	history.add_do_method(get_script(),"insert",section,segment,index,EditorInterface.get_edited_scene_root())
	history.add_do_reference(segment)
	history.add_undo_method(get_script(),"remove",section,segment)
	history.commit_action()

func _add() -> void:
	if book_mode:
		var created := Section.new()
		created.name = "Section"
		var child := Segment.new()
		child.add_child(Block.new())
		created.add_child(child)
		_insert(created)
		return
	var segment := Segment.new()
	var block := Block.new()
	segment.add_child(block)
	_insert(segment)

func _duplicate() -> void:
	if selected < 0:return
	var source = _items()[selected]
	if book_mode:
		var created := Section.new()
		created.name = str(source.name) + "Copy"
		created.title = source.title
		created.memo = source.memo
		created.auto_advance = source.auto_advance
		created.autoplay = source.autoplay
		created.clip_contents = source.clip_contents
		created.next_section_id = created.section_id if source.next_section_id == source.section_id else source.next_section_id
		for child in source.get_segments(): created.add_child(clone_segment(child))
		_insert(created)
		return
	_insert(clone_segment(source))

func _move(direction: int) -> void:
	var segments: Array = _items()
	var target := selected+direction
	if selected < 0 or target < 0 or target >= segments.size():return
	var child: Node = segments[selected]
	history.create_action("Reorder Section" if book_mode else "Reorder Segment",UndoRedo.MERGE_DISABLE,section)
	history.add_do_method(section,"move_child",child,segments[target].get_index())
	history.add_undo_method(section,"move_child",child,child.get_index())
	history.commit_action()
	selected = target
func _up() -> void: _move(-1)
func _down() -> void: _move(1)
func _remove() -> void:
	if selected < 0:return
	_pending = _items()[selected]
	dialog.popup_centered()
func _confirm_remove() -> void:
	if not is_instance_valid(_pending) or _pending.get_parent()!=section:return
	history.create_action("Remove Section" if book_mode else "Remove Segment",UndoRedo.MERGE_DISABLE,section)
	history.add_do_method(get_script(),"remove",section,_pending)
	history.add_undo_method(get_script(),"insert",section,_pending,_pending.get_index(),_pending.owner)
	history.add_undo_reference(_pending)
	history.commit_action()
	_pending = null
func _exit_tree() -> void:
	if is_instance_valid(section) and section.configuration_changed.is_connected(_refresh):section.configuration_changed.disconnect(_refresh)

func _items() -> Array:
	return section.get_sections() if book_mode else section.get_segments()
static func _own_children(node: Node, root: Node) -> void:
	# Bg, Objects and their descendants are transient previews.
	if node is Block: return
	for child in node.get_children():
		child.owner = root
		_own_children(child,root)

static func clone_segment(source: Segment, mode := Actions.AddNewButton.Mode.DUPLICATE_ALL) -> Segment:
	var result := Segment.new()
	result.clip_contents = source.clip_contents
	result.autoplay = source.autoplay
	for original in source.get_blocks():
		result.add_child(Actions.clone_block(original, mode))
	return result
