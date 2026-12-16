@tool
extends Control

# Shape and wrap with Godot, but place every baseline using the selected font.
# A fallback glyph with different ascent/descent must not move the other glyphs.
const DEFAULT_FONT := preload("res://Resources/mplus-1c-regular.ttf")
const WRAP_FLAGS := TextServer.BREAK_MANDATORY | TextServer.BREAK_WORD_BOUND | TextServer.BREAK_ADAPTIVE | TextServer.BREAK_TRIM_EDGE_SPACES

signal layout_changed

var text := ""
var horizontal_alignment := HORIZONTAL_ALIGNMENT_LEFT
var font: Font
var font_size: int
var _color: Color
var _paragraphs: Array[TextParagraph] = []
var _line_step: float
var _wrap := false

func configure(value: String, entry: Resource, size_px: int, wrap := false) -> void:
	text = value
	font = entry.font if entry.font != null else DEFAULT_FONT
	font_size = size_px
	_color = entry.font_color
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_wrap = wrap
	clip_contents = wrap
	if wrap:
		horizontal_alignment = entry.horizontal_alignment
		resized.connect(_layout)
	font.changed.connect(_layout)
	_layout()

func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSLATION_CHANGED and font != null:
		_layout()

func _layout() -> void:
	_paragraphs.clear()
	_line_step = font.get_height(font_size)
	if not _wrap:
		_line_step += get_theme_constant("line_spacing", "Label")
	var width := 0.0
	# Shaping separate paragraphs preserves empty lines and their direction.
	for line in atr(text).split("\n"):
		var paragraph := TextParagraph.new()
		if _wrap:
			paragraph.width = maxf(1.0, size.x)
			paragraph.break_flags = WRAP_FLAGS
		paragraph.add_string(line, font, font_size)
		_paragraphs.append(paragraph)
		width = maxf(width, paragraph.get_size().x)
	if not _wrap:
		var height := get_baseline(get_line_count() - 1) + font.get_descent(font_size)
		custom_minimum_size = Vector2(ceilf(width), ceilf(height))
	queue_redraw()
	layout_changed.emit()

func get_baseline(line: int) -> float:
	return font.get_ascent(font_size) + line * _line_step

func get_line_count() -> int:
	var count := 0
	for paragraph in _paragraphs:
		count += paragraph.get_line_count()
	return count

func get_line_start() -> Vector2:
	var width := _paragraphs[0].get_line_width(0) if not _paragraphs.is_empty() else 0.0
	return Vector2(_line_x(width), 0)

func _line_x(width: float) -> float:
	return maxf(0.0, size.x - width) * float(horizontal_alignment) / 2.0

func _draw() -> void:
	var server := TextServerManager.get_primary_interface()
	var index := 0
	for paragraph in _paragraphs:
		for line in paragraph.get_line_count():
			if clip_contents and index * _line_step >= size.y:
				return
			var origin := Vector2(_line_x(paragraph.get_line_width(line)), get_baseline(index))
			server.shaped_text_draw(paragraph.get_line_rid(line), get_canvas_item(), origin, -1, -1, _color)
			index += 1
