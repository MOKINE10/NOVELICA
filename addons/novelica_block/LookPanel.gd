@tool
extends VBoxContainer
# Look: the look of a design in the Inspector, by the parts one sees. It edits the
# Design it is given: a design scene, or the hidden one of an element.
const Look = preload("res://addons/novelica_block/Look.gd")
const Design = preload("res://addons/novelica_block/Design.gd")
const UiStyle = preload("res://Core/UI/UiStyle.gd")
const SidesRow = preload("res://addons/novelica_block/SidesRow.gd")
const TITLES := {"track": "Bar", "fill": "Filled", "fill_hover": "Hover", "knob": "Knob", "knob_hover": "Hover", "knob_disabled": "Disabled", "on_hover": "On Hover"}
const BASE_TITLES := {"on_hover": "On", "fill_hover": "Filled", "knob_hover": "Knob", "knob_disabled": "Knob"}
const PIXELS := "0,200,1,or_greater,suffix:px"
const LABELS := {"knob_zoom": "Zoom While Held", "design": "Design", "sound": "Press Sound", "min_size": "Minimum Size"}
# Which sections are open. {design/section: bool}
static var _open := {}

var design: Control
var history: EditorUndoRedoManager
# Only these parts, or all of them.
var _only := []
var _rows := []
var _shape := ""
var _since := 0.0
var _list: VBoxContainer

func setup(of: Control, parts := []) -> void:
	design = of
	_only = parts
	var title := Label.new()
	title.text = "Look: " + design.design.left(-1).capitalize() + " " + design.design.right(1)
	title.theme_type_variation = &"HeaderSmall"
	add_child(title)
	_list = VBoxContainer.new()
	add_child(_list)

# Not before: a row asks the plugins of the Inspector, which may still be busy with
# the controls above.
func _ready() -> void: _start.call_deferred()
func _start() -> void:
	if is_instance_valid(design) and is_inside_tree(): _build()

# Undoing, Theme Overrides and the 2D view change the same values.
func _process(delta: float) -> void:
	_since += delta
	if _since < 0.25 or not is_instance_valid(design): return
	_since = 0.0
	refresh()

func refresh() -> void:
	if not design.is_ready_to_edit(): return
	if _form() != _shape: _build()
	else:
		for row in _rows: row.update_property()

func _parts() -> Array:
	var all: Array = UiStyle.PARTS[design.frame()].keys().filter(func(part): return _only.is_empty() or part in _only)
	# What only places others comes last.
	return all.filter(func(part): return design.kind(part) != "Box") + all.filter(func(part): return design.kind(part) == "Box")

func _build() -> void:
	for child in _list.get_children():
		_list.remove_child(child)
		child.queue_free()
	_rows.clear()
	if not design.is_ready_to_edit(): return
	_shape = _form()
	var parts := _parts()
	for part in parts:
		var rules := _rule_rows(part)
		if design.part_node(part) == null and rules.is_empty(): continue
		if design.kind(part) == "Slider":
			var inside := _list if design.frame() == "SeekBar" else _section(_list, part.capitalize(), part, true)
			_add_slider(inside, part, rules)
			continue
		var box := _section(_list, part.capitalize(), part, part == parts[0])
		if design.part_node(part) != null: _add_part(box, part)
		_add_rules(box, part, rules, design.part_node(part) != null)

# What decides which rows there are.
func _form() -> String:
	var result := []
	for part in _parts():
		result.append(_rule_rows(part).map(func(p): return [p.name, p.hint_string]))
		if design.part_node(part) == null: continue
		for state in design.look.states(part): result.append([state, design.look.value(part, state, "same"), design.look.value(part, state, "fill_with")])
	return str(result)

func _section(into: Container, title: String, key: String, open: bool) -> VBoxContainer:
	var fold := FoldableContainer.new()
	fold.title = title
	key = design.design + "/" + key
	fold.folded = not _open.get(key, open)
	fold.folding_changed.connect(func(folded): _open[key] = not folded)
	into.add_child(fold)
	var box := VBoxContainer.new()
	fold.add_child(box)
	return box

func _add_part(box: Container, part: String) -> void:
	var kind: String = design.kind(part)
	var states: Array = design.look.states(part)
	if kind == "Bar":
		_row(box, part, "all", "size" if design.sizes(part) else "height", "Size" if design.sizes(part) else "Height", TYPE_VECTOR2 if design.sizes(part) else TYPE_FLOAT, PROPERTY_HINT_RANGE, PIXELS)
		for state in states: _add_state(_section(box, TITLES[state], part + "/" + state, true), part, state)
		return
	if design.sizes(part): _row(box, part, "all", "size", "Size", TYPE_VECTOR2, PROPERTY_HINT_RANGE, PIXELS)
	if design.look.has_text(part):
		_row(box, part, "all", "font", "Font", TYPE_OBJECT, PROPERTY_HINT_RESOURCE_TYPE, "FontFile")
		_row(box, part, "all", "font_size", "Font Size", TYPE_INT, PROPERTY_HINT_RANGE, "1,200,1,or_greater,suffix:px")
		_row(box, part, "all", "align", "Align", TYPE_INT, PROPERTY_HINT_ENUM, "Left,Center,Right")
		_row(box, part, "all", "outline", "Outline", TYPE_FLOAT, PROPERTY_HINT_RANGE, "0,20,0.25,or_greater,suffix:px")
		_row(box, part, "all", "outline_color", "Outline Color", TYPE_COLOR)
	if kind == "Field":
		_row(box, part, "all", "placeholder_color", "Placeholder Color", TYPE_COLOR)
		_row(box, part, "all", "caret_color", "Caret Color", TYPE_COLOR)
		_row(box, part, "all", "caret_width", "Caret Width", TYPE_INT, PROPERTY_HINT_RANGE, "0,20,1,or_greater,suffix:px")
		_row(box, part, "all", "selection_color", "Selection Color", TYPE_COLOR)
	_sides(box, part, "all", "padding", "Padding", ["L", "T", "R", "B"])
	_add_state(box if states.size() == 1 else _section(box, "Normal", part + "/normal", true), part, "normal")
	for state in states.slice(1): _add_other(box, part, state)

func _add_slider(box: Container, part: String, rules: Array) -> void:
	if design.sizes(part): _row(box, part, "all", "size", "Size", TYPE_VECTOR2, PROPERTY_HINT_RANGE, PIXELS)
	var bar := _section(box, "Bar", part + "/track", true)
	_add_state(bar, part, "track")
	_row(bar, part, "all", "thickness", "Thickness", TYPE_FLOAT, PROPERTY_HINT_RANGE, PIXELS)
	var filled := _section(box, "Played" if design.frame() == "SeekBar" else "Filled", part + "/fill", true)
	_add_state(filled, part, "fill")
	_add_other(filled, part, "fill_hover")
	var knob := _section(box, "Knob", part + "/knob", true)
	_add_state(knob, part, "knob")
	if design.look.states(part).any(func(state): return state.begins_with("knob") and design.look.value(part, state, "fill_with") == 1):
		_row(knob, part, "all", "knob_image_size", "Image Size", TYPE_FLOAT, PROPERTY_HINT_RANGE, PIXELS).tooltip_text = "The longer side. 0 keeps the size of the image."
	_row(knob, part, "all", "offset", "Offset", TYPE_INT, PROPERTY_HINT_RANGE, "-100,100,1,or_greater,or_less,suffix:px").tooltip_text = "How far below the line."
	_add_rules(knob, part, rules.filter(func(p): return p.name.ends_with("/knob_zoom")), false)
	for state in ["knob_hover", "knob_disabled"]: _add_other(knob, part, state)
	_add_rules(box, part, rules.filter(func(p): return not p.name.ends_with("/knob_zoom")), true)

func _add_other(box: Container, part: String, state: String) -> void:
	var same: bool = design.look.value(part, state, "same")
	var base: String = BASE_TITLES.get(state, "Normal")
	if state == "fill_hover" and design.frame() == "SeekBar": base = "Played"
	var title: String = TITLES.get(state, state.capitalize())
	var inside := _section(box, title + ("  (same as %s)" % base if same else ""), part + "/" + state, false)
	_row(inside, part, state, "same", "Same as " + base, TYPE_BOOL)
	if not same: _add_state(inside, part, state)

func _add_state(box: Container, part: String, state: String) -> void:
	var knob := state.begins_with("knob")
	if not design.look._text_item(part, state).is_empty(): _row(box, part, state, "text_color", "Text Color", TYPE_COLOR)
	_row(box, part, state, "fill_with", "Fill With", TYPE_INT, PROPERTY_HINT_ENUM, "Color,Image")
	if design.look.value(part, state, "fill_with") == 1:
		_row(box, part, state, "image", "Image", TYPE_OBJECT, PROPERTY_HINT_RESOURCE_TYPE, "Texture2D")
		if knob: return
		_row(box, part, state, "tint", "Tint", TYPE_COLOR)
		_sides(box, part, state, "slice", "Slice", ["L", "T", "R", "B"])
		return
	_row(box, part, state, "color", "Color", TYPE_COLOR)
	if knob:
		_row(box, part, state, "size", "Size", TYPE_FLOAT, PROPERTY_HINT_RANGE, "1,200,1,or_greater,suffix:px")
		_row(box, part, state, "border", "Border", TYPE_FLOAT, PROPERTY_HINT_RANGE, PIXELS)
	else: _sides(box, part, state, "border", "Border", ["L", "T", "R", "B"])
	_row(box, part, state, "border_color", "Border Color", TYPE_COLOR)
	if not knob: _sides(box, part, state, "radius", "Corners", ["↖", "↗", "↘", "↙"])

# The rules of a part, which the Design lists itself.
func _rule_rows(part: String) -> Array:
	return design.rule_list().filter(func(p): return p.name.get_slice("/", 0) == part)

func _add_rules(box: Container, part: String, rows: Array, apart: bool) -> void:
	if rows.is_empty(): return
	var inside := _section(box, "Layout", part + "/layout", false) if apart else box
	for p in rows:
		var rule: String = p.name.get_slice("/", 1)
		_add_row(inside, p.name, LABELS.get(rule, rule.capitalize()), p.type, p.hint, p.hint_string, part, func(value): design.set(p.name, value))

func _row(box: Container, part: String, section: String, field: String, label: String, type: int, hint := PROPERTY_HINT_NONE, text := "") -> EditorProperty:
	return _add_row(box, "look/%s/%s/%s" % [part, section, field], label, type, hint, text, part, func(value): design.look.change(part, section, field, value))

func _add_row(box: Container, path: String, label: String, type: int, hint: int, text: String, part: String, change: Callable) -> EditorProperty:
	var row := EditorInspector.instantiate_property_editor(design, type, path, hint, text, PROPERTY_USAGE_EDITOR)
	row.set_object_and_property(design, path)
	row.label = label
	row.selectable = false
	row.set_meta("path", path)
	row.property_changed.connect(func(_property, value, _field, _changing): commit(part, path, label, change.bind(value)))
	box.add_child(row)
	row.update_property()
	_rows.append(row)
	return row

func _sides(box: Container, part: String, section: String, field: String, label: String, names: Array) -> void:
	var row := SidesRow.new()
	var path := "look/%s/%s/%s" % [part, section, field]
	row.setup(label, names, func(): return design.look.value(part, section, field), "%s/%s" % [design.design, path])
	row.set_meta("path", path)
	row.changed.connect(func(value): commit(part, path, label, func(): design.look.change(part, section, field, value)))
	box.add_child(row)
	_rows.append(row)

func commit(part: String, path: String, label: String, change: Callable) -> void:
	var before: Dictionary = design.look.snapshot(part)
	change.call()
	history.create_action("%s of %s (%s)" % [label, design.design, path.trim_prefix("look/")], UndoRedo.MERGE_ENDS, design)
	history.add_do_method(design, "restore_look", part, design.look.snapshot(part))
	history.add_undo_method(design, "restore_look", part, before)
	history.commit_action()
	_later.call_deferred()

func _later() -> void:
	if is_instance_valid(design) and is_inside_tree(): refresh()
