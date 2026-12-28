@tool
extends Control
# Follows the heading which Godot has just made for a class, and hides it or moves
# it below what the Inspector of NOVELICA adds here. Without that heading nothing
# happens.
enum {HIDE, BELOW}

var _what: int

func _init(what := HIDE) -> void:
	_what = what
	visible = false

func _ready() -> void: _change.call_deferred()

func _change() -> void:
	if not is_inside_tree() or get_index() == 0: return
	var heading := get_parent().get_child(get_index() - 1)
	if not heading.is_class("EditorInspectorCategory"): return
	if _what == HIDE:
		heading.visible = false
		return
	# Up to the first thing which Godot adds by itself.
	var last := get_index()
	while last + 1 < get_parent().get_child_count() and _is_ours(get_parent().get_child(last + 1)): last += 1
	get_parent().move_child(heading, last)

static func _is_ours(node: Node) -> bool:
	var script: Script = node.get_script()
	return script != null and script.resource_path.begins_with("res://addons/novelica_block/")
