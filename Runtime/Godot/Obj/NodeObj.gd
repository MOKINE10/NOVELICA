@tool
extends Control

const Layout = preload("res://Core/Layout/ObjectLayout.gd")
const LayoutData = preload("res://Runtime/Godot/Display/LayoutData.gd")
var _applying_effect_state := false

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

# Apart from modulate, which belongs to the fades and the transitions.
@export_range(0, 100, 0.1, "suffix:%") var obj_opacity: float = 100.0:
	set(value):
		obj_opacity = value
		_show_opacity()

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
const Standalone = preload("res://Core/Effects/StandaloneEffects.gd")
var _standalone: Standalone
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
		# Full-screen Block layers must let unhandled clicks reach the Segment.
		mouse_filter = Control.MOUSE_FILTER_IGNORE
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
	_show_opacity()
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
	var bounds := Layout.render_size(LayoutData.pair(obj_texture_size))
	var content_size := Vector2i(bounds.content[0], bounds.content[1])
	# SubViewport requires >= 2 pixels, even for a 1-pixel source image.
	_viewport.size = Vector2i(bounds.surface[0], bounds.surface[1])
	_viewport.size_2d_override = content_size
	_viewport.size_2d_override_stretch = true
	_draw_root.size = Vector2(content_size)
	_output.size = Vector2(content_size)
	_output.pivot_offset = LayoutData.vector(bounds.pivot)
	if is_instance_valid(_obj_child) and _obj_child is Control and not _preserve_content_layout:
		_obj_child.set_anchors_preset(Control.PRESET_TOP_LEFT)
		_obj_child.position = Vector2.ZERO
		_obj_child.scale = Vector2.ONE
		_obj_child.rotation = 0.0
		_obj_child.size = obj_texture_size

func _show_opacity() -> void:
	if is_instance_valid(_output): _output.self_modulate.a = Layout.opacity(obj_opacity)

func update_transform() -> void:
	if _applying_effect_state or not is_instance_valid(_output):
		return
	var pose := Layout.placement(LayoutData.transform_data(self, _quake_offset),
		LayoutData.pair(size), LayoutData.pair(obj_texture_size))
	_quake_initial_position = LayoutData.vector(pose.base)
	_output.position = LayoutData.vector(pose.position)
	_output.scale = LayoutData.vector(pose.scale)
	_output.rotation = pose.rotation
	_output.flip_h = pose.flip_h
	_output.flip_v = pose.flip_v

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
	_standalone = null
	_is_sliding = false
	_is_quaking = false
	_quake_offset = Vector2.ZERO
	fade_trigger = false
	slide_trigger = false
	quake_trigger = false
	if is_instance_valid(_output):
		_output.modulate.a = 1.0
		update_transform()

# Block frames contain all fields. Independently triggered effects supply only
# their active fields, leaving the other properties under the author's control.
func apply_effect_state(state: Dictionary) -> void:
	if state.has("alpha"): _apply_fade(state.alpha)
	if state.has("sliding"): _is_sliding = state.sliding
	if state.has("quaking"): _is_quaking = state.quaking
	if not state.has("obj_pos_x") and not state.has("quake_x"): return
	_applying_effect_state = true
	if state.has("obj_pos_x"):
		obj_pos_x = state.obj_pos_x
		obj_pos_y = state.obj_pos_y
		obj_scale = state.obj_scale
		obj_rotation = state.obj_rotation
	if state.has("flip_h"):
		flip_h = state.flip_h
		flip_v = state.flip_v
	if state.has("quake_x"): _quake_offset = Vector2(state.quake_x, state.quake_y)
	_applying_effect_state = false
	update_transform()

func _apply_fade(alpha: float) -> void:
	_output.modulate.a = alpha

func _effects() -> Standalone:
	if _standalone == null: _standalone = Standalone.new()
	return _standalone

func begin_effects(use_fade: bool, use_slide: bool, use_quake: bool) -> void:
	if use_fade: _start_fade()
	if use_slide: _start_slide()
	if use_quake: _start_quake()
	if block_managed: advance_effects(0.0)

func advance_effects(delta: float) -> void:
	if _standalone == null or not _standalone.active(): return
	var state := _standalone.advance(delta, _quake_data() if _standalone.quaking else {})
	if not state.is_empty(): apply_effect_state(state)

@export_enum("LINEAR", "EASE_IN", "EASE_OUT", "EASE_IN_OUT")
var fade_type: int = FadeType.LINEAR

@export var fade_in: bool = true
@export_range(0.1, 10.0, 0.1, "or_greater")
var fade_duration := 1.0

@export var fade_trigger := false

func _start_fade() -> void:
	if not is_instance_valid(_output): return
	_apply_fade(_effects().start_fade(fade_in, fade_duration, fade_type))

@export_enum("LINEAR", "EASE_IN", "EASE_OUT", "EASE_IN_OUT")
var slide_type: int = FadeType.LINEAR

@export_range(-500, 500, 1) var slide_from_x: float = 0.0
@export_range(-500, 500, 1) var slide_from_y: float = 0.0
@export_range(0, 5.0, 0.01) var slide_from_scale: float = 1.0
@export_range(-180, 180, 1) var slide_from_rotation: float = 0.0
@export_range(0.1, 10.0, 0.1, "or_greater") var slide_duration := 1.0
@export var slide_trigger := false

var _is_sliding := false

func _start_slide() -> void:
	_is_sliding = true
	_effects().start_slide({
		"obj_pos_x": obj_pos_x, "obj_pos_y": obj_pos_y, "obj_scale": obj_scale, "obj_rotation": obj_rotation,
		"slide_from_x": slide_from_x, "slide_from_y": slide_from_y,
		"slide_from_scale": slide_from_scale, "slide_from_rotation": slide_from_rotation,
		"slide_type": slide_type, "slide_duration": slide_duration})

enum FadeType {
	LINEAR,
	EASE_IN,
	EASE_OUT,
	EASE_IN_OUT
}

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
var _quake_initial_position := Vector2.ZERO

func _quake_data() -> Dictionary:
	return {"q_duration_x": q_duration_x, "q_duration_y": q_duration_y,
		"q_gain_x": q_gain_x, "q_gain_y": q_gain_y,
		"q_frequency_x": q_frequency_x, "q_frequency_y": q_frequency_y,
		"q_decay_enabled": q_decay_enabled, "q_jitter": q_jitter, "q_jitter_amount": q_jitter_amount}

func _start_quake() -> void:
	_is_quaking = _effects().start_quake(_quake_data())
	_quake_offset = Vector2.ZERO
	update_transform()

func _validate_property(property: Dictionary) -> void:
	if not q_decay_enabled and property.name in ["q_jitter", "q_jitter_amount"]:
		property.usage |= PROPERTY_USAGE_READ_ONLY

func _process(delta: float) -> void:
	if block_managed: return
	if fade_trigger:
		_start_fade()
		fade_trigger = false
	if slide_trigger:
		_start_slide()
		slide_trigger = false
	if quake_trigger:
		_start_quake()
		quake_trigger = false
	advance_effects(delta)
