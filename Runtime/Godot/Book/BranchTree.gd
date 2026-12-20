@tool
extends RefCounted

# Balanced events are shared by the TXT writer, route projection and previews.
static func items(parent: Node) -> Array:
	return parent.get_children().filter(func(child): return child.has_method("branch_kind") or child.has_method("get_blocks"))

static func renumber(section: Node) -> void:
	var pending := [section]
	while not pending.is_empty():
		var parent: Node = pending.pop_back()
		var segments := 0
		var groups := 0
		var changes := {}
		for child in items(parent):
			var target: String
			if child.has_method("get_blocks"):
				segments += 1
				target = "Segment%d" % segments
			else:
				pending.append(child)
				if child.branch_kind() != "group": continue
				groups += 1
				target = "Group%d" % groups
				if not child.label.is_empty(): target += " " + child.label
			if str(child.name) != target: changes[child] = target
		# Free the old names first so swapping two siblings cannot add a suffix.
		for child in changes: _set_name(child, "_Renaming_%d" % child.get_instance_id())
		for child in changes: _set_name(child, changes[child])

static func _set_name(child: Node, value: String) -> void:
	if child.has_method("set_numbered_name"): child.set_numbered_name(value)
	else: child.name = value

static func capture(parent: Node) -> Dictionary:
	var pending := []
	pending.append_array(items(parent))
	pending.reverse()
	var groups := []
	var segments := []
	var events := []
	while not pending.is_empty():
		var node = pending.pop_back()
		if node is Dictionary:
			if node.kind == "/group": groups.pop_back()
			events.append(node)
		elif node.has_method("get_blocks"):
			events.append({"kind": "segment", "index": segments.size()})
			segments.append(node)
		else:
			var kind: String = node.branch_kind()
			if kind == "group":
				groups.append(events.size())
				events.append({"kind": kind, "name": node.label if not node.label.is_empty() else "Group", "mode": node.seek_length_mode, "length": node.fixed_length,
					"fade_out": {"BGM": node.bgm_fade_out, "Ambient": node.ambient_fade_out}})
			else:
				events.append({"kind": kind, "name": str(node.name), "condition": node.condition})
			pending.append({"kind": "/" + kind, "parent": -1 if groups.is_empty() else groups.back()})
			var children := items(node)
			children.reverse()
			pending.append_array(children)
	return {"events": events, "segments": segments}

static func section_of(node: Node) -> Node:
	var parent := node.get_parent()
	while parent != null and parent.has_method("branch_kind"): parent = parent.get_parent()
	return parent if parent != null and parent.has_method("claim_segment") else null
