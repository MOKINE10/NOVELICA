extends SceneTree
const Scenario = preload("res://Runtime/Godot/Text/Scenario.gd")
const Values = preload("res://Runtime/Godot/Text/Values.gd")
const Section = preload("res://Runtime/Godot/Book/Section.gd")
const FIXTURE = "res://tests/fixtures/scenario_parse_4_6_1.json"
var failures := 0

func snapshot(text: String, details := {}) -> Dictionary:
	var parser := Scenario.new()
	parser.windows = {"Main": {"layer": 20}, "Aside": {"layer": 21}}
	parser.details = details
	var segments := parser.parse(text, "Section.txt")
	var result := {"error": parser.error, "segments": [], "written": ""}
	var section := Section.new()
	var codec := Values.new()
	var initial := Scenario.text_style()
	var usual: Dictionary = Values.new().properties(Scenario.Entry.new())
	for segment in segments:
		var item := {"id": segment.segment_id, "blocks": []}
		for block in segment.get_blocks():
			var data := codec.properties(block, ["objects", "play_trigger", "reset_trigger", "argument_links"])
			data.objects = []
			for entry in block.objects:
				var properties := codec.properties(entry)
				# Pre-video fixtures have no video fields. Only their exact
				# defaults are equivalent to absence in these legacy cases.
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
				data.objects.append(properties)
			item.blocks.append(data)
		result.segments.append(item)
		section.add_child(segment)
	if parser.error.is_empty(): result.written = parser.write(section)
	section.free()
	return result

func _initialize() -> void:
	var prefix := "[Segment s]\n[Block b]\n"
	var cases: Array = []
	cases.append(snapshot("\ufeff" + prefix.replace("\n", "\r\n") + "[話者]\r\n[W Main] [T]0.16 [WI]0.3\r\n\r\n  日本語 [タグ]  \r\n\\[/W]本文\r\n\\\\先頭\r\n[/W] [FI]0.4 [SL]0.2 [ST]EaseOut [SX]-2\r\n[W Aside]\r\n別窓\r\n[/W]\r\n"))
	cases.append(snapshot(prefix + '[O "Caption [A]"] [Type]Text [Text]"行1\\n行2" [L]2 [FC]"[0.1,0.2,0.3,0.4]" [FS]24 [FH]true [QX]0.3 [QY]0.4 [QD]false [QJ]true\n[O General] [Type]General [L]3 [Scene]res://Scenes/Display/TextureDisplay.tscn [CW]321 [CH]456\n[Bg]"" [BD]0.5 [BS]0.03 [BMC]Alpha\n'))
	cases.append(snapshot(prefix + '[O T] [Type]Text [FC]#ff008080 [QJ]true [QD]false\n'))
	cases.append(snapshot(prefix + '[O Img] [Type]Img [Img]""\n[Bg]""\n', {"b": {"objects": {"Img": {"fade_enabled": true, "fade_duration": 9.0, "q_decay_enabled": false, "obj_pos_x": 8.0}}, "inspector_order": ["Img"]}}))
	for invalid in [
		'[O A] [Type]Img [FI]oops\n', '[O A] [Type]Img [FI]-1\n', '[O A] [Type]Img [L]1.5\n',
		'[W Main]\nbody\n', '[O A] [Type]Img [FT]Unknown\n', '[O A] [Type]Img [FH]yes\n',
		'[O A] [Type]Img [FI]1 [FO]1\n', '[O A] [Type]Img [X]1 [X]2\n',
		'[O A] [Type]Img [Mystery]1\n', '[O A] [Type]Img [WI]1\n',
		'[O A] [Type]Text [FC]"[1,2]"\n', '[Bg]"" [BS]0.9\n',
		'[Bg]""\n[Bg]""\n', '[O A] [Type]Img\n[O A] [Type]Img\n',
		'[W Main]\na\n[/W]\n[O A] [Type]Img [L]20\n', '[O A] [Type]Ch [CID]missing\n',
		'[W Unknown]\nbody\n[/W]\n', '[O A] [Type]Img [Img]missing_asset_xyz\n',
		'[O A] [Type]Img [Img]@detail\n', '[Block b]\n', '[O A] [Type]Img [Text]"unclosed\n',
		'[W Main] [FI]0.1\nx\n[/W] [FI]0.2\n']:
		cases.append(snapshot(prefix + invalid))
	if "--record" in OS.get_cmdline_user_args():
		if FileAccess.file_exists("res://Core/Text/ScenarioParser.gd"):
			push_error("Record in pre-extraction baseline only"); quit(1); return
		FileAccess.open(FIXTURE, FileAccess.WRITE).store_string(JSON.stringify(cases, "\t") + "\n")
		print("Recorded legacy Scenario cases: ", cases.size())
	else:
		var expected: Array = JSON.parse_string(FileAccess.get_file_as_string(FIXTURE)
			# Recorded before the Assets folder. Only the places of assets are written in another way.
			.replace("Missing asset: res://Resources/Assets/", "Missing asset: res://Assets/").replace("Assets/Image/", "Assets/Img/").replace("res://Resources/Assets/", ""))
		for i in cases.size():
			# JSON normalizes numeric types and serialized resources to values.
			# The later part with the same ID gets its own now.
			if expected[i].error.contains("Duplicate ID") and cases[i].error.is_empty() and not cases[i].segments.is_empty(): continue
			if JSON.parse_string(JSON.stringify(cases[i])) != expected[i]:
				failures += 1
				push_error("Scenario case %d differs: %s / %s" % [i, cases[i].error, expected[i].error])
		print("Scenario compatibility checks: %s (%d failures)" % ["PASS" if failures == 0 else "FAIL", failures])
	quit(0 if failures == 0 else 1)
