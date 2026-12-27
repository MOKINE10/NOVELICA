@tool
class_name NovelicaLinkButton
extends "res://Runtime/Godot/UI/Kit/FunctionButton.gd"
## Opens a page outside of the game. The player is always asked first.

## Begins with https://. {name} becomes the value of a variable.
@export var link := "https://"

func _init() -> void: text = "ページを開く"
func _needs_player() -> bool: return false

func _press() -> void:
	Links.tell(self, "pressed")
	if is_inside_tree(): Actions.open_link(link, question, self)
