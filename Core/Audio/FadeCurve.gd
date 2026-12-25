@tool
extends RefCounted
# How far a fade of the volume has come. Log is fast at first, Exp at the end.
# Sine and Sine Recip keep the loudness of two crossing sounds even.
const LINEAR := "Linear"
const NAMES := ["Linear", "Log 1", "Log 3", "Sine", "S Curve", "Inverse S Curve", "Sine Recip", "Exp 1", "Exp 3"]

static func ratio(curve: String, time: float) -> float:
	time = clampf(time, 0.0, 1.0)
	match curve:
		"Log 1": return 1.0 - pow(1.0 - time, 1.41)
		"Log 3": return 1.0 - pow(1.0 - time, 3.0)
		"Sine": return sin(time * PI * 0.5)
		"S Curve": return 0.5 - 0.5 * cos(time * PI)
		"Inverse S Curve": return 0.5 * sin(time * PI) if time < 0.5 else 1.0 - 0.5 * sin(time * PI)
		"Sine Recip": return 1.0 - cos(time * PI * 0.5)
		"Exp 1": return pow(time, 1.41)
		"Exp 3": return pow(time, 3.0)
	return time

# The share of what is still missing which is covered between two times.
static func step(curve: String, before: float, after: float) -> float:
	var left := 1.0 - ratio(curve, before)
	return 1.0 if left <= 1e-9 or after >= 1.0 else clampf((ratio(curve, after) - ratio(curve, before)) / left, 0.0, 1.0)
