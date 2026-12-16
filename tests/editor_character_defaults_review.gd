@tool
extends "res://tests/editor_block_review.gd"
# Run only in an isolated project copy: the test saves the shared database.

const DefaultsButton = preload("res://addons/novelica_block/CharacterDefaultsButton.gd")

func _run() -> void:
	await settle(40)
	EditorInterface.open_scene_from_path("res://Examples/BlockDemo.tscn")
	await settle(20)
	var block = EditorInterface.get_edited_scene_root()
	EditorInterface.edit_node(block)
	await settle(10)
	var list = find_panel(EditorInterface.get_inspector(), "res://addons/novelica_block/InspectorObjects.gd")
	var sheet = find_panel(EditorInterface.get_base_control(), "res://addons/novelica_block/CharacterSettings.gd")
	var entry: Resource = block.objects[1]
	var profile: Resource = sheet.database.find_character(entry.character_id)
	check(profile != null, "Fixture character must be registered")
	var before := {}
	for property in DefaultsButton.DEFAULT_FIELDS:
		before[property] = profile.get(property)
	entry.obj_scale = 0.42
	entry.obj_rotation = 17.0
	entry.obj_pos_y = 84.0
	entry.obj_pos_x = 123.0
	entry.base_name = "[clear]"
	entry.expression_name = "[clear]"
	entry.accessory_name = "[clear]"
	entry.flip_h = true
	var expected := {}
	for property in DefaultsButton.DEFAULT_FIELDS:
		expected[property] = entry.get(property)
	await settle()
	var action = find_panel(list.cards[1], "res://addons/novelica_block/CharacterDefaultsButton.gd")
	check(action != null and not action.button.disabled, "Character component must offer the defaults button")
	list.cards[1].expand()
	action.button.pressed.emit()
	await settle()
	check(action.dialog.visible and action.dialog.dialog_text.contains(profile.character_name) and action.dialog.dialog_text.contains("0.42"), "Confirmation must show the target and captured settings")
	for property in before:
		check(profile.get(property) == before[property], "Opening confirmation must not change defaults")
	if DisplayServer.get_name() != "headless":
		action.dialog.get_texture().get_image().save_png("/tmp/novelica-character-defaults-confirmation.png")
	action.dialog.get_cancel_button().pressed.emit()
	await settle()
	check(not action.dialog.visible and action._pending_values.is_empty(), "Cancel must close the modal and discard pending changes")
	for property in before:
		check(profile.get(property) == before[property], "Cancel must preserve defaults")
	action.button.pressed.emit()
	action.dialog.get_ok_button().pressed.emit()
	await settle()
	check(not action.dialog.visible, "Confirm must close the modal")
	for property in expected:
		check(profile.get(property) == expected[property], "Confirm must register current " + property)
	check(entry.obj_pos_x == 123.0 and entry.flip_h and profile.default_properties().obj_pos_x == 0.0, "Registering defaults must preserve the Block and keep default X centered")
	check(sheet.dirty, "Registering must mark Character Settings unsaved")
	sheet._undo()
	await settle()
	for property in before:
		check(profile.get(property) == before[property], "A single Undo must restore all defaults")
	sheet._redo()
	await settle()
	for property in expected:
		check(profile.get(property) == expected[property], "Redo must restore all registered defaults")
	sheet.save_database()
	var loaded = ResourceLoader.load(sheet.Database.DEFAULT_PATH, "", ResourceLoader.CACHE_MODE_IGNORE)
	var saved: Resource = loaded.find_character(entry.character_id)
	for property in expected:
		check(saved.get(property) == expected[property], "Defaults must persist after Save: " + property)
	# Changing the target while confirmation is pending must invalidate the operation.
	action.button.pressed.emit()
	var id: String = entry.character_id
	entry.character_id = "unregistered"
	await settle()
	check(action.button.disabled and not action.dialog.visible and action._pending_values.is_empty(), "Missing or changed target must dismiss the pending registration")
	entry.character_id = id
	await settle()
	EditorInterface.inspect_object(entry)
	await settle()
	var native = find_panel(EditorInterface.get_inspector(), "res://addons/novelica_block/CharacterDefaultsButton.gd")
	check(native != null and not native.button.disabled, "Direct Resource Inspector must also offer registration")
	print("Character defaults editor checks: ", "PASS" if failures == 0 else "FAIL (%d)" % failures)
	get_tree().quit(0 if failures == 0 else 1)
