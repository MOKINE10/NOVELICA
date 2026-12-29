@tool
extends VBoxContainer

const Divider = preload("res://addons/novelica_block/InspectorDivider.gd")

const Variables = preload("res://Core/Interaction/Variables.gd")
const Formula = preload("res://Core/Interaction/Formula.gd")
const Catalog = preload("res://Core/Assets/CharacterCatalog.gd")
const Inline = preload("res://Core/Text/InlineText.gd")
const Links = preload("res://Runtime/Godot/UI/Links.gd")
const Route = preload("res://Runtime/Godot/Book/Route.gd")
# A Book, or a NovelicaPlayer, whose variables are all shared.
var book: Control
var history: EditorUndoRedoManager
var _shown := []
var _queued := false

func _ready() -> void:
	if not _is_player(): book.configuration_changed.connect(_schedule)
	_refresh()

func _is_player() -> bool: return book.has_method("open_screen")

func _process(_delta: float) -> void:
	if is_instance_valid(book) and _is_player(): _schedule()

func _schedule() -> void:
	if _queued or _shown == book.variable_definitions: return
	_queued = true
	_refresh.call_deferred()

func _refresh() -> void:
	_queued = false
	if not is_inside_tree() or not is_instance_valid(book): return
	for child in get_children():
		remove_child(child)
		child.queue_free()
	_shown = book.variable_definitions.duplicate(true)
	add_child(Divider.new())
	var add := Button.new()
	add.text = "+ Add Variable"
	add.tooltip_text = "Saved in Screens.json, for the screens of this player. Show it in a text as {name} and change it with Events. It outlives every story, and a Book which lists the name with Save In Shared has the same value." if _is_player() else "Saved in Variables.yaml, which may also be edited by hand. Show it in dialogue as {name} and use it in Conditions and Expressions."
	add.pressed.connect(_add.bind("variable"))
	add_child(add)
	if not _shown.is_empty():
		var table := GridContainer.new()
		table.columns = 4 if _is_player() else 5
		add_child(table)
		for title in ["Name", "Type", "Initial Value", ""] if _is_player() else ["Name", "Type", "Initial Value", "Save In", ""]:
			var label := Label.new()
			label.text = title
			table.add_child(label)
		for i in _shown.size(): _row(table, i)
	var issue := Variables.validate(_shown)
	if not issue.is_empty(): _note(issue, Color.SANDY_BROWN)
	if _is_player(): return
	var missing := unlisted(book)
	if missing.is_empty(): return
	_note("Used but not listed: " + ", ".join(missing), Color.SANDY_BROWN)
	var fill := Button.new()
	fill.text = "Add Missing Variables"
	fill.tooltip_text = "Names which only the game sets may also stay unlisted."
	fill.pressed.connect(_add_missing)
	add_child(fill)

func _note(text: String, color: Color) -> void:
	var label := Label.new()
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.text = text
	label.add_theme_color_override("font_color", color)
	add_child(label)

func _row(table: Control, i: int) -> void:
	var item: Dictionary = _shown[i]
	var name_edit := LineEdit.new()
	name_edit.text = item.name
	_expand(table, name_edit)
	_on_text(name_edit, i, "name")
	var type := OptionButton.new()
	for key in Variables.TYPES: type.add_item(key)
	type.select(Variables.TYPES.keys().find(item.type))
	type.item_selected.connect(func(index): _set_type(i, Variables.TYPES.keys()[index]))
	table.add_child(type)
	match item.type:
		"Bool":
			var check := CheckBox.new()
			check.button_pressed = item.initial
			check.toggled.connect(func(value): _edit(i, "initial", value))
			_expand(table, check)
		"Text":
			var line := LineEdit.new()
			line.text = item.initial
			_expand(table, line)
			_on_text(line, i, "initial")
		_:
			var spin := SpinBox.new()
			spin.step = 0.001
			spin.min_value = -1000000
			spin.max_value = 1000000
			spin.allow_greater = true
			spin.allow_lesser = true
			spin.value = item.initial
			# Whole numbers stay integers, as everywhere else.
			spin.value_changed.connect(func(value): _edit(i, "initial", Variables.Rules.number(value)))
			_expand(table, spin)
	var place := OptionButton.new()
	for key in Variables.PLACES: place.add_item(key)
	place.select(Variables.PLACES.find(item.save_in))
	place.tooltip_text = "Bookmark: starts with the Initial Value, and every bookmark keeps its own. System: one value for the whole game, such as a video which has been seen. Shared: as System, but every Book of the game which lists the name has the same value."
	place.item_selected.connect(func(index): _edit(i, "save_in", Variables.PLACES[index]))
	if _is_player(): place.free()
	else: table.add_child(place)
	var remove := Button.new()
	remove.text = "×"
	remove.tooltip_text = "Delete Variable"
	remove.pressed.connect(func():
		var items: Array = book.variable_definitions.duplicate(true)
		items.remove_at(i)
		_commit(items, "Delete Variable"))
	table.add_child(remove)

func _expand(table: Control, control: Control) -> void:
	control.size_flags_horizontal = SIZE_EXPAND_FILL
	table.add_child(control)

func _on_text(line: LineEdit, i: int, field: String) -> void:
	line.text_submitted.connect(func(_value): line.release_focus())
	line.focus_exited.connect(func():
		if line.is_inside_tree() and line.text != _shown[i][field]: _edit(i, field, line.text))

func _add(base: String) -> void:
	var items: Array = book.variable_definitions.duplicate(true)
	var names := items.map(func(item): return item.name)
	var title := base
	var number := 1
	while title in names:
		number += 1
		title = "%s%d" % [base, number]
	items.append(Variables.define(title).merged({"save_in": "Shared" if _is_player() else "Bookmark"}, true))
	_commit(items, "Add Variable")

func _add_missing() -> void:
	var items: Array = book.variable_definitions.duplicate(true)
	for name in unlisted(book): items.append(Variables.define(name))
	_commit(items, "Add Missing Variables")

func _set_type(i: int, type: String) -> void:
	var items: Array = book.variable_definitions.duplicate(true)
	if items[i].type == type: return
	items[i] = Variables.define(items[i].name, type).merged({"save_in": items[i].save_in}, true)
	_commit(items, "Edit Variable")

func _edit(i: int, field: String, value: Variant) -> void:
	var items: Array = book.variable_definitions.duplicate(true)
	if i >= items.size(): return
	items[i][field] = value
	_commit(items, "Edit Variable")

func _commit(items: Array, title: String) -> void:
	if items == book.variable_definitions: return
	history.create_action(title, UndoRedo.MERGE_DISABLE, book)
	history.add_do_property(book, "variable_definitions", items)
	history.add_undo_property(book, "variable_definitions", book.variable_definitions)
	history.commit_action()

# Names which the Book reads, but neither lists nor sets itself.
static func unlisted(target: Node) -> Array:
	var read := {}
	var known := Variables.types(target.variable_definitions)
	var prefixes := []
	var characters := []
	for section in target.get_all_sections():
		for segment in section.get_segments():
			for argument in segment.arguments: known[argument.name] = true
		for route in section.find_children("*", "", true, false):
			if route is Route and not route.condition.strip_edges().is_empty(): _expression(route.condition, read)
		for segment in section.get_segments():
			for step in segment.on_start + segment.on_end:
				if step.has("expression"): _expression(step.expression, read)
				if not step.has("variable"): continue
				if step.action == "Wait Input": prefixes.append(step.variable + "_")
				known[step.variable] = true
			for block in segment.get_blocks():
				for entry in block.objects:
					if entry != null and entry.kind == "video" and entry.skip == "Condition": _expression(entry.skip_condition, read)
					if entry != null and entry.kind == "character": characters.append(entry)
					if entry == null or entry.kind not in ["main_text", "sub_text"]: continue
					var texts := [entry.text, entry.speaker] if entry.kind == "main_text" else [entry.text]
					for text in texts:
						for name in Inline.names(text): read[name] = true
	var layer: Node = target.get_ui_layer()
	if layer != null:
		for node in [layer] + layer.ui_root.find_children("*", "Control", true, false):
			var conditions := []
			if "link" in node:
				for name in Inline.names(node.link): read[name] = true
			if "spots" in node:
				for spot in node.spots.filter(func(item): return item != null):
					conditions.append(spot.condition)
			for link in Links.all(node.events) if "events" in node else []:
				conditions.append_array([link.get("when", ""), link.get("value", ""), link.get("expression", "")])
				if link.do == "SetVariable": known[link.variable] = true
				for name in Inline.names(link.get("text", "")): read[name] = true
			for condition in conditions:
				if not condition.strip_edges().is_empty(): _expression(condition, read)
		for name in ["story_paused", "value", "page", "pages"]: read.erase(name)
	var database: Resource = target.get_character_database()
	for entry in characters:
		var profile: Resource = database.find_character(entry.character_id) if database != null else null
		if profile == null: continue
		for name in Catalog.names(profile.core_data(), {"base_name": entry.base_name, "expression_name": entry.expression_name, "accessory_name": entry.accessory_name}): read[name] = true
	return read.keys().filter(func(name): return not known.has(name) and not prefixes.any(func(prefix): return name.begins_with(prefix)))

static func _expression(source: String, read: Dictionary) -> void:
	for name in Formula.new(source).names(): read[name] = true
