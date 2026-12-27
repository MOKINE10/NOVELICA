@tool
class_name NovelicaQuitButton
extends "res://Runtime/Godot/UI/Kit/FunctionButton.gd"
## Ends the game.

func _init() -> void: text = "終了"
func _function() -> void: _find_game().quit()

func _build() -> void:
	super()
	# A page in a browser, or an app on a phone, is closed from outside.
	if not Engine.is_editor_hint() and (OS.has_feature("web") or OS.has_feature("mobile")): hide()
