@tool
extends Control
# A scene in which one design of a UI frame is edited by hand. Saving the scene
# writes the design to Style.json, and opening it reads it from there.
#   Look in the Inspector edits it. The nodes below this one are the parts, whose
#   size and Theme Overrides are the same values.
# Look at an element shows one of these which is not a scene, see "element" below.
const Data = preload("res://addons/novelica_block/DesignData.gd")
const Styles = preload("res://Runtime/Godot/UI/UiStyles.gd")
const UiStyle = preload("res://Core/UI/UiStyle.gd")
const Layout = preload("res://Core/UI/UiLayout.gd")
const UiSound = preload("res://Runtime/Godot/Audio/UiSound.gd")
# How the parts of a frame lie in each other. "*" is shown several times, "~" is
# another one of the same, "+"
# belongs to the design but has no place in the frame.
const TREES := {
	"Button": ["", ["body", "button", "bar"], "timer"],
	"Toggle": ["", ["options", "option*", "submit"], "timer"],
	"Slider": ["", ["body", ["control", "value", "slider"], "submit"], "timer"],
	"TextInput": ["", ["body", "field", "submit"], "timer"],
	"Gauge": ["body", "name", "bar", "value"],
	"Choice": ["", ["options", "option*"], "timer"],
	"PlaybackButtons": ["body", "previous", "restart", "pause", "next"],
	"SeekBar": ["", ["preview", "picture", "number", "chapter"], "bar", "center_number", "frame+"],
	"BookList": ["cards", ["card*", "picture", "name", "text"]],
	"BookmarkList": ["body", "guide", ["cards", ["card*", ["main", "picture", ["info", "name", "chapter", "time"]], "text"]], "delete_card+"],
	"Dialog": ["window", "text", ["buttons", "button", "button"]],
	"Slides": ["page", "text"],
	"Page": ["body", "text", "picture", "text"],
	"Gallery": ["cards", ["card*", "picture", "label"]],
	"Encyclopedia": ["body", ["index", "category", "entry*"], ["page", "title", "picture", "text"]],
	"Dropdown": ["", ["body", "button", "submit"], ["list", "item*"], "timer"],
	"Panel": ["", "panel", "timer"],
	"Form": ["", ["form", "title", ["questions", "text", ["question~", "label~", ["options", "option", "option"]], ["question~", "label~", "dropdown"], ["question~", "label~", "field"], ["question~", "label~", ["control", "value", "slider"]], ["question~", "label~", ["scene", "picture", ["ranks", "rank", "rank", "rank"]]]],
		"missing", ["buttons", "cancel", "back", "progress", "next"]], "timer"],
	"FreeMap": ["", ["card*", "label"], "picture", "timer"],
	"Toast": ["toasts", ["toast*", "text"]],
	"Log": ["body", ["entry*", "speaker", "text"], "scroll_bar+"],
	"Scene": ["", ["body", "chapter", ["view", "picture", "text"], ["control", "value", "slider"], ["ranks", "rank", "rank", "rank"]], "timer"],
}
const SEEK_CORNER := 48
const USUAL := {"mark_images": ["", ""], "mark_size": 0, "paused_design": 0, "corner": [SEEK_CORNER, SEEK_CORNER],
	"arrow": "", "arrow_size": 0, "knob_zoom": 1, "placeholder_italic": false}
# The arrow of a list, drawn over the button.
const ArrowMark = preload("res://Runtime/Godot/UI/Kit/ArrowMark.gd")
const LATER := {"SeekBar": ["frame"], "Log": ["scroll_bar"]}
# What lies directly behind them.
const LATER_BEHIND := {"frame": "preview"}
const SAMPLES := {"button": "ボタン", "option": "項目", "submit": "決定", "value": "50", "name": "名前", "field": "入力した文字", "guide": "読み込むデータを選んでください", "previous": "≪", "restart": "Again",
	"pause": "一時停止", "next": "≫", "number": "3", "center_number": "3", "chapter": "章の名前", "time": "2026/01/01 12:00", "text": "ここに文章が入ります。", "title": "題名", "menu": "メニュー", "hide": "隠す", "toggle": "オン", "label": "名前", "category": "分類", "entry": "項目の名前", "item": "項目", "back": "戻る", "progress": "1 / 3", "missing": "未入力の項目があります。", "dropdown": "選んでください", "lines": "", "cancel": "同意しない", "rank": "1位", "speaker": "名前"}
# Frames which take all the room a screen gives them.
const OWN_SAMPLES := {"Form.next": "次へ", "Dropdown.button": "選んでください"}
const ROOM := {"Page": Vector2(1800, 900), "Encyclopedia": Vector2(1800, 660), "Panel": Vector2(1000, 600), "Log": Vector2(1400, 600), "Form": Vector2(1640, 1000)}
const CAPTIONS := {"normal": "通常", "hover": "カーソルを重ねたとき", "pressed": "押したとき", "on": "オン", "on_hover": "オンに重ねたとき", "disabled": "選べないとき"}
const CLASSES := {"Button": "Button", "Toggle": "Button", "Label": "Label", "Bar": "ProgressBar", "Panel": "Panel", "Field": "LineEdit", "Slider": "HSlider", "ScrollBar": "VScrollBar"}
const START := Vector2(60, 60)
const RESTING := Vector2(300, 80)
const DIRECTIONS := ["column", "row", "grid"]
const BOX_RULES := ["direction", "columns", "gap"]
const SIDES := ["Start", "Center", "End", "Stretch"]
const KNOB_FIELDS := ["size", "color", "border", "border_color", "image"]
const KNOB_NAMES := {"knob": "knob", "knob_hover": "knob_on_hover", "knob_disabled": "knob_disabled"}

@export_storage var design := "Button1"

# {part: {rule: value}}, only of what is set here and not at the nodes.
var rules := {}
# {state: values} of the knob of a slider.
var knobs := {}
# The longer side of a knob which is a picture. 0 keeps the size of the file.
var knob_image_size := 0.0
# {part: where its text stands in a higher room}, only of those which say it.
var verticals := {}:
	set(value):
		verticals = value
		for part in _nodes:
			if _nodes[part] is Label: _nodes[part].vertical_alignment = Styles.vertical({"vertical_align": verticals.get(part, "auto")}, VERTICAL_ALIGNMENT_CENTER)
var preview_count := 3

var look := preload("res://addons/novelica_block/Look.gd").new(self)
# Shows an element which has this design and changes of its own. Then it is not
# a scene, and what is edited goes into the changes.
var element: RefCounted
# The design without the changes, and the changes which are shown.
var _plain := {}
var _shown_changes := ""
# {part: its size}, as a node grows with a larger text and would tell another one.
var _sizes := {}
# What the files say, to tell whether anything has been edited.
var _said := ""
var _from := {}

var _loaded := false
var _nodes := {}
var _copies := {}
var _used := {}
var _captions := []
var _kept := {}
var _knobs_drawn := 0
var _arrow: ArrowMark

static func node_name(part: String) -> String: return part.to_pascal_case()

# The scene of a design, ready to be saved as a file.
static func create(name_of_design: String) -> Control:
	var result: Control = load("res://addons/novelica_block/Design.gd").new()
	result.name = name_of_design
	result.design = name_of_design
	result.size = Vector2(1920, 1080)
	var kinds: Dictionary = UiStyle.PARTS[UiStyle.frame_of(name_of_design)]
	# What holds others lies behind them.
	var order := kinds.keys().filter(func(part): return CLASSES.has(kinds[part]))
	for part in order:
		var node := _new_node(name_of_design, part)
		result.add_child(node)
		node.owner = result
	return result

static func _new_node(name_of_design: String, part: String) -> Control:
	var node: Control = ClassDB.instantiate(CLASSES[UiStyle.PARTS[UiStyle.frame_of(name_of_design)][part]])
	node.name = node_name(part)
	if node is Label or node is Button or node is LineEdit: node.text = "" if part.ends_with("card") else _sample_of(UiStyle.frame_of(name_of_design), part)
	if part == "name" and name_of_design.begins_with("Book"): node.text = "題名"
	if node is Button: node.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if node is Label:
		node.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		node.mouse_filter = MOUSE_FILTER_IGNORE
	if node is ProgressBar: node.show_percentage = false
	if node is ScrollBar: node.page = 40.0
	if node is Range: node.value = 60.0
	node.position = START
	node.size = RESTING
	return node

func frame() -> String: return UiStyle.frame_of(design)
func folder() -> String: return element.folder if element != null else Data.book_folder(scene_file_path)
func kind(part: String) -> String: return UiStyle.PARTS[frame()][part]
func part_node(part: String) -> Control: return _nodes.get(part)
func _boxes() -> Array: return UiStyle.PARTS[frame()].keys().filter(func(part): return kind(part) == "Box" and part != "content" or kind(part) in ["Button", "Panel"] and _is_box(TREES[frame()], part))

func _is_box(tree: Array, part: String) -> bool:
	return _name_of(tree[0]) == part or tree.any(func(item): return item is Array and _is_box(item, part))

func _ready() -> void:
	for part in UiStyle.PARTS[frame()]:
		if CLASSES.has(kind(part)): _nodes[part] = get_node_or_null(node_name(part))
	# A scene made before the frame had this part.
	for part in LATER.get(frame(), []):
		if _nodes[part] != null: continue
		_nodes[part] = _new_node(design, part)
		add_child(_nodes[part])
		if LATER_BEHIND.has(part): move_child(_nodes[part], _nodes[LATER_BEHIND[part]].get_index() + 1)
		_nodes[part].owner = self
	if not _loaded and not _nodes.values().has(null): _read()
	if Engine.is_editor_hint(): Styles.store().changed.connect(_read_again)

static func of_element(target: RefCounted) -> Control:
	var result := create(target.design())
	result.element = target
	result.visible = false
	result.process_mode = PROCESS_MODE_DISABLED
	return result

func _read() -> void:
	show_design(Styles.at(folder()).with(design, {}))
	_remember()
	if element == null: return
	_plain = _describe(Data.new())
	_shown_changes = JSON.stringify(element.changes())
	if not element.changes().is_empty(): show_design(Styles.at(folder()).with(design, element.changes()))

# The changes of the element may be others by now, for example after undoing.
func follow() -> void:
	if element != null and element.is_there() and is_ready_to_edit() and JSON.stringify(element.changes()) != _shown_changes: _read()

# Gives the element what is edited here.
func write_changes(history: EditorUndoRedoManager, title: String) -> void:
	var data := Data.new()
	var next := _own_changes(data)
	if not data.error.is_empty():
		_tell(data.error, true)
		_read()
		return
	if JSON.stringify(next) == _shown_changes: return
	_shown_changes = JSON.stringify(next)
	element.put_changes(history, title, next, UndoRedo.MERGE_ENDS)

func _own_changes(data: Data) -> Dictionary:
	var result := Data.difference(_plain, _describe(data))
	if not data.error.is_empty(): return {}
	# A state which says only a part follows its base in the rest. Where the base has
	# changed and the state shall not, the state has to say it.
	var before: Dictionary = Styles.at(folder()).data.designs[design]
	var after := UiStyle.merged(before, result)
	for part in _nodes:
		for state in look.states(part):
			var wanted: Dictionary = look.describe(part, state)
			var was := _state_of(before, part, state)
			var now := _state_of(after, part, state)
			for key in wanted:
				if Data.same(was.get(key), now.get(key)) or Data.same(now.get(key), wanted[key]): continue
				# An image and a color stand for each other.
				var own: Dictionary = result.get_or_add(part, {}).get_or_add("look", {}).get_or_add(state, {})
				if now.has("image") != wanted.has("image"): own.merge(wanted, true)
				else: own[key] = wanted[key]
	return result

static func _state_of(rules: Dictionary, part: String, state: String) -> Dictionary:
	var looks: Dictionary = rules.get(part, {}).get("look", {})
	var result := Styles._state(looks, state)
	if not result.has("text_color") and looks.has("text_color"): result.text_color = looks.text_color
	return result

func _remember() -> void:
	_from = Styles.at(folder()).data.designs[design].duplicate(true)
	_said = _say()

func is_ready_to_edit() -> bool: return _loaded and _kept.is_empty() and _nodes.values().all(func(node): return is_instance_valid(node) and node.get_parent() == self)

func size_of(part: String) -> Vector2: return _nodes[part].size if element == null else _sizes[part]
func set_size_of(part: String, to: Vector2) -> void:
	_nodes[part].size = to
	_sizes[part] = to

# Whether a part has a size of its own.
func sizes(part: String) -> bool: return (element == null or not element.fills()) and Styles.at(folder()).data.designs[design].get(part, {}).has("size")

func is_edited() -> bool: return is_ready_to_edit() and _say() != _said
func _say() -> String: return JSON.stringify(_describe(Data.new()))

# Another place has saved the same design. What is edited here stays.
func _read_again() -> void:
	if is_ready_to_edit() and Styles.at(folder()).data.designs[design] != _from and (element != null or not is_edited()): _read()

func restore_look(part: String, from: Dictionary) -> void: look.restore(part, from)

# Shows a design with values which belong to this scene alone.
func show_design(styles: Styles) -> void:
	var source: Dictionary = styles.data.designs[design]
	var stand := {}
	for part in _nodes:
		if source[part].get("look", {}).get("vertical_align", "auto") != "auto": stand[part] = source[part].look.vertical_align
	verticals = stand
	for part in _nodes:
		var node: Control = _nodes[part]
		var type := Styles.type_of([design, part])
		var looks: Dictionary = source[part].get("look", {})
		for item in _items(part):
			var value: Variant = _shown(item, styles.theme, type) if part != "frame" or not looks.is_empty() else StyleBoxEmpty.new()
			node.set(item, value)
		var align := Data.ALIGNS.find(looks.get("text_align", "center"))
		if node is Label: node.horizontal_alignment = align
		elif node is Button or node is LineEdit: node.alignment = align
		var size_of: Array = source[part].get("size", source[part].get("min_size", [0, 0]))
		node.size = Vector2(size_of[0], size_of[1])
		_sizes[part] = node.size
		if kind(part) == "Slider":
			knobs = {}
			knob_image_size = float(looks.get("knob_image_size", 0))
			for state in KNOB_NAMES: knobs[state] = looks.get("knob", {}).merged(looks.get(state, {}), true)
	rules = {}
	for part in _boxes():
		rules[part] = {}
		for rule in BOX_RULES:
			if source[part].has(rule): rules[part][rule] = source[part][rule]
		if not rules[part].has("direction"): rules[part].direction = "column"
		if (part == "page" or frame() == "Log" and part == "body") and source[part].has("align"): rules[part].align = Layout.pair(source[part].get("align", "stretch")).duplicate()
	for part in UiStyle.PARTS[frame()]:
		if UiStyle.BORROWED.has(kind(part)): rules[part] = {"design": source[part].get("design", 1), "size": source[part].get("size", [0, 0])}
		elif kind(part) == "Picture" and frame() != "SeekBar" or kind(part) == "Label" and source[part].has("min_size"): rules[part] = {"min_size": source[part].min_size}
		elif kind(part) == "Toggle":
			rules[part] = {"marks": source[part].marks}
			if part == "option": rules[part].merge({"mark_images": source[part].get("mark_images", ["", ""]), "mark_size": source[part].get("mark_size", 0)})
	if frame() == "PlaybackButtons": rules.pause.paused_design = source.pause.get("paused_design", 0)
	for part in _nodes:
		if kind(part) == "Field": rules.get_or_add(part, {}).placeholder_italic = source[part].get("placeholder_italic", false)
		elif kind(part) == "Slider" and frame() != "SeekBar": rules.get_or_add(part, {}).knob_zoom = source[part].get("knob_zoom", 1.0)
	if frame() == "Dropdown": rules.get_or_add("button", {}).merge({"arrow": source.button.get("arrow", ""), "arrow_size": source.button.get("arrow_size", 0)})
	if frame() == "SeekBar": rules.preview.corner = source.preview.get("corner", [SEEK_CORNER, SEEK_CORNER])
	for part in UiStyle.PARTS[frame()]:
		if kind(part) in UiStyle.PRESSED: rules.get_or_add(part, {}).sound = source[part].get("sound", "")
	for part in UiStyle.ORDERS.get(frame(), {}):
		if rules.has(part): rules[part].order = source[part].get("order", UiStyle.ORDERS[frame()][part]).duplicate()
	for part in rules:
		if rules[part].get("direction") == "grid": preview_count = maxi(2, int(rules[part].columns))
	_loaded = true
	look.clear()
	notify_property_list_changed()

# The properties of a node which belong to the design.
func _items(part: String) -> Array:
	var type := kind(part)
	var result: Array = Styles.BOXES[type].keys().map(func(item): return "theme_override_styles/" + item)
	if type == "Slider": result.append("theme_override_constants/grabber_offset")
	if type in ["Bar", "Slider", "Panel", "ScrollBar"] or part.ends_with("card"): return result
	result.append_array(["theme_override_fonts/font", "theme_override_font_sizes/font_size", "theme_override_constants/outline_size", "theme_override_colors/font_outline_color"])
	var colors: Array = Styles.TEXT_COLORS[type].keys() if Styles.TEXT_COLORS.has(type) else ["font_color"]
	if type == "Label": result.append("theme_override_constants/line_spacing")
	if type == "Field":
		colors.append_array(Styles.FIELD_COLORS.keys())
		result.append("theme_override_constants/caret_width")
	return result + colors.map(func(item): return "theme_override_colors/" + item)

static func _shown(item: String, theme_of: Theme, type: StringName) -> Variant:
	var key := item.get_slice("/", 1)
	match item.get_slice("/", 0):
		"theme_override_styles": return theme_of.get_stylebox(key, type).duplicate()
		"theme_override_fonts": return theme_of.get_font(key, type)
		"theme_override_font_sizes": return theme_of.get_font_size(key, type)
		"theme_override_constants": return Styles.LINE_SPACING if key == "line_spacing" and not theme_of.has_constant(key, type) else theme_of.get_constant(key, type)
	return theme_of.get_color(key, type)

# --- The rules in the Inspector

# Look shows them, so the Inspector does not list them again.
func _get_property_list() -> Array:
	var result := rule_list() + _knob_list()
	_add_to(result, "verticals", TYPE_DICTIONARY)
	if JSON.stringify(TREES[frame()]).contains("*"): result.append({"name": "preview/count", "type": TYPE_INT, "hint": PROPERTY_HINT_RANGE, "hint_string": "1,12", "usage": PROPERTY_USAGE_EDITOR})
	return result

static func _add_to(result: Array, name_of: String, type: int, hint := PROPERTY_HINT_NONE, text := "") -> void:
	result.append({"name": name_of, "type": type, "hint": hint, "hint_string": text, "usage": PROPERTY_USAGE_NONE})

func rule_list() -> Array:
	var result := []
	var add := func(name_of: String, type: int, hint := PROPERTY_HINT_NONE, text := ""): _add_to(result, name_of, type, hint, text)
	for part in rules:
		for rule in rules[part]:
			var path := "%s/%s" % [part, rule]
			match rule:
				"direction": add.call(path, TYPE_INT, PROPERTY_HINT_ENUM, "Column,Row,Grid")
				"columns":
					if rules[part].direction == "grid": add.call(path, TYPE_INT, PROPERTY_HINT_RANGE, "1,12")
				"gap", "size", "min_size", "corner": add.call(path, TYPE_VECTOR2)
				"mark_size": add.call(path, TYPE_FLOAT, PROPERTY_HINT_RANGE, "0,200,1,or_greater,suffix:px")
				"arrow": add.call(path, TYPE_OBJECT, PROPERTY_HINT_RESOURCE_TYPE, "Texture2D")
				"arrow_size": add.call(path, TYPE_FLOAT, PROPERTY_HINT_RANGE, "0,200,1,or_greater,suffix:px")
				"knob_zoom": add.call(path, TYPE_FLOAT, PROPERTY_HINT_RANGE, "1,4,0.1,or_greater,suffix:x")
				"placeholder_italic": add.call(path, TYPE_BOOL)
				"mark_images":
					for state in ["off", "on"]: add.call("%s/image_%s" % [part, state], TYPE_OBJECT, PROPERTY_HINT_RESOURCE_TYPE, "Texture2D")
				"paused_design": add.call(path, TYPE_INT, PROPERTY_HINT_ENUM, ",".join(["Same:0"] + range(1, UiStyle.DESIGNS.Button + 1).map(func(i): return "Button %d:%d" % [i, i])))
				"order": add.call(path, TYPE_PACKED_STRING_ARRAY)
				"sound": add.call(path, TYPE_OBJECT, PROPERTY_HINT_RESOURCE_TYPE, "AudioStream")
				"design":
					var other: String = UiStyle.BORROWED[kind(part)][0]
					add.call(path, TYPE_INT, PROPERTY_HINT_ENUM, ",".join(range(1, UiStyle.DESIGNS[other] + 1).map(func(i): return "%s %d:%d" % [other, i, i])))
				"align":
					for side in ["horizontal", "vertical"]: add.call("%s/%s" % [part, side], TYPE_INT, PROPERTY_HINT_ENUM, ",".join(SIDES))
				"marks":
					add.call(part + "/mark_off", TYPE_STRING)
					add.call(part + "/mark_on", TYPE_STRING)
	return result

func _knob_list() -> Array:
	var result := []
	var add := func(name_of: String, type: int, hint := PROPERTY_HINT_NONE, text := ""): _add_to(result, name_of, type, hint, text)
	for state in knobs:
		# A picture brings its own form and colors.
		for field in KNOB_FIELDS if not knobs[state].has("image") else ["image"]:
			var path := "%s/%s" % [KNOB_NAMES[state], field]
			if field == "image": add.call(path, TYPE_OBJECT, PROPERTY_HINT_RESOURCE_TYPE, "Texture2D")
			elif field.ends_with("color"): add.call(path, TYPE_COLOR)
			else: add.call(path, TYPE_FLOAT, PROPERTY_HINT_RANGE, "0,200,0.01,or_greater")
		if state == "knob" and knobs.values().any(func(knob): return knob.has("image")): add.call("knob/image_size", TYPE_FLOAT, PROPERTY_HINT_RANGE, "0,200,0.01,or_greater,suffix:px")
	return result

func _get(property: StringName) -> Variant:
	var part := property.get_slice("/", 0)
	var rule := property.get_slice("/", 1)
	if property == &"preview/count": return preview_count
	if part == "look" and _loaded: return look.value(rule, property.get_slice("/", 2), property.get_slice("/", 3))
	if property == &"knob/image_size": return knob_image_size
	var state: Variant = KNOB_NAMES.find_key(part)
	if state != null and knobs.has(state):
		var knob: Dictionary = knobs[state]
		if rule == "image": return Styles._picture(knob)
		if rule.ends_with("color"): return Color.html(knob.get(rule, knob.get("color", "#ffffff")))
		return float(knob.get(rule, 0))
	if not rules.has(part): return null
	if rule in ["horizontal", "vertical"] and rules[part].has("align"): return UiStyle.ALIGNS.find(rules[part].align[0 if rule == "horizontal" else 1])
	if rule.begins_with("image_") and rules[part].has("mark_images"): return Styles.asset(rules[part].mark_images[1 if rule == "image_on" else 0]) as Texture2D
	if rule in ["mark_on", "mark_off"]: return rules[part].marks[1 if rule == "mark_on" else 0]
	var value: Variant = rules[part].get(rule)
	if rule == "sound": return UiSound.from(value)
	if rule == "arrow": return Styles.asset(value) as Texture2D
	if rule == "order" and value != null: return PackedStringArray(value)
	if rule == "direction": return DIRECTIONS.find(value)
	if rule in ["gap", "size", "min_size", "corner"]:
		var pair := Layout.pair(value)
		return Vector2(pair[0], pair[1])
	return int(value) if value is float else value

func _set(property: StringName, value: Variant) -> bool:
	var part := property.get_slice("/", 0)
	var rule := property.get_slice("/", 1)
	if property == &"preview/count": preview_count = value; return true
	if property == &"knob/image_size": knob_image_size = value; return true
	var state: Variant = KNOB_NAMES.find_key(part)
	if state != null and knobs.has(state):
		if rule == "image":
			knobs[state].erase("image")
			if value is Texture2D: knobs[state].image = Data.GodotAssets.stored_path(value.resource_path)
			notify_property_list_changed()
		else: knobs[state][rule] = Data.color(value) if value is Color else Data.number(value)
		return true
	if not rules.has(part): return false
	if rule in ["horizontal", "vertical"]:
		var align: Array = rules[part].align.duplicate()
		align[0 if rule == "horizontal" else 1] = UiStyle.ALIGNS[value]
		rules[part].align = align
		return true
	if rule == "order": rules[part].order = Array(value)
	elif rule == "arrow": rules[part].arrow = Data.GodotAssets.stored_path(value.resource_path) if value != null else ""
	elif rule == "sound": rules[part].sound = Data.GodotAssets.stored_path(value.resource_path) if value != null else ""
	elif rule.begins_with("image_"):
		var images: Array = rules[part].mark_images.duplicate()
		images[1 if rule == "image_on" else 0] = Data.GodotAssets.stored_path(value.resource_path) if value != null else ""
		rules[part].mark_images = images
	elif rule in ["mark_on", "mark_off"]:
		var marks: Array = rules[part].marks.duplicate()
		marks[1 if rule == "mark_on" else 0] = value
		rules[part].marks = marks
	elif rule == "direction":
		rules[part].direction = DIRECTIONS[value]
		if value == 2 and not rules[part].has("columns"): rules[part].columns = 2
		notify_property_list_changed()
	elif value is Vector2: rules[part][rule] = Data.short([Data.number(maxf(0, value.x)), Data.number(maxf(0, value.y))]) if rule == "gap" else [Data.number(maxf(0, value.x)), Data.number(maxf(0, value.y))]
	else: rules[part][rule] = value
	return true

# --- The picture of the whole frame

func _process(_delta: float) -> void:
	if not _loaded or _nodes.values().any(func(node): return not is_instance_valid(node)): return
	_used.clear()
	_captions.clear()
	_draw_knobs()
	if frame() == "Dropdown": _show_arrow()
	var design_rules: Dictionary = Styles.at(folder()).design(design)
	for part in rules: design_rules[part].merge(rules[part], true)
	var tree: Array = TREES[frame()]
	var least := _least(tree, design_rules).max(ROOM.get(frame(), Vector2.ZERO))
	if frame() in UiStyle.FULL: _place(tree, Rect2(Vector2.ZERO, size), design_rules, 0)
	else:
		_place(tree, Rect2(START, least), design_rules, 0)
		if frame() == "Log":
			_nodes.scroll_bar.position = START + Vector2(least.x, 0)
			_nodes.scroll_bar.size.y = least.y
		_show_states(START.y + least.y + 90)
	for list in _copies:
		for i in _copies[list].size(): _copies[list][i].visible = i < _used.get(list, 0)
	queue_redraw()

func _show_arrow() -> void:
	if not is_instance_valid(_arrow):
		_arrow = ArrowMark.new()
		_nodes.button.add_child(_arrow, false, INTERNAL_MODE_BACK)
	_arrow.picture = Styles.asset(rules.button.arrow) as Texture2D
	_arrow.height = rules.button.arrow_size
	_arrow.queue_redraw()

# The design and the part of it which draws a borrowed part.
func _source(part: String) -> Array:
	var source: Array = UiStyle.BORROWED[kind(part)]
	return ["%s%d" % [source[0], rules[part].design], source[1]]

func _sample(part: String) -> String: return _sample_of(frame(), part)
static func _sample_of(frame_of: String, part: String) -> String: return OWN_SAMPLES.get(frame_of + "." + part, SAMPLES.get(part, ""))

func _name_of(item: Variant) -> String: return str(item[0] if item is Array else item).trim_suffix("*").trim_suffix("+").trim_suffix("~")
func _items_of(tree: Array) -> Array:
	var result := []
	for item in tree.slice(1):
		if str(item).ends_with("+") and item is String: continue
		for i in (preview_count if str(item[0] if item is Array else item).ends_with("*") else 1): result.append(item)
	var part := _name_of(tree[0])
	return Layout.sorted(rules.get(part, {}), result.map(_name_of)).map(func(i): return result[i])

func _rules_of(part: String, all: Dictionary) -> Dictionary:
	if part.is_empty(): return {"direction": "column", "gap": 4}
	if not kind(part) in ["Button", "Panel"]: return all[part]
	# Its contents keep the inner distance of its look.
	return all[part].merged({"padding": range(4).map(func(i): return _nodes[part].get_theme_stylebox(Styles.BOXES[kind(part)].keys()[0]).get_margin(i))}, true)

# The smallest size of a part with everything in it.
func _least(item: Variant, all: Dictionary) -> Vector2:
	var part := _name_of(item)
	var result := Vector2.ZERO
	if item is Array:
		var inner := _items_of(item).map(func(child): return _measure(child, all))
		var size_of := Layout.minimum(_rules_of(part, all), inner)
		result = Vector2(size_of[0], size_of[1])
		if part.ends_with("card"): return Vector2(_nodes[part].size.x, maxf(result.y, _nodes[part].size.y))
		return result
	match kind(part):
		# The work fills it.
		"Box": return Vector2.ZERO
		"Design", "SliderDesign", "ToggleDesign", "FieldDesign", "DropdownDesign":
			var wanted: Array = rules[part].size
			var source := _source(part)
			if wanted[0] == 0 and wanted[1] == 0: wanted = Styles.at(folder()).data.designs[source[0]][source[1]].size
			return Vector2(wanted[0], wanted[1])
		"Picture": return Vector2(320, 180) + _nodes.frame.get_theme_stylebox("panel").get_minimum_size() if frame() == "SeekBar" else Vector2(rules[part].min_size[0], rules[part].min_size[1])
		"Label":
			var least: Array = rules.get(part, {}).get("min_size", [0, 0])
			return _nodes[part].get_combined_minimum_size().max(Vector2(least[0], least[1]))
		"Slider":
			# The work decides how long the seek bar is.
			if frame() == "SeekBar": return Vector2(640, 24)
		"Bar": return _nodes[part].size if part == "bar" and frame() == "Gauge" else Vector2(0, _nodes[part].size.y)
	return _nodes[part].size

func _measure(item: Variant, all: Dictionary) -> Dictionary:
	var least := _least(item, all)
	var part := _name_of(item)
	var result := {"min": [least.x, least.y]}
	var own: Dictionary = all.get(part, {})
	if own.has("grow"): result.grow = own.grow
	if own.has("align_self"): result.align_self = own.align_self
	elif part == "item": result.align_self = ["stretch", "center"]
	elif own.has("size") and not own.has("align_self"): result.align_self = "center"
	return result

func _place(item: Variant, area: Rect2, all: Dictionary, count: int) -> void:
	var part := _name_of(item)
	if not part.is_empty() and kind(part) != "Box": _show(part, area, count)
	if part == "content":
		var note := _copy(part, "Label")
		note.text = "ここに一覧が入ります"
		note.position = area.get_center() - Vector2(110, 14)
	if not item is Array: return
	var inner := _items_of(item)
	var places := Layout.arrange(_rules_of(part, all), inner.map(func(child): return _measure(child, all)), [area.size.x, area.size.y])
	# Of the things shown several times only the first is the one to edit.
	var repeated := 0
	# A part which comes only once is the one to edit, wherever it lies.
	for i in inner.size():
		var starred: bool = str(inner[i][0] if inner[i] is Array else inner[i]).ends_with("*")
		_place(inner[i], Rect2(area.position + Vector2(places[i][0], places[i][1]), Vector2(places[i][2], places[i][3])), all, count + repeated if starred or str(inner[i][0] if inner[i] is Array else inner[i]).ends_with("~") else (0 if inner[i] is String and count > 0 and not _repeats(TREES[frame()], part) else count))
		if starred or str(inner[i][0] if inner[i] is Array else inner[i]).ends_with("~"): repeated += 1

# Whether everything in this part is shown several times.
func _repeats(tree: Variant, part: String) -> bool:
	if not tree is Array: return false
	if _name_of(tree[0]) == part and str(tree[0]).ends_with("*"): return true
	return tree.any(func(item): return item is Array and _repeats(item, part))

func _show(part: String, area: Rect2, count: int) -> void:
	match kind(part):
		"FieldDesign":
			var field := _copy(part, "LineEdit")
			Styles.at(folder()).dress(field, _source(part), self)
			field.position = area.position
			field.size = area.size
		"Design", "ToggleDesign", "DropdownDesign":
			var button := _copy(part, "Button")
			button.text = _sample(part)
			Styles.at(folder()).dress(button, _source(part), self)
			button.position = area.position
			button.size = area.size
		"SliderDesign":
			var slider := _copy(part, "HSlider")
			slider.value = 60.0
			Styles.at(folder()).dress(slider, _source(part), self)
			slider.position = area.position
			slider.size = area.size
		"Picture":
			var picture := _copy(part, "ColorRect")
			picture.color = Color("#8fa3b8")
			picture.position = area.position
			picture.size = area.size
			if frame() != "SeekBar": return
			var around: StyleBox = _nodes.frame.get_theme_stylebox("panel")
			picture.position += around.get_offset()
			picture.size -= around.get_minimum_size()
			_nodes.frame.position = area.position
			_nodes.frame.size = area.size
		_:
			var node: Control = _nodes[part]
			if count > 0:
				node = _copy(part, CLASSES[kind(part)])
				_dress(node, part, "")
				node.size = area.size
			elif kind(part) in ["Label", "Panel"] or frame() == "SeekBar": node.size = area.size
			elif kind(part) == "Bar" and not (part == "bar" and frame() == "Gauge"): node.size.x = area.size.x
			node.position = area.position
			if kind(part) == "Toggle" and count == 0: node.text = rules[part].marks[0] + _sample(part)

func _copy(list: String, type: String) -> Control:
	var known: Array = _copies.get_or_add(list, [])
	var index: int = _used.get(list, 0)
	_used[list] = index + 1
	if index >= known.size():
		var node: Control = ClassDB.instantiate(type)
		node.mouse_filter = MOUSE_FILTER_IGNORE
		node.focus_mode = FOCUS_NONE
		if node is Button: node.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		if node is ProgressBar: node.show_percentage = false
		add_child(node, false, INTERNAL_MODE_BACK)
		known.append(node)
	return known[index]

# A copy looks like the edited part in one of its states. Empty for all of them.
func _dress(copy: Control, part: String, state: String) -> void:
	var node: Control = _nodes[part]
	for property in ["text", "alignment", "horizontal_alignment", "vertical_alignment", "value"]:
		if node.get(property) != null and copy.get(property) != node.get(property): copy.set(property, node.get(property))
	for item in _items(part):
		var value: Variant = node.get(item)
		if not state.is_empty():
			var key: String = item.get_slice("/", 1)
			if item.begins_with("theme_override_styles") and key == "normal": value = node.get_theme_stylebox(Styles.BOXES[kind(part)].find_key(state))
			elif key == "font_color": value = node.get_theme_color(Styles.TEXT_COLORS[kind(part)].find_key(state))
		if copy.get(item) != value: copy.set(item, value)

func _show_states(top: float) -> void:
	for part in _nodes:
		if kind(part) not in ["Button", "Toggle"]: continue
		var node: Control = _nodes[part]
		var x := START.x
		var shown := Vector2(clampf(node.size.x, 160, 340), minf(node.size.y, 120))
		# This one has no place in the frame, so that it is edited here.
		if part + "+" in TREES[frame()] and part != "frame":
			shown = Vector2(260, 90)
			node.position = Vector2(x, top)
			node.size = shown
			_captions.append([node.position, "削除するとき"])
			x += shown.x + 24
		for item in Styles.BOXES[kind(part)]:
			var state: String = Styles.BOXES[kind(part)][item]
			if state == "focus": continue
			var copy := _copy("states_" + part, "Button")
			_dress(copy, part, state)
			if kind(part) == "Toggle": copy.text = rules[part].marks[1 if state.begins_with("on") else 0] + _sample(part)
			copy.position = Vector2(x, top)
			copy.size = shown
			_captions.append([copy.position, CAPTIONS[state]])
			x += maxf(shown.x, 220) + 24
		top += shown.y + 60
	for part in _nodes:
		if kind(part) != "Slider": continue
		var copy := _copy("states_" + part, "HSlider")
		copy.value = 60.0
		copy.position = Vector2(START.x, top)
		copy.size = Vector2(maxf(_nodes[part].size.x, 300), _nodes[part].size.y)
		for item in {"slider": "slider", "grabber_area": "grabber_area_highlight"}: copy.add_theme_stylebox_override(item, _nodes[part].get_theme_stylebox({"slider": "slider", "grabber_area": "grabber_area_highlight"}[item]))
		copy.add_theme_icon_override("grabber", _nodes[part].get_theme_icon("grabber_highlight"))
		_captions.append([copy.position, CAPTIONS.hover])

func _draw_knobs() -> void:
	var now := hash([knobs, knob_image_size])
	if knobs.is_empty() or now == _knobs_drawn: return
	_knobs_drawn = now
	for part in _nodes:
		if kind(part) != "Slider": continue
		for item in Styles.KNOBS:
			var picture := Styles.knob(knobs[Styles.KNOBS[item]], knob_image_size)
			picture.set_meta("knob", true)
			_nodes[part].add_theme_icon_override(item, picture)

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color("#4a6076"))
	for item in _captions: draw_string(ThemeDB.fallback_font, item[0] - Vector2(0, 12), item[1], HORIZONTAL_ALIGNMENT_LEFT, -1, 22)

# --- Saving

func _notification(what: int) -> void:
	if not Engine.is_editor_hint() or element != null: return
	if what == NOTIFICATION_EDITOR_PRE_SAVE and _loaded and _kept.is_empty():
		# The scene keeps only its nodes. On a problem it keeps the design as well.
		if save_design().is_empty(): _undress()
	elif what == NOTIFICATION_EDITOR_POST_SAVE and not _kept.is_empty():
		for node in _kept:
			for key in _kept[node]: node.set(key, _kept[node][key])
		_kept.clear()
		_knobs_drawn = 0

# The whole design in the words of Style.json. data notes what it cannot say.
func _describe(data: Data) -> Dictionary:
	var result: Dictionary = rules.duplicate(true)
	for part in _nodes:
		var node: Control = _nodes[part]
		if not is_instance_valid(node) or node.get_parent() != self:
			data.error = "The node %s is missing. Close the scene without saving, or undo." % node_name(part)
			break
		var entry: Dictionary = result.get_or_add(part, {})
		var now := size_of(part)
		var measure := [Data.number(roundf(now.x)), Data.number(roundf(now.y))]
		if Styles.at(folder()).data.designs[design][part].has("size"): entry.size = measure
		elif kind(part) == "Bar": entry.min_size = [0, measure[1]]
		elif kind(part) == "ScrollBar": entry.min_size = [measure[0], 0]
		entry.look = data.look(node, kind(part), part, knobs.merged({"knob_image_size": Data.number(knob_image_size)}) if kind(part) == "Slider" else {})
		if node is Label: entry.look.vertical_align = verticals.get(part, "auto")
		_leave_out(part, entry.look)
	var source: Dictionary = Styles.at(folder()).data.designs[design]
	for part in rules:
		# The usual order is not written.
		if rules[part].has("order") and not source[part].has("order") and rules[part].order == UiStyle.ORDERS[frame()][part]: result[part].erase("order")
	for part in result:
		for rule in USUAL:
			# Newer rules are only written when they say something.
			if result[part].has(rule) and not source.get(part, {}).has(rule) and result[part][rule] == USUAL[rule]: result[part].erase(rule)
			elif rule == "paused_design" and result[part].get(rule) == 0: result[part].erase(rule)
	if result.has("frame") and not source.frame.has("look") and _nodes.frame.get_theme_stylebox("panel") is StyleBoxEmpty: result.erase("frame")
	for child in find_children("*", "", true, true):
		if child not in _nodes.values(): data.unsaved.append("the node " + str(child.name))
	for part in rules:
		if UiStyle.BORROWED.has(kind(part)) and rules[part].size[0] == 0 and rules[part].size[1] == 0 and not Styles.at(folder()).data.designs[design][part].has("size"): result[part].erase("size")
	for part in rules:
		var sound: String = rules[part].get("sound", "")
		if str(rules[part].get("arrow", "")).contains("://"): data.error = "%s Arrow: put the image into the Assets folder first. %s" % [node_name(part), rules[part].arrow]
		if sound.contains("://"): data.error = "%s Sound: put the file into the Assets folder first. %s" % [node_name(part), sound]
	for state in knobs:
		if str(knobs[state].get("image", "")).contains("://"): data.error = "Knob: put the image into the Assets folder first. " + knobs[state].image
	return result

# A state which is like its base is not written, so that it follows the base. What
# the file already says stays, and a Book has to say it where the shared design
# has a state of its own.
func _leave_out(part: String, looks: Dictionary) -> void:
	var before: Dictionary = _from.get(part, {}).get("look", {})
	var below: Dictionary = _from.get(part, {}).get("look", {}) if element != null else {} if folder().is_empty() else Styles.standard().data.designs[design][part].get("look", {})
	for state in look.states(part):
		if not looks.has(state) or below.has(state) or not look.linked(part, state): continue
		if before.has(state) and look.alike(Styles._state(before, state).merged({"text_color": before.get("text_color", "#ffffff")}) if looks[state].has("text_color") else Styles._state(before, state), looks[state]): continue
		looks.erase(state)

# Writes Style.json. Returns what went wrong, or an empty text.
func save_design() -> String:
	var data := Data.new()
	var result := _describe(data)
	# Nothing to write leaves the file as it is, also its layout.
	if data.error.is_empty() and JSON.stringify(result) != _said:
		data.save(folder(), design, result)
		if data.error.is_empty(): _remember()
	if not data.error.is_empty(): _tell("%s was not saved to Style.json. %s" % [name, data.error], true)
	elif not data.unsaved.is_empty(): _tell("%s: Style.json cannot keep %s." % [name, ", ".join(data.unsaved)], false)
	return data.error

func _tell(message: String, failed: bool) -> void:
	if failed: push_error(message)
	else: push_warning(message)
	var editor := Engine.get_singleton("EditorInterface") if Engine.is_editor_hint() else null
	if editor != null: editor.get_editor_toaster().push_toast(message, 2 if failed else 1)

func _undress() -> void:
	for part in _nodes:
		var node: Control = _nodes[part]
		var values := {}
		# Before the overrides go, which also change the smallest size.
		var place := [node.position, node.size]
		for item in _items(part): values[item] = node.get(item)
		if kind(part) == "Slider":
			for item in Styles.KNOBS: values["theme_override_icons/" + item] = node.get("theme_override_icons/" + item)
		var others := ["position", "size"]
		if node is Label: others.append("horizontal_alignment")
		elif node is Button or node is LineEdit: others.append("alignment")
		for item in values: node.set(item, null)
		for item in others: values[item] = node.get(item)
		values.position = place[0]
		values.size = place[1]
		_kept[node] = values
		if others.size() > 2: node.set(others[2], HORIZONTAL_ALIGNMENT_LEFT if node is Label or node is LineEdit else HORIZONTAL_ALIGNMENT_CENTER)
		if kind(part) == "Toggle":
			values.text = node.text
			node.text = _sample(part)
		node.position = START
		node.size = RESTING
