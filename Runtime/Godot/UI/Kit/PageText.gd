@tool
class_name NovelicaPageText
extends "res://Runtime/Godot/UI/Kit/KitControl.gd"
## A long text with pictures, which can be scrolled with the wheel and the keys.
const KeyScroll = preload("res://Runtime/Godot/UI/Kit/KeyScroll.gd")

## Comes first.
@export_multiline var text := "":
	set(value):
		text = value
		_changed()
## Pictures and more texts below it.
@export var parts: Array[NovelicaPagePart] = []:
	set(value):
		parts = value
		_changed()

var _text: PartBox
var _seen := 0

func _init() -> void: begin_designed()
func _element() -> String: return "Page"
func _scrolls() -> bool: return true
func _body_part() -> String: return ""

func _validate_property(property: Dictionary) -> void:
	super(property)
	if property.name == "sizing": property.usage = PROPERTY_USAGE_NONE

# The parts are resources, which do not tell that they have changed.
func _state() -> int: return hash(parts.map(func(part): return [part.text, part.picture] if part != null else null))

func _process(_delta: float) -> void:
	if Engine.is_editor_hint() and _state() != _seen: _changed()

func _build() -> void:
	_seen = _state()
	var scroll := KeyScroll.new()
	scroll.arrows = true
	_text = _scrolled(scroll, "body")
	_body.add_child(scroll)
	if not text.is_empty(): _text.add_child(_long_text(text))
	for part in parts:
		if part == null: continue
		if part.picture != null: _text.add_child(_picture(part.picture))
		if not part.text.is_empty(): _text.add_child(_long_text(part.text))
