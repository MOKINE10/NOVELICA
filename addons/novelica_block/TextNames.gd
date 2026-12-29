@tool
extends VBoxContainer

const Divider = preload("res://addons/novelica_block/InspectorDivider.gd")
# The colors, fonts and pictures which texts of this Book use by name.
const Inline = preload("res://Core/Text/InlineText.gd")
const KINDS := {"text_colors": ["Color", "color"], "text_fonts": ["Font", "font"], "text_images": ["Image", "image"]}
var book: Control
var history: EditorUndoRedoManager
var _shown := {}

func _ready() -> void:
	book.configuration_changed.connect(_check)
	_refresh()

func _state() -> Dictionary:
	var result := {}
	for property in KINDS: result[property] = book.get(property).duplicate()
	return result

func _check() -> void:
	if _shown != _state(): _refresh.call_deferred()

func _refresh() -> void:
	if not is_inside_tree() or not is_instance_valid(book): return
	for child in get_children():
		remove_child(child)
		child.queue_free()
	_shown = _state()
	add_child(Divider.new())
	var row := HBoxContainer.new()
	add_child(row)
	for property in KINDS:
		var add := Button.new()
		add.text = "+ Text " + KINDS[property][0]
		add.tooltip_text = {"text_colors": "A color for [name]...[/name] in dialogue. Common names such as red work without being listed; a color listed here replaces them.",
			"text_fonts": "A font for [font=name]...[/font] in dialogue.", "text_images": "A small picture for [img=name] in dialogue."}[property]
		add.size_flags_horizontal = SIZE_EXPAND_FILL
		add.pressed.connect(_add.bind(property))
		row.add_child(add)
	for property in KINDS:
		for name in _shown[property]: _row(property, name)

func _row(property: String, name: String) -> void:
	var row := HBoxContainer.new()
	add_child(row)
	var line := LineEdit.new()
	line.text = name
	line.size_flags_horizontal = SIZE_EXPAND_FILL
	line.text_submitted.connect(func(_value): line.release_focus())
	line.focus_exited.connect(func():
		if line.is_inside_tree() and line.text != name and not rename(property, name, line.text): line.text = name)
	row.add_child(line)
	var value: Variant = _shown[property][name]
	if property == "text_colors":
		var color := ColorPickerButton.new()
		color.color = value
		color.custom_minimum_size.x = 80
		color.size_flags_horizontal = SIZE_EXPAND_FILL
		# One step for Undo, after the picker is closed.
		color.popup_closed.connect(func(): _set_value(property, name, color.color))
		row.add_child(color)
	else:
		var picker := EditorResourcePicker.new()
		picker.base_type = "Font" if property == "text_fonts" else "Texture2D"
		picker.edited_resource = value
		picker.size_flags_horizontal = SIZE_EXPAND_FILL
		picker.resource_changed.connect(func(resource): _set_value(property, name, resource))
		row.add_child(picker)
	var remove := Button.new()
	remove.text = "×"
	remove.tooltip_text = "Delete"
	remove.pressed.connect(func():
		var items: Dictionary = book.get(property).duplicate()
		items.erase(name)
		_commit(property, items, "Delete Text " + KINDS[property][0]))
	row.add_child(remove)

func _add(property: String) -> void:
	var items: Dictionary = book.get(property).duplicate()
	var base: String = KINDS[property][1]
	var name := base + "1"
	var number := 1
	while items.has(name):
		number += 1
		name = base + str(number)
	items[name] = Color.WHITE if property == "text_colors" else null
	_commit(property, items, "Add Text " + KINDS[property][0])

func rename(property: String, former: String, name: String) -> bool:
	var items: Dictionary = book.get(property)
	if items.has(name) or not Inline.valid_name(name):
		push_warning("This name is already used or cannot be written in a tag: " + name)
		return false
	var next := {}
	for key in items: next[name if key == former else key] = items[key]
	_commit(property, next, "Rename Text " + KINDS[property][0])
	return true

func _set_value(property: String, name: String, value: Variant) -> void:
	var items: Dictionary = book.get(property).duplicate()
	if not items.has(name) or items[name] == value: return
	items[name] = value
	_commit(property, items, "Edit Text " + KINDS[property][0])

func _commit(property: String, items: Dictionary, title: String) -> void:
	history.create_action(title, UndoRedo.MERGE_DISABLE, book)
	history.add_do_property(book, property, items)
	history.add_undo_property(book, property, book.get(property))
	history.commit_action()
