extends SceneTree

const Parser = preload("res://Core/Text/ScenarioParser.gd")
const Composer = preload("res://Core/Text/ScenarioComposer.gd")
const Writer = preload("res://Core/Text/ScenarioWriter.gd")
var failures := 0

func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)

func _initialize() -> void:
	var defaults := {"character_id": "", "layer": 0, "offset": 0.0, "obj_pos_x": 0.0, "obj_pos_y": 0.0,
		"obj_scale": 1.0, "obj_rotation": 0.0, "flip_h": false, "flip_v": false, "obj_opacity": 100.0, "q_decay_enabled": true,
		"base_name": "[clear]", "expression_name": "[clear]", "accessory_name": "[clear]",
		"capture_size": [500.0, 500.0], "scene": null}
	var context := {"defaults": defaults, "windows": {"Main": {"layer": 20, "font_size": 38, "obj_pos_x": 12.0}},
		"characters": {"A": {"defaults": {"obj_scale": 0.6, "character_id": "A", "base_name": "body"},
			"base": ["body"], "ex": ["[clear]"], "ac": ["[clear]"]}}}
	var detail := {"objects": {
		"Main": {"layer": 90, "font_size": 45, "fade_enabled": true, "fade_type": 2, "fade_duration": 6.0,
			"obj_pos_x": -1.0, "text": "stale", "window_fade_enabled": true},
		"Actor": {"obj_scale": 0.3, "base_name": "stale", "character_id": "stale"},
		"Panel": {"capture_size": [30.0, 40.0]}},
		"background": {"bg_image": {"asset_id": "old", "source": "id"}, "bg_mask": null, "bg_mask_channel": 0,
			"bg_softness": 0.05, "bg_duration": 3.0}, "inspector_order": ["Actor", "removed", "Main"]}
	var original := [context.duplicate(true), detail.duplicate(true)]
	var source := '[Segment s]\n[Block b]\n[O Actor] [Type]Ch [CID]A [L]1\n[話者]\n[W Main] [T]0.16\n\\[/W]本文\n\\\\path\n[/W]\n[O Panel] [Type]General [L]2 [CW]77 [Scene]"missing [scene]"\n'
	var parsed := Parser.new().parse(source, "pure.txt")
	var block: Dictionary = parsed[0].blocks[0]
	var model := Composer.compose_block(block, detail, context)
	check(not model.has("error"), "Can compose without loading assets or creating authoring objects")
	if model.has("error"): quit(1); return
	var main: Dictionary = model.objects[1]
	check(main.layer == 20 and main.obj_pos_x == 12.0 and main.font_size == 45, "TXT-owned fields reset while JSON-only overrides survive")
	check(main.offset == 0.2 and main.speaker == "話者" and main.text == "[/W]本文\n\\path", "Resolved text and timing")
	check(not main.fade_enabled and not main.window_fade_enabled and main.fade_duration == 6.0, "Removing tags disables effects without losing inspector values")
	check(model.objects[0].obj_scale == 0.6 and model.objects[0].base_name == "body", "CID selects current character defaults")
	check(model.objects[2].capture_size == [77.0, 40.0], "Single-axis capture override preserves the other axis")
	check(model.background.bg_image == null and model.background.bg_duration == 0.0 and model.inspector_order == [0, 1], "Missing Bg clears transition and inspector order tracks labels")
	var output := Writer.write([{"id": "s", "blocks": [model]}], context)
	var expected := '****************************************\n[Segment s]\n****************************************\n[Block b]\n[話者]\n[W Main] [T]0.2\n\\[/W]本文\n\\\\path\n[/W]\n[Bg]"" [BM]"" [BD]0.0 [BS]0.05 [BMC]Luminance\n[O Actor] [Type]Ch [CID]A [L]1 [Base]body [Ex]"[clear]" [Ac]"[clear]"\n[O Panel] [Type]General [L]2 [Scene]"missing [scene]" [CW]77.0 [CH]40.0\n'
	check(output == expected, "Core writes canonical ordering, quotes, escapes and default differences")
	check([context, detail] == original, "Composition and writing leave input values unchanged")
	context.windows.Main.obj_pos_x = 99.0
	check(Composer.compose_block(block, detail, context).objects[1].obj_pos_x == 99.0, "Removing a placement tag follows later default edits")
	check(Writer.write([{"id": "s", "blocks": [model]}], context).contains("[X]12.0"), "Writer detects differences from changed defaults")
	context.windows.clear()
	check(Composer.compose_block(block, detail, context) == {"error": "Unknown window: Main", "line": 5}, "Unknown window retains source line")
	var windows := {}
	var data := {"display_name": "Main", "kind": "main_text", "text": "hello", "offset": 0.1, "fade_enabled": true}
	for key in Parser.WINDOW_STATIC: data[key] = main.get(key)
	var saved := Composer.export_detail(data, windows)
	check(not saved.has("layer") and saved.has("text") and saved.has("offset") and not windows.Main.has("fade_enabled"), "Only named static defaults are stripped from detail")
	data.font_size = 55
	saved = Composer.export_detail(data, windows)
	check(saved.font_size == 55 and windows.Main.font_size == 45, "First window sets defaults and later differences remain in detail")
	print("Core Scenario composition checks: %s (%d failures)" % ["PASS" if failures == 0 else "FAIL", failures])
	quit(0 if failures == 0 else 1)
