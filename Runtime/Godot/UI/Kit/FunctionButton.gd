@tool
extends "res://Runtime/Godot/UI/Kit/Button.gd"
# Base of the buttons with a function of NOVELICA. A press first runs the links
# under Events and then does what the button is for.

## Asked before the button does anything. Empty does it at once.
@export var question := ""

# Whether it leads anywhere without a NovelicaPlayer around the Book.
func _needs_player() -> bool: return true
func _function() -> void: pass

func _build() -> void:
	super()
	if not Engine.is_editor_hint() and is_inside_tree() and _needs_player() and _find_game() == null: hide()

func _press() -> void:
	if not question.is_empty() and not await Actions.confirmed(Actions.spoken(question, self), self): return
	if not is_inside_tree(): return
	super()
	if is_inside_tree(): _function()
