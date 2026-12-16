@tool
extends "res://tests/editor_block_review.gd"
# Use only in an isolated project copy; this exercises saving the settings sheet.

func _run() -> void:
	await settle(40)
	EditorInterface.open_scene_from_path("res://Examples/BlockDemo.tscn")
	await settle(20)
	var block = EditorInterface.get_edited_scene_root()
	EditorInterface.edit_node(block)
	await settle(10)
	var panel = find_panel(EditorInterface.get_base_control())
	var sheet = find_panel(EditorInterface.get_base_control(), "res://addons/novelica_block/CharacterSettings.gd")
	check(sheet != null and sheet.database != null, "Character Settings panel must load the shared database")
	if sheet == null or sheet.database == null:
		get_tree().quit(1)
		return
	var database: Resource = sheet.database
	var original_count: int = database.characters.size()
	sheet._add_character()
	await settle()
	var added: Resource = sheet.profile
	check(database.characters.size() == original_count + 1 and not added.character_id.is_empty(), "Manual character creation must assign a stable key")
	sheet._remove_character()
	await settle()
	check(database.characters.size() == original_count, "Remove Character must only remove its record")
	sheet._undo()
	await settle()
	check(database.characters.has(added), "Undo must restore the same manually added character")
	sheet._undo()
	await settle()
	check(database.characters.size() == original_count, "Undo must also undo manual character creation")
	var chika: Resource = database.find_character("chika")
	for i in sheet._characters.item_count:
		if sheet._characters.get_item_metadata(i) == chika:
			sheet._characters.select(i)
			sheet._characters.item_selected.emit(i)
	sheet._name.text = "Chika Test"
	sheet._name.text_submitted.emit(sheet._name.text)
	sheet._defaults.obj_scale.value = 1.25
	sheet._defaults.obj_pos_y.value = 65
	sheet._defaults.obj_rotation.value = 12
	await settle()
	check(chika.character_name == "Chika Test" and chika.obj_scale == 1.25, "Sheet name and defaults must update the database")
	sheet._add_row("base")
	await settle()
	var row: Resource = sheet._selected_rows.base
	sheet._edit(row, "label_name", "Alternate", "Test Label")
	sheet._pending_row = row
	sheet._pending_profile = chika
	sheet._select_material("res://Resources/Assets/Fg/su/base/su.png")
	await settle()
	check(row.material.ends_with("su/base/su.png"), "Material picker must accept an exact Fg path")
	sheet._duplicate_row("base")
	await settle()
	var conditional: Resource = sheet._selected_rows.base
	sheet._edit(conditional, "material", "res://Resources/Assets/Fg/chika/base/chika.png", "Test Material")
	sheet._edit(conditional, "condition", "future_flag", "Test Condition")
	sheet._move_row("base", -1)
	await settle()
	check(chika.base.find(conditional) < chika.base.find(row), "Move Up must change row priority")
	check(chika.resolve_material("base", "Alternate") == row.material, "Unresolved condition must use the unconditional fallback")
	sheet._edit(conditional, "condition", "", "Test Condition")
	await settle()
	check(chika.resolve_material("base", "Alternate") == conditional.material, "Clearing condition must activate the first row")
	sheet._undo()
	await settle()
	check(conditional.condition == "future_flag", "Sheet Undo must restore a condition")
	sheet._redo()
	await settle()
	check(conditional.condition == "", "Sheet Redo must restore the blank condition")
	sheet._set_default("base_name", "Alternate")
	sheet._scan()
	await settle()
	check(chika.base.has(row) and chika.base.has(conditional) and chika.base_name == "Alternate", "Rescan must preserve custom rows, duplicates and defaults")
	var list = find_panel(EditorInterface.get_inspector(), "res://addons/novelica_block/InspectorObjects.gd")
	var entry: Resource = block.objects[1]
	var before := {}
	for key in chika.default_properties():
		before[key] = entry.get(key)
	var picker = list.cards[1].editors.character_id
	choose_character_value(picker, "chika")
	await settle()
	check(entry.character_id == "chika" and entry.obj_scale == 1.25 and entry.obj_pos_y == 65 and entry.obj_pos_x == 0 and entry.obj_rotation == 12, "Character selection must apply all defaults together")
	check(entry.base_name == "Alternate", "Character selection must apply default label combination")
	var base = list.cards[1].editors.base_name
	check(base.options_for(entry, "base_name").count("Alternate") == 1, "Block dropdown must deduplicate labels")
	var fg = block.get_object(1).get_node("VP/DrawRoot").get_child(0)
	check(fg.texture.resource_path == conditional.material, "Block preview must use the selected label's resolved image")
	var undo: UndoRedo = panel.history.get_history_undo_redo(panel.history.get_object_history_id(block))
	undo.undo()
	await settle()
	for key in before:
		check(entry.get(key) == before[key], "One Undo must restore character and transform: " + key)
	undo.redo()
	await settle()
	check(entry.base_name == "Alternate" and entry.obj_scale == 1.25, "Redo must restore character defaults")
	# Native Resource Inspector also receives the batch property edit signal.
	EditorInterface.inspect_object(entry)
	await settle()
	var native := find_property_editor(EditorInterface.get_inspector(), "character_id")
	var su: Resource = database.find_character("su")
	var expected := {"character_id": "su", "base_name": su.base_name, "expression_name": su.expression_name,
		"accessory_name": su.accessory_name, "obj_scale": su.obj_scale, "obj_rotation": su.obj_rotation,
		"obj_pos_y": su.obj_pos_y, "obj_pos_x": 0.0}
	choose_character_value(native, "su")
	await settle()
	for key in expected:
		check(entry.get(key) == expected[key], "Native Inspector must apply the registered default for " + key)
	sheet.save_database()
	check(not sheet.dirty, "Save must clear unsaved state")
	var reloaded = ResourceLoader.load(sheet.Database.DEFAULT_PATH, "", ResourceLoader.CACHE_MODE_IGNORE)
	var saved: Resource = reloaded.find_character("chika")
	check(saved.character_name == "Chika Test" and saved.base_name == "Alternate" and saved.base.size() == chika.base.size(), "Sheet edits must persist to the shared resource")
	# Bring the real sheet to the front for visual inspection.
	make_bottom_panel_item_visible(sheet)
	await settle(10)
	if DisplayServer.get_name() != "headless":
		EditorInterface.get_base_control().get_viewport().get_texture().get_image().save_png("/tmp/novelica-character-settings.png")
	print("Character editor checks: ", "PASS" if failures == 0 else "FAIL (%d)" % failures)
	get_tree().quit(0 if failures == 0 else 1)
