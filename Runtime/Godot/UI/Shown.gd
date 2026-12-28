@tool
extends RefCounted
# Whether an element of the UI is shown. A script, the story, a button and Wait
# Input all go through here. While editing, the eye in the scene tree only says
# what the author looks at. What the game begins with is kept apart from it, and
# takes its place while the scene is being saved.

# What the author has decided, while the scene is open in the editor. Never saved.
const KEPT := &"_is_shown"

# The setting of an element which is closed until something opens it, or empty.
static func key_of(node: Node) -> StringName: return node.starts_by() if node.has_method("starts_by") else &""

# With what the game begins, while editing.
static func authored(node: Control) -> bool:
	var key := key_of(node)
	if not key.is_empty(): return node.get(key)
	return node.get_meta(KEPT) if node.has_meta(KEPT) else node.visible

static func author(node: Control, value: bool) -> void:
	for change in changes(node, value): node.set(change[0], change[1])
	if not Engine.is_editor_hint() and key_of(node).is_empty(): node.visible = value

# [[property, value]] with which the author decides. The eye stays as it is.
static func changes(node: Control, value: bool) -> Array:
	var key := key_of(node)
	if not key.is_empty(): return [[key, value]]
	return [["metadata/" + KEPT, value]] if Engine.is_editor_hint() else []

# Whether it is shown at the moment. An element which is on its way out is not.
static func now(node: Control) -> bool: return node.shown_now() if node.has_method("shown_now") else node.visible

static func of(node: Control) -> bool: return authored(node) if Engine.is_editor_hint() else now(node)

# Shows or hides it in the way in which the element does that.
static func apply(node: Control, value: bool) -> void:
	if now(node) == value: return
	if node.has_method("appear") and not Engine.is_editor_hint(): node.appear(value)
	else: node.visible = value

# From a script. The story puts it back when the player moves to another place.
static func put(node: Control, value: bool, fade := 0.0) -> void:
	if Engine.is_editor_hint():
		author(node, value)
		return
	var layer := node.get_parent()
	while layer != null and not layer.has_method("capture_state"): layer = layer.get_parent()
	if layer != null and layer.is_node_ready(): layer.change_shown(node, value, fade)
	else: apply(node, value)

# --- While editing

static func _owned(root: Node) -> Array: return root.find_children("*", "Control", true, true)

# From now on the eye is only for looking.
static func watch(root: Node) -> void:
	for node in _owned(root):
		if key_of(node).is_empty():
			if not node.has_meta(KEPT): node.set_meta(KEPT, node.visible)
		else: node.visible = node.get(key_of(node))

# A node which has come later. Its owner is only known a moment after that.
static func watch_new(root_id: int, node_id: int) -> void:
	# Temporary children may have been freed before the deferred call.
	var root := instance_from_id(root_id) as Node
	var node := instance_from_id(node_id) as Node
	if not is_instance_valid(root) or not is_instance_valid(node) or not node is Control: return
	if node.owner != null and root.is_ancestor_of(node) and key_of(node).is_empty() and not node.has_meta(KEPT): node.set_meta(KEPT, node.visible)

# {element: whether its eye is open}
static func eyes(root: Node) -> Dictionary:
	var result := {}
	for node in _owned(root): result[node] = node.visible
	return result

static func look(eyes_of: Dictionary) -> void:
	for node in eyes_of:
		if is_instance_valid(node): node.visible = eyes_of[node]

static func show_authored(root: Node) -> void:
	for node in _owned(root): node.visible = authored(node)

# Puts what the author has decided into the scene, and gives back what
# after_save() needs.
static func before_save(root: Node) -> Dictionary:
	var result := {}
	for node in _owned(root):
		result[node] = [node.visible, node.get_meta(KEPT) if node.has_meta(KEPT) else null]
		# An element with a setting of its own does not need this one as well.
		node.visible = authored(node) if key_of(node).is_empty() else true
		if node.has_meta(KEPT): node.remove_meta(KEPT)
	return result

static func after_save(before: Dictionary) -> void:
	for node in before:
		if not is_instance_valid(node): continue
		node.visible = before[node][0]
		if before[node][1] != null: node.set_meta(KEPT, before[node][1])
