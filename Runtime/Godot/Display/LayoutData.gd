@tool
extends RefCounted

const Objects = preload("res://Core/Layout/ObjectLayout.gd")

static func pair(value: Vector2) -> Array:
	return [value.x, value.y]

static func vector(value: Array) -> Vector2:
	return Vector2(value[0], value[1])

static func center(size: Vector2) -> Vector2:
	return vector(Objects.center(pair(size)))

static func block_capture(size: Vector2) -> Vector2:
	return vector(Objects.block_capture(pair(size)))

# Both an authored BlockEntry and a live NodeObj expose these properties.
static func transform_data(source: Object, quake := Vector2.ZERO) -> Dictionary:
	return {"obj_pos_x": source.obj_pos_x, "obj_pos_y": source.obj_pos_y,
		"obj_scale": source.obj_scale, "obj_rotation": source.obj_rotation,
		"flip_h": source.flip_h, "flip_v": source.flip_v, "quake_x": quake.x, "quake_y": quake.y}
