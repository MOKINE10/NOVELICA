@tool
extends VBoxContainer

signal inspect_block(block: Control)
var book_mode := false
var section_mode := false
var segment: Control
var _list: ItemList
var _status: Label
var _play: Button
var _stop: Button
var _reset: Button

func _ready() -> void:
	custom_minimum_size.y = 240
	var toolbar := HBoxContainer.new()
	add_child(toolbar)
	_play = _button(toolbar, "Play Book" if book_mode else ("Play Section" if section_mode else "Play Segment"), _play_segment)
	_stop = _button(toolbar, "Stop", _stop_segment)
	_reset = _button(toolbar, "Reset", _reset_segment)
	_status = Label.new()
	_status.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	toolbar.add_child(_status)
	_list = ItemList.new()
	_list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_list.item_selected.connect(_select_block)
	add_child(_list)
	_refresh()

func _button(parent: Node, title: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = title
	button.pressed.connect(action)
	parent.add_child(button)
	return button

func bind_segment(value: Control) -> void:
	if is_instance_valid(segment):
		segment.configuration_changed.disconnect(_refresh)
		segment.playback_changed.disconnect(_refresh)
	segment = value
	if is_instance_valid(segment):
		segment.configuration_changed.connect(_refresh)
		segment.playback_changed.connect(_refresh)
	_refresh()

func _refresh() -> void:
	if _list == null:
		return
	_list.clear()
	var valid := is_instance_valid(segment)
	_play.disabled = not valid
	_stop.disabled = not valid or not segment.playing
	_reset.disabled = not valid
	if not valid:
		_status.text = "Select a Book" if book_mode else ("Select a Section" if section_mode else "Select a Segment")
		return
	var blocks: Array = segment.get_sections() if book_mode else (segment.get_segments() if section_mode else segment.get_blocks())
	for i in blocks.size():
		var summary := ""
		for entry in ([] if section_mode or book_mode else blocks[i].objects):
			if entry != null and entry.kind == "main_text":
				summary = entry.text.replace("\n", " ").left(70)
				break
		if book_mode:
			_list.add_item(str(blocks[i].name) + (" — " + blocks[i].title if not blocks[i].title.is_empty() else ""))
		else:
			_list.add_item("%s %d  —  %s" % ["Segment" if section_mode else "Block", i + 1, summary if not summary.is_empty() else str(blocks[i].name)])
		_list.set_item_tooltip(i, blocks[i].section_id if book_mode else (blocks[i].segment_id if section_mode else blocks[i].block_id))
	if segment.current_index >= 0 and segment.current_index < _list.item_count:
		_list.select(segment.current_index)
	_status.text = "Completed" if segment.completed else ("Playing" if segment.playing else "Stopped")
	if not segment.last_error.is_empty():
		_status.text = segment.last_error

func _play_segment() -> void:
	if is_instance_valid(segment):
		segment.play()

func _stop_segment() -> void:
	if is_instance_valid(segment):
		segment.stop()

func _reset_segment() -> void:
	if is_instance_valid(segment):
		segment.reset_preview()

func _select_block(index: int) -> void:
	if is_instance_valid(segment):
		if book_mode:
			segment.preview_section(index)
			inspect_block.emit(segment.get_current_section())
		elif section_mode:
			segment.preview_segment(index)
			inspect_block.emit(segment.get_current_segment())
		else:
			segment.preview_block(index)
			inspect_block.emit(segment.get_current_block())
