@tool
class_name NovelicaUILayer
extends CanvasLayer
const TextLayout = preload("res://Core/Layout/TextLayout.gd")
const LayoutData = preload("res://Runtime/Godot/Display/LayoutData.gd")
const CoreData = preload("res://Runtime/Godot/Block/CoreData.gd")
const SeekModel = preload("res://Core/UI/SeekPreview.gd")
const SeekPreview = preload("res://Runtime/Godot/UI/SeekPreview.gd")
const UiState = preload("res://Core/UI/UiState.gd")
@export var follow_text_window := true
@export var text_window_label: String = ""
@export_range(8,100,1) var seek_bar_height := 24.0
## Shows the destination while the seek bar is dragged or pointed at.
@export var seek_preview := true
@export_range(80,960,1,"suffix:px") var seek_preview_width := 320.0
var book: Control
var _dragging := false
var _requested := -1
var _pointer := -1.0
var _preview: SeekPreview
var _state := UiState.new()
var _direct_tokens := {}
var _save_depth := 0
@onready var ui_root: Control = $Root
@onready var seek_bar: HSlider = $Root/SeekBar

func _ready() -> void:
	layer = 128
	# One discrete interval per Segment; the right edge represents completion.
	seek_bar.min_value = 0.0
	seek_bar.step = 1.0
	seek_bar.drag_started.connect(func():
		_dragging=true
		_pointer=-1.0)
	seek_bar.gui_input.connect(_point)
	seek_bar.mouse_exited.connect(func(): _pointer=-1.0)
	seek_bar.drag_ended.connect(func(_changed: bool):
		_dragging=false
		_request_seek(seek_bar.value))
	seek_bar.value_changed.connect(func(value: float):
		if not _dragging: _request_seek(value))

func _request_seek(value: float) -> void:
	if not is_instance_valid(book): return
	var section = book.get_current_section()
	var count: int = section.seek_count() if section != null else 0
	if count == 0: return
	_requested = clampi(roundi(value), 0, count - 1)
	call_deferred("_seek")

# A finger leaves nothing pointing at the bar once it is lifted.
func _point(event: InputEvent) -> void:
	if event is InputEventMouseMotion and event.device != InputEvent.DEVICE_ID_EMULATION and event.button_mask == 0: _pointer = event.position.x

func _show_preview(delta: float) -> void:
	if Engine.is_editor_hint(): return
	var section = book.get_current_section()
	var count: int = section.seek_count() if section != null else 0
	var shown := seek_preview and count > 0 and seek_bar.is_visible_in_tree() and (_dragging or _pointer >= 0.0)
	if not shown:
		if _preview != null and _preview.visible: _preview.close()
		return
	if _preview == null:
		_preview = SeekPreview.new()
		ui_root.add_child(_preview, false, Node.INTERNAL_MODE_BACK)
	var knob := seek_bar.get_theme_icon("grabber").get_width()
	var tick := clampi(roundi(seek_bar.value), 0, count - 1) if _dragging else SeekModel.tick_at(_pointer, seek_bar.size.x, knob, count)
	_preview.show_at(seek_bar, tick, book, seek_preview_width, _dragging, delta)

func is_seeking() -> bool:
	return _dragging

func _seek() -> void:
	if _requested < 0 or not is_instance_valid(book): return
	var index := _requested
	_requested = -1
	if not book.seek_segment(index): _sync_bar()

func resolve(command: Resource) -> Control:
	return _target(CoreData.command_data(command))

func _target(data: Dictionary) -> Control:
	if data.target_id.is_empty(): return null
	var node := ui_root.get_node_or_null(NodePath(data.get("lookup", data.target_id)))
	if node is Control and (node == ui_root or ui_root.is_ancestor_of(node)): return node
	return null

func _read(target: Control) -> Dictionary:
	var color := target.modulate
	return {"visible": target.visible, "modulate": [color.r, color.g, color.b, color.a]}

func _apply(target: Control, value: Dictionary) -> void:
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

func restore_state(snapshot: Dictionary) -> void:
	_direct_tokens.clear()
	_sync_controls()
	_state.restore(snapshot)
	_apply_state(_state.capture())

func reset_state() -> void:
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
	_direct_tokens.clear()
	_sync_controls()
	_state.rewind_section()
	_apply_state(_state.capture())

func _notification(what: int) -> void:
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
			_process(0.0)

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
	_show_preview(delta)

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
		var rect: Rect2 = book.get_global_transform_with_canvas()*Rect2(entry.window_position,entry.window_size)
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
