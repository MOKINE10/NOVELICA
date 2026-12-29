@tool
extends RefCounted

# When the characters of one text appear. A character is one entry of the shown
# text, where a picture and a line break count as one as well.
const EPSILON := 1e-9

# runs come from InlineText. speed is in characters per second, 0 shows
# everything at once. share is the setting of the whole text, which a speed tag
# replaces. The result holds plain values:
#   times   seconds until each character is there
static func schedule(runs: Array, speed: float, share := 1.0) -> Dictionary:
	var times := PackedFloat64Array()
	var at := 0.0
	for run in runs:
		var pace: float = speed * run.get("speed", share)
		var step := 0.0 if pace <= 0.0 or run.get("nowait", false) else 1.0 / pace
		for i in length(run):
			var blank: bool = not run.has("image") and run.text[i] in ["\n", "\r"]
			if not blank: at += step
			times.append(at)
	return {"times": times}

static func length(run: Dictionary) -> int:
	return 1 if run.has("image") else run.text.length()

static func duration(plan: Dictionary) -> float:
	return plan.times[-1] if not plan.times.is_empty() else 0.0

# How many characters are there after this time.
static func shown(plan: Dictionary, time: float) -> int:
	return plan.times.bsearch(time + EPSILON, false)
