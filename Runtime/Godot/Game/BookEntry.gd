@tool
class_name NovelicaBookEntry
extends Node
## One Book of a NovelicaPlayer, with what is shown before it is loaded. It stands
## directly below the player. The Book itself is a scene of its own.

const Formula = preload("res://Core/Interaction/Formula.gd")

## The scene of the Book, or a scene which contains it.
@export_file("*.tscn") var book_scene := "":
	set(value):
		book_scene = value
		update_configuration_warnings()
@export var title := ""
@export_multiline var description := ""
@export var picture: Texture2D
## Offers the Book only while this is true, for example cleared_first. It reads
## variables with Save In Shared. Empty always offers it.
@export var condition := "":
	set(value):
		condition = value
		_formula = Formula.new(value) if not value.strip_edges().is_empty() else null
## What the Book List does until then.
@export_enum("Disabled", "Hidden") var while_locked := "Disabled"
## Shown in place of the description until then. Empty keeps the description.
@export_multiline var locked_description := ""

var _formula: Formula

func is_open(shared: Dictionary) -> bool:
	return _formula == null or _formula.matches(shared)

func path() -> String:
	return ResourceUID.ensure_path(book_scene) if not book_scene.is_empty() else ""

# The size for which the Book is drawn, once the editor has looked at it.
var book_size := Vector2i.ZERO:
	set(value):
		book_size = value
		update_configuration_warnings()

func _get_configuration_warnings() -> PackedStringArray:
	if path().is_empty() or not ResourceLoader.exists(path()): return PackedStringArray(["Choose the scene of the Book."])
	var game := get_parent()
	if book_size == Vector2i.ZERO or game == null or not "screen_size" in game or game.screen_size == book_size: return PackedStringArray()
	return PackedStringArray(["This Book is drawn for %d x %d and is fitted into the screen of %d x %d." % [book_size.x, book_size.y, game.screen_size.x, game.screen_size.y]])
