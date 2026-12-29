@tool
extends VBoxContainer

const Scenario = preload("res://Runtime/Godot/Text/Scenario.gd")
const Values = preload("res://Runtime/Godot/Text/Values.gd")
const Entry = preload("res://Runtime/Godot/Block/BlockEntry.gd")
const Block = preload("res://Runtime/Godot/Block/Block.gd")

var block: Block
var book: Node
var entry: Resource
var history: EditorUndoRedoManager
var choose := OptionButton.new()
var register_button := Button.new()
var dialog := ConfirmationDialog.new()
var message := Label.new()
var _pending := {}

func setup(owner_block: Block, item: Resource, undo: EditorUndoRedoManager) -> void:
	entry = item
	history = undo
	block = owner_block
	if block == null:
		for selected in EditorInterface.get_selection().get_selected_nodes():
			if selected is Block and selected.objects.has(entry):
				block = selected
				break
	if block == null: block = _find_block(EditorInterface.get_edited_scene_root())
	book = block
	while book != null and not book.has_method("get_sections"):
		book = book.get_parent()

func _find_block(node: Node) -> Block:
	if node is Block: return node if node.objects.has(entry) else null
	if node != null:
		for child in node.get_children():
			var found := _find_block(child)
			if found != null: return found
	return null

func _ready() -> void:
	var row := HBoxContainer.new()
	add_child(row)
	var label := Label.new()
	label.text = "Window Name"
	row.add_child(label)
	choose.fit_to_longest_item = false
	choose.clip_text = true
	choose.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	choose.tooltip_text = "Apply this Book's defaults and use the selected name for this Main Text."
	choose.item_selected.connect(_select)
	row.add_child(choose)
	register_button.text = "Set Current as Defaults"
	register_button.pressed.connect(_confirm)
	add_child(register_button)
	message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(message)
	dialog.title = "Update Window Defaults"
	dialog.ok_button_text = "Register Defaults"
	dialog.confirmed.connect(_register)
	dialog.canceled.connect(func(): _pending.clear())
	add_child(dialog)
	if book != null: book.window_defaults_changed.connect(_refresh)
	entry.changed.connect(_refresh)
	_refresh()

func _refresh() -> void:
	message.hide()
	choose.clear()
	choose.add_item("Apply…")
	choose.set_item_disabled(0, true)
	if is_instance_valid(book):
		for key in book.text_window_defaults:
			choose.add_item(key)
			choose.set_item_metadata(choose.item_count - 1, key)
	choose.select(0)
	choose.disabled = choose.item_count == 1
	register_button.disabled = not is_instance_valid(book) or entry.display_name.strip_edges().is_empty() or entry.layer < 0
	if not is_instance_valid(book): _error("Open this Block inside a Book to use window defaults.")
	if dialog.visible:
		dialog.hide()
		_pending.clear()

func _error(text: String) -> void:
	message.text = text
	message.show()

func _conflict(owner_block: Block, item: Resource, label: String, layer: int) -> String:
	for other in owner_block.objects:
		if other == null or other == item: continue
		if other.display_name == label: return "Name already in use: " + label
		if other.layer == layer: return "Layer %d is already used by %s." % [layer, other.display_name]
	return ""

func _select(index: int) -> void:
	if index <= 0 or not is_instance_valid(book) or not is_instance_valid(block): return
	var label: String = choose.get_item_metadata(index)
	choose.select(0)
	var data: Dictionary = book.text_window_defaults[label]
	var codec := Values.new()
	var defaults := Entry.new()
	codec.apply(defaults, data)
	if not codec.error.is_empty(): _error(codec.error); return
	var conflict := _conflict(block, entry, label, defaults.layer if data.has("layer") else entry.layer)
	if not conflict.is_empty(): _error(conflict); return
	var changes := []
	# The window name is also the Block-local object label used by UI Controls.
	if label != entry.display_name:
		var commands: Array = block.ui_controls.duplicate()
		var updated := false
		for i in commands.size():
			var command: Resource = commands[i]
			if command != null and not command.text_window_label.is_empty() and command.text_window_label == entry.display_name:
				commands[i] = command.duplicate()
				commands[i].text_window_label = label
				updated = true
		if updated: changes.append([block, "ui_controls", commands])
		changes.append([entry, "display_name", label])
	for key in Scenario.WINDOW_STATIC:
		if (data.has(key) or key in Scenario.CoreParser.TEXT_STYLE) and entry.get(key) != defaults.get(key):
			changes.append([entry, key, defaults.get(key)])
	_commit("Apply Window Defaults", changes)

func _confirm() -> void:
	if not is_instance_valid(book) or not is_instance_valid(block): return
	var name_key: String = entry.display_name
	var conflict := _conflict(block, entry, name_key, entry.layer)
	if not conflict.is_empty(): _error(conflict); return
	var codec := Values.new()
	var data := {}
	var initial := Scenario.text_style()
	for key in Scenario.WINDOW_STATIC:
		data[key] = codec.encode(entry.get(key))
		if initial.has(key) and data[key] == initial[key]: data.erase(key)
	if not codec.error.is_empty(): _error(codec.error); return
	var old: Dictionary = book.text_window_defaults.get(name_key, {})
	var changes := []
	var affected := 0
	for section in book.get_all_sections():
		for segment in section.get_segments():
			for other_block in segment.get_blocks():
				for item in other_block.objects:
					if item == null or item == entry or item.kind != "main_text" or item.display_name != name_key: continue
					var before := changes.size()
					for key in Scenario.WINDOW_STATIC:
						# Only fields equal to the previous defaults were inherited on export.
						if not old.has(key) and not (initial.has(key) and not old.is_empty()): continue
						var before_value: Variant = old.get(key, initial.get(key))
						if before_value == data.get(key, initial.get(key)): continue
						if codec.encode(item.get(key)) != before_value: continue
						if key == "layer":
							conflict = _conflict(other_block, item, name_key, entry.layer)
							if not conflict.is_empty():
								_error("%s / %s / %s: %s" % [section.name, segment.name, other_block.name, conflict])
								return
						changes.append([item, key, entry.get(key)])
					if changes.size() > before: affected += 1
	if not codec.error.is_empty(): _error(codec.error); return
	var windows: Dictionary = book.text_window_defaults.duplicate()
	windows[name_key] = data
	changes.append([book, "text_window_defaults", windows])
	_pending = {"changes": changes}
	dialog.dialog_text = "%s defaults for “%s” in this Book?\n\nUpdate inherited settings on %d other Main Text objects.\nKeep individual overrides, dialogue, speaker names, offsets and effects.\n\nUse Save TXT to write these defaults to Windows.json." % ["Replace" if book.text_window_defaults.has(name_key) else "Register", name_key, affected]
	dialog.popup_centered()

func _register() -> void:
	var changes: Array = _pending.get("changes", [])
	_pending.clear()
	_commit("Register Window Defaults", changes)

func _commit(action: String, changes: Array) -> void:
	message.hide()
	if changes.is_empty(): return
	history.create_action(action, UndoRedo.MERGE_DISABLE, book)
	for change in changes:
		history.add_do_property(change[0], change[1], change[2])
		history.add_undo_property(change[0], change[1], change[0].get(change[1]))
	history.commit_action()

func _exit_tree() -> void:
	if is_instance_valid(book) and book.window_defaults_changed.is_connected(_refresh):
		book.window_defaults_changed.disconnect(_refresh)
	if entry != null and entry.changed.is_connected(_refresh): entry.changed.disconnect(_refresh)
