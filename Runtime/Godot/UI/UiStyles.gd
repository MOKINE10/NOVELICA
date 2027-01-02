@tool
extends RefCounted
# Style.json as Godot uses it: a Theme with one type for every part of a design.
# The standard style is in Assets/UI, a Book can add its own beside its scripts.
const UiStyle = preload("res://Core/UI/UiStyle.gd")
const GodotAssets = preload("res://Runtime/Godot/Text/GodotAssets.gd")
const STANDARD := "res://Assets/UI/Style.json"
# Without the standard file the UI looks like this.
const BUILT_IN_THEME = preload("res://Runtime/Godot/UI/Kit/InputTheme.tres")
# The types which Themes of existing works use for the parts. Such a Theme
# stands above Style.json.
const FORMER := {"Button.button": &"InputButton", "Button.bar": &"InputBar", "Button.timer": &"InputTimer", "Toggle.option": &"InputToggle", "Toggle.timer": &"InputTimer",
	"Slider.value": &"InputLabel", "Slider.slider": &"InputSlider", "Slider.timer": &"InputTimer", "TextInput.field": &"InputField", "TextInput.timer": &"InputTimer",
	"Gauge.name": &"InputLabel", "Gauge.bar": &"InputBar", "Gauge.value": &"InputLabel", "Choice.option": &"InputButton", "Choice.timer": &"InputTimer",
	"SeekBar.bar": &"SeekBar", "SeekBar.preview": &"SeekPreview", "SeekBar.frame": &"SeekPicture", "SeekBar.number": &"SeekPreviewLabel", "SeekBar.chapter": &"SeekPreviewLabel", "SeekBar.center_number": &"SeekCenterNumber",
	"BookList.card": &"BookmarkCard", "BookList.name": &"BookTitle", "BookList.text": &"BookmarkLabel", "BookmarkList.guide": &"InputLabel",
	"BookmarkList.card": &"BookmarkCard", "BookmarkList.delete_card": &"BookmarkDeleteCard", "BookmarkList.name": &"BookmarkLabel", "BookmarkList.chapter": &"BookmarkLabel",
	"BookmarkList.time": &"BookmarkLabel", "BookmarkList.text": &"BookmarkLabel", "Dialog.window": &"GameDialog", "Dialog.text": &"InputLabel",
	"Slides.page": &"SlidePage", "Slides.text": &"SlideText",
	"Page.text": &"PageText", "Gallery.card": &"GalleryCard", "Gallery.label": &"GalleryLabel", "Encyclopedia.index": &"EncyclopediaIndex", "Encyclopedia.category": &"EncyclopediaCategory",
	"Encyclopedia.entry": &"EncyclopediaEntry", "Encyclopedia.page": &"EncyclopediaPage", "Encyclopedia.title": &"EncyclopediaTitle", "Encyclopedia.text": &"PageText",
	"Dropdown.button": &"DropdownButton", "Dropdown.list": &"DropdownList", "Dropdown.item": &"DropdownItem", "Dropdown.timer": &"InputTimer", "Panel.panel": &"UiPanel", "Panel.timer": &"InputTimer",
	"Form.form": &"FormPage", "Form.title": &"FormTitle", "Form.text": &"FormText", "Form.label": &"FormLabel", "Form.value": &"FormLabel", "Form.missing": &"FormMissing", "Form.progress": &"FormLabel", "Form.timer": &"InputTimer",
	"Scene.chapter": &"FormLabel", "Scene.view": &"FormPage", "Scene.text": &"FormText", "Scene.value": &"FormLabel", "Scene.timer": &"InputTimer",
	"FreeMap.card": &"MapSpot", "FreeMap.label": &"MapSpotLabel", "FreeMap.timer": &"InputTimer", "Toast.toast": &"Toast", "Toast.text": &"ToastText",
	"Log.entry": &"LogEntry", "Log.speaker": &"LogSpeaker", "Log.text": &"LogText", "Log.scroll_bar": &"LogScrollBar"}
const CLASSES := {"Button": &"Button", "Toggle": &"Button", "Label": &"Label", "Bar": &"ProgressBar", "Panel": &"PanelContainer", "Field": &"LineEdit", "Slider": &"HSlider", "ScrollBar": &"VScrollBar"}
# What tells whether a Theme draws such a control at all.
const PROBES := {"Button": "normal", "Toggle": "normal", "Field": "normal", "Slider": "slider", "Bar": "background", "Panel": "panel", "ScrollBar": "scroll"}
# The items of a Theme and the states of a look they show.
const BOXES := {"Button": {"normal": "normal", "hover": "hover", "pressed": "pressed", "focus": "focus", "disabled": "disabled"},
	"Toggle": {"normal": "normal", "hover": "hover", "pressed": "on", "hover_pressed": "on_hover", "focus": "focus", "disabled": "disabled"},
	"Label": {"normal": "normal"}, "Panel": {"panel": "normal"}, "Field": {"normal": "normal", "focus": "focus"}, "Bar": {"background": "track", "fill": "fill"},
	"ScrollBar": {"scroll": "track", "grabber": "handle", "grabber_highlight": "handle_hover", "grabber_pressed": "handle_pressed"},
	"Slider": {"slider": "track", "grabber_area": "fill", "grabber_area_highlight": "fill_hover"}}
const TEXT_COLORS := {"Button": {"font_color": "normal", "font_hover_color": "hover", "font_pressed_color": "pressed", "font_focus_color": "focus", "font_disabled_color": "disabled"},
	"Toggle": {"font_color": "normal", "font_hover_color": "hover", "font_pressed_color": "on", "font_hover_pressed_color": "on_hover", "font_focus_color": "focus", "font_disabled_color": "disabled"}}
const FIELD_COLORS := {"font_placeholder_color": "placeholder_color", "caret_color": "caret_color", "selection_color": "selection_color"}
const KNOBS := {"grabber": "knob", "grabber_highlight": "knob_hover", "grabber_disabled": "knob_disabled"}

# Parts with a text, which can have an outline. Godot counts it in quarters of a
# visible pixel.
const WRITTEN := ["Button", "Toggle", "Label", "Field"]
const OUTLINE_UNIT := 4
# Between the lines of a Label which does not say it, as in Godot.
const LINE_SPACING := 3
# The handle of a long list does not become shorter than twice this.
const HANDLE_END := 4

# What has been read. The SceneTree keeps it, so that it goes when the game ends.
class Store extends RefCounted:
	# A file has changed. The parts on screen build themselves again.
	signal changed
	var cache := {}
	# {folder of a Book: the file used for it}
	var folders := {}
	# {design: true} of those which a change is about, or empty for all of them.
	var changing := {}

var data := {}
var theme: Theme

static func store() -> Store:
	var tree := Engine.get_main_loop()
	if not tree.has_meta(&"novelica_styles"): tree.set_meta(&"novelica_styles", Store.new())
	return tree.get_meta(&"novelica_styles")

static func standard(factor := 1.0) -> RefCounted: return at("", factor)

# Style.json is written for a game whose shorter side has 1080 units. One which
# is drawn for another size gets everything larger or smaller.
const SHORTER := 1080.0
static func factor_of(size: Vector2) -> float: return minf(size.x, size.y) / SHORTER

# folder: of a Book, or empty for the screens of the whole game.
static func at(folder: String, factor := 1.0) -> RefCounted:
	if not is_equal_approx(factor, 1.0): return _at_size(folder, factor)
	var path := _file(folder)
	var known := store()
	known.folders[folder] = path
	if not known.cache.has(path):
		known.cache[path] = new()
		known.cache[path]._load(path)
	return known.cache[path]

static func _at_size(folder: String, factor: float) -> RefCounted:
	var usual := at(folder)
	var key := "%s@%.4f" % [_file(folder), factor]
	var known := store()
	if not known.cache.has(key):
		var result := new()
		result.data = UiStyle.scaled(usual.data, factor)
		result._factor = factor
		result.theme = usual.theme
		result._built = usual._built
		if usual._built: result.theme = result._build(_file(folder))
		known.cache[key] = result
	return known.cache[key]

static func _file(folder: String) -> String:
	var path := folder.path_join(UiStyle.PATH)
	return path if not folder.is_empty() and (FileAccess.file_exists(path)) else STANDARD

# The style of the Book around a node, or the standard one.
static func of(node: Node) -> RefCounted:
	while node != null and not "text_data_directory" in node and not "screen_size" in node: node = node.get_parent()
	return at(node.text_data_directory if node != null and "text_data_directory" in node else "", factor_of(node.screen_size) if node != null and "screen_size" in node else 1.0)

# Reads the files again if one has changed. For the editor.
static func refresh() -> void:
	var known := store()
	var same := func(folder):
		var entry: RefCounted = known.cache.get(_file(folder))
		return entry != null and entry._time == FileAccess.get_modified_time(known.folders[folder]) and entry._below == FileAccess.get_modified_time(STANDARD)
	if not known.folders.keys().all(same): renew()

# One design has been written. The others stay as they are.
static func renew_design(folder: String, name: String) -> void:
	store().cache.clear()
	store().folders.clear()
	_tell_about(folder, name)

static func _tell_about(folder: String, name: String) -> void:
	var known := store()
	known.changing = _using(name, at(folder).data.designs)
	known.changed.emit()
	known.changing = {}

# The design and those with a part which it draws.
static func _using(name: String, designs: Dictionary) -> Dictionary:
	var result := {name: true}
	if name.begins_with("Form"): result["Scene" + name.trim_prefix("Form")] = true
	for i in 2:
		for other in designs:
			var kinds: Dictionary = UiStyle.PARTS[UiStyle.frame_of(other)]
			for part in kinds:
				var rules: Dictionary = designs[other].get(part, {})
				if UiStyle.BORROWED.has(kinds[part]) and result.has("%s%d" % [UiStyle.BORROWED[kinds[part]][0], rules.get("design", 1)]) or result.has("Button%d" % rules.get("paused_design", 0)): result[other] = true
	return result

# Whether the change which is being told is about this design.
static func concerns(name: String) -> bool: return store().changing.is_empty() or store().changing.has(name)

static func renew() -> void:
	var known := store()
	known.cache.clear()
	known.folders.clear()
	known.changed.emit()

var _time := 0
var _below := 0
# Whether the Theme comes from Style.json and not from BUILT_IN_THEME.
var _built := false

func _load(path: String) -> void:
	_time = FileAccess.get_modified_time(path)
	_below = FileAccess.get_modified_time(STANDARD)
	data = UiStyle.standard() if path == STANDARD else standard().data
	theme = BUILT_IN_THEME if path == STANDARD else standard().theme
	_built = path != STANDARD and standard()._built
	if path == STANDARD: _lend(data)
	if not FileAccess.file_exists(path): return
	var reader := UiStyle.new()
	var read: Dictionary = reader.read(FileAccess.get_file_as_string(path), data)
	if not reader.error.is_empty():
		push_error("%s: %s" % [path, reader.error])
		return
	data = read
	_lend(data)
	theme = _build(path)
	_built = true

# The same with the values which one element has of its own. Such a style draws
# the parts of its design and leaves all others to this one.
#   changes: as a design in Style.json, only with what differs.
var _factor := 1.0
var _own_name := ""
var _below_own: RefCounted
# {design and changes: a weak reference}, as those which come of it hold this one.
var _own := {}
func with(name: String, changes: Dictionary) -> RefCounted:
	if name.is_empty() or changes.is_empty() and not UiStyle.is_none(name): return self
	var key := name + JSON.stringify(changes)
	var known: RefCounted = _own[key].get_ref() if _own.has(key) else null
	if known != null: return known
	if _own.size() > 200: _own = _own.keys().filter(func(item): return _own[item].get_ref() != null).reduce(func(kept, item): kept[item] = _own[item]; return kept, {})
	var result := new()
	result.data = data.duplicate()
	result.data.designs = data.designs.duplicate()
	result.data.designs[name] = UiStyle.merged(data.designs[name], UiStyle.scaled(changes, _factor))
	result._factor = _factor
	result._below_own = self
	result._own_name = name
	result._built = true
	result.theme = Theme.new()
	result._build_design(result.theme, name, "The changes of an element")
	_own[key] = weakref(result)
	return result

# Whether the Themes around a control draw this part, and not this style.
func leaves(around: Control, drawn: Array) -> bool: return drawn[0] != _own_name and is_themed(around, drawn)

# A style made before a frame was added has no look for its parts.
const LENT := {"Scene": ["Form", {"chapter": "label", "text": "text", "value": "value", "view": "form", "timer": "timer"}],
	"Log": ["Toast", {"entry": "toast", "speaker": "text", "text": "text"}]}
static func _lend(style: Dictionary) -> void:
	for frame in UiStyle.CAN_BE_NONE: style.designs["%s%d" % [frame, UiStyle.NONE]] = UiStyle.none(style.designs)
	for frame in LENT:
		for i in UiStyle.DESIGNS[frame]:
			for part in LENT[frame][1]:
				var rules: Dictionary = style.designs["%s%d" % [frame, i + 1]][part]
				var source: Dictionary = style.designs["%s%d" % [LENT[frame][0], i + 1]][LENT[frame][1][part]]
				if rules.has("look") or not source.has("look"): continue
				rules.look = source.look.duplicate(true)
				if frame == "Log" and part != "entry": rules.look.text_align = "start"

# The rules of all parts of a design. "drawn" names the design and the part
# which draws a part: a button inside another frame is one of Button1 to 4.
func design(name: String) -> Dictionary:
	var result: Dictionary = data.designs[name].duplicate(true)
	var kinds: Dictionary = UiStyle.PARTS[UiStyle.frame_of(name)]
	for part in kinds:
		if not result.has(part): result[part] = {}
		var rules: Dictionary = result[part]
		rules.erase("look")
		if UiStyle.BORROWED.has(kinds[part]):
			var source: Array = UiStyle.BORROWED[kinds[part]]
			var other := "%s%d" % [source[0], rules.get("design", 1)]
			rules.drawn = [other, source[1]]
			for rule in UiStyle.LENT:
				if data.designs[other][source[1]].has(rule): rules[rule] = data.designs[other][source[1]][rule]
			if rules.get("sound", "").is_empty(): rules.sound = data.designs[other][source[1]].get("sound", "")
			if rules.get("size", [0, 0]) in [[0, 0], [0.0, 0.0]]: rules.size = data.designs[other][source[1]].size
		elif UiStyle.STATES.has(kinds[part]): rules.drawn = [name, part]
	return result

func look(name: String, part: String) -> Dictionary: return data.designs[name].get(part, {}).get("look", {})

static func kind_of(drawn: Array) -> String: return UiStyle.PARTS[UiStyle.frame_of(drawn[0])][drawn[1]]
static func type_of(drawn: Array) -> StringName: return StringName("Look" + drawn[0] + drawn[1].to_pascal_case())
static func former_type(drawn: Array) -> StringName: return FORMER["%s.%s" % [UiStyle.frame_of(drawn[0]), drawn[1]]]

# Whether the Themes around a control already draw this part.
static func is_themed(around: Control, drawn: Array) -> bool:
	var kind := kind_of(drawn)
	if kind == "Label": return around.has_theme_color("font_color", former_type(drawn))
	return around.has_theme_stylebox(PROBES[kind], former_type(drawn))

# Without Style.json, only what an element says itself comes from a style.
func draws(drawn: Array) -> bool: return _built if _below_own == null or drawn[0] == _own_name else _below_own.draws(drawn)

# Draws a control as a part of a design. around: whose Themes count.
func dress(control: Control, drawn: Array, around: Control) -> void:
	var themed := leaves(around, drawn)
	control.theme_type_variation = former_type(drawn) if themed or not draws(drawn) else type_of(drawn)
	var next: Theme = null if themed else only(control.theme_type_variation)
	if control.theme != next: control.theme = next
	if themed: return
	var written := look(drawn[0], drawn[1])
	if control is Label:
		if not control.has_meta(USUAL): control.set_meta(USUAL, control.vertical_alignment)
		control.vertical_alignment = vertical(written, control.get_meta(USUAL))
	var align: Variant = written.get("text_align")
	if align == null: return
	if control is Label: control.horizontal_alignment = ALIGNS.find(align)
	elif control is Button or control is LineEdit: control.alignment = ALIGNS.find(align)

const ALIGNS := ["start", "center", "end"]
# How a text stands before any style.
const USUAL := &"usual_vertical"
# Where a text stands in a room which is higher. usual: when the style leaves it open.
static func vertical(written: Dictionary, usual: VerticalAlignment) -> VerticalAlignment:
	var at := ALIGNS.find(written.get("vertical_align", "auto"))
	return usual if at < 0 else at as VerticalAlignment

# The Theme with the look of one part. A control does not get the Theme of all designs:
# while it is in the Inspector, Godot searches all of its Theme for every node of a scene
# which is opened or shown again.
var _single := {}
func only(type: StringName) -> Theme:
	if _below_own != null and theme.get_type_variation_base(type).is_empty(): return _below_own.only(type)
	if not _built: return theme
	if not _single.has(type):
		var result := Theme.new()
		result.set_type_variation(type, theme.get_type_variation_base(type))
		for kind in Theme.DATA_TYPE_MAX:
			for item in theme.get_theme_item_list(kind, type): result.set_theme_item(kind, item, type, theme.get_theme_item(kind, item, type))
		_single[type] = result
	return _single[type]

func _build(path: String) -> Theme:
	var result := Theme.new()
	for name in data.designs: _build_design(result, name, path)
	return result

func _build_design(result: Theme, name: String, path: String) -> void:
	for part in data.designs[name]:
		var look: Dictionary = data.designs[name][part].get("look", {})
		if look.is_empty(): continue
		var kind := kind_of([name, part])
		var type := type_of([name, part])
		result.set_type_variation(type, CLASSES[kind])
		if look.has("font"):
			var font_path := GodotAssets.runtime_path(look.font)
			if ResourceLoader.exists(font_path): result.set_font("font", type, spaced(load(font_path), int(look.get("letter_spacing", 0))))
			else: push_error("%s: Missing font for %s: %s" % [path, name, font_path])
		if look.has("font_size"): result.set_font_size("font_size", type, int(look.font_size))
		if kind in WRITTEN and look.has("outline"):
			result.set_constant("outline_size", type, roundi(look.outline * OUTLINE_UNIT))
			result.set_color("font_outline_color", type, _color(look, "outline_color", Color.BLACK))
		if kind == "Label" and look.has("line_spacing"): result.set_constant("line_spacing", type, int(look.line_spacing))
		for item in BOXES[kind]: result.set_stylebox(item, type, _box(_state(look, BOXES[kind][item]), look))
		for item in TEXT_COLORS.get(kind, {}): result.set_color(item, type, _color(_state(look, TEXT_COLORS[kind][item]), "text_color", _color(look, "text_color", Color.WHITE)))
		match kind:
			"Button":
				result.set_stylebox("hover_pressed", type, result.get_stylebox("pressed", type))
				result.set_color("font_hover_pressed_color", type, result.get_color("font_pressed_color", type))
			"ScrollBar":
				for item in BOXES.ScrollBar:
					if item == "scroll": continue
					for side in [SIDE_TOP, SIDE_BOTTOM]: result.get_stylebox(item, type).set_content_margin(side, HANDLE_END)
			"Label": result.set_color("font_color", type, _color(look, "text_color", Color.WHITE))
			"Field":
				result.set_color("font_color", type, _color(_state(look, "normal"), "text_color", Color.WHITE))
				for item in FIELD_COLORS: result.set_color(item, type, _color(look, FIELD_COLORS[item], Color(1, 1, 1, 0.5)))
				result.set_constant("caret_width", type, int(look.get("caret_width", 1)))
			"Slider":
				result.set_constant("grabber_offset", type, int(look.get("knob_offset", 0)))
				for item in KNOBS: result.set_icon(item, type, knob(_state(look, KNOBS[item]), look.get("knob_image_size", 0)))

# A font with more room between its letters, and the way back.
static func spaced(font: Font, pixels: int) -> Font:
	if pixels == 0 or font == null: return font
	var result := FontVariation.new()
	result.base_font = font
	result.spacing_glyph = pixels
	return result

static func unspaced(font: Font) -> Font: return font.base_font if letter_spacing(font) != 0 else font
# Only of those made here. A FontVariation of the author is a file.
static func letter_spacing(font: Font) -> int:
	return font.spacing_glyph if font is FontVariation and font.resource_path.is_empty() and font.base_font != null else 0

# What a state does not say is as in the state it belongs to.
static func _state(look: Dictionary, name: String) -> Dictionary:
	var first: String = {"track": "track", "fill": "fill", "fill_hover": "fill", "knob": "knob", "knob_hover": "knob", "knob_disabled": "knob", "handle": "handle", "handle_hover": "handle"}.get(name, "normal")
	if name == "on_hover": return UiStyle.merged(_state(look, "on"), look.get(name, {}))
	if name == "handle_pressed": return UiStyle.merged(_state(look, "handle_hover"), look.get(name, {}))
	return UiStyle.merged(look.get(first, {}), look.get(name, {}))

static func _color(entry: Dictionary, key: String, otherwise: Color) -> Color:
	return Color.html(entry[key]) if entry.has(key) else otherwise

static func _sides(value: Variant) -> Array:
	return value if value is Array else [value, value, value, value]

# A file in Assets, or null when there is none.
static func asset(place: String) -> Resource:
	var path := GodotAssets.runtime_path(place) if not place.is_empty() else ""
	return load(path) if not path.is_empty() and ResourceLoader.exists(path) else null

static func _picture(entry: Dictionary) -> Texture2D:
	if not entry.has("image"): return null
	var path := GodotAssets.runtime_path(entry.image)
	var texture: Texture2D = load(path) as Texture2D if ResourceLoader.exists(path) else null
	if texture == null: push_error("Style.json: Missing image: " + path)
	return texture

static func _box(entry: Dictionary, look: Dictionary) -> StyleBox:
	var texture := _picture(entry)
	var box: StyleBox
	if texture != null:
		box = StyleBoxTexture.new()
		box.texture = texture
		box.modulate_color = _color(entry, "tint", Color.WHITE)
		var slice := _sides(entry.get("slice", 0))
		for i in 4: box.set_texture_margin(i, slice[i])
	else:
		box = StyleBoxFlat.new()
		box.bg_color = _color(entry, "color", Color.TRANSPARENT)
		box.border_color = _color(entry, "border_color", Color.TRANSPARENT)
		var border := _sides(entry.get("border", 0))
		for i in 4: box.set_border_width(i, int(border[i]))
		var radius := _sides(entry.get("radius", 0))
		for i in 4: box.set_corner_radius(i, int(radius[i]))
	var padding := _sides(look.get("padding", 0))
	for i in 4: box.set_content_margin(i, padding[i])
	return box

# The same picture with another size: longest is that of its longer side, and 0
# keeps it as it is.
static func resized(texture: Texture2D, longest: float) -> Texture2D:
	if longest <= 0.0: return texture
	var image := texture.get_image()
	if image == null or image.is_empty(): return texture
	var result := ImageTexture.create_from_image(image)
	var now := Vector2(texture.get_size())
	result.set_size_override(Vector2i((now * longest / maxf(now.x, now.y)).round().max(Vector2.ONE)))
	result.set_meta("height_before", texture.get_height())
	return result

# A round knob with a soft edge, or a picture.
static func knob(entry: Dictionary, image_size := 0.0) -> Texture2D:
	var texture := _picture(entry)
	if texture != null: return resized(texture, image_size)
	var size := maxi(1, int(entry.get("size", 44)))
	var color := _color(entry, "color", Color.WHITE)
	var ring := _color(entry, "border_color", color)
	# The edge lies about one pixel inside and is soft over one to two pixels.
	var pixel := 2.0 / size
	var edge := 1.0 - (0.79 + 0.01205 * size) * pixel
	var soft := (0.28 + 0.013636 * size) * pixel
	var ring_soft := minf(soft, 0.66 * pixel)
	var inner := clampf(edge - float(entry.get("border", 0)) * pixel, 0.06, edge - soft - ring_soft)
	var gradient := Gradient.new()
	gradient.offsets = PackedFloat32Array([0.0, inner - ring_soft, inner + ring_soft, edge - soft, edge + soft])
	gradient.colors = PackedColorArray([color, color, ring, ring, Color(ring, 0.0)])
	var result := GradientTexture2D.new()
	result.gradient = gradient
	result.width = size
	result.height = size
	result.fill = GradientTexture2D.FILL_RADIAL
	result.fill_from = Vector2(0.5, 0.5)
	result.fill_to = Vector2(1, 0.5)
	return result
