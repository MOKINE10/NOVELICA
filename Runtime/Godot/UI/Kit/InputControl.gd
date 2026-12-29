@tool
extends "res://Runtime/Godot/UI/Kit/KitControl.gd"
# Base of every element which takes an input. It can be used whenever it is
# shown, keeps its value, and tells with submitted that the player has decided.
# It does not know who uses it: Wait Input shows it, waits and hides it again.

signal submitted(value: Variant)
## value is what the player has entered now, or null while it cannot be an answer.
signal value_changed(value: Variant)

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

## What the player has entered so far, or null when it cannot be an answer yet.
var value: Variant:
	get: return current_value()
	set(next): set_value(next)

# Shown before anybody asks for it. Chosen as Is Shown.
@export_storage var start_open := false
var _in_sight := false
var _tween: Tween
var _timer: ProgressBar
# What has been told last.
var _told: Variant
var _tells := false
var value_link := Links.Pending.new()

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
	if Engine.is_editor_hint(): return
	if not is_held(): visible = get(starts_by())
	_in_sight = is_visible_in_tree()
	if _in_sight: _came.call_deferred()

func _notification(what: int) -> void:
	if what != NOTIFICATION_VISIBILITY_CHANGED or not is_node_ready() or Engine.is_editor_hint() or is_visible_in_tree() == _in_sight: return
	_in_sight = not _in_sight
	if _in_sight: _came()
	else: _went()

func _rebuild() -> void:
	super()
	if _timer != null: _part(_timer, "timer")
	if not is_held(): return
	# The button of the Panel gives the answer.
	for part in _body.get_children():
		if part.get_meta(PartBox.PART, "") == "submit": part.hide()

func is_open() -> bool: return visible

func starts_by() -> StringName: return &"" if is_held() else &"start_open"

func appear(value: bool) -> void:
	if _tween != null: _tween.kill()
	_outer.modulate.a = 1.0
	visible = value
	if not value or fade_duration <= 0.0: return
	_outer.modulate.a = 0.0
	_tween = create_tween()
	_tween.tween_property(_outer, "modulate:a", 1.0, fade_duration)

# As when the screen around it was opened for the first time.
func begin_again() -> void:
	if is_held(): return
	visible = get(starts_by())
	reset()
	forget_told()

# Empty again, as at first.
func reset() -> void:
	_reset()
	if is_node_ready(): Links.remember(value_link, current_value())

# Remaining share of the time limit, negative without one.
func show_time(ratio: float) -> void:
	_show_part(_timer, ratio >= 0.0)
	_timer.value = maxf(0.0, ratio)

# What it would answer now, or null when nothing can be answered yet.
func current_value() -> Variant: return null

# Typical answers for the editor, which cannot operate the control itself.
func suggestions() -> Array: return []

# Another value from outside. Which ones it takes depends on the element.
func set_value(_next: Variant) -> void: push_warning("%s decides its value by itself." % name)

func _reset() -> void: pass
# It is seen again, or no longer.
func _came() -> void: pass
func _went() -> void: pass
# Whoever waits for the answer lets the player begin at once.
func take_focus() -> void: pass
func _tick(_delta: float) -> void: pass
func _focus_target() -> Control: return null

func _send(answer: Variant) -> void:
	if answer != null and not is_held(): Links.tell(self, "submitted", answer)

func _process(delta: float) -> void:
	if Engine.is_editor_hint():
		if not Links.preview(self): return
		if is_visible_in_tree() and not Links.Actions.layer_of(self).story_paused(): _preview_tick(delta)
	elif is_visible_in_tree(): _tick(delta)
	if value_link.depth > 0: Links.report(value_link, current_value(), _notice_value)
	else: _notice_value()

func _preview_tick(_delta: float) -> void: pass

# Once in a frame, whoever has changed it. So links which lead to each other
# come to rest as soon as nothing changes any more.
func _notice_value() -> void:
	var now: Variant = current_value()
	var before: Variant = _told
	if _tells and Rules.same(before, now): return
	_told = now
	# At first there is nothing which could have changed.
	if not _tells:
		_tells = true
		return
	_value_changed(before, now)

# What it has now is where it begins, and no change.
func forget_told() -> void: _tells = false

func _value_changed(_before: Variant, now: Variant) -> void: Links.tell(self, "value_changed", now)

# Nothing is focused at first, so a held confirm key cannot answer by accident.
func _unhandled_key_input(event: InputEvent) -> void:
	if Engine.is_editor_hint() or not is_visible_in_tree() or get_viewport().gui_get_focus_owner() != null: return
	for action in ["ui_left", "ui_right", "ui_up", "ui_down"]:
		if event.is_action_pressed(action) and _focus_target() != null:
			_focus_target().grab_focus()
			get_viewport().set_input_as_handled()
			return

func _problem() -> String: return ""

func _get_configuration_warnings() -> PackedStringArray:
	var problem := _problem()
	return PackedStringArray() if problem.is_empty() else PackedStringArray([problem])
