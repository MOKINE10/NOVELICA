@tool
extends HSeparator

# Keep list boundaries stronger than the rules inside an object.
func _init(inner := false) -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var scale_factor := EditorInterface.get_editor_scale()
	var line := StyleBoxLine.new()
	line.color = Color(EditorInterface.get_editor_theme().get_color("font_color", "Label"), 0.23 if inner else 0.46)
	line.thickness = maxi(1, roundi(scale_factor))
	add_theme_stylebox_override("separator", line)
	add_theme_constant_override("separation", roundi((4 if inner else 8) * scale_factor))
