@tool
extends "res://tests/editor_block_review.gd"
# Run only as a temporary plugin in an isolated project copy.
# Godot asks to edit the same object again when nodes come, go, show or hide.
# Answering with another preview never ended while the last session was restored.
var changes := 0

func _count() -> void: changes += 1

func again(plugin: EditorPlugin, object: Node) -> int:
	plugin._edit(object)
	await settle(3)
	changes = 0
	plugin._edit(object)
	var now := changes
	await settle(3)
	return now

func _run() -> void:
	await settle(40)
	EditorInterface.open_scene_from_path("res://Examples/FunctionalDemo.tscn")
	await settle(20)
	var book = EditorInterface.get_edited_scene_root()
	var plugin: EditorPlugin = find_panel(get_tree().root, "res://addons/novelica_block/plugin.gd")
	check(plugin != null, "The plugin")
	for node in book.find_children("*", "CanvasItem", true, false): node.visibility_changed.connect(_count)
	for node in [book] + book.find_children("*", "", true, false):
		node.child_entered_tree.connect(_count.unbind(1))
		node.child_exiting_tree.connect(_count.unbind(1))
	var section = book.get_sections()[0]
	var segments: Array = section.get_segments()
	var functional = book.get_functional()
	for object in [section, segments[0], segments[2], functional, functional.get_segments()[0], section]:
		check(await again(plugin, object) == 0, "%s stays as it is: %d" % [object.name, changes])
	# Coming back from elsewhere still starts from the beginning.
	plugin._edit(segments[2])
	check(section.get_current_segment() == segments[2] and segments[2].visible, "Shows the Segment")
	plugin._edit(section)
	check(section.get_current_segment() == segments[0] and segments[0].visible and not segments[2].visible, "Shows the start of the Section")
	section.preview_segment(1)
	plugin._edit(section)
	check(section.get_current_segment() == segments[0], "What has moved on goes back to the start")
	print("Reselect checks: %s (%d failures)" % ["PASS" if failures == 0 else "FAIL", failures])
	get_tree().quit(failures)
