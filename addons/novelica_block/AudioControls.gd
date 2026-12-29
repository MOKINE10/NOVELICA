@tool
extends VBoxContainer

const Divider = preload("res://addons/novelica_block/InspectorDivider.gd")

const Plan = preload("res://Core/Audio/AudioPlan.gd")
const Arguments = preload("res://addons/novelica_block/Arguments.gd")
const Session = preload("res://Runtime/Godot/Audio/AudioSession.gd")
var segment: Control
var history: EditorUndoRedoManager
var _cards := VBoxContainer.new()
var _collapsed := {}
var _loop_open := {}
var _queued := false

static func commit(target: Control, undo: EditorUndoRedoManager, ops: Array, title: String) -> void:
	undo.create_action(title, UndoRedo.MERGE_DISABLE, target)
	undo.add_do_property(target, "audio_controls", ops)
	undo.add_undo_property(target, "audio_controls", target.audio_controls)
	undo.commit_action()

func _ready() -> void:
	add_child(Divider.new())
	var menu := MenuButton.new()
	menu.text = "+ Add Audio Control"
	menu.flat = false
	for track in Plan.TRACKS:
		if track != "BGM": menu.get_popup().add_separator()
		for action in Plan.ACTIONS:
			menu.get_popup().add_item(track + " " + action, Plan.TRACKS.find(track) * 3 + Plan.ACTIONS.find(action))
	menu.get_popup().id_pressed.connect(_add)
	add_child(menu)
	add_child(_cards)
	segment.configuration_changed.connect(_schedule)
	_refresh()

func _schedule() -> void:
	if not _queued:
		_queued = true
		_refresh.call_deferred()

func _refresh() -> void:
	_queued = false
	if not is_inside_tree() or not is_instance_valid(segment): return
	for child in _cards.get_children():
		_cards.remove_child(child)
		child.queue_free()
	for i in segment.audio_controls.size():
		_card(i, segment.audio_controls[i])

func _add(id: int) -> void:
	var ops: Array = segment.audio_controls.duplicate(true)
	_collapsed.erase(ops.size())
	_loop_open.erase(ops.size())
	ops.append(Plan.create(Plan.TRACKS[floori(id / 3.0)], Plan.ACTIONS[id % 3]))
	commit(segment, history, ops, "Add Audio Control")

func _move(i: int, direction: int) -> void:
	var ops: Array = segment.audio_controls.duplicate(true)
	var item: Dictionary = ops.pop_at(i)
	if direction: ops.insert(i + direction, item)
	_collapsed.clear()
	_loop_open.clear()
	commit(segment, history, ops, "Move Audio Control" if direction else "Delete Audio Control")

func _edit(value: Variant, i: int, field: String) -> void:
	var ops: Array = segment.audio_controls.duplicate(true)
	if i >= ops.size(): return
	if field == "volume": value /= 100.0
	if field == "channel": value = int(value)
	if field == "block_id" and value == "":
		ops[i].wait_for_completion = false
		ops[i].offset = maxf(0.0, ops[i].get("offset", 0.0))
	# Points in time belong to one file.
	if field == "asset" and value != ops[i].get("asset", ""):
		for key in ["play_from", "play_to"]: ops[i].erase(key)
	if field == "asset" and value != ops[i].get("asset", "") and Plan.persistent(ops[i].track):
		ops[i].loop_start = 0.0
		ops[i].loop_end = 0.0
	ops[i][field] = value
	if Plan.ADDED.get(field) == value: ops[i].erase(field)
	if ops != segment.audio_controls: commit(segment, history, ops, "Edit Audio Control")

func _file(i: int, path: String) -> void:
	var picker := FileDialog.new()
	picker.file_mode = FileDialog.FILE_MODE_OPEN_FILE
	picker.access = FileDialog.ACCESS_RESOURCES
	picker.root_subfolder = "res://Assets"
	picker.filters = PackedStringArray(["*.wav, *.ogg, *.mp3 ; Audio"])
	picker.current_dir = path.get_base_dir() if not path.is_empty() else "res://Assets/Audio"
	picker.file_selected.connect(_edit.bind(i, "asset"))
	picker.visibility_changed.connect(func():
		if not picker.visible: picker.queue_free())
	add_child(picker)
	picker.popup_centered_ratio(0.65)

func _button(parent: Node, title: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = title
	button.pressed.connect(action)
	parent.add_child(button)
	return button

func _row(parent: Node, title: String, control: Control) -> void:
	var row := HBoxContainer.new()
	parent.add_child(row)
	var label := Label.new()
	label.text = title
	label.size_flags_horizontal = SIZE_EXPAND_FILL
	row.add_child(label)
	control.size_flags_horizontal = SIZE_EXPAND_FILL
	row.add_child(control)

func _number(body: Node, title: String, i: int, op: Dictionary, field: String, step: float, minimum: float, maximum: float, suffix := "") -> void:
	var box := SpinBox.new()
	box.min_value = minimum
	box.max_value = maximum
	box.allow_greater = field != "pan"
	box.allow_lesser = field == "offset" and not op.block_id.is_empty()
	box.step = step
	box.suffix = suffix
	box.value = op[field] * (100.0 if field == "volume" else 1.0)
	box.value_changed.connect(_edit.bind(i, field))
	_row(body, title, box)

func _check(parent: Node, title: String, enabled: bool, action: Callable) -> CheckBox:
	var check := CheckBox.new()
	check.text = title
	check.button_pressed = enabled
	check.toggled.connect(action)
	parent.add_child(check)
	return check

func _loop_range(body: Node, i: int, op: Dictionary, length: float) -> void:
	var details := VBoxContainer.new()
	details.visible = _loop_open.get(i, op.loop_start > 0.0 or op.loop_end > 0.0)
	var title := func() -> String: return ("▾ " if details.visible else "▸ ") + "Loop Range"
	var fold := _button(body, title.call(), func(): pass)
	fold.flat = true
	fold.alignment = HORIZONTAL_ALIGNMENT_LEFT
	fold.pressed.connect(func():
		details.visible = not details.visible
		_loop_open[i] = details.visible
		fold.text = title.call())
	body.add_child(details)
	_number(details, "Loop Start", i, op, "loop_start", 0.001, 0, maxf(length, 0.001), "s")
	_number(details, "Loop End", i, op, "loop_end", 0.001, 0, maxf(length, 0.001), "s")
	var tip := "Plays from the head of the file to Loop End, then repeats from Loop Start. A Loop End of 0 is the end of the file."
	for row in details.get_children(): row.tooltip_text = tip

func _part_range(body: Node, i: int, op: Dictionary, length: float) -> void:
	var first := body.get_child_count()
	_number(body, "Play From", i, op, "play_from", 0.001, 0, maxf(length, 0.001), "s")
	if not Plan.persistent(op.track): _number(body, "Play To", i, op, "play_to", 0.001, 0, maxf(length, 0.001), "s")
	for row in body.get_children().slice(first): row.tooltip_text = "Seconds in the file. A Play To of 0 is its end."

func _card(i: int, raw: Dictionary) -> void:
	var op := Plan.create(raw.track, raw.action).merged(raw, true).merged(Plan.ADDED)
	var panel := PanelContainer.new()
	if i > 0:
		_cards.add_child(Divider.new())
	_cards.add_child(panel)
	var column := VBoxContainer.new()
	panel.add_child(column)
	var header := HBoxContainer.new()
	column.add_child(header)
	var body := VBoxContainer.new()
	column.add_child(body)
	body.visible = not _collapsed.get(i, false)
	var title := _button(header, "%d   %s %s" % [i+1, op.track, op.action], func():
		body.visible = not body.visible
		_collapsed[i] = not body.visible)
	title.alignment = HORIZONTAL_ALIGNMENT_LEFT
	title.size_flags_horizontal = SIZE_EXPAND_FILL
	title.clip_text = true
	_button(header, "↑", _move.bind(i, -1)).disabled = i == 0
	_button(header, "↓", _move.bind(i, 1)).disabled = i == segment.audio_controls.size()-1
	_button(header, "×", _move.bind(i, 0)).tooltip_text = "Delete Audio Control"
	if op.has("channel"): _number(body, "Channel", i, op, "channel", 1, 0, 10)
	if op.action == "Play":
		var stream := Session.source(op.asset)
		var line := HBoxContainer.new()
		body.add_child(line)
		var file := _button(line, "Choose Audio…" if stream == null else "%s   ·   %.2f s" % [op.asset.get_file(), stream.get_length()], _file.bind(i, op.asset))
		file.clip_text = true
		file.tooltip_text = op.asset
		file.size_flags_horizontal = SIZE_EXPAND_FILL
		file.disabled = not op.argument.is_empty()
		var link := MenuButton.new()
		Arguments.fill_link(link, Arguments.owner_of(segment), "Sound", op.argument)
		link.get_popup().index_pressed.connect(func(index): Arguments.link_sound(history, segment, i, link.get_popup().get_item_metadata(index)))
		line.add_child(link)
		if op.has("loop"):
			_check(body, "Loop", op.loop, _edit.bind(i, "loop"))
			_part_range(body, i, op, stream.get_length() if stream != null else 0.0)
			if op.loop: _loop_range(body, i, op, stream.get_length() if stream != null else 0.0)
		else:
			_part_range(body, i, op, stream.get_length() if stream != null else 0.0)
			_number(body, "Pitch", i, op, "pitch", 0.01, 0.01, 2)
			_number(body, "Pan", i, op, "pan", 0.01, -1, 1)
	if op.has("volume"): _number(body, "Volume", i, op, "volume", 0.1, 0, 100, "%")
	_number(body, "Fade Duration", i, op, "fade_duration", 0.1, 0, 10, "s")
	if op.fade_duration > 0.0:
		var curve := OptionButton.new()
		for name_of in Plan.FadeCurve.NAMES: curve.add_item(name_of)
		curve.select(Plan.FadeCurve.NAMES.find(op.get("fade_curve", Plan.FadeCurve.LINEAR)))
		curve.tooltip_text = "Log changes fast at first, Exp at the end."
		curve.item_selected.connect(func(j): _edit(Plan.FadeCurve.NAMES[j], i, "fade_curve"))
		_row(body, "Fade Curve", curve)
	body.add_child(Divider.new(true))
	var blocks: Array = segment.get_blocks()
	var synced: bool = not op.block_id.is_empty()
	_check(body, "Sync Block Head", synced, func(on): _edit(blocks[0].block_id if on else "", i, "block_id")).disabled = blocks.is_empty() and not synced
	if synced:
		var picker := OptionButton.new()
		var found := -1
		for j in blocks.size():
			picker.add_item("Block %d" % (j + 1))
			if blocks[j].block_id == op.block_id: found = j
		picker.select(found)
		if found < 0: picker.text = "Missing Block"
		picker.item_selected.connect(func(j): _edit(blocks[j].block_id, i, "block_id"))
		_row(body, "Block", picker)
	_number(body, "Start Offset", i, op, "offset", 0.1, -10 if synced else 0, 10, "s")
	if synced:
		var wait := _check(body, "Wait for Completion", op.wait_for_completion, _edit.bind(i, "wait_for_completion"))
		wait.tooltip_text = "Wait for playback" if op.has("pitch") else "Wait for the fade"
