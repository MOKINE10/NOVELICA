extends SceneTree
const Scenario = preload("res://Runtime/Godot/Text/Scenario.gd")
const Text = preload("res://Runtime/Godot/Text/BookText.gd")
const Values = preload("res://Runtime/Godot/Text/Values.gd")
const Section = preload("res://Runtime/Godot/Book/Section.gd")
var failures := 0

func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)

func parser_for(files: Dictionary) -> RefCounted:
	var parser := Scenario.new()
	parser.windows = JSON.parse_string(files["Database/Windows.json"])
	parser.details = JSON.parse_string(files["Direction/Blocks.json"])
	parser.database = Values.new().decode(JSON.parse_string(files["Database/Characters.json"]))
	return parser

func section_from(parser: RefCounted, source: String, file: String) -> Node:
	var section := Section.new()
	for segment in parser.parse(source, file): section.add_child(segment)
	check(parser.error.is_empty(), file + ": " + parser.error)
	return section

func _initialize() -> void:
	var book = load("res://Examples/BookDemo.tscn").instantiate()
	var text := Text.new()
	var files := text.export_files(book)
	check(text.error.is_empty(), "Export initial Section fixtures")
	var manifest: Dictionary = JSON.parse_string(files["Book.json"])
	check(manifest.sections.size() == 3, "All three demo scenarios are exercised")
	for record in manifest.sections:
		var file: String = record.scenario
		var first := parser_for(files)
		var section := section_from(first, files[file], file)
		var written: String = first.write(section)
		check(written == files[file], "Read/write keeps original TXT bytes: " + file)
		var second := parser_for(files)
		var again := section_from(second, written, file)
		check(second.write(again) == written, "Read/write/read/write is stable: " + file)
		for i in section.get_segments().size():
			var a = section.get_segments()[i]
			var b = again.get_segments()[i]
			check(a.segment_id == b.segment_id, "Segment IDs survive reparse")
			for j in a.get_blocks().size():
				check(a.get_blocks()[j].block_id == b.get_blocks()[j].block_id, "Block IDs survive reparse")
		section.free()
		again.free()
	book.free()
	var first := Scenario.new()
	first.windows = {"Main": {"layer": 20}}
	first.used_ids["reserved"] = true
	var section := section_from(first, "[Segment]\n[Block]\n[W Main]\nnew\n[/W]\n[Segment explicit]\n[Block fixed]\n", "new.txt")
	check(first.generated_ids, "Godot adapter supplies omitted IDs")
	var segment = section.get_segments()[0]
	check(segment.segment_id.length() == 16 and segment.get_blocks()[0].block_id.length() == 16, "Generated IDs preserve existing format")
	check(segment.segment_id != segment.get_blocks()[0].block_id and first.used_ids.has("explicit") and first.used_ids.has("fixed"), "Generated and explicit IDs share the collision registry")
	var second := Scenario.new()
	second.windows = first.windows
	var written: String = first.write(section)
	var again := section_from(second, written, "new.txt")
	check(not second.generated_ids and second.write(again) == written, "Generated IDs persist on the next read")
	section.free()
	again.free()
	var failed := Scenario.new()
	var result: Array = failed.parse('[Segment s]\n[Block b]\n[O A] [Type]Img [Img]"res://Assets/Font/mplus-1c-regular.ttf"\n', "wrong.txt")
	check(result.is_empty() and failed.error == "wrong.txt:3: Wrong asset type for Img", "Host rejects existing assets of the wrong type with source location")
	check(failed.parse("[Segment later]\n", "later.txt").is_empty(), "A failed import cannot silently resume with a partial document")
	print("Scenario roundtrip checks: %s (%d failures)" % ["PASS" if failures == 0 else "FAIL", failures])
	quit(0 if failures == 0 else 1)
