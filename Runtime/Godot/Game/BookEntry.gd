@tool
class_name NovelicaBookEntry
extends Resource
## One Book of a NovelicaGame, with what the player sees before it is loaded.

## The scene of the Book, or a scene which contains it.
@export_file("*.tscn") var book_scene := ""
@export var title := ""
@export_multiline var description := ""
@export var picture: Texture2D

func path() -> String:
	return ResourceUID.ensure_path(book_scene) if not book_scene.is_empty() else ""
