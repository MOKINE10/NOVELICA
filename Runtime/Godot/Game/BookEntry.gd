@tool
class_name NovelicaBookEntry
extends Resource
## One Book of a NovelicaGame, with what the player sees before it is loaded.

const Formula = preload("res://Core/Interaction/Formula.gd")

## The scene of the Book, or a scene which contains it.
@export_file("*.tscn") var book_scene := ""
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
