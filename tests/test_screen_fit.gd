extends SceneTree
# Windows of any size and shape: the area, the pictures, the text window, the
# elements of the UI and the order which a design gives them.
const Inside = preload("res://tests/helpers/Inside.gd")
const Fit = preload("res://Core/Layout/ScreenFit.gd")
const View = preload("res://Runtime/Godot/Game/ScreenView.gd")
const UiStyle = preload("res://Core/UI/UiStyle.gd")
const UiLayout = preload("res://Core/UI/UiLayout.gd")
const UiScreens = preload("res://Core/UI/UiScreens.gd")
const UiPlaces = preload("res://Runtime/Godot/UI/UiPlaces.gd")
const Settings = preload("res://Runtime/Godot/Settings/PlayerSettings.gd")
const Styles = preload("res://Runtime/Godot/UI/UiStyles.gd")
const Book = preload("res://Runtime/Godot/Book/Book.gd")
const Section = preload("res://Runtime/Godot/Book/Section.gd")
const Segment = preload("res://Runtime/Godot/Book/Segment.gd")
const Block = preload("res://Runtime/Godot/Block/Block.gd")
const Entry = preload("res://Runtime/Godot/Block/BlockEntry.gd")
const Press = preload("res://Runtime/Godot/UI/Kit/PressButton.gd")
const Buttons = preload("res://Runtime/Godot/UI/Kit/PlaybackButtons.gd")
const Mark = preload("res://Runtime/Godot/UI/Kit/ClickMark.gd")
const UiScaleSlider = preload("res://Runtime/Godot/UI/Kit/UiScaleSlider.gd")
var failures := 0
var finished := 0

func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)

func near(a: Array, b: Array) -> bool: return a.size() == b.size() and range(a.size()).all(func(i): return absf(a[i] - b[i]) < 0.01)
func flat(rect: Rect2) -> Array: return [rect.position.x, rect.position.y, rect.size.x, rect.size.y]
func display(fit: String, more := {}) -> Dictionary: return Fit.DISPLAY.merged({"fit": fit}, true).merged(more, true)
func _initialize() -> void: call_deferred("run")

func check_core() -> void:
	for fit in Fit.FITS:
		var same := Fit.layout([1280, 720], display(fit))
		check(same.area == Fit.BASE and near(same.rect, [0, 0, 1280, 720]) and near(same.scale, [2.0 / 3.0, 2.0 / 3.0]), "%s keeps the usual shape: %s" % [fit, same])
	var tall := [1440, 1080]
	check(near(Fit.layout(tall, display("Contain")).rect, [0, 135, 1440, 810]), "Bars above and below")
	check(near(Fit.layout([2560, 1080], display("Contain")).rect, [320, 0, 1920, 1080]), "Bars at the sides")
	check(near(Fit.layout(tall, display("Stretch")).scale, [0.75, 1.0]), "Stretch")
	for fit in ["Cover", "Responsive"]: check(near(Fit.layout(tall, display(fit)).area, [1920, 1440]) and near(Fit.layout(tall, display(fit)).rect, [0, 0, 1440, 1080]), fit + " fills the window")
	var wide := Fit.layout([3840, 1080], display("Responsive"))
	check(near(wide.area, [2592, 1080]) and near(wide.rect, [624, 0, 2592, 1080]), "The widest shape: %s" % wide)
	check(near(Fit.layout([1000, 1000], display("Responsive")).rect, [0, 125, 1000, 750]), "The narrowest shape")
	check(near(Fit.layout([3840, 1080], display("Cover")).area, [3840, 1080]), "Cover has no limit")
	var cover := Fit.pictures([1920, 1440], "Cover")
	check(near([cover.scale] + cover.position + cover.size, [4.0 / 3.0, -320, 0, 1920, 1080]), "Cover cuts the sides: %s" % cover)
	var follow := Fit.pictures([1920, 1440], "Responsive")
	check(near([follow.scale] + follow.position + follow.size, [4.0 / 3.0, 0, 0, 1440, 1080]), "Responsive has the full height: %s" % follow)
	check(near(Fit.pictures([2560, 1080], "Responsive").size, [2560, 1080]), "And the full width")
	var more := Fit.pictures([1920, 1440], "Responsive", Fit.BASE, "Show More")
	check(near([more.scale] + more.position + more.size, [1, 0, 180, 1920, 1080]), "Show More keeps the size, in the middle: %s" % more)
	more = Fit.pictures([1920, 1440], "Responsive", Fit.BASE, "Show More", true)
	check(near([more.scale] + more.position + more.size, [1, 0, 0, 1920, 1440]), "A background fills the taller screen: %s" % more)
	for area in [[1920, 1080], [2560, 1080]]:
		for whole in [false, true]:
			more = Fit.pictures(area, "Responsive", Fit.BASE, "Show More", whole)
			check(near([more.scale] + more.position + more.size, [1, 0, 0] + area), "No other shape changes: %s" % more)
	check(Fit.pictures([1920, 1440], "Cover", Fit.BASE, "Show More") == cover, "Only with Responsive")
	var window := [240, 780, 1440, 260]
	check(near(Fit.moved(window, [2560, 1080]), [560, 780, 1440, 260]) and near(Fit.moved(window, [1920, 1440]), [240, 1140, 1440, 260]), "The text window stays below in the middle")
	check(near(Fit.moved([40, 30, 200, 80], [2560, 1440]), [40, 30, 200, 80]) and near(Fit.moved([1700, 980, 200, 80], [2560, 1440]), [2340, 1340, 200, 80]), "The nearest corner")
	check(near(Fit.moved([40, 30, 200, 80], [2560, 1440], "bottom_right"), [680, 390, 200, 80]), "A named corner")
	check(near(Fit.moved([0, 0, 1920, 1080], [2560, 1440]), [0, 0, 2560, 1440]) and near(Fit.moved([0, 980, 1920, 100], [2560, 1440]), [0, 1340, 2560, 100]), "What fills the screen goes on doing so")
	check(Fit.anchor([1600, 990, 30, 20], "auto", [window, "auto"]) == [0.5, 1.0] and Fit.anchor([1800, 990, 100, 20], "auto", [window, "auto"]) == [1.0, 1.0], "What lies on the text window goes with it")
	check(Fit.anchor([0, 0, 10, 10], "text_window", [window, "top_left"]) == [0.0, 0.0], "By name")
	check(near([Fit.texts([1920, 1080], 1.2).scale, Fit.texts([1920, 1080], 1.5, [1440, 260]).scale], [1.2, 4.0 / 3.0]), "A text window never leaves the screen")
	var slider := [1008, 28, 276, 76]
	var row := [1318, 28, 576, 64]
	check(Fit.anchors([slider, row, [40, 30, 240, 76]], ["auto", "auto", "auto"]) == [[1.0, 0.0], [1.0, 0.0], [0.0, 0.0]], "Neighbours stay together")
	check(Fit.anchors([slider, row], ["auto", "top_left"]) == [[0.5, 0.0], [0.0, 0.0]], "Unless a design says otherwise")
	check(Fit.anchors([slider, [0, 0, 1900, 1000]], ["auto", "auto"])[0] == [0.5, 0.0], "A large element does not hold others")
	check(near([Fit.roomy([slider, row], [[1.0, 0.0], [1.0, 0.0]], [1920, 1080], 1.3)], [1.3]), "Together they grow")
	check(Fit.roomy([slider, row], [[0.5, 0.0], [1.0, 0.0]], [1920, 1080], 1.3) < 1.05, "Until they meet")
	check(Fit.roomy([slider], [[0.5, 0.0]], [1920, 1080], 0.8) == 0.8, "Smaller always fits")
	finished += 1

func check_words() -> void:
	var reader := UiScreens.new()
	var read := func(value: Dictionary) -> Dictionary: return reader.resolve({"ui_version": 1, "display": value, "books": [{"book": "A"}], "screens": {"Config": {}}})
	check(read.call({}).display == Fit.DISPLAY, "The usual display: " + reader.error)
	check(read.call({"fit": "Responsive", "ui_scale": 120}).display.ui_scale == 120, reader.error)
	var player := NovelicaPlayer.new()
	var file := NovelicaPlayer.ScreenFile.new()
	check(file.apply(player, '{"ui_version":1,"display":{"pictures":"Show More","bars_image_mode":"Tile","bars_image_tint":"#ffaabb80"}}'), file.error)
	check(player.pictures == "Show More" and NovelicaPlayer.ScreenFile._display(player).get("pictures") == "Show More", "Show More round trip")
	check(NovelicaPlayer.ScreenFile._display(player).get("bars_image_tint") == "#ffaabb80", "RGBA tint round trip")
	check(player.bars_image_mode == "Tile" and NovelicaPlayer.ScreenFile._display(player).get("bars_image_mode") == "Tile", "Tile round trip")
	check(file.apply(player, '{"ui_version":1}'), file.error)
	check(player.bars_image_tint == Color.WHITE and not NovelicaPlayer.ScreenFile._display(player).has("bars_image_tint"), "White stays implicit")
	check(player.pictures == "Zoom" and not NovelicaPlayer.ScreenFile._display(player).has("pictures"), "Zoom stays implicit")
	check(player.bars_image_mode == "Cover" and not NovelicaPlayer.ScreenFile._display(player).has("bars_image_mode"), "Legacy Cover stays implicit")
	player.free()
	for bad in [{"bars_image_tint": "wrong"}, {"bars_image_mode": "Stretch"}, {"fit": "Zoom"}, {"pictures": "All"}, {"ui_scale": 10}, {"narrowest": [2, 1], "widest": [1, 1]}, {"widest": [21]}, {"bars": "dark"}, {"size": 1}, {"size": [0, 1080]}, {"size": [1920]}]:
		read.call(bad)
		check(reader.error.begins_with("display/"), "Reject %s: %s" % [bad, reader.error])
	var style := UiStyle.new()
	var below := UiStyle.standard()
	var write := func(name: String, value: Dictionary) -> Dictionary: return style.read(JSON.stringify({"ui_version": 1, "designs": {name: value}}), below)
	check(write.call("PlaybackButtons1", {"body": {"order": ["next", "pause"]}}).designs.PlaybackButtons1.body.order == ["next", "pause"], style.error)
	for bad in [["PlaybackButtons1", {"body": {"order": ["next", "next"]}}], ["PlaybackButtons1", {"body": {"order": ["menu"]}}], ["PlaybackButtons1", {"next": {"order": ["next"]}}], ["Button1", {"screen": {"reference": "bottom"}}]]:
		write.call(bad[0], bad[1])
		check(not style.error.is_empty(), "Reject %s" % [bad])
	check(UiLayout.sorted({"order": ["next", "pause"]}, ["previous", "restart", "pause", "next"]) == [3, 2, 0, 1], "Those left out follow")
	for frame in UiStyle.ORDERS:
		for part in UiStyle.ORDERS[frame]: check(UiStyle.PARTS[frame].has(part) and UiStyle.ORDERS[frame][part].all(func(item): return UiStyle.PARTS[frame].has(item)), "Known parts of %s.%s" % [frame, part])
	finished += 1

func fixture() -> Book:
	var book := Book.new()
	var section := Section.new()
	section.name = "Scene"
	book.add_child(section)
	book.first_section_id = section.section_id
	var segment := Segment.new()
	section.add_child(segment)
	var block := Block.new()
	block.wait = 5.0
	block.bg_image = ImageTexture.create_from_image(Image.create(192, 108, false, Image.FORMAT_RGBA8))
	var text := Entry.new()
	text.kind = "main_text"
	text.display_name = "Main"
	text.text = "本文"
	text.layer = 20
	var picture := Entry.new()
	picture.kind = "image"
	picture.image = ImageTexture.create_from_image(Image.create(200, 1080, false, Image.FORMAT_RGBA8))
	picture.obj_pos_x = 250.0
	block.objects = [picture, text] as Array[Entry]
	segment.add_child(block)
	root.add_child(book)
	book.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	book.set_process(false)
	return book

func wait_frames(count := 4) -> void:
	for i in count: await process_frame

# In the units of the area.
func on_screen(control: Control) -> Array: return flat(control.get_global_transform_with_canvas() * Rect2(Vector2.ZERO, control.size))

func check_game() -> void:
	var view := View.shared()
	var styles := Styles.standard()
	# Decorations of the design, without a file.
	var parts_was: Dictionary = styles.data.designs.PlaybackButtons1.duplicate(true)
	styles.data.designs.PlaybackButtons1.body.order = ["next", "pause"]
	var book := fixture()
	var ui: Control = book.get_ui_layer().get_node("Root") if book.get_ui_layer() != null else null
	var corner := Press.new()
	var named := Press.new()
	var row := Buttons.new()
	var mark := Mark.new()
	var own := Press.new()
	for item in [[corner, Rect2(1660, 30, 220, 80)], [named, Rect2(100, 400, 220, 80)], [row, Rect2(40, 30, 800, 80)], [mark, Rect2(1600, 990, 30, 20)], [own, Rect2(910, 200, 100, 50)]]:
		item[0].position = item[1].position
		item[0].size = item[1].size
		ui.add_child(item[0])
	var window_place := [[240, 780, 1440, 260], "auto"]
	UiPlaces.put(named, [0.0, 1.0, 0.0, 1.0], Rect2(100, 400, 220, 80), Vector2(1920, 1080))
	UiPlaces.choose(ui, Vector2(1920, 1080), window_place)
	check(UiPlaces.from_of(corner) == "top_right" and UiPlaces.from_of(mark) == "text_window" and UiPlaces.from_of(named) == "bottom_left" and UiPlaces.from_of(row) == "top_left" or UiPlaces.from_of(row) == "auto", "The nearest sides are chosen once: %s" % [[corner, mark, named, row].map(UiPlaces.from_of)])
	check(near(flat(UiPlaces.rect_of(corner, Vector2(1920, 1080))), [1660, 30, 220, 80]), "Nothing moves by it")
	named.design = 2
	UiPlaces.put(own, [0.5, 0.0, 0.5, 0.0], Rect2(910, 200, 100, 50), Vector2(1920, 1080))
	await wait_frames()
	check(row._body._parts() == [Inside.next(row), Inside.pause(row), Inside.previous(row), row._restart], "The design orders its parts")
	check(Inside.next(row).position.x < Inside.pause(row).position.x and Inside.pause(row).position.x < Inside.previous(row).position.x, "And they are placed so")
	check(book.play(), book.last_error)
	var block: Block = book.get_current_section().get_current_segment().get_current_block()
	var main: Control = block.get_object(1)
	check(not view.active and near(on_screen(Inside.content(main).window), [240, 780, 1440, 260]), "Without a game nothing moves")
	var bar: Control = book.get_ui_layer().seek_bar
	for shape in [["Contain", Vector2i(1440, 1080)], ["Cover", Vector2i(1440, 1080)], ["Responsive", Vector2i(1440, 1080)], ["Responsive", Vector2i(2560, 1080)], ["Stretch", Vector2i(1440, 1080)], ["Contain", Vector2i(1920, 1080)]]:
		root.size = shape[1]
		view.start(root, display(shape[0]))
		await wait_frames()
		book.get_ui_layer()._process(0.0)
		var area := root.get_visible_rect().size
		var shown: Array = Fit.layout([shape[1].x, shape[1].y], display(shape[0])).area
		check(near([area.x, area.y], shown) and book.size == area, "%s %s: area %s, Book %s" % [shape[0], shape[1], area, book.size])
		var room := area - Vector2(1920, 1080)
		check(near([Inside.content(main).window.position.x, Inside.content(main).window.position.y], [240 + room.x / 2, 780 + room.y]), "%s: text window %s" % [shape, Inside.content(main).window.position])
		check(near(on_screen(corner), [1660 + room.x, 30, 220, 80]), "%s: upper right %s" % [shape, on_screen(corner)])
		check(near(on_screen(mark), [1600 + room.x / 2, 990 + room.y, 30, 20]), "%s: mark in the text window %s" % [shape, on_screen(mark)])
		check(near(on_screen(bar), [240 + room.x / 2, 756 + room.y, 1440, 24]), "%s: seek bar %s" % [shape, on_screen(bar)])
		check(near(on_screen(named).slice(0, 2), [100, 400 + room.y]), "%s: from the lower left %s" % [shape, on_screen(named)])
		var frame := Fit.pictures([area.x, area.y], shape[0])
		var bg: Control = block.get_node("Bg")
		check(near(flat(Rect2(bg.position, bg.size)) + [bg.scale.x], frame.position + frame.size + [frame.scale]), "%s: background %s" % [shape, bg.get_rect()])
		var picture: Control = block.get_object(0)
		var place: Array = on_screen(picture._output)
		check(absf(place[1] + place[3] - (frame.position[1] + 1080 * frame.scale)) < 0.01, "%s: a picture stands on the lower edge: %s" % [shape, place])
	# A taller screen which shows more of the pictures.
	root.size = Vector2i(1440, 1080)
	view.start(root, display("Responsive", {"pictures": "Show More"}))
	await wait_frames()
	var tall_bg: Control = block.get_node("Bg")
	check(near(flat(tall_bg.get_rect()) + [tall_bg.scale.x], [0, 0, 1920, 1440, 1]), "Show More: background %s" % tall_bg.get_rect())
	var still: Control = block.get_object(0)
	check(near([still.position.x, still.position.y, still.size.x, still.size.y, still.scale.x], [0, 180, 1920, 1080, 1]), "Show More: pictures %s" % still.get_rect())
	view.start(root, display("Contain"))
	root.size = Vector2i(1920, 1080)
	await wait_frames()
	check(own.anchor_left == 0.5 and own.anchor_top == 0.0, "Own Anchors stay")
	# Larger letters.
	var settings := Settings.shared()
	settings.ui_scale = 120.0
	await wait_frames()
	book.get_ui_layer()._process(0.0)
	check(near([main.scale.x], [1.2]) and near([ui.size.x, ui.size.y], [1600, 900]), "UI Scale: %s %s %s" % [main.scale, ui.size, book.get_ui_layer()._bound])
	var window: Rect2 = view.text_window_in(book.size, Rect2(240, 780, 1440, 260), "auto")
	check(near(flat(window), [96, 720, 1728, 312]), "The text window grows from below: %s" % window)
	check(near(on_screen(bar), [96, 720 - 24 * 1.2, 1728, 24 * 1.2]), "The seek bar goes with it: %s" % [on_screen(bar)])
	check(near(on_screen(corner), [1920 - 260 * 1.2, 36, 264, 96]), "Buttons grow from their corner: %s" % [on_screen(corner)])
	var large := Press.new()
	large.size = Vector2(1800, 1000)
	large.position = Vector2(60, 40)
	ui.add_child(large)
	UiPlaces.put(large, [0.5, 0.5, 0.5, 0.5], Rect2(60, 40, 1800, 1000), Vector2(1920, 1080))
	await wait_frames()
	var bound := View.bind(ui).filter(func(item): return item.rect[2] == 1800.0)
	check(bound.size() == 1 and near([view.scale_for(bound, Vector2(1920, 1080))], [1.06]), "A large element holds the scale back: %s" % view.elements)
	large.free()
	check(settings.capture().ui_scale == 120.0, "The choice is saved")
	settings.restore({"ui_scale": 500})
	check(settings.ui_scale == 130.0, "Within its limits")
	settings.reset()
	check(settings.ui_scale == 100.0 and not settings.capture().has("ui_scale"), "Back again")
	await wait_frames()
	check(near(on_screen(corner), [1660, 30, 220, 80]), "The usual size again: %s" % [on_screen(corner)])
	var list := UiScaleSlider.new()
	list.size = Vector2(500, 120)
	root.add_child(list)
	await wait_frames(2)
	list.find_children("*", "HSlider", true, false)[0].value = 110.0
	check(settings.ui_scale == 110.0, "The player chooses in the settings")
	settings.reset()
	list.free()
	# Simulate a saved aspect with no further window resize from the OS.
	var expected := root.content_scale_size
	root.size_changed.disconnect(view._update)
	root.content_scale_size = expected + Vector2i(0, 80)
	root.size_changed.connect(view._update)
	view.refresh_after_resume()
	view.refresh_after_resume()
	await wait_frames()
	check(root.content_scale_size == expected, "Restore layout after resume without a resize")
	# A late change can arrive after the first two frames, without a signal.
	root.size_changed.disconnect(view._update)
	root.content_scale_size = expected + Vector2i(0, 90)
	root.size_changed.connect(view._update)
	await wait_frames(6)
	check(root.content_scale_size == expected, "Repair a late change during resume")
	check([corner, named].map(UiPlaces.stretch_of) == ["", ""], "Neither is stretched")
	for item in [[[0.0, 1.0, 1.0, 1.0], "x"], [[0.0, 0.0, 0.0, 1.0], "y"], [[0.0, 0.0, 1.0, 1.0], "both"]]:
		UiPlaces.take(own, item[0], [0.0, 0.0, 0.0, 0.0])
		check(UiPlaces.stretch_of(own) == item[1], "Stretched %s: %s" % [item[1], UiPlaces.stretch_of(own)])
	if DisplayServer.get_name() != "headless": await check_bars(view, block)
	styles.data.designs.PlaybackButtons1 = parts_was
	book.free()
	finished += 1

# What the player sees: bars beside the game, and the game between them.
func check_bars(view: RefCounted, block: Block) -> void:
	root.size = Vector2i(1200, 400)
	view.start(root, display("Contain", {"bars": "#ff0000"}))
	await wait_frames(6)
	await RenderingServer.frame_post_draw
	# In Compatibility one viewport has both, and its picture of the game counts too.
	check(view._bars.size() == (4 if view._around else 6), "Bars only where nothing of the game is: %d" % view._bars.size())
	# Each bar ends with its viewport.
	var views: Array = [view._bars.back()] if view._around else [view._bars[2], view._bars[5]]
	var sides := views.map(func(item): return RenderingServer.texture_2d_get(RenderingServer.viewport_get_texture(item)).get_size())
	check(sides.all(func(size): return size.y == 400 and (size.x == 1200 if view._around else absi(size.x - 244) <= 1)), "Their sizes: %s" % [sides])
	view.start(root, display("Contain"))
	await wait_frames(2)

func run() -> void:
	check_core()
	check_words()
	await check_game()
	check(finished == 3, "Every check ran to its end")
	print("Screen fit checks: %s (%d failures)" % ["PASS" if failures == 0 else "FAIL", failures])
	quit(0 if failures == 0 else 1)
