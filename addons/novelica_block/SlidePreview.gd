@tool
extends CheckBox

var block: Control
var entry: Resource
var index: int
var _editing := false
var _preview: Control

func _ready() -> void:
	text = "Preview From"
	tooltip_text = "Keep the Slide start pose visible after editing. Play or Reset returns to the normal view."
	toggled.connect(_refresh)
	visibility_changed.connect(_visibility_changed)
	block.configuration_changed.connect(_refresh)
	block.preview_ended.connect(_clear)
	block.playback_changed.connect(_update_availability)
	_update_availability()

func _update_availability() -> void:
	disabled = block.playing

func watch(editor: EditorProperty) -> void:
	for spin in editor.find_children("*", "EditorSpinSlider", true, false):
		spin.grabbed.connect(_begin_edit)
		spin.ungrabbed.connect(_end_edit)
		spin.value_focus_entered.connect(_begin_edit)
		spin.value_focus_exited.connect(_end_edit)

func _begin_edit() -> void:
	_editing = true
	_refresh()

func _end_edit() -> void:
	_editing = false
	_refresh()

func _visibility_changed() -> void:
	if not is_visible_in_tree():
		_clear()

func _clear() -> void:
	_editing = false
	set_pressed_no_signal(false)
	_refresh()

func _refresh(_pressed := false) -> void:
	if not is_instance_valid(block) or block.playing or index >= block.objects.size() or block.objects[index] != entry:
		return
	# Only the generated display changes. Rebuilds replace it on every property edit.
	var obj = block.get_object(index)
	if not is_instance_valid(obj): return
	var show_from := button_pressed or _editing
	if not show_from and obj != _preview: return
	_preview = obj if show_from else null
	obj.obj_pos_x = entry.slide_from_x if show_from else entry.obj_pos_x
	obj.obj_pos_y = entry.slide_from_y if show_from else entry.obj_pos_y
	obj.obj_scale = entry.slide_from_scale if show_from else entry.obj_scale
	obj.obj_rotation = entry.slide_from_rotation if show_from else entry.obj_rotation

func _exit_tree() -> void:
	if is_instance_valid(block):
		block.configuration_changed.disconnect(_refresh)
		block.preview_ended.disconnect(_clear)
		block.playback_changed.disconnect(_update_availability)
	_clear()
