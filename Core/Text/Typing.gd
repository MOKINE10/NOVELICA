@tool
extends RefCounted

# When the characters of one text appear. A character is one entry of the shown
# text, where a picture and a line break count as one as well.
const EPSILON := 1e-9

# runs come from InlineText. speed is in characters per second, 0 shows
# everything at once. share is the setting of the whole text, which a speed tag
# replaces. The result holds plain values:
#   times   seconds until each character is there, without any waiting
#   stops   how many characters are shown at every click, the last one is the end
static func schedule(runs: Array, speed: float, share := 1.0) -> Dictionary:
	var times := PackedFloat64Array()
	var stops := []
	var at := 0.0
	var ink := false
	for run in runs:
		if run.has("click"):
			# Nothing new to read since the last stop, so there is nothing to wait for.
			if ink: stops.append(times.size())
			ink = false
			continue
		var pace: float = speed * run.get("speed", share)
		var step := 0.0 if pace <= 0.0 or run.get("nowait", false) else 1.0 / pace
		for i in length(run):
			var blank: bool = not run.has("image") and run.text[i] in ["\n", "\r"]
			if not blank: at += step
			if run.has("image") or not run.text[i].strip_edges().is_empty(): ink = true
			times.append(at)
	if ink or stops.is_empty(): stops.append(times.size())
	else: stops[-1] = times.size()
	return {"times": times, "stops": stops}

static func length(run: Dictionary) -> int:
	return 1 if run.has("image") else run.text.length()

static func duration(plan: Dictionary) -> float:
	return plan.times[-1] if not plan.times.is_empty() else 0.0

# How many characters are there after this time.
static func shown(plan: Dictionary, time: float) -> int:
	return plan.times.bsearch(time + EPSILON, false)

# Until everything before this stop is there.
static func stop_time(plan: Dictionary, stop: int) -> float:
	var count: int = plan.stops[stop]
	return plan.times[count - 1] if count > 0 else 0.0
