@tool
extends EditorProperty
# How far the line of the seek bar lies above the window of the text. The UI keeps
# the height of the whole bar, from which the line follows. Also how large the knob
# grows, which has a clearer name here than its property.
var _spin := EditorSpinSlider.new()
var _setting := false

var _zoom := false

func _init(zoom := false) -> void:
	_zoom = zoom
	label = "Line Above Window"
	tooltip_text = "From the upper edge of the text window to the middle of the line."
	_spin.min_value = 0
	_spin.max_value = 100
	_spin.step = 0.5
	_spin.allow_greater = true
	_spin.suffix = "px"
	if zoom:
		label = "Knob Zoom While Held"
		tooltip_text = "1 keeps the size of the knob."
		_spin.min_value = 1
		_spin.max_value = 4
		_spin.step = 0.1
		_spin.allow_greater = false
		_spin.suffix = "x"
	_spin.value_changed.connect(func(value):
		if not _setting: emit_changed(get_edited_property(), value if _zoom else clampf(height_for(value, least()), 8, 1000)))
	add_child(_spin)
	add_focusable(_spin)

# The bar is at least as high as its knob.
func least() -> float:
	var bar: Control = get_edited_object().get_node_or_null("Root/SeekBar")
	if bar == null: return 0.0
	var knob := bar.get_theme_icon("grabber")
	return knob.get_meta("height_before") if knob.has_meta("height_before") else bar.get_combined_minimum_size().y

static func line_of(height: float, high: float) -> float: return height - maxf(height, high) * 0.5
static func height_for(line: float, high: float) -> float: return line * 2.0 if line >= high * 0.5 else line + high * 0.5

func _update_property() -> void:
	_setting = true
	var value: float = get_edited_object().get(get_edited_property())
	_spin.set_value_no_signal(value if _zoom else line_of(value, least()))
	_setting = false
