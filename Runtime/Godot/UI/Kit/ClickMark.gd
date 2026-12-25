@tool
class_name NovelicaClickMark
extends "res://Runtime/Godot/UI/Kit/KitControl.gd"
## Shows that the text is waiting for a click. It is hidden while a character
## is still to come, and in Segments which go on by themselves.

## Replaces the triangle.
@export var image: Texture2D:
	set(value):
		image = value
		queue_redraw()
@export var color := Color.WHITE:
	set(value):
		color = value
		queue_redraw()
## Moves up and down by this distance. 0 keeps the mark still.
@export_range(0.0, 60.0, 1.0, "or_greater", "suffix:px") var movement := 8.0
@export_range(0.1, 5.0, 0.1, "or_greater", "suffix:s") var period := 1.0

const OUTLINE := Color(0.05, 0.09, 0.17, 0.92)
var _shown := false
var _time := 0.0

func _process(delta: float) -> void:
	# The editor shows the mark where it will be, except during a preview.
	var segment := _playing_segment()
	var shown: bool = segment.waiting_for_click() if segment != null else Engine.is_editor_hint()
	if shown != _shown:
		_shown = shown
		_time = 0.0
		queue_redraw()
	elif shown and movement > 0.0 and segment != null:
		_time += delta
		queue_redraw()

func _draw() -> void:
	if not _shown: return
	var lift := Vector2(0, -movement * (0.5 - 0.5 * cos(TAU * _time / maxf(0.1, period))))
	if image != null:
		draw_texture_rect(image, Rect2(lift, size), false, color)
		return
	var points := PackedVector2Array([lift, lift + Vector2(size.x, 0), lift + Vector2(size.x / 2.0, size.y)])
	draw_colored_polygon(points, color)
	points.append_array([points[0], points[1]])
	draw_polyline(points, OUTLINE, 3.0, true)
