@tool
extends Control
const TreeData = preload("res://Runtime/Godot/Book/BranchTree.gd")

signal configuration_changed

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if not child_order_changed.is_connected(_changed): child_order_changed.connect(_changed)

func _changed() -> void:
	if not is_inside_tree() or not is_node_ready(): return
	var section := TreeData.section_of(self)
	if section != null: section._queue_sync()
	configuration_changed.emit()

func get_segments() -> Array:
	return TreeData.capture(self).segments

func _exit_tree() -> void:
	request_ready()
