@tool
class_name NovelicaSlide
extends Resource
## One page of the startup screen in Screens.json. A picture, a text or both.

@export_multiline var text := ""
@export var picture: Texture2D
@export_enum("Contain", "Cover") var picture_fit := "Contain"
@export var se: AudioStream
@export_range(0.0, 100.0, 1.0, "suffix:%") var se_volume := 100.0
@export_range(0.0, 10.0, 0.01, "or_greater", "suffix:s") var se_offset := 0.0
@export_range(1, 2) var design := 1
