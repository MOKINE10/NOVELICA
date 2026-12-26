@tool
extends RefCounted

const Parser = preload("res://Core/Text/ScenarioParser.gd")
const Composer = preload("res://Core/Text/ScenarioComposer.gd")

const SEPARATOR := "****************************************"

static func quote(value: Variant) -> String:
	if value is bool: return "true" if value else "false"
	if value is String:
		if value.is_empty() or value.contains("[") or value.contains("]") or value.contains("\"") or value.contains("\\") or value.contains(" ") or value.contains("\n") or value.contains("\t") or value.contains("\r"):
			return JSON.stringify(value)
		return value
	return str(value)

static func token(tag: String, value: Variant) -> String:
	return " [%s]%s" % [tag, quote(value)]

static func asset_text(asset: Variant) -> String:
	if asset == null: return ""
	return "@detail" if asset.source == "detail" else asset.asset_id

static func entry_tags(entry: Dictionary, defaults: Dictionary, tags: Array) -> String:
	var text := ""
	for tag in tags:
		var key: String = Parser.TAGS[tag]
		var value: Variant = entry[key]
		if value == defaults[key]: continue
		if tag == "Font": value = asset_text(value)
		if tag == "FC": value = JSON.stringify(value)
		text += token(tag, value)
	return text

static func effects(entry: Dictionary, window := false) -> String:
	if window:
		if not entry.window_fade_enabled: return ""
		return token("WI" if entry.window_fade_in else "WO", entry.window_fade_duration) + token("WT", Parser.EASE[entry.window_fade_type])
	var text := ""
	if entry.fade_enabled:
		text += token("FI" if entry.fade_in else "FO", entry.fade_duration) + token("FT", Parser.EASE[entry.fade_type])
	if entry.slide_enabled:
		text += token("SL", entry.slide_duration) + token("ST", Parser.EASE[entry.slide_type])
		for tag in ["SX", "SY", "SS", "SR"]: text += token(tag, entry[Parser.TAGS[tag]])
	if entry.quake_enabled:
		for tag in ["QX", "QY", "QGX", "QGY", "QFX", "QFY", "QD", "QJ", "QJA"]:
			text += token(tag, entry[Parser.TAGS[tag]])
	return text

static func object_line(entry: Dictionary, context: Dictionary) -> String:
	var text := "[O %s]" % quote(entry.display_name) + token("Type", Parser.TYPES.find_key(entry.kind))
	if entry.kind == "character": text += token("CID", entry.character_id)
	var defaults := Composer.baseline(context, entry.kind, entry.display_name, entry.character_id)
	text += entry_tags(entry, defaults, Parser.STATIC_TAGS)
	match entry.kind:
		"character":
			for tag in ["Base", "Ex", "Ac"]: text += token(tag, entry[Parser.TAGS[tag]])
		"video":
			text += token("Video", asset_text(entry.video))
			if entry.video_mute: text += token("Mute", true)
			match entry.get("skip", "Off"):
				"On": text += token("Skip", true)
				"Condition": text += token("Skip", entry.skip_condition)
		"image": text += token("Img", asset_text(entry.image))
		"sub_text": text += token("Text", entry.text) + entry_tags(entry, defaults, ["Font", "FS", "FC"])
		"general":
			text += token("Scene", asset_text(entry.scene)) + token("CW", entry.capture_size[0]) + token("CH", entry.capture_size[1])
	return text + effects(entry)

static func write(segments: Array, context: Dictionary, structure := []) -> String:
	var lines := PackedStringArray()
	if structure.is_empty():
		for i in segments.size(): structure.append({"kind": "segment", "index": i})
	for item in structure:
		lines.append(SEPARATOR)
		match item.kind:
			"group":
				var header := "[Group %s] [Mode]%s [Length]%d" % [quote(item.name), item.mode, item.length]
				for track in ["BGM", "Ambient"]:
					var duration: float = item.get("fade_out", {}).get(track, 2.0)
					if duration != 2.0: header += token(track + "FadeOut", duration)
				lines.append(header)
				continue
			"route":
				lines.append("[Route %s]" % quote(item.name) + (token("If", item.condition) if not item.condition.is_empty() else ""))
				continue
			"/group", "/route":
				lines.append("[/%s]" % item.kind.substr(1).capitalize())
				continue
		var segment: Dictionary = segments[item.index]
		lines.append("[Segment %s]" % quote(segment.id))
		for block in segment.blocks:
			lines.append(SEPARATOR)
			lines.append("[Block %s]" % quote(block.id))
			for entry in block.objects:
				if entry.kind != "main_text": continue
				var speaker: String = entry.speaker
				var reserved := speaker.begins_with("Group ") or speaker.begins_with("Route ") or speaker in ["/Group", "/Route"]
				lines.append("[%s]" % (JSON.stringify(speaker) if reserved else quote(speaker)))
				var defaults := Composer.baseline(context, entry.kind, entry.display_name, "")
				lines.append("[W %s]" % quote(entry.display_name) + entry_tags(entry, defaults, Parser.STATIC_TAGS)
					+ (token("Append", Parser.APPEND.find_key(entry.append)) if Parser.APPEND.values().has(entry.get("append")) else "") + effects(entry, true))
				for line in entry.text.split("\n"):
					lines.append("\\" + line if line.begins_with("\\") or line.begins_with("[/W]") else line)
				lines.append("[/W]" + effects(entry))
			var bg: Dictionary = block.background
			lines.append("[Bg]" + quote(asset_text(bg.bg_image)) + token("BM", asset_text(bg.bg_mask))
				+ token("BD", bg.bg_duration) + token("BS", bg.bg_softness)
				+ token("BMC", "Alpha" if bg.bg_mask_channel == 1 else "Luminance"))
			for entry in block.objects:
				if entry.kind != "main_text": lines.append(object_line(entry, context))
			var click: bool = block.get("wait_for_click", false)
			if block.get("wait", 0.0) > 0.0 or click: lines.append("[Wait]" + quote(block.get("wait", 0.0)) + (token("Click", true) if click else ""))
	return "\n".join(lines) + "\n"
