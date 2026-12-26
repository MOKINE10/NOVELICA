extends SceneTree
# Pictures of any shape on screens of any shape.
const Fit = preload("res://Core/Layout/PictureFit.gd")
const Book = preload("res://Runtime/Godot/Book/Book.gd")
const Section = preload("res://Runtime/Godot/Book/Section.gd")
const Segment = preload("res://Runtime/Godot/Book/Segment.gd")
const Block = preload("res://Runtime/Godot/Block/Block.gd")
const Text = preload("res://Runtime/Godot/Text/BookText.gd")
var failures := 0

func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)

func near(a: Array, b: Array) -> bool: return is_equal_approx(a[0], b[0]) and is_equal_approx(a[1], b[1])
func _initialize() -> void: call_deferred("run")

func picture(wide: int, high: int) -> ImageTexture:
	return ImageTexture.create_from_image(Image.create(wide, high, false, Image.FORMAT_RGBA8))

func shown(block: Block, name: String) -> Array:
	var value: Vector2 = block.get_node("Bg").material.get_shader_parameter(name)
	return [value.x, value.y]

func run() -> void:
	for fit in [Fit.COVER, Fit.CONTAIN, Fit.STRETCH]: check(Fit.shown([1920, 1080], [1280, 720], fit) == [1.0, 1.0], "The same shape is shown as it is")
	check(near(Fit.shown([1920, 1440], [1920, 1080]), [1.0, 0.75]), "4:3 on 16:9 loses its top and bottom")
	check(near(Fit.shown([1920, 1080], [1440, 1080]), [0.75, 1.0]), "16:9 on 4:3 loses its sides")
	check(near(Fit.shown([1920, 1440], [1920, 1080], Fit.CONTAIN), [4.0 / 3.0, 1.0]), "4:3 whole on 16:9")
	check(Fit.shown([1920, 1440], [1920, 1080], Fit.STRETCH) == [1.0, 1.0] and Fit.shown([0, 0], [1920, 1080]) == [1.0, 1.0] and Fit.shown([4, 3], [0, 0]) == [1.0, 1.0], "Nothing to keep")
	var book := Book.new()
	book.size = Vector2(1920, 1080)
	var section := Section.new()
	section.name = "Scene"
	book.add_child(section)
	book.first_section_id = section.section_id
	var segment := Segment.new()
	section.add_child(segment)
	for image in [picture(1920, 1440), picture(1080, 1920)]:
		var block := Block.new()
		block.bg_image = image
		block.bg_duration = 0.5
		block.wait = 0.5
		segment.add_child(block)
	root.add_child(book)
	book.set_process(false)
	await process_frame
	await process_frame
	check(book.play(), book.last_error)
	book.advance(1.2)
	var block: Block = segment.get_current_block()
	check(block == segment.get_blocks()[1], "Second picture")
	check(near(shown(block, "from_shown"), [1.0, 0.75]) and near(shown(block, "to_shown"), [1.0, 81.0 / 256.0]), "Both pictures of a transition keep their own shape")
	book.size = Vector2(1080, 1920)
	await process_frame
	check(near(shown(block, "to_shown"), [1.0, 1.0]) and near(shown(block, "from_shown"), [27.0 / 64.0, 1.0]), "Follows the screen while it is shown: %s" % [block.size])
	book.reset_preview()
	for i in 3: await process_frame
	var io := Text.new()
	check(not io.export_files(book)["Book.json"].contains("bg_fit"), "The usual fit is not written")
	book.bg_fit = "Contain"
	for i in 3: await process_frame
	block = segment.get_current_block()
	check(block != null and near(shown(block, "to_shown"), [1.0, 64.0 / 27.0]), "Contain")
	var files := io.export_files(book)
	for item in segment.get_blocks(): item.bg_image = null
	files = io.export_files(book)
	var restored = io.import_files(files)
	check(restored != null and restored.bg_fit == "Contain", "Round trip " + io.error)
	if restored != null: restored.free()
	book.free()
	print("Bg fit checks: %s (%d failures)" % ["PASS" if failures == 0 else "FAIL", failures])
	quit(0 if failures == 0 else 1)
