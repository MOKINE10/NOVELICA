@tool
class_name NovelicaResetSettingsButton
extends "res://Runtime/Godot/UI/Kit/FunctionButton.gd"
## Puts the settings of the player back to how they were at first.

func _init() -> void: text = "初期設定に戻す"
func _function() -> void: _find_game().settings.reset()
