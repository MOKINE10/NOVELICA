extends SceneTree
const Inside = preload("res://tests/helpers/Inside.gd")

const Block = preload("res://Runtime/Godot/Block/Block.gd")
const Entry = preload("res://Runtime/Godot/Block/BlockEntry.gd")
const Bg = preload("res://Runtime/Godot/Block/Bg.gd")
const Demo = preload("res://Examples/BlockDemo.tscn")
var failures := 0
var starts: Array[Vector2] = []

func _initialize() -> void:
	call_deferred("_run")

func check(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		push_error(message)

func settle() -> void:
	for i in 3:
		await process_frame

func solid(color: Color, dimensions := Vector2i(32, 32)) -> ImageTexture:
	var image := Image.create(dimensions.x, dimensions.y, false, Image.FORMAT_RGBA8)
	image.fill(color)
	return ImageTexture.create_from_image(image)

func make_image(title: String, offset: float, layer: int) -> Resource:
	var entry := Entry.new()
	entry.display_name = title
	entry.image = solid(Color.BLUE)
	entry.offset = offset
	entry.layer = layer
	return entry

func _run() -> void:
	var block := Block.new()
	block.name = "Block"
	block.size = Vector2(1920, 1080)
	var a = make_image("A", 0.34, 10)
	var b = make_image("B", 0.31, -10)
	var c = make_image("C", 0.0, 10)
	check(a.editor_visible, "Editor visibility must default to enabled")
	a.editor_visible = false
	a.fade_enabled = true
	a.fade_duration = 1.0
	a.slide_enabled = true
	a.obj_pos_x = 100.0
	a.slide_from_x = -100.0
	a.slide_duration = 2.0
	a.quake_enabled = true
	a.q_duration_x = 0.1
	a.q_duration_y = 0.5
	block.objects.assign([a, b, c])
	root.add_child(block)
	block.set_process(false)
	await settle()
	check(is_equal_approx(a.offset, 0.3) and a.offset_ticks() == b.offset_ticks(), "Offsets must quantize to a common 0.1-second tick")
	check(block.get_object(0).visible, "Editor-only hiding must not affect runtime layout")
	check(block.get_object(0).get_node("Output").texture != block.get_object(1).get_node("Output").texture, "Objects must keep independent composite textures")
	check(block.get_node("Objects").get_child(0) == block.get_object(1), "Lower layer must draw behind higher layers")
	check(block.get_node("Objects").get_child(1) == block.get_object(0), "Equal layers must retain insertion order")
	check(block.get_node("Bg").get_index() < block.get_node("Objects").get_index(), "Bg must remain below even negative object layers")
	check(is_equal_approx(a.animation_duration(), 2.0), "Timeline span must reflect the longest enabled effect")
	var property_names: Array[String] = []
	for property in block.get_object(0).get_property_list():
		property_names.append(property.name)
	check(not property_names.has("layer") and not property_names.has("offset"), "NOVELICA layer and offset must belong only to Block entries")
	block.object_started.connect(func(index: int, at: float): starts.append(Vector2(index, at)))
	block.play()
	check(starts.size() == 1 and starts[0].x == 2, "Zero-offset entries must start when the Block is called")
	check(not block.get_object(0).visible and block.get_object(0).process_mode == Node.PROCESS_MODE_DISABLED, "Delayed objects must be hidden and not process before their offset")
	block.advance(0.29)
	check(starts.size() == 1, "Objects must not start early")
	block.advance(0.01)
	check(starts.size() == 3 and starts[1].y == starts[2].y, "Same-offset objects must start in the same update")
	check(block.get_object(0).visible, "Playback must display objects hidden in the editor")
	block.advance(0.5)
	check(is_equal_approx(block.get_object(0).get_node("Output").modulate.a, 0.5), "Effects must advance from their offset using the Block clock")
	check(a.obj_pos_x == 100.0 and a.slide_from_x == -100.0, "Playback must not overwrite saved transform settings")
	block.advance(10.0)
	check(starts.size() == 3, "Each entry must start only once within one playback")
	check(block.playing and block.get_object(0).visible, "Effect duration must not finish the Block or auto-hide its objects")
	check(is_equal_approx(block.get_object(0).obj_pos_x, 100.0), "Tween must reach its configured destination")
	check(Inside.quake_offset(block.get_object(0)) == Vector2.ZERO, "Shake must settle without moving the layout")
	block.play()
	block.advance(0.8)
	check(starts.size() == 6, "Calling the Block again must restart each entry once")
	check(is_equal_approx(block.get_object(0).get_node("Output").modulate.a, 0.5), "Restart must cancel old effects and restore original settings")
	b.offset = 1.24
	b.layer = 30
	await settle()
	check(not block.playing and block.get_object(1).visible, "Editing settings must reset the preview")
	check(is_equal_approx(b.offset, 1.2) and block.get_node("Objects").get_child(2) == block.get_object(1), "Inspector changes must update offsets and stacking")
	# Serialization must contain data, not generated preview children.
	var packed := PackedScene.new()
	check(packed.pack(block) == OK, "Block must be packable")
	check(packed.get_state().get_node_count() == 1, "Generated render objects must not be serialized")
	check(ResourceSaver.save(packed, "/tmp/novelica-block-roundtrip.tscn") == OK, "Block settings must save")
	var reloaded = load("/tmp/novelica-block-roundtrip.tscn").instantiate()
	root.add_child(reloaded)
	reloaded.set_process(false)
	await settle()
	check(reloaded.objects.size() == 3 and is_equal_approx(reloaded.objects[1].offset, 1.2), "Offsets and entries must survive save/reload")
	check(not reloaded.objects[0].editor_visible and reloaded.get_object(0).visible, "Editor visibility must save without hiding runtime objects")
	check(reloaded.objects[1].layer == 30 and reloaded.objects[0].obj_pos_x == 100.0, "Layers and saved transforms must survive save/reload")
	check(reloaded.get_node("Objects").get_child_count() == 3, "Reload must not duplicate generated objects")
	var clone = load("/tmp/novelica-block-roundtrip.tscn").instantiate()
	root.add_child(clone)
	clone.set_process(false)
	await settle()
	check(clone.objects[0] != reloaded.objects[0], "Scene instances must have independent Block entry resources")
	clone.objects[0].offset = 2.0
	await settle()
	check(is_equal_approx(reloaded.objects[0].offset, 0.3), "Editing one Block instance must not edit another")
	# Empty arrays/null inspector entries must remain safe.
	var empty := Block.new()
	empty.objects.assign([null])
	root.add_child(empty)
	empty.set_process(false)
	empty.play()
	empty.advance(100.0)
	check(empty.get_object(0) == null and empty.playing, "Empty Blocks must not invent an automatic completion")
	empty.queue_free()
	clone.queue_free()
	reloaded.queue_free()
	block.queue_free()
	await settle()
	await check_main_text()
	await check_text_baselines()
	await check_main_text_options()
	await check_main_text_fades()
	await check_demo()
	if DisplayServer.get_name() != "headless":
		await check_bg_render()
		await check_first_frame()
	print("Block regression checks: ", "PASS" if failures == 0 else "FAIL (%d)" % failures)
	quit(0 if failures == 0 else 1)

func check_text_baselines() -> void:
	var block := Block.new()
	block.size = Vector2(860, 320)
	var entry := Entry.new()
	entry.kind = "main_text"
	entry.window_rect_visible = false
	entry.window_position = Vector2.ZERO
	entry.window_size = block.size
	var sub := Entry.new()
	sub.kind = "sub_text"
	sub.layer = 1
	block.objects.assign([entry, sub])
	root.add_child(block)
	block.set_process(false)
	var regular := preload("res://Assets/Font/mplus-1c-regular.ttf")
	var samples := ["日本語", "……？ English", "中文 한글", "ไทย", "العربية", "हिन्दी"]
	var reference: PackedByteArray
	for sample in samples:
		entry.text = "して " + sample + "\n\nして"
		entry.speaker = "して " + sample
		sub.text = entry.speaker
		await settle()
		var obj = block.get_object(0)
		var display = obj.get_node("VP/DrawRoot").get_child(0)
		var caption = block.get_object(1).get_node("VP/DrawRoot").get_child(0)
		check(entry.font == null and display.body.font == regular and display.speaker.font == regular and caption.font == regular, "Default font applies only at render time")
		check(display.body.get_line_count() == 3 and display.body.get_baseline(2) == regular.get_ascent(40) + 2 * regular.get_height(40), "Preserve blank lines and fixed baseline spacing: " + sample)
		check(caption.get_combined_minimum_size().y == regular.get_height(40), "Sub Text height is language independent")
		if DisplayServer.get_name() != "headless":
			await RenderingServer.frame_post_draw
			await RenderingServer.frame_post_draw
			# Compare the same glyphs in the speaker and both lines of body text.
			var pixels: Image = obj.get_node("VP").get_texture().get_image()
			var column := pixels.get_region(Rect2i(28, 0, 64, 260))
			check(column.get_used_rect().position.y < 62 and column.get_used_rect().end.y > 180, "Speaker and final line must be visible")
			if reference.is_empty():
				reference = column.get_data()
			else:
				check(reference == column.get_data(), "Mixed scripts must not shift repeated glyphs: " + sample)
	entry.font = preload("res://Assets/Font/NotoSansCJKjp-Black.otf")
	entry.window_size.x = 160
	entry.text = "あいうえ"
	await settle()
	var custom = block.get_object(0).get_node("VP/DrawRoot").get_child(0)
	check(custom.body.font == entry.font and custom.speaker.font == entry.font, "Explicit font wins for body and speaker")
	check(custom.body.get_line_count() == 2 and custom.body.get_baseline(1) == entry.font.get_ascent(40) + entry.font.get_height(40), "Wrapped lines follow the chosen font")
	block.queue_free()
	await settle()

func check_main_text() -> void:
	var block := Block.new()
	block.size = Vector2(500, 300)
	var entry := Entry.new()
	entry.kind = "main_text"
	entry.editor_visible = false
	entry.text = "TEST"
	entry.speaker = "Speaker"
	entry.font_size = 20
	entry.window_position = Vector2(100, 100)
	entry.window_size = Vector2(200, 120)
	entry.window_color = Color.RED
	entry.obj_pos_x = 250.0
	entry.offset = 0.3
	entry.fade_enabled = true
	entry.fade_duration = 1.0
	entry.slide_enabled = true
	entry.slide_from_x = -100.0
	entry.slide_duration = 2.0
	entry.quake_enabled = true
	entry.q_duration_x = 1.0
	entry.q_duration_y = 1.0
	block.objects.assign([entry])
	root.add_child(block)
	block.set_process(false)
	await settle()
	var obj = block.get_object(0)
	var display = obj.get_node("VP/DrawRoot").get_child(0)
	check(display.text_root.visible, "Main text editor visibility must not hide the runtime body")
	var speaker = display.get_node("Window/Speaker")
	var speaker_transform: Transform2D = speaker.get_global_transform()
	check(speaker.position == Vector2(28, 14), "Speaker must use fixed window-relative placement")
	check(display.text_root.position.x > display.window.position.x, "Main text placement must move independently from its window")
	check(is_equal_approx(entry.animation_duration(), 2.0), "Main text timeline must include Tween and Shake durations")
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		await RenderingServer.frame_post_draw
		var pixels: Image = obj.get_node("VP").get_texture().get_image()
		check(pixels.get_pixel(104, 104).r > 0.9 and pixels.get_pixel(104, 104).g < 0.1, "Window must render at its fixed coordinates")
		var text_outside := false
		for y in range(100, 220):
			for x in range(301, 490):
				var color := pixels.get_pixel(x, y)
				if color.a > 0.5 and color.g > 0.5 and color.b > 0.5:
					text_outside = true
		check(text_outside, "Moving text must render outside the window without being clipped to it")
	block.play()
	obj = block.get_object(0)
	display = obj.get_node("VP/DrawRoot").get_child(0)
	speaker = display.get_node("Window/Speaker")
	check(not obj.visible, "Window and text must both wait for the entry offset")
	block.advance(0.55)
	var fixed_transform: Transform2D = display.window.get_global_transform()
	var moving_transform: Transform2D = display.text_root.get_global_transform()
	check(Inside.sliding(obj) and Inside.quaking(obj) and Inside.quake_offset(obj) != Vector2.ZERO, "Main text must run simultaneous Tween and Shake")
	check(is_equal_approx(display.text_root.modulate.a, 0.25) and obj.get_node("Output").modulate.a == 1.0, "Body Fade must leave the window opacity unchanged")
	check(is_equal_approx(speaker.modulate.a, 0.25), "Speaker fades with moving body")
	check(speaker.get_global_transform() == speaker_transform, "Speaker must ignore simultaneous text Tween and Shake")
	block.advance(0.1)
	check(display.window.get_global_transform() == fixed_transform and display.text_root.get_global_transform() != moving_transform, "Only the text transform may change during playback")
	block.advance(3.0)
	check(Inside.quake_offset(obj) == Vector2.ZERO and is_equal_approx(obj.obj_pos_x, 250.0), "Main text must settle at its Tween destination")
	check(display.window.get_global_transform() == fixed_transform, "Window must stay fixed after effects finish")
	check(speaker.get_global_transform() == speaker_transform, "Speaker must stay fixed after effects finish")
	entry.obj_scale = 1.2
	entry.obj_rotation = 20.0
	entry.flip_h = true
	await settle()
	obj = block.get_object(0)
	display = obj.get_node("VP/DrawRoot").get_child(0)
	check(display.text_root.scale == Vector2(-1.2, 1.2) and is_equal_approx(display.text_root.rotation, deg_to_rad(20.0)), "Main text must support scale, rotation and flip")
	check(display.window.scale == Vector2.ONE and display.window.rotation == 0.0, "Window must ignore text scale, rotation and flip")
	check(display.get_node("Window/Speaker").get_global_transform() == speaker_transform, "Speaker must ignore text scale, rotation and flip")
	block.size = Vector2(600, 400)
	await settle()
	check(obj.get_node("VP").size == Vector2i(600, 400) and display.window.position == entry.window_position, "Block resize must resize capture without moving the window")
	block.queue_free()
	await settle()

func check_main_text_options() -> void:
	var block := Block.new()
	block.size = Vector2(800, 400)
	var entry := Entry.new()
	entry.kind = "main_text"
	entry.text = "Hi\nA much longer second line"
	entry.speaker = "Speaker"
	entry.font_size = 20
	entry.window_position = Vector2(100, 100)
	entry.window_size = Vector2(400, 180)
	entry.window_color = Color.RED
	check(entry.speaker_image == null and entry.window_image == null, "Speaker and window images must default to empty")
	check(entry.speaker_text_visible and entry.window_rect_visible, "Text and rectangle must remain visible by default")
	entry.speaker_align_to_text = true
	entry.speaker_offset_x = 7.0
	block.objects.assign([entry])
	root.add_child(block)
	block.set_process(false)
	var positions: Array[float] = []
	for alignment in [HORIZONTAL_ALIGNMENT_LEFT, HORIZONTAL_ALIGNMENT_CENTER, HORIZONTAL_ALIGNMENT_RIGHT]:
		entry.horizontal_alignment = alignment
		await settle()
		var obj = block.get_object(0)
		var display = obj.get_node("VP/DrawRoot").get_child(0)
		var speaker: Control = display.get_node("Window/Speaker")
		positions.append(speaker.position.x)
		check(display.body.horizontal_alignment == alignment, "Body alignment must use Godot's native property")
		if DisplayServer.get_name() != "headless":
			await RenderingServer.frame_post_draw
			await RenderingServer.frame_post_draw
			var pixels: Image = obj.get_node("VP").get_texture().get_image()
			var first_pixel := -1
			for x in range(100, 500):
				for y in range(168, 190):
					var color := pixels.get_pixel(x, y)
					if color.g > 0.5 and color.b > 0.5:
						first_pixel = x
						break
				if first_pixel >= 0:
					break
			var anchor: float = speaker.global_position.x - entry.speaker_offset_x
			check(first_pixel >= 0 and absf(float(first_pixel) - anchor) < 8.0, "Speaker anchor must match the rendered first line for alignment %d" % alignment)
	check(positions[0] < positions[1] and positions[1] < positions[2], "Speaker anchor must follow left/center/right alignment")
	check(is_equal_approx(positions[1] - positions[0], positions[2] - positions[1]), "Center alignment must place the first line halfway between left and right")
	entry.obj_pos_x = 50.0
	entry.slide_enabled = true
	entry.slide_from_x = -100.0
	entry.quake_enabled = true
	await settle()
	var display = block.get_object(0).get_node("VP/DrawRoot").get_child(0)
	var fixed_x: float = display.get_node("Window/Speaker").global_position.x
	block.play()
	await settle()
	block.advance(0.25)
	display = block.get_object(0).get_node("VP/DrawRoot").get_child(0)
	check(is_equal_approx(display.get_node("Window/Speaker").global_position.x, fixed_x), "Aligned speaker must not follow Tween or Shake")
	entry.speaker_align_to_text = false
	entry.speaker_offset_x = -9.0
	entry.window_image = solid(Color(0, 1, 0, 0.5))
	entry.speaker_image = solid(Color.BLUE, Vector2i(12, 12))
	await settle()
	display = block.get_object(0).get_node("VP/DrawRoot").get_child(0)
	check(display.get_node("Window/Speaker").position.x == 19.0, "Unaligned speaker must retain its fixed origin plus horizontal offset")
	check(display.get_node("Window/SpeakerImage").position == display.get_node("Window/Speaker").position, "Speaker image and text must share the same anchor")
	check(display.get_node("Window/Speaker").visible and display.get_node("Window/Bg").visible, "Adding images must preserve text and rectangle visibility")
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		await RenderingServer.frame_post_draw
		var pixels: Image = block.get_object(0).get_node("VP").get_texture().get_image()
		var color := pixels.get_pixel(104, 104)
		check(color.a > 0.99 and color.r > 0.4 and color.g > 0.4, "Window image must composite over the visible rectangle")
	entry.window_rect_visible = false
	entry.speaker_text_visible = false
	await settle()
	display = block.get_object(0).get_node("VP/DrawRoot").get_child(0)
	check(not display.get_node("Window/Speaker").visible and display.get_node("Window/SpeakerImage").visible, "Speaker image must remain when speaker text is hidden")
	check(not display.get_node("Window/Bg").visible and display.get_node("Window/Image").visible, "Window image must remain when rectangle is hidden")
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		await RenderingServer.frame_post_draw
		var pixels: Image = block.get_object(0).get_node("VP").get_texture().get_image()
		check(absf(pixels.get_pixel(104, 104).a - 0.5) < 0.02, "Hiding the rectangle must expose the window image transparency")
		check(pixels.get_pixel(120, 115).b > 0.9, "Speaker image must actually render without its text")
	var packed := PackedScene.new()
	check(packed.pack(block) == OK, "Main text settings must pack")
	var restored = packed.instantiate()
	check(restored.objects[0].horizontal_alignment == HORIZONTAL_ALIGNMENT_RIGHT and restored.objects[0].speaker_offset_x == -9.0 and not restored.objects[0].window_rect_visible and restored.objects[0].speaker_image != null, "Main text appearance settings must survive scene instantiation")
	restored.free()
	block.queue_free()
	await settle()

func check_main_text_fades() -> void:
	var target := SubViewport.new()
	target.size = Vector2i(600, 300)
	target.transparent_bg = true
	target.disable_3d = true
	target.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(target)
	var block := Block.new()
	block.size = Vector2(600, 300)
	var a := Entry.new()
	a.kind = "main_text"
	a.text = "HHHH"
	a.speaker = "A"
	a.speaker_offset_x = 200.0
	a.font_size = 24
	a.window_position = Vector2(20, 20)
	a.window_size = Vector2(180, 140)
	a.window_color = Color.RED
	a.obj_pos_x = 300.0
	a.offset = 0.2
	a.fade_enabled = true
	a.fade_duration = 1.0
	a.window_fade_enabled = true
	a.window_fade_duration = 2.0
	var b := a.duplicate() as Entry
	b.text = ""
	b.speaker = "B"
	b.speaker_text_visible = false
	b.speaker_image = solid(Color.BLUE)
	b.window_position = Vector2(20, 190)
	b.window_size = Vector2(180, 100)
	b.offset = 0.0
	b.fade_in = false
	b.fade_duration = 4.0
	b.window_fade_enabled = false
	block.objects.assign([a, b])
	target.add_child(block)
	block.set_process(false)
	await settle()
	check(block.get_object(0) != block.get_object(1), "Multiple Main Text objects must have independent instances")
	check(is_equal_approx(a.animation_duration(), 2.0), "Timeline must include the independent window Fade duration")
	block.play()
	check(not block.get_object(0).visible and block.get_object(1).visible, "Multiple Main Text objects must respect their own offsets")
	block.advance(0.7)
	var obj_a = block.get_object(0)
	var obj_b = block.get_object(1)
	var display_a = obj_a.get_node("VP/DrawRoot").get_child(0)
	var display_b = obj_b.get_node("VP/DrawRoot").get_child(0)
	check(is_equal_approx(display_a.text_root.modulate.a, 0.5) and is_equal_approx(obj_a.get_node("Output").modulate.a, 0.25), "Body and window Fade must advance independently from the same offset")
	check(is_equal_approx(display_b.text_root.modulate.a, 0.825) and obj_b.get_node("Output").modulate.a == 1.0, "One Main Text object's fades must not affect another")
	check(display_a.window.modulate.a == 1.0 and display_a.get_node("Window/Bg").modulate.a == 1.0, "Window Fade applies once after composition")
	check(display_a.speaker.modulate.a == display_a.text_root.modulate.a, "Name follows body Fade In before Window Fade")
	check(not display_b.speaker.visible and display_b.speaker_image.modulate.a == display_b.text_root.modulate.a, "Image-only speaker follows Fade Out without showing hidden text")
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		await RenderingServer.frame_post_draw
		await RenderingServer.frame_post_draw
		var pixels := target.get_texture().get_image()
		check(absf(pixels.get_pixel(24, 24).a - 0.25) < 0.02, "Window Fade must control rendered bg opacity")
		var name_alpha := 0.0
		for x in range(248, 300):
			for y in range(34, 82):
				name_alpha = maxf(name_alpha, pixels.get_pixel(x, y).a)
		check(absf(name_alpha - 0.125) < 0.02, "Speaker text uses body and window opacity once each")
		check(absf(pixels.get_pixel(255, 210).a - 0.825) < 0.02, "Speaker image renders with the body fade")
		var body_alpha := 0.0
		for x in range(280, 450):
			for y in range(88, 125):
				body_alpha = maxf(body_alpha, pixels.get_pixel(x, y).a)
		check(absf(body_alpha - 0.125) < 0.02, "Rendered body opacity must multiply Body Fade by Window Fade")
	block.advance(4.0)
	check(display_b.text_root.modulate.a == 0.0 and obj_b.get_node("Output").modulate.a == 1.0, "Body fade-out leaves the window visible")
	check(display_b.speaker_image.modulate.a == 0.0 and display_b.speaker.modulate.a == 0.0, "Fade Out hides both speaker layers")
	check(display_a.speaker.modulate.a == 1.0, "Fade In restores the name")
	obj_b.stop_effects()
	check(display_b.speaker_image.modulate.a == 1.0 and not display_b.speaker.visible, "Stop resets opacity and preserves text visibility")
	a.fade_enabled = false
	a.window_fade_in = false
	a.window_fade_duration = 0.5
	await settle()
	block.play()
	block.advance(1.0)
	obj_a = block.get_object(0)
	display_a = obj_a.get_node("VP/DrawRoot").get_child(0)
	check(obj_a.get_node("Output").modulate.a == 0.0 and display_a.text_root.modulate.a == 1.0, "Window fade-out must hide the whole object even with Body Fade disabled")
	block.play()
	block.advance(0.2)
	check(block.get_object(0).get_node("Output").modulate.a == 1.0, "Restart must reset the window Fade independently")
	block.reset_preview()
	obj_a = block.get_object(0)
	display_a = obj_a.get_node("VP/DrawRoot").get_child(0)
	check(obj_a.get_node("Output").modulate.a == 1.0 and display_a.text_root.modulate.a == 1.0, "Reset must restore both preview opacities")
	var packed := PackedScene.new()
	check(packed.pack(block) == OK, "Independent Main Text settings must pack")
	var restored = packed.instantiate()
	check(restored.objects.size() == 2 and restored.objects[0].window_fade_enabled and not restored.objects[0].window_fade_in and restored.objects[0].window_fade_duration == 0.5 and not restored.objects[1].window_fade_enabled, "Independent window Fade settings must survive serialization")
	restored.free()
	target.queue_free()
	await settle()

func check_demo() -> void:
	var demo = Demo.instantiate()
	demo.autoplay = false
	root.add_child(demo)
	demo.set_process(false)
	demo.set_anchors_preset(Control.PRESET_TOP_LEFT)
	demo.size = Vector2(1920, 1080)
	await settle()
	var kinds: Array = demo.objects.map(func(item): return item.kind)
	for kind in ["sub_text", "character", "image", "general", "main_text"]:
		check(kinds.has(kind), "Demo must contain the display kind " + kind)
	var fg = demo.get_object(1).get_node("VP/DrawRoot").get_child(0)
	check(fg.expression_name == "su_moo1" and demo.get_object(1).obj_texture_size == Vector2(4096, 4096), "Character configuration must load and size all its layers")
	var general = demo.get_object(3).get_node("VP/DrawRoot").get_child(0)
	check(general is Node2D and demo.get_object(3).obj_texture_size == Vector2(320, 90), "General objects must accept non-Control scene roots")
	var main = demo.get_object(4)
	var display = main.get_node("VP/DrawRoot").get_child(0)
	check(display.window.position == demo.objects[4].window_position and display.get_node("Window/Speaker").text == "スウ", "Main text must show the speaker with a fixed window")
	demo.objects[4].slide_enabled = true
	demo.objects[4].quake_enabled = true
	await settle()
	demo.play()
	demo.advance(1.25)
	main = demo.get_object(4)
	display = main.get_node("VP/DrawRoot").get_child(0)
	check(display.window.position == demo.objects[4].window_position and Inside.sliding(main) and Inside.quaking(main), "Main text must run Tween and Shake while its window stays fixed")
	await settle()
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("/tmp/novelica-block-mid.png")
	demo.advance(3.0)
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("/tmp/novelica-block-full.png")
	# Resource edits drive new content through the same Block preview path.
	demo.objects[0].text = "Changed text"
	demo.objects[2].image = solid(Color.YELLOW, Vector2i(60, 80))
	await settle()
	check(demo.get_object(0).get_node("VP/DrawRoot").get_child(0).text == "Changed text", "Text edits must reach their display")
	check(demo.get_object(2).obj_texture_size == Vector2(60, 80), "Image edits must resize their viewport")
	demo.objects[3].scene = load("res://Runtime/Godot/Display/LabelDisplay.tscn")
	await settle()
	check(demo.get_object(3).obj_texture_size == Vector2(320, 90), "General capture bounds must not be overwritten by a nested display's size notification")
	# 3D scene roots with their own camera are also valid general content.
	var spatial := Node3D.new()
	var camera := Camera3D.new()
	camera.position = Vector3(0, 0, 3)
	camera.current = true
	spatial.add_child(camera)
	camera.owner = spatial
	var cube := MeshInstance3D.new()
	cube.mesh = BoxMesh.new()
	var cube_material := StandardMaterial3D.new()
	cube_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	cube_material.albedo_color = Color.RED
	cube.material_override = cube_material
	spatial.add_child(cube)
	cube.owner = spatial
	var scene := PackedScene.new()
	check(scene.pack(spatial) == OK, "3D fixture must pack")
	spatial.free()
	demo.objects[3].scene = scene
	await settle()
	check(demo.get_object(3).get_node("VP/DrawRoot").get_child(0) is Node3D and not demo.get_object(3).get_node("VP").disable_3d, "General objects must support a 3D display scene")
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		await RenderingServer.frame_post_draw
		var rendered_3d: Image = demo.get_object(3).get_node("VP").get_texture().get_image()
		var center := rendered_3d.get_pixel(160, 45)
		check(center.r > 0.5 and center.a > 0.9, "A general 3D scene must actually render through its own viewport: %s" % center)
	demo.queue_free()
	await settle()

func check_first_frame() -> void:
	var target := SubViewport.new()
	target.size = Vector2i(320, 180)
	target.disable_3d = true
	target.transparent_bg = true
	target.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(target)
	var segment := NovelicaSegment.new()
	segment.size = target.size
	for i in 2:
		var block := Block.new()
		block.wait = 1.0
		var window := Entry.new()
		window.kind = "main_text"
		window.display_name = "Main"
		window.layer = 20
		window.window_position = Vector2.ZERO
		window.window_size = Vector2(320, 44)
		window.window_color = Color.RED if i == 0 else Color.GREEN
		var image := make_image("Center", 0.0, 0)
		var delayed := make_image("Later", 0.3, 1)
		delayed.obj_pos_x = 250
		block.objects.assign([window, image, delayed])
		segment.add_child(block)
	target.add_child(segment)
	segment.set_process(false)
	await settle()
	segment.play()
	for i in 2:
		if i == 1:
			segment.advance(segment.get_current_block().get_playback_duration() - 0.3)
		await RenderingServer.frame_post_draw
		var pixels := target.get_texture().get_image()
		var color := pixels.get_pixel(8, 8)
		check((color.r if i == 0 else color.g) > 0.98, "First frame shows the new window")
		check(pixels.get_pixel(160, 90).b > 0.98, "First frame includes the image")
		check(pixels.get_pixel(248, 90).a < 0.02, "No early rendering before Start Offset")
		await RenderingServer.frame_post_draw
		check(target.get_texture().get_image().get_data() == pixels.get_data(), "A static cut is complete on frame one")
		await process_frame
		segment.advance(0.3)
		await RenderingServer.frame_post_draw
		check(target.get_texture().get_image().get_pixel(248, 90).b > 0.98, "Delayed image appears on its first frame")
		await process_frame
		for vp in segment.find_children("*", "SubViewport", true, false):
			check(vp.render_target_update_mode == SubViewport.UPDATE_WHEN_VISIBLE, "Normal updates resume after drawing")
	target.queue_free()
	await settle()

func check_bg_render() -> void:
	var target := SubViewport.new()
	target.size = Vector2i(64, 32)
	target.transparent_bg = true
	target.disable_3d = true
	target.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(target)
	var bg := Bg.new()
	target.add_child(bg)
	bg.size = Vector2(64, 32)
	var mask_image := Image.create(64, 32, false, Image.FORMAT_RGBA8)
	mask_image.fill(Color.WHITE)
	mask_image.fill_rect(Rect2i(0, 0, 32, 32), Color.BLACK)
	var mask := ImageTexture.create_from_image(mask_image)
	bg.configure(solid(Color.RED), solid(Color.BLUE), mask, 2.0, false, 0.01)
	bg.begin()
	bg.advance(1.0)
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var pixels := target.get_texture().get_image()
	check(pixels.get_pixel(8, 16).b > 0.98 and pixels.get_pixel(56, 16).r > 0.98, "Luminance mask must reveal dark pixels before light pixels")
	bg.advance(1.0)
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	check(target.get_texture().get_image().get_pixel(56, 16).b > 0.98, "Bg transition must reach the new image at its duration")
	mask_image.fill(Color(1, 1, 1, 1))
	mask_image.fill_rect(Rect2i(0, 0, 32, 32), Color(1, 1, 1, 0))
	mask.update(mask_image)
	bg.configure(solid(Color.RED), solid(Color.BLUE), mask, 2.0, true, 0.01)
	bg.begin()
	bg.advance(1.0)
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	pixels = target.get_texture().get_image()
	check(pixels.get_pixel(8, 16).b > 0.98 and pixels.get_pixel(56, 16).r > 0.98, "Alpha-channel mask must use alpha rather than RGB")
	bg.configure(null, solid(Color.GREEN), null, 0.0, false, 0.01)
	bg.begin()
	check(bg.progress == 1.0, "Zero-duration bg transitions must apply immediately")
	target.queue_free()
	await settle()
