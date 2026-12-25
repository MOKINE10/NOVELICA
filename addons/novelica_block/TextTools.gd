@tool
extends HFlowContainer
# Buttons which put decoration tags around the selected text.
const Inline = preload("res://Core/Text/InlineText.gd")
const SIZES := [50, 75, 125, 150, 200]
const SPEEDS := [25, 50, 150, 200]
# The property editor of the text. Its text field is made by Godot.
var editor: Control
var block: Node

func _ready() -> void:
	_button("B", "Bold  [b]", enclose.bind("b"))
	_button("I", "Italic  [i]", enclose.bind("i"))
	_button("S", "Strikethrough  [s]", enclose.bind("s"))
	_button("U", "Underline  [u]", enclose.bind("u"))
	_button("Ruby", "Reading above the selected characters  [ruby=...]", func(): enclose("ruby", "よみ"))
	_menu("Color", _fill_colors)
	_menu("Size", func(popup): for size in SIZES: _item(popup, "%d%%" % size, enclose.bind("size", "%d%%" % size)))
	_menu("Typing", _fill_typing)
	_menu("More", _fill_more)

func _button(title: String, tooltip: String, action: Callable) -> void:
	var button := Button.new()
	button.text = title
	button.tooltip_text = tooltip
	# The text field keeps its selection.
	button.focus_mode = FOCUS_NONE
	button.pressed.connect(action)
	add_child(button)

func _menu(title: String, fill: Callable) -> void:
	var button := MenuButton.new()
	button.text = title
	button.flat = false
	button.focus_mode = FOCUS_NONE
	button.about_to_popup.connect(func():
		button.get_popup().clear()
		fill.call(button.get_popup()))
	button.get_popup().index_pressed.connect(func(index): button.get_popup().get_item_metadata(index).call())
	add_child(button)

func _item(popup: PopupMenu, title: String, action: Callable) -> void:
	popup.add_item(title)
	popup.set_item_metadata(popup.item_count - 1, action)

func _names() -> Dictionary:
	return block._text_names() if is_instance_valid(block) else {}

func _fill_colors(popup: PopupMenu) -> void:
	var own: Dictionary = _names().get("colors", {})
	for name in own.keys() + Inline.COLORS.keys().filter(func(name): return not own.has(name)):
		_item(popup, name, enclose.bind(name))
		var swatch := GradientTexture2D.new()
		swatch.gradient = Gradient.new()
		swatch.gradient.colors = PackedColorArray([own.get(name, Color.html(Inline.COLORS.get(name, "#fff")))])
		swatch.gradient.offsets = PackedFloat32Array([0.0])
		swatch.width = 16
		swatch.height = 16
		popup.set_item_icon(popup.item_count - 1, swatch)

func _fill_typing(popup: PopupMenu) -> void:
	for speed in SPEEDS: _item(popup, "Speed %d%%" % speed, enclose.bind("speed", "%d%%" % speed))
	_item(popup, "At Once", enclose.bind("nowait"))
	_item(popup, "Wait for Click", surround.bind("", "[click]"))

func _fill_more(popup: PopupMenu) -> void:
	_item(popup, "Emphasis Dots", enclose.bind("dot"))
	_item(popup, "Edge", enclose.bind("edge"))
	_item(popup, "Shadow", enclose.bind("shadow"))
	_item(popup, "Superscript", surround.bind("^{", "}"))
	_item(popup, "Subscript", surround.bind("_{", "}"))
	for name in _names().get("fonts", {}): _item(popup, "Font: " + name, enclose.bind("font", name))
	for name in _names().get("images", {}): _item(popup, "Image: " + name, surround.bind("[img=%s]" % name, ""))

func enclose(tag: String, value := "") -> void:
	surround("[%s]" % (tag if value.is_empty() else "%s=%s" % [tag, value]), "[/%s]" % tag)
	# Type the reading at once.
	if tag == "ruby":
		var field := _field()
		if field == null: return
		var line := field.get_selection_from_line()
		var column := field.get_selection_from_column() - value.length() - 1
		field.select(line, column, line, column + value.length())

# Leaves the enclosed text selected, so that a second tag can follow.
func surround(before: String, after: String) -> void:
	var field := _field()
	if field == null or not field.editable: return
	var selected := field.get_selected_text()
	var line := field.get_selection_from_line() if field.has_selection() else field.get_caret_line()
	var column := field.get_selection_from_column() if field.has_selection() else field.get_caret_column()
	field.begin_complex_operation()
	if field.has_selection(): field.delete_selection()
	field.insert_text_at_caret(before + selected + after)
	field.end_complex_operation()
	column += before.length()
	var last := selected.count("\n")
	field.select(line, column, line + last, column + selected.length() if last == 0 else selected.length() - selected.rfind("\n") - 1)
	field.grab_focus()

func _field() -> TextEdit:
	var fields := editor.find_children("*", "TextEdit", true, false)
	return fields[0] if not fields.is_empty() else null
