@tool
class_name NovelicaPanel
extends Control
## Holds other elements and opens and closes with them. Place it under
## UILayer/Root and put the elements below it. The editor always shows it.
const ScreenView = preload("res://Runtime/Godot/Game/ScreenView.gd")
const Styles = preload("res://Runtime/Godot/UI/UiStyles.gd")
const Actions = preload("res://Runtime/Godot/UI/Actions.gd")
const Formula = preload("res://Core/Interaction/Formula.gd")
const AWAY := {"Up": Vector2(0, -1), "Down": Vector2(0, 1), "Left": Vector2(-1, 0), "Right": Vector2(1, 0)}

@export_range(1, 2) var design := 1:
	set(value):
		design = clampi(value, 1, 2)
		if is_node_ready(): _dress()
## Without it only the elements are seen.
@export var background := true:
	set(value):
		background = value
		if is_node_ready(): _dress()
## Clicks beside its elements do not reach what lies behind.
@export var blocks_clicks := true:
	set(value):
		blocks_clicks = value
		if is_node_ready(): _dress()
@export var start_open := false
## Opens by itself while this is true and closes afterwards, for example
## story_paused or messages > 0. Empty leaves it to the actions.
@export var condition := "":
	set(value):
		condition = value
		_formula = null
		update_configuration_warnings()
## The story waits while the player has it open.
@export var pauses_story := true
## Also a click beside it, the cancel key and a right click close it.
@export var closable := true
## Closes by itself after this time without use. 0 leaves it open.
@export_range(0.0, 30.0, 0.1, "or_greater", "suffix:s") var close_after := 0.0
## The way on which it comes and goes. Up comes from above.
@export_enum("None", "Fade", "Up", "Down", "Left", "Right") var motion := "Fade"
@export_range(0.0, 2.0, 0.01, "or_greater", "suffix:s") var duration := 0.2

signal opened
signal closed

var _open := false
var _by_player := false
var _stopped: Node
var _back: Panel
var _tween: Tween
var _home := Vector2.ZERO
var _alpha := 1.0
var _formula: Formula
# One of the pages of an Input Panel, which opens and closes it.
var is_page := false
var _idle := 0.0
# The player holds something inside, such as the knob of a slider.
var _held := false

func design_count() -> int: return 2
func design_name() -> String: return "Panel%d" % design
func takes_focus() -> bool: return true

func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	if _back == null:
		_back = Panel.new()
		_back.show_behind_parent = false
		add_child(_back, false, INTERNAL_MODE_FRONT)
		_back.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
		_back.gui_input.connect(_pressed_back)
		Styles.store().changed.connect(_dress)
	_dress()
	if Engine.is_editor_hint(): return
	_open = _begins_open()
	visible = _open

func _begins_open() -> bool: return start_open

func _dress() -> void:
	Styles.of(self).dress(_back, [design_name(), "panel"], self)
	_back.self_modulate.a = 1.0 if background else 0.0
	_back.mouse_filter = MOUSE_FILTER_STOP if blocks_clicks else MOUSE_FILTER_IGNORE

# A press on the empty part must not read the story on.
func _pressed_back(_event: InputEvent) -> void: pass

func is_open() -> bool: return _open

func open_by_player() -> void:
	if _open: return
	_by_player = true
	_show()
	if pauses_story and _stopped == null:
		var book := _find_book()
		if book != null and book.can_pause():
			_stopped = book
			book.pause()

func close_by_player() -> void:
	if _open: _leave(duration)

func _show() -> void:
	_stop_motion()
	_idle = 0.0
	_held = false
	_open = true
	show()
	if motion != "None" and duration > 0.0 and not Engine.is_editor_hint():
		var away := _away()
		position = _home + away
		if motion == "Fade": modulate.a = 0.0
		_tween = create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		_tween.tween_property(self, "position", _home, duration)
		_tween.tween_property(self, "modulate:a", _alpha, duration)
		_tween.chain().tween_callback(_stop_motion)
	opened.emit()

func _away() -> Vector2:
	if not AWAY.has(motion): return Vector2.ZERO
	var way: Vector2 = AWAY[motion]
	var room := ScreenView.room(self)
	if motion == "Up": return way * (_home.y + size.y)
	if motion == "Down": return way * (room.y - _home.y)
	return way * ((_home.x + size.x) if motion == "Left" else (room.x - _home.x))

func _leave(seconds: float) -> void:
	_stop_motion()
	_open = false
	if get_viewport().gui_get_focus_owner() != null and is_ancestor_of(get_viewport().gui_get_focus_owner()): get_viewport().gui_release_focus()
	if motion == "None" or seconds <= 0.0: hide()
	else:
		_tween = create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
		_tween.tween_property(self, "position", _home + _away(), seconds)
		if motion == "Fade": _tween.tween_property(self, "modulate:a", 0.0, seconds)
		_tween.chain().tween_callback(_gone)
	_by_player = false
	var book := _stopped
	_stopped = null
	if is_instance_valid(book) and book.playing: book.resume()
	closed.emit()

func _gone() -> void:
	hide()
	_stop_motion()

# Back to where the author has put it.
func _stop_motion() -> void:
	if _tween != null:
		_tween.kill()
		_tween = null
		position = _home
		modulate.a = _alpha
	else:
		_home = position
		_alpha = modulate.a

# What the story knows of it. What the player has opened is not part of that.
func story_state() -> Dictionary:
	var moving := _tween != null
	return {"visible": visible and not _by_player and not (moving and not _open), "modulate": [modulate.r, modulate.g, modulate.b, _alpha if moving else modulate.a]}

# Before the story shows its own state, for example after moving to another place.
func leave_player() -> void:
	if _by_player: _leave(0.0)
	elif _tween != null:
		_stop_motion()
		visible = _open

func _process(_delta: float) -> void:
	if Engine.is_editor_hint():
		# Hidden in the preview without changing what is saved.
		RenderingServer.canvas_item_set_visible(get_canvas_item(), visible and _in_preview())
		return
	if _tween == null: _open = visible
	if close_after > 0.0 and _open and _by_player and condition.strip_edges().is_empty():
		_idle = 0.0 if _held else _idle + _delta
		if _idle >= close_after: close_by_player()
	if condition.strip_edges().is_empty(): return
	if _formula == null: _formula = Formula.new(condition)
	var wanted: bool = _formula.matches(Actions.values(self))
	if wanted and not _open:
		_by_player = true
		_show()
	elif not wanted and _open and _by_player: _leave(duration)

# Whether the editor draws it now.
func _in_preview() -> bool: return start_open or _playing_segment() == null

func _is_top() -> bool:
	var game := _find_game()
	var layer := Actions._layer(self)
	var root := Actions.root_of(self)
	if root == null: return true
	# A Panel of a screen counts while that screen is the one on top.
	var on_top: bool = game == null or game.current_screen().is_empty() if layer != null else game == null or game.current_screen() == str(_screen_around().name)
	if game != null and game.has_dialog() or not on_top: return false
	var host: Node = layer.get_node_or_null("NovelicaActionHost") if layer != null else null
	if host != null and host.has_dialog(): return false
	var others := root.find_children("*", "Control", true, false).filter(func(node): return node.has_method("open_by_player") and node._closes())
	return others.is_empty() or others.back() == self

func _screen_around() -> Node:
	var parent := get_parent()
	while parent.get_parent() != null and not parent.has_method("is_screen"): parent = parent.get_parent()
	return parent

# As when the screen around it was opened for the first time.
func begin_again() -> void:
	_leave(0.0)
	visible = start_open
	_open = start_open

func _closes() -> bool: return not is_page and _open and _by_player and closable and condition.strip_edges().is_empty()

# Any use of what lies inside begins the time anew.
func _notice_use(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var inside := get_global_rect().has_point(get_canvas_transform().affine_inverse() * event.position)
		if event.pressed and inside: _held = event.button_index == MOUSE_BUTTON_LEFT or _held
		elif not event.pressed and event.button_index == MOUSE_BUTTON_LEFT: _held = false
		if inside: _idle = 0.0
	elif (event is InputEventKey or event is InputEventJoypadButton) and event.is_pressed():
		var focused := get_viewport().gui_get_focus_owner()
		if focused != null and is_ancestor_of(focused): _idle = 0.0

func _input(event: InputEvent) -> void:
	if Engine.is_editor_hint(): return
	if close_after > 0.0 and _open: _notice_use(event)
	if not _closes(): return
	var press: bool = event is InputEventMouseButton and event.pressed
	var beside: bool = press and event.button_index == MOUSE_BUTTON_LEFT and not get_global_rect().has_point(get_canvas_transform().affine_inverse() * event.position)
	if not (beside or press and event.button_index == MOUSE_BUTTON_RIGHT or event.is_action_pressed("ui_cancel")) or not _is_top(): return
	close_by_player()
	get_viewport().set_input_as_handled()

# Keys begin with the first element which takes them.
func _unhandled_key_input(event: InputEvent) -> void:
	if Engine.is_editor_hint() or not _open or not is_visible_in_tree() or get_viewport().gui_get_focus_owner() != null: return
	for action in ["ui_left", "ui_right", "ui_up", "ui_down", "ui_focus_next"]:
		if not event.is_action_pressed(action): continue
		for control in find_children("*", "Control", true, false):
			if control.focus_mode != FOCUS_ALL or not control.is_visible_in_tree() or control is BaseButton and control.disabled: continue
			control.grab_focus()
			get_viewport().set_input_as_handled()
			return

func _find_game() -> Node:
	var parent := get_parent()
	while parent != null and not parent.has_method("open_screen"): parent = parent.get_parent()
	return parent

func _find_book() -> Node:
	var layer := Actions._layer(self)
	return layer.book if layer != null and is_instance_valid(layer.book) else null

func _playing_segment() -> Node:
	var book := _find_book()
	var section = book.get_current_section() if book != null else null
	var segment = section.get_current_segment() if section != null else null
	return segment if segment != null and (book.playing or section.playing or segment.playing) else null

func _get_configuration_warnings() -> PackedStringArray:
	var problem := "" if condition.strip_edges().is_empty() else Formula.new(condition).error
	return PackedStringArray() if problem.is_empty() else PackedStringArray([problem])
