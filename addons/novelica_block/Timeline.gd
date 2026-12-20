@tool
extends VBoxContainer

const Entry = preload("res://Runtime/Godot/Block/BlockEntry.gd")
const Actions = preload("res://addons/novelica_block/BlockActions.gd")
const Canvas = preload("res://addons/novelica_block/TimelineCanvas.gd")
const Segment = preload("res://Runtime/Godot/Book/Segment.gd")
const KINDS := ["general", "image", "sub_text", "main_text", "character", "video"]
const LABELS := ["General", "Image", "Sub Text", "Main Text", "Character", "Video"]

signal inspect_entry(entry: Resource)
var block: Control
var history: EditorUndoRedoManager
var canvas: Control
var selected := -1
var _kind: OptionButton
var _offset: SpinBox
var _layer: SpinBox
var _selection_label: Label
var _remove: Button

func _ready() -> void:
	custom_minimum_size.y = 380 * maxf(1.0, float(get_theme_default_font_size()) / 16.0)
	var toolbar := HBoxContainer.new()
	add_child(toolbar)
	_button(toolbar, "Play", _play)
	_button(toolbar, "Reset", _reset)
	_kind = OptionButton.new()
	for label in LABELS:
		_kind.add_item(label)
	toolbar.add_child(_kind)
	_button(toolbar, "Add Object", _add)
	_remove = _button(toolbar, "Remove Object", _remove_selected)
	_selection_label = Label.new()
	_selection_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	toolbar.add_child(_selection_label)
	var zoom := HSlider.new()
	zoom.min_value = 40
	zoom.max_value = 240
	zoom.value = 100
	zoom.custom_minimum_size.x = 100
	zoom.tooltip_text = "Timeline Zoom"
	toolbar.add_child(zoom)
	var settings := HBoxContainer.new()
	add_child(settings)
	_label(settings, "Start Offset")
	_offset = _spin(settings, 0, 120, 0.1)
	_offset.suffix = "s"
	_offset.tooltip_text = "Seconds from the start of the Block. Orange bands mark gaps between effects."
	_offset.allow_greater = true
	_offset.value_changed.connect(_offset_changed)
	_label(settings, "Layer")
	_layer = _spin(settings, -1000, 1000, 1)
	_layer.allow_greater = true
	_layer.allow_lesser = true
	_layer.value_changed.connect(_layer_changed)
	_label(settings, "Drag to set offset.")
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_child(scroll)
	canvas = Canvas.new()
	canvas.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	canvas.entry_selected.connect(select_entry)
	canvas.offset_requested.connect(_request_offset)
	scroll.add_child(canvas)
	zoom.value_changed.connect(func(value: float):
		canvas.pixels_per_second = value
		canvas.refresh())
	_refresh()

func _button(parent: Node, title: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = title
	button.pressed.connect(action)
	parent.add_child(button)
	return button

func _label(parent: Node, title: String) -> Label:
	var label := Label.new()
	label.text = title
	parent.add_child(label)
	return label

func _spin(parent: Node, low: float, high: float, step: float) -> SpinBox:
	var spin := SpinBox.new()
	spin.min_value = low
	spin.max_value = high
	spin.step = step
	spin.custom_minimum_size.x = 130
	parent.add_child(spin)
	return spin

func bind_block(value: Control) -> void:
	if is_instance_valid(block) and block.configuration_changed.is_connected(_refresh):
		block.configuration_changed.disconnect(_refresh)
	block = value
	selected = -1
	if is_instance_valid(block):
		block.configuration_changed.connect(_refresh)
	_refresh()

func _refresh() -> void:
	if canvas == null:
		return
	canvas.block = block
	var valid := is_instance_valid(block)
	if not valid or selected >= block.objects.size():
		selected = -1
	var entry: Resource = block.objects[selected] if valid and selected >= 0 else null
	canvas.selected = selected
	canvas.refresh()
	_offset.editable = entry != null
	_layer.editable = entry != null
	_remove.disabled = entry == null
	_selection_label.text = ("%s / Duration %.1fs" % [entry.display_name, canvas.entry_span(selected)]) if entry != null else "Select an object"
	_offset.set_value_no_signal(entry.offset if entry != null else 0.0)
	_layer.set_value_no_signal(entry.layer if entry != null else 0.0)

func select_entry(index: int) -> void:
	selected = index
	_refresh()
	if is_instance_valid(block) and index >= 0 and index < block.objects.size() and block.objects[index] != null:
		inspect_entry.emit(block.objects[index])

func _set_property(entry: Resource, property: StringName, value: Variant) -> void:
	if entry.get(property) == value:
		return
	history.create_action("Block: " + entry.display_name + " / " + property, UndoRedo.MERGE_DISABLE, block)
	history.add_do_property(entry, property, value)
	history.add_undo_property(entry, property, entry.get(property))
	history.commit_action()

func _request_offset(index: int, value: float) -> void:
	if is_instance_valid(block) and index >= 0 and index < block.objects.size():
		_set_property(block.objects[index], &"offset", value)
		_refresh()

func _offset_changed(value: float) -> void:
	if selected >= 0:
		_request_offset(selected, value)

func _layer_changed(value: float) -> void:
	if is_instance_valid(block) and selected >= 0:
		_set_property(block.objects[selected], &"layer", roundi(value))

func _replace_objects(value: Array[Entry], action: String) -> void:
	history.create_action(action, UndoRedo.MERGE_DISABLE, block)
	history.add_do_property(block, &"objects", value)
	history.add_do_property(block, &"inspector_order", block.inspector_order_for_objects(value))
	history.add_undo_property(block, &"objects", block.objects.duplicate())
	history.add_undo_property(block, &"inspector_order", block.inspector_order.duplicate())
	history.commit_action()

func _add() -> void:
	if not is_instance_valid(block):
		return
	var entry := Actions.new_entry(block, KINDS[_kind.selected], LABELS[_kind.selected])
	var entries: Array[Entry] = block.objects.duplicate()
	entries.append(entry)
	_replace_objects(entries, "Block: Add object")
	select_entry(entries.size() - 1)

func _remove_selected() -> void:
	if not is_instance_valid(block) or selected < 0:
		return
	var entries: Array[Entry] = block.objects.duplicate()
	entries.remove_at(selected)
	selected = -1
	_replace_objects(entries, "Block: Remove object")
	_refresh()

func _play() -> void:
	if is_instance_valid(block):
		# Block.play handles the save guard and selects this Block once.
		block.play()

func _reset() -> void:
	if is_instance_valid(block):
		if block.get_parent() is Segment:
			var segment = block.get_parent()
			segment.preview_block(segment.get_blocks().find(block))
		else:
			block.reset_preview()

func _exit_tree() -> void:
	if is_instance_valid(block) and block.configuration_changed.is_connected(_refresh):
		block.configuration_changed.disconnect(_refresh)
