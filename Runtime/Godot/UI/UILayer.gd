@tool
class_name NovelicaUILayer
extends CanvasLayer
const Command = preload("res://Runtime/Godot/UI/UiControl.gd")
@export var follow_text_window := true
@export var text_window_label: String = ""
@export_range(8,100,1) var seek_bar_height := 24.0
var book: Control
var _dragging := false
var _requested := -1
var _defaults := {}
var _active_commands := {}
var _save_state := {}
var _save_depth := 0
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
	seek_bar.value_changed.connect(func(value: float):
		if not _dragging: _request_seek(value))

func _request_seek(value: float) -> void:
	if not is_instance_valid(book): return
	var section = book.get_current_section()
	var count: int = section.get_segments().size() if section != null else 0
	if count == 0: return
	_requested = clampi(roundi(value), 0, count - 1)
	call_deferred("_seek")

func is_seeking() -> bool:
	return _dragging

func _seek() -> void:
	if _requested < 0 or not is_instance_valid(book): return
	var index := _requested
	_requested = -1
	book.seek_segment(index)

func resolve(command: Resource) -> Control:
	match command.target:
		Command.Target.ALL_UI: return ui_root
		Command.Target.SEEK_BAR: return seek_bar
		Command.Target.CUSTOM:
			if command.target_path.is_absolute(): return null
			var node := ui_root.get_node_or_null(command.target_path)
			if node is Control and (node == ui_root or ui_root.is_ancestor_of(node)): return node
	return null

func begin_command(command: Resource) -> void:
	var target := resolve(command)
	if target == null: return
	_active_commands[target] = command
	if not _defaults.has(target): _defaults[target] = [target.visible,target.modulate]
	match command.action:
		Command.Action.SHOW: target.show(); target.modulate.a=1.0
		Command.Action.HIDE: target.hide()
		Command.Action.FADE_IN: target.show(); target.modulate.a=0.0
		Command.Action.FADE_OUT: target.show(); target.modulate.a=1.0

func step_command(command: Resource, elapsed: float) -> void:
	var target := resolve(command)
	if target == null: return
	if _active_commands.get(target) != command: return
	if command.action not in [Command.Action.FADE_IN,Command.Action.FADE_OUT]: return
	var progress := clampf(elapsed/command.fade_duration,0.0,1.0) if command.fade_duration>0 else 1.0
	target.modulate.a = progress if command.action==Command.Action.FADE_IN else 1.0-progress
	if command.action==Command.Action.FADE_OUT and progress>=1.0: target.hide()

func reset_state() -> void:
	_apply_state(_defaults)
	_defaults.clear()
	_active_commands.clear()

func _apply_state(state: Dictionary) -> void:
	for target in state:
		if not is_instance_valid(target): continue
		target.visible = state[target][0]
		target.modulate = state[target][1]

func _notification(what: int) -> void:
	if not Engine.is_editor_hint(): return
	if what == NOTIFICATION_EDITOR_PRE_SAVE and is_node_ready():
		# TXT export can save the UI again during an editor scene save.
		_save_depth += 1
		if _save_depth > 1: return
		_save_state = capture_state()
		_apply_state(_defaults)
	elif what == NOTIFICATION_EDITOR_POST_SAVE and _save_depth > 0:
		_save_depth -= 1
		if _save_depth > 0: return
		_apply_state(_save_state)
		_save_state.clear()

func capture_state() -> Dictionary:
	var state := {}
	_capture_controls(ui_root, state)
	return state

func _capture_controls(node: Node, state: Dictionary) -> void:
	if node is Control: state[node] = [node.visible, node.modulate]
	for child in node.get_children(): _capture_controls(child, state)

func restore_state(state: Dictionary) -> void:
	_active_commands.clear()
	for target in state:
		if not is_instance_valid(target): continue
		if not _defaults.has(target): _defaults[target] = [target.visible, target.modulate]
		target.visible = state[target][0]
		target.modulate = state[target][1]

func _process(_delta: float) -> void:
	if not is_instance_valid(book): return
	var section = book.get_current_section()
	var count: int = section.get_segments().size() if section != null else 0
	seek_bar.editable = count>0
	if not _dragging:
		seek_bar.max_value=maxi(1,count)
		var current = section.get_current_segment() if section != null else null
		var position_index: int = maxi(0, section.current_index) if section != null else 0
		if current != null and current.completed and position_index == count - 1:
			position_index = count
		seek_bar.set_value_no_signal(position_index)
	seek_bar.tooltip_text="Segment %d / %d"%[mini(floori(seek_bar.value)+1,count),count]
	if not follow_text_window or section == null: return
	var segment = section.get_current_segment()
	var block = segment.get_current_block() if segment != null else null
	if block == null: return
	for entry in block.objects:
		if entry == null or entry.kind != "main_text": continue
		if not text_window_label.is_empty() and entry.display_name != text_window_label: continue
		var rect: Rect2 = book.get_global_transform_with_canvas()*Rect2(entry.window_position,entry.window_size)
		seek_bar.position=Vector2(rect.position.x,rect.position.y-seek_bar_height)
		seek_bar.size=Vector2(rect.size.x,seek_bar_height)
		break
