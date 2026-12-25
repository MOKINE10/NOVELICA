@tool
class_name NovelicaGalleryItem
extends Resource
## One button of the gallery in Screens.json. It has a picture, a label or both.

@export var label := ""
@export var picture: Texture2D
## Offered only while this is true, for example seen_beach. It reads variables
## with Save In Shared. Empty always offers it.
@export var condition := ""
@export_enum("Show Image", "Open Screen", "Open Link") var on_press := "Show Image":
	set(value):
		on_press = value
		notify_property_list_changed()
## Shown over the whole screen. Empty shows the picture of the button.
@export var image: Texture2D
## The name of a page, or Encyclopedia.
@export var screen := ""
## Begins with https://. The player is always asked before it opens.
@export var link := "https://"

func _validate_property(property: Dictionary) -> void:
	if property.name in ["image", "screen", "link"] and property.name != {"Show Image": "image", "Open Screen": "screen", "Open Link": "link"}[on_press]: property.usage &= ~PROPERTY_USAGE_EDITOR
