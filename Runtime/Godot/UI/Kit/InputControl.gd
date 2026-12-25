@tool
extends "res://Runtime/Godot/UI/Kit/KitControl.gd"
# Base of every element which can answer a Wait Input function. It is visible
# only while a Segment waits for it, and in the editor while nothing is played.

signal submitted(value: Variant)

@export_range(0.0, 2.0, 0.01, "or_greater", "suffix:s") var fade_duration := 0.15

var _open := false
var _hidden_by_author := false
var _tween: Tween
var _timer: ProgressBar

func _ready() -> void:
	super()
	if _timer == null:
		_timer = _bar("timer")
		_timer.hide()
		_outer.add_child(_timer)
		_update_theme()
	_outer.visible = Engine.is_editor_hint()

func _rebuild() -> void:
	super()
	if _timer != null: _part(_timer, "timer")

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
	if _open and value != null: submitted.emit(value)

func _process(delta: float) -> void:
	if Engine.is_editor_hint(): _outer.visible = _open or _playing_segment() == null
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
