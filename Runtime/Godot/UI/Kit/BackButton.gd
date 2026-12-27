@tool
class_name NovelicaBackButton
extends "res://Runtime/Godot/UI/Kit/FunctionButton.gd"
## Closes this screen. The one below it appears again, or the story goes on.

func _init() -> void: text = "戻る"
func _function() -> void: _find_game().back()
