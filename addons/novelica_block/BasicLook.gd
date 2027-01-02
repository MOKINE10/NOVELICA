@tool
extends VBoxContainer
# Look of a text, a picture or a box. They are nodes of Godot without a style,
# so the rows show the values of the node itself.
const Elements = preload("res://Runtime/Godot/UI/UiElements.gd")
const Styles = preload("res://Runtime/Godot/UI/UiStyles.gd")
const FONT := "theme_override_fonts/font"
const TEXT := [["Font", FONT, TYPE_OBJECT, PROPERTY_HINT_RESOURCE_TYPE, "FontFile"], ["Font Size", "theme_override_font_sizes/font_size", TYPE_INT, PROPERTY_HINT_RANGE, "1,200,1,or_greater,suffix:px"],
	["Text Color", "theme_override_colors/font_color", TYPE_COLOR, 0, ""], ["Align", "horizontal_alignment", TYPE_INT, PROPERTY_HINT_ENUM, "Left,Center,Right,Fill"], ["Vertical Align", "vertical_alignment", TYPE_INT, PROPERTY_HINT_ENUM, "Top,Center,Bottom,Fill"],
	["Outline", "theme_override_constants/outline_size", TYPE_FLOAT, PROPERTY_HINT_RANGE, "0,20,0.25,or_greater,suffix:px"], ["Outline Color", "theme_override_colors/font_outline_color", TYPE_COLOR, 0, ""]]
const ROWS := {
	"Text": TEXT, "ValueText": TEXT,
	"Image": [["Image", "texture", TYPE_OBJECT, PROPERTY_HINT_RESOURCE_TYPE, "Texture2D"], ["Fit", "stretch_mode", TYPE_INT, PROPERTY_HINT_ENUM, ""]],
	"Box": [["Color", "color", TYPE_COLOR, 0, ""]]}

var history: EditorUndoRedoManager
var node: Control
var _rows := []
var _since := 0.0

static func fits(object: Object) -> bool: return object is Control and ROWS.has(Elements.type_of(object))

func setup(of: Control) -> void:
	node = of
	var title := Label.new()
	title.text = "Look"
	title.theme_type_variation = &"HeaderSmall"
	add_child(title)

# As in LookPanel.gd, not before the Inspector is done.
func _ready() -> void: _build.call_deferred()

func _build() -> void:
	if not is_instance_valid(node) or not is_inside_tree(): return
	for item in ROWS[Elements.type_of(node)]:
		var hint: String = item[4] if item[1] != "stretch_mode" else ",".join(Elements.FITS.keys().map(func(key): return "%s:%d" % [key.capitalize(), Elements.FITS[key]]))
		var line := HBoxContainer.new()
		var row := EditorInspector.instantiate_property_editor(self, item[2], item[1], item[3], hint, PROPERTY_USAGE_EDITOR)
		row.set_object_and_property(self, item[1])
		row.label = item[0]
		row.selectable = false
		row.size_flags_horizontal = SIZE_EXPAND_FILL
		row.property_changed.connect(func(_property, value, _field, _changing): _put(item[0], item[1], value))
		row.set_meta("path", item[1])
		line.add_child(row)
		var back := Button.new()
		back.text = "↺"
		back.flat = true
		back.tooltip_text = "Takes it from the Theme again."
		back.pressed.connect(func(): _put(item[0], item[1], null))
		line.add_child(back)
		row.set_meta("back", back)
		add_child(line)
		_rows.append(row)
	refresh()

func _process(delta: float) -> void:
	_since += delta
	if _since < 0.25 or not is_instance_valid(node) or not is_visible_in_tree(): return
	_since = 0.0
	refresh()

func refresh() -> void:
	for row in _rows:
		var path: String = row.get_meta("path")
		row.get_meta("back").visible = path.begins_with("theme_override") and node.get(path) != null
		var value: Variant = get(path)
		if row.has_meta("shown") and row.get_meta("shown") == [value]: continue
		row.set_meta("shown", [value])
		row.update_property()

func _get(property: StringName) -> Variant:
	if not is_instance_valid(node) or not ROWS.get(Elements.type_of(node), []).any(func(item): return item[1] == property): return null
	var item := property.get_slice("/", 1)
	match property.get_slice("/", 0):
		"theme_override_fonts": return node.get_theme_font(item)
		"theme_override_font_sizes": return node.get_theme_font_size(item)
		"theme_override_colors": return node.get_theme_color(item)
		"theme_override_constants": return node.get_theme_constant(item) / float(Styles.OUTLINE_UNIT)
	return node.get(property)

func _put(label: String, path: String, value: Variant) -> void:
	if path.ends_with("outline_size") and value != null: value = roundi(value * Styles.OUTLINE_UNIT)
	history.create_action("%s of %s" % [label, node.name], UndoRedo.MERGE_ENDS, node)
	history.add_do_property(node, path, value)
	history.add_undo_property(node, path, node.get(path))
	if path == "stretch_mode":
		history.add_do_property(node, "expand_mode", TextureRect.EXPAND_IGNORE_SIZE)
		history.add_undo_property(node, "expand_mode", node.expand_mode)
	history.commit_action()
	refresh()
