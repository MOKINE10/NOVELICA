@tool
extends RefCounted
# While editing, only the selected screen is seen. The nodes themselves are
# hidden, so that nothing behind them can be clicked, and get back what the
# author has set before anything is saved.
const Places = preload("res://Runtime/Godot/UI/UiPlaces.gd")

# {the id of a parent: {child: what the author has set}}
static var _hidden := {}

# Hides everything else in the list.
static func only(parent: Node, shown: Node, list: Array) -> void:
	var known: Dictionary = _hidden.get_or_add(parent.get_instance_id(), {})
	for child in known.keys():
		# Shown again by the author.
		if not is_instance_valid(child) or child.visible: known.erase(child)
		elif child == shown or child not in list:
			child.visible = known[child]
			known.erase(child)
	for child in list:
		if child == shown or known.has(child) or not child.visible: continue
		known[child] = true
		child.visible = false

static func restore(parent: Node) -> void:
	if parent == null: return
	var known: Dictionary = _hidden.get(parent.get_instance_id(), {})
	for child in known:
		if is_instance_valid(child): child.visible = known[child]
	_hidden.erase(parent.get_instance_id())

# The screens of a Book: what lies directly below UI/Root, holds other elements
# and is as large as the screen.
static func screens_of(root: Node) -> Array:
	return root.get_children().filter(func(child): return child is Control and (Places.is_group(child) or child is NovelicaPanel) and Places.stretch_of(child) == "both")
