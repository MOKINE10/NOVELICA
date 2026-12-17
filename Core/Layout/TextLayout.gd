@tool
extends RefCounted

const Objects = preload("res://Core/Layout/ObjectLayout.gd")
const INSET_X := 28.0
const SPEAKER_Y := 14.0
const BODY_Y := 68.0
const BOTTOM := 20.0

static func regions(window: Array, font_size: int) -> Dictionary:
	var width := maxf(1.0, window[0] - 2.0 * INSET_X)
	return {
		"pivot": Objects.center(window),
		"speaker_position": [INSET_X, SPEAKER_Y],
		"speaker_size": [width, 48.0],
		"speaker_font_size": maxi(16, roundi(font_size * 0.8)),
		"body_position": [INSET_X, BODY_Y],
		"body_size": [width, maxf(1.0, window[1] - BODY_Y - BOTTOM)]
	}

# The host supplies shaped line metrics after wrapping. Projection uses the
# saved destination only, independent of the current slide and quake.
static func speaker_x(saved: Dictionary, frame: Array, window: Array, line: Dictionary) -> float:
	if not saved.speaker_align_to_text: return INSET_X + saved.speaker_offset_x
	var available := maxf(0.0, line.width - line.style_width)
	var alignment: float = maxf(0.0, available - line.first_width) * saved.horizontal_alignment * 0.5
	var start_x: float = line.x + line.left + alignment
	# Project in window-local space. The absolute window position cancels.
	var pose := Objects.placement(saved, frame, window, [0.0, 0.0])
	var pivot := Objects.center(window)
	var x: float = (start_x - pivot[0]) * pose.scale[0]
	var y: float = (line.y - pivot[1]) * pose.scale[1]
	return pose.base[0] + pivot[0] + cos(pose.rotation) * x - sin(pose.rotation) * y + saved.speaker_offset_x

static func seek_bar(window_x: float, window_y: float, width: float, height: float) -> Dictionary:
	return {"position": [window_x, window_y - height], "size": [width, height]}
