@tool
extends EditorProperty

var fade_in := CheckBox.new()
var fade_out := CheckBox.new()

func _init() -> void:
	name_split_ratio = 0.30
	var row := HFlowContainer.new()
	row.add_theme_constant_override("h_separation", 0)
	add_child(row)
	var group := ButtonGroup.new()
	group.allow_unpress = false
	fade_in.text = "Fade In"
	fade_out.text = "Fade Out"
	for button in [fade_in, fade_out]:
		button.button_group = group
		row.add_child(button)
		add_focusable(button)
		button.pressed.connect(_choose.bind(button == fade_in))

func _choose(inward: bool) -> void:
	if get_edited_object().get(get_edited_property()) != inward:
		emit_changed(get_edited_property(), inward)
	_update_property()

func _update_property() -> void:
	if get_edited_object() == null: return
	var inward: bool = get_edited_object().get(get_edited_property())
	fade_in.set_pressed_no_signal(inward)
	fade_out.set_pressed_no_signal(not inward)

func _set_read_only(read_only: bool) -> void:
	fade_in.disabled = read_only
	fade_out.disabled = read_only
