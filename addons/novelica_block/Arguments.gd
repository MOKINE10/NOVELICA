@tool
extends VBoxContainer

const Divider = preload("res://addons/novelica_block/InspectorDivider.gd")
# What a Functional Segment takes from its callers. The initial values are what is
# seen and heard while it is edited.

const Functional = preload("res://Runtime/Godot/Book/Functional.gd")
const Segment = preload("res://Runtime/Godot/Book/Segment.gd")
const Block = preload("res://Runtime/Godot/Block/Block.gd")
const Calls = preload("res://Runtime/Godot/Book/Calls.gd")
const TreeData = preload("res://Runtime/Godot/Book/BranchTree.gd")
const GodotAssets = preload("res://Runtime/Godot/Text/GodotAssets.gd")
const Formula = preload("res://Core/Interaction/Formula.gd")
const AssetButton = preload("res://addons/novelica_block/AssetButton.gd")
const PICTURES := ["bg_image", "image", "speaker_image", "window_image"]
var segment: Control
var history: EditorUndoRedoManager
var _shown := []
var _queued := false

# The Functional Segment to which a Block or a Segment belongs, or null.
static func owner_of(node: Node) -> Segment:
	while node != null and not node is Segment: node = node.get_parent()
	return node as Segment if node != null and node.get_parent() is Functional else null

static func argument(target: Segment, id: String) -> Dictionary:
	for item in target.arguments if target != null else []:
		if item.id == id: return item
	return {}

static func create(target: Segment, type: String, value: Variant = null) -> Dictionary:
	var names := target.arguments.map(func(item): return item.name)
	var title := type
	var number := 1
	while names.has(title):
		number += 1
		title = type + str(number)
	return {"id": Crypto.new().generate_random_bytes(4).hex_encode(), "name": title, "type": type,
		"value": value if value != null else 0.0 if type == "Number" else ""}

static func resource_of(value: String) -> Resource: return Calls.picture(value)

# Every field which takes a value from an argument, as [object, property].
static func linked(target: Segment) -> Array:
	var result := []
	for block in target.get_blocks():
		for object in [block] + Array(block.objects):
			if object == null: continue
			for property in object.argument_links: result.append([object, property])
	return result

# A new list of arguments, with everything which hangs on it, as one step of Undo.
static func change(history: EditorUndoRedoManager, target: Segment, arguments: Array, title: String) -> void:
	var values := {}
	for item in arguments: values[item.id] = item.value
	history.create_action(title, UndoRedo.MERGE_DISABLE, target)
	_record(history, target, "arguments", arguments)
	var links := {}
	for field in linked(target):
		var id: String = field[0].argument_links[field[1]]
		if not values.has(id):
			if not links.has(field[0]): links[field[0]] = field[0].argument_links.duplicate()
			links[field[0]].erase(field[1])
		elif values[id] != argument(target, id).get("value"): _record(history, field[0], field[1], resource_of(values[id]))
	for object in links: _record(history, object, "argument_links", links[object])
	var sounds: Array = target.audio_controls.duplicate(true)
	for op in sounds:
		if op.get("argument", "").is_empty(): continue
		if values.has(op.argument): op.asset = GodotAssets.runtime_path(values[op.argument])
		else: op.erase("argument")
	if sounds != target.audio_controls: _record(history, target, "audio_controls", sounds)
	for caller in callers(target):
		for key in ["on_start", "on_end"]:
			var steps: Array = caller.get(key).duplicate(true)
			for step in steps:
				if step.get("action") != "Call Segment" or step.segment != target.segment_id: continue
				for id in step.arguments.keys():
					if not values.has(id): step.arguments.erase(id)
			if steps != caller.get(key): _record(history, caller, key, steps)
	history.commit_action()

static func _record(history: EditorUndoRedoManager, object: Object, property: String, value: Variant) -> void:
	history.add_do_property(object, property, value)
	history.add_undo_property(object, property, object.get(property))

# The Segments of the story which call this one.
static func callers(target: Segment) -> Array:
	var book := target.get_parent().get_parent() if target.get_parent() != null else null
	var result := []
	for section in book.get_sections() if book != null and book.has_method("get_sections") else []:
		for other in section.get_segments():
			if (other.on_start + other.on_end).any(func(step): return step.get("action") == "Call Segment" and step.segment == target.segment_id): result.append(other)
	return result

# Gives a picture field to an argument. An empty id makes a new one of its value,
# and null takes the field back.
static func link(history: EditorUndoRedoManager, target: Segment, object: Object, property: String, id: Variant) -> void:
	var links: Dictionary = object.argument_links.duplicate()
	history.create_action("Unlink Argument" if id == null else "Link Argument", UndoRedo.MERGE_DISABLE, target)
	if id == null: links.erase(property)
	else:
		if id.is_empty():
			var value: Resource = object.get(property)
			var made := create(target, "Picture", GodotAssets.stored_path(value.resource_path) if value != null else "")
			_record(history, target, "arguments", target.arguments + [made])
			id = made.id
		else: _record(history, object, property, resource_of(argument(target, id).value))
		links[property] = id
	_record(history, object, "argument_links", links)
	history.commit_action()

static func link_sound(history: EditorUndoRedoManager, target: Segment, index: int, id: Variant) -> void:
	var sounds: Array = target.audio_controls.duplicate(true)
	history.create_action("Unlink Argument" if id == null else "Link Argument", UndoRedo.MERGE_DISABLE, target)
	if id == null: sounds[index].erase("argument")
	else:
		if id.is_empty():
			var made := create(target, "Sound", GodotAssets.stored_path(sounds[index].asset))
			_record(history, target, "arguments", target.arguments + [made])
			id = made.id
		else: sounds[index].asset = GodotAssets.runtime_path(argument(target, id).value)
		sounds[index].argument = id
	_record(history, target, "audio_controls", sounds)
	history.commit_action()

# Links which mean nothing where the copy now lies.
static func prune(object: Object, target: Segment) -> void:
	var kept := {}
	for property in object.argument_links:
		if not argument(target, object.argument_links[property]).is_empty(): kept[property] = object.argument_links[property]
	if kept != object.argument_links: object.argument_links = kept

# The button beside a field: "⇐", or "⇐ Voice" when an argument gives the value.
static func fill_link(menu: MenuButton, target: Segment, type: String, id: String) -> void:
	menu.visible = target != null
	if target == null: return
	var found := argument(target, id)
	menu.flat = false
	menu.text = "⇐" if id.is_empty() else "⇐ " + found.get("name", "(Missing)")
	menu.tooltip_text = "Let the caller give this value." if id.is_empty() else "Each Call Segment gives this value. Edit the initial one in Arguments of the Segment."
	var popup := menu.get_popup()
	popup.clear()
	for item in target.arguments:
		if item.type != type: continue
		popup.add_item(item.name)
		popup.set_item_metadata(popup.item_count - 1, item.id)
		popup.set_item_disabled(popup.item_count - 1, item.id == id)
	popup.add_item("New Argument")
	popup.set_item_metadata(popup.item_count - 1, "")
	if not id.is_empty(): popup.add_item("Unlink")

# An editor for one value.
static func input(item: Dictionary, value: Variant, changed: Callable) -> Control:
	if item.type in ["Picture", "Sound"]:
		var button := AssetButton.new()
		button.setup(item.type, value, changed)
		return button
	if item.type == "Number":
		var spin := SpinBox.new()
		spin.min_value = -1000000
		spin.max_value = 1000000
		spin.step = 0.001
		spin.allow_greater = true
		spin.allow_lesser = true
		spin.value = value
		spin.value_changed.connect(changed)
		return spin
	var line := LineEdit.new()
	line.text = value
	line.text_submitted.connect(func(_value): line.release_focus())
	line.focus_exited.connect(func():
		if line.is_inside_tree() and line.text != value: changed.call(line.text))
	return line

func _ready() -> void:
	segment.configuration_changed.connect(_schedule)
	_refresh()

func _schedule() -> void:
	if _queued or _shown == segment.arguments: return
	_queued = true
	_refresh.call_deferred()

func _refresh() -> void:
	_queued = false
	if not is_inside_tree() or not is_instance_valid(segment): return
	for child in get_children():
		remove_child(child)
		child.queue_free()
	_shown = segment.arguments.duplicate(true)
	add_child(Divider.new())
	var menu := MenuButton.new()
	menu.text = "+ Add Argument"
	menu.flat = false
	menu.tooltip_text = "Pictures and sounds are linked with ⇐ beside a field. Texts and numbers are read as {name}, and in Expressions."
	for type in Calls.TYPES: menu.get_popup().add_item(type)
	menu.get_popup().index_pressed.connect(func(index): change(history, segment, segment.arguments + [create(segment, Calls.TYPES[index])], "Add Argument"))
	add_child(menu)
	for i in _shown.size(): _row(i)
	var issue: String = segment.arguments_problem()
	if issue.is_empty(): return
	var warning := Label.new()
	warning.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	warning.text = issue
	warning.add_theme_color_override("font_color", Color.SANDY_BROWN)
	add_child(warning)

func _row(i: int) -> void:
	var item: Dictionary = _shown[i]
	var panel := PanelContainer.new()
	if i > 0:
		add_child(Divider.new())
	add_child(panel)
	var card := VBoxContainer.new()
	panel.add_child(card)
	var head := HBoxContainer.new()
	card.add_child(head)
	var title := LineEdit.new()
	title.text = item.name
	title.size_flags_horizontal = SIZE_EXPAND_FILL
	title.text_submitted.connect(func(_value): title.release_focus())
	title.focus_exited.connect(func():
		if title.is_inside_tree() and title.text != item.name: edit(i, "name", title.text))
	head.add_child(title)
	var type := Label.new()
	type.text = item.type
	head.add_child(type)
	var remove := Button.new()
	remove.text = "×"
	remove.tooltip_text = "Delete this argument. Linked fields keep their initial value, and the calls lose theirs."
	remove.pressed.connect(func(): delete(i))
	head.add_child(remove)
	var row := HBoxContainer.new()
	card.add_child(row)
	var caption := Label.new()
	caption.text = "Initial Value"
	row.add_child(caption)
	var value := input(item, item.value, func(given): edit(i, "value", given))
	value.size_flags_horizontal = SIZE_EXPAND_FILL
	row.add_child(value)

func edit(i: int, field: String, value: Variant) -> void:
	var arguments: Array = segment.arguments.duplicate(true)
	if i >= arguments.size() or arguments[i][field] == value: return
	arguments[i][field] = value
	change(history, segment, arguments, "Edit Argument")

func delete(i: int) -> void:
	var arguments: Array = segment.arguments.duplicate(true)
	arguments.remove_at(i)
	change(history, segment, arguments, "Delete Argument")

func _exit_tree() -> void:
	if is_instance_valid(segment) and segment.configuration_changed.is_connected(_schedule): segment.configuration_changed.disconnect(_schedule)
