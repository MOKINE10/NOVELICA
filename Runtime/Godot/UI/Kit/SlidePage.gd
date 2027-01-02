@tool
extends "res://Runtime/Godot/UI/Kit/KitControl.gd"
# One page of the startup screen of Screens.json: a picture, a text or both.
var text := ""
var picture: Texture2D
var picture_fit := "Contain"

func _init() -> void: begin_designed()
func _element() -> String: return "Slides"
func _scrolls() -> bool: return true
func _body_part() -> String: return ""

func _build() -> void:
	# A click belongs to the slides around it.
	var page := _page(false)
	if picture != null:
		var image := TextureRect.new()
		image.texture = picture
		image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED if picture_fit == "Cover" else TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		image.mouse_filter = MOUSE_FILTER_IGNORE
		image.set_meta(PartBox.RULES, {"grow": 1})
		# The picture takes all the room which the text leaves.
		page.rules = page.rules.merged({"align": "stretch"}, true)
		page.add_child(image)
	var label := _label(text, "text")
	_show_part(label, not text.is_empty())
	page.add_child(label)
