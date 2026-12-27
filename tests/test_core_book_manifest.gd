extends SceneTree

const Manifest = preload("res://Core/Text/BookManifest.gd")
var failures := 0

func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)

func plain(value: Variant) -> bool:
	if value is Dictionary:
		for key in value:
			if not key is String or not plain(value[key]): return false
		return true
	if value is Array:
		for item in value:
			if not plain(item): return false
		return true
	return value == null or value is String or value is float or value is int or value is bool

func _initialize() -> void:
	var core := Manifest.new()
	var a := {"name": "日本語", "properties": {"section_id": "a", "next_section_id": "b"},
		"scenario": "Scenario/a.txt", "segments": {"g": {"segment_id": "stale", "autoplay": true}, "removed": {}, "": {"autoplay": true}}}
	var b := {"name": "End", "properties": {"section_id": "b"}, "scenario": "Scenario/End.txt"}
	var manifest := {"schema_version": 1, "book": {"book_id": "book", "first_section_id": "a"}, "sections": [b, a]}
	var details := {"x": {"properties": {"bg_softness": 0.1}}, "removed": {}, "": {"properties": {"autoplay": true}}}
	var files := {"Book.json": JSON.stringify(manifest), "Direction/Blocks.json": JSON.stringify(details),
		"Database/Windows.json": "{}", "Database/Characters.json": "null",
		a.scenario: "[Segment added]\n[Block y]\n[Segment g]\n[Block x]\n[O actor] [Type]Img [Img]missing\n",
		b.scenario: "[Segment h]\n[Block moved]\n"}
	var before := files.duplicate(true)
	var paths := core.paths(files["Book.json"], "Book.json")
	check(paths == Manifest.FILES + [b.scenario, a.scenario], "Read exactly the referenced files, including legacy paths")
	var model := core.parse(files, "bundle")
	check(core.error.is_empty() and not model.is_empty(), "Parse without UI, database or asset loading: " + core.error)
	if model.is_empty(): quit(1); return
	check(files == before and plain(model), "The complete hierarchy contains only values and leaves inputs intact")
	check(model.sections[0].name == "End" and model.book.first_section_id == "a" and model.sections[1].next_section_id == "b", "Section order is independent of playback order")
	var section: Dictionary = model.sections[1]
	var segment: Dictionary = section.segments[1]
	check(section.source == "bundle/Scenario/a.txt" and segment.line == 3 and segment.blocks[0].line == 4, "Keep paths and source locations")
	check(section.segments[0].properties.is_empty() and segment.id == "g" and segment.properties == {"autoplay": true}, "Match local settings by ID and ignore stale embedded ID")
	check(segment.blocks[0].detail == details.x and segment.blocks[0].items[0].label == "actor", "Attach Block detail to parsed TXT")
	check(model.used_ids.size() == 9 and not model.used_ids.has("removed"), "Ignore deleted settings and reserve explicit IDs across the entire Book")
	var built := core.build(model.book, model.sections)
	check(built.manifest.sections[1].scenario == "日本語.txt" and built.manifest.sections[1].segments.g.segment_id == "g", "Named paths and authoritative IDs on export")
	check(built.details.size() == 3 and built.details.x == details.x and not segment.properties.has("segment_id"), "Export only used details without mutating the parsed hierarchy")
	var changed := files.duplicate()
	changed[a.scenario] = "[Segment]\n[Block]\n"
	var pending := core.parse(changed)
	var added: Dictionary = pending.sections[1].segments[0]
	check(added.id == "" and added.properties.is_empty() and added.blocks[0].id == "" and added.blocks[0].detail.is_empty(), "ID-less additions never use empty-key settings")
	check(core.build(pending.book, pending.sections).is_empty() and not core.error.is_empty(), "Do not export unresolved IDs as empty keys")
	changed[a.scenario] = "[Segment g]\n[Block moved]\n"
	changed["Direction/Blocks.json"] = JSON.stringify({"moved": {"properties": {"bg_softness": 0.1}}})
	var copied: Dictionary = core.parse(changed).sections[1].segments[0].blocks[0]
	check(copied.id == "" and copied.copy_of == "moved" and copied.detail == {"properties": {"bg_softness": 0.1}}, "The first keeps its ID, and a copy starts with its details %s" % [copied])
	for path in ["../outside", "res://outside", "/outside", "C:\\outside", "Book.json", b.scenario]:
		a.scenario = path
		changed["Book.json"] = JSON.stringify(manifest)
		check(core.paths(changed["Book.json"], "Book.json").is_empty() and not core.error.is_empty(), "Reject invalid or repeated path " + path)
		check(core.parse(changed).is_empty() and not core.error.is_empty(), "Enforce the same rule for direct import")
	a.scenario = "Scenario/a.txt"
	a.segments.g = false
	changed = files.duplicate()
	changed["Book.json"] = JSON.stringify(manifest)
	check(core.parse(changed).is_empty() and core.error == "Malformed Segment metadata: g", "Reject a malformed Segment record cleanly")
	a.segments.g = {}
	a.properties.section_id = 42
	changed["Book.json"] = JSON.stringify(manifest)
	check(core.parse(changed).is_empty() and core.error == "Invalid property type: section_id", "Non-string ID")
	a.properties.section_id = "a"
	manifest.schema_version = "1"
	changed["Book.json"] = JSON.stringify(manifest)
	check(core.parse(changed).is_empty() and core.error == "Unsupported or malformed Book text schema.", "Version must be numeric")
	segment.blocks[0].id = "book"
	check(core.build(model.book, model.sections).is_empty() and core.error == "Duplicate ID: book", "Reject cross-level export collisions")
	check(core.parse(files) == core.parse(before) and core.error.is_empty(), "A later valid import uses fresh registries")
	print("Core Book manifest checks: %s (%d failures)" % ["PASS" if failures == 0 else "FAIL", failures])
	quit(0 if failures == 0 else 1)
