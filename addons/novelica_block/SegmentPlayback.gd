@tool
extends VBoxContainer

const Rules = preload("res://Core/Interaction/InputRules.gd")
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
var _input_button: Button
var _variables: Button
var _answers: MenuButton

func _current() -> Control:
	if not is_instance_valid(segment): return null
	var parent = segment.get_current_section() if book_mode else segment
	if parent == null: return null
	return parent.get_current_segment() if section_mode or book_mode else segment

func _accept() -> void:
	var node = _current()
	if node == null: return
	if node.reads_by_click(): node.click()
	elif node.can_skip_video(): node.skip_video()
	else: node.accept_input(node.waiting.get("button", ""))

func _answer(index: int) -> void:
	var node = _current()
	if node == null: return
	var value: Variant = _answers.get_popup().get_item_metadata(index)
	if value != null: node.submit_input(value)
	else: _custom_answer(node)

func _custom_answer(node: Control) -> void:
	var dialog := ConfirmationDialog.new()
	dialog.title = "Answer"
	var line := LineEdit.new()
	line.placeholder_text = 'text, 3, true or "3"'
	line.custom_minimum_size.x = 320
	dialog.add_child(line)
	dialog.register_text_enter(line)
	dialog.confirmed.connect(func():
		if is_instance_valid(node): node.submit_input(Rules.literal(line.text)))
	dialog.visibility_changed.connect(func():
		if not dialog.visible: dialog.queue_free())
	add_child(dialog)
	dialog.popup_centered()
	line.grab_focus()

# The 2D editor does not deliver input to the UI, so list the options here.
func _fill_answers() -> void:
	var popup := _answers.get_popup()
	popup.clear()
	var node = _current()
	var control = node.input_control() if node != null else null
	if control == null: return
	for option in control.suggestions():
		popup.add_item(option.text)
		popup.set_item_metadata(popup.item_count - 1, option.value)
	popup.add_item("Custom…")

func _process(_delta: float) -> void:
	if not is_visible_in_tree() or _input_button == null: return
	var node = _current()
	_variables.disabled = not is_instance_valid(segment)
	var wait: Dictionary = node.waiting if node != null and node.playing else {}
	var reading: bool = node != null and (node.reads_by_click() or node.waiting_for_click())
	var skipping: bool = node != null and node.can_skip_video()
	_input_button.visible = reading or skipping or wait.get("action") in ["Wait Click", "Wait Button"]
	_answers.visible = wait.get("action") == "Wait Input"
	if _input_button.visible: _input_button.text = "Skip" if skipping else ("Press " + wait.button if wait.has("button") else "Click")
	if not is_instance_valid(segment) or not segment.playing: return
	var section = segment.get_current_section() if book_mode else (segment if section_mode else null)
	if section != null and section.fading_out():
		_status.text = "Group Audio Fade Out"
		return
	if section != null and section.waiting_for_route():
		_status.text = "Waiting for Route"
		return
	var detail: String = wait.get("button", wait.get("input", wait.get("expression", "")))
	if reading: _status.text = "Waiting for Click" if node.waiting_for_click() else "Playing"
	else: _status.text = "Playing" if wait.is_empty() else wait.action + "  " + detail

func _edit_variables() -> void:
	if not is_instance_valid(segment): return
	var target := segment
	var dialog := ConfirmationDialog.new()
	dialog.title = "Playback Variables"
	var body := VBoxContainer.new()
	var editor := TextEdit.new()
	editor.custom_minimum_size = Vector2(420, 180)
	var shown: Dictionary = target.variables
	if target.has_method("shown_variables") and not target.playing: shown = target.shown_variables().merged(shown, true)
	elif "variable_definitions" in target: shown = target.Variables.initial(target.variable_definitions).merged(shown, true)
	editor.text = JSON.stringify(shown, "  ")
	var hint := Label.new()
	hint.text = 'JSON object, e.g. {"choice": true, "score": 2}'
	body.add_child(hint)
	body.add_child(editor)
	dialog.add_child(body)
	dialog.ok_button_text = "Apply"
	dialog.dialog_hide_on_ok = false
	dialog.confirmed.connect(func():
		var data = JSON.parse_string(editor.text)
		if not data is Dictionary:
			hint.text = "Enter a JSON object."
			return
		if is_instance_valid(target):
			target.variables.clear()
			target.variables.merge(data)
			target.keep_variables_once = not target.playing
		dialog.hide())
	dialog.visibility_changed.connect(func():
		if not dialog.visible: dialog.queue_free())
	add_child(dialog)
	dialog.popup_centered()


func _ready() -> void:
	custom_minimum_size.y = 240 if section_mode or book_mode else 180 * EditorInterface.get_editor_scale()
	var toolbar := HBoxContainer.new()
	add_child(toolbar)
	_play = _button(toolbar, "Play Book" if book_mode else ("Play Section" if section_mode else "Play Segment"), _play_segment)
	_stop = _button(toolbar, "Stop", _stop_segment)
	_reset = _button(toolbar, "Reset", _reset_segment)
	_variables = _button(toolbar, "Variables", _edit_variables)
	_input_button = _button(toolbar, "Click", _accept)
	_input_button.hide()
	_answers = MenuButton.new()
	_answers.text = "Answer"
	_answers.flat = false
	_answers.about_to_popup.connect(_fill_answers)
	_answers.get_popup().index_pressed.connect(_answer)
	toolbar.add_child(_answers)
	_answers.hide()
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

func bind_segment(value: Control) -> void:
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
	if timeline != null: timeline.bind(segment)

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
	var selected: int = blocks.find(segment.get_current_segment()) if section_mode else segment.current_index
	if selected >= 0 and selected < _list.item_count:
		_list.select(selected)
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
