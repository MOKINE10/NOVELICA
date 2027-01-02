extends SceneTree
# The pictures of the characters who come next are loaded before they are shown.
const Inside = preload("res://tests/helpers/Inside.gd")
const Prefetch = preload("res://Runtime/Godot/Character/Prefetch.gd")
var failures := 0

func check(ok: bool, message: String) -> void:
	if ok: return
	failures += 1
	push_error(message)

func _initialize() -> void: call_deferred("run")

func pictures(block: Node) -> Array:
	var result := []
	for entry in block.objects:
		if entry.kind != "character": continue
		for path in block.character_paths(entry).values():
			if not path.is_empty() and path not in result: result.append(path)
	return result

func rest(book: Node) -> void:
	for i in 600:
		await process_frame
		book._prefetch.update(book, Inside.block(book))
		if book._prefetch._loading.is_empty(): return
	check(false, "The pictures are never loaded")

func size_of(held: Dictionary) -> int:
	var size := 0
	for picture in held.values():
		if picture != null: size += picture.get_width() * picture.get_height() * 4
	return size

func run() -> void:
	var book = load("res://Books/SuKawaii.tscn").instantiate()
	book.autoplay = false
	root.add_child(book)
	book.set_process(false)
	check(book.play(), "Play")
	var prefetch = book._prefetch
	var segments: Array = book.get_current_section().path_segments()
	var picture := ""
	for index in [0, 5]:
		if index > 0: check(book.seek_segment(index), "Seek")
		await rest(book)
		var shown: Node = Inside.block(book)
		var wanted: Array = prefetch._wanted
		var following: Array = segments[index].get_blocks().slice(1)
		following.append_array(segments[index + 1].get_blocks())
		for block in following.slice(0, Prefetch.BLOCKS - 1):
			for path in pictures(block): check(path in wanted, "Wanted: " + path)
		check(not wanted.is_empty() and wanted.slice(0, pictures(shown).size()) == pictures(shown), "Nearest first")
		picture = wanted[0]
		check(prefetch._held.has(picture) and prefetch._held[picture] is Texture2D, "Held")
		check(prefetch._held.keys().all(func(path): return path in wanted), "Only what is near")
		# One picture may go beyond the limit, but not two.
		check(size_of(prefetch._held) < Prefetch.BUDGET + 4096 * 4096 * 4, "Within the limit")
		check(prefetch._held.size() == wanted.size() or size_of(prefetch._held) >= Prefetch.BUDGET, "As many as the limit allows")
	# A picture which is missing does not stop the others or come back every frame.
	prefetch._held.clear()
	prefetch._wanted = ["res://missing.png", picture]
	await rest(book)
	await rest(book)
	check(prefetch._held.size() == 2 and prefetch._held["res://missing.png"] == null, "A missing picture")
	book.stop()
	prefetch.update(book, null)
	check(prefetch._held.is_empty(), "Nothing is held once the story has stopped")
	book.play()
	prefetch.update(book, Inside.block(book))
	root.remove_child(book)
	check(prefetch._loading.is_empty() and prefetch._held.is_empty(), "Nothing is left in the loader")
	book.free()
	print("Prefetch ", "PASS" if failures == 0 else "FAIL")
	quit(0 if failures == 0 else 1)
