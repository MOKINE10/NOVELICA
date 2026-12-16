@tool
extends Label

var _size_update_queued := false


func _ready() -> void:
	minimum_size_changed.connect(_queue_size_update)
	_queue_size_update()


func _queue_size_update() -> void:
	if _size_update_queued:
		return
	_size_update_queued = true
	call_deferred("_update_display_size")


func _update_display_size() -> void:
	_size_update_queued = false
	if not is_inside_tree():
		return

	var content_size := get_combined_minimum_size()
	size = content_size
	pivot_offset = content_size / 2.0
	var ancestor := get_parent()
	while ancestor:
		if ancestor.has_method("notify_texture_size"):
			ancestor.notify_texture_size(content_size)
			return
		ancestor = ancestor.get_parent()
