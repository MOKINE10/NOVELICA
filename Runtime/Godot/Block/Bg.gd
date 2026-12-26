@tool
extends ColorRect

const Fit = preload("res://Core/Layout/PictureFit.gd")
const LayoutData = preload("res://Runtime/Godot/Display/LayoutData.gd")
const TRANSITION_SHADER = preload("res://Runtime/Godot/Block/Bg.gdshader")
var progress := 1.0
var _duration := 0.0
var _elapsed := 0.0
var target_image: Texture2D
# Cover, Contain or Stretch. The Book decides it for all of its pictures.
var fit := Fit.COVER
var _from_image: Texture2D

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var shader_material := ShaderMaterial.new()
	shader_material.shader = TRANSITION_SHADER
	material = shader_material
	resized.connect(_fit)

func configure(from_image: Texture2D, to_image: Texture2D, mask: Texture2D, duration: float, alpha_channel: bool, softness: float) -> void:
	target_image = to_image
	_from_image = from_image
	_fit()
	material.set_shader_parameter("from_image", from_image)
	material.set_shader_parameter("to_image", to_image)
	material.set_shader_parameter("mask_image", mask)
	material.set_shader_parameter("has_from", from_image != null)
	material.set_shader_parameter("has_to", to_image != null)
	material.set_shader_parameter("has_mask", mask != null)
	material.set_shader_parameter("mask_uses_alpha", alpha_channel)
	material.set_shader_parameter("softness", maxf(0.001, softness))
	# An unchanged image has no transition and adds no waiting time to the Block.
	_duration = 0.0 if from_image == to_image else maxf(0.0, duration)
	_elapsed = 0.0
	set_progress(1.0)

func _fit() -> void:
	for item in [["from_shown", _from_image], ["to_shown", target_image]]:
		if item[1] != null: material.set_shader_parameter(item[0], LayoutData.vector(Fit.shown(LayoutData.pair(item[1].get_size()), LayoutData.pair(size), fit)))

func get_duration() -> float:
	return _duration

func set_progress(value: float) -> void:
	progress = clampf(value, 0.0, 1.0)
	material.set_shader_parameter("progress", progress)

func begin() -> void:
	_elapsed = 0.0
	set_progress(0.0 if _duration > 0.0 else 1.0)

func advance(delta: float) -> void:
	_elapsed += delta
	set_progress(minf(1.0, _elapsed / _duration) if _duration > 0.0 else 1.0)
