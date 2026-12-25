@tool
extends Control
# Shared layout and styling of the UI kit. Everything it builds is an internal
# child, which is neither saved nor offered as a UI Control target.

const Rules = preload("res://Core/Interaction/InputRules.gd")
const DEFAULT_THEME = preload("res://Runtime/Godot/UI/Kit/InputTheme.tres")
const PROBES := {
	&"InputButton": "normal", &"InputToggle": "normal", &"InputField": "normal",
	&"InputSlider": "slider", &"BookmarkCard": "normal", &"BookmarkDeleteCard": "normal", &"InputBar": "background", &"InputTimer": "background",
}

var _outer: VBoxContainer
var _body: BoxContainer
var _styled := {}

func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	if _outer == null:
		_outer = VBoxContainer.new()
		_outer.mouse_filter = MOUSE_FILTER_IGNORE
		add_child(_outer, false, INTERNAL_MODE_BACK)
		_outer.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
		_outer.minimum_size_changed.connect(update_minimum_size)
		_body = BoxContainer.new()
		_body.mouse_filter = MOUSE_FILTER_IGNORE
		_body.size_flags_vertical = SIZE_EXPAND_FILL
		_outer.add_child(_body)
	_rebuild()

func _get_minimum_size() -> Vector2:
	return _outer.get_combined_minimum_size() if _outer != null else Vector2.ZERO

func _notification(what: int) -> void:
	if what == NOTIFICATION_THEME_CHANGED and _outer != null: _update_theme()

func _changed() -> void:
	update_configuration_warnings()
	if is_node_ready(): _rebuild()

func _rebuild() -> void:
	for child in _body.get_children():
		_body.remove_child(child)
		child.queue_free()
		_styled.erase(child)
		for nested in child.find_children("*", "", true, false): _styled.erase(nested)
	_build()
	_update_theme()

func _build() -> void: pass

func _style(control: Control, type: StringName) -> Control:
	control.theme_type_variation = type
	_styled[control] = type
	return control

# Prefer an inherited Theme which styles this part, otherwise use the default.
func _update_theme() -> void:
	for control in _styled:
		var type: StringName = _styled[control]
		var themed := has_theme_color("font_color", type) if type in [&"InputLabel", &"BookmarkLabel", &"BookTitle"] else has_theme_stylebox(PROBES[type], type)
		var next: Theme = null if themed else DEFAULT_THEME
		if control.theme != next: control.theme = next
	_body.add_theme_constant_override("separation", get_theme_constant("separation", &"InputList") if has_theme_constant("separation", &"InputList") else DEFAULT_THEME.get_constant("separation", &"InputList"))

func _button(text: String, type: StringName = &"InputButton") -> Button:
	var button := Button.new()
	button.text = text
	button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	button.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	button.size_flags_horizontal = SIZE_EXPAND_FILL
	button.size_flags_vertical = SIZE_EXPAND_FILL
	_style(button, type)
	return button

func _label(text := "") -> Label:
	var label := Label.new()
	label.text = text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_style(label, &"InputLabel")
	return label

func _bar(type: StringName = &"InputBar", height := 14.0) -> ProgressBar:
	var bar := ProgressBar.new()
	bar.show_percentage = false
	bar.max_value = 1.0
	bar.step = 0.0
	bar.custom_minimum_size.y = height
	bar.mouse_filter = MOUSE_FILTER_IGNORE
	bar.size_flags_horizontal = SIZE_EXPAND_FILL
	_style(bar, type)
	return bar

# The NovelicaGame around this part, or null.
func _find_game() -> Node:
	var parent := get_parent()
	while parent != null and not parent.has_method("open_screen"): parent = parent.get_parent()
	return parent

# During the story the confirm key must read on instead of pressing a button.
func _screen_focus() -> FocusMode:
	var parent := get_parent()
	while parent != null and not parent.has_method("is_screen"): parent = parent.get_parent()
	return FOCUS_ALL if parent != null and parent.role == "Screen" else FOCUS_NONE

func _find_book() -> Node:
	var layer := get_parent()
	while layer != null and not layer.has_method("capture_state"): layer = layer.get_parent()
	return layer.book if layer != null and is_instance_valid(layer.book) else null

# The Book, Section or Segment being played, including editor previews.
func _playing_segment() -> Node:
	var book := _find_book()
	var section = book.get_current_section() if book != null else null
	var segment = section.get_current_segment() if section != null else null
	return segment if segment != null and (book.playing or section.playing or segment.playing) else null
