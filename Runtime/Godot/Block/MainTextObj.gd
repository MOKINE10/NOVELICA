@tool
extends "res://Runtime/Godot/Obj/NodeObj.gd"

const MainText = preload("res://Runtime/Godot/Display/MainTextDisplay.gd")
var _window_fade_enabled := false
var _window_fade_in := true
var _window_fade_duration := 1.0
var _window_fade_type := 0
var _window_fade_tween: Tween

func configure_window_fade(entry: Resource) -> void:
	_window_fade_enabled = entry.window_fade_enabled
	_window_fade_in = entry.window_fade_in
	_window_fade_duration = entry.window_fade_duration
	_window_fade_type = entry.window_fade_type

func set_editor_visibility(show_text: bool) -> void:
	# Keep the fixed window and its speaker available for layout editing.
	visible = true
	if _obj_child is MainText:
		_obj_child.text_root.visible = show_text

func begin_effects(use_fade: bool, use_slide: bool, use_quake: bool) -> void:
	set_editor_visibility(true)
	if _window_fade_enabled:
		if _window_fade_tween != null:
			_window_fade_tween.kill()
		_output.modulate.a = 0.0 if _window_fade_in else 1.0
		_window_fade_tween = create_tween()
		_window_fade_tween.tween_property(_output, "modulate:a", 1.0 if _window_fade_in else 0.0, _window_fade_duration)\
			.set_trans(_get_transition(_window_fade_type)).set_ease(_get_ease(_window_fade_type))
		if block_managed:
			_window_fade_tween.pause()
	super.begin_effects(use_fade, use_slide, use_quake)

func _start_fade() -> void:
	if not _obj_child is MainText:
		return
	if _fade_tween != null:
		_fade_tween.kill()
	var from_alpha := 0.0 if fade_in else 1.0
	_obj_child.set_dialogue_alpha(from_alpha)
	_fade_tween = create_tween()
	_fade_tween.tween_method(_obj_child.set_dialogue_alpha, from_alpha, 1.0 - from_alpha, fade_duration)\
		.set_trans(_get_transition(fade_type)).set_ease(_get_ease(fade_type))

func advance_effects(delta: float) -> void:
	super.advance_effects(delta)
	if _window_fade_tween != null and _window_fade_tween.is_valid():
		_window_fade_tween.custom_step(delta)

func stop_effects() -> void:
	super.stop_effects()
	if _window_fade_tween != null:
		_window_fade_tween.kill()
	if is_instance_valid(_obj_child) and _obj_child is MainText:
		_obj_child.set_dialogue_alpha(1.0)

func update_transform() -> void:
	if not is_instance_valid(_output):
		return
	if not _obj_child is MainText or not is_instance_valid(_obj_child.text_root):
		super.update_transform()
		return
	if obj_texture_size != size.max(Vector2.ONE):
		obj_texture_size = size.max(Vector2.ONE)
		_sync_render_size()
	_obj_child.set_block_size(size)
	# Capture the Block area so moving text can extend outside the fixed window.
	# Window Fade affects the final composite, including body and speaker.
	_output.position = Vector2.ZERO
	_output.scale = Vector2.ONE
	_output.rotation = 0.0
	_output.flip_h = false
	_output.flip_v = false
	var text: Control = _obj_child.text_root
	var window: Control = _obj_child.window
	var scaled_text := window.size * obj_scale
	_quake_initial_position = window.position + (scaled_text + size) * Vector2(obj_pos_x, obj_pos_y) / 1000.0
	text.position = _quake_initial_position + _quake_offset
	text.scale = Vector2(-obj_scale if flip_h else obj_scale, -obj_scale if flip_v else obj_scale)
	text.rotation = deg_to_rad(obj_rotation)
