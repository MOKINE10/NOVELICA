extends SceneTree

const Assets = preload("res://Core/Assets/AssetReference.gd")
const Catalog = preload("res://Core/Assets/CharacterCatalog.gd")
const Data = preload("res://Core/Text/CharacterData.gd")
const Manifest = preload("res://Core/Text/BookManifest.gd")
const Composer = preload("res://Core/Text/ScenarioComposer.gd")
var failures := 0

func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)

func record(path: String, properties: Dictionary) -> Dictionary:
	return {"$type": "DataResource", "script": path, "properties": properties}

# kind: the names of today, or those in older works.
func run_catalog(kind: int) -> void:
	var rows := [
		{"label_name": "Smile", "condition": "future_flag", "material": "future.png"},
		{"label_name": "Smile", "condition": " \n", "material": "chosen.png"},
		{"label_name": "Smile", "material": "other.png"},
		{"label_name": "Empty", "material": ""},
		{"label_name": "Empty", "material": "other.png"},
		{"label_name": "Later", "condition": "false", "material": "future.png"}]
	var encoded := []
	for row in rows: encoded.append(record(Data.ROW[kind], row))
	var profile := record(Data.PROFILE[kind], {"character_id": "actor", "character_name": "Actor",
		"obj_pos_y": 12.0, "obj_scale": 0.8, "expression_name": "Smile", "ex": encoded})
	var source := record(Data.DATABASE[kind], {"characters": [profile]})
	var before := source.duplicate(true)
	var files := {"Book.json": JSON.stringify({"schema_version": 1, "book": {"first_section_id": "a"},
			"sections": [{"name": "A", "properties": {"section_id": "a"}, "scenario": "Scenario/A.txt"}]}),
		"Database/Characters.json": JSON.stringify(source), "Database/Windows.json": "{}",
		"Direction/Blocks.json": "{}", "Scenario/A.txt": "[Segment s]\n[Block b]\n[O A] [Type]Ch [CID]actor\n[Bg]sky [BM]@detail\n"}
	var core := Manifest.new()
	var model := core.parse(files)
	check(core.error.is_empty() and model.has("catalog"), "Read catalog without loading assets or scripts: " + core.error)
	if model.is_empty(): return
	var actor: Dictionary = model.catalog.characters.actor
	check(actor.ex == ["[clear]", "Smile", "Empty", "Later"], "Ordered labels, including conditional rows")
	check(not JSON.stringify(model.catalog).contains(".png"), "Material filenames stay outside the selection model")
	check(actor.defaults.obj_pos_x == 0.0 and actor.defaults.obj_pos_y == 12.0 and actor.defaults.obj_scale == 0.8, "Defaults center X")
	check(Catalog.material_index(actor.rows.ex, "Empty") == 3 and Catalog.material_index(actor.rows.ex, "Later") == -1, "An eligible empty path hides the part and unresolved conditions never execute")
	check(Catalog.material_index(actor.rows.ex, "[clear]") == -1 and Catalog.material_index(actor.rows.ex, "missing") == -1, "Clear and unknown selections")
	var parsed: Dictionary = model.sections[0].segments[0].blocks[0]
	var context := {"characters": model.catalog.characters, "windows": {}, "defaults": {"offset": 0.0, "layer": 0,
		"flip_h": false, "flip_v": false, "obj_opacity": 100.0, "q_decay_enabled": true}}
	var detail := {"objects": {}, "background": {"bg_mask": {"asset_id": "transition.soft", "origin": "detail"}}}
	var composed := Composer.compose_block(parsed, detail, context)
	check(not composed.has("error"), "Merge catalog defaults into parsed entries")
	if composed.has("error"): return
	var layers := Catalog.layers(actor.rows, composed.objects[0])
	check(layers == {"base": -1, "ex": 1, "ac": -1}, "Resolve exact first eligible material for each part")
	check(composed.background.bg_mask.source == "detail" and composed.background.bg_mask.asset_id == "transition.soft", "Resolve original detail reference without loading")
	check(composed.background.bg_image.asset_id == "sky" and not composed.background.bg_image.has("resolved_path"), "Preserve the background ID")
	detail.background.clear()
	check(Composer.compose_block(parsed, detail, context) == {"error": "@detail requires an existing asset in Blocks.json.", "line": 4}, "Missing detail reports the original line")
	check(actor.rows.ex.size() == rows.size() and source == before, "Do not rewrite stored rows")
	source.properties.characters.append(profile)
	check(Data.parse(source).error == "Invalid or duplicate Character ID.", "Duplicate ID rejected")
	check(Data.parse({"$type": "Asset", "path": "res://DB.tres"}).external, "External databases require host conversion")
	check(Data.parse(record("unrecognized", {})).has("error"), "Reject unknown record types")
	check(Catalog.build([{"character_id": "A", "ex": [{"label_name": "X", "condition": false}]}]).has("error"), "Reject malformed row types")

func _initialize() -> void:
	run_catalog(0)
	run_catalog(1)
	var image := Assets.from_tag("Img", "a", 8)
	check(image == {"tag": "Img", "asset_id": "a", "line": 8, "kind": "texture", "source": "id"}, "ID leaves path and extension to the host")
	check(Assets.from_tag("Font", "font.serif", 8).kind == "font", "Font type")
	check(Assets.from_tag("Scene", "live.overlay", 8).asset_id == "live.overlay", "Opaque platform scene ID")
	check(Assets.from_tag("Bg", "", 1).source == "empty", "Clearing an asset does not request a file")
	check(Assets.from_tag("Bad", "a", 2).line == 2, "Unknown tag reports its line")
	var indexed := Catalog.build([{"character_id": "actor", "base": [null, {"label_name": "A"}]}], false)
	check(Catalog.material_index(indexed.characters.actor.rows.base, "A") == 1, "Preserve empty rows while editing")
	print("Core asset checks: %s (%d failures)" % ["PASS" if failures == 0 else "FAIL", failures])
	quit(0 if failures == 0 else 1)
