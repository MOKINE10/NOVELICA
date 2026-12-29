@tool
class_name NovelicaPressButton
extends "res://Runtime/Godot/UI/Kit/InputControl.gd"
## One button for the Wait Input function. Press answers true, Hold a ratio
## from 0 to 1, and Repeat the number of presses.

const Press = preload("res://Core/Interaction/Press.gd")

@export var text := "押す":
	set(value):
		text = value
		_changed()
@export var mode := Press.Mode.PRESS:
	set(value):
		mode = value
		notify_property_list_changed()
		_changed()
## Seconds until a hold is complete.
@export_range(0.1, 10.0, 0.05, "or_greater", "suffix:s") var hold_duration := 1.0:
	set(value):
		hold_duration = value
		_changed()
## Answer with the current ratio when a hold is released early. Otherwise it starts over.
@export var submit_on_release := false:
	set(value):
		submit_on_release = value
		_changed()
## Presses until it answers. 0 counts until the Time Limit of Wait Input.
@export_range(0, 100, 1, "or_greater") var press_count := 10:
	set(value):
		press_count = value
		_changed()

var _press := Press.new()
var _main: Button
var _progress: ProgressBar

func _validate_property(property: Dictionary) -> void:
	super(property)
	if (property.name in ["hold_duration", "submit_on_release"] and mode != Press.Mode.HOLD) or (property.name == "press_count" and mode != Press.Mode.REPEAT):
		property.usage &= ~PROPERTY_USAGE_EDITOR

func _element() -> String: return "Press"
# A hold can end before the button is let go.
func _sounds_on() -> StringName: return &"pressed" if mode == Press.Mode.PRESS else &"button_down"

func _build() -> void:
	_main = _button(text)
	if mode == Press.Mode.PRESS:
		# Answer on a complete click, like the other buttons of the kit.
		_main.pressed.connect(_down)
	else:
		_main.button_down.connect(_down)
		_main.button_up.connect(_up)
	_body.add_child(_main)
	_progress = _bar()
	_show_part(_progress, mode == Press.Mode.HOLD or (mode == Press.Mode.REPEAT and press_count > 0))
	_body.add_child(_progress)
	# A press which has begun goes on, unless it has become another one.
	if [_press.mode, _press.goal, _press.submit_on_release] != [mode, _goal(), submit_on_release]: _reset()

func _goal() -> float: return hold_duration if mode == Press.Mode.HOLD else float(press_count)

func _reset() -> void:
	_press.start(mode, _goal(), submit_on_release)
	_update()

func _down() -> void:
	if Engine.is_editor_hint() and not Links.preview(self): return
	_press.press()
	_update()

func _up() -> void:
	if Engine.is_editor_hint() and not Links.preview(self): return
	_press.release()
	_update()

func _preview_tick(delta: float) -> void: _tick(delta)

func _tick(delta: float) -> void:
	_press.advance(delta)
	_update()

func _update() -> void:
	_progress.value = _press.ratio()
	_main.text = "%s  %d" % [text, _press.value()] if mode == Press.Mode.REPEAT and press_count == 0 else text
	if not _press.done: return
	_send(_press.value())
	# Still there, so it can be pressed again.
	if visible and _press.done: _reset()

func current_value() -> Variant: return _press.value()

func suggestions() -> Array:
	match mode:
		Press.Mode.PRESS: return [{"text": text, "value": true}]
		Press.Mode.HOLD: return [{"text": "100%", "value": 1.0}, {"text": "50%", "value": 0.5}, {"text": "0%", "value": 0.0}]
	return [{"text": str(maxi(1, press_count)), "value": maxi(1, press_count)}, {"text": "0", "value": 0}]

func _focus_target() -> Control: return _main
