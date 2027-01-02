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
	section.get_child(1).get_child(0).bg_image = load("res://Assets/Bg/genkan.png")
	section.get_child(1).get_child(0).objects = section.get_child(4).get_child(0).objects
	section.get_child(10).seek_preview = "Image"
	section.get_child(10).seek_image = load("res://Assets/Img/aka.png")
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
	check(Translations.items(book).any(func(item): return item.key == "asset:Img/aka.png"), "The picture can be translated")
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
	check(labels(preview) == ["Song", "エンディング"] and not preview._picture_frame.visible, "A label without a picture")
	bar.value = 10
	await frames(2)
	check(preview._picture.texture == load("res://Assets/Img/aka.png"), "The chosen picture")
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
		var source: Image = load("res://Assets/Bg/genkan.png").get_image()
		source.decompress()
		source.convert(Image.FORMAT_RGB8)
		source.resize(320, 180, Image.INTERPOLATE_LANCZOS)
		var apart := 0.0
		for at in [Vector2i(20, 20), Vector2i(160, 60), Vector2i(300, 90)]:
			var one := image.get_pixelv(at)
			var other := source.get_pixelv(at)
			apart = maxf(apart, maxf(absf(one.r - other.r), maxf(absf(one.g - other.g), absf(one.b - other.b))))
		check(apart < 0.15, "The background is drawn: %.3f apart" % apart)
		check(image.get_region(Rect2i(40, 130, 240, 43)).get_data() != source.get_region(Rect2i(40, 130, 240, 43)).get_data(), "With the text window")
		await frames(40)
		check(preview.pictures._pictures.size() >= 3 and preview.pictures._block == null and preview.pictures._view.render_target_update_mode == SubViewport.UPDATE_DISABLED, "Neighbours are ready and nothing keeps drawing")
		root.get_texture().get_image().save_png("res://seek.png")
	bar.value = 5
	bar.drag_ended.emit(true)
	await frames(3)
	check(not preview.visible and book.get_sections()[0].current_index == 5, "Move when released")
	check(preview.tag.visible and preview._tag_text.text == "6", "The number stays for a moment")
	await create_timer(0.6).timeout
	# A window without a screen passes no motion on, so the bar is told directly.
	var hover := func(x: float) -> void:
		var motion := InputEventMouseMotion.new()
		motion.position = Vector2(x, bar.size.y * 0.5)
		bar.mouse_entered.emit()
		bar.gui_input.emit(motion)
	for x in [3, 100, 377, 720, 1111, 1400, 1438]:
		hover.call(x)
		await frames(2)
		check(not preview.is_shown(), "Only pointing at the bar shows nothing")
		var click := InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_LEFT
		click.pressed = true
		click.position = bar.get_global_transform_with_canvas() * Vector2(x, bar.size.y * 0.5)
		click.global_position = click.position
		root.push_input(click, true)
		var pressed := clampi(roundi(bar.value), 0, COUNT - 1)
		click = click.duplicate()
		click.pressed = false
		root.push_input(click, true)
		await frames(3)
		check(book.get_sections()[0].current_index == pressed, "A click moves there")
		check(preview.tag.visible and preview._tag_text.text == ("Song" if pressed == COUNT - 1 else str(pressed + 1)) and not preview.visible, "And tells where")
		layer._moved = 1.0
	layer.seek_preview = false
	bar.drag_started.emit()
	await frames(2)
	check(not preview.visible, "Switched off")
	bar.drag_ended.emit(false)
	await frames(2)
	book.free()
	await frames(2)

# A large number in the middle while dragging, and the picture in the corner.
func check_places() -> void:
	root.size = Vector2i(1920, 1080)
	var book := long_book()
	root.add_child(book)
	await frames(3)
	check(book.play(), "Play")
	await frames(3)
	var layer = book.get_ui_layer()
	var bar: HSlider = layer.seek_bar
	layer.seek_number_place = "Center"
	bar.drag_started.emit()
	bar.value = 5
	await frames(3)
	var preview = layer._preview
	var big: Label = preview.center_number
	var area: Vector2 = layer.ui_root.size
	check(big.visible and big.text == "6" and big.get_rect() == Rect2(Vector2.ZERO, area) and big.get_theme_font_size("font_size") == 450, "In the middle %s %s" % [big.get_rect(), big.get_theme_font_size("font_size")])
	check(preview.visible and not preview._text.visible and preview._chapter.visible and preview.position.y > 100, "The chapter stays at the knob")
	layer.seek_picture_place = "Top Left"
	await frames(2)
	var corner: Vector2 = preview.position
	bar.value = 40
	await frames(2)
	check(corner == Vector2(48, 48) and preview.position == corner and big.text == "41" and big.position == Vector2.ZERO, "Neither moves with the knob")
	book.get_sections()[0].get_child(COUNT - 1).seek_label = "とても長いエンディングの歌"
	bar.value = 81
	await frames(2)
	var letters := big.get_theme_font_size("font_size")
	check(letters < 450 and big.get_theme_font("font").get_string_size(big.text, HORIZONTAL_ALIGNMENT_LEFT, -1, letters).x <= area.x * 0.9, "A long label fits: %d" % letters)
	bar.value = 3
	await frames(2)
	check(big.get_theme_font_size("font_size") == 450, "And the next number is large again")
	layer.seek_bar_design = 2
	await frames(2)
	check(big.text == "4" and big.get_theme_color("font_color").is_equal_approx(Color("#57e3c9b3")), "The other design")
	bar.drag_ended.emit(true)
	await frames(3)
	check(big.visible and big.text == "4" and not preview.visible and not preview.tag.visible, "The number stays for a moment")
	await create_timer(0.6).timeout
	check(not big.visible and not preview.visible and layer._moved < 0.0, "Then it is gone")
	# The buttons of the player tell where they lead to.
	var place := func() -> int: return book.get_sections()[0].current_index
	var from: int = place.call()
	check(book.next_segment(), "Next")
	await frames(2)
	check(big.visible and big.text == str(from + 2) and not preview.visible, "Next in the middle: " + big.text)
	layer._moved = 0.25
	await frames(1)
	check(big.modulate.a < 0.6 and big.modulate.a > 0.0, "It fades: %s" % big.modulate.a)
	await create_timer(0.3).timeout
	layer.seek_number_place = "Knob"
	from = place.call()
	check(book.previous_segment(), "Previous")
	await frames(2)
	var there: float = preview.tag.get_rect().get_center().x
	check(not big.visible and preview.tag.visible and preview._tag_text.text == str(from) and not preview.visible and absf(there - bar.position.x - bar.size.x * (from - 1.0) / COUNT) < 16.0 and preview.tag.get_rect().end.y <= bar.position.y, "Previous at the knob: %s" % preview.tag.get_rect())
	await create_timer(0.6).timeout
	check(not preview.tag.visible, "Gone there as well")
	from = place.call()
	check(book.restart_segment(), "Again")
	await frames(2)
	check(preview.tag.visible and preview._tag_text.text == str(from + 1), "Again")
	await create_timer(0.6).timeout
	book.seek_segment(8)
	await frames(2)
	check(not preview.tag.visible, "Only when the player moves")
	bar.drag_started.emit()
	bar.value = 20
	await frames(2)
	check(preview.tag.visible and preview._tag_text.text == "21" and not preview._text.visible and preview.position == corner, "The number at the knob, the picture in the corner")
	bar.drag_ended.emit(false)
	await create_timer(0.6).timeout
	layer.seek_number_place = "Center"
	# Nothing beside the number.
	for segment in book.get_sections()[0].get_segments():
		segment.chapter = ""
		segment.seek_preview = "None"
	bar.drag_started.emit()
	bar.value = 7
	await frames(2)
	check(big.visible and not preview.visible, "No empty frame")
	layer.seek_preview = false
	await frames(2)
	check(not big.visible, "Switched off as well")
	book.free()
	await frames(2)

func run() -> void:
	check_storage()
	await check_preview()
	await check_places()
	print("Seek preview: %s" % ("PASS" if failures == 0 else "FAIL"))
	quit(mini(failures, 1))
