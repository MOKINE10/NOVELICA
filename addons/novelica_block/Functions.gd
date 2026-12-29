@tool
extends VBoxContainer

const Divider = preload("res://addons/novelica_block/InspectorDivider.gd")

const Builder = preload("res://Runtime/Godot/Game/ScreenBuilder.gd")
const Places = preload("res://Runtime/Godot/UI/UiPlaces.gd")
const Steps = preload("res://Core/Interaction/Functions.gd")
# Kind, script and size of the inputs offered by "New".
const KINDS := {
	"Choice": [preload("res://Runtime/Godot/UI/Kit/Choice.gd"), Vector2(1000, 112)],
	"PressButton": [preload("res://Runtime/Godot/UI/Kit/PressButton.gd"), Vector2(480, 128)],
	"Slider": [preload("res://Runtime/Godot/UI/Kit/SliderInput.gd"), Vector2(1000, 128)],
	"Toggle": [preload("res://Runtime/Godot/UI/Kit/ToggleInput.gd"), Vector2(1000, 112)],
	"TextInput": [preload("res://Runtime/Godot/UI/Kit/TextInput.gd"), Vector2(1000, 112)],
	"Dropdown": [preload("res://Runtime/Godot/UI/Kit/Dropdown.gd"), Vector2(1000, 112)],
	"Form": [preload("res://Runtime/Godot/UI/Kit/Form.gd"), Vector2(1640, 960)],
	"FreeMap": [preload("res://Runtime/Godot/UI/Kit/FreeMap.gd"), Vector2(1920, 1080)],
	"InputPanel": [preload("res://Runtime/Godot/UI/Kit/InputPanel.gd"), Vector2(1000, 500)],
}
const Arguments = preload("res://addons/novelica_block/Arguments.gd")
const Sections = preload("res://addons/novelica_block/SectionActions.gd")
const AssetButton = preload("res://addons/novelica_block/AssetButton.gd")
const TreeData = preload("res://Runtime/Godot/Book/BranchTree.gd")
var segment: Control
var history: EditorUndoRedoManager
var _queued := false
var _shown := {}

func _ready() -> void:
	segment.configuration_changed.connect(_schedule)
	var place: Node = _book().get_functional() if _book() != null else null
	if place != null: place.configuration_changed.connect(_refresh, CONNECT_DEFERRED)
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
	add_child(Divider.new())
	for key in ["on_start", "on_end"]:
		if key == "on_end" and not segment.on_start.is_empty(): add_child(Divider.new())
		var menu := MenuButton.new()
		menu.text = "+ Add Function  ·  " + key.capitalize()
		menu.flat = false
		for action in Steps.DEFAULTS:
			# A Functional Segment calls no other one.
			if action != "Call Segment" or Arguments.owner_of(segment) == null: menu.get_popup().add_item(action, Steps.DEFAULTS.keys().find(action))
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
	var step := Steps.create(Steps.DEFAULTS.keys()[id])
	if step.action == "Wait Input":
		var found := _inputs(_ui_root())
		if found.size() == 1: step.input = str(_ui_root().get_path_to(found[0]))
	# Without the property a saved Update Variable runs every time, as it always did.
	if step.action == "Update Variable": step.run_again = false
	if step.action == "Call Segment": step.call_id = Crypto.new().generate_random_bytes(8).hex_encode()
	steps.append(step)
	_commit(key, steps)

func _move(key: String, i: int, direction: int) -> void:
	var steps: Array = segment.get(key).duplicate(true)
	var item: Dictionary = steps.pop_at(i)
	if direction: steps.insert(i + direction, item)
	_commit(key, steps)

func _edit(value: Variant, key: String, i: int, field: String) -> void:
	var steps: Array = segment.get(key).duplicate(true)
	if i >= steps.size() or not Steps.DEFAULTS[Steps.action_of(steps[i])].has(field): return
	steps[i].action = Steps.action_of(steps[i])
	steps[i][field] = value
	_commit(key, steps)

func _card(op: Dictionary, key: String, i: int) -> void:
	op = Steps.updated([op])[0]
	op = Steps.create(Steps.action_of(op)).merged(op, true)
	op.action = Steps.action_of(op)
	var panel := PanelContainer.new()
	if i > 0:
		add_child(Divider.new())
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
	if op.action == "Call Segment":
		_call(card, op, key, i)
		return
	for field in Steps.DEFAULTS[op.action]:
		if field in ["fade_curve", "wait_for_completion"] and op.fade_duration <= 0.0: continue
		# Only what the chosen target needs.
		if op.action == "Fade" and field in ["picture", "color"] and op.to != field.capitalize(): continue
		var row := HBoxContainer.new()
		card.add_child(row)
		var caption := Label.new()
		caption.text = "Target" if field == "segment_id" else field.capitalize()
		if field == "wait_for_completion": caption.text = "Wait for Completion"
		row.add_child(caption)
		var changed := _edit.bind(key, i, field)
		var input: Control
		if field in ["segment_id", "fallback"]:
			input = _targets(op.get(field, ""), changed, field == "fallback")
		elif field == "input":
			input = _input_picker(op[field], changed, key, i)
		elif field == "screen":
			input = _screen_picker(op[field], changed)
		elif field == "operation":
			var options := OptionButton.new()
			for operation in Steps.Variables.OPERATIONS: options.add_item(operation)
			options.select(Steps.Variables.OPERATIONS.find(op[field]))
			options.tooltip_text = "Set replaces the value. The others calculate with the current value."
			options.item_selected.connect(func(index): changed.call(Steps.Variables.OPERATIONS[index]))
			input = options
		elif field == "to":
			var options := OptionButton.new()
			for target in Steps.FADE_TO: options.add_item(target)
			options.select(Steps.FADE_TO.find(op[field]))
			options.tooltip_text = "Covers what is on the screen until the next Block starts. Current Background leaves only the background."
			options.item_selected.connect(func(index): changed.call(Steps.FADE_TO[index]))
			input = options
		elif field == "picture":
			var button := AssetButton.new()
			button.setup("Picture", op[field], changed)
			input = button
		elif field == "color":
			var color := ColorPickerButton.new()
			color.color = Color.from_string(op[field], Color.BLACK)
			color.edit_alpha = false
			color.custom_minimum_size.y = 28
			color.popup_closed.connect(func(): changed.call("#" + color.color.to_html(false)))
			input = color
		elif field in ["jump_priority", "save_answer", "run_again", "wait_for_completion"]:
			var check := CheckBox.new()
			check.button_pressed = op.get(field, false)
			check.tooltip_text = {"wait_for_completion": "Wait for the fade before the next Function.",
				"jump_priority": "Switch an already opened Group to the target Route.",
				"save_answer": "Keep the answer, and go on with it when the reader comes back. Off asks every time.",
				"run_again": "Calculate again after rewinding. Off restores the first result, so Add does not count twice."}[field]
			check.toggled.connect(changed)
			input = check
		elif field == "fade_curve":
			var options := OptionButton.new()
			for curve in Steps.FadeCurve.NAMES: options.add_item(curve)
			options.select(Steps.FadeCurve.NAMES.find(op[field]))
			options.item_selected.connect(func(index): changed.call(Steps.FadeCurve.NAMES[index]))
			input = options
		elif field in ["seconds", "time_limit", "duration", "fade_duration"]:
			var spin := SpinBox.new()
			if field == "time_limit": spin.tooltip_text = "Seconds to answer. 0 waits without a limit."
			if field == "fade_duration": spin.suffix = "s"
			spin.max_value = 10
			spin.allow_greater = true
			spin.step = 0.1
			spin.value = op[field]
			spin.value_changed.connect(changed)
			input = spin
		else:
			var line := LineEdit.new()
			line.text = op[field]
			line.tooltip_text = {"button":"Input Map action or button path under UI/Root", "payload":"JSON object", "expression":"Example: score >= 3 and ready. Also min, max, clamp, round, floor, ceil and abs.", "timeout_value":"Answer when time runs out, e.g. true, 3 or text. Empty uses the current value of the input, or false.", "variable":"Name used in expressions and Route conditions", "text":"{name} shows the value of a variable.", "toast":"Path of a Toast under UI/Root. Empty uses the first one, or the upper right of the screen."}.get(field, "")
			line.text_submitted.connect(func(_value): line.release_focus())
			line.focus_exited.connect(func():
				if line.is_inside_tree() and line.text != op[field]: changed.call(line.text))
			input = line
		input.size_flags_horizontal = SIZE_EXPAND_FILL
		row.add_child(input)

# Which Functional Segment, and what it gets.
func _call(card: Control, op: Dictionary, key: String, i: int) -> void:
	var book := _book()
	var place: Node = book.get_functional() if book != null else null
	var known: Array = place.get_segments() if place != null else []
	var row := HBoxContainer.new()
	card.add_child(row)
	var options := OptionButton.new()
	options.fit_to_longest_item = false
	options.size_flags_horizontal = SIZE_EXPAND_FILL
	options.add_item("Select Functional Segment")
	options.set_item_disabled(0, true)
	for source in known:
		options.add_item(str(source.name))
		options.set_item_metadata(options.item_count - 1, source.segment_id)
		if source.segment_id == op.segment: options.select(options.item_count - 1)
	if not op.segment.is_empty() and options.selected <= 0:
		options.add_item("Missing · " + op.segment)
		options.select(options.item_count - 1)
		options.set_item_disabled(options.item_count - 1, true)
	options.item_selected.connect(func(index): _choose_call(key, i, options.get_item_metadata(index)))
	row.add_child(options)
	var create := Button.new()
	create.text = "New"
	create.tooltip_text = "Add a Functional Segment to the Book and call it here."
	create.disabled = book == null or segment.owner == null and segment != EditorInterface.get_edited_scene_root()
	create.pressed.connect(func(): _new_call(key, i))
	row.add_child(create)
	var source: Node = book.functional_segment(op.segment) if book != null else null
	var edit := Button.new()
	edit.text = "Edit"
	edit.disabled = source == null
	edit.pressed.connect(func(): EditorInterface.edit_node(source))
	row.add_child(edit)
	for item in source.arguments if source != null else []:
		var line := HBoxContainer.new()
		card.add_child(line)
		var caption := Label.new()
		caption.text = item.name
		line.add_child(caption)
		var given: bool = op.arguments.has(item.id)
		var input := Arguments.input(item, op.arguments.get(item.id, item.value), func(value): _give(key, i, item.id, value))
		input.size_flags_horizontal = SIZE_EXPAND_FILL
		if not given: input.modulate.a = 0.6
		line.add_child(input)
		var initial := Button.new()
		initial.text = "↺"
		initial.disabled = not given
		initial.tooltip_text = "Use the initial value of the Functional Segment."
		initial.pressed.connect(func(): _give(key, i, item.id, null))
		line.add_child(initial)

func _choose_call(key: String, i: int, id: String) -> void:
	var steps: Array = segment.get(key).duplicate(true)
	if i >= steps.size() or steps[i].get("action") != "Call Segment": return
	# Values belong to the arguments of one Functional Segment.
	if steps[i].segment != id: steps[i].arguments = {}
	steps[i].segment = id
	_commit(key, steps)

func _give(key: String, i: int, id: String, value: Variant) -> void:
	var steps: Array = segment.get(key).duplicate(true)
	if i >= steps.size() or steps[i].get("action") != "Call Segment": return
	if value == null: steps[i].arguments.erase(id)
	else: steps[i].arguments[id] = value
	_commit(key, steps)

func _new_call(key: String, i: int) -> void:
	var steps: Array = segment.get(key).duplicate(true)
	if i >= steps.size() or steps[i].get("action") != "Call Segment": return
	Sections.add_functional(_book(), history, func(made: Node):
		steps[i].segment = made.segment_id
		steps[i].arguments = {}
		history.add_do_property(segment, key, steps)
		history.add_undo_property(segment, key, segment.get(key)))

func _book() -> Node:
	var section := TreeData.section_of(segment)
	var book: Node = section.get_parent() if section != null else null
	return book if book != null and book.has_method("get_functional") else null

func _ui_root() -> Control:
	var book := TreeData.section_of(segment).get_parent() if TreeData.section_of(segment) != null else null
	if book == null or not book.has_method("get_ui_layer") or book.get_ui_layer() == null: return null
	return book.get_ui_layer().ui_root

func _inputs(node: Node) -> Array:
	if node == null: return []
	var result := [node] if node.has_signal("submitted") and not (node.has_method("is_held") and node.is_held()) else []
	for child in node.get_children(): result.append_array(_inputs(child))
	return result

func _input_picker(path: String, changed: Callable, key: String, i: int) -> Control:
	var row := HBoxContainer.new()
	var options := OptionButton.new()
	options.fit_to_longest_item = false
	options.size_flags_horizontal = SIZE_EXPAND_FILL
	options.add_item("Select Input")
	options.set_item_disabled(0, true)
	options.set_item_metadata(0, "")
	var root := _ui_root()
	for node in _inputs(root):
		var value := str(root.get_path_to(node))
		options.add_item(value)
		options.set_item_metadata(options.item_count - 1, value)
		if value == path: options.select(options.item_count - 1)
	if not path.is_empty() and options.selected <= 0:
		options.add_item("Missing · " + path)
		options.select(options.item_count - 1)
		options.set_item_disabled(options.item_count - 1, true)
	options.item_selected.connect(func(index): changed.call(options.get_item_metadata(index)))
	row.add_child(options)
	var create := MenuButton.new()
	create.text = "New"
	create.flat = false
	create.tooltip_text = "Add an input under UI/Root and use it here."
	create.disabled = root == null or root.owner == null
	for kind in KINDS: create.get_popup().add_item(kind)
	create.get_popup().index_pressed.connect(func(index): _new_input(KINDS.keys()[index], key, i))
	row.add_child(create)
	var edit := Button.new()
	edit.text = "Edit"
	edit.tooltip_text = "Edit the options and layout of this input."
	edit.disabled = root == null or path.is_empty() or root.get_node_or_null(NodePath(path)) == null
	edit.pressed.connect(func(): EditorInterface.edit_node(root.get_node(NodePath(path))))
	row.add_child(edit)
	return row

# The screens which the shared Screens.json offers to the story. Others can be
# entered by hand, for games with their own screens.
func _screen_picker(title: String, changed: Callable) -> Control:
	var row := HBoxContainer.new()
	var line := LineEdit.new()
	line.text = title
	line.placeholder_text = "Select Screen"
	line.tooltip_text = "The story waits until this screen is closed. Without a game around the Book it goes on at once."
	line.size_flags_horizontal = SIZE_EXPAND_FILL
	line.text_submitted.connect(func(_value): line.release_focus())
	line.focus_exited.connect(func():
		if line.is_inside_tree() and line.text != title: changed.call(line.text))
	row.add_child(line)
	var choose := MenuButton.new()
	choose.text = "▼"
	choose.flat = false
	var builder := Builder.new()
	var known := []
	if builder.read(Builder.STANDARD): known = builder.for_story()
	for name in known: choose.get_popup().add_item(name)
	choose.disabled = known.is_empty()
	choose.get_popup().index_pressed.connect(func(index): changed.call(known[index]))
	row.add_child(choose)
	return row

func _new_input(kind: String, key: String, i: int) -> void:
	var root := _ui_root()
	var steps: Array = segment.get(key).duplicate(true)
	if root == null or root.owner == null or i >= steps.size() or steps[i].action != "Wait Input": return
	var control: Control = KINDS[kind][0].new()
	var title := kind
	var number := 1
	while root.has_node(NodePath(title)):
		number += 1
		title = "%s%d" % [kind, number]
	control.name = title
	# Centered just above the usual text window. Large ones stand in the middle.
	# Lengths are those of a work whose shorter side has 1080 units.
	var book: Node = root.get_parent().get_parent()
	var frame := Vector2(book.screen_size) if book != null and "screen_size" in book else Vector2(1920, 1080)
	var unit := minf(frame.x, frame.y) / 1080.0
	var size: Vector2 = KINDS[kind][1] * unit if kind != "FreeMap" else frame
	size.x = minf(size.x, frame.x)
	var middle := 0.0 if size.y > 600.0 * unit else frame.y * 0.5 - 356.0 * unit - size.y * 0.5
	Places.take(control, [0.5, 0.5, 0.5, 0.5], [-size.x * 0.5, middle - size.y * 0.5, size.x * 0.5, middle + size.y * 0.5])
	control.grow_horizontal = Control.GROW_DIRECTION_BOTH
	control.grow_vertical = Control.GROW_DIRECTION_BOTH
	steps[i].input = title
	history.create_action("New " + kind, UndoRedo.MERGE_DISABLE, segment)
	history.add_do_method(root, "add_child", control)
	history.add_do_property(control, "owner", root.owner)
	history.add_do_reference(control)
	history.add_do_property(segment, key, steps)
	history.add_undo_property(segment, key, segment.get(key))
	history.add_undo_method(root, "remove_child", control)
	history.commit_action()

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
