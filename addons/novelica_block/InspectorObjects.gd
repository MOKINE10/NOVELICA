@tool
extends VBoxContainer

const Entry = preload("res://Runtime/Godot/Block/BlockEntry.gd")
const Actions = preload("res://addons/novelica_block/BlockActions.gd")
const Component = preload("res://addons/novelica_block/ObjectComponent.gd")
const KINDS := ["general", "image", "sub_text", "main_text", "character", "video"]
const LABELS := ["General", "Image", "Sub Text", "Main Text", "Character", "Video"]

signal entry_selected(entry: Resource)
var block: Control
var history: EditorUndoRedoManager
var fold_state: Dictionary
var cards: Array[Control] = []
var _entries: Array[Resource] = []
var _kind: OptionButton
var _count: Label
var _list: VBoxContainer
var _drop_marker: ColorRect
var _active_drag: Dictionary = {}
var _drag_pointer := Vector2.ZERO

func _ready() -> void:
	_count = Label.new()
	add_child(_count)
	var toolbar := HBoxContainer.new()
	add_child(toolbar)
	_kind = OptionButton.new()
	for label in LABELS:
		_kind.add_item(label)
	_kind.selected = 1
	_kind.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	toolbar.add_child(_kind)
	var add := Button.new()
	add.text = "+ Add Object"
	add.pressed.connect(_add)
	toolbar.add_child(add)
	_list = VBoxContainer.new()
	_list.add_theme_constant_override("separation", 8)
	add_child(_list)
	_drop_marker = ColorRect.new()
	_drop_marker.color = get_theme_color("accent_color", "Editor")
	_drop_marker.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_drop_marker.set_as_top_level(true)
	_drop_marker.z_index = 100
	_drop_marker.hide()
	add_child(_drop_marker)
	block.configuration_changed.connect(_sync)
	block.inspector_order_changed.connect(_sync)
	_sync()

func _sync() -> void:
	if not is_instance_valid(block):
		return
	_count.text = "Objects  (%d)" % block.objects.size()
	# Keep existing editors alive when values change; preserve focus and folding.
	if _entries == block.objects:
		_apply_order()
		return
	_entries.assign(block.objects)
	for card in cards:
		_list.remove_child(card)
		card.queue_free()
	cards.clear()
	for i in block.objects.size():
		var entry: Resource = block.objects[i]
		var key: int = entry.get_instance_id() if entry != null else -i - 1
		if not fold_state.has(key):
			fold_state[key] = {"expanded": i == 0, "groups": {}}
		var card := Component.new()
		card.entry = entry
		card.block = block
		card.history = history
		card.reorder_host = self
		card.state = fold_state[key]
		card.index = i
		card.selected.connect(func(value: Resource): entry_selected.emit(value))
		card.remove_requested.connect(_remove)
		card.move_requested.connect(_move)
		_list.add_child(card)
		cards.append(card)
	_apply_order()

func _apply_order() -> void:
	var order: PackedInt32Array = block.get_inspector_order()
	for position in order.size():
		var card := cards[order[position]]
		_list.move_child(card, position)
		card._move_up.disabled = position == 0
		card._move_down.disabled = position == order.size() - 1

func _move(index: int, direction: int) -> void:
	if not is_instance_valid(block):
		return
	var order: PackedInt32Array = block.get_inspector_order()
	var position := order.find(index)
	var destination := position + direction
	if position < 0 or destination < 0 or destination >= order.size():
		return
	order[position] = order[destination]
	order[destination] = index
	_commit_order(order, index)

func _commit_order(order: PackedInt32Array, index: int) -> void:
	if order == block.get_inspector_order():
		return
	var previous: PackedInt32Array = block.inspector_order.duplicate()
	history.create_action("Block: Move object in Inspector", UndoRedo.MERGE_DISABLE, block)
	history.add_do_property(block, &"inspector_order", order)
	history.add_undo_property(block, &"inspector_order", previous)
	history.commit_action()
	EditorInterface.get_inspector().call_deferred("ensure_control_visible", cards[index]._header)

func begin_card_drag(index: int) -> Dictionary:
	_drag_pointer = get_viewport().get_mouse_position()
	_active_drag = {"type": "novelica_inspector_object", "list_id": get_instance_id(),
		"index": index, "card_id": cards[index].get_instance_id()}
	return _active_drag.duplicate()

func _valid_drag(data: Variant) -> bool:
	if not data is Dictionary or not is_instance_valid(block):
		return false
	if data.get("type") != "novelica_inspector_object" or data.get("list_id") != get_instance_id():
		return false
	var index: int = data.get("index", -1)
	return index >= 0 and index < cards.size() and cards[index].get_instance_id() == data.get("card_id")

func _drop_slot(at_position: Vector2) -> int:
	var global_y := (get_global_transform() * at_position).y
	var order: PackedInt32Array = block.get_inspector_order()
	for slot in order.size():
		if global_y < cards[order[slot]].get_global_rect().get_center().y:
			return slot
	return order.size()

func _show_drop_marker(slot: int) -> void:
	var order: PackedInt32Array = block.get_inspector_order()
	if order.is_empty():
		return
	var y: float = cards[order[slot]].get_global_rect().position.y if slot < order.size() else cards[order[-1]].get_global_rect().end.y
	var inspector_rect := EditorInterface.get_inspector().get_global_rect()
	_drop_marker.global_position = Vector2(_list.global_position.x, y - 2.0)
	_drop_marker.size = Vector2(_list.size.x, 3.0)
	_drop_marker.visible = y >= inspector_rect.position.y and y <= inspector_rect.end.y

func _can_drop_data(at_position: Vector2, data: Variant) -> bool:
	if not _valid_drag(data):
		_drop_marker.hide()
		return false
	_show_drop_marker(_drop_slot(at_position))
	return true

func _drop_data(at_position: Vector2, data: Variant) -> void:
	_drop_marker.hide()
	if not _valid_drag(data):
		return
	var order: PackedInt32Array = block.get_inspector_order()
	var position := order.find(int(data.index))
	var slot := _drop_slot(at_position)
	order.remove_at(position)
	if position < slot:
		slot -= 1
	order.insert(slot, int(data.index))
	_commit_order(order, int(data.index))
	_active_drag.clear()

func _notification(what: int) -> void:
	if what == NOTIFICATION_DRAG_END:
		_active_drag.clear()
		if is_instance_valid(_drop_marker):
			_drop_marker.hide()

func _input(event: InputEvent) -> void:
	if _active_drag.is_empty():
		return
	if event is InputEventMouseMotion:
		_drag_pointer = event.position
	elif event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE and get_viewport().gui_is_dragging():
		get_viewport().gui_cancel_drag()
		get_viewport().set_input_as_handled()

func _process(delta: float) -> void:
	if _active_drag.is_empty() or not get_viewport().gui_is_dragging():
		return
	var inspector := EditorInterface.get_inspector()
	var bounds := inspector.get_global_rect()
	var mouse := get_canvas_transform().affine_inverse() * _drag_pointer
	if not bounds.has_point(mouse) or not _valid_drag(_active_drag):
		_drop_marker.hide()
		return
	# Scroll the actual Inspector while dragging near its top/bottom edge.
	var edge := 40.0 * maxf(1.0, float(get_theme_default_font_size()) / 16.0)
	var direction := -1 if mouse.y < bounds.position.y + edge else (1 if mouse.y > bounds.end.y - edge else 0)
	if direction != 0:
		inspector.scroll_vertical += roundi(direction * 600.0 * delta)
	_show_drop_marker(_drop_slot(get_global_transform().affine_inverse() * mouse))

func focus_entry(entry: Resource) -> void:
	_sync()
	for card in cards:
		if card.entry == entry:
			card.expand()
			# Scroll the outer inspector, without replacing the selected Block.
			EditorInterface.get_inspector().call_deferred("ensure_control_visible", card._header)
			return

func _replace_objects(value: Array[Entry], action: String) -> void:
	history.create_action(action, UndoRedo.MERGE_DISABLE, block)
	history.add_do_property(block, &"objects", value)
	history.add_do_property(block, &"inspector_order", block.inspector_order_for_objects(value))
	history.add_undo_property(block, &"objects", block.objects.duplicate())
	history.add_undo_property(block, &"inspector_order", block.inspector_order.duplicate())
	history.commit_action()

func _add() -> void:
	var entry := Actions.new_entry(block, KINDS[_kind.selected], LABELS[_kind.selected])
	fold_state[entry.get_instance_id()] = {"expanded": true, "groups": {}}
	var entries: Array[Entry] = block.objects.duplicate()
	entries.append(entry)
	_replace_objects(entries, "Block: Add object")
	_sync()
	focus_entry(entry)

func _remove(index: int) -> void:
	if not is_instance_valid(block) or index < 0 or index >= block.objects.size():
		return
	var entries: Array[Entry] = block.objects.duplicate()
	entries.remove_at(index)
	_replace_objects(entries, "Block: Remove object")

func _exit_tree() -> void:
	if is_instance_valid(block) and block.inspector_order_changed.is_connected(_sync):
		block.inspector_order_changed.disconnect(_sync)
	if is_instance_valid(block) and block.configuration_changed.is_connected(_sync):
		block.configuration_changed.disconnect(_sync)
