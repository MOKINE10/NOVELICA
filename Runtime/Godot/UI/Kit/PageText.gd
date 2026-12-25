@tool
extends "res://Runtime/Godot/UI/Kit/KitControl.gd"
# The contents of a page of Screens.json: texts and pictures below each other.
const KeyScroll = preload("res://Runtime/Godot/UI/Kit/KeyScroll.gd")

# [{"text": String, "picture": Texture2D or null}]
var parts := []

var _text: PartBox

func _init() -> void: sizing = DESIGN
func _element() -> String: return "Page"
func _scrolls() -> bool: return true
func _body_part() -> String: return ""

func _build() -> void:
	var scroll := KeyScroll.new()
	scroll.arrows = true
	_text = _scrolled(scroll, "body")
	_body.add_child(scroll)
	for part in parts:
		if part.picture != null: _text.add_child(_picture(part.picture))
		if not part.text.is_empty(): _text.add_child(_long_text(part.text))
