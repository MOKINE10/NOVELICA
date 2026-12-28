@tool
extends PanelContainer
# Says at the top of the Inspector which element is selected. The mouse shows
# what it is for. It looks like the headings of Godot below it.
const Names = preload("res://addons/novelica_block/ElementNames.gd")
var label := Label.new()

func setup(name_of: String) -> void:
	label.text = "NOVELICA UI" if name_of == "UI" else "NOVELICA UI - " + name_of
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.clip_text = true
	tooltip_text = Names.about(name_of)
	add_child(label)

func _ready() -> void:
	add_theme_stylebox_override("panel", get_theme_stylebox("bg", "EditorInspectorCategory"))
	label.add_theme_font_override("font", get_theme_font("bold", "EditorFonts"))
	label.add_theme_font_size_override("font_size", get_theme_font_size("bold_size", "EditorFonts"))
	label.custom_minimum_size.y = 28 * EditorInterface.get_editor_scale()
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
