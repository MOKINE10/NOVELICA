@tool
extends RefCounted

const Parser = preload("res://Core/Text/ScenarioParser.gd")
const Assets = preload("res://Core/Assets/AssetReference.gd")

# Context contains plain entry defaults, named windows and character profiles.
# Only the first occurrence of each window establishes its saved defaults.
static func export_detail(data: Dictionary, windows: Dictionary, initial := {}) -> Dictionary:
	# These belong to TXT alone.
	if data.has("append") or data.has("skip"):
		data = data.duplicate()
		for key in ["append", "skip", "skip_condition"]: data.erase(key)
	# Omit unused fields so existing schema 1 works retain identical hashes.
	if data.kind != "video" and data.has("video"):
		data = data.duplicate()
		data.erase("video")
		data.erase("video_mute")
	for key in ["video_fit", "video_bars", "video_bars_color"]:
		if data.kind != "video" or data.get(key) == initial.get(key): data.erase(key)
	if data.kind != "main_text":
		if not initial.is_empty():
			data = data.duplicate()
			for key in Parser.TEXT_STYLE:
				if data[key] == initial[key]: data.erase(key)
		return data
	var label: String = data.display_name
	if not windows.has(label):
		var defaults := {}
		for key in Parser.WINDOW_STATIC:
			if not initial.has(key) or data[key] != initial[key]: defaults[key] = data[key]
		windows[label] = defaults
	var detail := data.duplicate()
	for key in Parser.WINDOW_STATIC:
		if data[key] == windows[label].get(key, initial.get(key)): detail.erase(key)
	return detail

static func baseline(context: Dictionary, kind: String, label: String, cid: String) -> Dictionary:
	var result: Dictionary = context.defaults.duplicate()
	if kind == "main_text":
		result.merge(context.windows[label], true)
	elif kind == "character" and context.characters.has(cid):
		result.merge(context.characters[cid].defaults, true)
	return result

static func compose_entry(item: Dictionary, detail: Dictionary, context: Dictionary) -> Dictionary:
	var cid := ""
	for op in item.operations:
		if op.get("key") == "character_id": cid = op.value
	var defaults: Dictionary
	if item.get("builtin", false):
		defaults = context.defaults.duplicate()
		defaults.layer = 20
	else:
		defaults = baseline(context, item.kind, item.label, cid)
	var values := defaults.duplicate()
	values.merge(detail, true)
	# These properties belong to TXT. Missing tags revert to the current
	# defaults even when the previous save left a value in Blocks.json.
	var reset := Parser.STATIC_TAGS.duplicate()
	if item.kind == "character": reset.append_array(["CID", "Base", "Ex", "Ac"])
	if item.kind == "video": reset.append_array(["Video", "Mute"])
	if item.kind == "main_text": values["append"] = "Off"
	if item.kind == "video": values.merge({"skip": "Off", "skip_condition": ""}, true)
	if item.kind == "sub_text": reset.append_array(["Text", "Font", "FS", "FC"])
	for tag in reset:
		var key: String = Parser.TAGS[tag]
		values[key] = defaults[key]
	values["kind"] = item.kind
	values["display_name"] = item.label
	for key in ["fade_enabled", "slide_enabled", "quake_enabled", "window_fade_enabled"]:
		values[key] = false
	if item.kind == "main_text": values["speaker"] = item.speaker
	var failure := _apply(values, item.operations, item.line, detail)
	if not failure.is_empty(): return failure
	if item.kind == "main_text":
		failure = _apply(values, item.close.operations, item.close.line, detail)
		if not failure.is_empty(): return failure
		values["text"] = item.text
	return values

static func _apply(values: Dictionary, operations: Array, line: int, detail: Dictionary) -> Dictionary:
	for op in operations:
		match op.kind:
			"value":
				match op.key:
					"offset": values["offset"] = float(maxi(0, roundi(op.value * 10.0))) / 10.0
					"q_decay_enabled":
						values[op.key] = op.value
						if not op.value: values["q_jitter"] = false
					"q_jitter": values[op.key] = op.value and values.q_decay_enabled
					_: values[op.key] = op.value
			"color": values[op.key] = op.value.duplicate()
			"capture":
				var size: Array = values.capture_size.duplicate()
				size[0 if op.key == "CW" else 1] = op.value
				values["capture_size"] = size
			"asset":
				var key: String = Parser.TAGS.get(op.key, op.key)
				var ref := Assets.from_tag(op.key, op.value, line, detail.get(key))
				if ref.has("error"): return ref
				values[key] = ref
			"finalize": values.merge(Parser.normalized_effects(values, op.seen), true)
	return {}

static func compose_background(item: Dictionary, detail: Dictionary) -> Dictionary:
	# Bg omission clears the image, mask and transition, retaining softness/channel.
	var values := detail.duplicate()
	values["bg_image"] = null
	values["bg_mask"] = null
	values["bg_duration"] = 0.0
	if not item.is_empty():
		var image := Assets.from_tag("Bg", item.image, item.line, detail.get("bg_image"))
		if image.has("error"): return image
		values["bg_image"] = image
		var failure := _apply(values, item.operations, item.line, detail)
		if not failure.is_empty(): return failure
	return values

# The same block shape is accepted by ScenarioWriter. The adapter supplies
# validated property values and holds any resource instances outside this data.
static func compose_block(block: Dictionary, detail: Dictionary, context: Dictionary) -> Dictionary:
	var objects: Array = []
	var preceding: Array = []
	var indices := {}
	var bg := {}
	for item in block.items:
		if item.kind == "background":
			bg = item
			continue
		if item.kind == "main_text" and not item.get("builtin", false) and not context.windows.has(item.label):
			return {"error": "Unknown window: " + item.label, "line": item.line}
		var cached: Dictionary = detail.objects.get(item.label, {})
		var values := compose_entry(item, cached, context)
		if values.has("error"): return values
		var profile: Dictionary = context.characters.get(values.character_id, {})
		var validation := Parser.entry_error(values.merged({"label": item.label}), preceding, profile)
		if not validation.is_empty():
			return {"error": validation, "line": item.close.get("line", item.line)}
		indices[item.label] = objects.size()
		preceding.append({"label": item.label, "layer": values.layer})
		objects.append(values)
	var order: Array = []
	for label in detail.get("inspector_order", []):
		if indices.has(label): order.append(indices[label])
	var background := compose_background(bg, detail.background)
	if background.has("error"): return background
	return {"id": block.id, "wait": block.get("wait", 0.0), "background": background,
		"objects": objects, "inspector_order": order}
