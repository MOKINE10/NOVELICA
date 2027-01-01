extends SceneTree

const Scenario = preload("res://Runtime/Godot/Text/Scenario.gd")
const Section = preload("res://Runtime/Godot/Book/Section.gd")
const Values = preload("res://Runtime/Godot/Text/Values.gd")
const Database = preload("res://Runtime/Godot/Character/CharacterDatabase.gd")
const Profile = preload("res://Runtime/Godot/Character/CharacterProfile.gd")
const FIXTURE = "res://tests/fixtures/scenario_composition_4_6_1.json"
var failures := 0

func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)

func scenario() -> RefCounted:
	var s := Scenario.new()
	s.windows = {"Main": {"layer": 20, "obj_pos_x": 15.0, "font_size": 32, "speaker_offset_x": 22.0}}
	var profile := Profile.new()
	profile.character_id = "actor"
	profile.obj_pos_y = 88.0
	profile.obj_scale = 0.75
	s.database = Database.new()
	s.database.characters.assign([profile])
	s.details = {"block": {
		"properties": {"bg_duration": 9.0, "bg_softness": 0.2, "bg_mask_channel": 1},
		"objects": {
			"Main": {"speaker": "cached", "text": "cached", "offset": 0.9, "layer": 90, "obj_pos_x": -8.0,
				"font_size": 42, "fade_enabled": true, "fade_duration": 7.5, "fade_type": 3, "slide_enabled": true,
				"window_fade_enabled": true, "quake_enabled": true, "editor_visible": false},
			"Actor": {"obj_pos_y": -100.0, "obj_scale": 0.2, "base_name": "stale", "character_id": "old"},
			"Caption": {"font_size": 77, "text": "stale", "layer": 5},
			"Scene": {"capture_size": {"$type": "Vector2", "value": [190, 250]}}
		}, "inspector_order": ["Caption", "unknown", "Actor", "Main"]}}
	return s

func snapshot(body: String) -> Dictionary:
	var initial := Scenario.text_style()
	var usual: Dictionary = Values.new().properties(Scenario.Entry.new())
	var s = scenario()
	var section := Section.new()
	var segments: Array = s.parse("[Segment seg]\n[Block block]\n" + body, "compose.txt")
	var result := {"error": s.error, "txt": "", "objects": [], "bg": [], "order": []}
	for segment in segments: section.add_child(segment)
	if not segments.is_empty():
		var block = segments[0].get_blocks()[0]
		result.txt = s.write(section)
		result.bg = [block.bg_duration, block.bg_softness, block.bg_mask_channel]
		result.order = Array(block.inspector_order)
		for entry in block.objects:
			var properties: Dictionary = Values.new().properties(entry)
			# Pre-video fixtures have no video fields. Only their exact
			# defaults are ignored; every other value must still match.
			if properties.get("video") == null and properties.get("video_mute") == false:
				properties.erase("video")
				properties.erase("video_mute")
			# The same holds for the text settings which came later.
			for key in Scenario.CoreParser.TEXT_STYLE:
				if properties[key] == initial[key]: properties.erase(key)
			for key in ["video_fit", "video_bars", "video_bars_color"]:
				if properties[key] == usual[key]: properties.erase(key)
			if properties.append == "Off": properties.erase("append")
			if properties.argument_links.is_empty(): properties.erase("argument_links")
			if properties.skip == "Off" and properties.skip_condition == "":
				properties.erase("skip")
				properties.erase("skip_condition")
			result.objects.append(properties)
	section.free()
	return result

func check_embedded_assets() -> void:
	var s = scenario()
	var texture := GradientTexture2D.new()
	texture.gradient = Gradient.new()
	var codec := Values.new()
	s.windows.Main.window_image = codec.encode(texture)
	s.details.block.objects.Caption.font = codec.encode(SystemFont.new())
	check(codec.error.is_empty(), "Encode inline defaults and detail")
	var source := "[Segment seg]\n[Block block]\n[W Main]\nfirst\n[/W]\n[O Caption] [Type]Text [Font]@detail [L]3\n[Block other]\n[W Main]\nsecond\n[/W]\n"
	var section := Section.new()
	var segments: Array = s.parse(source, "assets.txt")
	check(s.error.is_empty() and segments.size() == 1, "Restore embedded assets: " + s.error)
	for segment in segments: section.add_child(segment)
	if not segments.is_empty():
		var blocks: Array = segments[0].get_blocks()
		var image: Texture2D = blocks[0].objects[0].window_image
		check(image is GradientTexture2D and image != blocks[1].objects[0].window_image, "Window resources stay independent across blocks")
		check(blocks[0].objects[1].font is SystemFont and s.write(section).contains("[Font]@detail"), "Keep embedded font reference on export")
	section.free()
	s = scenario()
	s.details.block.objects.Caption.layer = "bad"
	var invalid: Array = s.parse("[Segment seg]\n[Block block]\n[O Caption] [Type]Text [L]3\n", "invalid.txt")
	check(invalid.is_empty() and s.error == "invalid.txt:3: Invalid property type: layer", "Validate detail even when TXT overrides the field")
	for segment in invalid: segment.free()

func _initialize() -> void:
	var cases := [
		snapshot("[話者]\n[W Main]\n本文\n[/W]\n[O Actor] [Type]Ch [CID]actor [L]2\n[O Caption] [Type]Text [L]3\n[O Scene] [Type]General [CW]88 [L]4\n"),
		snapshot("[話者]\n[W Main] [L]8 [Speaker]別名 [T]0.16 [WI]0.1\n複数行\n\\[/W]本文\n[/W] [FI]0.2 [SL]0.4 [SX]-2 [QX]0.3 [QD]false [QJ]true\n[Bg]\"\" [BD]0.1\n[O Actor] [Type]Ch [CID]actor [Y]123 [S]2 [L]1\n"),
		snapshot("[O Caption] [Type]Text [Text]\"A [B]\" [FC]#ffaa22 [FS]14 [FO]0.3 [FT]EaseInOut\n"),
		snapshot("[W Main]\n本文\n[/W]\n[O Actor] [Type]Ch [CID]actor [L]20\n"),
		snapshot("[O Actor] [Type]Ch [CID]actor [Base]bad\n")
	]
	if "--record" in OS.get_cmdline_user_args():
		if FileAccess.file_exists("res://Core/Text/ScenarioComposer.gd"):
			push_error("Use the pre-composition baseline"); quit(1); return
		FileAccess.open(FIXTURE, FileAccess.WRITE).store_string(JSON.stringify(cases, "\t") + "\n")
		print("Recorded legacy composition cases: ", cases.size())
	else:
		check_embedded_assets()
		var expected: Array = JSON.parse_string(FileAccess.get_file_as_string(FIXTURE)
			# Recorded before the Assets folder. Only the places of assets are written in another way.
			.replace("Missing asset: res://Resources/Assets/", "Missing asset: res://Assets/").replace("res://Resources/Assets/", ""))
		for i in cases.size():
			check(JSON.parse_string(JSON.stringify(cases[i])) == expected[i], "Legacy settings and exact TXT match case %d: %s" % [i, cases[i].error])
		print("Scenario composition checks: %s (%d failures)" % ["PASS" if failures == 0 else "FAIL", failures])
	quit(0 if failures == 0 else 1)
