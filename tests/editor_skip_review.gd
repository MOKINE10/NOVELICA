@tool
extends "res://tests/editor_block_review.gd"
# Run only as a temporary plugin in an isolated project copy.
const CARD := "res://addons/novelica_block/ObjectComponent.gd"
const PLAYBACK := "res://addons/novelica_block/SegmentPlayback.gd"
const Entry = preload("res://Runtime/Godot/Block/BlockEntry.gd")

func picture(name: String) -> void:
	if DisplayServer.get_name() == "headless": return
	await settle(20)
	EditorInterface.get_base_control().get_viewport().get_texture().get_image().save_png(ProjectSettings.globalize_path("res://%s.png" % name))

func find_segment(node: Node) -> Node:
	if node.get_script() != null and node.get_script().resource_path == PLAYBACK and not node.section_mode and not node.book_mode: return node
	for child in node.get_children():
		var found := find_segment(child)
		if found != null: return found
	return null

func find_card(node: Node, entry: Resource) -> Node:
	if node.get_script() != null and node.get_script().resource_path == CARD and node.entry == entry: return node
	for child in node.get_children():
		var found := find_card(child, entry)
		if found != null: return found
	return null

func _run() -> void:
	await settle(40)
	EditorInterface.open_scene_from_path("res://Examples/BookDemo.tscn")
	await settle(20)
	var book = EditorInterface.get_edited_scene_root()
	var segment = book.get_node("Bell/Segment1")
	var block = segment.get_blocks()[0]
	var entry := Entry.new()
	entry.kind = "video"
	entry.display_name = "Movie"
	entry.layer = 40
	entry.video = load("res://Assets/Video/Motion.ogv")
	block.objects = [entry] as Array[Entry]
	await settle()
	EditorInterface.edit_node(block)
	await settle(12)
	var card := find_card(EditorInterface.get_inspector(), entry)
	card.expand()
	await settle()
	check(card.editors.has("skip") and not card.editors.has("skip_condition"), "Only Skip at first")
	card._property_changed("skip", "Condition", "", false)
	await settle()
	check(card.editors.has("skip_condition") and card.editors.skip_condition.label == "Condition", "The condition appears")
	card._property_changed("skip_condition", "seen", "", false)
	await settle()
	EditorInterface.get_inspector().ensure_control_visible(card.editors.skip_condition)
	await picture("skip_block")
	check(load("res://addons/novelica_block/VariableTable.gd").unlisted(book).has("seen"), "Offer the missing variable")
	check(EditorInterface.save_scene() == OK and book.text_sync_error.is_empty(), "Save " + book.text_sync_error)
	await settle(10)
	check(FileAccess.get_file_as_string("res://Assets/Books/BookDemo/Bell.txt").contains("[Skip]seen"), "Saved")
	card._property_changed("skip", "On", "", false)
	await settle()
	check(not card.editors.has("skip_condition"), "The condition is gone")
	check(EditorInterface.save_scene() == OK and book.text_sync_error.is_empty(), "Save again")
	await settle(10)
	EditorInterface.edit_node(segment)
	await settle(12)
	var panel = find_segment(EditorInterface.get_base_control())
	check(segment.play(), "Play in the editor " + segment.last_error)
	for i in 400:
		if segment.can_skip_video(): break
		await settle(1)
	await settle(2)
	check(panel.controller.click.visible and panel.controller.click.text == "Skip", "Skip button " + panel.controller.click.text)
	await picture("skip_segment")
	panel.controller.click.pressed.emit()
	await settle(3)
	check(segment.current_index == 1 or segment.completed, "Goes on %d" % segment.current_index)
	segment.stop()
	print("Skip editor ", "PASS" if failures == 0 else "FAIL")
	get_tree().quit(0 if failures == 0 else 1)
