extends "res://tests/test_variables.gd"
# Pictures are drawn on a real display only.
const Translations = preload("res://Runtime/Godot/Text/Translations.gd")
const COUNT := 81

func long_book() -> Book:
	var book := fixture()
	var section: Section = book.get_sections()[0]
	while section.get_child_count() < COUNT:
		var segment := Segment.new()
		var block := Block.new()
		block.wait = 0.5
		var objects: Array[Entry] = [entry("main_text", "%d番目、{Result}点" % (section.get_child_count() + 1), 1)]
		block.objects = objects
		segment.add_child(block)
		section.add_child(segment)
	section.get_child(1).chapter = "速さのはなし"
	section.get_child(1).get_child(0).bg_image = load("res://Resources/Assets/Bg/genkan.png")
	section.get_child(1).get_child(0).objects = section.get_child(4).get_child(0).objects
	section.get_child(10).seek_preview = "Image"
	section.get_child(10).seek_image = load("res://Resources/Assets/BasicImages/aka.png")
	section.get_child(COUNT - 1).chapter = "エンディング"
	section.get_child(COUNT - 1).seek_label = "Song"
	section.get_child(COUNT - 1).seek_preview = "None"
	return book

func check_storage() -> void:
	var book := long_book()
	var text := Text.new()
	var files: Dictionary = text.export_files(book)
	check(text.error.is_empty(), "Capture %s" % text.error)
	var records: Dictionary = JSON.parse_string(files["Book.json"]).sections[0].segments
	var ids: Array = book.get_sections()[0].get_segments().map(func(segment): return segment.segment_id)
	check(records[ids[1]].chapter == "速さのはなし" and not records[ids[1]].has("seek_label") and not records[ids[1]].has("seek_preview"), "Store only what is used")
	for key in ["chapter", "seek_label", "seek_preview", "seek_image"]: check(not records[ids[0]].has(key), "Other Segments stay as before: " + key)
	check(records[ids[10]].seek_preview == "Image" and records[ids[10]].has("seek_image"), "Store the picture")
	var items := Translations.items(book).filter(func(item): return item.key.begins_with("seek:")).map(func(item): return item.source)
	check(items == ["速さのはなし", "エンディング", "Song"], "Chapters and labels can be translated %s" % [items])
	check(Translations.items(book).any(func(item): return item.key == "asset:res://Resources/Assets/BasicImages/aka.png"), "The picture can be translated")
	book.free()

func labels(preview: Node) -> Array:
	return [preview._text.text, preview._chapter.text]

func frames(count: int) -> void:
	for i in count: await process_frame

func check_preview() -> void:
	var book := long_book()
	root.add_child(book)
	await frames(3)
	check(book.play(), "Play")
	await frames(3)
	var layer = book.get_ui_layer()
	var bar: HSlider = layer.seek_bar
	check(bar.tooltip_text.is_empty() and layer._preview == null, "Nothing is shown, not even the total")
	var before: int = layer.ui_root.get_child_count()
	bar.drag_started.emit()
	bar.value = 5
	await frames(2)
	var preview = layer._preview
	check(preview.visible and labels(preview) == ["6", "速さのはなし"], "Number and chapter follow at once %s" % [labels(preview)])
	check(layer.ui_root.get_child_count() == before and not layer.capture_state().keys().any(func(id): return "Preview" in id), "Neither saved nor a UI Control target")
	check(book.get_sections()[0].current_index == 0, "Dragging does not move")
	bar.value = 81
	await frames(2)
	check(labels(preview) == ["Song", "エンディング"] and not preview._picture.visible, "A label without a picture")
	bar.value = 10
	await frames(2)
	check(preview._picture.texture == load("res://Resources/Assets/BasicImages/aka.png"), "The chosen picture")
	var language := {}
	for source in ["速さのはなし", "Song"]: language["seek:" + source] = {"text": "Speed" if source != "Song" else "Lied", "source": source}
	book.translations = {"en": language}
	book.settings.language = "en"
	await frames(2)
	check(labels(preview) == ["11", "Speed"], "Translated chapter %s" % [labels(preview)])
	book.settings.language = ""
	if DisplayServer.get_name() != "headless":
		# Every Segment in turn, as fast as the pointer can go.
		var worst := 0
		var last := Time.get_ticks_usec()
		for tick in COUNT * 2:
			bar.value = tick % COUNT
			await process_frame
			var now := Time.get_ticks_usec()
			if tick > 0: worst = maxi(worst, now - last)
			last = now
		print("fast drag over %d Segments: worst frame %.1f ms" % [COUNT, worst / 1000.0])
		bar.value = 1
		var wait := Time.get_ticks_msec()
		while preview._picture.texture == null and Time.get_ticks_msec() - wait < 3000: await process_frame
		print("picture after %d ms" % (Time.get_ticks_msec() - wait))
		var image: Image = preview._picture.texture.get_image()
		check(image.get_size() == Vector2i(320, 180), "Size %s" % image.get_size())
		var source: Image = load("res://Resources/Assets/Bg/genkan.png").get_image()
		source.decompress()
		check(image.get_pixel(20, 20).is_equal_approx(source.get_pixel(20, 20)) or image.get_pixel(20, 20).get_luminance() > 0.05, "The background is drawn")
		await frames(40)
		check(preview.pictures._pictures.size() >= 3 and preview.pictures._block == null and preview.pictures._view.render_target_update_mode == SubViewport.UPDATE_DISABLED, "Neighbours are ready and nothing keeps drawing")
		root.get_texture().get_image().save_png("res://seek.png")
	bar.value = 5
	bar.drag_ended.emit(true)
	await frames(3)
	check(not preview.visible and book.get_sections()[0].current_index == 5, "Move when released")
	var motion := InputEventMouseMotion.new()
	motion.position = Vector2(bar.size.x * 0.5, 5)
	layer._point(motion)
	await frames(2)
	check(preview.visible and labels(preview)[0] == "42", "Pointing shows the destination %s" % [labels(preview)])
	bar.mouse_exited.emit()
	await frames(2)
	check(not preview.visible, "Leaving hides it")
	for x in [3, 100, 377, 720, 1111, 1400, 1438]:
		motion.position.x = x
		layer._point(motion)
		await frames(2)
		var promised: String = labels(preview)[0]
		var click := InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_LEFT
		click.pressed = true
		click.position = bar.get_global_transform_with_canvas() * Vector2(x, bar.size.y * 0.5)
		click.global_position = click.position
		root.push_input(click, true)
		var pressed := clampi(roundi(bar.value), 0, COUNT - 1)
		check(promised == ("Song" if pressed == COUNT - 1 else str(pressed + 1)), "Pointing at %d promises %s, pressing chooses %d" % [x, promised, pressed + 1])
		click = click.duplicate()
		click.pressed = false
		root.push_input(click, true)
		await frames(3)
		check(book.get_sections()[0].current_index == pressed, "A click moves there")
	bar.mouse_exited.emit()
	await frames(2)
	motion.device = InputEvent.DEVICE_ID_EMULATION
	layer._point(motion)
	await frames(2)
	check(not preview.visible, "A lifted finger does not point")
	layer.seek_preview = false
	bar.drag_started.emit()
	await frames(2)
	check(not preview.visible, "Switched off")
	bar.drag_ended.emit(false)
	await frames(2)
	book.free()
	await frames(2)

func run() -> void:
	check_storage()
	await check_preview()
	print("Seek preview: %s" % ("PASS" if failures == 0 else "FAIL"))
	quit(mini(failures, 1))
