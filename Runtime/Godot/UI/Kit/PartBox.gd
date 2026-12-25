@tool
extends Container
# Places the parts of a UI frame by the rules of Style.json.
const Layout = preload("res://Core/UI/UiLayout.gd")
const RULES := &"part_rules"

var rules := {}:
	set(value):
		rules = value
		update_minimum_size()
		queue_sort()
# Keeps this width in the middle, for example to spare the room of a scroll bar.
var fixed_width := 0.0:
	set(value):
		if fixed_width == value: return
		fixed_width = value
		queue_sort()

func _init() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE

func _parts() -> Array:
	return get_children(true).filter(func(child): return child is Control and child.visible and not child.top_level)

func _items(parts: Array) -> Array:
	return parts.map(func(part):
		var least: Vector2 = part.get_combined_minimum_size()
		var item := {"min": [least.x, least.y]}
		item.merge(part.get_meta(RULES, {}))
		return item)

func _get_minimum_size() -> Vector2:
	var size := Layout.minimum(rules, _items(_parts()))
	return Vector2(size[0], size[1])

func _notification(what: int) -> void:
	if what != NOTIFICATION_SORT_CHILDREN: return
	var parts := _parts()
	var width := size.x if fixed_width <= 0.0 else minf(size.x, fixed_width)
	var left := floorf((size.x - width) / 2.0)
	var places := Layout.arrange(rules, _items(parts), [width, size.y])
	for i in parts.size():
		fit_child_in_rect(parts[i], Rect2(left + places[i][0], places[i][1], places[i][2], places[i][3]))
