@tool
extends Control

@export_range(-500, 500, 1) var obj_pos_x: float = 0.0:
	set(value):
		obj_pos_x = value
		update_transform()

@export_range(-500, 500, 1) var obj_pos_y: float = 0.0:
	set(value):
		obj_pos_y = value
		update_transform()

@export_range(0, 5.0, 0.01) var obj_scale: float = 1.0:
	set(value):
		obj_scale = value
		update_transform()

@export_range(-180, 180, 1) var obj_rotation := 0.0:
	set(value):
		obj_rotation = value
		update_transform()

@export var flip_h: bool = false:
	set(value):
		flip_h = value
		update_transform()

@export var flip_v: bool = false:
	set(value):
		flip_v = value
		update_transform()

@export_enum("texture", "label", "character")
var obj_type: String = "texture":
	set(value):
		obj_type = value
		if is_node_ready():
			call_deferred("_create_obj_child")

var obj_texture_size = Vector2(500, 500)
var _output: TextureRect
var _viewport: SubViewport
var _draw_root: Control
var _obj_child: Node
var _quake_offset := Vector2.ZERO
var transient_display := false
var block_managed := false
var _preserve_content_layout := false

const OUTPUT_SHADER = preload("res://Runtime/Godot/Obj/NodeObjOutput.gdshader")
const QuakeMotion = preload("res://Runtime/Godot/Effects/QuakeMotion.gd")
const TYPE_SCENE_PATHS := {
	"texture": "res://Runtime/Godot/Display/TextureDisplay.tscn",
	"label": "res://Runtime/Godot/Display/LabelDisplay.tscn",
	"character": "res://Runtime/Godot/Obj/NodeObjFg.tscn"
}

func _ready() -> void:
	_ensure_render_nodes()
	if not resized.is_connected(update_transform):
		resized.connect(update_transform)
	# A Block supplies its display immediately via replace_content().
	if not block_managed:
		_create_obj_child()
	else:
		visibility_changed.connect(_prime_composite)
		_prime_composite()

# WHEN_VISIBLE can miss the first frame before Output samples the new texture.
# Render once on entry or reveal, including delayed objects and outgoing poses.
func _prime_composite() -> void:
	if not is_instance_valid(_viewport):
		return
	if not is_visible_in_tree():
		_viewport.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
		return
	_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	if not RenderingServer.frame_post_draw.is_connected(_resume_visible_updates):
		RenderingServer.frame_post_draw.connect(_resume_visible_updates, CONNECT_ONE_SHOT)

func _resume_visible_updates() -> void:
	if is_instance_valid(_viewport):
		_viewport.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE

func _ensure_render_nodes() -> void:
	# Also support attaching this script to a plain Control.
	_output = get_node_or_null("Output") as TextureRect
	if _output == null:
		_output = TextureRect.new()
		_output.name = "Output"
		add_child(_output)
		_set_editor_owner(_output)
	_viewport = get_node_or_null("VP") as SubViewport
	if _viewport == null:
		_viewport = SubViewport.new()
		_viewport.name = "VP"
		add_child(_viewport)
		_set_editor_owner(_viewport)
	_draw_root = _viewport.get_node_or_null("DrawRoot") as Control
	if _draw_root == null:
		_draw_root = Control.new()
		_draw_root.name = "DrawRoot"
		_viewport.add_child(_draw_root)
		_set_editor_owner(_draw_root)
	_viewport.disable_3d = true
	_viewport.transparent_bg = true
	_viewport.gui_disable_input = true
	_viewport.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	_output.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_output.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_output.texture = _viewport.get_texture()
	var output_material := ShaderMaterial.new()
	output_material.shader = OUTPUT_SHADER
	_output.material = output_material
	_sync_render_size()

func _set_editor_owner(node: Node) -> void:
	if transient_display:
		return
	if Engine.is_editor_hint():
		var scene_root := get_tree().edited_scene_root
		if scene_root != null and scene_root.is_ancestor_of(node):
			if scene_root != self and not scene_file_path.is_empty():
				scene_root.set_editable_instance(self, true)
			node.owner = scene_root

func notify_texture_size(obj_size: Vector2) -> void:
	# Custom scenes keep their explicit capture bounds, even if nested displays notify us.
	if not _preserve_content_layout:
		obj_texture_size = obj_size
	_sync_render_size()
	update_transform()

func _sync_render_size() -> void:
	if not is_instance_valid(_viewport):
		return
	# Render at natural size; scaling/rotation happen after compositing.
	var content_size := Vector2i(maxi(1, ceili(obj_texture_size.x)), maxi(1, ceili(obj_texture_size.y)))
	# SubViewport requires >= 2 pixels, even for a 1-pixel source image.
	_viewport.size = content_size.max(Vector2i(2, 2))
	_viewport.size_2d_override = content_size
	_viewport.size_2d_override_stretch = true
	_draw_root.size = Vector2(content_size)
	_output.size = Vector2(content_size)
	_output.pivot_offset = obj_texture_size / 2.0
	if is_instance_valid(_obj_child) and _obj_child is Control and not _preserve_content_layout:
		_obj_child.set_anchors_preset(Control.PRESET_TOP_LEFT)
		_obj_child.position = Vector2.ZERO
		_obj_child.scale = Vector2.ONE
		_obj_child.rotation = 0.0
		_obj_child.size = obj_texture_size

func update_transform():
	if not is_instance_valid(_output):
		return
	var scaled_tex = obj_texture_size * obj_scale
	var offset_x = (self.size.x - obj_texture_size.x)/2 + (scaled_tex.x + self.size.x) * obj_pos_x / 1000
	var offset_y = (self.size.y - obj_texture_size.y)/2 + (scaled_tex.y + self.size.y) * obj_pos_y / 1000
	_quake_initial_position = Vector2(offset_x, offset_y)
	_output.position = _quake_initial_position + _quake_offset
	_output.scale = Vector2(obj_scale, obj_scale)
	_output.rotation = deg_to_rad(obj_rotation)
	_output.flip_h = flip_h
	_output.flip_v = flip_v

func _create_obj_child():
	if not is_instance_valid(_draw_root):
		return
	if not TYPE_SCENE_PATHS.has(obj_type):
		push_warning("Unknown obj_type: %s" % obj_type)
		return
	var path: String = TYPE_SCENE_PATHS[obj_type]
	# Preserve the saved child's textures, text and character settings on reload.
	for existing in _draw_root.get_children():
		if existing is Control and existing.scene_file_path == path:
			_obj_child = existing
			# A saved base scene may also contribute its default display.
			for sibling in _draw_root.get_children():
				if sibling != existing:
					_draw_root.remove_child(sibling)
					sibling.queue_free()
			_sync_render_size()
			update_transform()
			return
	var scene := load(path) as PackedScene
	if scene == null:
		push_warning("Scene not found: %s" % path)
		return
	var instance := scene.instantiate() as Control
	if instance == null:
		push_warning("Display scene must be Control-based: %s" % path)
		return
	for child in _draw_root.get_children():
		_draw_root.remove_child(child)
		child.queue_free()
	_obj_child = instance
	obj_texture_size = Vector2(500, 500)
	_draw_root.add_child(instance)
	_set_editor_owner(instance)
	_sync_render_size()
	update_transform()

func replace_content(content: Node, capture_size: Vector2, preserve_layout := false, render_3d := false) -> void:
	stop_effects()
	for child in _draw_root.get_children():
		_draw_root.remove_child(child)
		child.queue_free()
	_obj_child = content
	_preserve_content_layout = preserve_layout
	obj_texture_size = capture_size
	_viewport.disable_3d = not render_3d
	_viewport.own_world_3d = render_3d
	_draw_root.add_child(content)
	notify_texture_size(capture_size)

func stop_effects() -> void:
	if _fade_tween != null:
		_fade_tween.kill()
	if _slide_tween != null:
		_slide_tween.kill()
	_is_sliding = false
	_is_quaking = false
	_quake_offset = Vector2.ZERO
	fade_trigger = false
	slide_trigger = false
	quake_trigger = false
	if is_instance_valid(_output):
		_output.modulate.a = 1.0
		update_transform()

func begin_effects(use_fade: bool, use_slide: bool, use_quake: bool) -> void:
	if use_fade:
		_start_fade()
		if block_managed:
			_fade_tween.pause()
	if use_slide:
		_start_slide()
		if block_managed:
			_slide_tween.pause()
	if use_quake:
		_start_quake()
	if block_managed:
		advance_effects(0.0)

func advance_effects(delta: float) -> void:
	# A Block advances all objects from one clock, including delayed starts.
	if _fade_tween != null and _fade_tween.is_valid():
		_fade_tween.custom_step(delta)
	if _slide_tween != null and _slide_tween.is_valid():
		_slide_tween.custom_step(delta)
	if _is_quaking:
		_update_quake(delta)

@export_enum("LINEAR", "EASE_IN", "EASE_OUT", "EASE_IN_OUT")
var fade_type: int = FadeType.LINEAR

@export var fade_in: bool = true
@export_range(0.1, 10.0, 0.1, "or_greater")
var fade_duration := 1.0

@export var fade_trigger := false
var _fade_tween: Tween

func _start_fade():
	if not is_instance_valid(_output):
		return
	if _fade_tween != null:
		_fade_tween.kill()
	var from_alpha = 0.0 if fade_in else 1.0
	var to_alpha = 1.0 if fade_in else 0.0
	_output.modulate.a = from_alpha
	_fade_tween = create_tween()
	_fade_tween.tween_property(_output, "modulate:a", to_alpha, fade_duration)\
		.set_trans(_get_transition(fade_type))\
		.set_ease(_get_ease(fade_type))

@export_enum("LINEAR", "EASE_IN", "EASE_OUT", "EASE_IN_OUT")
var slide_type: int = FadeType.LINEAR

@export_range(-500, 500, 1) var slide_from_x: float = 0.0
@export_range(-500, 500, 1) var slide_from_y: float = 0.0
@export_range(0, 5.0, 0.01) var slide_from_scale: float = 1.0
@export_range(-180, 180, 1) var slide_from_rotation: float = 0.0
@export_range(0.1, 10.0, 0.1, "or_greater") var slide_duration := 1.0
@export var slide_trigger := false

var _is_sliding := false
var _slide_tween: Tween

func _start_slide():
	if _slide_tween != null:
		_slide_tween.kill()
	_is_sliding = true
	var tween = create_tween()
	_slide_tween = tween
	tween.parallel().tween_property(self, "obj_pos_x", obj_pos_x, slide_duration).from(slide_from_x).set_trans(_get_transition(slide_type)).set_ease(_get_ease(slide_type))
	tween.parallel().tween_property(self, "obj_pos_y", obj_pos_y, slide_duration).from(slide_from_y).set_trans(_get_transition(slide_type)).set_ease(_get_ease(slide_type))
	tween.parallel().tween_property(self, "obj_scale", obj_scale, slide_duration).from(slide_from_scale).set_trans(_get_transition(slide_type)).set_ease(_get_ease(slide_type))
	tween.parallel().tween_property(self, "obj_rotation", obj_rotation, slide_duration).from(slide_from_rotation).set_trans(_get_transition(slide_type)).set_ease(_get_ease(slide_type))
	tween.tween_callback(Callable(self, "_on_slide_end"))

func _on_slide_end():
	_is_sliding = false
	update_transform()

enum FadeType {
	LINEAR,
	EASE_IN,
	EASE_OUT,
	EASE_IN_OUT
}

func _get_transition(ftype: int) -> Tween.TransitionType:
	match ftype:
		FadeType.LINEAR:
			return Tween.TRANS_LINEAR
		_:
			return Tween.TRANS_SINE

func _get_ease(ftype: int) -> Tween.EaseType:
	match ftype:
		FadeType.EASE_IN:
			return Tween.EASE_IN
		FadeType.EASE_OUT:
			return Tween.EASE_OUT
		FadeType.EASE_IN_OUT:
			return Tween.EASE_IN_OUT
		_:
			return Tween.EASE_IN_OUT


@export var q_decay_enabled: bool = true:
	set(value):
		q_decay_enabled = value
		if not value:
			q_jitter = false
		notify_property_list_changed()

@export_range(0, 10.0, 0.1, "or_greater") var q_duration_x: float = 0.5
@export_range(0, 10.0, 0.1, "or_greater") var q_duration_y: float = 0.5
@export_range(0, 2000.0, 1) var q_gain_x: float = 10.0
@export_range(0, 2000.0, 1) var q_gain_y: float = 10.0
@export_range(0, 50.0, 1) var q_frequency_x: float = 5.0
@export_range(0, 50.0, 1) var q_frequency_y: float = 5.0
@export_enum("LINEAR", "EASE_IN", "EASE_OUT", "EASE_IN_OUT") var quake_ease_type: int = 0
@export var q_jitter: bool = false:
	set(value):
		q_jitter = value and q_decay_enabled
@export_range(0.0, 10.0, 0.1) var q_jitter_amount: float = 1.0
@export var quake_trigger := false

var _is_quaking := false
var _quake_elapsed := 0.0
var _quake_initial_position := Vector2.ZERO

func _start_quake():
	_is_quaking = maxf(QuakeMotion.end_time(q_duration_x, q_frequency_x, q_decay_enabled), QuakeMotion.end_time(q_duration_y, q_frequency_y, q_decay_enabled)) > 0.0
	_quake_elapsed = 0.0
	_quake_offset = Vector2.ZERO
	update_transform()

# 減衰関数（時間tにおけるスカラー）
func _get_decay(t: float, duration: float) -> float:
	return QuakeMotion.decay_at(t, duration)

func _update_quake(delta: float):
	_quake_elapsed += delta

	var offset = Vector2.ZERO
	if q_jitter and q_decay_enabled:
		offset = Vector2(
			randf_range(-1.0, 1.0) * q_gain_x * _get_decay(_quake_elapsed, q_duration_x),
			randf_range(-1.0, 1.0) * q_gain_y * _get_decay(_quake_elapsed, q_duration_y)
		) * q_jitter_amount
	else:
		offset = Vector2(
			QuakeMotion.sine_offset(_quake_elapsed, q_duration_x, q_frequency_x, q_gain_x, q_decay_enabled),
			QuakeMotion.sine_offset(_quake_elapsed, q_duration_y, q_frequency_y, q_gain_y, q_decay_enabled)
		)

	_quake_offset = offset

	if _quake_elapsed >= maxf(QuakeMotion.end_time(q_duration_x, q_frequency_x, q_decay_enabled), QuakeMotion.end_time(q_duration_y, q_frequency_y, q_decay_enabled)):
		_quake_offset = Vector2.ZERO
		_is_quaking = false
	# Recalculate the base position so a simultaneous Slide cannot be overwritten.
	update_transform()

func _validate_property(property: Dictionary) -> void:
	if not q_decay_enabled and property.name in ["q_jitter", "q_jitter_amount"]:
		property.usage |= PROPERTY_USAGE_READ_ONLY

func _get_ease_progress(t: float) -> float:
	match quake_ease_type:
		0: return t
		1: return t * t
		2: return 1.0 - pow(1.0 - t, 2)
		3: return 0.5 * (1.0 - cos(PI * t))
		_: return t

func _process(_delta):
	if block_managed:
		return
	if fade_trigger:
		_start_fade()
		fade_trigger = false
	if slide_trigger:
		_start_slide()
		slide_trigger = false
	if _is_sliding:
		update_transform()
	if quake_trigger:
		_start_quake()
		quake_trigger = false
	if _is_quaking:
		_update_quake(_delta)
