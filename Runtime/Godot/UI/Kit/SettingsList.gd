@tool
extends "res://Runtime/Godot/UI/Kit/KitControl.gd"
# The settings of the player, each with its name in one row. They fill the
# first column from the top, then the next one.
const VOLUMES := ["Master", "BGM", "Ambient", "Voice", "SE", "Video"]
const FILES := {"TextSpeed": "TextSpeedSlider", "Speed": "SpeedSlider", "Language": "LanguageButtons", "Quake": "SettingToggle", "Fullscreen": "SettingToggle", "UIScale": "UiScaleSlider"}

# [{"item", "text"}] as in UiScreens.
var items := []
# [{"name", "code"}]
var languages := []

var _grid: PartBox
# The names in the same column.
var _names := []

func _init() -> void: sizing = DESIGN
func _element() -> String: return "Settings"
func _scrolls() -> bool: return true
func _body_part() -> String: return ""

func _build() -> void:
	var scroll := ScrollContainer.new()
	scroll.set_meta(PartBox.RULES, {"grow": 1})
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	_body.add_child(scroll)
	_grid = _box("rows")
	_grid.size_flags_horizontal = SIZE_EXPAND_FILL
	scroll.add_child(_grid)
	var columns := int(_frame.rows.get("columns", 1)) if _frame.rows.get("direction") == "grid" else 1
	_names = range(columns).map(func(_i): return [])
	for i in order(items.size(), columns):
		# An empty place keeps the rows of the other columns in line.
		_grid.add_child(_row(items[i], _names[_grid.get_child_count() % columns]) if i >= 0 else Control.new())
	_align_names()
	_grid.minimum_size_changed.connect(_fit)
	_fit()
	if not resized.is_connected(_fit): resized.connect(_fit)

# The items of a grid row by row, so that they read down the columns. -1 is empty.
static func order(count: int, columns: int) -> Array:
	var rows := ceili(count / float(columns))
	var result := []
	for row in rows:
		for column in columns:
			var i := column * rows + row
			result.append(i if i < count else -1)
	while not result.is_empty() and result.back() == -1: result.pop_back()
	return result

# A name which is longer than its place, as in another language, moves the
# controls of the whole column.
func _align_names() -> void:
	var least: float = _frame.name.get("min_size", [0, 0])[0]
	for column in _names:
		var width := least
		for label in column: width = maxf(width, label.get_minimum_size().x)
		for label in column:
			if label.custom_minimum_size.x != width: label.custom_minimum_size.x = width

func _row(item: Dictionary, names: Array) -> Control:
	var row := _box("row")
	var label := _label(item.text, "name")
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	row.add_child(label)
	names.append(label)
	label.minimum_size_changed.connect(_align_names)
	var control: Control = load("res://Runtime/Godot/UI/Kit/%s.gd" % FILES.get(item.item, "VolumeSlider")).new()
	control.name = item.item
	match item.item:
		"Language": control.languages = "\n".join(languages.map(func(entry): return "%s | %s" % [entry.name, entry.code]))
		"Quake": control.setting = "Override"
		_:
			if item.item in VOLUMES: control.kind = item.item
	var rules: Dictionary = _frame["toggle" if item.item in ["Language", "Quake", "Fullscreen"] else "slider"]
	control.sizing = FIT
	control.design = int(rules.get("design", 1))
	control.custom_minimum_size = Vector2(rules.size[0], rules.size[1])
	control.set_meta(PartBox.RULES, {"align_self": "center"})
	control.set_meta(PartBox.PART, "toggle" if item.item in ["Language", "Quake", "Fullscreen"] else "slider")
	row.add_child(control)
	return row

func _fit() -> void:
	# The room for the scroll bar is always kept.
	if is_instance_valid(_grid): _grid.fixed_width = minf(size.x - 16.0, _grid.get_combined_minimum_size().x)
