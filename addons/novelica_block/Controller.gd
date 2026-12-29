@tool
extends PanelContainer
# One non-modal floating window in the editor, shared by the three playback panels.
const Preview = preload("res://addons/novelica_block/ControllerUI.gd")
var preview: Preview
var screen := preload("res://addons/novelica_block/ControllerButtons.gd").new()
const Settings = preload("res://Runtime/Godot/Settings/PlayerSettings.gd")
const Variables = preload("res://Core/Interaction/Variables.gd")
const Rules = preload("res://Core/Interaction/InputRules.gd")
const TreeData = preload("res://Runtime/Godot/Book/BranchTree.gd")
const Routes = preload("res://Core/Interaction/Routes.gd")
const POSITION := "controller_position"

var panel: Node
var target: Control
var book: Node
var settings := Settings.shared()
var _before := {}
var _before_play := false
var _dragging := false
var _seeking := false
var _paused := false
var _suspended: Control
var _local_suspended := false
var _was_processing := false
var _path: Routes
var _segments := []
var _index := -1
var _input_id := []
var _last_values: Variant
var _body: VBoxContainer
var _place: Label
var _time: Label
var status: Label
var click: Button
var answers: VBoxContainer
var field: LineEdit
var submit: Button
var _choices: HFlowContainer
var _custom: Button
var _error: Label
var pause: Button
var previous: Button
var restart: Button
var next: Button
var seek: HSlider
var _number: Label
var speed: OptionButton
var typing: SpinBox
var language: OptionButton
var _values: Label
var _key: LineEdit
var _value: LineEdit
var _problem: Label
var _scale: float

func _ready() -> void:
	hide()
	_scale = EditorInterface.get_editor_scale()
	var background := StyleBoxFlat.new()
	background.bg_color = get_theme_color("base_color", "Editor")
	background.bg_color.a = 1.0
	background.border_color = get_theme_color("accent_color", "Editor")
	background.set_border_width_all(maxi(1, roundi(_scale)))
	background.set_content_margin_all(9 * _scale)
	background.set_corner_radius_all(roundi(5 * _scale))
	background.shadow_size = roundi(5 * _scale)
	add_theme_stylebox_override("panel", background)
	var box := VBoxContainer.new()
	add_child(box)
	var bar := _row(box)
	var title := _label(bar, "  Controller")
	title.mouse_filter = MOUSE_FILTER_STOP
	title.mouse_default_cursor_shape = Control.CURSOR_MOVE
	title.gui_input.connect(_drag)
	_button(bar, "Stop", _stop)
	_button(bar, "×", dismiss).tooltip_text = "Close Controller and keep playing"
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = SIZE_EXPAND_FILL
	box.add_child(scroll)
	_body = VBoxContainer.new()
	_body.size_flags_horizontal = SIZE_EXPAND_FILL
	scroll.add_child(_body)
	_place = _label(_body)
	_time = _label(_body)
	var info := _row(_body)
	status = _label(info)
	click = _button(info, "Click", _accept)
	answers = VBoxContainer.new()
	_body.add_child(answers)
	_choices = HFlowContainer.new()
	answers.add_child(_choices)
	var entry := _row(answers)
	field = _edit(entry, "Answer")
	field.text_submitted.connect(func(_v): _submit_field())
	submit = _button(entry, "Answer", _submit_field)
	_error = _label(answers)
	_playback()
	_body.add_child(screen)
	_variables()
	get_parent().resized.connect(_fit)

func _row(parent: Node) -> HBoxContainer:
	var row := HBoxContainer.new()
	parent.add_child(row)
	return row

func _label(parent: Node, title := "") -> Label:
	var label := Label.new()
	label.text = title
	label.size_flags_horizontal = SIZE_EXPAND_FILL
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	parent.add_child(label)
	return label

func _edit(row: Control, hint: String) -> LineEdit:
	var line := LineEdit.new()
	line.placeholder_text = hint
	line.size_flags_horizontal = SIZE_EXPAND_FILL
	line.gui_input.connect(func(event):
		if event.is_action_pressed("ui_cancel"): line.release_focus())
	row.add_child(line)
	return line

func _button(parent: Node, title: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = title
	button.focus_mode = FOCUS_NONE
	button.pressed.connect(action)
	parent.add_child(button)
	return button

func _fit() -> void:
	var area: Vector2 = get_parent().size
	size = (Vector2(410, 485) * _scale).min(area)
	position = position.clamp(Vector2.ZERO, (area - size).max(Vector2.ZERO))

func _drag(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		_dragging = event.pressed
		if not _dragging: _remember()
	elif event is InputEventMouseMotion and _dragging and event.button_mask & MOUSE_BUTTON_MASK_LEFT:
		position += event.relative
		_fit()

func _remember() -> void:
	EditorInterface.get_editor_settings().set_project_metadata("novelica", POSITION, position)

func open() -> void:
	_fit()
	position = EditorInterface.get_editor_settings().get_project_metadata("novelica", POSITION, Vector2(15, 68) * _scale)
	_fit()
	move_to_front()
	show()
	refresh()

func dismiss() -> void:
	if visible: _remember()
	hide()
	_dragging = false
	_set_seeking(false)

func _stop() -> void:
	if is_instance_valid(panel): panel._stop_segment()

func _book_for(node: Node) -> Node:
	while node != null and not node.has_method("get_ui_layer"): node = node.get_parent()
	return node

func prepare(scope: Node) -> void:
	finish()
	preview = Preview.new()
	preview.prepare(_book_for(scope), scope)

func begin(source: Node, played: Control) -> void:
	if is_instance_valid(target) and target.playing and panel != source: return
	if target == played and panel == source:
		if played.playing and _before_play:
			_before_play = false
			open()
		return
	if panel != null: finish()
	panel = source
	_before_play = not played.playing
	target = played
	book = _book_for(played)
	if not panel.book_mode and not panel.section_mode and not is_instance_valid(panel._copy):
		var section := TreeData.section_of(played)
		if section != null:
			var tree := TreeData.capture(section)
			_path = Routes.new()
			_path.build(tree.events, false)
			_segments = tree.segments
			if _path.error.is_empty(): _index = _path.reveal(_segments.find(played))
			if _index < 0: _path = null
	if preview != null:
		preview.start(played)
		if _path != null and is_instance_valid(preview.live): preview.live.preview_routes = _path
	screen.build(self)
	_before = {"language": settings.language, "speed_level": settings.speed_level, "text_speed": settings.text_speed}
	language.clear()
	language.add_item("Original")
	language.set_item_metadata(0, "")
	if book != null:
		for code in book.get_languages():
			language.add_item(code)
			language.set_item_metadata(language.item_count - 1, code)
	_key.clear()
	_value.clear()
	_problem.hide()
	_last_values = null
	_input_id = []
	open()

func finish() -> void:
	_paused = false
	_set_seeking(false)
	_suspend_local(false)
	_local_suspended = false
	_suspended = null
	if is_instance_valid(panel): panel.release_destination()
	_path = null
	_segments = []
	_index = -1
	if is_instance_valid(screen): screen.clear()
	if preview != null:
		preview.finish()
		preview = null
	if _before.is_empty(): return
	dismiss()
	target = null
	panel = null
	book = null
	for key in _before: settings.set(key, _before[key])
	_before = {}

func _exit_tree() -> void: finish()

func current() -> Node:
	return panel._current() if is_instance_valid(panel) and is_instance_valid(target) else null

func _process(delta: float) -> void:
	if _before.is_empty(): return
	if not is_instance_valid(target) or not target.is_inside_tree() or not target.playing and not _before_play:
		finish()
		return
	if target.playing: _before_play = false
	if (_paused or _seeking) and not panel.book_mode and target.audio_session != null:
		target.audio_session.play_on(delta)
	refresh()

func refresh() -> void:
	if not is_instance_valid(target): return
	if preview != null and preview.update(): screen.build(self)
	var node := current()
	var section := _section()
	var block: Node = node.get_current_block() if node != null else null
	var where := PackedStringArray()
	var elapsed_block := block
	var source := node
	if node != null and not node.call_step.is_empty() and book != null:
		source = book.functional_segment(node.call_step.segment)
		if source != null and block != null and node.current_index >= 0 and node.current_index < source.get_blocks().size(): block = source.get_blocks()[node.current_index]
	for part in [section, source, block]:
		if part != null: where.append(part.name)
	_place.text = " / ".join(where)
	_time.text = "Elapsed %.1f s" % target.elapsed
	if node != null and target != node: _time.text += "    Segment %.1f s" % node.elapsed
	if block != null: _time.text += "    Block %.1f s" % elapsed_block.elapsed
	var halted := _halted()
	var wait: Dictionary = node.waiting if node != null and node.playing else {}
	var reading: bool = node != null and node.playing and (node.reads_by_click() or node.waiting_for_click())
	var skipping: bool = node != null and node.can_skip_video()
	click.visible = reading or skipping or wait.get("action") in ["Wait Click", "Wait Button"]
	click.disabled = halted
	if wait.get("action") == "Wait Button":
		var button: Node = node._ui_element(wait.button)
		if button is BaseButton and (button.disabled or not button.is_visible_in_tree()): click.disabled = true
	click.text = "Skip" if skipping else ("Press " + wait.button if wait.has("button") else "Click")
	status.text = "Playing"
	if section != null and section.fading_out(): status.text = "Group Audio Fade Out"
	elif section != null and section.waiting_for_route(): status.text = "Waiting for Route"
	elif reading and node.waiting_for_click(): status.text = "Waiting for Click"
	elif not wait.is_empty(): status.text = wait.action + "  " + str(wait.get("button", wait.get("input", wait.get("expression", ""))))
	if halted: status.text = "Paused" if wait.is_empty() else "Paused · " + status.text
	if halted and panel.book_mode and book.interface_hidden: status.text = "UI Hidden"
	if not target.playing: status.text = "Stopped"
	_refresh_answers(node, halted)
	_refresh_playback(section, halted)
	screen.refresh(node, node.input_control() if node != null else null, halted)
	_refresh_variables(node)

func _accept() -> void:
	var node := current()
	if node == null or click.disabled: return
	if node.waiting.get("action") == "Wait Button": node.accept_input(node.waiting.button)
	else: node.read_on()

func _refresh_answers(node: Node, halted: bool) -> void:
	var input: Control = node.input_control() if node != null and node.playing else null
	answers.visible = input != null
	if input == null:
		_input_id = []
		return
	var id := [node.get_instance_id(), node._input_key, input.get_instance_id(), settings.language]
	if input is NovelicaFreeMap: id.append(input._shown.duplicate())
	if id != _input_id:
		_input_id = id
		for child in _choices.get_children():
			_choices.remove_child(child)
			child.queue_free()
		_error.hide()
		field.clear()
		field.max_length = 0
		field.placeholder_text = "Text, number, true, false or JSON"
		field.get_parent().visible = input is NovelicaTextInput or input is NovelicaSlider
		_choices.visible = not field.get_parent().visible
		if input is NovelicaTextInput:
			field.max_length = input.max_length
			field.placeholder_text = "Number" if input.numeric else "Text"
			field.text = input.held_value()
		elif input is NovelicaSlider:
			field.placeholder_text = "%s to %s" % [input.min_value, input.max_value]
			field.text = str(input.current_value())
		else:
			for option in input.suggestions():
				var action := answer.bind(option.value)
				if input is NovelicaFreeMap and option.has("spot"):
					action = input.press.bind(option.spot)
				var choice := _button(_choices, option.text, action)
				choice.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
				choice.custom_minimum_size.x = minf(choice.get_theme_font("font").get_string_size(choice.text, HORIZONTAL_ALIGNMENT_LEFT, -1, choice.get_theme_font_size("font_size")).x + 32 * _scale, 325 * _scale)
			_custom = _button(_choices, "Custom…", _custom_answer)
	halted = halted or "enabled" in input and not input.enabled
	for option in _choices.get_children(): option.disabled = halted
	submit.disabled = halted
	field.editable = not halted

func _custom_answer() -> void:
	field.get_parent().show()
	field.grab_focus()

func _submit_field() -> void:
	var node := current()
	if node == null or submit.disabled or _halted(): return
	var input: Control = node.input_control()
	if input == null: return
	var value: Variant
	if input is NovelicaTextInput:
		input.set_value(field.text)
		value = input.current_value()
	elif input is NovelicaSlider:
		value = Rules.text_answer(field.text, true, false)
		if value != null:
			input.set_value(value)
			value = input.current_value()
	else:
		value = JSON.parse_string(field.text) if field.text.strip_edges().begins_with("{") else Rules.literal(field.text)
	answer(value)

func answer(value: Variant) -> void:
	var node := current()
	if node == null or submit.disabled or _halted(): return
	var input: Control = node.input_control()
	if input == null: return
	var valid := Rules.valid_answer(value)
	if valid and preview != null and is_instance_valid(preview.live):
		# Like the game, submit to the Segment and run submitted Events once.
		preview.live.Links.tell(input, "submitted", value)
	else:
		valid = valid and node.submit_input(value)
	if not valid:
		_error.text = "Check the answer and try again."
		_error.show()
		return
	field.release_focus()
	answers.hide()
	_input_id = []

func _playback() -> void:
	_body.add_child(HSeparator.new())
	var nav := _row(_body)
	previous = _button(nav, "Previous", _move.bind(-1))
	restart = _button(nav, "Restart", _move.bind(0))
	next = _button(nav, "Next", _move.bind(1))
	pause = _button(nav, "Pause", _pause)
	for item in nav.get_children(): item.size_flags_horizontal = SIZE_EXPAND_FILL
	var line := _row(_body)
	_number = _label(line)
	_number.size_flags_stretch_ratio = 0.45
	seek = HSlider.new()
	seek.size_flags_horizontal = SIZE_EXPAND_FILL
	seek.focus_mode = FOCUS_NONE
	seek.step = 1
	seek.drag_started.connect(_set_seeking.bind(true))
	seek.drag_ended.connect(func(changed):
		_set_seeking(false)
		if changed: _seek())
	seek.scrollable = false
	line.add_child(seek)
	var options := _row(_body)
	speed = OptionButton.new()
	speed.focus_mode = FOCUS_NONE
	for level in range(-Settings.Speed.LIMIT, Settings.Speed.LIMIT + 1):
		speed.add_item("Speed %.2fx" % Settings.Speed.rate(level))
	speed.item_selected.connect(func(index): settings.speed_level = index - Settings.Speed.LIMIT)
	options.add_child(speed)
	typing = SpinBox.new()
	typing.prefix = "Text"
	typing.custom_minimum_size.x = 115 * _scale
	typing.tooltip_text = "Characters per second. 0 shows all text."
	typing.max_value = Settings.TextSpeed.LIMIT
	typing.step = 0.1
	typing.value_changed.connect(func(value): settings.text_speed = value)
	options.add_child(typing)
	language = OptionButton.new()
	language.fit_to_longest_item = false
	language.size_flags_horizontal = SIZE_EXPAND_FILL
	language.focus_mode = FOCUS_NONE
	language.item_selected.connect(func(index): settings.language = language.get_item_metadata(index))
	options.add_child(language)

func _halted() -> bool:
	return book.paused if panel.book_mode else _paused

func _section() -> Node:
	if panel.book_mode: return book.get_current_section()
	return target if panel.section_mode else TreeData.section_of(panel.segment)

func _routes(section: Node) -> Routes:
	return section.routes if section != null and (panel.book_mode or panel.section_mode) else _path

func _position(section: Node, by: int) -> int:
	var routes := _routes(section)
	if routes == null: return -1
	var at: int = _index if routes == _path else section.current_index
	return routes.positions[at + by] if at >= 0 and routes.can_seek(at + by) else -1

func _refresh_playback(section: Node, halted: bool) -> void:
	var full: bool = panel.book_mode and target.playing
	pause.disabled = not target.playing
	pause.text = "Resume" if halted else "Pause"
	previous.disabled = not target.playing or _position(section, -1) < 0
	restart.disabled = not target.playing or (panel.book_mode or panel.section_mode) and _position(section, 0) < 0
	next.disabled = not target.playing or _position(section, 1) < 0
	var routes := _routes(section)
	var count: int = routes.length if target.playing and routes != null else 0
	seek.editable = count > 0
	if not _seeking:
		seek.set_block_signals(true)
		seek.max_value = maxi(1, count)
		seek.set_block_signals(false)
		seek.set_value_no_signal(maxi(0, _position(section, 0)) if count else 0)
	_number.text = "Seek %d / %d" % [mini(count, int(seek.value) + 1), count] if count else "Seek"
	speed.disabled = not full
	speed.tooltip_text = "" if panel.book_mode else "Speed is available in Book Playback"
	speed.select((settings.speed_level if panel.book_mode else 0) + Settings.Speed.LIMIT)
	typing.editable = target.playing
	if not typing.get_line_edit().has_focus(): typing.set_value_no_signal(settings.text_speed)
	language.disabled = not target.playing or language.item_count < 2
	for i in language.item_count:
		if language.get_item_metadata(i) == settings.language: language.select(i)

func _pause() -> void:
	if pause.disabled: return
	if panel.book_mode:
		if book.paused: book.resume()
		else: book.pause()
	else:
		_paused = not _paused
		_suspend_local(_paused or _seeking)
	refresh()

# Stop only the editor clock and the current Block's animations. The audio
# session lives above the Block, so music can keep playing as in Book.pause.
func _suspend_local(value: bool) -> void:
	if not is_instance_valid(panel) or panel.book_mode or not is_instance_valid(target): return
	if value == _local_suspended: return
	_local_suspended = value
	if value: _was_processing = target.is_processing()
	if preview != null and is_instance_valid(preview.live):
		preview.live.preview_paused = value
	if not value:
		if is_instance_valid(_suspended) and _suspended.playing:
			_suspended.process_mode = Node.PROCESS_MODE_INHERIT
			_suspended.pause_videos(false)
		_suspended = null
	if not target.playing: return
	target.set_process(_was_processing and not value)
	if target.audio_session != null: target.audio_session.pause(value, book != null and book.music_paused)
	if value:
		var shown := current()
		_suspended = shown.get_current_block() if shown != null else null
		if _suspended != null and _suspended.playing:
			_suspended.process_mode = Node.PROCESS_MODE_DISABLED
			_suspended.pause_videos(true)

func _move(by: int) -> void:
	if not is_instance_valid(target) or not target.playing: return
	if panel.book_mode:
		match by:
			-1: book.previous_segment()
			0: book.restart_segment()
			1: book.next_segment()
		return
	var position_index := _position(_section(), by)
	if position_index >= 0: _go(position_index)
	elif by == 0 and not panel.section_mode: panel._play_segment()

func _set_seeking(value: bool) -> void:
	if _seeking == value: return
	_seeking = value
	if is_instance_valid(panel) and not panel.book_mode: _suspend_local(value or _paused)
	elif is_instance_valid(book) and is_instance_valid(book.get_ui_layer()):
		book.get_ui_layer()._dragging = value

func _seek() -> void:
	if _seeking or not seek.editable or not is_instance_valid(target) or not target.playing: return
	_go(clampi(roundi(seek.value), 0, int(seek.max_value) - 1))

func _go(tick: int) -> void:
	if panel.book_mode:
		book.seek_segment(tick)
		return
	var section := _section()
	var routes := _routes(section)
	var index := routes.at_position(tick)
	if not routes.can_seek(index): return
	_paused = false
	_suspend_local(false)
	screen._cancel()
	_input_id = []
	var destination: Node = _segments[routes.prefix[index]] if routes == _path else section
	var variables: Dictionary = target.variables
	target.stop()
	if preview != null and is_instance_valid(preview.live):
		preview.live.preview_scope = destination
		preview.restore_path(section, routes, index)
	if panel.section_mode:
		section.seek_segment(tick)
	else:
		_index = index
		target = destination
		panel.play_destination(target, variables)
	if not target.playing:
		finish()
		return
	if preview != null: preview.start(target)
	refresh()

func _variables() -> void:
	_body.add_child(HSeparator.new())
	_label(_body, "Variables")
	_values = _label(_body)
	var row := _row(_body)
	_key = _edit(row, "Name")
	_value = _edit(row, "Value")
	_value.placeholder_text = 'Value or "text"'
	_value.text_submitted.connect(func(_v): _set_variable())
	_button(row, "Set", _set_variable)
	_problem = _label(_body)

func _refresh_variables(node: Node) -> void:
	var values: Dictionary = node.shown_variables() if node != null and node.playing else target.variables
	if not target.playing and is_instance_valid(book):
		values = Variables.initial(book.variable_definitions).merged(values, true)
	if _last_values != null and _last_values == values: return
	_last_values = values.duplicate(true)
	var lines := PackedStringArray()
	for key in values: lines.append("%s = %s" % [key, JSON.stringify(values[key])])
	_values.text = "\n".join(lines) if not lines.is_empty() else "—"

func _set_variable() -> void:
	if not is_instance_valid(target): return
	var key := _key.text.strip_edges()
	var value: Variant = Rules.literal(_value.text)
	var known := Variables.types(book.variable_definitions) if book != null else {}
	var error := Variables.problem(known, key, value)
	var node := current()
	if node != null and node.locals().has(key): error = "This is a read-only argument."
	if error.is_empty():
		if target == book:
			if not book.set_variable(key, value): error = book.last_error
		else: target.variables[key] = value
		target.keep_variables_once = not target.playing
	_problem.text = error
	_problem.visible = not error.is_empty()
	if error.is_empty():
		_value.release_focus()
		_key.release_focus()
		_refresh_variables(node)
