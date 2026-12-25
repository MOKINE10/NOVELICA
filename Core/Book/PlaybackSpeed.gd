@tool
extends RefCounted

# Seven steps around the authored speed. Each value scales how long the story takes.
const DURATIONS := [1.5, 1.25, 1.125, 1.0, 0.875, 0.75, 0.5]
const LIMIT := 3

static func normalized(level: int) -> int:
	return clampi(level, -LIMIT, LIMIT)

# Seconds of story per real second.
static func rate(level: int) -> float:
	return 1.0 / DURATIONS[normalized(level) + LIMIT]
