@tool
class_name NovelicaPanel
extends Control
## Holds other elements and opens and closes with them. Place it under
## UI/Root and put the elements below it.
const ScreenView = preload("res://Runtime/Godot/Game/ScreenView.gd")
const Styles = preload("res://Runtime/Godot/UI/UiStyles.gd")
const Actions = preload("res://Runtime/Godot/UI/Actions.gd")
const Links = preload("res://Runtime/Godot/UI/Links.gd")
const Shown = preload("res://Runtime/Godot/UI/Shown.gd")
const AWAY := {"Up": Vector2(0, -1), "Down": Vector2(0, 1), "Left": Vector2(-1, 0), "Right": Vector2(1, 0)}

# Which of the styles it has, and what it has otherwise. As in KitControl.gd.
@export_storage var design := 1:
	set(value):
		design = clampi(value, 1, 2)
		if is_node_ready(): _dress()
@export_storage var changes := {}:
	set(value):
		changes = value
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
# Only in scenes of ui_version 1, until UiUpgrade.gd has read them.
@export_storage var condition := ""
@export_storage var pauses_story := true
## Also a click beside it, the cancel key and a right click close it.
@export var closable := true
## Closes by itself after this time without use. 0 leaves it open.
@export_range(0.0, 30.0, 0.1, "or_greater", "suffix:s") var close_after := 0.0
## The way on which it comes and goes. Up comes from above.
@export_enum("None", "Fade", "Up", "Down", "Left", "Right") var motion := "Fade"
@export_range(0.0, 2.0, 0.01, "or_greater", "suffix:s") var duration := 0.2

# What happens when this Panel tells something, as Links.gd describes.
@export_storage var events := {}

signal opened
signal closed
signal hovered
signal unhovered

## Whether it is shown. The box in the Inspector says with what the game begins,
## and a script can read and change it at any time.
var is_shown: bool:
	get: return Shown.of(self)
	set(value): Shown.put(self, value)
signal shown_changed(value: bool)

var _open := false:
	set(value):
		if _open == value: return
		_open = value
		if is_node_ready(): Links.tell(self, "shown_changed", value, _tells_at_once)
var _by_player := false
var _tells_at_once := false
var _back: Panel
var _tween: Tween
var _home := Vector2.ZERO
var _alpha := 1.0
# One of the pages of an Input Panel, which opens and closes it.
var is_page := false
var _idle := 0.0
# The player holds something inside, such as the knob of a slider.
var _held := false

func design_count() -> int: return 2
func design_name() -> String: return "Panel%d" % design
func can_be_none() -> bool: return false
func _style() -> Styles: return Styles.of(self).with(design_name(), changes)
func takes_focus() -> bool: return true

# Chosen as Is Shown.
func _validate_property(property: Dictionary) -> void:
	if property.name == "start_open": property.usage &= ~PROPERTY_USAGE_EDITOR

func starts_by() -> StringName: return &"start_open"
func shown_now() -> bool: return _open if _tween != null else visible

func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	if _back == null:
		_back = Panel.new()
		_back.show_behind_parent = false
		add_child(_back, false, INTERNAL_MODE_FRONT)
		_back.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
		_back.gui_input.connect(_pressed_back)
		Styles.store().changed.connect(_restyle)
		if not Engine.is_editor_hint():
			mouse_entered.connect(func(): Links.tell(self, "hovered"))
			mouse_exited.connect(func(): Links.tell(self, "unhovered"))
	_dress()
	if Engine.is_editor_hint(): return
	_open = start_open
	visible = _open

func _restyle() -> void:
	if Styles.concerns(design_name()): _dress()

func _dress() -> void:
	_style().dress(_back, [design_name(), "panel"], self)
	_back.self_modulate.a = 1.0 if background else 0.0
	_back.mouse_filter = MOUSE_FILTER_STOP if blocks_clicks else MOUSE_FILTER_IGNORE

# A press on the empty part must not read the story on.
func _pressed_back(_event: InputEvent) -> void: pass

func is_open() -> bool: return shown_now()

func appear(value: bool) -> void:
	if not value: _leave(duration)
	else:
		_by_player = false
		_show()

# at_once: without its motion, when a place in the story begins with it.
func open_by_player(at_once := false) -> void:
	if _open: return
	_by_player = true
	_tells_at_once = at_once
	_show()
	_tells_at_once = false
	if at_once: _stop_motion()

func close_by_player(at_once := false) -> void:
	if _open: _leave(0.0 if at_once else duration)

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
	if Engine.is_editor_hint() or motion == "None" or seconds <= 0.0: hide()
	else:
		_tween = create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
		_tween.tween_property(self, "position", _home + _away(), seconds)
		if motion == "Fade": _tween.tween_property(self, "modulate:a", 0.0, seconds)
		_tween.chain().tween_callback(_gone)
	_by_player = false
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

# Restoring a story must notify links in the same scope, before the next frame.
func sync_shown() -> void:
	if _tween == null and (not Engine.is_editor_hint() or Links.preview(self)): _open = visible

func _process(_delta: float) -> void:
	if Engine.is_editor_hint() and not Links.preview(self): return
	sync_shown()
	if close_after > 0.0 and _open and _by_player:
		_idle = 0.0 if _held else _idle + _delta
		if _idle >= close_after: close_by_player()

func _is_top() -> bool:
	var game := _find_game()
	var layer := Actions.layer_of(self)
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

func _closes() -> bool: return not is_page and _open and _by_player and closable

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

func _find_book() -> Node: return Actions.book_of(self)

func _playing_segment() -> Node:
	var book := _find_book()
	var section = book.get_current_section() if book != null else null
	var segment = section.get_shown_segment() if section != null else null
	return segment if segment != null and (book.playing or section.playing or segment.playing) else null
