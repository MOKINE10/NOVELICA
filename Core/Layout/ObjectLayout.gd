@tool
extends RefCounted

# All sizes and positions cross the boundary as [x, y] in logical pixels.
static func center(size: Array) -> Array:
	return [size[0] * 0.5, size[1] * 0.5]

# What every fade of an object is multiplied with, 0 to 1.
static func opacity(percent: float) -> float: return clampf(percent / 100.0, 0.0, 1.0)

static func block_capture(frame: Array) -> Array:
	return [maxf(1.0, frame[0]), maxf(1.0, frame[1])]

# Character layers share a top-left origin. An expression can exceed the base.
static func layer_bounds(layers: Array) -> Array:
	var width := 0.0
	var height := 0.0
	for layer in layers:
		width = maxf(width, layer[0])
		height = maxf(height, layer[1])
	return [width, height]

static func render_size(natural: Array) -> Dictionary:
	var width := maxi(1, ceili(natural[0]))
	var height := maxi(1, ceili(natural[1]))
	# The backing surface needs at least two pixels. Keep the logical content
	# and its pivot independent of padding and integer rounding.
	return {"content": [width, height], "surface": [maxi(2, width), maxi(2, height)],
		"pivot": center(natural)}

# State has the same transform fields as ObjectEffects.evaluate(). A text body
# uses the fixed window origin and signed scale. Other objects flip the image
# after compositing and retain a positive scale.
static func placement(state: Dictionary, frame: Array, natural: Array, window_origin: Array = []) -> Dictionary:
	var body := not window_origin.is_empty()
	var scale: float = state.obj_scale
	var x: float = window_origin[0] if body else (frame[0] - natural[0]) * 0.5
	var y: float = window_origin[1] if body else (frame[1] - natural[1]) * 0.5
	x += (natural[0] * scale + frame[0]) * state.obj_pos_x / 1000.0
	y += (natural[1] * scale + frame[1]) * state.obj_pos_y / 1000.0
	return {
		"base": [x, y],
		"position": [x + state.get("quake_x", 0.0), y + state.get("quake_y", 0.0)],
		"scale": [-scale if body and state.flip_h else scale, -scale if body and state.flip_v else scale],
		"rotation": deg_to_rad(state.obj_rotation),
		"flip_h": not body and state.flip_h, "flip_v": not body and state.flip_v
	}
