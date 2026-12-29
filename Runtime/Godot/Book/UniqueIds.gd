@tool
extends RefCounted
# An ID only tells one part of a Book from another. Where two parts have the same
# one, as after copying nodes or TXT, the first keeps it and the other gets a new one.
const AudioPlan = preload("res://Core/Audio/AudioPlan.gd")
const KEYS := ["book_id", "section_id", "segment_id", "block_id"]

static func separate(root: Node, used := {}) -> bool:
	var changed := false
	for key in KEYS:
		if not key in root: continue
		if root.get(key).is_empty() or used.has(root.get(key)):
			root.set(key, create(used))
			changed = true
		used[root.get(key)] = true
	if "on_start" in root: changed = _calls(root, used) or changed
	# What is below a Block is a preview of it.
	if "block_id" in root: return changed
	# Routes lead to Sections, so these keep their IDs before what is in them.
	if "book_id" in root:
		var sections := []
		for child in root.get_children():
			if not "section_id" in child: continue
			if child.section_id.is_empty() or used.has(child.section_id):
				child.section_id = create(used)
				changed = true
			used[child.section_id] = true
			sections.append(child)
		for child in sections:
			for part in child.get_children(): changed = _part(part, used) or changed
		return changed
	var block_ids := {}
	for child in root.get_children():
		var old: String = child.block_id if "block_id" in child else ""
		changed = _part(child, used) or changed
		if not old.is_empty(): block_ids.get_or_add(old, child.block_id)
	if "audio_controls" in root: sync_audio(root, block_ids)
	return changed

# A copied Call Segment keeps its arguments, but is another call.
static func _calls(segment: Node, used: Dictionary) -> bool:
	var changed := false
	for key in ["on_start", "on_end"]:
		var steps: Array = segment.get(key).duplicate(true)
		var given := false
		for step in steps:
			if not step is Dictionary or step.get("action") != "Call Segment": continue
			if step.get("call_id", "").is_empty() or used.has(step.call_id):
				step.call_id = create(used)
				given = true
			used[step.call_id] = true
		if given: segment.set(key, steps)
		changed = given or changed
	return changed

# Sync Block Head stays in the copied Segment. A single Block pasted in
# the same Segment leaves the first occurrence in charge of the cue.
static func sync_audio(segment: Node, ids: Dictionary) -> void:
	for old in ids:
		if old != ids[old]:
			segment.audio_controls = AudioPlan.remap(segment.audio_controls, ids)
			return

static func _part(node: Node, used: Dictionary) -> bool:
	return separate(node, used) if node.has_method("branch_kind") or KEYS.any(func(key): return key in node) else false

static func create(used := {}) -> String:
	var id := Crypto.new().generate_random_bytes(8).hex_encode()
	while used.has(id): id = Crypto.new().generate_random_bytes(8).hex_encode()
	return id
