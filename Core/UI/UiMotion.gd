@tool
extends RefCounted
# How strong an element is drawn while it appears or pulses, from 0 to 1.

static func appear(age: float, seconds: float, delay: float) -> float:
	if age < delay: return 0.0
	return 1.0 if seconds <= 0.0 else clampf((age - delay) / seconds, 0.0, 1.0)

# From one strength to the other and back within the seconds.
static func pulse(age: float, from: float, to: float, seconds: float) -> float:
	return lerpf(from, to, 0.5 - 0.5 * cos(TAU * age / maxf(0.05, seconds)))
