@tool
class_name NovelicaStoryPanel
extends "res://Runtime/Godot/UI/Kit/Panel.gd"
## A Panel with a function of NOVELICA: the story waits while the player has it open.

var _stopped: Node

func open_by_player(at_once := false) -> void:
	if _open: return
	super(at_once)
	var book := _find_book()
	if _stopped == null and book != null and book.can_pause():
		_stopped = book
		book.pause()

func _leave(seconds: float) -> void:
	var book := _stopped
	_stopped = null
	super(seconds)
	if is_instance_valid(book) and book.playing: book.resume()
