@tool
class_name NovelicaContinueButton
extends "res://Runtime/Godot/UI/Kit/FunctionButton.gd"
## Goes on from the newest bookmark. It cannot be pressed while there is none.

func _init() -> void: text = "つづきから"
func _function() -> void: _find_game().continue_game()

func _process(_delta: float) -> void:
	if Engine.is_editor_hint() or _find_game() == null: return
	_button_node.disabled = not enabled or not _find_game().can_continue()
