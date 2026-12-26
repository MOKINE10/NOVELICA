@tool
extends RefCounted
# What the seek bar tells about a destination. Pictures are only named by the
# index of their Segment, so another runtime can draw them in its own way.
const AUTO := "Auto"
const IMAGE := "Image"
const NONE := "None"
# Where the number and the picture with its chapter are shown.
const KNOB := "Knob"
const CENTER := "Center"
const TOP_LEFT := "Top Left"
# After the player has moved, the number of the destination stays for a moment
# and then fades.
const STAY := 0.2
const FADE := 0.1
# From the corner of the screen.
const MARGIN := 48.0
# A long label in the middle takes at most this share of the screen.
const SHARE := 0.9

# segments: [{"chapter", "label", "mode"}] in the order of the open path.
# positions: the interval on the bar of each of them. An interval inside an
# undecided Group belongs to no Segment and shows its number alone.
static func describe(segments: Array, positions: Array, tick: int) -> Dictionary:
	var result := {"index": positions.find(tick), "text": str(tick + 1), "chapter": "", "mode": NONE}
	if result.index < 0 or result.index >= segments.size():
		result.index = -1
		return result
	var segment: Dictionary = segments[result.index]
	if not segment.label.strip_edges().is_empty(): result.text = segment.label
	result.mode = segment.mode
	# A chapter lasts until the next one starts.
	for i in range(result.index, -1, -1):
		if segments[i].chapter.strip_edges().is_empty(): continue
		result.chapter = segments[i].chapter
		break
	return result

static func knob_center(tick: float, width: float, knob: float, count: int) -> float:
	return knob * 0.5 + (width - knob) * clampf(tick / maxi(1, count), 0.0, 1.0)

# Above the bar if there is room, otherwise below. Never outside the screen.
static func place(bar: Array, center: float, size: Array, screen: Array, gap: float) -> Array:
	var y: float = bar[1] - gap - size[1]
	if y < 0.0: y = bar[1] + bar[3] + gap
	return [clampf(center - size[0] * 0.5, 0.0, maxf(0.0, screen[0] - size[0])), clampf(y, 0.0, maxf(0.0, screen[1] - size[1]))]

# How large the knob is, some time after the player has taken hold of it. zoom:
# its size after half a second. Most of it comes at once.
static func knob_scale(zoom: float, age: float) -> float:
	var part := 0.625 * age / 0.083 if age < 0.083 else 0.625 + 0.375 * (age - 0.083) / 0.417
	return 1.0 + (zoom - 1.0) * clampf(part, 0.0, 1.0)

# How far a knob which has grown reaches above the middle of the usual one. One
# which hangs from the bar grows down, and one which stands on it grows up.
static func knob_above(usual: float, now: float, lower: float) -> float:
	return usual * 0.5 if lower > 0.0 else now - usual * 0.5 if lower < 0.0 else now * 0.5

# Which texts of a scene say something new, in the same shape as blocks. A Block
# may repeat the words which are already in its window only to keep them there.
# blocks: for each Block its texts, as {"window", "speaker", "text", "continues"}.
# The texts are those of the author, so that every language leaves out the same.
static func new_texts(blocks: Array) -> Array:
	var shown := {}
	var before := {}
	var result := []
	for block in blocks:
		var now := {}
		var news := []
		for item in block:
			# Where a line breaks makes no difference.
			var words := "".join(str(item.text).split("\n")).replace(" ", "").replace("\t", "").replace("　", "")
			var same: bool = not item.continues and before.has(item.window) and before[item.window] == [item.speaker, words]
			news.append(not words.is_empty() and not same)
			shown[item.window] = (shown.get(item.window, "") if item.continues else "") + words
			now[item.window] = [item.speaker, shown[item.window]]
		result.append(news)
		before = now
	return result

# How strong the number still is, some time after the player has moved.
static func strength(age: float) -> float: return clampf((STAY + FADE - age) / FADE, 0.0, 1.0)

# The size of the letters with which a text of this width stays on the screen.
static func fitting(font_size: int, width: float, screen: float) -> int:
	return font_size if width <= screen * SHARE else maxi(1, floori(font_size * screen * SHARE / width))
