@tool
class_name NovelicaUI
extends CanvasLayer
## The UI which lies over a Book. Its elements stand below Root. Each of them is
## complete in itself: the story, a button or a script shows it and uses it.
const TextLayout = preload("res://Core/Layout/TextLayout.gd")
const LayoutData = preload("res://Runtime/Godot/Display/LayoutData.gd")
const CoreData = preload("res://Runtime/Godot/Block/CoreData.gd")
const SeekModel = preload("res://Core/UI/SeekPreview.gd")
const SeekPreview = preload("res://Runtime/Godot/UI/SeekPreview.gd")
const SeekKnob = preload("res://Runtime/Godot/UI/SeekKnob.gd")
const Styles = preload("res://Runtime/Godot/UI/UiStyles.gd")
const UiState = preload("res://Core/UI/UiState.gd")
const ScreenView = preload("res://Runtime/Godot/Game/ScreenView.gd")
const Places = preload("res://Runtime/Godot/UI/UiPlaces.gd")
const Toast = preload("res://Runtime/Godot/UI/Kit/Toast.gd")
const Opacity = preload("res://Runtime/Godot/UI/Opacity.gd")
const Shown = preload("res://Runtime/Godot/UI/Shown.gd")
const Command = preload("res://Core/UI/UiCommand.gd")
const Links = preload("res://Runtime/Godot/UI/Links.gd")
const Legacy = preload("res://Runtime/Godot/UI/Legacy.gd")
const GrabSlider = preload("res://Runtime/Godot/UI/GrabSlider.gd")

## The story begins, or goes on from another place.
signal started
## The player has stopped the story, or lets it go on.
signal pause_changed(value: bool)
## Any variable has another value now.
signal variables_changed

@export var follow_text_window := true
@export var text_window_label: String = ""
@export_range(8,100,1) var seek_bar_height := 24.0
# Which of the styles the seek bar has, and what it has otherwise. Look of the
# seek bar shows both.
@export_storage var seek_bar_design := 1:
	set(value):
		seek_bar_design = clampi(value, 1, 2)
		_restyle_bar()
@export_storage var seek_bar_changes := {}:
	set(value):
		seek_bar_changes = value
		_restyle_bar()
## Shows the destination while the seek bar is dragged, and its number
## for a moment after moving.
@export var seek_preview := true
## The number moves with the knob, or stands large in the middle of the screen
## while the bar is dragged.
@export_enum("Knob", "Center") var seek_number_place := "Knob"
## The picture and the chapter move with the knob, or stay in the corner.
@export_enum("Knob", "Top Left") var seek_picture_place := "Knob"
@export_range(80,960,1,"suffix:px") var seek_preview_width := 320.0
## How large the knob grows while the seek bar is dragged. 1 keeps its size.
@export_range(1.0,4.0,0.1,"suffix:x") var seek_knob_zoom := 1.0
## The height which takes presses, around the middle of the seek bar. It can be more
## than one sees, for fingers on small screens. 0 is only what one sees.
@export_range(0.0,200.0,1.0,"or_greater","suffix:px") var seek_grab_height := 96.0:
	set(value):
		seek_grab_height = value
		_update_grab()
# What happens when the UI tells something, as Links.gd describes.
@export_storage var events := {}
var book: Control
# Only the disposable layer made by the editor Controller has a scope.
# The original layer stays in the scene for BookText and scene saves.
var preview_scope: Node
var preview_paused := false
# Segment-only playback selects by authored index, outside Section playback.
var preview_routes: RefCounted

func story_paused() -> bool:
	return preview_paused or book.paused

func in_controller() -> bool:
	return Engine.is_editor_hint() and is_instance_valid(preview_scope) and preview_scope.playing

func story_variables() -> Dictionary:
	return preview_scope.variables if in_controller() else book.variables

var _dragging := false
var _requested := -1
# Seconds since the player has moved, negative when it is long ago.
var _moved := -1.0
var _moved_to := 0
var _preview: SeekPreview
var _knob: SeekKnob
var _state := UiState.new()
var _direct_tokens := {}
var _save_depth := 0
var _styled := false
# What ScreenView.bind has found, or null.
var _bound: Variant = null
# {element: whether it was shown before a function of the story took it}
var _lent := {}
# Those which become empty as soon as they are gone.
var _leaving := {}
# While something plays in the editor: {element: whether its eye was open}
var _eyes := {}
var _saved := {}
# {element: {property: value}} before links have changed it.
var firsts := {}
var variable_link := Links.Pending.new()
var _pause_link := Links.Pending.new()
# What has been told last, or null at a new place.
var _paused: Variant
var _variables: Variant
@onready var ui_root: Control = $Root
@onready var seek_bar: HSlider = $Root/SeekBar

func _enter_tree() -> void: Legacy.upgrade(get_node_or_null("Root"), self, false)

func _ready() -> void:
	layer = 128
	# One discrete interval per Segment; the right edge represents completion.
	if not Engine.is_editor_hint() and seek_bar.get_script() == null: seek_bar.set_script(GrabSlider)
	_update_grab()
	seek_bar.min_value = 0.0
	seek_bar.step = 1.0
	seek_bar.drag_started.connect(func(): _dragging=true)
	seek_bar.drag_ended.connect(func(_changed: bool):
		_dragging=false
		_request_seek(seek_bar.value))
	Styles.store().changed.connect(func(): if Styles.concerns("SeekBar%d" % seek_bar_design): _update_style())
	_update_style()
	if Engine.is_editor_hint() and preview_scope == null:
		Shown.watch(ui_root)
		get_tree().node_added.connect(_added)
	if Engine.is_editor_hint() and preview_scope != null:
		ScreenView.shared().changed.connect(follow_preview)
		follow_preview()
	if not Engine.is_editor_hint():
		if ScreenView.shared().active: _follow_screen()
		else: ScreenView.shared().changed.connect(_follow_screen, CONNECT_ONE_SHOT)
	seek_bar.value_changed.connect(func(value: float):
		if not _dragging: _request_seek(value))

func _update_grab() -> void:
	if seek_bar != null and seek_bar.get_script() == GrabSlider: seek_bar.grab = seek_grab_height

# Only a game which fits into its window moves anything here. The places in the
# scene stay those of the author.
func _follow_screen() -> void:
	var view := ScreenView.shared()
	if Engine.is_editor_hint() or not view.active: return
	# The sizes are known after the first layout.
	await get_tree().process_frame
	if _bound != null or not is_inside_tree(): return
	var window := _text_window()
	_bind(window)
	view.hold(self, ui_root, func(): return view.scale_for(_bound, view.story.area), true)

func _bind(window: Array) -> void:
	var view := ScreenView.shared()
	_bound = ScreenView.bind(ui_root, window, view.story_base())
	if not window.is_empty(): _bound.append({"rect": window[0], "share": ScreenView.Fit.anchor(window[0], window[1], [], ScreenView._pair(view.story_base()))})

# The same in the editor, for a screen of another shape inside of the Book. Only a
# copy which is thrown away later moves, never the elements of the scene.
func follow_preview() -> void:
	var view := ScreenView.shared()
	if preview_scope == null or not is_inside_tree(): return
	if view.preview == Vector2.ZERO:
		if _bound == null: return
		_bound = null
		view.set_elements(0.0)
		transform = Transform2D.IDENTITY
		ui_root.clip_contents = false
		ui_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		return
	if _bound == null:
		await get_tree().process_frame
		if _bound != null or not is_inside_tree() or not is_instance_valid(book) or view.preview == Vector2.ZERO: return
		_bind(_text_window())
	var scale_of: float = view.scale_for(_bound, view.preview)
	var place: Rect2 = view.preview_rect(book.size)
	var whole: float = place.size.x / view.preview.x * scale_of
	transform = Transform2D(0.0, Vector2(whole, whole), 0.0, place.position)
	ui_root.clip_contents = true
	ui_root.set_anchors_preset(Control.PRESET_TOP_LEFT)
	ui_root.position = Vector2.ZERO
	ui_root.size = view.preview / scale_of

func _added(node: Node) -> void:
	if node is Control and is_instance_valid(ui_root) and ui_root.is_ancestor_of(node): Shown.watch_new.call_deferred(ui_root.get_instance_id(), node.get_instance_id())

func _exit_tree() -> void:
	if get_tree().node_added.is_connected(_added): get_tree().node_added.disconnect(_added)
	if _bound != null: ScreenView.shared().set_elements(0.0)

# The place of the first text window of the Book.
func _text_window() -> Array:
	if not is_instance_valid(book): return []
	for section in book.get_sections():
		for segment in section.get_segments():
			for block in segment.get_blocks():
				for entry in block.objects:
					if entry == null or entry.kind != "main_text" or not text_window_label.is_empty() and entry.display_name != text_window_label: continue
					return [[entry.window_position.x, entry.window_position.y, entry.window_size.x, entry.window_size.y], entry.window_reference.to_snake_case()]
	return []

func _request_seek(value: float) -> void:
	if not is_instance_valid(book): return
	var section = book.get_current_section()
	var count: int = section.seek_count() if section != null else 0
	if count == 0: return
	_requested = clampi(roundi(value), 0, count - 1)
	call_deferred("_seek")

func _show_knob(delta: float) -> void:
	if Engine.is_editor_hint() or seek_knob_zoom <= 1.0 or _knob == null and not _dragging: return
	if _knob == null:
		_knob = SeekKnob.new()
		_knob.styles = seek_style()
		# Behind the preview, which is made after it.
		ui_root.add_child(_knob, false, Node.INTERNAL_MODE_BACK)
		if _preview != null:
			for item in [_preview.center_number, _preview, _preview.tag]: item.move_to_front()
	var section = book.get_current_section()
	var count: int = section.seek_count() if section != null else 0
	_knob.follow(seek_bar, _dragging, seek_knob_zoom, seek_bar.value / count if count > 0 else -1.0, ["SeekBar%d" % seek_bar_design, "bar"] if _styled else [], delta)

func _show_preview(delta: float) -> void:
	if Engine.is_editor_hint(): return
	var section = book.get_current_section()
	var count: int = section.seek_count() if section != null else 0
	var moved := 0.0
	if _moved >= 0.0:
		moved = 0.0 if _dragging else SeekModel.strength(_moved)
		_moved = _moved + delta if moved > 0.0 else -1.0
	if not (seek_preview and count > 0 and seek_bar.is_visible_in_tree() and (_dragging or moved > 0.0)):
		if _preview != null and _preview.is_shown(): _preview.close()
		return
	if _preview == null:
		_preview = SeekPreview.new()
		# The number lies behind the picture.
		ui_root.add_child(_preview.center_number, false, Node.INTERNAL_MODE_BACK)
		ui_root.add_child(_preview, false, Node.INTERNAL_MODE_BACK)
		ui_root.add_child(_preview.tag, false, Node.INTERNAL_MODE_BACK)
	_preview.number_place = seek_number_place
	_preview.knob_zoom = _knob.current() if _knob != null else 1.0
	_preview.picture_place = seek_picture_place
	if _dragging:
		_preview.show_at(seek_bar, clampi(roundi(seek_bar.value), 0, count - 1), book, seek_preview_width, delta)
	else:
		_preview.close()
		_preview.show_moved(seek_bar, mini(_moved_to, count - 1), book, moved)

# Tells for a moment where the player has moved to.
func show_moved() -> void:
	var section = book.get_current_section()
	if section == null or section.current_index < 0 or section.current_index >= section.routes.positions.size(): return
	_moved = 0.0
	_moved_to = section.routes.positions[section.current_index]

func is_seeking() -> bool:
	return _dragging

func _seek() -> void:
	if _requested < 0 or not is_instance_valid(book): return
	var index := _requested
	_requested = -1
	if book.seek_segment(index): show_moved()
	else: _sync_bar()

func resolve(command: Resource) -> Control:
	return _target(CoreData.command_data(command))

func _target(data: Dictionary) -> Control:
	if data.target_id.is_empty(): return null
	var node := ui_root.get_node_or_null(NodePath(data.get("lookup", data.target_id)))
	if node is Control and (node == ui_root or ui_root.is_ancestor_of(node)): return node
	return null

# --- Whether an element is shown

func element(path: String) -> Control:
	return _target({"target_id": path})

func is_shown(path: String) -> bool:
	var target := element(path)
	return target != null and Shown.of(target)

# fade: seconds for fading in or out.
func set_shown(path: String, value: bool, fade := 0.0) -> void:
	var target := element(path)
	if target == null: push_warning("There is no element %s under UI/Root." % path)
	else: Shown.put(target, value, fade)

# A script does the same as the UI Controls of a Block: moving to another place
# puts it back. Before the story begins, it decides how the story begins.
func change_shown(target: Control, value: bool, fade := 0.0) -> void:
	if _lent.has(target) or not _plays() or not ui_root.is_ancestor_of(target):
		Shown.apply(target, value)
		return
	var id := str(ui_root.get_path_to(target))
	var action: int = (Command.Action.FADE_IN if value else Command.Action.FADE_OUT) if fade > 0.0 else Command.Action.SHOW if value else Command.Action.HIDE
	var data := {"target_id": id, "action": action, "fade_duration": fade}
	if fade > 0.0:
		var token := begin_data(data)
		create_tween().tween_method(func(elapsed): step_data(data, token, elapsed), 0.0, fade, fade)
		return
	_state.observe(id, _read(target))
	_state.begin(data)
	_take_over(target)
	if value and not Shown.now(target): target.modulate.a = Opacity.drawn(target, 1.0)
	Shown.apply(target, value)

# A function of the story uses an element, and gives it back as it was.
func lend(target: Control) -> void:
	if _lent.has(target): return
	_begin_preview()
	_empty(target)
	_lent[target] = Shown.now(target)
	# A Section reset can close the pages while their parent stays hidden.
	# Opening the disposable panel must restore its current page like the game.
	if in_controller() and target is NovelicaInputPanel and not target.visible:
		target.appear(true)
	else: Shown.apply(target, true)
	if target.has_method("take_focus") and not Engine.is_editor_hint(): target.take_focus()

func take_back(target: Control) -> void:
	if not _lent.has(target): return
	var before: bool = _lent[target]
	_lent.erase(target)
	if target.has_method("show_time"): target.show_time(-1.0)
	if target.is_inside_tree(): Shown.apply(target, before)
	else: target.visible = before
	if before: return
	# First out of sight, then empty.
	_leaving[target] = true
	if target.visible: target.visibility_changed.connect(_empty.bind(target), CONNECT_ONE_SHOT)
	else: _empty(target)

func _empty(target: Control) -> void:
	if target.visibility_changed.is_connected(_empty.bind(target)): target.visibility_changed.disconnect(_empty.bind(target))
	if not _leaving.erase(target) or not target.has_method("reset"): return
	target.reset()
	if target.has_method("forget_told"): target.forget_told()

# --- What plays in the editor begins like the game, whatever the eyes say.

func _plays() -> bool:
	if not is_instance_valid(book): return false
	var section = book.get_current_section()
	var segment = section.get_current_segment() if section != null else null
	var block = segment.get_current_block() if segment != null else null
	return book.playing or section != null and section.playing or segment != null and segment.playing or block != null and block.playing

func _begin_preview() -> void:
	if preview_scope != null or not Engine.is_editor_hint() or not _eyes.is_empty() or not _plays(): return
	_eyes = Shown.eyes(ui_root)
	Shown.show_authored(ui_root)

func _end_preview() -> void:
	if _eyes.is_empty() or _plays(): return
	_sync_controls()
	_state.reset()
	_apply_state(_state.capture())
	Shown.look(_eyes)
	_eyes = {}

func _read(target: Control) -> Dictionary:
	var result: Dictionary = target.story_state() if target.has_method("story_state") else _look_of(target)
	result.modulate[3] = Opacity.read(target, result.modulate[3])
	# What a function has taken for a moment is not a state of the story.
	if _lent.has(target): result.visible = _lent[target]
	# Neither is what links have done.
	elif firsts.get(target, {}).has("visible"): result.visible = firsts[target].visible
	return result

func _look_of(target: Control) -> Dictionary:
	var color := target.modulate
	return {"visible": target.visible, "modulate": [color.r, color.g, color.b, color.a]}

func _apply(target: Control, value: Dictionary) -> void:
	if target.has_method("leave_player"): target.leave_player()
	var color: Array = value.modulate
	target.visible = value.visible
	if target.has_method("sync_shown"): target.sync_shown()
	target.modulate = Color(color[0], color[1], color[2], Opacity.drawn(target, color[3]))

func begin_data(data: Dictionary) -> int:
	var target := _target(data)
	if target == null: return 0
	_begin_preview()
	# Canonicalize aliases (including native scene-unique paths) by actual target.
	var id := str(ui_root.get_path_to(target))
	_state.observe(id, _read(target))
	if id != data.target_id: data = data.merged({"target_id": id}, true)
	var token := _state.begin(data)
	_take_over(target)
	_apply(target, _state.value(id))
	return token

# From now on the story says whether it is shown.
func _take_over(target: Control) -> void:
	if firsts.has(target): firsts[target].erase("visible")

func step_data(data: Dictionary, token: int, elapsed: float) -> void:
	if token == 0: return
	var target := _target(data)
	if target == null: return
	var id := str(ui_root.get_path_to(target))
	if not _state.step(id, token, elapsed): return
	var value := _state.value(id)
	target.modulate.a = Opacity.drawn(target, value.modulate[3])
	if not value.visible:
		target.hide()
		if target.has_method("sync_shown"): target.sync_shown()

# Compatibility for direct authoring calls. Playback uses only values and tokens.
func begin_command(command: Resource) -> void:
	var data := CoreData.command_data(command)
	var token := begin_data(data)
	if token != 0:
		_direct_tokens[data.target_id] = {"owner": command.get_instance_id(), "token": token}

func step_command(command: Resource, elapsed: float) -> void:
	var data := CoreData.command_data(command)
	var direct: Dictionary = _direct_tokens.get(data.target_id, {})
	if direct.get("owner") == command.get_instance_id(): step_data(data, direct.token, elapsed)

func _sync_controls() -> void:
	var snapshot := {}
	_capture_controls(ui_root, snapshot)
	_state.sync(snapshot)

func _capture_controls(node: Node, snapshot: Dictionary) -> void:
	if node is Control: snapshot[str(ui_root.get_path_to(node))] = _read(node)
	for child in node.get_children(): _capture_controls(child, snapshot)

func _apply_state(snapshot: Dictionary) -> void:
	Links.rebuild(_restore_controls.bind(snapshot))

func _restore_controls(snapshot: Dictionary) -> void:
	for id in snapshot:
		var target := ui_root.get_node_or_null(NodePath(id))
		if not target is Control: continue
		if _lent.has(target): _lent[target] = snapshot[id].visible
		else: _apply(target, snapshot[id])

# How many texts the Logs of this UI want to show. 0 without one.
func log_size() -> int:
	return ui_root.find_children("*", "", true, false).filter(func(node): return node is NovelicaLog).reduce(func(most, node): return maxi(most, node.max_entries), 0)

func capture_state() -> Dictionary:
	_sync_controls()
	return _state.capture()

# A short message, at the Toast with this path or at the first one. Without one
# it appears at the upper right.
func show_toast(text: String, path := "") -> void:
	if (Engine.is_editor_hint() and not in_controller()) or text.strip_edges().is_empty(): return
	var place: Node = ui_root.get_node_or_null(NodePath(path)) if not path.is_empty() else null
	if place == null or not place.has_method("show_toast"):
		var found := ui_root.find_children("*", "Control", true, false).filter(func(node): return node.has_method("show_toast"))
		place = found[0] if not found.is_empty() else null
	if place == null:
		place = Toast.new()
		place.name = "NovelicaToasts"
		ui_root.add_child(place, false, Node.INTERNAL_MODE_BACK)
		place.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 40)
	place.show_toast(text)

# Messages belong to the place where they came.
func clear_toasts() -> void:
	for node in ui_root.find_children("*", "Control", true, false) + ui_root.get_children(true):
		if node.has_method("show_toast"): node.clear()

# Another place in the story: links begin again from what is there.
func _new_place() -> void:
	_direct_tokens.clear()
	variable_link = Links.Pending.new()
	_pause_link = Links.Pending.new()
	Links.rebuild(Links.restore.bind(self))
	_paused = null

func notice_pause(value: bool) -> void:
	Links.remember(_pause_link, value)

func _tell_events() -> void:
	if Engine.is_editor_hint() and not in_controller(): return
	var new_place := _paused == null
	if new_place: Links.tell(self, "started", null, true)
	if new_place or _paused != story_paused():
		_paused = story_paused()
		Links.report(_pause_link, _paused, Links.tell.bind(self, "pause_changed", _paused, new_place))
	if new_place or _variables != story_variables():
		_variables = story_variables().duplicate(true)
		Links.report(variable_link, _variables, Links.tell.bind(self, "variables_changed", null, new_place))
	if new_place: Links.settle(ui_root)

func restore_state(snapshot: Dictionary) -> void:
	_new_place()
	_sync_controls()
	_state.restore(snapshot)
	_apply_state(_state.capture())

func reset_state() -> void:
	_begin_preview()
	clear_toasts()
	_new_place()
	_sync_controls()
	_state.reset()
	_apply_state(_state.capture())
	_end_preview()

func mark_section() -> void:
	_sync_controls()
	_state.mark_section()

func section_changes() -> Dictionary:
	return _state.section_changes()

func rewind_section() -> void:
	clear_toasts()
	_new_place()
	_sync_controls()
	_state.rewind_section()
	_apply_state(_state.capture())

func _notification(what: int) -> void:
	if preview_scope != null: return
	if is_node_ready() and _save_depth == 0:
		if what == NOTIFICATION_EDITOR_PRE_SAVE: _clear_style()
		elif what == NOTIFICATION_EDITOR_POST_SAVE: _update_style()
	if not Engine.is_editor_hint(): return
	if what == NOTIFICATION_EDITOR_PRE_SAVE and is_node_ready():
		# A native scene save can also pack UI.tscn for Book TXT sync.
		# Only the outer pair may capture and restore the live preview.
		_save_depth += 1
		if _save_depth > 1: return
		_sync_controls()
		_apply_state(_state.authored())
		_saved = Shown.before_save(ui_root)
		_save_bar()
	elif what == NOTIFICATION_EDITOR_POST_SAVE and _save_depth > 0:
		_save_depth -= 1
		if _save_depth == 0:
			Shown.after_save(_saved)
			_saved = {}
			_apply_state(_state.capture())
			_update_style()
			_process(0.0)

func _restyle_bar() -> void:
	if not is_node_ready(): return
	_update_style()
	if _preview != null: _preview.refresh()

func seek_style() -> Styles: return Styles.of(self).with("SeekBar%d" % seek_bar_design, seek_bar_changes)

# The look of the seek bar comes from Style.json, unless the scene gives it one.
func _update_style() -> void:
	_clear_style()
	var standard := ThemeDB.get_default_theme().get_stylebox("slider", "HSlider")
	if seek_bar.theme != null or not seek_bar.theme_type_variation.is_empty() or ui_root.get_theme_stylebox("slider", "HSlider") != standard: return
	var styles := seek_style()
	if _knob != null: _knob.styles = styles
	styles.dress(seek_bar, ["SeekBar%d" % seek_bar_design, "bar"], ui_root)
	_styled = true

# Never saved with the scene.
func _clear_style() -> void:
	if not _styled: return
	_styled = false
	seek_bar.theme = null
	seek_bar.theme_type_variation = &""

func _sync_bar() -> void:
	if not is_instance_valid(book): return
	var section = book.get_current_section()
	var routes = preview_routes if preview_routes != null else (section.routes if section != null else null)
	var count: int = routes.length if routes != null else 0
	seek_bar.editable = count>0
	if not _dragging:
		seek_bar.set_block_signals(true)
		seek_bar.max_value=maxi(1,count)
		seek_bar.set_block_signals(false)
		var current = section.get_current_segment() if section != null else null
		var position_index: int = maxi(0, section.current_index) if section != null else 0
		if preview_routes != null: position_index = routes.prefix.find(position_index)
		if routes != null and routes.can_seek(position_index):
			position_index = routes.positions[position_index]
		if current != null and current.completed and not section.fading_out() and position_index == count - 1:
			position_index = count
		seek_bar.set_value_no_signal(position_index)
	# Never tells how long the Section is. Older scenes have a saved total.
	seek_bar.tooltip_text = ""

func _process(delta: float) -> void:
	if not is_instance_valid(book): return
	if Engine.is_editor_hint():
		if book.get_ui_layer() != self: return
		_begin_preview()
		_end_preview()
	_sync_bar()
	_follow_current()
	_show_knob(delta)
	_show_preview(delta)
	_tell_events()
	if book.has_method("fill_ui"): book.fill_ui()

func _follow_current() -> void:
	var section = book.get_current_section()
	if section == null: return
	var segment = section.get_shown_segment()
	var block = segment.get_current_block() if segment != null else null
	if block != null: _follow(block)

func _follow(block: Control) -> bool:
	if not follow_text_window: return false
	for entry in block.objects:
		if entry == null or entry.kind != "main_text": continue
		if not text_window_label.is_empty() and entry.display_name != text_window_label: continue
		var view := ScreenView.shared()
		var window := Rect2(entry.window_position, entry.window_size)
		var previewed: bool = Engine.is_editor_hint() and preview_scope != null and view.preview != Vector2.ZERO
		# In the editor the scene keeps its own places, whatever is previewed.
		if previewed: window = view.text_window_in(view.preview, window, entry.window_reference.to_snake_case())
		elif not Engine.is_editor_hint(): window = view.text_window_in(book.size, window, entry.window_reference.to_snake_case())
		# A background editor tab is detached during Save All. In the scene
		# the UI is local to its CanvasLayer, outside the editor canvas.
		var rect: Rect2 = window
		if previewed: rect = Rect2(window.position / view.story_scale(), window.size / view.story_scale())
		elif ui_root.is_inside_tree() and book.is_inside_tree():
			rect = ui_root.get_canvas_transform().affine_inverse() * book.get_global_transform_with_canvas() * window
		else:
			rect = ui_root.get_transform().affine_inverse() * transform.affine_inverse() * book.get_global_transform() * window
		var bounds := TextLayout.seek_bar(rect.position.x, rect.position.y, rect.size.x, seek_bar_height)
		seek_bar.position = LayoutData.vector(bounds.position)
		seek_bar.size = LayoutData.vector(bounds.size)
		# The bar grows with its knob. The line stays where it is with the usual size of the picture.
		var knob := seek_bar.get_theme_icon("grabber")
		if knob.has_meta("height_before"): seek_bar.position.y -= (seek_bar.size.y - maxf(bounds.size[1], knob.get_meta("height_before"))) * 0.5
		return true
	return false

# Everything here follows playback, so save the same values for any selection.
func _save_bar() -> void:
	seek_bar.set_block_signals(true)
	seek_bar.max_value = 1.0
	seek_bar.set_block_signals(false)
	seek_bar.set_value_no_signal(0.0)
	seek_bar.editable = true
	seek_bar.tooltip_text = ""
	if not is_instance_valid(book): return
	for section in book.get_sections():
		for segment in section.get_segments():
			for block in segment.get_blocks():
				if _follow(block): return
