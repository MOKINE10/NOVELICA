@tool
extends RefCounted
# Reads the look of a control back into the words of Style.json, and keeps the
# difference to the shared design in the file of a Book.
const UiStyle = preload("res://Core/UI/UiStyle.gd")
const Styles = preload("res://Runtime/Godot/UI/UiStyles.gd")
const GodotAssets = preload("res://Runtime/Godot/Text/GodotAssets.gd")
const Paths = preload("res://Runtime/Godot/Text/Paths.gd")
const FOLDER := "Designs"
const ALIGNS := ["start", "center", "end"]

# What Style.json has no word for, by name.
var unsaved := PackedStringArray()
var error := ""

# The folder of the Book which a design scene belongs to. Empty for the shared one.
static func book_folder(scene_path: String) -> String:
	var parent := scene_path.get_base_dir().get_base_dir()
	for folder in [Paths.ASSETS + parent.trim_prefix("res://"), parent]:
		if FileAccess.file_exists(folder.path_join("Book.json")): return folder
	return ""

static func scene_path(frame: String, folder: String) -> String:
	return ("res://" if folder.is_empty() else Paths.ui_folder(folder)).path_join(FOLDER).path_join(frame + ".tscn")

static func style_path(folder: String) -> String:
	return Styles.STANDARD if folder.is_empty() else folder.path_join(UiStyle.PATH)

static func number(value: float) -> Variant:
	return int(value) if value == floorf(value) else snappedf(value, 0.01)

static func color(value: Color) -> String:
	return "#" + value.to_html(value.a < 1.0)

static func short(values: Array) -> Variant:
	return values[0] if values.all(func(v): return v == values[0]) else values

func box(source: StyleBox, where: String) -> Dictionary:
	if source is StyleBoxTexture:
		if source.texture == null: return {"color": "#ffffff00"}
		var path := GodotAssets.stored_path(source.texture.resource_path)
		if path.contains("://") or path.is_empty():
			error = "%s: put the image into the Assets folder first. %s" % [where, source.texture.resource_path]
			return {}
		if source.region_rect != Rect2(): unsaved.append(where + " Region Rect")
		if source.axis_stretch_horizontal != 0 or source.axis_stretch_vertical != 0: unsaved.append(where + " Axis Stretch")
		if range(4).any(func(i): return source.get_expand_margin(i) > 0): unsaved.append(where + " Expand Margins")
		return {"image": path, "slice": short(range(4).map(func(i): return number(source.get_texture_margin(i)))), "tint": color(source.modulate_color)}
	if source is StyleBoxFlat:
		if source.shadow_size > 0: unsaved.append(where + " Shadow")
		if source.skew != Vector2.ZERO: unsaved.append(where + " Skew")
		if source.border_blend: unsaved.append(where + " Blend")
		if range(4).any(func(i): return source.get_expand_margin(i) > 0): unsaved.append(where + " Expand Margins")
		var fill: Color = source.bg_color if source.draw_center else Color(source.bg_color, 0.0)
		return {"color": color(fill), "border": short(range(4).map(func(i): return source.get_border_width(i))), "border_color": color(source.border_color),
			"radius": short(range(4).map(func(i): return source.get_corner_radius(i)))}
	if source != null and not source is StyleBoxEmpty: unsaved.append("%s (%s)" % [where, source.get_class()])
	return {"color": "#ffffff00", "border": 0, "radius": 0}

func padding(source: StyleBox) -> Variant:
	return short(range(4).map(func(i): return number(source.get_margin(i))))

# The look of a control which is drawn as kind. knobs: {state: values} of a slider.
func look(node: Control, kind: String, part: String, knobs := {}) -> Dictionary:
	var result := {}
	if kind not in ["Bar", "Slider", "Panel", "ScrollBar"] and not (kind == "Button" and part.ends_with("card")):
		var font: Font = node.get_theme_font("font")
		var spacing := Styles.letter_spacing(font)
		font = Styles.unspaced(font)
		var path := GodotAssets.stored_path(font.resource_path) if font != null else ""
		if path.is_empty() or path.contains("://"):
			error = "%s Font: put the font into the Assets folder first. %s" % [node.name, font.resource_path if font != null else ""]
			return {}
		result = {"font": path, "font_size": node.get_theme_font_size("font_size"), "text_align": ALIGNS[mini(2, node.horizontal_alignment if node is Label else node.alignment)]}
		result.letter_spacing = spacing
		if kind == "Label": result.line_spacing = node.get_theme_constant("line_spacing")
	var items: Dictionary = Styles.BOXES[kind]
	var first: StyleBox = node.get_theme_stylebox(items.keys()[0])
	if kind != "ScrollBar": result.padding = padding(first)
	match kind:
		"Label": result.text_color = color(node.get_theme_color("font_color"))
		"Field":
			for item in Styles.FIELD_COLORS: result[Styles.FIELD_COLORS[item]] = color(node.get_theme_color(item))
			result.caret_width = node.get_theme_constant("caret_width")
	for item in items:
		var source: StyleBox = node.get_theme_stylebox(item)
		var state: String = items[item]
		result[state] = box(source, "%s %s" % [node.name, item.capitalize()])
		# The focus is only drawn over the others.
		if state != "focus" and kind != "ScrollBar" and not same(padding(source), result.padding): unsaved.append("%s %s Content Margins (those of %s are used)" % [node.name, item.capitalize(), items.keys()[0].capitalize()])
	if result.has("font"):
		var colors: Dictionary = Styles.TEXT_COLORS.get(kind, {})
		for item in colors: result[colors[item]].text_color = color(node.get_theme_color(item))
		if kind == "Field": result.normal.text_color = color(node.get_theme_color("font_color"))
		result.outline = number(node.get_theme_constant("outline_size") / float(Styles.OUTLINE_UNIT))
		result.outline_color = color(node.get_theme_color("font_outline_color"))
	if kind == "Slider":
		for item in Styles.KNOBS:
			if node.has_theme_icon_override(item) and not node.get_theme_icon(item).has_meta("knob"): unsaved.append("%s %s (use Knob of the root)" % [node.name, item.capitalize()])
		result.knob_offset = node.get_theme_constant("grabber_offset")
		result.merge(knobs)
	for property in ["icon", "flat", "clip_text", "theme"]:
		if node.get(property): unsaved.append("%s %s" % [node.name, property.capitalize()])
	return result

# Only what differs from below. A state which changes between a color and a
# picture is written as a whole.
static func difference(below: Dictionary, now: Dictionary) -> Dictionary:
	if below.has("image") != now.has("image") and (below.has("color") or below.has("image")): return now
	var result := {}
	for key in now:
		if now[key] is Dictionary and below.get(key) is Dictionary:
			var inner := difference(below[key], now[key])
			if not inner.is_empty(): result[key] = inner
		elif not same(below.get(key), now[key]): result[key] = now[key]
	return result

static func same(a: Variant, b: Variant) -> bool:
	if (a is Array and b is String) or (a is String and b is Array): return Array(a if a is Array else b).all(func(v): return v == (a if a is String else b))
	var long := func(v): return v if v is Array else [v, v, v, v]
	if a is Array or b is Array: return JSON.stringify(long.call(a)).replace(".0", "") == JSON.stringify(long.call(b)).replace(".0", "")
	if a is String and b is String and a.is_valid_html_color() and b.is_valid_html_color(): return Color.html(a).is_equal_approx(Color.html(b))
	if a is int or a is float: return (b is int or b is float) and is_equal_approx(float(a), float(b))
	return typeof(a) == typeof(b) and a == b

# The design with everything its scene does not show.
static func combined(folder: String, name: String, design: Dictionary) -> Dictionary:
	var below: Dictionary = UiStyle.standard() if folder.is_empty() else Styles.standard().data
	var full: Dictionary = Styles.at(folder).data.designs[name].duplicate(true)
	for part in design:
		var rules: Dictionary = full.get(part, {})
		if design[part].has("look"): _drop_unused(design[part].look, rules.get("look", {}))
		for rule in design[part]:
			# What has not changed keeps its form in the file.
			rules[rule] = _kept(rules.get(rule), design[part][rule])
		# No sound is only written to silence that of the standard.
		if rules.get("sound") == "" and (folder.is_empty() or below.designs[name].get(part, {}).get("sound", "").is_empty()): rules.erase("sound")
		full[part] = rules
	return full

# design: the parts of it which its scene shows. The other rules stay.
func save(folder: String, name: String, design: Dictionary) -> bool:
	if not error.is_empty(): return false
	var path := style_path(folder)
	var text := FileAccess.get_file_as_string(path) if FileAccess.file_exists(path) else ""
	var data: Variant = JSON.parse_string(text) if not text.is_empty() else {"ui_version": UiStyle.VERSION}
	if not data is Dictionary: error = path + " is damaged. Restore it before saving."; return false
	var below: Dictionary = UiStyle.standard() if folder.is_empty() else Styles.standard().data
	var full := combined(folder, name, design)
	if not folder.is_empty(): full = difference(below.designs[name], full)
	var designs: Dictionary = data.get("designs", {})
	if full.is_empty(): designs.erase(name)
	else: designs[name] = full
	data.erase("designs")
	if not designs.is_empty(): data.designs = designs
	# The designs of the frames come first.
	if data.has("fit_node"):
		var fit: Dictionary = data.fit_node
		data.erase("fit_node")
		data.fit_node = fit
	var next := UiStyle.write(data)
	if next == text or (text.is_empty() and data.size() == 1): return true
	var reader := UiStyle.new()
	reader.read(next, below)
	if not reader.error.is_empty(): error = reader.error; return false
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null: error = "Cannot write " + path; return false
	file.store_string(next)
	file.close()
	Styles.renew_design(folder, name)
	return true

# What the file says about a design, or null.
static func entry(folder: String, name: String) -> Variant:
	var path := style_path(folder)
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(path)) if FileAccess.file_exists(path) else null
	return data.get("designs", {}).get(name) if data is Dictionary else null

func put_entry(folder: String, name: String, value: Variant) -> void:
	if JSON.stringify(entry(folder, name)) == JSON.stringify(value): return
	var path := style_path(folder)
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not data is Dictionary: push_error(path + " is damaged. Restore it before saving."); return
	var designs: Dictionary = data.get_or_add("designs", {})
	if value == null: designs.erase(name)
	else: designs[name] = value
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null: push_error("Cannot write " + path); return
	file.store_string(UiStyle.write(data))
	file.close()
	Styles.renew_design(folder, name)

# Settings which came later are only written when they say something.
static func _drop_unused(look_now: Dictionary, before: Dictionary) -> void:
	if look_now.get("outline") == 0 and not before.has("outline"):
		look_now.erase("outline")
		if not before.has("outline_color"): look_now.erase("outline_color")
	if look_now.get("letter_spacing") == 0 and not before.has("letter_spacing"): look_now.erase("letter_spacing")
	if look_now.get("line_spacing") == Styles.LINE_SPACING and not before.has("line_spacing"): look_now.erase("line_spacing")
	if look_now.get("vertical_align") == "auto" and not before.has("vertical_align"): look_now.erase("vertical_align")
	if look_now.get("knob_offset") == 0 and not before.has("knob_offset"): look_now.erase("knob_offset")
	if look_now.get("knob_image_size") == 0 and not before.has("knob_image_size"): look_now.erase("knob_image_size")

static func _kept(before: Variant, now: Variant) -> Variant:
	if before is Dictionary and now is Dictionary:
		var result := {}
		for key in before:
			if now.has(key): result[key] = _kept(before[key], now[key])
		for key in now:
			if not result.has(key): result[key] = now[key]
		return result
	return before if same(before, now) else now
