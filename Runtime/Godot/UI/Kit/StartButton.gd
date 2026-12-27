@tool
class_name NovelicaStartButton
extends "res://Runtime/Godot/UI/Kit/FunctionButton.gd"
## Starts the first Book from its beginning. A Book List offers all of them.

## The music of the screen fades away in this time before the story begins.
@export_range(0.0, 10.0, 0.1, "or_greater", "suffix:s") var music_fade := 0.0
## The time to fade to black and back. 0 changes at once, and -1 takes the time
## of the player.
@export_range(-1.0, 10.0, 0.1, "or_greater", "suffix:s") var transition := -1.0

func _init() -> void: text = "はじめから"
func _function() -> void: _find_game().new_game(null, {"music_fade": music_fade, "transition": transition})
