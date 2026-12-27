@tool
extends "res://tests/editor_block_review.gd"
# Saving writes the Book as it is in Godot, and nothing asks before playing.
const Paths = preload("res://Runtime/Godot/Text/Paths.gd")
const Text = preload("res://Runtime/Godot/Text/BookText.gd")
const SCENE := "res://Examples/BookDemo.tscn"

func read(path: String) -> String: return FileAccess.get_file_as_string(path)
func write(path: String, text: String) -> void:
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(text)
	file.close()

func ids(node: Node, found := []) -> Array:
	for key in ["section_id", "segment_id", "block_id"]:
		if key in node: found.append(node.get(key))
	if not "block_id" in node:
		for child in node.get_children(): ids(child, found)
	return found

func _run() -> void:
	await settle(40)
	EditorInterface.open_scene_from_path(SCENE)
	await settle(25)
	var book = EditorInterface.get_edited_scene_root()
	var folder := Paths.directory_for(book)
	var bell := folder.path_join("Bell.txt")
	var block = book.get_node("Bell/Segment1/Block1")
	# A changed Book plays at once, in every scope.
	block.objects[0].text = "保存していない台詞"
	for scope in [block, block.get_parent(), book.get_node("Bell"), book]:
		book.stop()
		scope.play()
		scope.set_process(false)
		check(scope.playing, "Plays without saving: " + str(scope.name))
	book.stop()
	check(not read(bell).contains("保存していない台詞"), "Playing writes nothing")
	# TXT changed outside, as by a sync between two computers, does not stop anything.
	var outside := read(bell).replace("チャイム", "外で直した台詞")
	write(bell, outside)
	book.play()
	check(book.playing, "Changed TXT does not stop playback")
	book.stop()
	check(EditorInterface.save_scene() == OK and book.text_sync_error.is_empty(), "Save: " + book.text_sync_error)
	await settle(10)
	check(read(bell).contains("保存していない台詞") and not read(bell).contains("外で直した台詞"), "The Book in Godot wins")
	var kept := Text.previous_folder(folder)
	check(read(kept.path_join("Bell.txt")) == outside and FileAccess.file_exists(kept.path_join("UI.json")) and FileAccess.file_exists(kept.get_base_dir().path_join(".gdignore")), "What was replaced is kept in " + kept)
	EditorInterface.save_scene()
	await settle(10)
	check(read(kept.path_join("Bell.txt")) == outside, "Saving the same again keeps it")
	# The scene of the project does not carry a record of the files.
	check(not read(SCENE).contains("text_sync_hashes"), "No hashes in the scene")
	# Copied nodes get their own IDs, and the first keeps its own.
	var section = book.get_node("Bell")
	var original = section.get_segments()[0]
	var first: Array = ids(original)
	var copy: Node = original.duplicate()
	copy.segment_id = original.segment_id
	for i in original.get_blocks().size(): copy.get_blocks()[i].block_id = original.get_blocks()[i].block_id
	section.add_child(copy)
	section.move_child(copy, original.get_index() + 1)
	Text.own(section, book)
	await settle(5)
	check(book.play(), "Play with copied IDs: " + book.last_error)
	book.stop()
	var all := ids(book)
	check(ids(original) == first and all.all(func(id): return all.count(id) == 1), "Every ID is there once")
	copy.segment_id = original.segment_id
	check(EditorInterface.save_scene() == OK and book.text_sync_error.is_empty() and copy.segment_id != original.segment_id, "Save separates them too: " + book.text_sync_error)
	await settle(10)
	# Another Book is told by its ID.
	var other := folder.get_base_dir().path_join("InputKitDemo")
	var before := read(other.path_join("Book.json"))
	var text := Text.new()
	check(not text.save_book(book, other) and text.error.contains("Another Book") and read(other.path_join("Book.json")) == before, "Another Book stays: " + text.error)
	# Run Current Scene, after a save while another tab was in front.
	block.objects[0].text = "別のタブ"
	EditorInterface.mark_scene_as_unsaved()
	EditorInterface.open_scene_from_path("res://Examples/InputKitDemo.tscn")
	await settle(20)
	EditorInterface.save_all_scenes()
	await settle(20)
	EditorInterface.open_scene_from_path(SCENE)
	await settle(20)
	write(bell, outside)
	EditorInterface.play_current_scene()
	await settle(30)
	check(EditorInterface.is_playing_scene(), "Run starts")
	EditorInterface.stop_playing_scene()
	await settle(10)
	print("SAVE REVIEW %s" % ["PASS" if failures == 0 else "FAIL"])
	get_tree().quit(0 if failures == 0 else 1)
