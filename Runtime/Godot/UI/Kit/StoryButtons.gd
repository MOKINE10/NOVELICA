@tool
extends "res://Runtime/Godot/UI/Kit/KitControl.gd"
# The small buttons of Screens.json over the running story.
const MenuButtonPart = preload("res://Runtime/Godot/UI/Kit/MenuButton.gd")
const HideButtonPart = preload("res://Runtime/Godot/UI/Kit/HideButton.gd")

# [{"open", "text"}] as in UiScreens.
var buttons := []

func _init() -> void: sizing = DESIGN
func _element() -> String: return "StoryButtons"

func _build() -> void:
	for item in buttons:
		var button := _insert(HideButtonPart.new() if item.open == "Hide" else MenuButtonPart.new(), item.open.to_lower(), "button")
		button.name = item.open
		button.text = item.text
		if item.open == "Menu":
			button.action = "Open Screen"
			button.screen = "Menu"
		_body.add_child(button)
