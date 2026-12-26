@tool
class_name NovelicaUILayer
extends CanvasLayer
const TextLayout = preload("res://Core/Layout/TextLayout.gd")
const LayoutData = preload("res://Runtime/Godot/Display/LayoutData.gd")
const CoreData = preload("res://Runtime/Godot/Block/CoreData.gd")
const SeekModel = preload("res://Core/UI/SeekPreview.gd")
const SeekPreview = preload("res://Runtime/Godot/UI/SeekPreview.gd")
const SeekKnob = preload("res://Runtime/Godot/UI/SeekKnob.gd")
const Styles = preload("res://Runtime/Godot/UI/UiStyles.gd")
const UiState = preload("res://Core/UI/UiState.gd")
const ScreenView = preload("res://Runtime/Godot/Game/ScreenView.gd")
const Toast = preload("res://Runtime/Godot/UI/Kit/Toast.gd")
@export var follow_text_window := true
@export var text_window_label: String = ""
@export_range(8,100,1) var seek_bar_height := 24.0
## Which of the designs of the seek bar is used.
@export_range(1, 2) var seek_bar_design := 1:
	set(value):
		seek_bar_design = clampi(value, 1, 2)
		if is_node_ready():
			_update_style()
			if _preview != null: _preview.refresh()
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
var book: Control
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
@onready var ui_root: Control = $Root
@onready var seek_bar: HSlider = $Root/SeekBar

func _ready() -> void:
	layer = 128
	# One discrete interval per Segment; the right edge represents completion.
	seek_bar.min_value = 0.0
	seek_bar.step = 1.0
	seek_bar.drag_started.connect(func(): _dragging=true)
	seek_bar.drag_ended.connect(func(_changed: bool):
		_dragging=false
		_request_seek(seek_bar.value))
	Styles.store().changed.connect(_update_style)
	_update_style()
	if not Engine.is_editor_hint():
		_sort_elements(ui_root)
		if ScreenView.shared().active: _follow_screen()
		else: ScreenView.shared().changed.connect(_follow_screen, CONNECT_ONE_SHOT)
	seek_bar.value_changed.connect(func(value: float):
		if not _dragging: _request_seek(value))

# Only a game which fits into its window moves anything here. The places in the
# scene stay those of the author.
func _follow_screen() -> void:
	var view := ScreenView.shared()
	if Engine.is_editor_hint() or not view.active: return
	# The sizes are known after the first layout.
	await get_tree().process_frame
	if _bound != null or not is_inside_tree(): return
	var window := _text_window()
	_bound = ScreenView.bind(ui_root, _reference_of, window)
	if not window.is_empty(): _bound.append({"rect": window[0], "share": ScreenView.Fit.anchor(window[0], window[1])})
	view.hold(self, ui_root, func(): return view.scale_for(_bound, ui_root.get_viewport_rect().size))

func _exit_tree() -> void:
	if _bound != null: ScreenView.shared().set_elements(0.0)

func _layer_of(node: Node) -> int:
	return int(Styles.of(node).placing(node.design_name()).layer) if node.has_method("design_name") and not node.design_name().is_empty() else 0

# Elements whose design has a higher layer lie further ahead, and take the
# clicks. Those of the same layer keep the order of the scene.
func _sort_elements(parent: Node) -> void:
	var nodes := parent.get_children()
	for node in nodes:
		if node.get_class() == "Control" and node.get_script() == null: _sort_elements(node)
	if parent is Container: return
	var layers := nodes.map(_layer_of)
	if layers.all(func(value): return value == 0): return
	var order := range(nodes.size())
	order.sort_custom(func(a, b): return a < b if layers[a] == layers[b] else layers[a] < layers[b])
	for i in order.size(): parent.move_child(nodes[order[i]], i)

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

# Which edge the place of an element is measured from, as its design says.
func _reference_of(node: Control) -> String:
	if node == seek_bar or not node.has_method("design_name") or node.design_name().is_empty(): return ScreenView.Fit.AUTO
	return Styles.of(node).placing(node.design_name()).reference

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
		# Behind the preview, which is made after it.
		ui_root.add_child(_knob, false, Node.INTERNAL_MODE_BACK)
		if _preview != null:
			for item in [_preview.center_number, _preview, _preview.tag]: item.move_to_front()
	var section = book.get_current_section()
	_knob.follow(seek_bar, _dragging, seek_knob_zoom, section.seek_count() if section != null else 0, "SeekBar%d" % seek_bar_design if _styled else "", delta)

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

func _read(target: Control) -> Dictionary:
	if target.has_method("story_state"): return target.story_state()
	var color := target.modulate
	return {"visible": target.visible, "modulate": [color.r, color.g, color.b, color.a]}

func _apply(target: Control, value: Dictionary) -> void:
	if target.has_method("leave_player"): target.leave_player()
	var color: Array = value.modulate
	target.visible = value.visible
	target.modulate = Color(color[0], color[1], color[2], color[3])

func begin_data(data: Dictionary) -> int:
	var target := _target(data)
	if target == null: return 0
	# Canonicalize aliases (including native scene-unique paths) by actual target.
	var id := str(ui_root.get_path_to(target))
	_state.observe(id, _read(target))
	if id != data.target_id: data = data.merged({"target_id": id}, true)
	var token := _state.begin(data)
	_apply(target, _state.value(id))
	return token

func step_data(data: Dictionary, token: int, elapsed: float) -> void:
	if token == 0: return
	var target := _target(data)
	if target == null: return
	var id := str(ui_root.get_path_to(target))
	if not _state.step(id, token, elapsed): return
	var value := _state.value(id)
	target.modulate.a = value.modulate[3]
	if not value.visible: target.hide()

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
	for id in snapshot:
		var target := ui_root.get_node_or_null(NodePath(id))
		if target is Control: _apply(target, snapshot[id])

func capture_state() -> Dictionary:
	_sync_controls()
	return _state.capture()

# A short message, at the Toast with this path or at the first one. Without one
# it appears at the upper right.
func show_toast(text: String, path := "") -> void:
	if Engine.is_editor_hint() or text.strip_edges().is_empty(): return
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

func restore_state(snapshot: Dictionary) -> void:
	_direct_tokens.clear()
	_sync_controls()
	_state.restore(snapshot)
	_apply_state(_state.capture())

func reset_state() -> void:
	clear_toasts()
	_direct_tokens.clear()
	_sync_controls()
	_state.reset()
	_apply_state(_state.capture())

func mark_section() -> void:
	_sync_controls()
	_state.mark_section()

func section_changes() -> Dictionary:
	return _state.section_changes()

func rewind_section() -> void:
	clear_toasts()
	_direct_tokens.clear()
	_sync_controls()
	_state.rewind_section()
	_apply_state(_state.capture())

func _notification(what: int) -> void:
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
		_save_bar()
	elif what == NOTIFICATION_EDITOR_POST_SAVE and _save_depth > 0:
		_save_depth -= 1
		if _save_depth == 0:
			_apply_state(_state.capture())
			_update_style()
			_process(0.0)

# The look of the seek bar comes from Style.json, unless the scene gives it one.
func _update_style() -> void:
	_clear_style()
	var standard := ThemeDB.get_default_theme().get_stylebox("slider", "HSlider")
	if seek_bar.theme != null or not seek_bar.theme_type_variation.is_empty() or ui_root.get_theme_stylebox("slider", "HSlider") != standard: return
	var styles := Styles.of(self)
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
	var count: int = section.seek_count() if section != null else 0
	seek_bar.editable = count>0
	if not _dragging:
		seek_bar.set_block_signals(true)
		seek_bar.max_value=maxi(1,count)
		seek_bar.set_block_signals(false)
		var current = section.get_current_segment() if section != null else null
		var position_index: int = maxi(0, section.current_index) if section != null else 0
		if section != null and section.routes.can_seek(position_index):
			position_index = section.routes.positions[position_index]
		if current != null and current.completed and not section.fading_out() and position_index == count - 1:
			position_index = count
		seek_bar.set_value_no_signal(position_index)
	# Never tells how long the Section is. Older scenes have a saved total.
	seek_bar.tooltip_text = ""

func _process(delta: float) -> void:
	if not is_instance_valid(book): return
	_sync_bar()
	_follow_current()
	_show_knob(delta)
	_show_preview(delta)
	if book.has_method("fill_ui"): book.fill_ui()

func _follow_current() -> void:
	var section = book.get_current_section()
	if section == null: return
	var segment = section.get_current_segment()
	var block = segment.get_current_block() if segment != null else null
	if block != null: _follow(block)

func _follow(block: Control) -> bool:
	if not follow_text_window: return false
	for entry in block.objects:
		if entry == null or entry.kind != "main_text": continue
		if not text_window_label.is_empty() and entry.display_name != text_window_label: continue
		var window: Rect2 = ScreenView.shared().text_window_in(book.size, Rect2(entry.window_position, entry.window_size), entry.window_reference.to_snake_case())
		var rect: Rect2 = ui_root.get_canvas_transform().affine_inverse() * book.get_global_transform_with_canvas() * window
		var bounds := TextLayout.seek_bar(rect.position.x, rect.position.y, rect.size.x, seek_bar_height)
		seek_bar.position = LayoutData.vector(bounds.position)
		seek_bar.size = LayoutData.vector(bounds.size)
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
