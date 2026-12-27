@tool
extends RefCounted
# An ID only tells one part of a Book from another. Where two parts have the same
# one, as after copying nodes or TXT, the first keeps it and the other gets a new one.
const KEYS := ["book_id", "section_id", "segment_id", "block_id"]

static func separate(root: Node, used := {}) -> bool:
	var changed := false
	for key in KEYS:
		if not key in root: continue
		if root.get(key).is_empty() or used.has(root.get(key)):
			root.set(key, create(used))
			changed = true
		used[root.get(key)] = true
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
	for child in root.get_children():
		changed = _part(child, used) or changed
	return changed

static func _part(node: Node, used: Dictionary) -> bool:
	return separate(node, used) if node.has_method("branch_kind") or KEYS.any(func(key): return key in node) else false

static func create(used := {}) -> String:
	var id := Crypto.new().generate_random_bytes(8).hex_encode()
	while used.has(id): id = Crypto.new().generate_random_bytes(8).hex_encode()
	return id
