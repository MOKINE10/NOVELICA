extends SceneTree

var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func check(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		push_error(message)

func settle() -> void:
	await process_frame
	await process_frame
	await process_frame

func _run() -> void:
	var page = load("res://tests/fixtures/NodeObj.tscn").instantiate()
	root.add_child(page)
	await settle()
	var obj = page.get_node("Bg/NodeObj")
	obj.set_process(false)
	obj.set_anchors_preset(Control.PRESET_TOP_LEFT)
	obj.size = Vector2(1920, 1080)
	var output: TextureRect = obj.get_node("Output")
	var viewport: SubViewport = obj.get_node("VP")
	var draw_root = obj.get_node("VP/DrawRoot")
	var fg = draw_root.get_child(0)
	check(draw_root.get_child_count() == 1, "Saved character must not be duplicated")
	check(fg.character_id == "su" and fg.base_name == "su" and fg.expression_name == "su_moo1", "Saved character settings must survive migration")
	check(fg.get_node("Ex").texture.resource_path.ends_with("su_moo1.png"), "Expression must load after child nodes are ready")
	check(obj.obj_texture_size == Vector2(4096, 4096) and viewport.size == Vector2i(4096, 4096), "Viewport must fit the natural character size")
	check(output.texture == viewport.get_texture(), "Output must use its own viewport")
	check(output.position.is_equal_approx(Vector2(-593.792, -557.192)), "Original position formula must be preserved")
	check(output.pivot_offset == Vector2(2048, 2048), "Rotation and scale must retain the center pivot")
	check(output.scale == Vector2(0.75, 0.75) and is_equal_approx(output.rotation_degrees, 8.0), "Saved transform must apply to Output")
	check(fg.position == Vector2.ZERO and fg.scale == Vector2.ONE and is_zero_approx(fg.rotation), "Internal layers must remain untransformed")
	obj.flip_h = true
	obj.flip_v = true
	check(output.flip_h and output.flip_v and not fg.flip_h and not fg.get_node("Ex").flip_h, "Flip must apply exactly once after compositing")

	# Fade uses the composite; retriggering cancels only the previous fade.
	obj.fade_in = false
	obj.fade_duration = 1.0
	obj.fade_trigger = true
	obj._process(0.0)
	obj._fade_tween.pause()
	obj._fade_tween.custom_step(0.5)
	check(output.modulate.a > 0.0 and output.modulate.a < 1.0, "Fade must advance on Output")
	check(obj.modulate.a == 1.0 and fg.modulate.a == 1.0 and fg.get_node("Ex").modulate.a == 1.0, "Fade must not change layer opacity")
	var previous_fade: Tween = obj._fade_tween
	obj.fade_in = true
	obj._start_fade()
	check(not previous_fade.is_valid(), "Retriggered fade must cancel its old tween")
	obj._fade_tween.pause()
	obj._fade_tween.custom_step(1.1)
	check(is_equal_approx(output.modulate.a, 1.0), "Fade must reach its final opacity")

	var other = load("res://Runtime/Godot/Obj/NodeObj.tscn").instantiate()
	root.add_child(other)
	other.set_process(false)
	await settle()
	var other_output: TextureRect = other.get_node("Output")
	var other_position := other_output.position
	check(other_output.texture != output.texture, "NodeObj instances must not share a ViewportTexture")
	check(other_output.size == Vector2.ONE, "A 1-pixel texture must not include a second pixel of padding when flipped")

	# Both tween setters and quake updates must preserve the other's contribution.
	obj.position = Vector2(123, 45)
	var node_position: Vector2 = obj.position
	obj.slide_duration = 1.0
	obj.q_duration_x = 0.2
	obj.q_duration_y = 1.5
	obj.q_jitter = false
	obj.slide_trigger = true
	obj.quake_trigger = true
	obj._process(0.0)
	obj._slide_tween.pause()
	obj._slide_tween.custom_step(0.3)
	obj._update_quake(0.3)
	check(is_zero_approx(obj._quake_offset.x), "Each quake axis must stop at its own duration")
	check(output.position.is_equal_approx(obj._quake_initial_position + obj._quake_offset), "Slide and quake must compose their positions")
	obj._slide_tween.custom_step(1.0)
	obj._update_quake(2.0)
	check(output.position.is_equal_approx(Vector2(-593.792, -557.192)), "Concurrent effects must settle at the slide destination")
	check(not obj._is_sliding and not obj._is_quaking and obj.position == node_position, "Effects must finish without moving the NodeObj container")
	check(other_output.position == other_position and other_output.modulate.a == 1.0, "Other instances must remain unchanged")
	obj.q_duration_x = 0.0
	obj.q_duration_y = 0.0
	obj._start_quake()
	obj._update_quake(0.0)
	check(not obj._is_quaking and obj._quake_offset == Vector2.ZERO, "Zero-duration quake must finish without NaN")
	obj.q_jitter = true
	obj.q_duration_y = 0.5
	obj._start_quake()
	obj._update_quake(0.1)
	obj._start_quake()
	obj._update_quake(0.6)
	check(output.position.is_equal_approx(obj._quake_initial_position), "Repeated jitter must not accumulate drift")

	# Size updates must traverse DrawRoot/VP, including expression-only characters.
	fg.base_name = "[clear]"
	await settle()
	check(viewport.size == Vector2i(4096, 4096), "An expression without a base must not be clipped to clear.png")
	fg.base_name = "su"
	await settle()
	var packed := PackedScene.new()
	check(packed.pack(page) == OK, "Migrated page must remain packable")
	check(ResourceSaver.save(packed, "/tmp/novelica-nodeobj-roundtrip.tscn") == OK, "Migrated page must remain saveable")
	var reloaded = load("/tmp/novelica-nodeobj-roundtrip.tscn").instantiate()
	root.add_child(reloaded)
	await settle()
	var reloaded_obj = reloaded.get_node("Bg/NodeObj")
	check(reloaded_obj.get_node("VP/DrawRoot").get_child_count() == 1, "Reload must not duplicate the display")
	check(reloaded_obj.get_node("VP/DrawRoot/Fg").expression_name == "su_moo1", "Save/reload must retain character configuration")
	check(reloaded_obj.get_node("Output").texture == reloaded_obj.get_node("VP").get_texture(), "Reload must rebind its own viewport")
	reloaded.queue_free()

	other.obj_type = "label"
	await settle()
	var label = other.get_node("VP/DrawRoot").get_child(0)
	check(label is Label, "obj_type must switch to label at runtime")
	label.text = "NOVELICA\nサイズ更新"
	label.add_theme_font_size_override("font_size", 40)
	await settle()
	check(other.obj_texture_size == label.get_combined_minimum_size(), "Label edits must resize the composite")
	other.obj_type = "texture"
	await settle()
	var texture_display = other.get_node("VP/DrawRoot").get_child(0)
	texture_display.texture = load("res://Resources/Assets/Bg/genkan.png")
	await settle()
	check(other.obj_texture_size == texture_display.texture.get_size(), "Texture edits must resize the composite")
	other._create_obj_child()
	check(other.get_node("VP/DrawRoot").get_child(0) == texture_display, "Unchanged obj_type must preserve the configured display")
	texture_display.texture = null
	await settle()
	check(other.get_node("VP").size == Vector2i(2, 2), "Empty content must retain a valid viewport size")
	other.obj_type = "character"
	await settle()
	check(other.get_node("VP/DrawRoot").get_child(0).has_method("update_textures"), "obj_type must switch to character")
	if DisplayServer.get_name() != "headless":
		obj.position = Vector2.ZERO
		obj.flip_h = false
		obj.flip_v = false
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("/tmp/novelica-nodeobj-full.png")
		output.modulate.a = 0.5
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("/tmp/novelica-nodeobj-fade.png")
		await check_rendering()
	page.queue_free()
	other.queue_free()
	await settle()
	print("NodeObj regression checks: ", "PASS" if failures == 0 else "FAIL (%d)" % failures)
	quit(0 if failures == 0 else 1)

func check_rendering() -> void:
	var target := SubViewport.new()
	target.size = Vector2i(128, 128)
	target.transparent_bg = true
	target.disable_3d = true
	target.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(target)
	var obj = load("res://Runtime/Godot/Obj/NodeObj.tscn").instantiate()
	target.add_child(obj)
	obj.set_process(false)
	await settle()
	var draw_root = obj.get_node("VP/DrawRoot")
	var lower := ColorRect.new()
	lower.color = Color.RED
	lower.size = Vector2(64, 64)
	draw_root.add_child(lower)
	var upper := ColorRect.new()
	upper.color = Color.BLUE
	upper.position = Vector2(16, 16)
	upper.size = Vector2(32, 32)
	draw_root.add_child(upper)
	obj.notify_texture_size(Vector2(64, 64))
	obj.get_node("Output").modulate.a = 0.5
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var pixels := target.get_texture().get_image()
	var overlap := pixels.get_pixel(64, 64)
	check(absf(overlap.a - 0.5) < 0.02 and overlap.r < 0.02 and absf(overlap.b - 0.5) < 0.02, "Rendered fade must hide lower layers and scale premultiplied RGB with alpha: %s" % overlap)
	check(pixels.get_pixel(0, 0).a < 0.01, "Composite bg must remain transparent")
	lower.visible = false
	upper.color = Color(0.0, 1.0, 0.0, 0.5)
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	overlap = target.get_texture().get_image().get_pixel(64, 64)
	check(absf(overlap.a - 0.25) < 0.02 and absf(overlap.g - 0.25) < 0.02, "Translucent source pixels must not receive alpha twice: %s" % overlap)
	obj.get_node("Output").modulate.a = 0.0
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	check(target.get_texture().get_image().get_pixel(64, 64).a < 0.01, "Zero opacity must render fully transparent")
	lower.queue_free()
	upper.queue_free()
	await settle()
	var tiny_image := Image.create(1, 1, false, Image.FORMAT_RGBA8)
	tiny_image.fill(Color.RED)
	obj.get_node("VP/DrawRoot").get_child(0).texture = ImageTexture.create_from_image(tiny_image)
	obj.obj_scale = 64.0
	obj.get_node("Output").modulate.a = 1.0
	obj.flip_h = true
	obj.flip_v = true
	await settle()
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var tiny_pixel := target.get_texture().get_image().get_pixel(64, 64)
	check(tiny_pixel.r > 0.98 and tiny_pixel.a > 0.98, "A flipped 1-pixel image must fill the composite without transparent padding: %s" % tiny_pixel)
	target.queue_free()
	await settle()
