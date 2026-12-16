@tool
extends HBoxContainer

enum Mode { OBJECTS_ONLY, DUPLICATE_ALL }

var primary := Button.new()
var options := MenuButton.new()

func setup(caption: String, action: Callable, disabled: bool) -> void:
	add_theme_constant_override("separation", 1)
	primary.text = caption
	primary.disabled = disabled
	primary.tooltip_text = "Objects Only — keep the layout and start with fresh animation settings."
	primary.pressed.connect(action.bind(Mode.OBJECTS_ONLY))
	add_child(primary)
	options.text = "▾"
	options.disabled = disabled
	options.tooltip_text = "Choose what to duplicate"
	options.flat = false
	add_child(options)
	var menu := options.get_popup()
	menu.add_item("Objects Only", Mode.OBJECTS_ONLY)
	menu.add_item("Duplicate All", Mode.DUPLICATE_ALL)
	menu.set_item_tooltip(0, primary.tooltip_text)
	menu.set_item_tooltip(1, "Keep all settings, including animations and timing.")
	menu.id_pressed.connect(action)
