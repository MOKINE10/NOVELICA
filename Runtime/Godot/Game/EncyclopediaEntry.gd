@tool
class_name NovelicaEncyclopediaEntry
extends Resource
## One entry of the encyclopedia in Screens.json.

## In the index.
@export var name := ""
## Above the text. Empty uses the name.
@export var title := ""
## Entries of one category stand below each other under its name.
@export var category := ""
@export var picture: Texture2D
@export_multiline var text := ""
## Offered only while this is true, for example met_cat. It reads variables with
## Save In Shared. Empty always offers it.
@export var condition := ""
