extends SceneTree

const Database = preload("res://Runtime/Godot/Character/CharacterDatabase.gd")
const Profile = preload("res://Runtime/Godot/Character/CharacterProfile.gd")
const MaterialRow = preload("res://Runtime/Godot/Character/CharacterMaterial.gd")
const CharacterData = preload("res://Core/Text/CharacterData.gd")
const Values = preload("res://Runtime/Godot/Text/Values.gd")
const BlockScene = preload("res://Examples/BlockDemo.tscn")
var failures := 0

func check(value: bool, message: String) -> void:
	if not value:
		failures += 1
		push_error(message)

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var profile := Profile.new()
	profile.character_id = "test"
	profile.character_name = "Test Character"
	profile.obj_scale = 1.25
	profile.obj_rotation = 15
	profile.obj_pos_y = 45
	var conditional := MaterialRow.new()
	conditional.label_name = "Smile"
	conditional.material = "res://Resources/Assets/Fg/chika/ex/chika_defo.png"
	conditional.condition = "future_flag"
	var fallback := MaterialRow.new()
	fallback.label_name = "Smile"
	fallback.material = "res://Resources/Assets/Fg/su/ex/su_moo1.png"
	var later := fallback.duplicate()
	later.material = "res://Resources/Assets/Fg/chika/ex/chika_defo.png"
	profile.ex = [conditional, fallback, later]
	check(profile.labels("ex") == PackedStringArray(["[clear]", "Smile"]), "Duplicate labels must appear once")
	check(profile.resolve_material("ex", "Smile") == fallback.material, "Unresolved conditions must skip to the first blank condition")
	conditional.condition = "   \n"
	check(profile.resolve_material("ex", "Smile") == conditional.material, "Whitespace condition must be true and first match wins")
	conditional.condition = "future_flag"
	check(profile.resolve_material("ex", "Smile", {"future_flag": true}) == conditional.material, "A true condition wins")
	check(profile.resolve_material("ex", "Smile", {"future_flag": 1}) == fallback.material, "Only a bool is true, as for Routes")
	conditional.condition = "score >= 3 and"
	check(profile.resolve_material("ex", "Smile", {"score": 9}) == fallback.material and not profile.Catalog.condition_error(conditional.condition).is_empty() and profile.Catalog.condition_error(" ").is_empty(), "A broken condition is skipped and reported")
	conditional.condition = "future_flag"
	fallback.condition = "also_undefined"
	later.condition = "undefined_too"
	check(profile.resolve_material("ex", "Smile").is_empty(), "No eligible row must hide the part")
	check(profile.resolve_material("ex", "[clear]").is_empty(), "Clear must hide the part")
	check(profile.resolve_material("ex", "Unknown").is_empty(), "Unknown label must not fall back to a filename")
	var defaults := profile.default_properties()
	check(defaults.obj_pos_x == 0 and defaults.obj_pos_y == 45 and defaults.obj_scale == 1.25 and defaults.obj_rotation == 15, "Default transform must retain centered X")
	var db := Database.new()
	db.characters = [profile]
	check(db.material_paths() == [conditional.material, fallback.material], "Check all unique files including inactive rows")
	later.condition = ""
	fallback.condition = ""
	fallback.material = ""
	check(profile.resolve_material("ex", "Smile").is_empty(), "Explicit empty material suppresses later matches")
	fallback.material = "res://Resources/Assets/Fg/su/ex/su_moo1.png"
	fallback.condition = "also_undefined"
	later.condition = "undefined_too"
	var signals := [0]
	db.changed.connect(func(): signals[0] += 1)
	conditional.condition = "saved_flag"
	check(signals[0] == 1, "Nested row edits must notify database listeners")
	var path := "res://tests/character_roundtrip.tres"
	check(ResourceSaver.save(db, path) == OK, "Database save must succeed")
	var restored = ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_IGNORE)
	check(restored.characters[0].ex.size() == 3 and restored.characters[0].ex[0].condition == "saved_flag", "Order, duplicate labels and unparsed conditions must survive reload")
	check(restored.characters[0].ex[1].material == fallback.material, "Exact material path must survive reload")
	DirAccess.remove_absolute(path)
	var project := Database.project_database()
	check(project != null and project.characters.size() == 9, "Existing nine character folders must be registered")
	var encoded: Variant = JSON.parse_string(JSON.stringify(Values.new().encode(project)))
	var catalog := CharacterData.parse(encoded)
	check(catalog == project.core_catalog(true), "Characters.json and editor resources produce identical catalogs")
	var su: Resource = project.find_character("su")
	check(su != null and su.base_name == "su", "Imported default base must use its filename label")
	var original_name: String = su.base[0].label_name
	su.base[0].label_name = "Custom Label"
	var scanned: Array = su.scanned_rows("base")
	check(scanned.size() == su.base.size() and scanned[0].label_name == "Custom Label", "Rescan must preserve custom labels and avoid duplicates")
	su.base[0].label_name = original_name
	var block = BlockScene.instantiate()
	root.add_child(block)
	await process_frame
	var entry: Resource = block.objects[1]
	entry.character_id = "su"
	entry.base_name = "su"
	entry.expression_name = "su_moo1"
	entry.obj_pos_x = 123
	block.rebuild_preview()
	var fg = block.get_object(1).get_node("VP/DrawRoot").get_child(0)
	check(fg.texture.resource_path == "res://Resources/Assets/Fg/su/base/su.png", "Block must render the exact database material")
	check(entry.obj_pos_x == 123, "Loading and rebuilding must not overwrite per-Block transforms with defaults")
	var row := MaterialRow.new()
	row.label_name = "Alternate"
	row.material = "res://Resources/Assets/Fg/chika/base/chika.png"
	var previous_rows: Array = su.base.duplicate()
	var rows: Array = su.base.duplicate()
	rows.append(row)
	su.base = rows
	entry.base_name = "Alternate"
	block.play()
	block.set_process(false)
	fg = block.get_object(1).get_node("VP/DrawRoot").get_child(0)
	check(fg.texture.resource_path == row.material, "Arbitrary label must resolve to its assigned exact material, not a constructed filename")
	su.base = previous_rows
	block.queue_free()
	await process_frame
	print("Character database checks: ", "PASS" if failures == 0 else "FAIL (%d)" % failures)
	quit(0 if failures == 0 else 1)
