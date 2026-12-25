@tool
extends TextureRect

@export var character_id: String = "":
	set(value):
		character_id = value
		if is_node_ready():
			update_textures()

@export var base_name: String = "[clear]":
	set(value):
		base_name = value
		if is_node_ready():
			update_textures()

@export var expression_name: String = "[clear]":
	set(value):
		expression_name = value
		if is_node_ready():
			update_textures()

@export var accessory_name: String = "[clear]":
	set(value):
		accessory_name = value
		if is_node_ready():
			update_textures()

@export var asset_root_path: String = "res://Assets/Fg/":
	set(value):
		asset_root_path = GodotAssets.current_path(value)
		if is_node_ready():
			update_textures()

const Layout = preload("res://Core/Layout/ObjectLayout.gd")
const LayoutData = preload("res://Runtime/Godot/Display/LayoutData.gd")
const GodotAssets = preload("res://Runtime/Godot/Text/GodotAssets.gd")
const CLEAR_PATH := "res://Runtime/Godot/Display/clear.png"
var _material_paths: Dictionary = {}

## Block resolves database labels once, then supplies exact paths for this playback.
func set_material_paths(paths: Dictionary) -> void:
	_material_paths = paths.duplicate()
	if is_node_ready():
		update_textures()

func _layer_path(part: String, basename: String) -> String:
	if not _material_paths.is_empty():
		var path: String = _material_paths.get(part, "")
		return CLEAR_PATH if path.is_empty() else path
	# Legacy standalone preview without a character database.
	if basename == "[clear]": return CLEAR_PATH
	return "%s%s/%s/%s.png" % [asset_root_path, character_id, part, basename]

func _ready():
	update_textures()

func resolve_texture(path: String) -> Texture2D:
	if ResourceLoader.exists(path):
		return load(path)
	else:
		push_warning("Texture not found at path: %s" % path)
		return null

func update_textures():
	# ベース
	texture = resolve_texture(_layer_path("base", base_name))
	visible = true

	if texture:
		anchor_left = 0.5
		anchor_top = 0.5
		anchor_right = 0.5
		anchor_bottom = 0.5
		pivot_offset = LayoutData.center(texture.get_size())
		position = Vector2.ZERO

	# 表情
	if has_node("Ex"):
		var ex_node = $Ex
		ex_node.texture = resolve_texture(_layer_path("ex", expression_name))
		ex_node.visible = true

	# アクセサリ
	if has_node("Ac"):
		var ac_node = $Ac
		ac_node.texture = resolve_texture(_layer_path("ac", accessory_name))
		ac_node.visible = true

	var layers := []
	if texture: layers.append(LayoutData.pair(texture.get_size()))
	for layer_name in ["Ex", "Ac"]:
		var layer := get_node_or_null(layer_name) as TextureRect
		if layer and layer.texture:
			layers.append(LayoutData.pair(layer.texture.get_size()))
	var texture_size := LayoutData.vector(Layout.layer_bounds(layers))
	# SubViewport 内でも、表示内容の更新後に NodeObj へサイズを伝える。
	call_deferred("_notify_parent_texture_ready", texture_size)

func get_obj_texture() -> Texture2D:
	return texture

func _notify_parent_texture_ready(texture_size: Vector2) -> void:
	var ancestor := get_parent()
	while ancestor:
		if ancestor.has_method("notify_texture_size"):
			ancestor.notify_texture_size(texture_size)
			if ancestor.has_method("update_transform"):
				ancestor.update_transform()
			return
		ancestor = ancestor.get_parent()
