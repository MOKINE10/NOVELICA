@tool
extends RefCounted

const FADE_IN := 0.2
const FADE_OUT_START := 0.15
const FADE_OUT := 0.1
const DURATION := maxf(FADE_IN, FADE_OUT_START + FADE_OUT)

# Indices refer to the two snapshots. A matching name alone is insufficient.
static func changes(entries: Array, previous: Array) -> Dictionary:
	var by_name := {}
	for i in previous.size():
		var old = previous[i]
		if old != null and not (old.fade_enabled and not old.fade_in):
			by_name[old.label] = i
	var result := {}
	for i in entries.size():
		var item = entries[i]
		if item == null or item.fade_enabled or item.character_id.is_empty(): continue
		if not by_name.has(item.label): continue
		var index: int = by_name[item.label]
		var old: Dictionary = previous[index]
		if old.character_id == item.character_id and (old.pose != item.pose or old.materials != item.materials):
			result[i] = index
	return result

static func sample(time: float) -> Dictionary:
	return {"incoming": clampf(time / FADE_IN, 0.0, 1.0),
		"outgoing": 1.0 - clampf((time - FADE_OUT_START) / FADE_OUT, 0.0, 1.0),
		"finished": time + 0.000000001 >= DURATION}
