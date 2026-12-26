@tool
extends "res://Runtime/Godot/Obj/NodeObj.gd"

const ScreenView = preload("res://Runtime/Godot/Game/ScreenView.gd")
const MainText = preload("res://Runtime/Godot/Display/MainTextDisplay.gd")
var _window_fade_enabled := false
var _window_fade_in := true
var _window_fade_duration := 1.0
var _window_fade_type := 0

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

func apply_effect_state(state: Dictionary) -> void:
	super.apply_effect_state(state)
	if state.has("window_alpha"): _output.modulate.a = state.window_alpha

func _apply_fade(alpha: float) -> void:
	if _obj_child is MainText: _obj_child.set_dialogue_alpha(alpha)

func begin_effects(use_fade: bool, use_slide: bool, use_quake: bool) -> void:
	set_editor_visibility(true)
	if _window_fade_enabled:
		_output.modulate.a = _effects().start_fade(_window_fade_in, _window_fade_duration, _window_fade_type, true)
	super.begin_effects(use_fade, use_slide, use_quake)

func stop_effects() -> void:
	super.stop_effects()
	if is_instance_valid(_obj_child) and _obj_child is MainText:
		_obj_child.set_dialogue_alpha(1.0)

# Letters are drawn as large as they appear, and not enlarged afterwards.
func _sync_render_size() -> void:
	super._sync_render_size()
	if not is_instance_valid(_viewport): return
	var sharp: float = ScreenView.shared().sharpness(self)
	if not is_equal_approx(sharp, 1.0): _viewport.size = Vector2i((Vector2(_viewport.size) * sharp).ceil()).maxi(2)

func update_transform() -> void:
	if _applying_effect_state or not is_instance_valid(_output):
		return
	if not _obj_child is MainText or not is_instance_valid(_obj_child.text_root):
		super.update_transform()
		return
	var capture := LayoutData.block_capture(size)
	if obj_texture_size != capture:
		obj_texture_size = capture
		_sync_render_size()
	_obj_child.set_block_size(size)
	_obj_child.place(size)
	# Capture the Block area so moving text can extend outside the fixed window.
	# Window Fade affects the final composite, including body and speaker.
	_output.position = Vector2.ZERO
	_output.scale = Vector2.ONE
	_output.rotation = 0.0
	_output.flip_h = false
	_output.flip_v = false
	var text: Control = _obj_child.text_root
	var window: Control = _obj_child.window
	var pose := Layout.placement(LayoutData.transform_data(self, _quake_offset),
		LayoutData.pair(size), LayoutData.pair(window.size), LayoutData.pair(window.position))
	_quake_initial_position = LayoutData.vector(pose.base)
	text.position = LayoutData.vector(pose.position)
	text.scale = LayoutData.vector(pose.scale)
	text.rotation = pose.rotation
