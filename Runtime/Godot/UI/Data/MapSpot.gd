@tool
class_name NovelicaMapSpot
extends "res://Runtime/Godot/UI/Data/UiItem.gd"
## One button on a free map.

@export var label := ""
@export var picture: Texture2D
## The middle of the button, from 0,0 at the upper left of the background to
## 1,1 at the lower right. Drag the button in the 2D view to change it.
@export var position := Vector2(0.5, 0.5)
## The answer when Wait Input waits for the map: true, 3 or a text. Empty answers with the label.
@export var value := ""
## Can only be chosen while this is true. Empty always offers it.
@export var condition := ""
## Done instead of answering.
@export var actions: Array[NovelicaUiAction] = []

func lists() -> Dictionary: return {"actions": NovelicaUiAction}
