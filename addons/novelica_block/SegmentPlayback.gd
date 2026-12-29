@tool
extends VBoxContainer

const Controller = preload("res://addons/novelica_block/Controller.gd")
const Timeline = preload("res://addons/novelica_block/AudioTimeline.gd")
var history: EditorUndoRedoManager
var timeline: Timeline

signal inspect_block(block: Control)
var book_mode := false
var section_mode := false
var segment: Control
var _list: ItemList
var _status: Label
var _play: Button
var _stop: Button
var _reset: Button
var controller: Controller
var _controller_button: Button
const Arguments = preload("res://addons/novelica_block/Arguments.gd")
# For a Functional Segment: whose values are played, and the copy which plays.
var _with: OptionButton
var _copy: Control
# Manual navigation does not change the editor selection or the next Play target.
var _destination: Control

func play_destination(node: Control, variables: Dictionary) -> void:
	_leave_destination()
	if node != segment:
		_destination = node
		node.playback_changed.connect(_refresh)
	timeline.bind(node)
	node.play(null, null, null, {}, variables)
	_refresh()

func release_destination() -> void:
	if not is_instance_valid(_destination): return
	_leave_destination()
	_refresh()

func _leave_destination() -> void:
	if not is_instance_valid(_destination): return
	_destination.playback_changed.disconnect(_refresh)
	_destination = null
	timeline.bind(segment)

func _current() -> Control:
	if not is_instance_valid(segment): return null
	var parent = segment.get_current_section() if book_mode else segment
	if parent == null: return null
	if is_instance_valid(_copy): return _copy
	return parent.get_shown_segment() if section_mode or book_mode else _played().shown_segment()

func _played() -> Control:
	if is_instance_valid(_destination): return _destination
	return _copy if is_instance_valid(_copy) else segment

func _open_controller() -> void:
	if not is_instance_valid(segment): return
	if not is_instance_valid(controller.target) or not controller.target.playing:
		controller.begin(self, _played())
	controller.open()

func _process(_delta: float) -> void:
	# Inspector Play Trigger needs the same isolated layer before playback starts.
	if is_instance_valid(segment) and segment.is_inside_tree() and segment.play_trigger:
		segment.play_trigger = false
		_play_segment()
		return
	var played := _played()
	if not is_instance_valid(played) or not played.playing: return
	# A Book starts Sections, and Sections start Segments. Only the outer
	# preview owns the controller, even when another panel is visible.
	if not book_mode and not is_instance_valid(_copy):
		var parent := played.get_parent()
		while parent != null:
			if "playing" in parent and parent.playing: return
			parent = parent.get_parent()
	controller.begin(self, played)
	if is_visible_in_tree(): _status.text = controller.status.text

func _ready() -> void:
	process_priority = -1
	custom_minimum_size.y = 240 if section_mode or book_mode else 180 * EditorInterface.get_editor_scale()
	var toolbar := HBoxContainer.new()
	add_child(toolbar)
	_play = _button(toolbar, "Play Book" if book_mode else ("Play Section" if section_mode else "Play Segment"), _play_segment)
	_with = OptionButton.new()
	_with.tooltip_text = "Preview With: play the initial values, or those of one of the calls."
	_with.hide()
	toolbar.add_child(_with)
	_stop = _button(toolbar, "Stop", _stop_segment)
	_reset = _button(toolbar, "Reset", _reset_segment)
	_controller_button = _button(toolbar, "Controller", _open_controller)
	_status = Label.new()
	_status.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	toolbar.add_child(_status)
	_list = ItemList.new()
	_list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_list.item_selected.connect(_select_block)
	if section_mode or book_mode:
		add_child(_list)
	else:
		var split := HSplitContainer.new()
		split.size_flags_vertical = SIZE_EXPAND_FILL
		add_child(split)
		_list.custom_minimum_size.x = 180 * EditorInterface.get_editor_scale()
		split.add_child(_list)
		var scroll := ScrollContainer.new()
		scroll.size_flags_horizontal = SIZE_EXPAND_FILL
		split.add_child(scroll)
		timeline = Timeline.new()
		timeline.history = history
		timeline.size_flags_horizontal = SIZE_EXPAND_FILL
		timeline.size_flags_vertical = SIZE_EXPAND_FILL
		scroll.add_child(timeline)
	_refresh()

func _button(parent: Node, title: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = title
	button.pressed.connect(action)
	parent.add_child(button)
	return button

# Lists the calls again, and keeps the chosen one.
func _fill_calls() -> void:
	var target: Control = Arguments.owner_of(segment) if is_instance_valid(segment) and not section_mode and not book_mode else null
	_with.visible = target != null
	if target == null: return
	var chosen: String = _with.get_selected_metadata().get("call_id", "") if _with.selected > 0 else ""
	_with.clear()
	_with.add_item("Preview With: Initial Values")
	_with.set_item_metadata(0, {})
	for caller in Arguments.callers(target):
		var section: Node = caller.TreeData.section_of(caller)
		for key in ["on_start", "on_end"]:
			for step in caller.get(key):
				if step.get("action") != "Call Segment" or step.segment != target.segment_id: continue
				_with.add_item("Preview With: %s / %s  %s" % [section.name, str(section.get_path_to(caller)).replace("/", " / "), key.capitalize()])
				_with.set_item_metadata(_with.item_count - 1, step)
				if step.call_id == chosen: _with.select(_with.item_count - 1)

func _leave_copy() -> void:
	if not is_instance_valid(_copy): return
	if _copy.playback_changed.is_connected(_refresh): _copy.playback_changed.disconnect(_refresh)
	_copy = null
	if is_instance_valid(segment) and segment.get_parent() is Arguments.Functional: segment.get_parent().leave_preview()

func bind_segment(value: Control) -> void:
	if value != segment:
		if controller.panel == self: _stop_segment()
		_leave_destination()
		_leave_copy()
	if is_instance_valid(segment):
		segment.configuration_changed.disconnect(_configuration)
		segment.playback_changed.disconnect(_refresh)
	segment = value
	if is_instance_valid(segment):
		segment.configuration_changed.connect(_configuration)
		segment.playback_changed.connect(_refresh)
	_configuration()

func _configuration() -> void:
	_refresh()
	if timeline != null: timeline.bind(_played())

func _refresh() -> void:
	if _list == null:
		return
	_fill_calls()
	_list.clear()
	var valid := is_instance_valid(segment)
	_play.disabled = not valid
	_controller_button.disabled = not valid
	var played := _played()
	_stop.disabled = not valid or not played.playing
	_reset.disabled = not valid
	if not valid:
		_status.text = "Select a Book" if book_mode else ("Select a Section" if section_mode else "Select a Segment")
		return
	var blocks: Array = segment.get_sections() if book_mode else (segment.get_segments() if section_mode else played.get_blocks())
	for i in blocks.size():
		var summary := ""
		if section_mode and blocks[i].get_parent() != segment:
			summary = str(segment.get_path_to(blocks[i])).replace("/", " / ")
		for entry in ([] if section_mode or book_mode else blocks[i].objects):
			if entry != null and entry.kind == "main_text":
				summary = entry.text.replace("\n", " ").left(70)
				break
		if book_mode:
			_list.add_item(str(blocks[i].name) + (" — " + blocks[i].title if not blocks[i].title.is_empty() else ""))
		else:
			_list.add_item("%s %d  —  %s" % ["Segment" if section_mode else "Block", i + 1, summary if not summary.is_empty() else str(blocks[i].name)])
		_list.set_item_tooltip(i, blocks[i].section_id if book_mode else (blocks[i].segment_id if section_mode else blocks[i].block_id))
	var selected: int = blocks.find(segment.get_current_segment()) if section_mode else played.current_index
	if selected >= 0 and selected < _list.item_count:
		_list.select(selected)
	_status.text = "Completed" if played.completed else ("Playing" if played.playing else "Stopped")
	if not played.last_error.is_empty():
		_status.text = played.last_error

func _play_segment() -> void:
	if not is_instance_valid(segment): return
	if controller.panel != null and is_instance_valid(controller.target) and controller.target.playing:
		controller.panel._stop_segment()
	_leave_destination()
	_leave_copy()
	controller.prepare(segment)
	if not _with.visible:
		segment.play()
		if segment.playing: controller.begin(self, segment)
		else: controller.finish()
		return
	var step: Dictionary = _with.get_selected_metadata() if _with.selected > 0 else {}
	_copy = segment.get_parent().play_with(segment, step)
	_copy.playback_changed.connect(_refresh)
	if _copy.playing: controller.begin(self, _copy)
	else: controller.finish()
	_refresh()

func _stop_segment() -> void:
	if is_instance_valid(_destination):
		_destination.stop()
		_leave_destination()
	_leave_copy()
	if is_instance_valid(segment):
		segment.stop()
		_refresh()
	if controller.panel == self: controller.finish()

func _reset_segment() -> void:
	if controller.panel == self: _stop_segment()
	_leave_destination()
	_leave_copy()
	if is_instance_valid(segment):
		segment.reset_preview()

func _select_block(index: int) -> void:
	var selected := _destination if is_instance_valid(_destination) else segment
	if controller.panel == self: _stop_segment()
	_leave_copy()
	if is_instance_valid(segment):
		if book_mode:
			segment.preview_section(index)
			inspect_block.emit(segment.get_current_section())
		elif section_mode:
			segment.preview_segment(index)
			inspect_block.emit(segment.get_current_segment())
		else:
			selected.preview_block(index)
			inspect_block.emit(selected.get_current_block())
