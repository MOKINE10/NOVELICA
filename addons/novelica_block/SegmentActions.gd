@tool
extends HFlowContainer

const Section = preload("res://Runtime/Godot/Book/Section.gd")
const Segment = preload("res://Runtime/Godot/Book/Segment.gd")
const AddNewButton = preload("res://addons/novelica_block/AddNewButton.gd")
const DeleteButton = preload("res://addons/novelica_block/DeleteButton.gd")
const Block = preload("res://Runtime/Godot/Block/Block.gd")
const Blocks = preload("res://addons/novelica_block/BlockActions.gd")
const Sections = preload("res://addons/novelica_block/SectionActions.gd")

static var clipboard: Dictionary = {}
var segment: Segment
var history: EditorUndoRedoManager
var dialog: ConfirmationDialog
var _paste: Button
var _pending := {}

func _ready() -> void:
	var add := AddNewButton.new()
	add.setup("Add New Segment", _add, not segment.get_parent() is Section or segment == EditorInterface.get_edited_scene_root())
	add_child(add)
	_button("Copy", _copy)
	_paste = _button("Paste", _confirm_paste)
	_paste.disabled = clipboard.is_empty()
	var delete := DeleteButton.new()
	delete.setup(segment, history, Sections.remove, Sections.insert)
	add_child(delete)
	dialog = ConfirmationDialog.new()
	dialog.title = "Paste Segment"
	dialog.ok_button_text = "Overwrite"
	dialog.confirmed.connect(_paste_confirmed)
	dialog.canceled.connect(func(): _pending = {})
	add_child(dialog)

func _button(caption: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = caption
	button.pressed.connect(action)
	add_child(button)
	return button

func _add(mode := AddNewButton.Mode.OBJECTS_ONLY) -> void:
	var parent := segment.get_parent()
	if not parent is Section or segment == EditorInterface.get_edited_scene_root():
		return
	var added := Sections.clone_segment(segment, mode)
	history.create_action("Add New Segment", UndoRedo.MERGE_DISABLE, segment)
	history.add_do_method(Sections, "insert", parent, added, segment.get_index() + 1, EditorInterface.get_edited_scene_root())
	history.add_do_reference(added)
	history.add_undo_method(Sections, "remove", parent, added)
	history.commit_action()

func _copy() -> void:
	var blocks := []
	for block in segment.get_blocks():
		blocks.append(Blocks.snapshot(block))
	clipboard = {"autoplay": segment.autoplay, "clip_contents": segment.clip_contents, "blocks": blocks}
	_paste.disabled = false

func _confirm_paste() -> void:
	if clipboard.is_empty(): return
	_pending = clipboard
	dialog.dialog_text = "Overwrite %s and all its Blocks with the copied Segment?\nBlocks: %d → %d" % [
		segment.name, segment.get_blocks().size(), _pending.blocks.size()]
	dialog.popup_centered()

func _paste_confirmed() -> void:
	if not is_instance_valid(segment) or _pending.is_empty(): return
	var data := _pending
	_pending = {}
	var existing := segment.get_blocks()
	var incoming: Array = data.blocks
	history.create_action("Paste Segment", UndoRedo.MERGE_DISABLE, segment)
	for key in ["autoplay", "clip_contents"]:
		history.add_do_property(segment, key, data[key])
		history.add_undo_property(segment, key, segment.get(key))
	# Reuse matching Blocks to keep their IDs and previous editor history intact.
	for i in mini(existing.size(), incoming.size()):
		history.add_do_method(Blocks, "apply_data", existing[i], incoming[i])
		history.add_undo_method(Blocks, "apply_data", existing[i], Blocks.snapshot(existing[i]))
	for i in range(existing.size(), incoming.size()):
		var added := Block.new()
		Blocks.apply_data(added, incoming[i])
		history.add_do_method(Blocks, "insert_block", segment, added, segment.get_child_count() + i - existing.size(), EditorInterface.get_edited_scene_root())
		history.add_do_reference(added)
		history.add_undo_method(Blocks, "remove_block", segment, added)
	for i in range(incoming.size(), existing.size()):
		var removed := existing[i]
		history.add_do_method(Blocks, "remove_block", segment, removed)
		history.add_undo_method(Blocks, "insert_block", segment, removed, removed.get_index(), removed.owner)
		history.add_undo_reference(removed)
	history.commit_action()
