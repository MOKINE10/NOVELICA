@tool
extends RefCounted
# How a game drawn for one size is shown in a window of any size and shape.
# Everything is plain numbers, so that every runtime shows the same.
#
# The base is the size for which the author draws the game. The area is what the
# window shows, in units of the game. It is never smaller than the base, so
# whatever fits into the base has room in every window.

# The base unless the author chooses another one.
const BASE := [1920.0, 1080.0]
const LARGEST := 16384
const CONTAIN := "Contain"
const COVER := "Cover"
const STRETCH := "Stretch"
const RESPONSIVE := "Responsive"
const FITS := [CONTAIN, COVER, STRETCH, RESPONSIVE]
# What Responsive does with the pictures on a screen which is taller than the base.
const ZOOM := "Zoom"
const SHOW_MORE := "Show More"
# ui_scale is in percent. The ratios limit Responsive, with bars outside.
const DISPLAY := {"size": [1920, 1080], "fit": CONTAIN, "pictures": ZOOM, "ui_scale": 100, "narrowest": [4, 3], "widest": [12, 5], "bars": "#000000", "bars_image": "", "bars_image_mode": COVER, "bars_image_tint": "#ffffffff", "min_window": [640, 360]}
# The usual limits, compared with the shape of the base. They give the numbers of
# DISPLAY for 1920 x 1080.
const NARROWEST := [3, 4]
const WIDEST := [27, 20]
const LEAST_WINDOW := 640
# The same as the author's, chosen by the player on top of it.
const PLAYER := [80.0, 130.0]
const AUTHOR := [50.0, 200.0]

# The side or corner from which a position is measured. Auto takes the nearest.
# text_window goes with the text window, as does what lies on it or close to it.
const AUTO := "auto"
const TEXT_WINDOW := "text_window"
const NEAR := 80.0
# Larger elements, as a share of the screen, do not hold others together.
const SMALL := 0.2
const REFERENCES := {"top_left": [0.0, 0.0], "top": [0.5, 0.0], "top_right": [1.0, 0.0], "left": [0.0, 0.5], "center": [0.5, 0.5], "right": [1.0, 0.5],
	"bottom_left": [0.0, 1.0], "bottom": [0.5, 1.0], "bottom_right": [1.0, 1.0]}

# DISPLAY for a game of another size.
static func usual(size: Array) -> Dictionary:
	var width := int(size[0])
	var height := int(size[1])
	var larger := float(maxi(width, height))
	return DISPLAY.merged({"size": [width, height], "narrowest": _ratio(width * NARROWEST[0], height * NARROWEST[1]), "widest": _ratio(width * WIDEST[0], height * WIDEST[1]),
		"min_window": [roundi(LEAST_WINDOW * width / larger), roundi(LEAST_WINDOW * height / larger)]}, true)

static func _ratio(a: int, b: int) -> Array:
	var x := a
	var y := b
	while y != 0:
		var rest := x % y
		x = y
		y = rest
	return [a / x, b / x]

# What the author has set, with the usual values for the rest.
static func full(display: Dictionary) -> Dictionary:
	var size: Variant = display.get("size", DISPLAY.size)
	return (usual(size) if size_problem(size).is_empty() else DISPLAY).merged(display, true).duplicate(true)

static func base_of(display: Dictionary) -> Array: return [float(display.size[0]), float(display.size[1])]

# area: the size of the game in its own units. rect: where it lies in the window
# [left, top, width, height], in pixels. scale: pixels per unit, across and down.
static func layout(window: Array, display := DISPLAY) -> Dictionary:
	var width := maxf(1.0, window[0])
	var height := maxf(1.0, window[1])
	var shape := width / height
	var base := base_of(display)
	var usual_shape: float = base[0] / base[1]
	if display.fit == STRETCH: return {"area": base, "rect": [0.0, 0.0, width, height], "scale": [width / base[0], height / base[1]]}
	if display.fit == CONTAIN: shape = usual_shape
	elif display.fit == RESPONSIVE:
		var least: float = display.narrowest[0] / float(display.narrowest[1])
		shape = clampf(shape, least, maxf(least, display.widest[0] / float(display.widest[1])))
	var shown := [minf(width, height * shape), minf(height, width / shape)]
	# Whole pixels, so that no edge is soft.
	shown = [roundf(shown[0]), roundf(shown[1])]
	var area := [roundf(base[1] * shape), base[1]] if shape >= usual_shape else [base[0], roundf(base[0] / shape)]
	return {"area": area, "rect": [floorf((width - shown[0]) * 0.5), floorf((height - shown[1]) * 0.5), shown[0], shown[1]],
		"scale": [shown[0] / area[0], shown[1] / area[1]]}

# Where the pictures of the story lie in the area. size is the frame in which
# they are placed, before scale. Cover keeps the frame of the author and lets it
# go over the edge. Responsive always has its full height, so that a character
# stands on the lower edge of every screen. With Show More a taller screen does
# not enlarge them: it shows what the pictures have above and below the base.
# whole: of a background or a video, which fills the area.
static func pictures(area: Array, fit: String, base := BASE, shown := ZOOM, whole := false) -> Dictionary:
	if fit == RESPONSIVE and shown == SHOW_MORE:
		if whole: return {"size": [area[0], area[1]], "scale": 1.0, "position": [0.0, 0.0]}
		return {"size": [area[0], base[1]], "scale": 1.0, "position": [0.0, (area[1] - base[1]) * 0.5]}
	if fit == RESPONSIVE:
		var high: float = maxf(0.0001, area[1] / base[1])
		return {"size": [area[0] / high, base[1]], "scale": high, "position": [0.0, 0.0]}
	var least := minf(area[0] / base[0], area[1] / base[1])
	var scale := maxf(area[0] / base[0], area[1] / base[1]) if fit == COVER else least
	return {"size": base.duplicate(), "scale": scale, "position": [(area[0] - base[0] * scale) * 0.5, (area[1] - base[1] * scale) * 0.5]}

# The frame for texts and buttons, which are shown larger by scale. One which
# needs more room than there is becomes smaller.
static func texts(area: Array, scale: float, needed := [0.0, 0.0]) -> Dictionary:
	for i in 2:
		if needed[i] > 0.0 and area[i] > 0.0: scale = minf(scale, area[i] / float(needed[i]))
	return {"size": [area[0] / scale, area[1] / scale], "scale": scale}

# The share of the free room, across and down, which moves a rect [x, y, w, h] of
# the base. In the middle third it stays in the middle.
# window: the place of the text window and the edge it is measured from itself.
static func anchor(rect: Array, reference := AUTO, window := [], base := BASE) -> Array:
	if REFERENCES.has(reference): return REFERENCES[reference]
	if not window.is_empty():
		if reference == TEXT_WINDOW or _on_window(rect, window): return anchor(window[0], window[1], [], base)
	return range(2).map(func(i):
		var middle: float = (rect[i] + rect[i + 2] * 0.5) / base[i]
		return 0.0 if middle < 1.0 / 3.0 else 1.0 if middle > 2.0 / 3.0 else 0.5)

static func _on_window(rect: Array, window: Array) -> bool:
	return not window.is_empty() and range(2).all(func(i):
		var middle: float = rect[i] + rect[i + 2] * 0.5
		return middle >= window[0][i] - NEAR and middle <= window[0][i] + window[0][i + 2] + NEAR)

# The same for all elements of a screen. Those which lie close to each other stay
# together, measured from the edge which is nearest to all of them. references: a
# word for each rect.
static func anchors(rects: Array, references: Array, window := [], base := BASE) -> Array:
	var group := range(rects.size())
	var joins := range(rects.size()).filter(func(i): return references[i] == AUTO and rects[i][2] * rects[i][3] <= base[0] * base[1] * SMALL and spans(rects[i], base) == [false, false] and not _on_window(rects[i], window))
	for a in joins:
		for b in joins:
			if a >= b or group[a] == group[b] or not _beside(rects[a], rects[b]): continue
			var from: int = group[b]
			for i in group.size():
				if group[i] == from: group[i] = group[a]
	return range(rects.size()).map(func(i):
		var all: Array = rects[i].duplicate()
		for other in group.size():
			if group[other] != group[i]: continue
			for axis in 2:
				var end := maxf(all[axis] + all[axis + 2], rects[other][axis] + rects[other][axis + 2])
				all[axis] = minf(all[axis], rects[other][axis])
				all[axis + 2] = end - all[axis]
		return anchor(all, references[i], window, base))

# Next to each other with a small gap, and not one over the other.
static func _beside(a: Array, b: Array) -> bool:
	var gaps := range(2).map(func(i): return maxf(a[i], b[i]) - minf(a[i] + a[i + 2], b[i] + b[i + 2]))
	return maxf(gaps[0], gaps[1]) >= 0.0 and maxf(gaps[0], gaps[1]) <= NEAR

# The largest scale up to the wanted one at which no elements meet which are
# apart, and none leaves the screen. A share below 0 stretches the element.
static func roomy(rects: Array, shares: Array, area: Array, wanted: float, base := BASE) -> float:
	var free := func(scale: float) -> bool:
		var size := [area[0] / scale, area[1] / scale]
		var placed := range(rects.size()).map(func(i): return _placed(rects[i], shares[i], size, base))
		for a in rects.size():
			for i in 2:
				if rects[a][i] >= 0.0 and rects[a][i] + rects[a][i + 2] <= base[i] and (placed[a][i] < -0.5 or placed[a][i] + placed[a][i + 2] > size[i] + 0.5): return false
			for b in a:
				if not _meets(rects[a], rects[b]) and _meets(placed[a], placed[b]): return false
		return true
	var scale := wanted
	while scale > 1.0 and not free.call(scale): scale = maxf(1.0, scale - 0.01)
	return scale

static func _meets(a: Array, b: Array) -> bool: return range(2).all(func(i): return a[i] < b[i] + b[i + 2] - 0.5 and b[i] < a[i] + a[i + 2] - 0.5)

# Whether a rect reaches over the whole base, across and down. It then does so
# in every area.
static func spans(rect: Array, base := BASE) -> Array:
	return range(2).map(func(i): return rect[i] <= 0.0 and rect[i] + rect[i + 2] >= base[i])

# The place in a frame of another size.
static func moved(rect: Array, frame: Array, reference := AUTO, base := BASE) -> Array:
	return _placed(rect, anchor(rect, reference, [], base), frame, base)

static func _placed(rect: Array, share: Array, frame: Array, base: Array) -> Array:
	var whole := spans(rect, base)
	var result := rect.duplicate()
	for i in 2:
		var room: float = frame[i] - base[i]
		if whole[i] or share[i] < 0.0: result[i + 2] += room
		else: result[i] += share[i] * room
	return result

# What is wrong with the settings, or an empty text.
static func problem(display: Dictionary) -> String:
	if not size_problem(display.size).is_empty(): return size_problem(display.size)
	if display.fit not in FITS: return "fit must be one of " + ", ".join(FITS)
	if display.pictures not in [ZOOM, SHOW_MORE]: return "pictures must be Zoom or Show More"
	if not _number(display.ui_scale) or display.ui_scale < AUTHOR[0] or display.ui_scale > AUTHOR[1]: return "ui_scale must be a number from %d to %d" % AUTHOR
	for key in ["narrowest", "widest", "min_window"]:
		if not display[key] is Array or display[key].size() != 2 or not display[key].all(func(value): return _number(value) and value > 0): return key + " needs 2 numbers above 0"
	if display.narrowest[0] * display.widest[1] > display.widest[0] * display.narrowest[1]: return "narrowest must not be wider than widest"
	if not display.bars is String or not display.bars.is_valid_html_color(): return "bars must be a color such as #000000"
	if not display.bars_image_tint is String or not display.bars_image_tint.is_valid_html_color(): return "bars_image_tint must be a color such as #ffffffff"
	if display.bars_image_mode not in [COVER, "Tile"]: return "bars_image_mode must be Cover or Tile"
	return "" if display.bars_image is String else "bars_image must be a text"

static func size_problem(size: Variant) -> String:
	return "" if size is Array and size.size() == 2 and size.all(func(value): return _number(value) and value == floorf(value) and value >= 100 and value <= LARGEST) else "size needs 2 whole numbers from 100 to %d" % LARGEST

static func _number(value: Variant) -> bool: return value is float or value is int
