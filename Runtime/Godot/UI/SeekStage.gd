@tool
extends Control
# Stands in for the Segment around a Block that is drawn as a small picture.
var book: Node
var variables := {}

func shown_variables() -> Dictionary: return variables
func owning_book() -> Node: return book
