@tool
extends RefCounted

const SegmentData = preload("res://Runtime/Godot/Book/SegmentCoreData.gd")

static func capture(section_id: String, segments: Array) -> Dictionary:
	var result: Array = []
	for segment in segments:
		result.append(SegmentData.for_segment(segment))
	return {"section_id": section_id, "segments": result}
