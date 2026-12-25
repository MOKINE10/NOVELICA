@tool
extends "res://tests/editor_block_review.gd"
# Saving with another selection must not change any file of the work.

func contents(scene: String, folder: String) -> Dictionary:
	var result := {scene: FileAccess.get_file_as_string(scene)}
	var files = load("res://Runtime/Godot/Text/BookText.gd").new().read_files(folder)
	for file in files: result[folder.path_join(file)] = files[file]
	return result

func same(before: Dictionary, after: Dictionary, message: String) -> void:
	for file in before:
		if before[file] == after.get(file): continue
		var a: PackedStringArray = before[file].split("\n")
		var b: PackedStringArray = str(after.get(file, "")).split("\n")
		var shown := []
		for i in mini(a.size(), b.size()):
			if a[i] != b[i] and shown.size() < 6: shown.append("%d: %s -> %s" % [i + 1, a[i].left(90), b[i].left(90)])
		check(false, "%s: %s\n%s" % [message, file, "\n".join(shown)])
	check(before.size() == after.size(), message + ": file count")

func _run() -> void:
	var guard = find_panel(EditorInterface.get_base_control().get_tree().root, "res://addons/novelica_block/PlaybackGuard.gd")
	for data in [["res://Examples/InteractionDemo.tscn", "res://Assets/Books/InteractionDemo"], ["res://Examples/BookDemo.tscn", "res://Assets/Books/BookDemo"], ["res://Examples/InputKitDemo.tscn", "res://Assets/Books/InputKitDemo"]]:
		var path: String = data[0]
		EditorInterface.open_scene_from_path(path)
		await settle(25)
		var book = EditorInterface.get_edited_scene_root()
		check(guard.reasons(book).is_empty(), path + " plays without a new save: " + str(guard.reasons(book)))
		check(EditorInterface.save_scene() == OK and book.text_sync_error.is_empty(), "Save " + path)
		await settle(10)
		var first := contents(path, data[1])
		check(not first[path].contains("Segment 1 /"), "The seek position is not saved")
		for section in book.get_sections():
			var segments: Array = section.get_segments()
			for index in [1, segments.size() - 1]:
				var segment = segments[index]
				var block = segment.get_blocks().back()
				section.preview_segment(index)
				segment.preview_block(segment.get_blocks().size() - 1)
				await settle(4)
				var picture = block.get_node("Objects")
				var bar: HSlider = book.get_ui_layer().seek_bar
				var shown := [bar.value, bar.max_value, bar.tooltip_text, bar.position, bar.size]
				check(EditorInterface.save_scene() == OK and book.text_sync_error.is_empty(), "Save the selection")
				check(is_instance_valid(picture) and picture == block.get_node("Objects") and block.is_visible_in_tree(), "Saving keeps the picture")
				check(segment.get_current_block() == block and section.get_current_segment() == segment, "Saving keeps the selection")
				check(shown == [bar.value, bar.max_value, bar.tooltip_text, bar.position, bar.size], "Saving keeps the seek bar")
				await settle(8)
				same(first, contents(path, data[1]), "Selection")
				check(guard.reasons(book).is_empty(), "A selection is not an unsaved change: " + str(guard.reasons(book)))
		# Reopening and saving gives the same files, and shows only the first Block.
		EditorInterface.reload_scene_from_path(path)
		await settle(25)
		book = EditorInterface.get_edited_scene_root()
		var visible_blocks := 0
		for section in book.get_sections():
			for segment in section.get_segments():
				for block in segment.get_blocks(): visible_blocks += int(block.is_visible_in_tree())
		check(visible_blocks == 1, "Loading shows one Block: " + str(visible_blocks))
		check(EditorInterface.save_scene() == OK, "Save after loading")
		await settle(10)
		same(first, contents(path, data[1]), "Reopen")
		# A real edit is still written.
		var edited = book.get_sections()[0].get_segments()[0]
		edited.get_blocks()[0].wait += 1.0
		EditorInterface.save_scene()
		await settle(10)
		check(first[path] != contents(path, data[1])[path], "Edits still reach the scene")
	var text := '[ext_resource path="a" id="sub_2"]\n[sub_resource type="X" id="sub_2"]\n[sub_resource type="X" id="sub_1"]\na = ExtResource("sub_2")\nb = SubResource("sub_2")\nc = SubResource("sub_1")'
	var Text = load("res://Runtime/Godot/Text/BookText.gd")
	var stable: String = Text.stable_ids(text)
	check(stable.ends_with('a = ExtResource("ext_1")\nb = SubResource("sub_2")\nc = SubResource("sub_3")') and Text.stable_ids(stable) == stable, "Stable IDs never collide")
	print("STABLE SAVE REVIEW PASS" if failures == 0 else "STABLE SAVE REVIEW FAIL")
	get_tree().quit(failures)
