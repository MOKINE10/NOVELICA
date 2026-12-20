@tool
class_name NovelicaRoute
extends "res://Runtime/Godot/Book/Branch.gd"

## First matching Route wins. An empty condition always matches.
@export var condition := "":
	set(value):
		condition = value
		_changed()

func branch_kind() -> String:
	return "route"
