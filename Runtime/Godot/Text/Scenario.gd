@tool
extends RefCounted
const UniqueIds = preload("res://Runtime/Godot/Book/UniqueIds.gd")
const Entry = preload("res://Runtime/Godot/Block/BlockEntry.gd")
const Block = preload("res://Runtime/Godot/Block/Block.gd")
const TreeData = preload("res://Runtime/Godot/Book/BranchTree.gd")
const Group = preload("res://Runtime/Godot/Book/Group.gd")
const Route = preload("res://Runtime/Godot/Book/Route.gd")
const Segment = preload("res://Runtime/Godot/Book/Segment.gd")
const Values = preload("res://Runtime/Godot/Text/Values.gd")
const GodotAssets = preload("res://Runtime/Godot/Text/GodotAssets.gd")
const Assets = preload("res://Core/Assets/AssetReference.gd")
const CoreParser = preload("res://Core/Text/ScenarioParser.gd")
const Manifest = preload("res://Core/Text/BookManifest.gd")
const Composer = preload("res://Core/Text/ScenarioComposer.gd")
const Writer = preload("res://Core/Text/ScenarioWriter.gd")
const BG_FIELDS := ["bg_image", "bg_mask", "bg_duration", "bg_softness", "bg_mask_channel"]
const WINDOW_STATIC = CoreParser.WINDOW_STATIC
var error := ""
var source := ""
var line_number := 0
var codec := Values.new()
var assets := GodotAssets.new()
var windows := {}
var details := {}
var database: Resource
var catalog := {}
var used_ids := {}
var generated_ids := false

func fail(message: String) -> void:
	if error.is_empty(): error = "%s:%d: %s" % [source,line_number,message]

# The adapter retains actual assets. The text model only sees IDs and
# information about which validated source owns an embedded reference.
func _capture(object: Object, keys: Array, origin := "detail") -> Dictionary:
	var result := {}
	for key in keys:
		var value: Variant = object.get(key)
		if value is Resource:
			result[str(key)] = assets.stored(str(key), value.resource_path, origin)
		elif value is Color: result[str(key)] = [value.r, value.g, value.b, value.a]
		elif value is Vector2: result[str(key)] = [value.x, value.y]
		else: result[str(key)] = value
	return result

# The initial values as they would be saved.
static func text_style() -> Dictionary:
	var entry := Entry.new()
	var values := Values.new()
	var result := {}
	for key in CoreParser.TEXT_STYLE: result[key] = values.encode(entry.get(key))
	return result

func _context() -> Dictionary:
	var entry := Entry.new()
	var keys: Array = []
	for property in entry.get_property_list():
		# The links to arguments stay in the details.
		if property.name != "argument_links" and property.usage & PROPERTY_USAGE_STORAGE and property.usage & PROPERTY_USAGE_SCRIPT_VARIABLE:
			keys.append(str(property.name))
	var characters: Dictionary = catalog.get("characters", {})
	if catalog.is_empty() and database != null:
		characters = database.core_catalog().characters
	return {"defaults": _capture(entry, keys), "windows": {}, "characters": characters}

func _window(label: String, context: Dictionary, resources: Dictionary) -> void:
	if resources.has(label): return
	if not windows.has(label):
		fail("Unknown window: " + label)
		return
	var window := Entry.new()
	window.kind = "main_text"
	codec.apply(window, windows[label])
	if not codec.error.is_empty():
		fail(codec.error)
		return
	resources[label] = window
	context.windows[label] = _capture(window, WINDOW_STATIC, "window")

func write(section: Node) -> String:
	return write_segments(section.get_segments(), TreeData.capture(section).events)

func write_segments(sources: Array, events: Array) -> String:
	var context := _context()
	var resources := {}
	var segments: Array = []
	var keys: Array = context.defaults.keys()
	for segment in sources:
		var blocks: Array = []
		for block in segment.get_blocks():
			var objects: Array = []
			for entry in block.objects:
				if entry.kind == "main_text":
					_window(entry.display_name, context, resources)
					if not error.is_empty(): return ""
				objects.append(_capture(entry, keys))
			blocks.append({"id": block.block_id, "wait": block.wait, "wait_for_click": block.wait_for_click, "background": _capture(block, BG_FIELDS), "objects": objects})
		segments.append({"id": segment.segment_id, "blocks": blocks})
	return Writer.write(segments, context, events)

func assign_id(id: String) -> String:
	if not id.is_empty(): return id
	generated_ids = true
	id = Crypto.new().generate_random_bytes(8).hex_encode()
	while used_ids.has(id): id = Crypto.new().generate_random_bytes(8).hex_encode()
	used_ids[id] = true
	return id

func _resolve_asset(ref: Dictionary, existing: Resource) -> Resource:
	line_number = ref.line
	var resource: Resource
	match ref.source:
		"empty": return null
		"detail": resource = existing
		"id":
			var resolved := assets.resolve(ref)
			if resolved.has("error"):
				fail(resolved.error)
				return null
			if ResourceLoader.exists(resolved.path): resource = load(resolved.path)
			if resource == null:
				fail("Missing asset: " + resolved.path)
				return null
	var actual := ""
	if resource is Texture2D: actual = "texture"
	elif resource is VideoStream: actual = "video"
	elif resource is Font: actual = "font"
	elif resource is PackedScene: actual = "scene"
	var validation := Assets.type_error(ref, actual)
	if not validation.is_empty():
		fail(validation)
		return null
	return resource

func _apply_values(object: Object, values: Dictionary, window: Resource = null) -> void:
	for key in values:
		var value: Variant = values[key]
		if value is Dictionary:
			match value.get("origin", ""):
				"detail": continue # Already applied and type-checked by Values.
				"window": value = window.get(key)
				_:
					value = _resolve_asset(value, object.get(key))
					if not error.is_empty(): return
		elif value is Array:
			if value.size() == 4: value = Color(value[0], value[1], value[2], value[3])
			else: value = Vector2(value[0], value[1])
		if object.get(key) != value: object.set(key, value)

func _restore_block(block: Node, parsed: Dictionary, context: Dictionary) -> void:
	var detail: Dictionary = parsed.detail
	codec.apply(block, detail.get("properties", {}))
	if not codec.error.is_empty():
		fail(codec.error)
		return
	var cached := {"background": _capture(block, BG_FIELDS), "objects": {},
		"inspector_order": detail.get("inspector_order", [])}
	var resources := {}
	var entries := {}
	for item in parsed.items:
		if item.kind == "background": continue
		line_number = item.line
		if item.kind == "main_text" and not item.get("builtin", false):
			_window(item.label, context, resources)
			if not error.is_empty(): return
		var entry := Entry.new()
		var properties: Dictionary = detail.get("objects", {}).get(item.label, {})
		# Validate even cached properties that TXT later overrides.
		codec.apply(entry, properties)
		if not codec.error.is_empty():
			fail(codec.error)
			return
		var fields: Array = []
		for key in properties:
			if context.defaults.has(key): fields.append(key)
		cached.objects[item.label] = _capture(entry, fields)
		entries[item.label] = entry
	var model := Composer.compose_block(parsed, cached, context)
	if model.has("error"):
		line_number = model.line
		fail(model.error)
		return
	block.wait = model.wait
	block.wait_for_click = model.wait_for_click
	_apply_values(block, model.background)
	if not error.is_empty(): return
	for values in model.objects:
		var entry: Resource = entries[values.display_name]
		_apply_values(entry, values, resources.get(values.display_name))
		if not error.is_empty(): return
		block.objects.append(entry)
	block.inspector_order = PackedInt32Array(model.inspector_order)

func parse(text: String, file: String) -> Array:
	source = file
	if not error.is_empty(): return []
	var parser := Manifest.new()
	var data := parser.parse_section(text, file, used_ids, {}, details, windows)
	line_number = parser.line_number
	if not parser.error.is_empty():
		error = parser.error
		return []
	return restore_section(data)

func restore_section(data: Dictionary) -> Array:
	source = data.source
	var segments: Array = []
	var context := _context()
	for segment_data in data.segments:
		var segment := Segment.new()
		segment.segment_id = assign_id(segment_data.id)
		segments.append(segment)
		var block_ids := {}
		for block_data in segment_data.blocks:
			line_number = block_data.line
			var block := Block.new()
			block.block_id = assign_id(block_data.id)
			var old: String = block_data.get("copy_of", block_data.id)
			if not old.is_empty(): block_ids.get_or_add(old, block.block_id)
			segment.add_child(block)
			_restore_block(block, block_data, context)
			if not error.is_empty(): break
		if not error.is_empty(): break
		line_number = data.end_line
		if not segment_data.properties.is_empty():
			codec.apply(segment, segment_data.properties)
			if not codec.error.is_empty():
				error = codec.error
				break
		UniqueIds.sync_audio(segment, block_ids)
		var validation: String = segment.validate()
		if not validation.is_empty():
			fail(validation)
			break
	line_number = data.end_line
	if not error.is_empty():
		for segment in segments: segment.free()
		return []
	if not data.has("structure"): return segments
	var top := []
	var parents := []
	for item in data.structure:
		if item.kind.begins_with("/"):
			parents.pop_back()
			continue
		var node: Node
		if item.kind == "segment":
			node = segments[item.index]
		elif item.kind == "group":
			node = Group.new()
			node.label = "" if item.name == "Group" else item.name
			node.seek_length_mode = item.mode
			node.fixed_length = item.length
			node.bgm_fade_out = item.fade_out.BGM
			node.ambient_fade_out = item.fade_out.Ambient
		else:
			node = Route.new()
			node.name = item.name
			node.condition = item.condition
		if parents.is_empty(): top.append(node)
		else: parents.back().add_child(node, true)
		if item.kind != "segment": parents.append(node)
	return top
