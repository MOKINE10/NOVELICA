@tool
extends RefCounted

# Characters per second. 0 shows a text at once.
const INITIAL := 25.0
const LIMIT := 1000.0

static func normalized(value: float) -> float:
	return clampf(value, 0.0, LIMIT) if is_finite(value) else INITIAL
