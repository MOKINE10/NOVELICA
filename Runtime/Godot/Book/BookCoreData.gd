@tool
extends RefCounted

const SectionData = preload("res://Runtime/Godot/Book/SectionCoreData.gd")
const BlockData = preload("res://Runtime/Godot/Block/CoreData.gd")
const Timing = preload("res://Core/Block/UiTiming.gd")

static func capture(book_id: String, first_section_id: String, auto_advance: bool, sections: Array, include_seek := false) -> Dictionary:
	var result: Array = []
	for section in sections:
		var segments: Array = section.path_segments() if include_seek else section.get_segments()
		var data := SectionData.capture(section.section_id, section.auto_advance, segments)
		if not include_seek:
			var error: String = section.route_error()
			if not error.is_empty(): data.route_error = error
		data.name = str(section.name)
		data.next_section_id = section.next_section_id
		if include_seek:
			for i in segments.size():
				var blocks: Array = segments[i].get_blocks()
				for j in blocks.size():
					if blocks[j].ui_controls.is_empty(): continue
					var commands: Array = []
					var entries := BlockData.entries_data(blocks[j].objects)
					for command in blocks[j].ui_controls:
						if command == null:
							commands.append(null)
							continue
						var values := BlockData.command_data(command)
						values["start_time"] = Timing.start_time(values, entries)
						values["duration"] = Timing.duration(values)
						commands.append(values)
					data.segments[i].blocks[j].ui_commands = commands
		result.append(data)
	return {"book_id": book_id, "first_section_id": first_section_id, "auto_advance": auto_advance, "sections": result}
