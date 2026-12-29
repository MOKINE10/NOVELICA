@tool
extends RefCounted

const TRACKS := ["BGM", "Ambient", "Voice", "SE"]
const ACTIONS := ["Play", "Stop", "Volume"]
const FadeCurve = preload("res://Core/Audio/FadeCurve.gd")
# Properties which came later. They are only written with another value.
# argument names the one of a Functional Segment which gives the asset.
# play_from and play_to are seconds in the file, and a play_to of 0 is its end.
const ADDED := {"fade_curve": FadeCurve.LINEAR, "play_from": 0.0, "play_to": 0.0, "argument": ""}

static func persistent(track: String) -> bool:
	return track in ["BGM", "Ambient"]

static func create(track: String, action: String) -> Dictionary:
	var op := {"track": track, "action": action, "offset": 0.0, "block_id": "",
		"wait_for_completion": false, "fade_duration": 0.0}
	if not persistent(track): op.channel = 0
	if action != "Stop": op.volume = 1.0
	if action == "Play":
		op.asset = ""
		if persistent(track):
			op.loop = true
			# Seconds in the file. An end of 0 means the end of the file.
			op.loop_start = 0.0
			op.loop_end = 0.0
		else:
			op.pitch = 1.0
			op.pan = 0.0
	return op

static func _number(value: Variant) -> bool:
	return (value is float or value is int) and is_finite(value)

static func validate(op: Variant, ids: Dictionary) -> String:
	if not op is Dictionary or op.get("track") not in TRACKS or op.get("action") not in ACTIONS:
		return "Unknown audio operation."
	var defaults := create(op.track, op.action).merged(ADDED)
	for field in op:
		if not defaults.has(field): return "Unknown audio property: " + str(field)
		var value: Variant = op[field]
		if defaults[field] is int or defaults[field] is float:
			if not _number(value): return "Invalid audio value: " + field
		elif typeof(defaults[field]) != typeof(value): return "Invalid audio property: " + field
	var item := defaults.merged(op, true)
	if item.fade_curve not in FadeCurve.NAMES: return "Fade Curve must be one of " + ", ".join(FadeCurve.NAMES)
	if item.has("channel") and (item.channel < 0 or item.channel != floor(item.channel)):
		return "Channel must be a nonnegative integer."
	if item.fade_duration < 0 or item.get("volume", 1.0) < 0 or item.get("pitch", 1.0) <= 0 or absf(item.get("pan", 0.0)) > 1:
		return "Invalid fade, volume, pitch or pan."
	if item.get("loop", false) and (item.loop_start < 0 or item.loop_end < 0 or (item.loop_end > 0 and item.loop_end <= item.loop_start)):
		return "Loop End must be after Loop Start."
	if not item.block_id.is_empty() and not ids.has(item.block_id): return "Target Block is missing."
	if item.block_id.is_empty() and (item.wait_for_completion or item.offset < 0):
		return "Wait for Completion and negative offsets require Sync Block Head."
	if op.get("play_from", 0.0) != 0.0 or op.get("play_to", 0.0) != 0.0:
		if item.action != "Play": return "Play From and Play To belong to Play."
		if persistent(item.track) and item.play_to != 0.0: return "Use Loop End to end BGM or Ambient early."
		if item.play_from < 0 or item.play_to < 0 or (item.play_to > 0 and item.play_to <= item.play_from): return "Play To must be after Play From."
	if item.action == "Play" and item.asset.is_empty() and item.argument.is_empty(): return "Choose an audio file."
	return ""

# The file may have been replaced by a shorter one after the points were set.
static func loop_problem(op: Dictionary, length: float) -> String:
	if op.get("play_from", 0.0) >= length or op.get("play_to", 0.0) > length + 0.001:
		return "Play From or Play To is beyond the end of the audio file: " + op.asset
	if op.get("loop", false) and op.get("loop_end", 0.0) > 0.0 and op.get("play_from", 0.0) >= op.loop_end:
		return "Play From must be before Loop End."
	if not op.get("loop", persistent(op.track)): return ""
	if op.get("loop_start", 0.0) >= length or op.get("loop_end", 0.0) > length + 0.001:
		return "Loop Start or Loop End is beyond the end of the audio file: " + op.asset
	return ""

static func remap(operations: Array, ids: Dictionary) -> Array:
	var result := operations.duplicate(true)
	for op in result:
		if op is Dictionary and ids.has(op.get("block_id", "")): op.block_id = ids[op.block_id]
	return result

# Resolve heads in order. A wait uses the planned, uninterrupted operation
# length, so a later negative offset cannot move its own anchor recursively.
static func build(blocks: Array, operations: Array, lengths: Dictionary, initial := {}, serial := 0) -> Dictionary:
	var ids := {}
	var synced := {}
	var events := []
	var errors := []
	for block in blocks: ids[block.id] = true
	for i in operations.size():
		var op: Variant = operations[i]
		var problem := validate(op, ids)
		if not problem.is_empty():
			errors.append("Audio #%d: %s" % [i + 1, problem])
			continue
		var event := create(op.track, op.action).merged(op, true)
		event.index = i
		event.persistent = persistent(event.track)
		event.key = event.track if event.persistent else "%s %d" % [event.track, int(event.channel)]
		event.offset = snappedf(event.offset, 0.1)
		event.at = event.offset
		event.span = event.fade_duration
		if event.action == "Play" and event.asset.is_empty():
			# An argument which is not given yet. It takes no time and is not heard.
			event.span = 0.0
		elif event.action == "Play":
			event.length = lengths.get(event.asset, 0.0)
			if not _number(event.length) or event.length <= 0:
				errors.append("Audio #%d: Missing or empty audio file: %s" % [i + 1, event.asset])
				continue
			problem = loop_problem(event, event.length)
			if not problem.is_empty():
				errors.append("Audio #%d: %s" % [i + 1, problem])
				continue
			event.loop = event.get("loop", false)
			event.loop_start = event.get("loop_start", 0.0)
			var loop_end: float = event.get("loop_end", 0.0)
			event.loop_end = minf(loop_end, event.length) if loop_end > 0.0 else event.length
			event.pitch = event.get("pitch", 1.0)
			event.pan = event.get("pan", 0.0)
			event.play_from = event.get("play_from", 0.0)
			if not event.persistent:
				if event.get("play_to", 0.0) > 0.0: event.length = minf(event.play_to, event.length)
				event.span = (event.length - event.play_from) / event.pitch
		if not event.block_id.is_empty():
			if not synced.has(event.block_id): synced[event.block_id] = []
			synced[event.block_id].append(event)
		events.append(event)
	var cursor := 0.0
	var bars := []
	# Nothing of a later Block may sound before the click which leads there.
	var earliest := 0.0
	for block in blocks:
		var visual_end: float = cursor + block.hold_start
		var hold := visual_end
		for event in synced.get(block.id, []):
			event.at = maxf(earliest, cursor + event.offset)
			if event.wait_for_completion: hold = maxf(hold, event.at + event.span)
		var end: float = hold + block.wait
		bars.append({"at": cursor, "visual_end": visual_end, "hold": hold, "end": end, "id": block.id})
		cursor = end
		if block.get("click", false):
			bars.back().click = true
			earliest = end
	# A relative 0.1 + 0.2 and an absolute 0.3 share the same list ordering.
	for event in events: event.at = snappedf(event.at, 1e-9)
	events.sort_custom(func(a, b): return a.index < b.index if a.at == b.at else a.at < b.at)
	var unset := events.filter(func(event): return event.get("asset", "-").is_empty())
	events = events.filter(func(event): return not event.get("asset", "-").is_empty())
	# Resolve actual lifetimes after replacement or Stop, even across Block heads.
	var active := {}
	for event in events:
		if event.persistent: continue
		var prior: Dictionary = active.get(event.key, {})
		if not prior.is_empty() and prior.end <= event.at:
			active.erase(event.key)
			prior = {}
		match event.action:
			"Play":
				if not prior.is_empty(): prior.end = event.at
				event.natural_end = event.at + event.span
				event.end = event.natural_end
				active[event.key] = event
			"Stop", "Volume":
				if not prior.is_empty():
					prior.end = minf(prior.natural_end, event.at + event.fade_duration) if event.action == "Stop" else prior.natural_end
	# A Segment owns Voice and SE. Only explicit waits may extend the sequence.
	for event in events:
		if event.has("end") and event.end > cursor + 1e-9:
			event.cut_at_end = true
			event.end = maxf(event.at, cursor)
	var plan := {"blocks": bars, "events": events, "duration": cursor,
		"initial": initial.duplicate(true), "serial": serial, "errors": errors}
	if not unset.is_empty(): plan.unset = unset
	return plan
