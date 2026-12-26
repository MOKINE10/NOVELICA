@tool
extends RefCounted
# How the parts of a UI frame are placed, as plain numbers. Every runtime which
# follows these rules puts a part in the same place.
#
# rules: direction "row", "column" or "grid", columns, gap [between columns,
#        between rows], align [horizontal, vertical], padding [left, top, right, bottom]
# items: [{"min": [w, h], "grow": share of the free space, 0 for none,
#        "align_self": optional, as align}], in their order, without hidden ones.

const STRETCH := "stretch"
const POSITIONS := {"start": 0.0, "center": 0.5, "end": 1.0}

static func rules(data: Dictionary) -> Dictionary:
	return {"direction": data.get("direction", "column"), "columns": maxi(1, int(data.get("columns", 1))),
		"gap": pair(data.get("gap", 0)), "align": pair(data.get("align", STRETCH)), "padding": sides(data.get("padding", 0))}

# The places of the parts with these names, in the order of the rule "order".
static func sorted(data: Dictionary, names: Array) -> Array:
	var result := range(names.size())
	var order: Array = data.get("order", [])
	if order.is_empty(): return result
	var rank := func(i): return order.find(names[i]) if names[i] in order else order.size()
	result.sort_custom(func(a, b): return a < b if rank.call(a) == rank.call(b) else rank.call(a) < rank.call(b))
	return result

static func pair(value: Variant) -> Array:
	return value if value is Array else [value, value]

static func sides(value: Variant) -> Array:
	return value if value is Array else [value, value, value, value]

static func minimum(data: Dictionary, items: Array) -> Array:
	var r := rules(data)
	var size := [0.0, 0.0]
	if r.direction == "grid":
		var columns := mini(r.columns, items.size())
		var widths := []
		var heights := []
		for i in items.size():
			if i < columns: widths.append(0.0)
			if i % r.columns == 0: heights.append(0.0)
			widths[i % r.columns] = maxf(widths[i % r.columns], items[i].min[0])
			heights[-1] = maxf(heights[-1], items[i].min[1])
		size = [_sum(widths) + r.gap[0] * maxi(0, widths.size() - 1), _sum(heights) + r.gap[1] * maxi(0, heights.size() - 1)]
	else:
		var main := 0 if r.direction == "row" else 1
		for item in items:
			size[main] += item.min[main]
			size[1 - main] = maxf(size[1 - main], item.min[1 - main])
		size[main] += r.gap[main] * maxi(0, items.size() - 1)
	return [size[0] + r.padding[0] + r.padding[2], size[1] + r.padding[1] + r.padding[3]]

# The place of every item as [x, y, w, h].
static func arrange(data: Dictionary, items: Array, size: Array) -> Array:
	var r := rules(data)
	var area := [float(r.padding[0]), float(r.padding[1]), maxf(0.0, size[0] - r.padding[0] - r.padding[2]), maxf(0.0, size[1] - r.padding[1] - r.padding[3])]
	if r.direction == "grid": return _grid(r, items, area)
	var main := 0 if r.direction == "row" else 1
	var stretched: bool = r.align[main] == STRETCH
	var lengths := _lengths(items, main, area[2 + main] - r.gap[main] * maxi(0, items.size() - 1), stretched)
	var used: float = _sum(lengths) + r.gap[main] * maxi(0, items.size() - 1)
	var at: float = area[main]
	# Growing items leave nothing to align.
	if not stretched: at += floorf(maxf(0.0, area[2 + main] - used) * POSITIONS.get(r.align[main], 0.0))
	var result := []
	for i in items.size():
		var rect := [0.0, 0.0, 0.0, 0.0]
		rect[main] = at
		rect[2 + main] = lengths[i]
		_across(rect, 1 - main, area, items[i], r.align)
		result.append(rect)
		at += lengths[i] + r.gap[main]
	return result

# Shares the free space by grow. An item whose share is below its minimum keeps
# the minimum, and the others share the rest. Lengths stay whole numbers.
static func _lengths(items: Array, axis: int, room: float, stretched: bool) -> Array:
	var result := items.map(func(item): return float(item.min[axis]))
	var growing := []
	if stretched:
		for i in items.size():
			if items[i].get("grow", 0) > 0: growing.append(i)
	var free := maxf(0.0, room - _sum(result))
	for i in growing: free += result[i]
	while not growing.is_empty():
		var total := 0.0
		for i in growing: total += items[i].grow
		var error := 0.0
		var refused := -1
		for i in growing:
			var share: float = free * items[i].grow / total
			var length := floorf(share)
			error += share - length
			if length < items[i].min[axis]:
				refused = i
				break
			if error >= 1.0:
				length += 1.0
				error -= 1.0
			result[i] = length
		if refused < 0: break
		result[refused] = float(items[refused].min[axis])
		free -= result[refused]
		growing.erase(refused)
	return result

# The other direction: the whole room, or the minimum at one side.
static func _across(rect: Array, axis: int, area: Array, item: Dictionary, align: Array) -> void:
	var how: String = pair(item.get("align_self", align))[axis]
	rect[axis] = area[axis]
	rect[2 + axis] = maxf(area[2 + axis], item.min[axis])
	if how == STRETCH: return
	rect[2 + axis] = item.min[axis]
	rect[axis] += floorf(maxf(0.0, area[2 + axis] - item.min[axis]) * POSITIONS.get(how, 0.0))

# Columns of one width, unless an item needs more. A last row which is not full
# follows the horizontal align.
static func _grid(r: Dictionary, items: Array, area: Array) -> Array:
	if items.is_empty(): return []
	var widths := []
	# Stretched, a few items fill the room. Otherwise they keep the width of a column.
	var columns: int = mini(r.columns, items.size()) if r.align[0] == STRETCH else r.columns
	for i in columns:
		var least := 0.0
		for k in range(i, items.size(), r.columns): least = maxf(least, items[k].min[0])
		widths.append({"min": [least, 0.0], "grow": 1})
	widths = _lengths(widths, 0, area[2] - r.gap[0] * (columns - 1), true)
	var result := []
	var y: float = area[1]
	for first in range(0, items.size(), r.columns):
		var row := items.slice(first, first + r.columns)
		var height := 0.0
		for item in row: height = maxf(height, item.min[1])
		var used: float = _sum(widths.slice(0, row.size())) + r.gap[0] * (row.size() - 1)
		var x: float = area[0] + floorf(maxf(0.0, area[2] - used) * POSITIONS.get(r.align[0], 0.0))
		for i in row.size():
			result.append([x, y, widths[i], height])
			x += widths[i] + r.gap[0]
		y += height + r.gap[1]
	return result

static func _sum(values: Array) -> float:
	var total := 0.0
	for value in values: total += value
	return total
