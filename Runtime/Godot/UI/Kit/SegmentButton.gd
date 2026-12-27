@tool
class_name NovelicaSegmentButton
extends "res://Runtime/Godot/UI/Kit/FunctionButton.gd"
## Goes to a Segment of the story.

## The Segment ID, as shown in its Inspector.
@export var segment := ""

func _init() -> void: text = "移る"
func _needs_player() -> bool: return false
func _function() -> void:
	var book := Actions.book_of(self)
	if book != null and not book.go_to_segment(segment): push_warning("Cannot go to the Segment " + segment)
