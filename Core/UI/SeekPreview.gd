@tool
extends RefCounted
# What the seek bar tells about a destination. Pictures are only named by the
# index of their Segment, so another runtime can draw them in its own way.
const AUTO := "Auto"
const IMAGE := "Image"
const NONE := "None"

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

# The interval that a press at x would choose. The knob stays inside the bar.
static func tick_at(x: float, width: float, knob: float, count: int) -> int:
	if count <= 0: return -1
	var ratio := clampf((x - knob * 0.5) / maxf(1.0, width - knob), 0.0, 1.0)
	return clampi(roundi(ratio * count), 0, count - 1)

static func knob_center(tick: float, width: float, knob: float, count: int) -> float:
	return knob * 0.5 + (width - knob) * clampf(tick / maxi(1, count), 0.0, 1.0)

# Above the bar if there is room, otherwise below. Never outside the screen.
static func place(bar: Array, center: float, size: Array, screen: Array, gap: float) -> Array:
	var y: float = bar[1] - gap - size[1]
	if y < 0.0: y = bar[1] + bar[3] + gap
	return [clampf(center - size[0] * 0.5, 0.0, maxf(0.0, screen[0] - size[0])), clampf(y, 0.0, maxf(0.0, screen[1] - size[1]))]
