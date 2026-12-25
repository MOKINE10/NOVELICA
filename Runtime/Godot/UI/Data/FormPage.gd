@tool
class_name NovelicaFormPage
extends "res://Runtime/Godot/UI/Data/UiItem.gd"
## One page of a form.

@export var title := ""
@export_multiline var text := ""
@export var picture: Texture2D
@export var questions: Array[NovelicaFormQuestion] = []

func lists() -> Dictionary: return {"questions": NovelicaFormQuestion}
