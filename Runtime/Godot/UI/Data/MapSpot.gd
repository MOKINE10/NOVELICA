@tool
class_name NovelicaMapSpot
extends "res://Runtime/Godot/UI/Data/UiItem.gd"
## One button on a free map.
const Action = preload("res://Runtime/Godot/UI/Data/UiAction.gd")

@export var label := ""
@export var picture: Texture2D
## The middle of the button, from 0,0 at the upper left of the background to
## 1,1 at the lower right. Drag the button in the 2D view to change it.
@export var position := Vector2(0.5, 0.5)
## The answer when Wait Input waits for the map: true, 3 or a text. Empty answers with the label.
@export var value := ""
## Can only be chosen while this is true. Empty always offers it.
@export var condition := ""
## Off, a press is no answer. The map only tells Spot Pressed.
@export var answers := true
# Only in scenes of ui_version 1, until UiUpgrade.gd has read them.
@export_storage var actions: Array[Action] = []

func plain() -> Dictionary:
	var result := super()
	result.erase("actions")
	return result
