@tool
extends RefCounted

const SectionData = preload("res://Runtime/Godot/Book/SectionCoreData.gd")
const BlockData = preload("res://Runtime/Godot/Block/CoreData.gd")
const Timing = preload("res://Core/Block/UiTiming.gd")

static func _commands(block: Node) -> Array:
	var commands: Array = []
	var entries := BlockData.entries_data(block.objects)
	for command in block.ui_controls:
		if command == null:
			commands.append(null)
			continue
		var values := BlockData.command_data(command)
		values["start_time"] = Timing.start_time(values, entries)
		values["duration"] = Timing.duration(values)
		commands.append(values)
	return commands

static func capture(book_id: String, first_section_id: String, sections: Array, include_seek := false) -> Dictionary:
	var result: Array = []
	for section in sections:
		var segments: Array = section.path_segments() if include_seek else section.get_segments()
		var data := seek_data(segments, section.section_id) if include_seek else SectionData.capture(section.section_id, segments)
		if not include_seek:
			var error: String = section.route_error()
			if not error.is_empty(): data.route_error = error
		data.name = str(section.name)
		data.next_section_id = section.next_section_id
		result.append(data)
	return {"book_id": book_id, "first_section_id": first_section_id, "sections": result}

static func seek_data(segments: Array, section_id := "") -> Dictionary:
	var data := SectionData.capture(section_id, segments)
	for i in segments.size():
		var blocks: Array = segments[i].get_blocks()
		for j in blocks.size():
			if not blocks[j].ui_controls.is_empty(): data.segments[i].blocks[j].ui_commands = _commands(blocks[j])
		for key in ["on_start", "on_end"]:
			var called := []
			for other in segments[i].called_segments(key):
				for block in other.get_blocks(): called.append({"ui_commands": _commands(block)})
			if not called.is_empty(): data.segments[i]["called_before" if key == "on_start" else "called_after"] = called
	return data
