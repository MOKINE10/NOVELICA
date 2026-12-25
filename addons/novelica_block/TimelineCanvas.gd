@tool
extends Control

signal entry_selected(index: int)
signal offset_requested(index: int, seconds: float)

const Transition = preload("res://Runtime/Godot/Block/CharacterTransition.gd")
const LEFT := 220.0
const TOP := 30.0
const ROW := 42.0
var block: Control
var selected := -1
var pixels_per_second := 100.0
var _drag_index := -1
var _drag_start_x := 0.0
var _drag_original := 0.0
var _drag_offset := 0.0
var _timing: RefCounted

static func display_seconds(seconds: float) -> float:
	return roundf(seconds * 10.0) / 10.0

func entry_span(index: int) -> float:
	var span: float = _timing.entry_durations[index]
	# Keep the playback clock exact. Only the character bar uses the rounded duration.
	if block.objects[index].kind == "character" and is_equal_approx(span, Transition.DURATION):
		return display_seconds(span)
	return span

func display_scale() -> float:
	return maxf(1.0, float(get_theme_default_font_size()) / 16.0)

func refresh() -> void:
	_drag_index = -1
	var seconds := 5.0
	var rows := 1
	if is_instance_valid(block):
		_timing = block.timeline_timing()
		seconds = maxf(seconds, _timing.duration)
		rows += block.objects.size()
		if block.playback_wait() > 0.0: rows += 1
	custom_minimum_size = Vector2(LEFT + (ceilf(seconds) + 1.0) * pixels_per_second + 20.0, TOP + rows * ROW) * display_scale()
	queue_redraw()

func _draw() -> void:
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE * display_scale())
	var logical_size := size / display_scale()
	draw_rect(Rect2(Vector2.ZERO, logical_size), Color("#20252e"))
	var font := get_theme_default_font()
	var font_size := 14
	var count := floori((logical_size.x - LEFT) / pixels_per_second)
	for second in range(count + 1):
		var x := LEFT + second * pixels_per_second
		draw_line(Vector2(x, TOP), Vector2(x, logical_size.y), Color("#444c59"))
		draw_string(font, Vector2(x + 3, 20), "%ds" % second, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, Color("#cbd5e1"))
		for tick in range(1, 10):
			var minor_x := x + tick * pixels_per_second / 10.0
			draw_line(Vector2(minor_x, TOP - 5), Vector2(minor_x, TOP), Color("#687386"))
	if not is_instance_valid(block):
		draw_string(font, Vector2(12, 60), "Select a Block node", HORIZONTAL_ALIGNMENT_LEFT, -1, font_size)
		return
	if _drag_index < 0: _timing = block.timeline_timing()
	for gap in _timing.gaps:
		var band := Rect2(LEFT + gap.x * pixels_per_second, TOP, (gap.y - gap.x) * pixels_per_second, (block.objects.size() + 1) * ROW)
		draw_rect(band, Color(1, 0.62, 0.16, 0.16))
		draw_rect(Rect2(band.position, Vector2(band.size.x, 3.0)), Color("#f3a542"))
	_draw_row(0, "Bg", 0.0, _timing.bg_duration, Color("#637ba8"), false)
	for i in block.objects.size():
		var entry = block.objects[i]
		if entry == null:
			_draw_row(i + 1, "(empty entry)", 0.0, 0.0, Color("#777777"), i == selected)
			continue
		var offset: float = _drag_offset if _drag_index == i else entry.offset
		var title := "%s  [L%d]" % [entry.display_name, entry.layer]
		_draw_row(i + 1, title, offset, entry_span(i), Color("#4b9f97"), i == selected)
	if block.waits_for_click():
		# A click ends the Block, not the time. The bars show the authored speed.
		var row: float = TOP + (block.objects.size() + 1) * ROW
		var x: float = LEFT + _timing.hold_start * pixels_per_second
		draw_string(font, Vector2(10, row + 26), "Click", HORIZONTAL_ALIGNMENT_LEFT, LEFT - 20, 14, Color("#edf2f8"))
		draw_line(Vector2(x, TOP), Vector2(x, row + ROW), Color("#a97532"), 2.0)
		draw_colored_polygon(PackedVector2Array([Vector2(x + 6, row + 14), Vector2(x + 22, row + 14), Vector2(x + 14, row + 27)]), Color("#f3a542"))
	elif block.wait > 0.0:
		_draw_row(block.objects.size() + 1, "Block Wait", _timing.hold_start, block.wait, Color("#a97532"), false)
	if block.playing:
		var x: float = LEFT + minf(block.elapsed, block.get_playback_duration()) * pixels_per_second
		draw_line(Vector2(x, 0), Vector2(x, logical_size.y), Color("#ffcf6b"), 2.0)

func _draw_row(row: int, title: String, offset: float, duration: float, color: Color, highlighted: bool) -> void:
	var y := TOP + row * ROW
	var logical_width := size.x / display_scale()
	if highlighted:
		draw_rect(Rect2(0, y, logical_width, ROW), Color(0.25, 0.36, 0.5, 0.35))
	draw_line(Vector2(0, y + ROW), Vector2(logical_width, y + ROW), Color("#343c48"))
	var font := get_theme_default_font()
	draw_string(font, Vector2(10, y + 26), title, HORIZONTAL_ALIGNMENT_LEFT, LEFT - 20, 14, Color("#edf2f8"))
	var x := LEFT + offset * pixels_per_second
	var width := maxf(5.0, duration * pixels_per_second)
	draw_rect(Rect2(x, y + 8, width, ROW - 16), color)
	if highlighted:
		draw_rect(Rect2(x, y + 8, width, ROW - 16), Color("#d4fff1"), false, 2.0)
	var timing := "%.1f → %.1fs" % [display_seconds(offset), display_seconds(offset + duration)]
	draw_string(font, Vector2(x + 5, y + 26), timing, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color.WHITE)

func _gui_input(event: InputEvent) -> void:
	if not is_instance_valid(block):
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		var logical_position: Vector2 = event.position / display_scale()
		if event.pressed:
			var index := floori((logical_position.y - TOP) / ROW) - 1
			if index >= 0 and index < block.objects.size() and block.objects[index] != null:
				selected = index
				entry_selected.emit(index)
				var entry = block.objects[index]
				var start: float = entry.offset
				var x: float = LEFT + start * pixels_per_second
				var span := entry_span(index)
				if logical_position.x >= x - 4 and logical_position.x <= x + maxf(12.0, span * pixels_per_second):
					_drag_index = index
					_drag_start_x = logical_position.x
					_drag_original = start
					_drag_offset = entry.offset
				queue_redraw()
		else:
			if _drag_index >= 0:
				var index := _drag_index
				_drag_index = -1
				offset_requested.emit(index, _drag_offset)
				queue_redraw()
		accept_event()
	elif event is InputEventMouseMotion and _drag_index >= 0:
		var seconds: float = _drag_original + (event.position.x / display_scale() - _drag_start_x) / pixels_per_second
		_drag_offset = maxf(0.0, snappedf(seconds, 0.1))
		_timing = block.timeline_timing(_drag_index, _drag_offset)
		queue_redraw()
		accept_event()

func _process(_delta: float) -> void:
	if is_instance_valid(block) and block.playing:
		queue_redraw()
