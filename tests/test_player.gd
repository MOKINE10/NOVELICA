extends SceneTree
# The size of a work, the words for a place, and a player whose screens are nodes.
const Inside = preload("res://tests/helpers/Inside.gd")
const Fit = preload("res://Core/Layout/ScreenFit.gd")
const Place = preload("res://Core/Layout/ScreenPlace.gd")
const UiScreens = preload("res://Core/UI/UiScreens.gd")
const Templates = preload("res://Core/UI/ScreenTemplates.gd")
const UiStyle = preload("res://Core/UI/UiStyle.gd")
const Places = preload("res://Runtime/Godot/UI/UiPlaces.gd")
const Styles = preload("res://Runtime/Godot/UI/UiStyles.gd")
const Player = preload("res://Runtime/Godot/Game/Player.gd")
const Screen = preload("res://Runtime/Godot/Game/Screen.gd")
const ScreenFile = preload("res://Runtime/Godot/Game/ScreenFile.gd")
const View = preload("res://Runtime/Godot/Game/ScreenView.gd")
const ScreenSize = preload("res://addons/novelica_block/ScreenSize.gd")
const ShownAlone = preload("res://Runtime/Godot/UI/ShownAlone.gd")
var failures := 0
var finished := 0
var folder := "/tmp/novelica-player-" + Crypto.new().generate_random_bytes(6).hex_encode()

func check(ok: bool, message: String) -> void:
	if ok: return
	failures += 1
	push_error(message)

func _initialize() -> void: call_deferred("run")

func near(a: Array, b: Array) -> bool: return a.size() == b.size() and range(a.size()).all(func(i): return absf(a[i] - b[i]) < 0.01)

# Where a place lies in a frame: [x, y, width, height].
func where(place: Dictionary, frame: Array) -> Array:
	var sides := Place.read(place)
	return Place.rect(sides.anchor, sides.offset, frame)

func check_places() -> void:
	var button := {"from": "top_right", "distance": [40, 30], "size": [160, 80]}
	check(near(where(button, [1920, 1080]), [1720, 30, 160, 80]) and near(where(button, [1080, 1920]), [880, 30, 160, 80]), "From the upper right")
	var caption := {"from": "bottom", "stretch": "x", "margin": [60, 60], "distance": [0, 40], "size": [0, 120]}
	check(near(where(caption, [1920, 1080]), [60, 920, 1800, 120]) and near(where(caption, [1440, 1080]), [60, 920, 1320, 120]), "Stretched, from below")
	check(near(where({"distance": [100, 20], "from": "center", "size": [200, 100]}, [1920, 1080]), [960, 510, 200, 100]), "From middle to middle")
	check(near(where({"stretch": "both", "margin": [10, 20, 30, 40]}, [1000, 500]), [10, 20, 960, 440]), "Four margins")
	for from in Fit.REFERENCES:
		for stretch in ["", "x", "y", "both"]:
			var anchor := Place.anchor_of(from, stretch)
			var offset := Place.offsets([300.0, 200.0, 400.0, 100.0], anchor, [1920.0, 1080.0])
			var words := Place.write(anchor, offset)
			check(Place.problem(words).is_empty() and near(where(words, [1920, 1080]), [300, 200, 400, 100]), "%s %s keeps its place: %s" % [from, stretch, words])
			var again := Place.read(words)
			check(again.anchor == anchor and near(again.offset, offset), "%s %s reads as written: %s" % [from, stretch, words])
	var third := Place.write([0.3, 0.0, 0.6, 0.0], [1.0, 2.0, 3.0, 4.0])
	check(third.has("anchor") and Place.read(third).anchor == [0.3, 0.0, 0.6, 0.0], "Any other share is kept as it is")
	for bad in [{"from": "middle"}, {"stretch": "z"}, {"margin": [1, 2]}, {"stretch": "x", "margin": [1, 2, 3, 4]}, {"size": [1]}, {"size": [-1, 2]}, {"left": 3}, {"from": "top", "anchor": [0, 0, 0, 0]}, {"from": "text_window", "stretch": "x"}, 3]:
		check(not Place.problem(bad).is_empty(), "Reject %s" % [bad])
	var node := Control.new()
	Places.read(node, {"from": "center", "distance": [0, 0], "size": [100, 50], "rotation": 30.0, "scale": [2, 1], "pivot": [0, 1]})
	check(Places.write(node) == {"from": "center", "distance": [0.0, 0.0], "size": [100.0, 50.0], "rotation": 30.0, "scale": [2.0, 1.0], "pivot": [0.0, 1.0]}, "Turned: %s" % Places.write(node))
	node.free()
	finished += 1

func check_sizes() -> void:
	check(Fit.usual([1920, 1080]) == Fit.DISPLAY, "The usual size has the usual limits: %s" % Fit.usual([1920, 1080]))
	var tall := Fit.usual([1080, 1920])
	check(tall.min_window == [360, 640], "A tall window: %s" % tall)
	for fit in Fit.FITS:
		var shown := Fit.layout([540, 960], tall.merged({"fit": fit}, true))
		check(shown.area == [1080.0, 1920.0] and near(shown.scale, [0.5, 0.5]), "%s shows the whole of it: %s" % [fit, shown])
	check(near(Fit.layout([1920, 1080], tall).rect, [656, 0, 608, 1080]), "Bars beside it: %s" % Fit.layout([1920, 1080], tall))
	var half := Styles.standard(0.5)
	var whole := Styles.standard()
	check(half.data.designs.Button1.button.look.font_size == whole.data.designs.Button1.button.look.font_size * 0.5, "A smaller work has smaller letters")
	check(Styles.factor_of(Vector2(1080, 1920)) == 1.0 and Styles.factor_of(Vector2(1280, 720)) < 1.0, "By its shorter side")
	finished += 1

func texts() -> Dictionary:
	var result := {"ui_version": 2, "books": [{"book": "BookmarkDemo", "scene": "res://Examples/BookmarkDemoBook.tscn", "title": "話"}], "ending_screen": "Staff", "story_right_click": "Hide Interface", "autosave": false, "dialog": {"yes": "うん"},
		"screens": Templates.new().several(["Startup", "Title", "Load", "Save", "Config", "Menu", "StoryButtons"])}
	result.screens.Title.music = "Audio/BGM1.ogg"
	result.screens.Staff = {"over": true, "elements": [{"name": "Text", "type": "PageText", "place": {}, "settings": {"text": "a", "parts": [{"text": "b"}]}},
		{"name": "G", "type": "Gallery", "place": {}, "settings": {"pictures": [{"label": "x", "on_press": "Open Screen", "screen": "Staff"}]}}, {"name": "E", "type": "Encyclopedia", "place": {}, "settings": {"items": [{"name": "x"}]}}]}
	return JSON.parse_string(JSON.stringify(result))

func make(data: Dictionary) -> Player:
	DirAccess.make_dir_recursive_absolute(folder)
	var path := folder + "/Screens.json"
	FileAccess.open(path, FileAccess.WRITE).store_string(UiScreens.write(data))
	var player := Player.new()
	player.screens_file = path
	player.save_folder = folder + "/saves"
	player.use_file()
	check(player.problem.is_empty(), "Read: " + player.problem)
	return player

func check_file() -> void:
	var player := make(texts())
	check(player.get_node("Title").music != null and player.get_node("Title/Start") is NovelicaStartButton and player.get_node("Title/Load").needs_bookmark, "The title")
	check(player.get_node("StoryButtons").role == "Story" and player.get_node("Startup/Slides").slides.size() == 1 and player.get_node("Staff/Text").parts[0].text == "b" and player.get_node("Staff/G").pictures[0].screen == "Staff" and player.get_node("Staff/E").items[0].name == "x", "Every kind of entry")
	check(player.story_right_click == "Hide Interface", "The right click")
	var file := ScreenFile.new()
	var written := file.text_of(player, FileAccess.get_file_as_string(player.screens_file))
	check(JSON.parse_string(written).story_right_click == "Hide Interface", "The right click is written")
	check(file.error.is_empty() and file.warnings.is_empty(), "Written: " + file.error)
	var again := make(JSON.parse_string(written))
	check(file.text_of(again) == file.text_of(player), "The same back")
	again.free()
	# A button to a screen which is not there yet does not keep the scene from being saved.
	player.get_node("Title/Load").screen = "Later"
	check(not file.text_of(player).is_empty() and file.warnings.size() == 1 and file.warnings[0].contains("Later"), "Told: %s" % [file.warnings])
	# A mistake in the file changes nothing.
	check(not file.apply(player, '{"ui_version": 1, "screens": {"Title": {"elements": [{"name": "A", "type": "Button", "settings": {"color": 1}}]}}}') and player.has_node("Title/Start") and player.has_node("Staff"), "Nothing is lost: " + file.error)
	player.screen_size = Vector2i(1080, 1920)
	var slide = player.get_node("Startup/Slides").slides[0]
	check(slide.picture_fit == "Contain", "Legacy picture fit")
	slide.picture_fit = "Cover"
	slide.se = load("res://Assets/Audio/Chime.wav")
	slide.se_volume = 42.0
	slide.se_offset = 0.25
	var now := file.export(player)
	var restored := make(now)
	check(restored.get_node("Startup/Slides").slides[0].picture_fit == "Cover", "Restore startup Cover")
	var page = restored.get_node("Startup/Slides").slides[0]
	check(page.se == slide.se and page.se_volume == 42 and page.se_offset == 0.25, "Slide SE round trip")
	check(UiScreens.files(now).any(func(item): return item[1] == "Audio/Chime.wav"), "Slide SE dependency")
	restored.free()
	check(now.display.size == [1080, 1920], "The size is written: %s" % now.display)
	player.get_node("Load").only_godot = PackedStringArray(["a"])
	check(not player.get_node("Load")._get_configuration_warnings().is_empty(), "Told on the screen")
	player.free()
	finished += 1

func check_change() -> void:
	var data := texts()
	data.screens.Title = {"elements": [{"name": "Back", "type": "Box", "place": {"stretch": "both", "margin": [0, 0, 0, 0]}, "settings": {"color": "#000000"}},
		{"name": "Right", "type": "Text", "place": {"from": "top_right", "distance": [40, 30], "size": [400, 80]}, "settings": {"text": "a", "font_size": 40}},
		{"name": "Left", "type": "Text", "place": {"from": "top_left", "distance": [40, 30], "size": [800, 80]}, "settings": {"text": "b"}},
		{"name": "Wide", "type": "Text", "place": {"from": "center", "distance": [0, 0], "size": [1400, 80]}, "settings": {"text": "c"}}]}
	var player := make(data)
	root.add_child(player.get_node("Title").duplicate())
	var twice := ScreenSize.plan(player, Vector2i(3840, 2160))
	check(twice.factor == 2.0 and twice.outside.is_empty() and twice.overlapping.is_empty(), "The same shape: %s" % [twice.outside + twice.overlapping])
	var right: Label = player.get_node("Title/Right")
	var find := func(node: Node, key: String) -> Variant:
		for change in twice.changes:
			if change[0] == node and change[1] == key: return change[2]
		return null
	check(find.call(right, "offset_left") == -880.0 and find.call(right, "offset_bottom") == 220.0 and find.call(right, "theme_override_font_sizes/font_size") == 80, "Everything is twice as large")
	var tall := ScreenSize.plan(player, Vector2i(1080, 1920))
	check(tall.factor == 1.0 and tall.changes.is_empty() and tall.outside.filter(func(item): return item.begins_with("Title")) == ["Title / Wide"] and tall.outside.has("Config / Master") and tall.overlapping == ["Title / Right, Left"], "Another shape: %s %s" % [tall.outside, tall.overlapping])
	check(right.offset_left == -440.0 and player.screen_size == Vector2i(1920, 1080), "Looking changes nothing")
	# Only while editing are the others hidden.
	player.get_node("Menu").visible = false
	ShownAlone.only(player, player.get_node("Title"), player._screens())
	check(player._screens().filter(func(screen): return screen.visible) == [player.get_node("Title")], "One screen at a time")
	ShownAlone.only(player, player.get_node("Load"), player._screens())
	check(player._screens().filter(func(screen): return screen.visible) == [player.get_node("Load")], "Then another")
	ShownAlone.restore(player)
	check(player._screens().filter(func(screen): return not screen.visible) == [player.get_node("Menu")], "As the author has left it")
	player.free()
	finished += 1

func wait_frames(count := 6) -> void:
	for i in count: await process_frame

# A tall game around a Book which is drawn for a wide screen.
func check_game() -> void:
	var data := texts()
	data.display = {"size": [1080, 1920]}
	data.screens.erase("Startup")
	data.transition = 0.0
	var player := make(data)
	var bridge := preload("res://Runtime/Godot/Game/GameData.gd").new()
	bridge.enabled = true
	bridge.player_variables = PackedStringArray(["count"])
	player.add_child(bridge)
	var records := []
	bridge.event_ready.connect(func(record): records.append(record))
	root.size = Vector2i(540, 960)
	root.add_child(player)
	await wait_frames(20)
	check(player.current_screen() == "Title" and player.get_node("Title").get_child(0).size == Vector2(1080, 1920), "The screens have the size of the game: %s" % player.get_node("Title").get_child(0).size)
	player.shared.merge({"count": 3, "email": "private"})
	check(bridge.snapshot().player_variables == {"count": 3}, "Selected Player data only")
	player.new_game()
	for i in 200:
		if player.in_story() and not Inside.busy(player): break
		await process_frame
	check(player.in_story(), "The story begins")
	if player.in_story():
		await wait_frames()
		check(player.book.size.is_equal_approx(Vector2(1920, 1080)) and is_equal_approx(player._story.scale.x, 1080.0 / 1920.0) and absf(player._story.position.y - (1920.0 - 607.5) / 2.0) < 1.0, "The Book is fitted: %s %s %s" % [player.book.size, player._story.scale, player._story.position])
		check(records.any(func(record): return record.event == "block_started"), "Attached before the first Block")
		check(bridge.snapshot().book_id == player.book.book_id, "Follow the Player's active Book")
		var bar: Control = player.book.get_ui_layer().seek_bar
		var shown := bar.get_global_transform_with_canvas() * Rect2(Vector2.ZERO, bar.size)
		check(absf(shown.position.x - 240.0 * 0.5625) < 1.0 and shown.position.y > 656.0 and shown.end.y < 1264.0, "And its buttons with it: %s" % shown)
	player.free()
	await wait_frames(2)
	root.size = Vector2i(1920, 1080)
	View.shared().start(root, Fit.DISPLAY)
	finished += 1

func remove(path: String) -> void:
	for name in DirAccess.get_files_at(path): DirAccess.remove_absolute(path.path_join(name))
	for name in DirAccess.get_directories_at(path): remove(path.path_join(name))
	DirAccess.remove_absolute(path)

func run() -> void:
	check_places()
	check_sizes()
	check_file()
	check_change()
	await check_game()
	check(finished == 5, "Every check ran to its end")
	if DirAccess.dir_exists_absolute(folder): remove(folder)
	print("Player ", "PASS" if failures == 0 else "FAIL")
	quit(0 if failures == 0 else 1)
