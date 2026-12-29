@tool
extends "res://tests/editor_block_review.gd"
# Run only as a temporary plugin in an isolated project copy.
const TOOLS := "res://addons/novelica_block/TextTools.gd"
const CARD := "res://addons/novelica_block/ObjectComponent.gd"
const PLAYBACK := "res://addons/novelica_block/SegmentPlayback.gd"
const Actions = preload("res://addons/novelica_block/SectionActions.gd")
const Settings = preload("res://Runtime/Godot/Settings/PlayerSettings.gd")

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

func main_text(block: Node) -> Resource:
	for item in block.objects:
		if item.kind == "main_text": return item
	return null

func card_of(tools: Node) -> Node:
	while tools.get_script() == null or tools.get_script().resource_path != CARD: tools = tools.get_parent()
	return tools

func _run() -> void:
	await settle(40)
	check(ProjectSettings.get_setting("novelica/settings/text_speed") == 25.0, "Listed in Project Settings")
	EditorInterface.open_scene_from_path("res://Examples/BookDemo.tscn")
	await settle(20)
	var book = EditorInterface.get_edited_scene_root()
	var segment = book.get_node("Bell/Segment1")
	var blocks: Array = segment.get_blocks()
	EditorInterface.edit_node(segment)
	await settle(12)
	segment.advance_mode = "Click"
	await settle()
	var copy = Actions.clone_segment(segment)
	check(copy.advance_mode == "Click", "Duplicate keeps Advance")
	copy.free()
	var inspector := EditorInterface.get_inspector()
	var block = blocks.back()
	var entry := main_text(block)
	check(block.waits_for_click() and (blocks.size() == 1 or not blocks[0].waits_for_click()), "Only the last Block waits")
	EditorInterface.edit_node(block)
	await settle(12)
	var tools = find_panel(inspector, TOOLS)
	var card = card_of(tools)
	card.expand()
	await settle()
	check(card.editors.has("typewriter") and card.editors.has("text_speed") and card.editors.has("append"), "Settings of the text")
	var field: TextEdit = tools._field()
	field.select(0, 0, 0, 2)
	tools.enclose("speed", "50%")
	await settle(2)
	check(entry.text.begins_with("[speed=50%]") and entry.text.contains("[/speed]"), "Speed tag " + entry.text)
	var popup := PopupMenu.new()
	tools._fill_typing(popup)
	check(popup.item_count == 5, "Typing menu")
	popup.free()
	check(not card._overflow.visible, "No warning")
	card._property_changed("append", "New Line", "", false)
	entry.text = "\n".join(range(20).map(func(i): return "行%d" % i))
	await settle()
	check(card._overflow.visible, "Warn about a text which does not fit")
	entry.text = "[speed=50%]これは一文字ずつ[/speed]出る文章です。"
	card._property_changed("append", "Off", "", false)
	await settle()
	check(not card._overflow.visible, "Warning gone")
	var timeline = find_panel(EditorInterface.get_base_control())
	await settle()
	var canvas: Node = timeline.find_children("*", "", true, false).filter(func(node): return node.get_script() != null and node.get_script().resource_path.ends_with("TimelineCanvas.gd"))[0]
	canvas.refresh()
	var index: int = block.objects.find(entry)
	check(absf(canvas.entry_span(index) - (8 * 0.08 + 7 * 0.04 + block._typing_start(entry))) < 0.001, "The bar is the time to type %f" % canvas.entry_span(index))
	await picture("click_block")
	EditorInterface.edit_node(segment)
	await settle(12)
	var panel = find_segment(EditorInterface.get_base_control())
	check(panel != null and panel.segment == segment, "Segment panel")
	check(segment.audio_timeline().blocks.any(func(bar): return bar.get("click", false)), "Mark in the audio timeline")
	check(EditorInterface.save_scene() == OK and book.text_sync_error.is_empty(), "Save " + book.text_sync_error)
	await settle(10)
	check(FileAccess.get_file_as_string("res://Assets/Books/BookDemo/Book.json").contains('"advance_mode": "Click"'), "Saved")
	check(segment.play(), "Play in the editor " + segment.last_error)
	await settle(3)
	check(segment.playing and segment.reads_by_click() and panel.controller.click.visible, "Click button")
	panel.controller.click.pressed.emit()
	await settle(2)
	check(segment.current_index == blocks.size() - 1 and segment.waiting_for_click() and panel.controller.status.text == "Waiting for Click", "To the end of the Segment " + panel.controller.status.text)
	await picture("click_segment")
	panel.controller.click.pressed.emit()
	await settle(3)
	check(segment.completed, "Goes on %d" % segment.current_index)
	segment.stop()
	print("Click editor ", "PASS" if failures == 0 else "FAIL")
	get_tree().quit(0 if failures == 0 else 1)
