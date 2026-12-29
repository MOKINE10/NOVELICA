@tool
extends VBoxContainer
# Buttons are bound only to elements of the disposable UI. Keep the same
# controls between frames so an edit, hover or held button can last.
const Links = preload("res://Runtime/Godot/UI/Links.gd")
const Actions = preload("res://Runtime/Godot/UI/Actions.gd")
const Rules = preload("res://Core/Interaction/InputRules.gd")
var pad: Control
var items := []
var list: VBoxContainer
var dialog: VBoxContainer
var question: Label
var image: TextureRect
var yes: Button
var pending: Control

func clear() -> void:
	_cancel()
	items.clear()
	for child in get_children():
		remove_child(child)
		child.queue_free()
	hide()

func build(controller: Control) -> void:
	clear()
	pad = controller
	if pad.preview == null or not is_instance_valid(pad.preview.live): return
	add_child(HSeparator.new())
	pad._label(self, "Screen Controls")
	dialog = VBoxContainer.new()
	add_child(dialog)
	dialog.hide()
	question = pad._label(dialog)
	image = TextureRect.new()
	image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	image.custom_minimum_size.y = 180 * pad._scale
	dialog.add_child(image)
	var row: Control = pad._row(dialog)
	yes = pad._button(row, "Yes", _confirm)
	pad._button(row, "Close", _cancel)
	list = VBoxContainer.new()
	add_child(list)
	for message in pad.preview.warnings: pad._label(list, message)
	for part in pad.preview.parts:
		var start := list.get_child_count()
		_add_part(part)
		if start == list.get_child_count(): continue
		var path := str(pad.preview.live.ui_root.get_path_to(part))
		for i in range(start, list.get_child_count()):
			var control := list.get_child(i)
			control.tooltip_text = path + (" · " + control.tooltip_text if control.tooltip_text else "")
			items.append([part, control])

func _button(part: Control, label: String, action: Callable) -> Button:
	var button: Button = pad._button(list, label, _act.bind(part, action))
	button.clip_text = true
	if "events" in part:
		button.mouse_entered.connect(_hover.bind(part, "hovered"))
		button.mouse_exited.connect(_hover.bind(part, "unhovered"))
	return button

func _add_part(part: Control) -> void:
	var title := str(part.name)
	if part is NovelicaButton:
		var button := _button(part, title, _press.bind(part))
		if part is NovelicaLinkButton or part is NovelicaQuitButton or part.has_method("_needs_player") and part._needs_player():
			button.disabled = true
			button.tooltip_text = "Unavailable in the editor"
	elif part is NovelicaPanel and part.closable:
		_button(part, "Close " + title, part.close_by_player.bind(true))
	elif part is NovelicaToggle:
		var options := Rules.toggles(part.toggles)
		for i in options.size():
			_button(part, title + " · " + options[i].text, _toggle.bind(part, i)).set_meta("index", i)
		if not part.is_held(): _button(part, title + " · Submit", _submit.bind(part))
	elif part is NovelicaScenePicker:
		var row: Control = pad._row(list)
		pad._label(row, title)
		var slider := HSlider.new()
		slider.size_flags_horizontal = SIZE_EXPAND_FILL
		slider.min_value = 1
		slider.value_changed.connect(func(value):
			if _allowed(part) and not part._view.scenes.is_empty(): part._view.slider.value = value)
		row.add_child(slider)
		pad._label(row, "")
		for i in part._ranks.size():
			_button(part, "", part._take.bind(i)).set_meta("index", i)
	elif part is NovelicaSlider or part is NovelicaTextInput:
		var row: Control = pad._row(list)
		pad._label(row, title)
		var field: LineEdit = pad._edit(row, "Value")
		if part is NovelicaTextInput: field.max_length = part.max_length
		var set_value := _act.bind(part, _set_value.bind(part, field))
		field.text_submitted.connect(func(_s): set_value.call())
		pad._button(row, "Set", set_value)
		if not part.is_held(): _button(part, title + " · Submit", _submit.bind(part))
	elif part is NovelicaDropdown or part is NovelicaChoice:
		for option in part.suggestions():
			_button(part, title + " · " + option.text, _choose.bind(part, option.value))
		if part is NovelicaDropdown and not part.is_held(): _button(part, title + " · Submit", _submit.bind(part))
	elif part is NovelicaFreeMap:
		for i in part._data.size():
			_button(part, title, part.press.bind(i)).set_meta("index", i)
	elif part is NovelicaPressButton:
		var press := _button(part, title, part._down if part.mode == part.Press.Mode.PRESS else _nothing)
		if part.mode != part.Press.Mode.PRESS:
			press.button_down.connect(_act.bind(part, part._down))
			press.button_up.connect(part._up)
	elif part is NovelicaSkipButton:
		_button(part, title, _skip)
	elif part is NovelicaHideButton:
		_button(part, title, part.press)
	elif part is NovelicaSettingToggle or part is BaseButton:
		var button := _button(part, title, _nothing)
		button.disabled = true
		button.tooltip_text = "Use game playback (F6)"

func _nothing() -> void: pass

func _allowed(part: Control) -> bool:
	if not is_instance_valid(part) or not part.is_visible_in_tree() or not Links.preview(part): return false
	if "enabled" in part and not part.enabled: return false
	if part is NovelicaButton:
		if part.allow.is_valid() or part is NovelicaLinkButton or part is NovelicaQuitButton: return false
		if part.has_method("_needs_player") and part._needs_player(): return false
		if part is NovelicaSegmentButton and not pad.panel.book_mode: return false
	if part is NovelicaHideButton and not pad.panel.book_mode: return false
	if part is NovelicaPanel: return part._closes() and part._is_top()
	return true

func _hover(part: Control, event: String) -> void:
	if _allowed(part): Links.tell(part, event)

func _act(part: Control, action: Callable) -> void:
	if _allowed(part) and pending == null: action.call()

func _press(part: NovelicaButton) -> void:
	Links.tell(part, "released")
	if "question" in part and not part.question.is_empty():
		pending = part
		question.text = Actions.spoken(part.question, part)
		yes.show()
		image.hide()
		dialog.show()
		pad.book.hold_pause(self)
	else: _run(part)

func _confirm() -> void:
	var part := pending
	_cancel()
	if _allowed(part): _run(part)

func _run(part: NovelicaButton) -> void:
	Links.tell(part, "pressed")
	if part is NovelicaSegmentButton: part._function()
	elif part is NovelicaImageButton and part.picture != null:
		pending = part
		question.text = part.name
		image.texture = part.picture
		image.show()
		yes.hide()
		dialog.show()
		pad.book.hold_pause(self)

func _cancel() -> void:
	if pending == null: return
	pending = null
	dialog.hide()
	image.texture = null
	if is_instance_valid(pad.book): pad.book.release_pause(self)

func _skip() -> void:
	if pad.current() != null: pad.current().skip_video()

func _submit(part: Control) -> void: part._send(part.current_value())

func _toggle(part: NovelicaToggle, index: int) -> void:
	if index < part._items.size(): part._items[index].button_pressed = not part._items[index].button_pressed

func _choose(part: Control, value: Variant) -> void:
	if part is NovelicaChoice: part._send(value)
	else: part.set_value(value)

func _set_value(part: Control, field: LineEdit) -> void:
	if part is NovelicaSlider and not field.text.is_valid_float(): return
	part.set_value(field.text.to_float() if part is NovelicaSlider else field.text)
	field.release_focus()

func refresh(node: Node, waiting: Node, halted: bool) -> void:
	if not is_instance_valid(list) or pad.preview == null: return
	var count: int = pad.preview.warnings.size()
	for item in items:
		var part: Control = item[0]
		var control: Control = item[1]
		var separate_answer := part == waiting and not (part is NovelicaToggle or part is NovelicaFreeMap or part is NovelicaPressButton)
		control.visible = not separate_answer and part.is_visible_in_tree()
		if not control.visible: continue
		var enabled := _allowed(part) and not (part == waiting and halted)
		if part is NovelicaPanel: control.visible = enabled
		elif part is NovelicaSkipButton: control.visible = node != null and node.can_skip_video()
		elif part is NovelicaButton:
			control.text = "Button" if part.text.strip_edges().is_empty() else str(part.name) + " · " + part.text
		elif part is NovelicaScenePicker:
			var count_of_scenes: int = part._view.scenes.size()
			enabled = enabled and not halted and count_of_scenes > 0
			if control is Button:
				var index: int = control.get_meta("index")
				control.text = part._ranks[index].text
			else:
				var slider: HSlider = control.get_child(1)
				slider.editable = enabled and count_of_scenes > 1
				slider.max_value = maxi(1, count_of_scenes)
				slider.set_value_no_signal(part._view.slider.value)
				control.get_child(2).text = "%d / %d" % [slider.value if count_of_scenes else 0, count_of_scenes]
				count += 1
				continue
		elif part is NovelicaHideButton:
			enabled = enabled and pad.panel.book_mode
		elif part is BaseButton or part is NovelicaSettingToggle:
			enabled = false
		elif part is NovelicaFreeMap:
			var i: int = control.get_meta("index")
			enabled = enabled and part._shown[i]
			control.visible = part._shown[i] or part.while_locked != "Hidden"
			control.text = str(part.name) + " · " + (part.unknown if not part._shown[i] and part.while_locked == "Unknown" else part._data[i].label)
		elif part is NovelicaToggle and control.has_meta("index"):
			var i: int = control.get_meta("index")
			control.text = ("[x] " if part._items[i].button_pressed else "[ ] ") + str(part.name) + " · " + Rules.toggles(part.toggles)[i].text
		if control is Button: control.disabled = not enabled
		else:
			var field: LineEdit = control.get_child(1)
			field.editable = enabled
			if not field.has_focus(): field.text = str(part.current_value() if part is NovelicaSlider else part.held_value())
			control.get_child(2).disabled = not enabled
		if control.visible: count += 1
	list.visible = pending == null
	visible = count > 0 or pending != null
