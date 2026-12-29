@tool
extends RefCounted
# Makes the copy of a Functional Segment which a Call Segment step plays.

const AudioPlan = preload("res://Core/Audio/AudioPlan.gd")
const GodotAssets = preload("res://Runtime/Godot/Text/GodotAssets.gd")
const Localization = preload("res://Core/Text/Localization.gd")
const TYPES := ["Picture", "Sound", "Text", "Number"]
# Its parts have the IDs of the original and of the call, so that answers and the
# log tell two calls apart.
const MARK := "@"
const OWN := ["script", "owner", "name", "visible", "process_mode", "unique_name_in_owner", "autoplay", "play_trigger", "reset_trigger"]

static func original(id: String) -> String: return id.get_slice(MARK, 0)

static func text_key(call_id: String, argument: String) -> String:
	return "argument:%s/%s" % [call_id, argument]

static func value_of(argument: Dictionary, step: Dictionary) -> Variant:
	return step.get("arguments", {}).get(argument.id, argument.value)

static func picture(path: String) -> Texture2D:
	path = GodotAssets.runtime_path(path)
	return load(path) as Texture2D if not path.is_empty() and ResourceLoader.exists(path, "Texture2D") else null

static func make(source: Node, step: Dictionary) -> Control:
	var values := {}
	for argument in source.arguments:
		if argument.type == "Picture": values[argument.id] = picture(value_of(argument, step))
		elif argument.type == "Sound": values[argument.id] = GodotAssets.runtime_path(value_of(argument, step))
	var mark: String = MARK + step.call_id
	var result: Control = _copy(source)
	var ids := {}
	for block in source.get_blocks():
		var copy := _copy(block)
		copy.block_id = block.block_id + mark
		ids[block.block_id] = copy.block_id
		_fill(copy, values)
		var objects: Array = copy.objects.duplicate()
		for i in objects.size():
			if objects[i] == null or objects[i].argument_links.is_empty(): continue
			objects[i] = objects[i].duplicate()
			_fill(objects[i], values)
		copy.objects = objects
		result.add_child(copy)
	result.segment_id = source.segment_id + mark
	var sounds := AudioPlan.remap(source.audio_controls, ids)
	for op in sounds:
		if values.has(op.get("argument", "")): op.asset = values[op.argument]
	result.audio_controls = sounds
	result.call_step = step
	result.name = "Call"
	result.visible = false
	return result

static func _fill(target: Object, values: Dictionary) -> void:
	for property in target.argument_links:
		if values.has(target.argument_links[property]): target.set(property, values[target.argument_links[property]])

static func _copy(source: Node) -> Control:
	var result: Control = source.get_script().new()
	for property in source.get_property_list():
		if property.usage & PROPERTY_USAGE_STORAGE and property.name not in OWN: result.set(property.name, source.get(property.name))
	return result
