extends SceneTree

const Text = preload("res://Runtime/Godot/Text/BookText.gd")
const FIXTURE := "res://tests/fixtures/book_manifest_4_6_1.json"

func snapshot(change: String) -> Dictionary:
	var a := {"name": "前半", "properties": {"section_id": "a", "next_section_id": "b"},
		"scenario": "Scenario/a.txt", "segments": {"g1": {"autoplay": true, "segment_id": "stale"}, "deleted": {}}}
	var b := {"name": "後半", "properties": {"section_id": "b"}, "scenario": "Scenario/後半.txt"}
	var manifest := {"schema_version": 1, "book": {"book_id": "book", "first_section_id": "a"}, "sections": [b, a]}
	var details := {"x": {"properties": {"bg_softness": 0.3}, "objects": {"Caption": {"editor_visible": false}}},
		"y": {"properties": {"autoplay": true}}, "deleted": {}}
	var caption := "[O Caption] [Type]Text [Text]本文\n"
	var files := {"Database/Characters.json": "null", "Database/Windows.json": "{}",
		"UI.tscn": FileAccess.get_file_as_string("res://Runtime/Godot/UI/UILayer.tscn"),
		a.scenario: "[Segment g2]\n[Block y]\n[Segment g1]\n[Block x]\n" + caption + "[Block new]\n",
		b.scenario: "[Segment g3]\n[Block z]\n"}
	match change:
		"move":
			files[a.scenario] = "[Segment g2]\n[Block y]\n"
			files[b.scenario] = "[Segment g1]\n[Block x]\n" + caption
		"version": manifest.schema_version = 2
		"metadata": a.segments = []
		"missing": files.erase(a.scenario)
		"name": a.name = b.name
		"reserved": b.name = "UILayer"
		"section": a.properties.section_id = "b"
		"empty": a.properties.section_id = ""
		"first": manifest.book.first_section_id = "absent"
		"next": a.properties.next_section_id = "absent"
		"block": files[a.scenario] += "[Block z]\n"
		"segment": files[a.scenario] += "[Segment g3]\n"
		"cross": files[a.scenario] += "[Block g3]\n"
		"book": files[a.scenario] += "[Segment book]\n"
		"future": files[b.scenario] += "[Block a]\n"
		"details": details.y.properties.block_id = "other"
		"objects": details.x.objects.Caption = false
		"window": files["Database/Windows.json"] = '{"Main":{"text":"old"}}'
		"property": a.segments.g1.autoplay = "wrong"
	files["Book.json"] = JSON.stringify(manifest) if change != "syntax" else "{"
	files["Direction/Blocks.json"] = JSON.stringify(details)
	var text := Text.new()
	var book := text.import_files(files, "fixture")
	if book == null: return {"error": text.error}
	var result := {"first": book.first_section_id, "sections": []}
	for section in book.get_sections():
		var row := {"name": str(section.name), "id": section.section_id, "next": section.next_section_id, "segments": []}
		for segment in section.get_segments():
			var item := {"id": segment.segment_id, "autoplay": segment.autoplay, "blocks": []}
			for block in segment.get_blocks():
				item.blocks.append([block.block_id, block.autoplay, block.bg_softness,
					block.objects[0].editor_visible if not block.objects.is_empty() else null])
			row.segments.append(item)
		result.sections.append(row)
	var saved := text.export_files(book)
	for file in saved:
		# Compare against the pre-extraction fixture, normalizing only its legacy paths.
		if file.ends_with(".txt"):
			result["Scenario/" + file] = saved[file].sha256_text()
		elif file == "Book.json":
			# The fixture was recorded while Auto Advance was still saved.
			var text_then: String = saved[file].replace('"scenario": "', '"scenario": "Scenario/')
			for indent in ["\n\t\t", "\n\t\t\t\t"]:
				text_then = text_then.replace(indent + '"autoplay"', indent + '"auto_advance": true,' + indent + '"autoplay"')
			result[file] = text_then.sha256_text()
		elif file == "Direction/Blocks.json":
			result[file] = saved[file].replace('"asset_root_path": "Fg/"', '"asset_root_path": "res://Resources/Assets/Fg/"').sha256_text()
	book.free()
	return result

func separated(change: String, result: Dictionary) -> bool:
	# Nothing else in the Book leads to the Section which lost its ID.
	if change in ["section", "empty"]: return result.get("error", "").contains("Section")
	if result.has("error"): return false
	var ids := ["book"]
	for section in result.sections:
		ids.append(section.id)
		for segment in section.segments:
			ids.append(segment.id)
			for block in segment.blocks: ids.append(block[0])
	return ids.all(func(id): return not id.is_empty() and ids.count(id) == 1) and ["a", "b", "g1", "g2", "g3", "x", "y", "z"].all(func(id): return id in ids)

func _initialize() -> void:
	var results := {}
	for change in ["original", "move", "version", "metadata", "missing", "name", "reserved", "section", "empty",
			"first", "next", "block", "segment", "cross", "book", "future", "details", "objects", "window", "property", "syntax"]:
		results[change] = snapshot(change)
	if "--record" in OS.get_cmdline_user_args():
		if FileAccess.file_exists("res://Core/Text/BookManifest.gd"):
			push_error("Record only in the pre-extraction copy")
			quit(1)
			return
		FileAccess.open(FIXTURE, FileAccess.WRITE).store_string(JSON.stringify(results, "\t") + "\n")
		print("Recorded Book manifest cases: ", results.size())
	else:
		var expected: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(FIXTURE))
		var normalized: Dictionary = JSON.parse_string(JSON.stringify(results))
		# An ID which is there twice was an error. Now the later part gets its own.
		for change in results:
			if not expected[change].get("error", "").contains("Duplicate") or not separated(change, results[change]): continue
			normalized[change] = expected[change]
		for change in results:
			if normalized[change] != expected[change]:
				push_error("Manifest case %s differs: %s" % [change, results[change]])
		var ok := normalized == expected
		print("Book manifest compatibility checks: ", "PASS" if ok else "FAIL")
		quit(0 if ok else 1)
		return
	quit(0)
