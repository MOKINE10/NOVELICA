@tool
extends RefCounted
# The look of the parts of a Design, by the names the Inspector shows. The nodes
# and the rules of the Design keep the values, so Theme Overrides say the same.
const Data = preload("res://addons/novelica_block/DesignData.gd")
const Styles = preload("res://Runtime/Godot/UI/UiStyles.gd")
const UiStyle = preload("res://Core/UI/UiStyle.gd")
# What a state looks like which says nothing. The others are like "normal".
const BASES := {"normal": "", "track": "", "fill": "", "knob": "", "on_hover": "on", "fill_hover": "fill", "knob_hover": "knob", "knob_disabled": "knob", "handle": "", "handle_hover": "handle", "handle_pressed": "handle_hover"}
const SIDES := ["left", "top", "right", "bottom"]
const CORNERS := ["top_left", "top_right", "bottom_right", "bottom_left"]

var design: Control
# {part/state: true} of the states which are open for values of their own, even
# while they still have those of their base.
var _apart := {}
# {part/state: true} while an image is wanted and none has been chosen.
var _waiting := {}
# {part/state: {true: with an image, false: with a color}}, for switching back.
var _spare := {}

func _init(of: Control) -> void: design = of

func clear() -> void:
	_apart.clear()
	_waiting.clear()
	_spare.clear()

static func base_of(state: String) -> String: return BASES.get(state, "normal")

func node(part: String) -> Control: return design.part_node(part)
func states(part: String) -> Array: return UiStyle.STATES.get(design.kind(part), [])
func has_text(part: String) -> bool: return design.kind(part) in Styles.WRITTEN and not part.ends_with("card")

func _is_knob(state: String) -> bool: return state.begins_with("knob")
func _item(part: String, state: String) -> StringName: return Styles.BOXES[design.kind(part)].find_key(state)
func _box(part: String, state: String) -> StyleBox: return node(part).get_theme_stylebox(_item(part, state))

# The item of the Theme with the color of the text, or empty.
func _text_item(part: String, state: String) -> String:
	if not has_text(part): return ""
	var colors: Dictionary = Styles.TEXT_COLORS.get(design.kind(part), {"font_color": "normal"})
	var item: Variant = colors.find_key(state)
	return item if item != null else ""

# One state in the words of Style.json.
func describe(part: String, state: String) -> Dictionary:
	if _is_knob(state):
		var knob: Dictionary = design.knobs.get(state, {})
		# The color and the size do not count under an image.
		return {"image": knob.image} if knob.has("image") else knob
	var result := Data.new().box(_box(part, state), "")
	var item := _text_item(part, state)
	if not item.is_empty(): result.text_color = Data.color(node(part).get_theme_color(item))
	return result

static func alike(a: Dictionary, b: Dictionary) -> bool:
	return Data.difference(a, b).is_empty() and Data.difference(b, a).is_empty()

func linked(part: String, state: String) -> bool:
	var base := base_of(state)
	return not base.is_empty() and not _apart.has(part + "/" + state) and alike(describe(part, base), describe(part, state))

func _copy_state(part: String, from: String, to: String) -> void:
	if _is_knob(to):
		design.knobs[to] = design.knobs[from].duplicate()
		return
	node(part).add_theme_stylebox_override(_item(part, to), _box(part, from).duplicate())
	var item := _text_item(part, to)
	if not item.is_empty(): node(part).add_theme_color_override(item, node(part).get_theme_color(_text_item(part, from)))

# --- Single values. section: a state, or "all" for the whole part.

func value(part: String, section: String, field: String) -> Variant:
	var control := node(part)
	if section == "all":
		match field:
			"font": return Styles.unspaced(control.get_theme_font("font"))
			"letter_spacing": return Styles.letter_spacing(control.get_theme_font("font"))
			"line_spacing": return control.get_theme_constant("line_spacing")
			"font_size": return control.get_theme_font_size("font_size")
			"align": return mini(2, control.horizontal_alignment if control is Label else control.alignment)
			"vertical_align": return Styles.ALIGNS.find(design.verticals.get(part, "auto")) + 1
			"outline": return control.get_theme_constant("outline_size") / float(Styles.OUTLINE_UNIT)
			"outline_color": return control.get_theme_color("font_outline_color")
			"caret_width": return control.get_theme_constant("caret_width")
			"placeholder_color", "caret_color", "selection_color": return control.get_theme_color(Styles.FIELD_COLORS.find_key(field))
			"padding": return _margins(_box(part, states(part)[0]))
			"thickness":
				var margins := _margins(_box(part, "track"))
				return margins[1] + margins[3]
			"offset": return control.get_theme_constant("grabber_offset")
			"size": return design.size_of(part)
			"height": return design.size_of(part).y
			"width": return design.size_of(part).x
			"knob_image_size": return design.knob_image_size
		return null
	var key := part + "/" + section
	if field == "same": return linked(part, section)
	if field == "text_color": return control.get_theme_color(_text_item(part, section))
	if _is_knob(section):
		var knob: Dictionary = design.knobs[section]
		match field:
			"fill_with": return 1 if knob.has("image") or _waiting.has(key) else 0
			"image": return Styles.asset(knob.get("image", "")) as Texture2D
			"color": return Color.html(knob.get("color", "#ffffff"))
			"border_color": return Color.html(knob.get("border_color", knob.get("color", "#ffffff")))
		return float(knob.get(field, 44 if field == "size" else 0))
	var box := _box(part, section)
	var flat := box as StyleBoxFlat
	var picture := box as StyleBoxTexture
	match field:
		"fill_with": return 1 if picture != null or _waiting.has(key) else 0
		"image": return picture.texture if picture != null else null
		"tint": return picture.modulate_color if picture != null else Color.WHITE
		"slice": return range(4).map(func(i): return picture.get_texture_margin(i) if picture != null else 0.0)
		"color": return (flat.bg_color if flat.draw_center else Color(flat.bg_color, 0.0)) if flat != null else Color(1, 1, 1, 0)
		"border_color": return flat.border_color if flat != null else Color(1, 1, 1, 0)
		"border": return range(4).map(func(i): return float(flat.get_border_width(i)) if flat != null else 0.0)
		"radius": return range(4).map(func(i): return float(flat.get_corner_radius(i)) if flat != null else 0.0)
	return null

static func _margins(box: StyleBox) -> Array: return range(4).map(func(i): return maxf(0.0, box.get_margin(i)))

func change(part: String, section: String, field: String, to: Variant) -> void:
	if section == "all":
		_change_all(part, field, to)
		return
	if field == "same":
		if to:
			_copy_state(part, base_of(section), section)
			_apart.erase(part + "/" + section)
		else: _apart[part + "/" + section] = true
	else:
		# Those which are like this one stay like it.
		var following := states(part).filter(func(state): return base_of(state) == section and linked(part, state))
		_change_state(part, section, field, to)
		for state in following:
			_copy_state(part, section, state)
			for next in states(part):
				if base_of(next) == state and linked(part, next): _copy_state(part, state, next)

func _change_state(part: String, state: String, field: String, to: Variant) -> void:
	var key := part + "/" + state
	if field == "text_color":
		node(part).add_theme_color_override(_text_item(part, state), to)
		return
	if field == "fill_with":
		_fill_with(part, state, to == 1)
		return
	if field == "image":
		if to == null: return
		_waiting.erase(key)
	if _is_knob(state):
		var knob: Dictionary = design.knobs[state].duplicate()
		if field == "image": knob.image = Data.GodotAssets.stored_path(to.resource_path)
		else: knob[field] = Data.color(to) if to is Color else Data.number(to)
		design.knobs[state] = knob
		return
	var before := _box(part, state)
	var box: StyleBox
	if field in ["image", "tint", "slice"]:
		box = before.duplicate() if before is StyleBoxTexture else _with_margins(StyleBoxTexture.new(), before)
		match field:
			"image": box.texture = to
			"tint": box.modulate_color = to
			"slice": for i in 4: box.set_texture_margin(i, to[i])
	else:
		box = before.duplicate() if before is StyleBoxFlat else _flat(before)
		match field:
			"color":
				box.bg_color = to
				box.draw_center = true
			"border_color": box.border_color = to
			"border": for i in 4: box.set_border_width(i, int(to[i]))
			"radius": for i in 4: box.set_corner_radius(i, int(to[i]))
	node(part).add_theme_stylebox_override(_item(part, state), box)

static func _with_margins(box: StyleBox, before: StyleBox) -> StyleBox:
	var margins := _margins(before)
	for i in 4: box.set_content_margin(i, margins[i])
	return box

static func _flat(before: StyleBox) -> StyleBox:
	var box := StyleBoxFlat.new()
	box.bg_color = Color(1, 1, 1, 0)
	box.border_color = Color(1, 1, 1, 0)
	return _with_margins(box, before)

func _fill_with(part: String, state: String, image: bool) -> void:
	var key := part + "/" + state
	_waiting.erase(key)
	var kept: Dictionary = _spare.get_or_add(key, {})
	if _is_knob(state):
		var knob: Dictionary = design.knobs[state]
		if knob.has("image") == image: return
		kept[not image] = knob.duplicate()
		if kept.has(image): design.knobs[state] = kept[image].duplicate()
		elif image: _waiting[key] = true
		else:
			knob = knob.duplicate()
			knob.erase("image")
			# A knob without a size of its own would be larger than most bars.
			if not knob.has("size"): knob.size = 20
			design.knobs[state] = knob
		return
	var before := _box(part, state)
	if (before is StyleBoxTexture) == image: return
	kept[not image] = before.duplicate()
	if kept.has(image): node(part).add_theme_stylebox_override(_item(part, state), _with_margins(kept[image].duplicate(), before))
	elif image: _waiting[key] = true
	else:
		var box := _flat(before)
		box.bg_color = Color.WHITE
		node(part).add_theme_stylebox_override(_item(part, state), box)

func _change_all(part: String, field: String, to: Variant) -> void:
	var control := node(part)
	match field:
		"font": if to != null: control.add_theme_font_override("font", Styles.spaced(to, Styles.letter_spacing(control.get_theme_font("font"))))
		"letter_spacing": control.add_theme_font_override("font", Styles.spaced(Styles.unspaced(control.get_theme_font("font")), int(to)))
		"line_spacing": control.add_theme_constant_override("line_spacing", int(to))
		"font_size": control.add_theme_font_size_override("font_size", int(to))
		"align":
			if control is Label: control.horizontal_alignment = to
			else: control.alignment = to
		"vertical_align":
			var next: Dictionary = design.verticals.duplicate()
			next.erase(part)
			if to > 0: next[part] = Styles.ALIGNS[to - 1]
			design.verticals = next
		"outline": control.add_theme_constant_override("outline_size", roundi(to * Styles.OUTLINE_UNIT))
		"outline_color": control.add_theme_color_override("font_outline_color", to)
		"caret_width": control.add_theme_constant_override("caret_width", int(to))
		"placeholder_color", "caret_color", "selection_color": control.add_theme_color_override(Styles.FIELD_COLORS.find_key(field), to)
		"padding": _set_margins(part, to)
		"thickness":
			var margins := _margins(_box(part, "track"))
			_set_margins(part, [margins[0], to * 0.5, margins[2], to * 0.5])
		"offset": control.add_theme_constant_override("grabber_offset", int(to))
		"size": design.set_size_of(part, to)
		"height": design.set_size_of(part, Vector2(design.size_of(part).x, to))
		"width": design.set_size_of(part, Vector2(to, design.size_of(part).y))
		"knob_image_size": design.knob_image_size = to

# All states keep the same distance to what is inside.
func _set_margins(part: String, margins: Array) -> void:
	for item in Styles.BOXES[design.kind(part)]:
		var box: StyleBox = node(part).get_theme_stylebox(item).duplicate()
		for i in 4: box.set_content_margin(i, margins[i])
		node(part).add_theme_stylebox_override(item, box)

# --- For undoing: everything a part has.

func snapshot(part: String) -> Dictionary:
	var result := {"rules": design.rules.get(part, {}).duplicate(true), "has_rules": design.rules.has(part), "values": {}, "apart": _of(_apart, part), "waiting": _of(_waiting, part)}
	var control := node(part)
	if control == null: return result
	for item in design._items(part):
		var kept: Variant = control.get(item)
		result.values[item] = kept.duplicate() if kept is StyleBox else kept
	if control is Label: result.values.horizontal_alignment = control.horizontal_alignment
	elif control is Button or control is LineEdit: result.values.alignment = control.alignment
	result.size = control.size
	result.vertical = design.verticals.get(part)
	if design.kind(part) == "Slider": result.merge({"knobs": design.knobs.duplicate(true), "knob_image_size": design.knob_image_size})
	return result

func restore(part: String, from: Dictionary) -> void:
	if from.has_rules: design.rules[part] = from.rules.duplicate(true)
	_put(_apart, part, from.apart)
	_put(_waiting, part, from.waiting)
	var control := node(part)
	if control == null: return
	for item in from.values: control.set(item, from.values[item].duplicate() if from.values[item] is StyleBox else from.values[item])
	control.size = from.size
	var stand: Dictionary = design.verticals.duplicate()
	stand.erase(part)
	if from.vertical != null: stand[part] = from.vertical
	design.verticals = stand
	if from.has("knobs"):
		design.knobs = from.knobs.duplicate(true)
		design.knob_image_size = from.knob_image_size

static func _of(marks: Dictionary, part: String) -> Array: return marks.keys().filter(func(key): return key.begins_with(part + "/"))
static func _put(marks: Dictionary, part: String, keys: Array) -> void:
	for key in _of(marks, part): marks.erase(key)
	for key in keys: marks[key] = true
