@tool
extends "res://Runtime/Godot/UI/Kit/KitControl.gd"
# Base of every element which can answer a Wait Input function. It is visible
# only while a Segment waits for it, and in the editor while nothing is played.

signal submitted(value: Variant)

@export_range(0.0, 2.0, 0.01, "or_greater", "suffix:s") var fade_duration := 0.15
@export_group("Input Panel")
## Inside an Input Panel: the answer is stored as variable_name, together with
## the others, when a button of the Panel submits them.
@export var answer_name := "":
	set(value):
		answer_name = value
		notify_property_list_changed()
		_changed()
## The answers cannot be given while this one is missing.
@export var required := true
@export_group("")

var _open := false
var _hidden_by_author := false
var _tween: Tween
var _timer: ProgressBar

func _validate_property(property: Dictionary) -> void:
	super(property)
	if property.name in ["answer_name", "required"] and not _can_be_held(): property.usage = PROPERTY_USAGE_NONE
	elif property.name == "required" and answer_name.is_empty(): property.usage &= ~PROPERTY_USAGE_EDITOR

# --- As one of several inputs of an Input Panel

func _can_be_held() -> bool: return false

# Whether the Input Panel around it asks for its answer.
func is_held() -> bool:
	if answer_name.is_empty() or not _can_be_held(): return false
	var parent := get_parent()
	while parent != null and not parent.has_method("collected"): parent = parent.get_parent()
	return parent != null

func open_held() -> void:
	_open = true
	_reset()

func close_held() -> void:
	_open = false

# As in FormRules.QUESTION, and the value which goes with it.
func held_question() -> Dictionary: return {"name": answer_name, "required": required}
func held_value() -> Variant: return current_value()

func _ready() -> void:
	super()
	if _timer == null:
		_timer = _bar("timer")
		_timer.hide()
		_outer.add_child(_timer)
		_update_theme()
	_outer.visible = Engine.is_editor_hint() or is_held()

func _rebuild() -> void:
	super()
	if _timer != null: _part(_timer, "timer")
	if not is_held(): return
	# The button of the Panel gives the answer.
	for part in _body.get_children():
		if part.get_meta(PartBox.PART, "") == "submit": part.hide()

func is_open() -> bool:
	return _open

func open() -> void:
	_open = true
	_reset()
	# An element hidden in the scene tree would otherwise leave the story waiting.
	_hidden_by_author = not visible and not Engine.is_editor_hint()
	if _hidden_by_author: show()
	_outer.show()
	if _tween != null: _tween.kill()
	_outer.modulate.a = 1.0
	if Engine.is_editor_hint(): return
	if fade_duration > 0.0:
		_outer.modulate.a = 0.0
		_tween = create_tween()
		_tween.tween_property(_outer, "modulate:a", 1.0, fade_duration)
	_opened()

func close() -> void:
	if not _open: return
	_open = false
	if _tween != null: _tween.kill()
	_outer.modulate.a = 1.0
	_outer.hide()
	_timer.hide()
	if _hidden_by_author: hide()
	_hidden_by_author = false

# Remaining share of the time limit, negative without one.
func show_time(ratio: float) -> void:
	_show_part(_timer, ratio >= 0.0)
	_timer.value = maxf(0.0, ratio)

# What it would answer now, or null when nothing can be answered yet.
func current_value() -> Variant: return null

# Typical answers for the editor, which cannot operate the control itself.
func suggestions() -> Array: return []

func _reset() -> void: pass
func _opened() -> void: pass
func _tick(_delta: float) -> void: pass
func _focus_target() -> Control: return null

func _send(value: Variant) -> void:
	if _open and value != null and not is_held(): submitted.emit(value)

func _process(delta: float) -> void:
	if Engine.is_editor_hint(): _outer.visible = _open or is_held() or _playing_segment() == null
	elif _open: _tick(delta)

# Nothing is focused at first, so a held confirm key cannot answer by accident.
func _unhandled_key_input(event: InputEvent) -> void:
	if not _open or Engine.is_editor_hint() or get_viewport().gui_get_focus_owner() != null: return
	for action in ["ui_left", "ui_right", "ui_up", "ui_down"]:
		if event.is_action_pressed(action) and _focus_target() != null:
			_focus_target().grab_focus()
			get_viewport().set_input_as_handled()
			return

func _problem() -> String: return ""

func _get_configuration_warnings() -> PackedStringArray:
	var problem := _problem()
	return PackedStringArray() if problem.is_empty() else PackedStringArray([problem])
