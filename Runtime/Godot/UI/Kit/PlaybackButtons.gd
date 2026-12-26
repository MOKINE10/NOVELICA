@tool
class_name NovelicaPlaybackButtons
extends "res://Runtime/Godot/UI/Kit/KitControl.gd"
## Buttons for the player: previous Segment, restart, pause and next Segment.
## Moving stays within the current Section and always continues playback.

@export var previous_text := "≪":
	set(value):
		previous_text = value
		_changed()
@export var restart_text := "Again":
	set(value):
		restart_text = value
		_changed()
@export var pause_text := "一時停止":
	set(value):
		pause_text = value
		_changed()
@export var resume_text := "再開":
	set(value):
		resume_text = value
		_changed()
@export var next_text := "≫":
	set(value):
		next_text = value
		_changed()
## Leave out the buttons to move between Segments.
@export var pause_only := false:
	set(value):
		pause_only = value
		_changed()

var _previous: Button
var _restart: Button
var _pause: Button
var _next: Button
var _looks_paused := false

func _element() -> String: return "PlaybackButtons"

func _build() -> void:
	_previous = _operation("previous", previous_text, func(book): book.previous_segment())
	_restart = _operation("restart", restart_text, func(book): book.restart_segment())
	_pause = _operation("pause", pause_text, func(book): book.resume() if book.paused else book.pause())
	_next = _operation("next", next_text, func(book): book.next_segment())
	_looks_paused = false
	for button in [_previous, _restart, _next]: _show_part(button, not pause_only)

func _operation(part: String, text: String, action: Callable) -> Button:
	var button := _button(text, part)
	if not _designed(): button.autowrap_mode = TextServer.AUTOWRAP_OFF
	# With focus, the confirm key would press it again instead of reading on.
	button.focus_mode = FOCUS_NONE
	button.pressed.connect(func():
		var book := _find_book()
		if book != null: action.call(book))
	_body.add_child(button)
	return button

func _process(_delta: float) -> void:
	if Engine.is_editor_hint(): return
	var book := _find_book()
	if book == null: return
	_previous.disabled = not book.can_move(-1)
	_restart.disabled = not book.can_move(0)
	_next.disabled = not book.can_move(1)
	_pause.disabled = not book.playing
	var text: String = resume_text if book.paused else pause_text
	if _pause.text != text: _pause.text = text
	if book.paused != _looks_paused: _look_paused(book.paused)

# The design may name another button for the time while the story stands still.
func _look_paused(value: bool) -> void:
	_looks_paused = value
	if not _frame.pause.has("paused_design"): return
	_look(_pause, ["Button%d" % _frame.pause.paused_design, "button"] if value else _frame.pause.drawn)
	_styles.dress(_pause, _styled[_pause], self)
