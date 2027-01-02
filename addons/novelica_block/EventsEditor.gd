@tool
extends VBoxContainer

const Divider = preload("res://addons/novelica_block/InspectorDivider.gd")
# What happens when an element tells something: for every event a list of links,
# each with an element, one of its functions and what goes with it.
const Links = preload("res://Runtime/Godot/UI/Links.gd")
const Core = preload("res://Core/UI/UiLinks.gd")
const Elements = preload("res://Runtime/Godot/UI/UiElements.gd")
const Actions = preload("res://Runtime/Godot/UI/Actions.gd")
const Variables = preload("res://Core/Interaction/Variables.gd")
const FROM := "Value From"
const FROM_HINT := "Whose value is meant by value: what this event brings, or what another element has now. While that one has no value, nothing happens."
const HINTS := {"value": "true, 3, \"text\", a variable, or value for the one of Value From. Also score + 1 or not value.", "expression": "true, 3, \"text\", a variable, or value for the one of Value From. Also score + 1 or not value.",
	"text": "{name} shows the value of a variable, and {value} the one of Value From.", "when": "Leave it out while this is not true, for example score >= 3. Empty always does it.",
	"variable": "Name of a variable of the Book, or of the NovelicaPlayer on a screen", "at": "The number which the value passes"}
# What a new function begins with.
const FIRST := {"SetShown": "true", "SetEnabled": "true", "SetValue": "0", "AddValue": "1"}
# Always listed. The others are added with More Events.
const RARE := ["shown_changed", "hovered", "unhovered"]
const VARIABLE := "Variable"
const MESSAGE := "Message"

var node: Node
var history: EditorUndoRedoManager
var _shown: Variant
var _path := ""

static func type_of(from: Node) -> String:
	return Core.UI if from is NovelicaUI else Core.SCREEN if from.has_method("is_screen") else Elements.type_of(from)

static func can_edit(from: Object) -> bool:
	return from is Node and "events" in from and from.is_inside_tree() and Actions.root_of(from) != null and not Core.EVENTS.keys().filter(func(event): return event in Core.events_of(type_of(from))).is_empty()

func _ready() -> void: _refresh()

func _process(_delta: float) -> void:
	if is_instance_valid(node) and node.is_inside_tree() and (_shown == null or _shown != node.events): _refresh()

func root() -> Node: return Actions.root_of(node)

func _refresh() -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()
	_shown = node.events.duplicate(true)
	var title := Label.new()
	title.text = "Events"
	title.theme_type_variation = &"HeaderSmall"
	add_child(title)
	var known := Core.events_of(type_of(node))
	for event in known:
		if event in RARE and node.events.get(event, []).is_empty(): continue
		_event(event)
	var rare := known.filter(func(event): return event in RARE and node.events.get(event, []).is_empty())
	if rare.is_empty(): return
	var more := MenuButton.new()
	more.text = "More Events"
	more.flat = false
	for event in rare: more.get_popup().add_item(event.capitalize())
	more.get_popup().index_pressed.connect(func(index): add_link(rare[index]))
	add_child(more)

func _event(event: String) -> void:
	if get_child_count() > 0: add_child(Divider.new(true))
	var row := HBoxContainer.new()
	var label := Label.new()
	label.text = event.capitalize()
	label.size_flags_horizontal = SIZE_EXPAND_FILL
	row.add_child(label)
	var add := Button.new()
	add.text = "+"
	add.tooltip_text = "Do something when this happens. Everything below runs from top to bottom."
	add.pressed.connect(add_link.bind(event))
	row.add_child(add)
	add_child(row)
	for i in node.events.get(event, []).size(): _link(event, i)

func _link(event: String, i: int) -> void:
	var link: Dictionary = node.events[event][i]
	var frame := PanelContainer.new()
	if i > 0:
		add_child(Divider.new())
	add_child(frame)
	var box := VBoxContainer.new()
	frame.add_child(box)
	var row := HBoxContainer.new()
	box.add_child(row)
	row.add_child(_targets(event, i, link))
	var up := Button.new()
	up.text = "↑"
	up.tooltip_text = "Do it earlier"
	up.disabled = i == 0
	up.pressed.connect(move_link.bind(event, i, i - 1))
	row.add_child(up)
	var remove := Button.new()
	remove.text = "×"
	remove.tooltip_text = "Remove"
	remove.pressed.connect(remove_link.bind(event, i))
	row.add_child(remove)
	if _has_target(link): box.add_child(_functions(event, i, link))
	if link.do.is_empty(): return
	if link.do != Links.CALL:
		if Core.takes_value(link.do) or _has_path(link, "from"): _from(box, event, i, link)
		for key in Core.FUNCTIONS[link.do]: _field(box, event, i, link, key)
	if event in Core.CROSSING: _field(box, event, i, link, "at")
	_field(box, event, i, link, "when")
	var problem := problem_of(event, link)
	if problem.is_empty() and link.do != Links.CALL: return
	var note := Label.new()
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.text = problem if not problem.is_empty() else "Only in Godot. Another runtime does not call scripts."
	if not problem.is_empty(): note.add_theme_color_override("font_color", get_theme_color("warning_color", "Editor"))
	box.add_child(note)

static func _has_path(link: Dictionary, key: String) -> bool: return link.has(key) and not str(link[key]).is_empty()
static func _has_target(link: Dictionary) -> bool: return _has_path(link, "target")

func problem_of(event: String, link: Dictionary) -> String:
	if _has_target(link) and node.get_node_or_null(link.target) == null: return "This element is not there any more."
	if link.do == Links.CALL: return ""
	if _has_path(link, "from") and node.get_node_or_null(link.from) == null: return "The element of Value From is not there any more."
	if Core.unfinished(link): return "Not finished yet. It does nothing."
	var plain: Dictionary = Links.plain({event: [link]}, Links.ABOVE if node is NovelicaUI else "" if node == root() else str(root().get_path_to(node)), func(_picture): return "x")
	return Core.validate(plain, type_of(node), types())

func types() -> Dictionary:
	var result := {}
	for other in _elements(): result[str(root().get_path_to(other))] = Elements.type_of(other)
	return result

func _elements() -> Array: return root().find_children("*", "Control", true, true)

# Nodes with a script of the game, whose methods can be called.
static func methods(target: Node) -> Array:
	var script: Script = target.get_script()
	if script == null or script.resource_path.begins_with("res://Runtime/") or script.resource_path.begins_with("res://addons/novelica"): return []
	var result := []
	for method in script.get_script_method_list():
		if not method.name.begins_with("_") and not method.name.begins_with("@") and method.args.size() - method.default_args.size() <= 1 and method.name not in result: result.append(method.name)
	return result

func _targets(event: String, i: int, link: Dictionary) -> OptionButton:
	var options := OptionButton.new()
	options.fit_to_longest_item = false
	options.size_flags_horizontal = SIZE_EXPAND_FILL
	var now: Variant = VARIABLE if link.do == "SetVariable" else link.target if _has_target(link) else MESSAGE if link.do == "ShowToast" else null
	var add := func(text: String, value: Variant):
		options.add_item(text)
		options.set_item_metadata(options.item_count - 1, value)
		if typeof(value) == typeof(now) and value == now: options.select(options.item_count - 1)
	add.call("Select Target", null)
	options.set_item_disabled(0, true)
	add.call("Variable", VARIABLE)
	if Actions.layer_of(node) != null: add.call("Message", MESSAGE)
	var here := _elements()
	for other in here: add.call(("This: " if other == node else "") + str(root().get_path_to(other)), node.get_path_to(other))
	var scene := EditorInterface.get_edited_scene_root()
	if scene != null:
		for other in [scene] + scene.find_children("*", "", true, true):
			if other not in here and not methods(other).is_empty(): add.call("Script: " + str(other.name), node.get_path_to(other))
	if options.selected <= 0 and now != null:
		options.add_item("Missing · " + str(now))
		options.select(options.item_count - 1)
		options.set_item_disabled(options.item_count - 1, true)
	options.item_selected.connect(func(index): choose_target(event, i, options.get_item_metadata(index)))
	return options

# Whose value goes with the function. Those which never have one are left out.
func _from(box: Control, event: String, i: int, link: Dictionary) -> void:
	var options := OptionButton.new()
	options.fit_to_longest_item = false
	options.tooltip_text = FROM_HINT
	options.add_item("This Event")
	options.set_item_metadata(0, NodePath())
	for other in givers():
		options.add_item(("This: " if other == node else "") + str(root().get_path_to(other)))
		options.set_item_metadata(options.item_count - 1, node.get_path_to(other))
		if _has_path(link, "from") and node.get_node_or_null(link.from) == other: options.select(options.item_count - 1)
	if _has_path(link, "from") and options.selected == 0:
		options.add_item("Missing · " + str(link.from))
		options.select(options.item_count - 1)
		options.set_item_disabled(options.item_count - 1, true)
	options.item_selected.connect(func(index): set_field(event, i, "from", options.get_item_metadata(index)))
	_row(box, FROM, options)

func givers() -> Array:
	return _elements().filter(func(other): return Elements.type_of(other) in Core.READABLE and not (other is NovelicaScenePicker and other.has_buttons()))

# The name of a setting and the control for it.
func _row(box: Control, text: String, input: Control) -> HBoxContainer:
	var row := HBoxContainer.new()
	var label := Label.new()
	label.text = text
	label.custom_minimum_size.x = 80
	row.add_child(label)
	input.size_flags_horizontal = SIZE_EXPAND_FILL
	row.add_child(input)
	box.add_child(row)
	return row

func _functions(event: String, i: int, link: Dictionary) -> OptionButton:
	var options := OptionButton.new()
	options.fit_to_longest_item = false
	options.add_item("Select Function")
	options.set_item_disabled(0, true)
	var target := node.get_node_or_null(link.target)
	if target != null:
		if target is Control and root().is_ancestor_of(target):
			for name in _functions_of(target):
				options.add_item(name.capitalize())
				options.set_item_metadata(options.item_count - 1, [name, ""])
				if name == link.do: options.select(options.item_count - 1)
		for name in methods(target):
			options.add_item(name + "()")
			options.set_item_metadata(options.item_count - 1, [Links.CALL, name])
			if link.do == Links.CALL and link.method == name: options.select(options.item_count - 1)
	options.item_selected.connect(func(index): choose_function(event, i, options.get_item_metadata(index)[0], options.get_item_metadata(index)[1]))
	return options

# A screen has no story which waits for an answer.
func _functions_of(target: Node) -> Array:
	return Core.functions_of(Elements.type_of(target)).filter(func(name): return Actions.layer_of(node) != null or name not in Core.STORY)

func _field(box: Control, event: String, i: int, link: Dictionary, key: String) -> void:
	var input: Control
	if key == "image":
		input = EditorResourcePicker.new()
		input.base_type = "Texture2D"
		input.edited_resource = link.get(key)
		input.resource_changed.connect(func(value): set_field(event, i, key, value))
	elif key == "operation":
		input = OptionButton.new()
		for name in Variables.OPERATIONS: input.add_item(name)
		input.select(Variables.OPERATIONS.find(link.get(key, "Set")))
		input.item_selected.connect(func(index): set_field(event, i, key, Variables.OPERATIONS[index]))
	elif key == "at":
		input = SpinBox.new()
		input.allow_greater = true
		input.allow_lesser = true
		input.step = 0.01
		input.set_value_no_signal(link.get(key, 0.0))
		input.value_changed.connect(func(value): set_field(event, i, key, value))
	else:
		input = LineEdit.new()
		input.text = link.get(key, "")
		if key == "when": input.placeholder_text = "Always"
		input.text_submitted.connect(func(_text): input.release_focus())
		input.focus_exited.connect(func():
			if input.is_inside_tree() and input.text != link.get(key, ""): set_field(event, i, key, input.text))
	input.tooltip_text = HINTS.get(key, "")
	var row := _row(box, key.capitalize(), input)
	if key != "variable": return
	var owner_of: Node = Actions.book_of(node) if Actions.layer_of(node) != null else Actions.game_of(node)
	var names: Array = owner_of.variable_definitions.map(func(item): return item.name) if owner_of != null else []
	var choose := MenuButton.new()
	choose.text = "▼"
	choose.flat = false
	choose.disabled = names.is_empty()
	for name in names: choose.get_popup().add_item(name)
	choose.get_popup().index_pressed.connect(func(index): set_field(event, i, key, names[index]))
	row.add_child(choose)

# --- Changes, each of which can be undone

func _commit(events: Dictionary) -> void:
	for event in events.keys():
		if events[event].is_empty(): events.erase(event)
	history.create_action("Events of " + str(node.name), UndoRedo.MERGE_DISABLE, node)
	history.add_do_property(node, "events", events)
	history.add_undo_property(node, "events", node.events)
	history.add_do_method(node, "update_configuration_warnings")
	history.add_undo_method(node, "update_configuration_warnings")
	history.commit_action()

func add_link(event: String) -> void:
	var events: Dictionary = node.events.duplicate(true)
	var link := {"do": ""}
	if event in Core.CROSSING: link.at = 0.0
	events.get_or_add(event, []).append(link)
	_commit(events)

func remove_link(event: String, i: int) -> void:
	var events: Dictionary = node.events.duplicate(true)
	events[event].remove_at(i)
	_commit(events)

func move_link(event: String, i: int, to: int) -> void:
	var events: Dictionary = node.events.duplicate(true)
	events[event].insert(to, events[event].pop_at(i))
	_commit(events)

func set_field(event: String, i: int, key: String, value: Variant) -> void:
	var events: Dictionary = node.events.duplicate(true)
	if key in ["when", "from"] and str(value).strip_edges().is_empty(): events[event][i].erase(key)
	else: events[event][i][key] = value
	_commit(events)

# target: a path from the node, or VARIABLE or MESSAGE.
func choose_target(event: String, i: int, target: Variant) -> void:
	var before: Dictionary = node.events[event][i]
	var next := {"do": ""}
	for key in ["when", "at", "from"]:
		if before.has(key): next[key] = before[key]
	if target is String:
		next.merge({"do": "SetVariable", "variable": "", "expression": ""} if target == VARIABLE else {"do": "ShowToast", "text": ""}, true)
	else:
		next.target = target
		# The same function, where the new target has it.
		var node_there := node.get_node_or_null(target)
		if before.do != Links.CALL and node_there is Control and root().is_ancestor_of(node_there) and before.do in _functions_of(node_there): next = before.merged({"target": target}, true)
	_replace(event, i, next)

func choose_function(event: String, i: int, name: String, method := "") -> void:
	var before: Dictionary = node.events[event][i]
	var next := {"do": name, "target": before.target}
	for key in ["when", "at"] + (["from"] if Core.takes_value(name) else []):
		if before.has(key): next[key] = before[key]
	if name == Links.CALL: next.method = method
	else:
		for key in Core.FUNCTIONS[name]:
			if not Core.FUNCTIONS[name][key].ends_with("?"): next[key] = before.get(key, null if key == "image" else FIRST.get(name, ""))
	_replace(event, i, next)

func _replace(event: String, i: int, link: Dictionary) -> void:
	var events: Dictionary = node.events.duplicate(true)
	events[event][i] = link
	_commit(events)
