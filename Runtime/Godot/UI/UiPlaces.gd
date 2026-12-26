@tool
extends RefCounted
# Where elements lie among each other, as the placing of their designs says.
const Styles = preload("res://Runtime/Godot/UI/UiStyles.gd")
const Fit = preload("res://Core/Layout/ScreenFit.gd")

# A node which only holds others, as if they were beside it.
static func is_group(node: Node) -> bool:
	return node.get_class() == "Control" and (node.get_script() == null or node.has_method("is_group"))

static func _layer_of(node: Node) -> int:
	return int(Styles.of(node).placing(node.design_name()).layer) if node.has_method("design_name") and not node.design_name().is_empty() else 0

# Elements whose design has a higher layer lie further ahead, and take the
# clicks. Those of the same layer keep the order of the scene.
static func sort(parent: Node) -> void:
	var nodes := parent.get_children()
	for node in nodes:
		if is_group(node): sort(node)
	if parent is Container: return
	var layers := nodes.map(_layer_of)
	if layers.all(func(value): return value == 0): return
	var order := range(nodes.size())
	order.sort_custom(func(a, b): return a < b if layers[a] == layers[b] else layers[a] < layers[b])
	for i in order.size(): parent.move_child(nodes[order[i]], i)

# Which edge the place of an element is measured from, as its design says.
static func reference_of(node: Control) -> String:
	if not node.has_method("design_name") or node.design_name().is_empty(): return Fit.AUTO
	return Styles.of(node).placing(node.design_name()).reference
