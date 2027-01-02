@tool
extends RefCounted

const BlockPlayback = preload("res://Core/Block/BlockPlayback.gd")
const Catalog = preload("res://Core/Assets/CharacterCatalog.gd")
const Formula = preload("res://Core/Interaction/Formula.gd")
const Inline = preload("res://Core/Text/InlineText.gd")

# Syntax and typed values only. Assets stay symbolic; empty IDs are assigned by the host.
const TAGS := {"T":"offset","L":"layer","X":"obj_pos_x","Y":"obj_pos_y","S":"obj_scale","R":"obj_rotation","FH":"flip_h","FV":"flip_v","OP":"obj_opacity","CID":"character_id","Base":"base_name","Ex":"expression_name","Ac":"accessory_name","Img":"image","Video":"video","Mute":"video_mute","Skip":"skip","Text":"text","Font":"font","FS":"font_size","FC":"font_color","Scene":"scene","FT":"fade_type","ST":"slide_type","SX":"slide_from_x","SY":"slide_from_y","SS":"slide_from_scale","SR":"slide_from_rotation","QX":"q_duration_x","QY":"q_duration_y","QGX":"q_gain_x","QGY":"q_gain_y","QFX":"q_frequency_x","QFY":"q_frequency_y","QD":"q_decay_enabled","QJ":"q_jitter","QJA":"q_jitter_amount","WT":"window_fade_type","Speaker":"speaker","Append":"append"}
const TYPES := {"Ch":"character","Img":"image","Text":"sub_text","General":"general","Video":"video"}
const APPEND := {"SameLine": "Same Line", "NewLine": "New Line"}
const EASE := ["Linear","EaseIn","EaseOut","EaseInOut"]
const STATIC_TAGS := ["T","L","X","Y","S","R","FH","FV","OP"]
const WINDOW_STATIC := ["layer","obj_pos_x","obj_pos_y","obj_scale","obj_rotation","flip_h","flip_v","obj_opacity","font","font_size","font_color","horizontal_alignment","speaker_align_to_text","speaker_offset_x","speaker_text_visible","speaker_image","window_rect_visible","window_position","window_size","window_image","window_color",
	"bold","italic","edge","edge_color","edge_size","shadow","shadow_color","shadow_offset","line_spacing","letter_spacing","ruby_size","typewriter","text_speed","show_in_log","window_padding_left","window_padding_top","window_padding_right","window_padding_bottom","window_reference","speaker_font_size","speaker_gap"]
# Settings added after schema 1. They are saved only where they differ from
# the initial value, so that existing works keep their files.
const TEXT_STYLE := ["bold","italic","edge","edge_color","edge_size","shadow","shadow_color","shadow_offset","line_spacing","letter_spacing","ruby_size","typewriter","text_speed","show_in_log","window_padding_left","window_padding_top","window_padding_right","window_padding_bottom","window_reference","speaker_font_size","speaker_gap"]
const OBJECT_STYLE := ["obj_opacity"]
const LATER := TEXT_STYLE + OBJECT_STYLE
var error := ""
var source := ""
var line_number := 0
var used_ids := {}
var structure := []

func fail(message: String) -> void:
	if error.is_empty(): error = "%s:%d: %s" % [source, line_number, message]

func string_value(raw: String) -> String:
	if not raw.begins_with("\""): return raw
	var json := JSON.new()
	if json.parse(raw)!=OK or not json.data is String: fail("Invalid quoted string: " + raw); return ""
	return json.data

# Scan brackets only outside JSON quoted strings; filenames, labels and bodies can contain brackets.
func lex(line: String) -> Array:
	var result := []
	var pos := 0
	while pos < line.length():
		while pos<line.length() and line[pos] in [" ","\t"]: pos+=1
		if pos>=line.length(): break
		if line[pos]!="[": fail("Expected [tag]."); return []
		pos+=1
		var start := pos
		var quoted := false
		var escaped := false
		while pos<line.length():
			var c := line[pos]
			if c=="]" and not quoted: break
			if c=="\"" and not escaped: quoted=not quoted
			escaped=c=="\\" and not escaped
			pos+=1
		if pos==line.length(): fail("Unclosed tag."); return []
		var head := line.substr(start,pos-start)
		pos+=1
		start=pos
		quoted=false
		escaped=false
		while pos<line.length():
			var c := line[pos]
			if c=="[" and not quoted: break
			if c=="\"" and not escaped: quoted=not quoted
			escaped=c=="\\" and not escaped
			pos+=1
		if quoted: fail("Unclosed quoted string."); return []
		result.append({"head":head,"raw":line.substr(start,pos-start).strip_edges()})
	return result

func number(raw: String, integer := false) -> float:
	if not raw.is_valid_float() or not is_finite(raw.to_float()): fail("Invalid number: " + raw); return 0.0
	var value := raw.to_float()
	if integer and value!=floor(value): fail("Expected integer: " + raw)
	return value

func identifier(raw: String) -> String:
	var id := string_value(raw)
	if id.is_empty(): return ""
	if used_ids.has(id): return ""
	used_ids[id] = true
	return id

# The first part with an ID keeps it. A later one is a copy, which gets its own.
func _identify(item: Dictionary, raw: String) -> void:
	item.id = identifier(raw)
	var given := string_value(raw)
	if item.id.is_empty() and not given.is_empty(): item.copy_of = given

func operation(key: String, value: Variant, kind := "value") -> Dictionary:
	return {"key": key, "value": value, "kind": kind}

func tags(tokens: Array, kind: String, seen: Dictionary) -> Array:
	var result: Array = []
	for t in tokens:
		var tag: String = t.head
		var raw: String = t.raw
		if seen.has(tag): fail("Duplicate tag: " + tag); return []
		seen[tag] = true
		if tag == "Type": continue
		if tag in ["Video", "Mute", "Skip"] and kind != "video": fail("Video settings require Type Video."); return []
		if tag in ["FI", "FO", "WI", "WO", "SL"]:
			var duration := number(raw)
			if duration < 0: fail("Negative duration: " + tag)
			if tag in ["FI", "FO"]:
				if seen.has("FI") and seen.has("FO"): fail("FI and FO cannot both be specified.")
				result.append_array([operation("fade_enabled", true), operation("fade_in", tag == "FI"), operation("fade_duration", duration)])
			elif tag in ["WI", "WO"]:
				if kind != "main_text": fail("Window Fade requires W.")
				if seen.has("WI") and seen.has("WO"): fail("WI and WO cannot both be specified.")
				result.append_array([operation("window_fade_enabled", true), operation("window_fade_in", tag == "WI"), operation("window_fade_duration", duration)])
			else: result.append_array([operation("slide_enabled", true), operation("slide_duration", duration)])
		elif tag in ["CW", "CH"]:
			var size := number(raw)
			if size < 1: fail("Capture size must be positive.")
			result.append(operation(tag, size, "capture"))
		elif TAGS.has(tag):
			var key: String = TAGS[tag]
			if tag == "Append":
				if kind != "main_text": fail("Append requires W."); return []
				if not APPEND.has(raw): fail("Append must be SameLine or NewLine: " + raw); return []
				result.append(operation(key, APPEND[raw]))
			elif tag == "Skip":
				var condition := string_value(raw)
				if raw.is_empty(): fail("Skip must be true, false or a condition."); return []
				if condition.to_lower() in ["true", "false"]:
					result.append(operation(key, "On" if condition.to_lower() == "true" else "Off"))
				else:
					if not condition.strip_edges().is_empty() and not Formula.new(condition).error.is_empty(): fail("Invalid Skip condition: " + condition); return []
					result.append_array([operation(key, "Condition"), operation("skip_condition", condition)])
			elif tag in ["FT", "ST", "WT"]:
				var index := EASE.find(string_value(raw))
				if index < 0: fail("Unknown easing: " + raw); return []
				result.append(operation(key, index))
			elif tag in ["Img", "Font", "Scene", "Video"]:
				result.append(operation(tag, string_value(raw), "asset"))
			elif tag in ["FH", "FV", "QD", "QJ", "Mute"]:
				if raw.to_lower() not in ["true", "false"]: fail("Expected true/false: " + tag); return []
				result.append(operation(key, raw.to_lower() == "true"))
			elif tag == "FC":
				var color_text := string_value(raw)
				var components: Variant
				if Color.html_is_valid(color_text):
					var color := Color.html(color_text)
					components = [color.r, color.g, color.b, color.a]
				else:
					var json := JSON.new()
					if json.parse(color_text) != OK: fail("Invalid color: " + raw); return []
					components = json.data
					if not components is Array or components.size() != 4: fail("Invalid color: " + raw); return []
					for component in components:
						if not (component is float or component is int): fail("Invalid color component."); return []
				result.append(operation(key, components, "color"))
			elif tag in ["CID", "Base", "Ex", "Ac", "Text", "Speaker"]:
				result.append(operation(key, string_value(raw)))
			else:
				var parsed := number(raw, tag in ["L", "FS"])
				if (tag in ["L", "S", "SS", "QX", "QY", "QGX", "QGY", "QFX", "QFY", "QJA"] and parsed < 0) or (tag == "FS" and parsed < 1) or (tag == "OP" and (parsed < 0 or parsed > 100)): fail("Out of range: " + tag)
				result.append(operation(key, int(parsed) if tag in ["L", "FS"] else parsed))
			if tag in ["QX", "QY"]: result.append(operation("quake_enabled", true))
		else: fail("Unknown tag: " + tag); return []
	# The composer normalizes each opening/closing batch after applying its tags.
	result.append({"kind": "finalize", "seen": seen.duplicate()})
	return result

func background(tokens: Array) -> Dictionary:
	var result := {"line": line_number, "image": string_value(tokens[0].raw), "operations": []}
	var seen := {"Bg": true}
	for t in tokens.slice(1):
		if seen.has(t.head): fail("Duplicate Bg tag: " + t.head); break
		seen[t.head] = true
		match t.head:
			"BM": result.operations.append(operation("bg_mask", string_value(t.raw), "asset"))
			"BD":
				var duration := number(t.raw)
				if duration < 0: fail("Negative Bg duration.")
				result.operations.append(operation("bg_duration", duration))
			"BS":
				var softness := number(t.raw)
				if softness < 0.001 or softness > 0.5: fail("Bg Softness must be 0.001–0.5.")
				result.operations.append(operation("bg_softness", softness))
			"BMC":
				if t.raw not in ["Alpha", "Luminance"]: fail("Unknown Bg channel.")
				result.operations.append(operation("bg_mask_channel", 1 if t.raw == "Alpha" else 0))
			_: fail("Unknown Bg tag: " + t.head)
	return result

static func is_separator(line: String) -> bool:
	return line.begins_with("***") and line.replace("*", "").is_empty()

func parse(text: String, file: String, windows: Dictionary = {}) -> Array:
	error = ""
	source = file
	structure = []
	var parents := []
	var segments: Array = []
	var segment: Dictionary = {}
	var block: Dictionary = {}
	var entry: Dictionary = {}
	var body: Array = []
	var speaker := ""
	var window_name: String = windows.keys()[0] if windows.size() == 1 else "Main"
	var seen := {}
	var labels := {}
	var bg_seen := false
	var lines := text.trim_prefix("\ufeff").replace("\r\n", "\n").split("\n")
	var i := 0
	while i < lines.size():
		line_number = i + 1
		var line: String = lines[i]
		i += 1
		if not entry.is_empty():
			if not line.begins_with("[/W]"):
				body.append(line.substr(1) if line.begins_with("\\") else line)
				continue
			entry.close = {"line": line_number, "operations": tags(lex(line).slice(1), entry.kind, seen)}
			entry.text = "\n".join(body)
			entry = {}
			if not error.is_empty(): break
			continue
		var stripped := line.strip_edges()
		if stripped.is_empty() or is_separator(stripped): continue
		if not stripped.begins_with("[") or Inline.opens_text(stripped):
			if block.is_empty(): fail("Content must follow Block."); break
			if labels.has(window_name): fail("Duplicate object label: " + window_name); break
			labels[window_name] = true
			var start := i - 1
			var end := i
			while i < lines.size():
				var next := lines[i].strip_edges()
				if next.begins_with("[") and not Inline.opens_text(next) or is_separator(next): break
				i += 1
				if not next.is_empty(): end = i
			block.items.append({"kind": "main_text", "label": window_name, "line": line_number,
				"speaker": speaker, "operations": [], "text": "\n".join(lines.slice(start, end)),
				"builtin": not windows.has(window_name), "close": {"line": end, "operations": []}})
			continue
		var tokens := lex(line)
		if not error.is_empty(): break
		if tokens.is_empty(): continue
		var head: String = tokens[0].head
		if head.begins_with("Group ") or head.begins_with("Route ") or head in ["/Group", "/Route"]:
			var closing := head.begins_with("/")
			var kind := head.trim_prefix("/").get_slice(" ", 0).to_lower()
			var parent: String = "" if parents.is_empty() else parents.back()
			var event := {"kind": "/" + kind if closing else kind}
			if closing:
				if parent != kind or tokens.size() != 1 or tokens[0].raw != "": fail("Unmatched " + head); break
				parents.pop_back()
			else:
				if (kind == "route") != (parent == "group"): fail("Invalid Group / Route nesting."); break
				var label := string_value(head.substr(6))
				if label.strip_edges().is_empty() or label.validate_node_name() != label or tokens[0].raw != "":
					fail("Invalid Group or Route name.")
					break
				event.name = label
				if kind == "group":
					event.mode = "Average"
					event.length = 1
					event.fade_out = {"BGM": 2.0, "Ambient": 2.0}
				else:
					event.condition = ""
				for part in tokens.slice(1):
					if kind == "route" and part.head == "If": event.condition = string_value(part.raw)
					elif kind == "group" and part.head == "Mode" and part.raw in ["Average","Random","Fixed"]: event.mode = part.raw
					elif kind == "group" and part.head == "Length" and part.raw.is_valid_int() and int(part.raw) > 0: event.length = int(part.raw)
					elif kind == "group" and part.head in ["BGMFadeOut", "AmbientFadeOut"]:
						var duration := number(part.raw)
						if duration < 0: fail("Negative Group fade duration.")
						event.fade_out[part.head.trim_suffix("FadeOut")] = duration
					else: fail("Invalid branch setting: " + part.head)
				parents.append(kind)
			if not error.is_empty(): break
			structure.append(event)
			block = {}
			segment = {}
		elif head == "Segment" or head.begins_with("Segment "):
			if not parents.is_empty() and parents.back() == "group": fail("Expected Route."); break
			structure.append({"kind": "segment", "index": segments.size()})
			if tokens.size() != 1 or not tokens[0].raw.is_empty(): fail("Invalid Segment header."); break
			segment = {"id": "", "line": line_number, "blocks": []}
			_identify(segment, head.substr(7).strip_edges())
			segments.append(segment)
			block = {}
		elif head == "Block" or head.begins_with("Block "):
			if segment.is_empty(): fail("Block must follow Segment."); break
			if tokens.size() != 1 or not tokens[0].raw.is_empty(): fail("Invalid Block header."); break
			block = {"id": "", "line": line_number, "items": []}
			_identify(block, head.substr(5).strip_edges())
			segment.blocks.append(block)
			speaker = ""
			bg_seen = false
			labels = {}
		elif block.is_empty(): fail("Content must follow Block."); break
		elif head == "Wait" and not tokens[0].raw.is_empty():
			if block.has("wait") or tokens.size() > 2: fail("Expected one [Wait] per Block."); break
			if tokens.size() == 2:
				# Waiting belongs to a Segment. Dropping the old tag would change the story.
				fail("[Click] is no longer supported. End the Segment here, or call a Functional Segment with Wait Click." if tokens[1].head == "Click" else "Expected only a number after [Wait]."); break
			var seconds := number(tokens[0].raw)
			if seconds < 0.0: fail("Negative Block Wait."); break
			block["wait"] = BlockPlayback.normalized_wait(seconds)
		elif head.begins_with("W ") or head.begins_with("O "):
			if not tokens[0].raw.is_empty(): fail("Unexpected text after object header."); break
			var label := string_value(head.substr(2))
			var kind := "main_text" if head.begins_with("W ") else ""
			if kind.is_empty():
				for t in tokens.slice(1):
					if t.head == "Type": kind = TYPES.get(string_value(t.raw), "")
				if kind.is_empty(): fail("O requires a valid Type."); break
			if label.strip_edges().is_empty(): fail("Object label is required.")
			if labels.has(label): fail("Duplicate object label: " + label)
			labels[label] = true
			seen = {}
			var item := {"kind": kind, "label": label, "line": line_number, "speaker": speaker,
				"operations": tags(tokens.slice(1), kind, seen), "text": "", "close": {}}
			block.items.append(item)
			if kind == "main_text":
				window_name = label
				entry = item
				body = []
		elif head == "Bg":
			if bg_seen: fail("Duplicate Bg."); break
			bg_seen = true
			var item := background(tokens)
			item["kind"] = "background"
			block.items.append(item)
		elif tokens.size() == 1 and tokens[0].raw.is_empty() and head not in ["/W", "W", "O"]:
			speaker = string_value(head)
		else: fail("Unknown structural line: " + head)
		if not error.is_empty(): break
	if error.is_empty() and not entry.is_empty(): fail("Missing [/W].")
	if error.is_empty() and not parents.is_empty(): fail("Missing closing Group or Route.")
	return segments if error.is_empty() else []

# Validation after combining defaults, detail and TXT.
static func entry_error(entry: Dictionary, preceding: Array, character: Dictionary) -> String:
	for other in preceding:
		if other.layer == entry.layer: return "Duplicate Layer %d: %s / %s" % [entry.layer, other.label, entry.label]
	return Catalog.entry_error(entry, character)

static func normalized_effects(state: Dictionary, seen: Dictionary) -> Dictionary:
	var result := {}
	if not state.q_decay_enabled: result["q_jitter"] = false
	if state.fade_enabled and not seen.has("FT"): result["fade_type"] = 0
	if state.slide_enabled and not seen.has("ST"): result["slide_type"] = 0
	if state.window_fade_enabled and not seen.has("WT"): result["window_fade_type"] = 0
	return result
