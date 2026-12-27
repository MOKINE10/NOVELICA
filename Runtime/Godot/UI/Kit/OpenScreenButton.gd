@tool
class_name NovelicaOpenScreenButton
extends "res://Runtime/Godot/UI/Kit/FunctionButton.gd"
## Opens a screen of the NovelicaPlayer on top of this one.

## The node name of the screen to open.
@export var screen := "":
	set(value):
		screen = value
		update_configuration_warnings()
## Cannot be pressed while there is nothing to load.
@export var needs_bookmark := false

func _init() -> void: text = "開く"
func _function() -> void: _find_game().open_screen(screen)

func _process(_delta: float) -> void:
	if Engine.is_editor_hint() or not needs_bookmark or _find_game() == null: return
	_button_node.disabled = not enabled or not _find_game().can_continue()

func _get_configuration_warnings() -> PackedStringArray:
	if screen.is_empty(): return PackedStringArray(["Enter the name of the Screen to open."])
	var game := _find_game()
	if game == null or game.has_node(NodePath(screen)) or not is_inside_tree(): return PackedStringArray()
	return PackedStringArray(["There is no screen named %s yet. Add it with + New Screen, or choose another one." % screen])
