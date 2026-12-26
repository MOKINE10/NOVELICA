@tool
extends Control
# The elements of a screen of Screens.json away from the screen itself: to check
# them, and to show them in another language or on a screen of another shape.
const Elements = preload("res://Runtime/Godot/UI/UiElements.gd")

var error := ""

func _init() -> void: mouse_filter = MOUSE_FILTER_STOP

# Panels and other elements are looked up from here.
func is_element_root() -> bool: return true

func build(list: Array) -> void:
	var elements := Elements.new()
	elements.build(self, list)
	error = elements.error
