@tool
extends RefCounted

const SectionModel = preload("res://Core/Section/SectionModel.gd")

static func validate(data: Dictionary) -> String:
	var ids := {}
	for section in data.sections:
		if section.section_id.is_empty() or ids.has(section.section_id): return "Section IDs must be nonempty and unique."
		ids[section.section_id] = true
		var error := SectionModel.validate(section)
		if not error.is_empty(): return error
	return validate_routes(data.first_section_id, data.sections, ids)

static func find_segment(data: Dictionary, target: String) -> Dictionary:
	var location := {}
	for i in data.sections.size():
		var segments: Array = data.sections[i].segments
		for j in segments.size():
			if segments[j].segment_id != target: continue
			if not location.is_empty(): return {}
			location = {"section": i, "segment": j}
	return location

static func validate_routes(first_section_id: String, sections: Array, ids: Dictionary) -> String:
	if not sections.is_empty() and not ids.has(first_section_id): return "Select a valid First Section."
	for section in sections:
		if not section.next_section_id.is_empty() and not ids.has(section.next_section_id): return "Missing Next Section for " + section.name
	return ""

static func preview_index(data: Dictionary) -> int:
	for i in data.sections.size():
		if data.sections[i].section_id == data.first_section_id: return i
	return 0 if not data.sections.is_empty() else -1

# Restore commands in authored Segment/Block order, then stable start-time order
# within each Block. Each item carries the captured command, including its target.
# Within the destination itself, Blocks before the given one count as well.
static func seek_commands(section: Dictionary, index: int, block := 0) -> Array:
	var result: Array = []
	for i in range(section.get('head', 0), index + (1 if block > 0 else 0)):
		var segment: Dictionary = section.segments[i]
		# What is called at the start and at the end belongs to the same Segment.
		var before: Array = segment.get("called_before", [])
		var blocks: Array = before + segment.blocks.slice(0, segment.blocks.size() if i < index else block)
		if i < index: blocks.append_array(segment.get("called_after", []))
		for j in blocks.size():
			var commands: Array = blocks[j].get("ui_commands", [])
			var ordered: Array = []
			for k in commands.size():
				if commands[k] == null or commands[k].start_time < 0.0: continue
				var item: Dictionary = commands[k].duplicate()
				item["segment_index"] = i
				item["block_index"] = j - before.size()
				item["command_index"] = k
				var position := ordered.size()
				while position > 0 and ordered[position - 1].start_time > item.start_time: position -= 1
				ordered.insert(position, item)
			result.append_array(ordered)
	return result
