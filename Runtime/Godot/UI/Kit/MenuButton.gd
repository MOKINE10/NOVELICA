@tool
extends "res://Runtime/Godot/UI/Kit/KitControl.gd"
# The button of ui_version 1, with everything it could do in one list. Scenes
# from then still name it. Legacy.gd turns it into one of the buttons of today
# as soon as such a scene is opened.
const Action = preload("res://Runtime/Godot/UI/Data/UiAction.gd")

@export var text := "はじめから"
@export var action := "New Game"
@export var steps: Array[Action] = []
@export var condition := ""
@export var screen := ""
@export var needs_bookmark := false
@export var active_text := "削除をやめる"
@export var question := ""
@export var area := false

func _element() -> String: return "MenuButton"
func legacy_button() -> bool: return true
