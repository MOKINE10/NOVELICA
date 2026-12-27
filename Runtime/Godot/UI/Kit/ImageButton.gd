@tool
class_name NovelicaImageButton
extends "res://Runtime/Godot/UI/Kit/FunctionButton.gd"
## Shows a picture over the whole screen until the player closes it.

@export var picture: Texture2D

func _init() -> void: text = "絵を見る"
func _needs_player() -> bool: return false
func _function() -> void: Actions.show_image(picture, self)
