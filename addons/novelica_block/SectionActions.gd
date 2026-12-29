@tool
extends VBoxContainer
const Group = preload("res://Runtime/Godot/Book/Group.gd")
const Route = preload("res://Runtime/Godot/Book/Route.gd")
const TreeData = preload("res://Runtime/Godot/Book/BranchTree.gd")
const Functional = preload("res://Runtime/Godot/Book/Functional.gd")
const Section = preload("res://Runtime/Godot/Book/Section.gd")
var book_mode := false
const AudioPlan = preload("res://Core/Audio/AudioPlan.gd")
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
	var row := HFlowContainer.new()
	add_child(row)
	var kind := "Section" if book_mode else ("Route" if section is Group else "Segment")
	var tools := [["Add " + kind, _add]]
	if not book_mode and not section is Group and not section is Functional: tools.append(["Add Group", _add_group])
	if book_mode: tools.append(["Add Functional Segment", func(): EditorInterface.edit_node(add_functional(section, history))])
	tools.append_array([["Duplicate",_duplicate],["↑",_up],["↓",_down],["Remove",_remove]])
	for item in tools:
		var button := Button.new()
		button.text = item[0]
		button.pressed.connect(item[1])
		row.add_child(button)
	list = ItemList.new()
	list.custom_minimum_size.y = 160
	list.item_selected.connect(func(index: int): selected = index)
	add_child(list)
	dialog = ConfirmationDialog.new()
	dialog.title = "Remove " + kind
	dialog.dialog_text = "Remove this item and all its contents?"
	dialog.confirmed.connect(_confirm_remove)
	add_child(dialog)
	section.configuration_changed.connect(_refresh)
	if section is Route:
		var parent := TreeData.section_of(section)
		if parent != null: parent.configuration_changed.connect(_refresh)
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

static func new_route() -> Control:
	var route := Route.new()
	route.name = "Route"
	var segment := Segment.new()
	segment.add_child(Block.new())
	route.add_child(segment)
	return route

static func new_group() -> Group:
	var group := Group.new()
	group.name = "Group"
	var first := new_route()
	first.name = "RouteA"
	first.condition = "choice"
	group.add_child(first)
	var fallback := new_route()
	fallback.name = "RouteB"
	group.add_child(fallback)
	return group

func _add_group() -> void:
	_insert(new_group())

func _add() -> void:
	if section is Group:
		_insert(new_route())
		return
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
	if section is Functional: segment.name = "Function1"
	_insert(segment)

func _duplicate() -> void:
	if selected < 0:return
	var source = _items()[selected]
	if book_mode:
		var created := Section.new()
		created.name = str(source.name) + "Copy"
		created.title = source.title
		created.memo = source.memo
		created.autoplay = source.autoplay
		created.clip_contents = source.clip_contents
		created.next_section_id = created.section_id if source.next_section_id == source.section_id else source.next_section_id
		_clone_children(source, created)
		_insert(created)
		return
	var container := Control.new()
	_clone_children(section, container, source)
	var copy := container.get_child(0)
	container.remove_child(copy)
	container.free()
	_insert(copy)

static func _clone_children(source: Node, parent: Node, single: Node = null) -> void:
	var ids := {}
	var copies := []
	var queue := [[source, parent]]
	while not queue.is_empty():
		var pair: Array = queue.pop_back()
		for child in TreeData.items(pair[0]):
			if single != null and pair[0] == source and child != single: continue
			var copy: Control
			if child is Segment:
				copy = clone_segment(child)
				ids[child.segment_id] = copy.segment_id
				copies.append(copy)
			else:
				copy = child.get_script().new()
				copy.name = child.name
				if child is Group:
					copy.label = child.label
					copy.seek_length_mode = child.seek_length_mode
					copy.fixed_length = child.fixed_length
					copy.bgm_fade_out = child.bgm_fade_out
					copy.ambient_fade_out = child.ambient_fade_out
				else: copy.condition = child.condition
				queue.append([child, copy])
			pair[1].add_child(copy, true)
	for copy in copies:
		for op in copy.on_start + copy.on_end:
			if op.action == "Set Next Segment":
				for key in ["segment_id", "fallback"]:
					if ids.has(op.get(key, "")): op[key] = ids[op[key]]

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
	return section.get_sections() if book_mode else TreeData.items(section)
static func _own_children(node: Node, root: Node) -> void:
	# Bg, Objects and their descendants are transient previews.
	if node is Block: return
	for child in node.get_children():
		child.owner = root
		_own_children(child,root)

# The same calls again, which are others for the answers and the translations.
static func fresh_calls(steps: Array) -> Array:
	var result := steps.duplicate(true)
	for step in result:
		if step.get("action") == "Call Segment": step.call_id = Crypto.new().generate_random_bytes(8).hex_encode()
	return result

# A new Functional Segment, and where they lie if this is the first one.
static func add_functional(book: Node, history: EditorUndoRedoManager, also := Callable()) -> Segment:
	var made := Segment.new()
	made.add_child(Block.new())
	var place: Node = book.get_functional()
	var number := 1
	while place != null and place.has_node(NodePath("Function%d" % number)): number += 1
	made.name = "Function%d" % number
	var root := EditorInterface.get_edited_scene_root()
	history.create_action("Add Functional Segment", UndoRedo.MERGE_DISABLE, book)
	var added: Node = made
	var parent := place
	if place == null:
		added = Functional.new()
		added.name = "Functional"
		added.add_child(made)
		parent = book
	history.add_do_method(load("res://addons/novelica_block/SectionActions.gd"), "insert", parent, added, parent.get_child_count(), root)
	history.add_do_reference(added)
	history.add_undo_method(load("res://addons/novelica_block/SectionActions.gd"), "remove", parent, added)
	if also.is_valid(): also.call(made)
	history.commit_action()
	return made

static func clone_segment(source: Segment, mode := Actions.AddNewButton.Mode.DUPLICATE_ALL) -> Segment:
	var result := Segment.new()
	result.clip_contents = source.clip_contents
	result.autoplay = source.autoplay
	result.advance_mode = source.advance_mode
	if mode == Actions.AddNewButton.Mode.DUPLICATE_ALL:
		for key in ["chapter", "seek_label", "seek_preview", "seek_image"]: result.set(key, source.get(key))
	var ids := {}
	for original in source.get_blocks():
		var copy := Actions.clone_block(original, mode)
		ids[original.block_id] = copy.block_id
		result.add_child(copy)
	if mode == Actions.AddNewButton.Mode.DUPLICATE_ALL:
		result.arguments = source.arguments
		result.on_start = fresh_calls(source.on_start)
		result.on_end = fresh_calls(source.on_end)
		result.audio_controls = AudioPlan.remap(source.audio_controls, ids)
	return result
