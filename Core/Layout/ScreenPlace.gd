@tool
extends RefCounted
# Where an element lies in the frame around it, as UI.json and Screens.json say:
# from which side or corner it is measured, how far away it is, and how large.
#
#   {"from": "top_right", "distance": [40, 30], "size": [160, 80]}
#   {"from": "bottom", "stretch": "x", "margin": [60, 60], "distance": [0, 40], "size": [0, 120]}
#
# distance goes from that side of the frame to the same side of the element, and
# from middle to middle in the center. One unit is one pixel of the base size of
# the game. margin leaves this much room at both ends of a stretched direction:
# [left, right], [top, bottom], or all four as left, top, right, bottom.
# text_window is measured from the upper left, and goes with the text window
# when the shape of the screen changes.
#
# rotation is in degrees. pivot is the point which stays in place while the
# element is turned or scaled, as a share of its size.
#
# A runtime needs no more than shares and offsets of the four sides, which
# read() gives: side = share * frame + offset.

const Fit = preload("res://Core/Layout/ScreenFit.gd")
const STRETCHES := {"x": [true, false], "y": [false, true], "both": [true, true]}
const KEYS := ["from", "stretch", "margin", "distance", "size", "rotation", "scale", "pivot"]
# For a place which is not one of the nine, for example a third of the frame.
const RAW := ["anchor", "offset", "rotation", "scale", "pivot"]
# As the share of a direction which is stretched.
const STRETCH := -1.0

static func from_names() -> Array: return Fit.REFERENCES.keys() + [Fit.TEXT_WINDOW]

# What is wrong, or an empty text.
static func problem(place: Variant) -> String:
	if not place is Dictionary: return "place must be an object"
	var raw: bool = place.has("anchor") or place.has("offset")
	for key in place:
		if key not in (RAW if raw else KEYS): return "unknown place entry %s. Known are %s" % [key, ", ".join(RAW if raw else KEYS)]
	for key in ["anchor", "offset"]:
		if place.has(key) and not _numbers(place[key], 4): return key + " needs 4 numbers"
	if place.has("from") and place.from not in from_names(): return "from must be one of " + ", ".join(from_names())
	if place.has("stretch") and not STRETCHES.has(place.stretch): return "stretch must be one of " + ", ".join(STRETCHES.keys())
	if place.has("stretch") and place.get("from") == Fit.TEXT_WINDOW: return "stretch cannot go with the text window"
	if place.has("margin"):
		if not place.has("stretch"): return "margin needs stretch"
		var count := 4 if place.stretch == "both" else 2
		if not _numbers(place.margin, count): return "margin needs %d numbers" % count
	for key in ["distance", "size", "scale", "pivot"]:
		if place.has(key) and not _numbers(place[key], 2): return key + " needs 2 numbers"
	if place.has("size") and place.size.any(func(item): return item < 0): return "size must not be below 0"
	return "rotation must be a number" if place.has("rotation") and not _number(place.rotation) else ""

static func _number(value: Variant) -> bool: return value is float or value is int
static func _numbers(value: Variant, count: int) -> bool: return value is Array and value.size() == count and value.all(_number)

# {"anchor", "offset"}: left, top, right, bottom.
static func read(place: Dictionary) -> Dictionary:
	if place.has("anchor") or place.has("offset"): return {"anchor": place.get("anchor", [0, 0, 0, 0]).duplicate(), "offset": place.get("offset", [0, 0, 0, 0]).duplicate()}
	var from: Array = Fit.REFERENCES.get(place.get("from", "top_left"), [0.0, 0.0])
	var stretch: Array = STRETCHES.get(place.get("stretch", ""), [false, false])
	var margin: Array = place.get("margin", [0, 0, 0, 0])
	var distance: Array = place.get("distance", [0, 0])
	var size: Array = place.get("size", [0, 0])
	var result := {"anchor": [0.0, 0.0, 0.0, 0.0], "offset": [0.0, 0.0, 0.0, 0.0]}
	for i in 2:
		var near: float = 0.0
		var far: float = 0.0
		if stretch[i]:
			var ends := [margin[i], margin[i + 2]] if stretch[0] and stretch[1] else margin
			near = ends[0]
			far = -ends[1]
			result.anchor[i + 2] = 1.0
		else:
			near = distance[i] if from[i] == 0.0 else -distance[i] - size[i] if from[i] == 1.0 else distance[i] - size[i] * 0.5
			far = near + size[i]
			result.anchor[i] = from[i]
			result.anchor[i + 2] = from[i]
		result.offset[i] = near
		result.offset[i + 2] = far
	return result

# The same back. window: whether it goes with the text window.
static func write(anchor: Array, offset: Array, window := false) -> Dictionary:
	var stretch := range(2).map(func(i): return anchor[i] == 0.0 and anchor[i + 2] == 1.0)
	if range(2).any(func(i): return not stretch[i] and (anchor[i] != anchor[i + 2] or anchor[i] not in [0.0, 0.5, 1.0])): return {"anchor": anchor.map(_short), "offset": offset.map(_short)}
	if window and not stretch[0] and not stretch[1]:
		return {"from": Fit.TEXT_WINDOW, "distance": [_short(offset[0]), _short(offset[1])], "size": range(2).map(func(i): return _short(offset[i + 2] - offset[i]))}
	if stretch[0] and stretch[1]: return {"stretch": "both", "margin": [offset[0], offset[1], -offset[2], -offset[3]].map(_short)}
	var from := range(2).map(func(i): return 0.5 if stretch[i] else anchor[i])
	var result := {"from": Fit.REFERENCES.find_key(from)}
	for i in 2:
		if stretch[i]:
			result.stretch = "x" if i == 0 else "y"
			result.margin = [_short(offset[i]), _short(-offset[i + 2])]
	result.distance = range(2).map(func(i):
		if stretch[i]: return 0.0
		return _short(offset[i] if from[i] == 0.0 else -offset[i + 2] if from[i] == 1.0 else (offset[i] + offset[i + 2]) * 0.5))
	result.size = range(2).map(func(i): return 0.0 if stretch[i] else _short(offset[i + 2] - offset[i]))
	return result

static func _short(value: float) -> float: return snappedf(value, 0.0001) + 0.0

# [x, y, width, height] in a frame of this size.
static func rect(anchor: Array, offset: Array, frame: Array) -> Array:
	var sides := range(4).map(func(i): return anchor[i] * frame[i % 2] + offset[i])
	return [sides[0], sides[1], sides[2] - sides[0], sides[3] - sides[1]]

# The offsets which keep a rect where it is, measured by other shares.
static func offsets(rect_of: Array, anchor: Array, frame: Array) -> Array:
	return range(4).map(func(i): return rect_of[i % 2] + (rect_of[i] if i > 1 else 0.0) - anchor[i] * frame[i % 2])

# Four shares for one of the names, with the directions which are stretched.
static func anchor_of(from: String, stretch := "") -> Array:
	var share: Array = Fit.REFERENCES.get(from, [0.0, 0.0])
	var both: Array = STRETCHES.get(stretch, [false, false])
	return range(4).map(func(i): return float(i / 2) if both[i % 2] else share[i % 2])

# How the free room of a larger frame moves an element, for ScreenFit.roomy.
static func share(anchor: Array) -> Array:
	return range(2).map(func(i): return STRETCH if anchor[i] < anchor[i + 2] else anchor[i])
