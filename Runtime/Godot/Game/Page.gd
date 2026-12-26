@tool
class_name NovelicaPage
extends Resource
## A page of a game with Screens.json, such as the credits or how to play.

## The name for buttons and for the Function Open Screen.
@export var name := ""
@export var title := ""
@export_multiline var text := ""
## Pictures and more texts below the text.
@export var parts: Array[NovelicaPagePart] = []
## The frame of the screen, and the text in it.
@export_range(1, 2) var design := 1
@export_range(1, 2) var list_design := 1
@export var back := "戻る"
@export var background: Texture2D
## Shows the screen or the story below it.
@export var over := false
# The elements which take the place of the frame, as in Screens.json.
@export_storage var elements := []
@export var music: AudioStream
@export_range(0.0, 100.0, 1.0, "suffix:%") var music_volume := 100.0
