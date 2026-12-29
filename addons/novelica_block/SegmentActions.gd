@tool
extends HFlowContainer

const Arguments = preload("res://addons/novelica_block/Arguments.gd")
const Route = preload("res://Runtime/Godot/Book/Route.gd")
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
	add.setup("Add New Segment", _add, not _can_insert())
	add_child(add)
	var group := _button("Add Group", _add_group)
	group.disabled = not _can_insert() or Arguments.owner_of(segment) != null
	group.tooltip_text = "Insert a Group with two Routes immediately after this Segment."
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

func _can_insert() -> bool:
	var parent := segment.get_parent()
	return (parent is Section or parent is Route) and segment != EditorInterface.get_edited_scene_root()

func _add(mode := AddNewButton.Mode.OBJECTS_ONLY) -> void:
	if _can_insert():
		_insert_after(Sections.clone_segment(segment, mode), "Add New Segment")

func _add_group() -> void:
	if _can_insert():
		_insert_after(Sections.new_group(), "Add Group")

func _insert_after(added: Node, action: String) -> void:
	var parent := segment.get_parent()
	history.create_action(action, UndoRedo.MERGE_DISABLE, segment)
	history.add_do_method(Sections, "insert", parent, added, segment.get_index() + 1, EditorInterface.get_edited_scene_root())
	history.add_do_reference(added)
	history.add_undo_method(Sections, "remove", parent, added)
	history.commit_action()

func _copy() -> void:
	var blocks := []
	for block in segment.get_blocks():
		blocks.append(Blocks.snapshot(block))
	clipboard = {"arguments": segment.arguments.duplicate(true), "on_start": segment.on_start.duplicate(true), "on_end": segment.on_end.duplicate(true), "audio_controls": segment.audio_controls.duplicate(true),
		"ids": segment.get_blocks().map(func(block): return block.block_id),
		"chapter": segment.chapter, "seek_label": segment.seek_label, "seek_preview": segment.seek_preview, "seek_image": segment.seek_image, "advance_mode": segment.advance_mode,
		"autoplay": segment.autoplay, "clip_contents": segment.clip_contents, "blocks": blocks}
	_paste.disabled = false

static func _without_argument(op: Dictionary) -> Dictionary:
	var result := op.duplicate(true)
	result.erase("argument")
	return result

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
	var ids := {}
	data = data.merged({"on_start": Sections.fresh_calls(data.on_start), "on_end": Sections.fresh_calls(data.on_end)}, true)
	# Only a Functional Segment has arguments. Known ones stay, for its callers.
	var functional := Arguments.owner_of(segment) == segment
	if not functional: data = data.merged({"arguments": [], "audio_controls": data.audio_controls.map(func(op): return _without_argument(op))}, true)
	history.create_action("Paste Segment", UndoRedo.MERGE_DISABLE, segment)
	for key in ["arguments", "autoplay", "clip_contents", "on_start", "on_end", "chapter", "seek_label", "seek_preview", "seek_image", "advance_mode"]:
		history.add_do_property(segment, key, data[key])
		history.add_undo_property(segment, key, segment.get(key))
	# Reuse matching Blocks to keep their IDs and previous editor history intact.
	for i in mini(existing.size(), incoming.size()):
		ids[data.ids[i]] = existing[i].block_id
		history.add_do_method(Blocks, "apply_data", existing[i], incoming[i])
		history.add_undo_method(Blocks, "apply_data", existing[i], Blocks.snapshot(existing[i]))
	for i in range(existing.size(), incoming.size()):
		var added := Block.new()
		Blocks.apply_data(added, incoming[i])
		ids[data.ids[i]] = added.block_id
		history.add_do_method(Blocks, "insert_block", segment, added, segment.get_child_count() + i - existing.size(), EditorInterface.get_edited_scene_root())
		history.add_do_reference(added)
		history.add_undo_method(Blocks, "remove_block", segment, added)
	for i in range(incoming.size(), existing.size()):
		var removed := existing[i]
		history.add_do_method(Blocks, "remove_block", segment, removed)
		history.add_undo_method(Blocks, "insert_block", segment, removed, removed.get_index(), removed.owner)
		history.add_undo_reference(removed)
	history.add_do_property(segment, "audio_controls", Sections.AudioPlan.remap(data.audio_controls, ids))
	history.add_undo_property(segment, "audio_controls", segment.audio_controls)
	history.commit_action()
