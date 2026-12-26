@tool
class_name NovelicaClickMark
extends "res://Runtime/Godot/UI/Kit/KitControl.gd"
## Shows that the text is waiting for a click. It is hidden while a character
## is still to come, and in Segments which go on by themselves.
const Motion = preload("res://Core/UI/UiMotion.gd")

## Replaces the triangle.
@export var image: Texture2D:
	set(value):
		image = value
		queue_redraw()
## Shown instead when the next click leaves the text window. Empty always shows
## the same.
@export var image_last: Texture2D:
	set(value):
		image_last = value
		queue_redraw()
@export var color := Color.WHITE:
	set(value):
		color = value
		queue_redraw()
## Node stays where it has been put. Text End stands behind the last character.
@export_enum("Node", "Text End") var place_at := "Node":
	set(value):
		place_at = value
		notify_property_list_changed()
## The distance to the last character.
@export_range(0.0, 60.0, 1.0, "or_greater", "suffix:px") var gap := 8.0
## Moves up and down by this distance. 0 keeps the mark still.
@export_range(0.0, 60.0, 1.0, "or_greater", "suffix:px") var movement := 8.0
## The strength goes from here to the other one and back. The same for both keeps it still.
@export_range(0.0, 1.0, 0.005) var pulse_from := 1.0
@export_range(0.0, 1.0, 0.005) var pulse_to := 1.0
## The time for the way there and back, of the movement and of the strength.
@export_range(0.1, 5.0, 0.1, "or_greater", "suffix:s") var period := 1.0

const OUTLINE := Color(0.05, 0.09, 0.17, 0.92)
var _shown := false
var _time := 0.0
var _at := Vector2.ZERO
var _scale := 1.0
var _picture_now: Texture2D

func _validate_property(property: Dictionary) -> void:
	super(property)
	if property.name == "gap" and place_at == "Node": property.usage &= ~PROPERTY_USAGE_EDITOR

func _process(delta: float) -> void:
	# The editor shows the mark where it will be, except during a preview.
	var segment := _playing_segment()
	var shown: bool = segment.waiting_for_click() if segment != null else Engine.is_editor_hint()
	var end := {}
	if shown and segment != null and place_at == "Text End":
		var block: Node = segment.get_current_block()
		end = block.text_end() if block != null else {}
	var before := [_shown, _at, _scale, _picture_now]
	_picture_now = image_last if image_last != null and shown and segment != null and not segment.text_goes_on() else image
	_scale = 1.0
	_at = Vector2.ZERO
	if not end.is_empty():
		var here := get_global_transform_with_canvas()
		_scale = end.scale / here.get_scale().x
		_at = here.affine_inverse() * end.at + Vector2(gap, -size.y * 0.5) * _scale
	if shown != _shown: _time = 0.0
	_shown = shown
	if before != [_shown, _at, _scale, _picture_now]: queue_redraw()
	elif shown and segment != null and (movement > 0.0 or pulse_from != pulse_to):
		_time += delta
		queue_redraw()

func _draw() -> void:
	if not _shown: return
	draw_set_transform(_at, 0.0, Vector2(_scale, _scale))
	var lift := Vector2(0, -movement * (0.5 - 0.5 * cos(TAU * _time / maxf(0.1, period))))
	var strength := Motion.pulse(_time, pulse_from, pulse_to, period)
	var tint := Color(color, color.a * strength)
	if _picture_now != null:
		draw_texture_rect(_picture_now, Rect2(lift, size), false, tint)
		return
	var points := PackedVector2Array([lift, lift + Vector2(size.x, 0), lift + Vector2(size.x / 2.0, size.y)])
	draw_colored_polygon(points, tint)
	points.append_array([points[0], points[1]])
	draw_polyline(points, Color(OUTLINE, OUTLINE.a * strength), 3.0, true)
