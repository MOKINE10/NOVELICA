@tool
class_name NovelicaTitleButton
extends "res://Runtime/Godot/UI/Kit/FunctionButton.gd"
## Leaves the story and goes to the title.

func _init() -> void: text = "タイトルへ"
func _function() -> void: _find_game().show_title()
