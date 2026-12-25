@tool
class_name NovelicaSlide
extends Resource
## One page of the startup screen in Screens.json. A picture, a text or both.

@export_multiline var text := ""
@export var picture: Texture2D
@export_range(1, 2) var design := 1
