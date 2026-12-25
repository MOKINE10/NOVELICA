@tool
class_name NovelicaInputPanel
extends "res://Runtime/Godot/UI/Kit/Panel.gd"
## A Panel which answers a Wait Input function: a button inside it with the
## action Submit gives the answer. It is open only while the story waits.

signal submitted(value: Variant)

var _timer: ProgressBar
var _waited := false

func _init() -> void: closable = false

func _validate_property(property: Dictionary) -> void:
	if property.name in ["start_open", "condition", "pauses_story", "closable"]: property.usage = PROPERTY_USAGE_NONE

func _ready() -> void:
	super()
	if _timer != null: return
	_timer = ProgressBar.new()
	_timer.show_percentage = false
	_timer.max_value = 1.0
	_timer.step = 0.0
	_timer.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_timer, false, INTERNAL_MODE_BACK)
	_timer.set_anchors_and_offsets_preset(PRESET_BOTTOM_WIDE)
	_timer.offset_top = 4
	_timer.offset_bottom = 14
	Styles.of(self).dress(_timer, [design_name(), "timer"], self)
	_timer.hide()

func _begins_open() -> bool: return false
func _in_preview() -> bool: return _waited or _playing_segment() == null
func _closes() -> bool: return false

func is_open() -> bool: return _waited

func open() -> void:
	_waited = true
	if Engine.is_editor_hint(): return
	_by_player = true
	_show()

func close() -> void:
	if not _waited: return
	_waited = false
	_timer.hide()
	if not Engine.is_editor_hint() and is_inside_tree(): _leave(duration)

func submit(value: Variant) -> void:
	if _waited: submitted.emit(value)

func show_time(ratio: float) -> void:
	_timer.visible = ratio >= 0.0
	_timer.value = maxf(0.0, ratio)

func current_value() -> Variant: return null

# The answers which its buttons can give.
func suggestions() -> Array:
	var result := []
	for node in find_children("*", "Control", true, false):
		if not node.has_method("submits"): continue
		for value in node.submits(): result.append({"text": node.text, "value": value})
	return result

func _get_configuration_warnings() -> PackedStringArray:
	return PackedStringArray(["Add a Button with the action Submit below it."]) if suggestions().is_empty() else PackedStringArray()
