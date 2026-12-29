@tool
extends VBoxContainer

const AddNewButton = preload("res://addons/novelica_block/AddNewButton.gd")
const DeleteButton = preload("res://addons/novelica_block/DeleteButton.gd")
const Block = preload("res://Runtime/Godot/Block/Block.gd")
static var clipboard: Dictionary = {}
var block: Control
var history: EditorUndoRedoManager
var dialog: ConfirmationDialog
var _pending := {}
var _paste: Button

static func new_entry(owner_block: Control, kind: String, label: String) -> Block.Entry:
	var entry := Block.Entry.new()
	entry.kind = kind
	var layers := {}
	var names := {}
	for other in owner_block.objects:
		if other != null:
			layers[other.layer] = true
			names[other.display_name] = true
	var number: int = owner_block.objects.size() + 1
	while names.has("%s %d" % [label, number]):
		number += 1
	entry.display_name = "%s %d" % [label, number]
	var layer := 20 if kind == "main_text" else 0
	while layers.has(layer):
		layer += 1
	entry.layer = layer
	if kind == "main_text": _fit_window(entry, owner_block)
	return entry

# The usual text window has its numbers for 1920 x 1080. A Book which is drawn for
# another size begins with one of the same kind.
static func _fit_window(entry: Block.Entry, node: Node) -> void:
	while node != null and not "screen_size" in node: node = node.get_parent()
	if node == null or node.screen_size == Vector2i(1920, 1080): return
	var size := Vector2(node.screen_size)
	var unit := minf(size.x, size.y) / 1080.0
	entry.window_size = Vector2(size.x * 0.75, 260.0 * unit).round()
	entry.window_position = Vector2(size.x * 0.125, size.y - 300.0 * unit).round()
	entry.font_size = roundi(entry.font_size * unit)
	for side in ["left", "right", "top", "bottom"]:
		if "window_padding_" + side in entry: entry.set("window_padding_" + side, entry.get("window_padding_" + side) * unit)

static func snapshot(source: Control) -> Dictionary:
	var data := {}
	for property in source.get_property_list():
		var key: String = property.name
		if property.usage & PROPERTY_USAGE_SCRIPT_VARIABLE and property.usage & PROPERTY_USAGE_STORAGE and key not in ["block_id", "play_trigger", "reset_trigger"]:
			data[key] = source.get(key)
	return clone_data(data)

static func clone_data(data: Dictionary) -> Dictionary:
	var result := data.duplicate()
	if result.has("objects"):
		var entries: Array[Block.Entry] = []
		for entry in result.objects:
			entries.append(entry.duplicate() if entry != null else null)
		result.objects = entries
	if result.has("ui_controls"):
		var commands: Array[Block.UiControl] = []
		for command in result.ui_controls: commands.append(command.duplicate() if command != null else null)
		result.ui_controls=commands
	if result.has("inspector_order"):
		result.inspector_order = result.inspector_order.duplicate()
	return result

static func apply_data(target: Control, data: Dictionary) -> void:
	_apply_copy(target, clone_data(data))

static func _apply_copy(target: Control, copied: Dictionary) -> void:
	# objects updates the presentation order, so restore the saved order last.
	for key in copied:
		if key != "inspector_order":
			target.set(key, copied[key])
	if copied.has("inspector_order"):
		target.inspector_order = copied.inspector_order
	if target.get_parent() != null: _prune(target, target.get_parent())

# Links to arguments which are not there mean nothing.
static func _prune(target: Control, segment: Node) -> void:
	for object in [target] + Array(target.objects):
		if object != null and not object.argument_links.is_empty(): load("res://addons/novelica_block/Arguments.gd").prune(object, segment)

static func clone_block(source: Block, mode: AddNewButton.Mode) -> Block:
	var added := Block.new()
	added.name = "Block"
	var data := snapshot(source)
	if mode == AddNewButton.Mode.OBJECTS_ONLY:
		# Reset the private snapshot, including disabled effects and their old From values.
		var defaults := Block.Entry.new()
		for entry in data.objects:
			if entry == null: continue
			for key in Block.Entry.TIMING_PROPERTIES:
				entry.set(key, defaults.get(key))
		for key in ["bg_mask", "bg_mask_channel", "bg_softness", "ui_controls", "wait", "wait_for_click"]:
			data.erase(key)
		data.bg_duration = 0.0
	_apply_copy(added, data)
	return added

static func insert_block(parent: Node, added: Node, index: int, scene_owner: Node) -> void:
	parent.add_child(added, true)
	parent.move_child(added, mini(index, parent.get_child_count() - 1))
	added.owner = scene_owner
	_prune(added, parent)

static func remove_block(parent: Node, added: Node) -> void:
	parent.remove_child(added)
	# Reconnect entry and database signals when Undo or Redo puts the Block back.
	added.request_ready()

func _ready() -> void:
	var row := HFlowContainer.new()
	add_child(row)
	var add := AddNewButton.new()
	add.setup("Add New Block", _add, block.get_parent() == null or block == EditorInterface.get_edited_scene_root())
	row.add_child(add)
	var copy := Button.new()
	copy.text = "Copy"
	copy.pressed.connect(_copy)
	row.add_child(copy)
	_paste = Button.new()
	_paste.text = "Paste"
	_paste.pressed.connect(_confirm_paste)
	row.add_child(_paste)
	var delete := DeleteButton.new()
	delete.setup(block, history, remove_block, insert_block)
	row.add_child(delete)
	dialog = ConfirmationDialog.new()
	dialog.title = "Paste Block"
	dialog.dialog_text = "Overwrite all settings of this Block with the copied Block?"
	dialog.ok_button_text = "Overwrite"
	dialog.confirmed.connect(_paste_confirmed)
	dialog.canceled.connect(func(): _pending.clear())
	add_child(dialog)

func _process(_delta: float) -> void:
	_paste.disabled = clipboard.is_empty()

func _copy() -> void:
	clipboard = snapshot(block)

func _add(mode := AddNewButton.Mode.OBJECTS_ONLY) -> void:
	var parent := block.get_parent()
	if parent == null or block == EditorInterface.get_edited_scene_root():
		return
	var added := clone_block(block, mode)
	added.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	history.create_action("Add New Block", UndoRedo.MERGE_DISABLE, block)
	history.add_do_method(get_script(), "insert_block", parent, added, block.get_index() + 1, block.owner)
	history.add_do_reference(added)
	history.add_undo_method(get_script(), "remove_block", parent, added)
	history.commit_action()

func _confirm_paste() -> void:
	if clipboard.is_empty():
		return
	_pending = clone_data(clipboard)
	dialog.popup_centered()

func _paste_confirmed() -> void:
	if not is_instance_valid(block) or _pending.is_empty():
		return
	history.create_action("Paste Block", UndoRedo.MERGE_DISABLE, block)
	history.add_do_method(get_script(), "apply_data", block, _pending)
	history.add_undo_method(get_script(), "apply_data", block, snapshot(block))
	history.commit_action()
	_pending = {}
