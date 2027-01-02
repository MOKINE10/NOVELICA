@tool
extends RefCounted
# How strongly the author has an element of a UI or a screen drawn, in percent.
# The story and the motions use the alpha of the node from 0 to 1. They do not
# know of this: it is multiplied here, when their value goes to the node.
const Layout = preload("res://Core/Layout/ObjectLayout.gd")
const KEY := &"novelica_opacity"
const FULL := 100.0

static func of(node: Control) -> float: return node.get_meta(KEY, FULL)

static func _factor(node: Control) -> float: return Layout.opacity(of(node))

# The alpha as the story knows it.
static func read(node: Control, drawn: float) -> float:
	var factor := _factor(node)
	if factor == 1.0: return drawn
	return snappedf(drawn / factor, 0.0001) if factor > 0.0 else 1.0

static func drawn(node: Control, alpha: float) -> float: return alpha * _factor(node)

static func put(node: Control, percent: float) -> void:
	var alpha := read(node, node.modulate.a)
	if percent == FULL: node.remove_meta(KEY)
	else: node.set_meta(KEY, percent)
	node.modulate.a = drawn(node, alpha)

# Whether the color of the node says more than that.
static func is_all(node: Control) -> bool: return node.modulate.is_equal_approx(Color(1.0, 1.0, 1.0, _factor(node)))
