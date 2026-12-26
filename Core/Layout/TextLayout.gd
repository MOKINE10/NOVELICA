@tool
extends RefCounted

const Objects = preload("res://Core/Layout/ObjectLayout.gd")
# Left, top, right and bottom. The text begins below the line of the speaker.
const PADDING := [28.0, 14.0, 28.0, 20.0]
const SPEAKER_ROOM := 54.0
# Superscript, as shares of the font size and of its own height.
const SUPERSCRIPT_SIZE := 0.62
const SUPERSCRIPT_RAISE := 0.3
const SUBSCRIPT_DROP := 0.2
# Where full-width characters begin above the baseline, as a share of their size.
const EM_TOP := 0.88
const RUBY_GAP := 0.04
const DOT_ROOM := 0.24
const DOT_RADIUS := 0.07

# How far a decorated line reaches above and below an undecorated one. A part
# has the "ascent", "descent" and "size" of its characters and may have the
# size of its "ruby" and a "dot". Line Spacing already leaves "spare" room.
static func line_room(ascent: float, descent: float, parts: Array, spare := 0.0) -> Array:
	var above := 0.0
	var below := 0.0
	for part in parts:
		above = maxf(above, part.ascent - ascent)
		below = maxf(below, part.descent - descent)
		var top := reading_bottom(part.size, part.get("dot", false))
		if part.get("ruby", 0.0) > 0.0: above = maxf(above, top + part.ruby - ascent)
		elif part.get("dot", false): above = maxf(above, top - ascent)
	return [maxf(0.0, above - spare), below]

# The height above the baseline where a reading may start.
static func reading_bottom(size: float, dotted: bool) -> float:
	return size * (EM_TOP + RUBY_GAP + (DOT_ROOM if dotted else 0.0))

# A reading wider than its characters spreads them evenly.
static func ruby_spread(width: float, ruby_width: float, count: int) -> int:
	return maxi(0, ceili((ruby_width - width) / maxi(1, count)))

# The part of a reading which belongs to some of its characters, should a line
# end between them.
static func ruby_part(ruby: String, from: int, to: int, count: int) -> String:
	var first := roundi(ruby.length() * float(from) / count)
	return ruby.substr(first, roundi(ruby.length() * float(to) / count) - first)

# speaker_size: 0 follows the size of the text. gap: from the top of the speaker
# to the top of the text.
static func regions(window: Array, font_size: int, padding := PADDING, speaker_size := 0, gap := SPEAKER_ROOM) -> Dictionary:
	var width := maxf(1.0, window[0] - padding[0] - padding[2])
	var body_y: float = padding[1] + gap
	return {
		"pivot": Objects.center(window),
		"speaker_position": [padding[0], padding[1]],
		"speaker_size": [width, 48.0],
		"speaker_font_size": speaker_size if speaker_size > 0 else maxi(16, roundi(font_size * 0.8)),
		"body_position": [padding[0], body_y],
		"body_size": [width, maxf(1.0, window[1] - body_y - padding[3])]
	}

# The host supplies shaped line metrics after wrapping. Projection uses the
# saved destination only, independent of the current slide and quake.
static func speaker_x(saved: Dictionary, frame: Array, window: Array, line: Dictionary) -> float:
	if not saved.speaker_align_to_text: return saved.get("padding_left", PADDING[0]) + saved.speaker_offset_x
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
