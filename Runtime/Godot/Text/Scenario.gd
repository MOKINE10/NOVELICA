@tool
extends RefCounted
const Entry = preload("res://Runtime/Godot/Block/BlockEntry.gd")
const Block = preload("res://Runtime/Godot/Block/Block.gd")
const Segment = preload("res://Runtime/Godot/Book/Segment.gd")
const GodotAssets = preload("res://Runtime/Godot/Text/GodotAssets.gd")
const Values = preload("res://Runtime/Godot/Text/Values.gd")
const SEPARATOR := "****************************************"
const TAGS := {"T":"offset","L":"layer","X":"obj_pos_x","Y":"obj_pos_y","S":"obj_scale","R":"obj_rotation","FH":"flip_h","FV":"flip_v","CID":"character_id","Base":"base_name","Ex":"expression_name","Ac":"accessory_name","Img":"image","Text":"text","Font":"font","FS":"font_size","FC":"font_color","Scene":"scene","FT":"fade_type","ST":"slide_type","SX":"slide_from_x","SY":"slide_from_y","SS":"slide_from_scale","SR":"slide_from_rotation","QX":"q_duration_x","QY":"q_duration_y","QGX":"q_gain_x","QGY":"q_gain_y","QFX":"q_frequency_x","QFY":"q_frequency_y","QD":"q_decay_enabled","QJ":"q_jitter","QJA":"q_jitter_amount","WT":"window_fade_type","Speaker":"speaker"}
const TYPES := {"Ch":"character","Img":"image","Text":"sub_text","General":"general"}
const EASE := ["Linear","EaseIn","EaseOut","EaseInOut"]
const STATIC_TAGS := ["T","L","X","Y","S","R","FH","FV"]
const WINDOW_STATIC := ["layer","obj_pos_x","obj_pos_y","obj_scale","obj_rotation","flip_h","flip_v","font","font_size","font_color","horizontal_alignment","speaker_align_to_text","speaker_offset_x","speaker_text_visible","speaker_image","window_rect_visible","window_position","window_size","window_image","window_color"]
var error := ""
var source := ""
var line_number := 0
var codec := Values.new()
var windows := {}
var details := {}
var database: Resource
var used_ids := {}
var generated_ids := false

func fail(message: String) -> void:
	if error.is_empty(): error = "%s:%d: %s" % [source,line_number,message]

static func quote(value: Variant) -> String:
	if value is bool: return "true" if value else "false"
	if value is String:
		if value.is_empty() or value.contains("[") or value.contains("]") or value.contains("\"") or value.contains("\\") or value.contains(" ") or value.contains("\n") or value.contains("\t") or value.contains("\r"):
			return JSON.stringify(value)
		return value
	return str(value)

func token(tag: String, value: Variant) -> String:
	return " [%s]%s" % [tag,quote(value)]

func asset_text(asset: Resource) -> String:
	if asset==null: return ""
	return GodotAssets.stored_path(asset.resource_path) if not asset.resource_path.is_empty() and not "::" in asset.resource_path else "@detail"

func entry_tags(entry: Resource, baseline: Resource, tags: Array) -> String:
	var text := ""
	for tag in tags:
		var key: String = TAGS[tag]
		var value: Variant = entry.get(key)
		if value == baseline.get(key): continue
		if value is Resource: value = asset_text(value)
		if value is Color: value = JSON.stringify([value.r,value.g,value.b,value.a])
		text += token(tag,value)
	return text

func effects(entry: Resource, window := false) -> String:
	if window:
		return token("WI" if entry.window_fade_in else "WO",entry.window_fade_duration)+token("WT",EASE[entry.window_fade_type]) if entry.window_fade_enabled else ""
	var text := ""
	if entry.fade_enabled: text += token("FI" if entry.fade_in else "FO",entry.fade_duration)+token("FT",EASE[entry.fade_type])
	if entry.slide_enabled:
		text += token("SL",entry.slide_duration)+token("ST",EASE[entry.slide_type])
		for tag in ["SX","SY","SS","SR"]: text += token(tag,entry.get(TAGS[tag]))
	if entry.quake_enabled:
		for tag in ["QX","QY","QGX","QGY","QFX","QFY","QD","QJ","QJA"]: text += token(tag,entry.get(TAGS[tag]))
	return text

func baseline(kind: String, label: String, character_id := "") -> Resource:
	var entry := Entry.new()
	entry.kind=kind
	if kind=="main_text":
		if not windows.has(label): fail("Unknown window: " + label)
		else: codec.apply(entry,windows[label])
	elif kind=="character" and database!=null:
		var profile: Resource = database.find_character(character_id)
		if profile!=null:
			for key in profile.default_properties(): entry.set(key,profile.default_properties()[key])
	return entry

func write(section: Node) -> String:
	var lines := PackedStringArray()
	for segment in section.get_segments():
		lines.append(SEPARATOR)
		lines.append("[Segment %s]"%quote(segment.segment_id))
		for block in segment.get_blocks():
			lines.append(SEPARATOR)
			lines.append("[Block %s]"%quote(block.block_id))
			for entry in block.objects:
				if entry.kind!="main_text": continue
				lines.append("[%s]"%quote(entry.speaker))
				lines.append("[W %s]"%quote(entry.display_name)+entry_tags(entry,baseline(entry.kind,entry.display_name),STATIC_TAGS)+effects(entry,true))
				for line in entry.text.split("\n"):
					# In a W body only an unescaped [/W] line is structural.
					lines.append("\\"+line if line.begins_with("\\") or line.begins_with("[/W]") else line)
				lines.append("[/W]"+effects(entry))
			lines.append("[Bg]"+quote(asset_text(block.bg_image))+token("BM",asset_text(block.bg_mask))+token("BD",block.bg_duration)+token("BS",block.bg_softness)+token("BMC","Alpha" if block.bg_mask_channel==1 else "Luminance"))
			for entry in block.objects:
				if entry.kind=="main_text": continue
				var text := "[O %s]"%quote(entry.display_name)+token("Type",TYPES.find_key(entry.kind))
				if entry.kind=="character": text += token("CID",entry.character_id)
				var defaults := baseline(entry.kind,entry.display_name,entry.character_id)
				text += entry_tags(entry,defaults,STATIC_TAGS)
				if entry.kind=="character":
					for tag in ["Base","Ex","Ac"]: text += token(tag,entry.get(TAGS[tag]))
				elif entry.kind=="image": text += token("Img",asset_text(entry.image))
				elif entry.kind=="sub_text": text += token("Text",entry.text)+entry_tags(entry,defaults,["Font","FS","FC"])
				elif entry.kind=="general": text += token("Scene",asset_text(entry.scene))+token("CW",entry.capture_size.x)+token("CH",entry.capture_size.y)
				lines.append(text+effects(entry))
			if block.wait>0.0: lines.append("[Wait]"+quote(block.wait))
	return "\n".join(lines)+"\n"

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

func new_id(raw: String) -> String:
	var id := string_value(raw)
	if id.is_empty():
		generated_ids=true
		id=Crypto.new().generate_random_bytes(8).hex_encode()
		while used_ids.has(id): id=Crypto.new().generate_random_bytes(8).hex_encode()
	if used_ids.has(id): fail("Duplicate ID: " + id)
	used_ids[id]=true
	return id

func number(raw: String, integer := false) -> float:
	if not raw.is_valid_float() or not is_finite(raw.to_float()): fail("Invalid number: " + raw); return 0.0
	var value := raw.to_float()
	if integer and value!=floor(value): fail("Expected integer: " + raw)
	return value

func asset(raw: String, existing: Resource, folder: String) -> Resource:
	var path := string_value(raw)
	if path=="@detail":
		if existing==null: fail("@detail requires an existing asset in Blocks.json.")
		return existing
	if path.is_empty(): return null
	if not path.begins_with("res://"):
		path=folder.path_join(path)
		if path.get_extension().is_empty(): path+=".png"
	if not path.begins_with("res://Resources/") and folder!="res://Scenes/": fail("Asset must be under Resources: " + path); return null
	path = GodotAssets.runtime_path(path)
	if not ResourceLoader.exists(path): fail("Missing asset: " + path); return null
	return load(path)

func apply_tags(entry: Resource, tokens: Array, seen: Dictionary) -> void:
	for t in tokens:
		var tag: String=t.head
		var raw: String=t.raw
		if seen.has(tag): fail("Duplicate tag: " + tag); return
		seen[tag]=true
		if tag=="Type": continue
		if tag in ["FI","FO","WI","WO","SL"]:
			var duration := number(raw)
			if duration<0: fail("Negative duration: " + tag)
			if tag in ["FI","FO"]:
				if seen.has("FI") and seen.has("FO"): fail("FI and FO cannot both be specified.")
				entry.fade_enabled=true; entry.fade_in=tag=="FI"; entry.fade_duration=duration
			elif tag in ["WI","WO"]:
				if entry.kind!="main_text": fail("Window Fade requires W.")
				if seen.has("WI") and seen.has("WO"): fail("WI and WO cannot both be specified.")
				entry.window_fade_enabled=true; entry.window_fade_in=tag=="WI"; entry.window_fade_duration=duration
			else: entry.slide_enabled=true; entry.slide_duration=duration
		elif tag in ["CW","CH"]:
			var size: Vector2=entry.capture_size
			if tag=="CW": size.x=number(raw)
			else: size.y=number(raw)
			if size.x<1 or size.y<1: fail("Capture size must be positive.")
			entry.capture_size=size
		elif TAGS.has(tag):
			var key: String=TAGS[tag]
			var value: Variant=entry.get(key)
			if tag in ["FT","ST","WT"]:
				var index := EASE.find(string_value(raw))
				if index<0: fail("Unknown easing: " + raw); return
				entry.set(key,index)
			elif tag in ["Img","Font","Scene"]:
				var resource := asset(raw,value,"res://Scenes/" if tag=="Scene" else ("res://Resources/Assets/Image/" if tag=="Img" else "res://Resources/"))
				if resource!=null and ((tag=="Img" and not resource is Texture2D) or (tag=="Font" and not resource is Font) or (tag=="Scene" and not resource is PackedScene)):
					fail("Wrong asset type for " + tag); return
				entry.set(key,resource)
			elif value is bool:
				if raw.to_lower() not in ["true","false"]: fail("Expected true/false: " + tag); return
				entry.set(key,raw.to_lower()=="true")
			elif value is int or value is float:
				var parsed := number(raw,value is int)
				if (tag in ["L","S","SS","QX","QY","QGX","QGY","QFX","QFY","QJA"] and parsed<0) or (tag=="FS" and parsed<1): fail("Out of range: " + tag)
				entry.set(key,parsed)
			elif value is Color:
				var color_text := string_value(raw)
				if Color.html_is_valid(color_text): entry.set(key,Color.html(color_text))
				else:
					var components: Variant=JSON.parse_string(color_text)
					if not components is Array or components.size()!=4: fail("Invalid color: " + raw); return
					for component in components:
						if not (component is float or component is int): fail("Invalid color component."); return
					entry.set(key,Color(components[0],components[1],components[2],components[3]))
			else: entry.set(key,string_value(raw))
			if tag in ["QX","QY"]: entry.quake_enabled=true
		else: fail("Unknown tag: " + tag); return
	# Enforce the same Quake constraint regardless of textual property order.
	if not entry.q_decay_enabled:
		entry.q_jitter=false
	if entry.fade_enabled and not seen.has("FT"): entry.fade_type=0
	if entry.slide_enabled and not seen.has("ST"): entry.slide_type=0
	if entry.window_fade_enabled and not seen.has("WT"): entry.window_fade_type=0

func create_entry(block: Node, kind: String, label: String, tokens: Array, builtin_window := false) -> Resource:
	if label.strip_edges().is_empty(): fail("Object label is required.")
	for other in block.objects:
		if other.display_name==label: fail("Duplicate object label: " + label)
	var cid := ""
	for t in tokens:
		if t.head=="CID": cid=string_value(t.raw)
	var defaults := Entry.new() if builtin_window else baseline(kind,label,cid)
	if builtin_window: defaults.layer=20
	var entry := Entry.new()
	var data: Dictionary=details.get(block.block_id,{}).get("objects",{}).get(label,{})
	codec.apply(entry,data)
	# TXT owns these values; removing an effect tag disables it, never revives a cached effect.
	var reset_tags := STATIC_TAGS.duplicate()
	if kind=="character": reset_tags.append_array(["CID","Base","Ex","Ac"])
	if kind=="sub_text": reset_tags.append_array(["Text","Font","FS","FC"])
	for tag in reset_tags: entry.set(TAGS[tag],defaults.get(TAGS[tag]))
	if kind=="main_text":
		for key in WINDOW_STATIC:
			# JSON detail keeps only differences from the named window defaults.
			if not data.has(key): entry.set(key,defaults.get(key))
		for tag in STATIC_TAGS: entry.set(TAGS[tag],defaults.get(TAGS[tag]))
	entry.kind=kind; entry.display_name=label
	entry.fade_enabled=false; entry.slide_enabled=false; entry.quake_enabled=false; entry.window_fade_enabled=false
	return entry

func append_entry(block: Node, entry: Resource) -> void:
	for other in block.objects:
		if other.layer==entry.layer: fail("Duplicate Layer %d: %s / %s"%[entry.layer,other.display_name,entry.display_name])
	if entry.kind=="character" and not entry.character_id.is_empty():
		var profile: Resource=database.find_character(entry.character_id) if database!=null else null
		if profile==null: fail("Unknown Character ID: " + entry.character_id)
		else:
			for pair in [["base_name","base"],["expression_name","ex"],["accessory_name","ac"]]:
				if entry.get(pair[0]) not in profile.labels(pair[1]): fail("Unknown material label: " + str(entry.get(pair[0])))
	block.objects.append(entry)

static func is_separator(line: String) -> bool:
	return line.begins_with("***") and line.replace("*","").is_empty()

func parse(text: String, file: String) -> Array:
	source=file
	var segments := []
	var segment: Node
	var block: Node
	var entry: Resource
	var body := PackedStringArray()
	var speaker := ""
	# Only the window name carries across Blocks, and only within this Section.
	var window_name := "Main"
	if not windows.has(window_name) and windows.size()==1:
		window_name=windows.keys()[0]
	var seen := {}
	var bg_seen := false
	var wait_seen := false
	var lines := text.trim_prefix("\ufeff").replace("\r\n","\n").split("\n")
	var i := 0
	while i<lines.size():
		line_number=i+1
		var line: String=lines[i]
		i+=1
		if entry!=null:
			if not line.begins_with("[/W]"):
				body.append(line.substr(1) if line.begins_with("\\") else line)
				continue
			apply_tags(entry,lex(line).slice(1),seen)
			entry.text="\n".join(body)
			append_entry(block,entry)
			entry=null
			if not error.is_empty(): break
			continue
		var stripped := line.strip_edges()
		if stripped.is_empty() or is_separator(stripped): continue
		if not stripped.begins_with("["):
			if block==null: fail("Content must follow Block."); break
			# Keep internal blank lines, but exclude spacing before the next tag or divider.
			var start := i-1
			var end := i
			while i<lines.size():
				var next := lines[i].strip_edges()
				if next.begins_with("[") or is_separator(next): break
				i+=1
				if not next.is_empty(): end=i
			var plain := create_entry(block,"main_text",window_name,[],not windows.has(window_name))
			plain.speaker=speaker
			plain.text="\n".join(lines.slice(start,end))
			append_entry(block,plain)
			if not codec.error.is_empty(): fail(codec.error)
			if not error.is_empty(): break
			continue
		var tokens := lex(line)
		if not error.is_empty(): break
		if tokens.is_empty(): continue
		var head: String=tokens[0].head
		if head=="Segment" or head.begins_with("Segment "):
			if tokens.size()!=1 or not tokens[0].raw.is_empty(): fail("Invalid Segment header."); break
			segment=Segment.new(); segment.segment_id=new_id(head.substr(7).strip_edges()); segments.append(segment); block=null
		elif head=="Block" or head.begins_with("Block "):
			if segment==null: fail("Block must follow Segment."); break
			if tokens.size()!=1 or not tokens[0].raw.is_empty(): fail("Invalid Block header."); break
			block=Block.new(); block.block_id=new_id(head.substr(5).strip_edges()); segment.add_child(block)
			codec.apply(block,details.get(block.block_id,{}).get("properties",{}))
			speaker=""; bg_seen=false; wait_seen=false; block.wait=0.0
			# Missing Bg means transparent, with no transition by default.
			block.bg_image=null; block.bg_mask=null; block.bg_duration=0.0
		elif block==null: fail("Content must follow Block."); break
		elif head=="Wait" and not tokens[0].raw.is_empty():
			if wait_seen or tokens.size()!=1: fail("Expected one [Wait] per Block."); break
			wait_seen=true
			var seconds := number(tokens[0].raw)
			if seconds<0.0: fail("Negative Block Wait."); break
			block.wait=seconds
		elif head.begins_with("W ") or head.begins_with("O "):
			if not tokens[0].raw.is_empty(): fail("Unexpected text after object header."); break
			var label := string_value(head.substr(2))
			var kind := "main_text" if head.begins_with("W ") else ""
			if kind.is_empty():
				for t in tokens.slice(1):
					if t.head=="Type": kind=TYPES.get(string_value(t.raw),"")
				if kind.is_empty(): fail("O requires a valid Type."); break
			var created := create_entry(block,kind,label,tokens.slice(1))
			seen={}
			if kind=="main_text":
				window_name=label
				created.speaker=speaker
			apply_tags(created,tokens.slice(1),seen)
			if kind=="main_text": entry=created; body=PackedStringArray()
			else: append_entry(block,created)
		elif head=="Bg":
			if bg_seen: fail("Duplicate Bg."); break
			bg_seen=true
			var original: Dictionary=details.get(block.block_id,{}).get("properties",{})
			var bg:=asset(tokens[0].raw,codec.decode(original.get("bg_image")),"res://Resources/Assets/Bg/")
			if bg!=null and not bg is Texture2D: fail("Bg requires a texture."); break
			block.bg_image=bg
			seen={"Bg":true}
			for t in tokens.slice(1):
				if seen.has(t.head): fail("Duplicate Bg tag: " + t.head); break
				seen[t.head]=true
				match t.head:
					"BM":
						var mask:=asset(t.raw,codec.decode(original.get("bg_mask")),"res://Resources/")
						if mask!=null and not mask is Texture2D: fail("Bg Mask requires a texture.")
						else: block.bg_mask=mask
					"BD":
						var duration := number(t.raw)
						if duration<0: fail("Negative Bg duration.")
						block.bg_duration=duration
					"BS":
						var softness := number(t.raw)
						if softness<0.001 or softness>0.5: fail("Bg Softness must be 0.001–0.5.")
						block.bg_softness=softness
					"BMC":
						if t.raw not in ["Alpha","Luminance"]: fail("Unknown Bg channel.")
						block.bg_mask_channel=1 if t.raw=="Alpha" else 0
					_: fail("Unknown Bg tag: " + t.head)
			if (block.bg_image!=null and not block.bg_image is Texture2D) or (block.bg_mask!=null and not block.bg_mask is Texture2D): fail("Bg requires textures.")
		elif tokens.size()==1 and tokens[0].raw.is_empty() and head not in ["/W","W","O"]:
			speaker=string_value(head)
		else: fail("Unknown structural line: " + head)
		if not codec.error.is_empty(): fail(codec.error)
		if not error.is_empty(): break
	if error.is_empty() and entry!=null: fail("Missing [/W].")
	for item in segments:
		for child in item.get_blocks():
			var labels: Array=details.get(child.block_id,{}).get("inspector_order",[])
			var order := PackedInt32Array()
			for label in labels:
				for j in child.objects.size():
					if child.objects[j].display_name==label: order.append(j)
			child.inspector_order=order
		var validation: String=item.validate()
		if not validation.is_empty(): fail(validation)
	if not error.is_empty():
		for item in segments: item.free()
		return []
	return segments
