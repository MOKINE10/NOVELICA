extends SceneTree
const Parser = preload("res://Core/Text/ScenarioParser.gd")
var failures := 0

func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)

func values_only(value: Variant) -> bool:
	if value is Array:
		for item in value:
			if not values_only(item): return false
		return true
	if value is Dictionary:
		for key in value:
			if not key is String or not values_only(value[key]): return false
		return true
	return value == null or value is String or value is bool or value is int or value is float

func _initialize() -> void:
	var parser := Parser.new()
	var data := parser.parse('[Segment s]\n[Block b]\n[O "画像 [A]"] [Type]Img [Img]missing_asset [L]3 [T]0.16\n[Bg]@detail [BM]missing_mask\n[W Main] [WI]0.3\n\n  日本語  \n\\[/W]literal\n\\\\slash\n[/W] [FI]0.2 [FT]EaseOut\n', "values.txt")
	check(parser.error.is_empty() and data.size() == 1 and values_only(data), "Parser returns plain values without loading nonexistent assets: " + parser.error + " / " + str(data))
	if data.size() == 1:
		var block: Dictionary = data[0].blocks[0]
		check(block.items[0].operations[0].value == "missing_asset" and block.items[1].image == "@detail", "Asset references remain symbolic")
		check(block.items[0].operations[2].value == 0.16, "Parser retains numeric input until composition")
		check(block.items[2].text == "\n  日本語  \n[/W]literal\n\\slash", "Body whitespace and escaped structural lines survive")
		check(block.items[2].line == 5 and block.items[2].close.line == 10, "Opening and closing source locations survive")
	var other := parser.parse('[Segment s]\n', "other.txt")
	check(parser.error.is_empty() and other[0].id == "" and other[0].copy_of == "s", "ID registry spans Section parses")
	parser = Parser.new()
	data = parser.parse('[Segment]\n[Block]\n[O A] [Type]Text [Text]"a\\nb" [FC]#ff0000\n', "new.txt")
	check(parser.error.is_empty() and data[0].id.is_empty() and data[0].blocks[0].id.is_empty(), "Core leaves omitted IDs for host allocation")
	check(values_only(data), "Colors are RGBA arrays, not engine values")
	parser = Parser.new()
	data = parser.parse("[Segment]\n[Block]\n[Su]\n本文\n\n続き\n[Wait]1.504\n***\n[Block]\n地の文", "draft.txt", {"Aside": {}})
	check(values_only(data) and data.size() == 1, "Plain text stays in the Core model")
	if data.size() == 1:
		var first: Dictionary = data[0].blocks[0]
		var second: Dictionary = data[0].blocks[1]
		check(first.wait == 1.5 and first.items[0].text == "本文\n\n続き" and first.items[0].speaker == "Su", "Plain paragraph with rounded wait")
		check(second.items[0].label == "Aside" and second.items[0].speaker == "" and not second.has("wait"), "Only the window is inherited")
	for text in [
		"[Segment]\n[Block]\n[Wait]-1", "[Segment]\n[Block]\n[Wait]0.0\n[Wait]1",
		"[Segment]\n[Block]\n[Wait]nan", "[Segment]\n[Block]\n[O A] [Type]Wait",
		'[Block b]\n', '[Segment s] trailing\n', '[Segment s]\n[Block b]\n[O A] [Type]Unknown\n',
		'[Segment s]\n[Block b]\n[O A] [Type]Img [X]nan\n',
		'[Segment s]\n[Block b]\n[O A] [Type]Img [S]-1\n',
		'[Segment s]\n[Block b]\n[O A] [Type]General [CW]0\n',
		'[Segment s]\n[Block b]\n[O A] [Type]Text [FC]"[1,2,3,\"bad\"]"\n',
		'[Segment s]\n[Block b]\n[W Main] [WI]1\nx\n[/W] [WO]1\n',
		'[Segment s]\n[Block b]\n[O " "] [Type]Img\n']:
		parser = Parser.new()
		check(parser.parse(text, "bad.txt").is_empty() and parser.error.begins_with("bad.txt:"), "Invalid syntax yields no partial document: " + text)
	var state := {"q_decay_enabled": false, "fade_enabled": true, "slide_enabled": true, "window_fade_enabled": true}
	check(Parser.normalized_effects(state, {"FT": true}) == {"q_jitter": false, "slide_type": 0, "window_fade_type": 0}, "Post-merge normalization keeps explicit easing and enforces Jitter constraint")
	var entry := {"kind": "character", "label": "Actor", "layer": 1, "character_id": "actor", "base_name": "body", "expression_name": "[clear]", "accessory_name": "[clear]"}
	check(Parser.entry_error(entry, [{"label": "Other", "layer": 1}], {}) == "Duplicate Layer 1: Other / Actor", "Resolved Layer collisions are validated in Core")
	check(Parser.entry_error(entry, [], {}) == "Unknown Character ID: actor", "Character identity is checked using host-supplied metadata")
	var character := {"base": ["body"], "ex": ["[clear]"], "ac": ["[clear]"]}
	check(Parser.entry_error(entry, [], character).is_empty(), "Valid material labels pass")
	entry.base_name = "missing"
	check(Parser.entry_error(entry, [], character) == "Unknown material label: missing", "Unknown material labels reject")
	print("Core Scenario checks: %s (%d failures)" % ["PASS" if failures == 0 else "FAIL", failures])
	quit(0 if failures == 0 else 1)
