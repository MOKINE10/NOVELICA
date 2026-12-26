@tool
extends RefCounted
# Where the elements of a screen lie. Godot keeps it as anchors and offsets, and
# Core/Layout/ScreenPlace.gd says the same in words for every runtime.
const Fit = preload("res://Core/Layout/ScreenFit.gd")
const Place = preload("res://Core/Layout/ScreenPlace.gd")
# What anchors cannot say: that an element goes with the text window, or that the
# upper left was chosen and is not only where Godot begins.
const FROM := &"novelica_from"
const SIDES := ["left", "top", "right", "bottom"]
const GROW := {0.0: Control.GROW_DIRECTION_END, 0.5: Control.GROW_DIRECTION_BOTH, 1.0: Control.GROW_DIRECTION_BEGIN}

# A seek bar which follows the text window has no place of its own.
static func lies_on_window(node: Node) -> bool:
	var frame := node.get_parent()
	return node.name == &"SeekBar" and frame != null and frame.get_parent() != null and frame.get_parent().get("follow_text_window") == true

# A node which only holds others, as if they were beside it.
static func is_group(node: Node) -> bool:
	return node.get_class() == "Control" and (node.get_script() == null or node.has_method("is_group"))

static func anchor_of(node: Control) -> Array: return SIDES.map(func(side): return node.get("anchor_" + side))
static func offset_of(node: Control) -> Array: return SIDES.map(func(side): return node.get("offset_" + side))

# One of ScreenPlace.from_names(), auto while nobody has chosen, or an empty text
# for anchors which have no name.
static func from_of(node: Control) -> String:
	if node.has_meta(FROM): return node.get_meta(FROM)
	var anchor := anchor_of(node)
	if anchor == [0.0, 0.0, 0.0, 0.0]: return Fit.AUTO
	return Place.write(anchor, [0.0, 0.0, 0.0, 0.0]).get("from", "center" if stretch_of(node) == "both" else "")

static func stretch_of(node: Control) -> String:
	var share := Place.share(anchor_of(node)).map(func(item): return item == Place.STRETCH)
	return {[true, false]: "x", [false, true]: "y", [true, true]: "both"}.get(share, "")

# The place in a frame of this size, with the room which its contents need.
static func rect_of(node: Control, frame: Vector2) -> Rect2:
	var sides := Place.rect(anchor_of(node), offset_of(node), [frame.x, frame.y])
	var rect := Rect2(sides[0], sides[1], sides[2], sides[3])
	var least := node.get_combined_minimum_size()
	for i in 2:
		var more: float = least[i] - rect.size[i]
		if more <= 0.0: continue
		var grow: int = node.grow_horizontal if i == 0 else node.grow_vertical
		if grow != Control.GROW_DIRECTION_END: rect.position[i] -= more if grow == Control.GROW_DIRECTION_BEGIN else more * 0.5
		rect.size[i] = least[i]
	return rect

# Measures a node from elsewhere, without moving it.
static func put(node: Control, anchor: Array, rect: Rect2, frame: Vector2) -> void:
	take(node, anchor, Place.offsets([rect.position.x, rect.position.y, rect.size.x, rect.size.y], anchor, [frame.x, frame.y]))

static func take(node: Control, anchor: Array, offset: Array) -> void:
	# So that the Inspector of Godot shows the anchors as they are.
	if Engine.is_editor_hint() and not node.get_parent() is Container:
		node.set("layout_mode", 1)
		node.set("anchors_preset", -1)
	for i in 4: node.set("anchor_" + SIDES[i], anchor[i])
	for i in 4: node.set("offset_" + SIDES[i], offset[i])
	# What needs more room than it has goes away from the edge.
	if anchor[0] == anchor[2]: node.grow_horizontal = GROW.get(anchor[0], Control.GROW_DIRECTION_BOTH)
	if anchor[1] == anchor[3]: node.grow_vertical = GROW.get(anchor[1], Control.GROW_DIRECTION_BOTH)

static func mark(node: Control, from: String) -> void:
	if from in [Fit.TEXT_WINDOW, "top_left"]: node.set_meta(FROM, from)
	elif node.has_meta(FROM): node.remove_meta(FROM)

# The words of ScreenPlace for a node, and back.
static func write(node: Control) -> Dictionary:
	var result := Place.write(anchor_of(node), offset_of(node), node.has_meta(FROM) and node.get_meta(FROM) == Fit.TEXT_WINDOW)
	if node.rotation != 0.0: result.rotation = snappedf(node.rotation_degrees, 0.0001)
	if node.scale != Vector2.ONE: result.scale = [snappedf(node.scale.x, 0.0001), snappedf(node.scale.y, 0.0001)]
	if result.has("rotation") or result.has("scale"):
		var pivot := node.pivot_offset_ratio + node.pivot_offset / node.size.max(Vector2.ONE)
		result.pivot = [snappedf(pivot.x, 0.0001), snappedf(pivot.y, 0.0001)]
	return result

static func read(node: Control, place: Dictionary) -> void:
	var sides := Place.read(place)
	take(node, sides.anchor, sides.offset)
	mark(node, place.get("from", "") if not place.has("stretch") else "")
	node.rotation_degrees = place.get("rotation", 0.0)
	var larger: Array = place.get("scale", [1, 1])
	node.scale = Vector2(larger[0], larger[1])
	if not place.has("rotation") and not place.has("scale"): return
	var pivot: Array = place.get("pivot", [0.5, 0.5])
	node.pivot_offset = Vector2.ZERO
	node.pivot_offset_ratio = Vector2(pivot[0], pivot[1])

# Gives every element which nobody has measured yet the nearest side or corner.
# Those which lie close to each other get the same one. Nothing moves.
#   window: as for ScreenFit.anchor. frame: the size of parent in the base.
# Returns the nodes which have changed.
static func choose(parent: Node, frame: Vector2, window := []) -> Array:
	var result := []
	if parent is Container: return result
	var nodes := parent.get_children().filter(func(child): return child is Control and not child.top_level and not lies_on_window(child))
	var open := nodes.filter(func(child): return from_of(child) == Fit.AUTO)
	var base := [frame.x, frame.y]
	var rects := open.map(func(child):
		var rect := rect_of(child, frame)
		# A group without a size of its own is as large as what it holds.
		if rect.size == Vector2.ZERO:
			for nested in child.get_children():
				if nested is Control: rect = Rect2(rect.position + nested.position, nested.size) if rect.size == Vector2.ZERO else rect.merge(Rect2(child.position + nested.position, nested.size))
		return [rect.position.x, rect.position.y, rect.size.x, rect.size.y])
	var shares := Fit.anchors(rects, open.map(func(_child): return Fit.AUTO), window, base)
	for i in open.size():
		var child: Control = open[i]
		var whole := Fit.spans(rects[i], base)
		var anchor := range(4).map(func(side): return float(side / 2) if whole[side % 2] else shares[i][side % 2])
		if not window.is_empty() and whole == [false, false] and Fit._on_window(rects[i], window): mark(child, Fit.TEXT_WINDOW)
		elif anchor != [0.0, 0.0, 0.0, 0.0]: put(child, anchor, rect_of(child, frame), frame)
		else: continue
		result.append(child)
	for child in nodes:
		# Also inside of a panel whose size follows the screen.
		if is_group(child) or not stretch_of(child).is_empty() and child.has_method("is_open"): result.append_array(choose(child, rect_of(child, frame).size, window if rect_of(child, frame) == Rect2(Vector2.ZERO, frame) else []))
	return result
