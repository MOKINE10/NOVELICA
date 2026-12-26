@tool
extends RefCounted
# How a picture of any shape fills an area of any other shape.
const COVER := "Cover"
const CONTAIN := "Contain"
const STRETCH := "Stretch"

# The part of the picture which the area shows, as shares of its size around the
# middle. Below 1 the picture is cut there, above 1 the area reaches beyond it.
static func shown(picture: Array, area: Array, fit := COVER) -> Array:
	if fit == STRETCH or picture.min() <= 0.0 or area.min() <= 0.0: return [1.0, 1.0]
	var ratio: float = (area[0] / float(area[1])) / (picture[0] / float(picture[1]))
	return [minf(1.0, ratio), minf(1.0, 1.0 / ratio)] if fit == COVER else [maxf(1.0, ratio), maxf(1.0, 1.0 / ratio)]
