@tool
extends VBoxContainer

const Steps = preload("res://Core/Interaction/Functions.gd")
const TreeData = preload("res://Runtime/Godot/Book/BranchTree.gd")
var segment: Control
var history: EditorUndoRedoManager
var _queued := false
var _shown := {}

func _ready() -> void:
	segment.configuration_changed.connect(_schedule)
	_refresh()

func _schedule() -> void:
	if _queued or (_shown.get("on_start") == segment.on_start and _shown.get("on_end") == segment.on_end): return
	_queued = true
	_refresh.call_deferred()

func _refresh() -> void:
	_queued = false
	if not is_inside_tree() or not is_instance_valid(segment): return
	for child in get_children():
		remove_child(child)
		child.queue_free()
	add_child(HSeparator.new())
	for key in ["on_start", "on_end"]:
		var menu := MenuButton.new()
		menu.text = "+ Add Function  ·  " + key.capitalize()
		menu.flat = false
		for action in Steps.DEFAULTS: menu.get_popup().add_item(action)
		menu.get_popup().id_pressed.connect(_add.bind(key))
		add_child(menu)
		var steps: Array = segment.get(key)
		_shown[key] = steps.duplicate(true)
		for i in steps.size(): _card(steps[i], key, i)
		var issue := Steps.validate(steps)
		if not issue.is_empty():
			var warning := Label.new()
			warning.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			warning.text = issue
			warning.add_theme_color_override("font_color", Color.SANDY_BROWN)
			add_child(warning)

func _commit(key: String, steps: Array) -> void:
	if steps == segment.get(key): return
	history.create_action("Edit " + key.capitalize() + " Functions", UndoRedo.MERGE_DISABLE, segment)
	history.add_do_property(segment, key, steps)
	history.add_undo_property(segment, key, segment.get(key))
	history.commit_action()

func _add(id: int, key: String) -> void:
	var steps: Array = segment.get(key).duplicate(true)
	steps.append(Steps.create(Steps.DEFAULTS.keys()[id]))
	_commit(key, steps)

func _move(key: String, i: int, direction: int) -> void:
	var steps: Array = segment.get(key).duplicate(true)
	var item: Dictionary = steps.pop_at(i)
	if direction: steps.insert(i + direction, item)
	_commit(key, steps)

func _edit(value: Variant, key: String, i: int, field: String) -> void:
	var steps: Array = segment.get(key).duplicate(true)
	if i >= steps.size() or not steps[i].has(field): return
	steps[i][field] = value
	_commit(key, steps)

func _card(op: Dictionary, key: String, i: int) -> void:
	var panel := PanelContainer.new()
	add_child(panel)
	var card := VBoxContainer.new()
	panel.add_child(card)
	var title := HBoxContainer.new()
	card.add_child(title)
	var label := Label.new()
	label.text = "%d. %s" % [i + 1, op.action]
	label.size_flags_horizontal = SIZE_EXPAND_FILL
	title.add_child(label)
	for direction in [-1, 1, 0]:
		var button := Button.new()
		button.text = {-1:"↑", 1:"↓", 0:"×"}[direction]
		button.disabled = i + direction < 0 or i + direction >= segment.get(key).size()
		button.pressed.connect(_move.bind(key, i, direction))
		title.add_child(button)
	for field in Steps.DEFAULTS[op.action]:
		var row := HBoxContainer.new()
		card.add_child(row)
		var caption := Label.new()
		caption.text = "Target" if field == "segment_id" else field.capitalize()
		row.add_child(caption)
		var changed := _edit.bind(key, i, field)
		var input: Control
		if field in ["segment_id", "fallback"]:
			input = _targets(op.get(field, ""), changed, field == "fallback")
		elif field == "jump_priority":
			var check := CheckBox.new()
			check.button_pressed = op.get(field, false)
			check.tooltip_text = "Switch an already opened Group to the target Route."
			check.toggled.connect(changed)
			input = check
		elif field == "seconds":
			var spin := SpinBox.new()
			spin.max_value = 10
			spin.allow_greater = true
			spin.step = 0.1
			spin.value = op[field]
			spin.value_changed.connect(changed)
			input = spin
		else:
			var line := LineEdit.new()
			line.text = op[field]
			line.tooltip_text = {"button":"Input Map action or button path under UILayer/Root", "payload":"JSON object", "expression":"Example: score >= 3 and ready"}.get(field, "")
			line.text_submitted.connect(func(_value): line.release_focus())
			line.focus_exited.connect(func():
				if line.is_inside_tree() and line.text != op[field]: changed.call(line.text))
			input = line
		input.size_flags_horizontal = SIZE_EXPAND_FILL
		row.add_child(input)

func _targets(id: String, changed: Callable, optional: bool) -> OptionButton:
	var options := OptionButton.new()
	options.fit_to_longest_item = false
	options.add_item("Skip" if optional else "Select Segment")
	options.set_item_disabled(0, not optional)
	options.set_item_metadata(0, "")
	var section := TreeData.section_of(segment)
	if section == null: return options
	var root := section.get_parent()
	var sections: Array = root.get_sections() if root != null and root.has_method("get_sections") else [section]
	for source in sections:
		for target in source.get_segments():
			var title := str(source.name) + " / " + str(source.get_path_to(target)).replace("/", " / ")
			options.add_item(title)
			var index := options.item_count - 1
			options.set_item_metadata(index, target.segment_id)
			options.set_item_tooltip(index, title)
			if target.segment_id == id: options.select(index)
	if not id.is_empty() and options.selected <= 0:
		options.add_item("Missing · " + id)
		options.select(options.item_count - 1)
		options.set_item_disabled(options.item_count - 1, true)
	options.item_selected.connect(func(index): changed.call(options.get_item_metadata(index)))
	return options
