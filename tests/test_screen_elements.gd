extends "res://tests/test_screens.gd"
# Screens whose elements the author has placed, and what is new for them.
const UiFile = preload("res://Core/UI/UiFile.gd")
const UiActions = preload("res://Core/UI/UiActions.gd")
const Motion = preload("res://Core/UI/UiMotion.gd")
const Texts = preload("res://Core/UI/ScreenTexts.gd")
const UiStyle = preload("res://Core/UI/UiStyle.gd")
const ScreenElements = preload("res://Runtime/Godot/Game/ScreenElements.gd")
const Player = preload("res://Runtime/Godot/Game/Player.gd")
const Place = preload("res://Core/Layout/ScreenPlace.gd")
const ONE := '"books": [{"book": "A"}]'

func run() -> void:
	check_rules()
	check_templates()
	check_layout_scene()
	await check_screens()
	print("Screen elements ", "PASS" if failures == 0 else "FAIL")
	quit(0 if failures == 0 else 1)

func with_elements(elements: Array, screen := "Title", more := "") -> Dictionary:
	return plan(ONE + ', "screens": {"%s": {"elements": %s}}%s' % [screen, JSON.stringify(elements), more])

func button(name: String, actions: Array, settings := {}, place := [100, 100, 400, 180]) -> Dictionary:
	return {"name": name, "type": "Button", "place": {"offset": place}, "settings": {"text": name}.merged(settings), "actions": actions}

func check_rules() -> void:
	var good := [button("Go", [{"do": "NewGame", "music_fade": 1.5, "transition": 0}]), {"name": "Glow", "type": "Effect", "settings": {"appear": 1.0}, "children": [button("In", [{"do": "Open", "target": "Speed"}])]}, {"name": "Speed", "type": "Panel", "children": [{"name": "S", "type": "SpeedSlider"}]}]
	with_elements(good)
	check(last.is_empty(), "Elements: " + last)
	for bad in [[{"name": "A", "type": "SeekBar"}], [{"name": "A", "type": "Choice"}], [{"name": "A", "type": "Form"}], [button("A", [{"do": "Close", "target": "Nowhere"}])], [button("A", [{"do": "GoTo", "place": "x"}])],
			[button("A", [{"do": "SetVariable", "variable": "a", "expression": "1"}])], [button("A", [{"do": "Submit"}])], [button("A", [{"do": "NextPage"}])], [button("A", []), button("A", [])]]:
		with_elements(bad)
		check(not last.is_empty(), "Reject %s" % [bad])
	check(UiActions.validate([{"do": "Submit"}]).is_empty() and UiActions.validate([{"do": "NextPage"}, {"do": "PreviousPage"}]).is_empty(), "Submit collects without a value")
	check(not UiActions.validate([{"do": "NewGame", "music_fade": "a"}]).is_empty(), "Seconds")
	# The files in the elements, and the texts.
	var data := with_elements([{"name": "P", "type": "Image", "settings": {"image": "Img/a.png"}}, button("B", [{"do": "OpenLink", "link": "https://a.b"}], {"press_sound": "Audio/a.wav"}), {"name": "V", "type": "SpeedSlider", "settings": {"icons": ["Img/b.png", "Img/c.png"], "names": ["おそい", "はやい"]}}])
	check(Screens.files(data).map(func(item): return item[1]) == ["Img/a.png", "Audio/a.wav", "Img/b.png", "Img/c.png"], "Files: %s" % [Screens.files(data)])
	var texts := []
	for item in Texts.items(data): texts.append(item.source)
	check(texts.has("B") and texts.has("おそい") and texts.has("はやい") and texts.has(Texts.LEAVE), "Texts: %s" % [texts])
	# Times.
	check(Motion.appear(0.5, 1.0, 1.0) == 0.0 and Motion.appear(1.5, 1.0, 1.0) == 0.5 and Motion.appear(1.0, 0.0, 1.0) == 1.0 and Motion.appear(0.0, 0.0, 0.0) == 1.0, "Appear")
	check(is_equal_approx(Motion.pulse(0.0, 1.0, 0.4, 2.0), 1.0) and is_equal_approx(Motion.pulse(1.0, 1.0, 0.4, 2.0), 0.4) and is_equal_approx(Motion.pulse(2.0, 1.0, 0.4, 2.0), 1.0), "Pulse")
	# The style.
	var style := UiStyle.new()
	for ok in ['"Button1": {"button": {"look": {"outline": 2, "outline_color": "#000000"}}}', '"Slider1": {"slider": {"look": {"knob_offset": -8}}}', '"PlaybackButtons1": {"pause": {"paused_design": 2}}', '"SeekBar1": {"preview": {"corner": [20, 20]}, "frame": {"look": {"padding": 6}}}', '"Toggle1": {"option": {"mark_images": ["a.png", ""], "mark_size": 40}}']:
		style.read('{"ui_version": 1, "designs": {%s}}' % ok, UiStyle.standard())
		check(style.error.is_empty(), "Accept %s: %s" % [ok, style.error])
	for bad in ['"Button1": {"button": {"look": {"knob_offset": 2}}}', '"Slider1": {"slider": {"look": {"outline": 2}}}', '"PlaybackButtons1": {"next": {"paused_design": 2}}', '"PlaybackButtons1": {"pause": {"paused_design": 9}}', '"SeekBar1": {"frame": {"corner": [2, 2]}}', '"Button1": {"button": {"mark_images": ["", ""]}}', '"Toggle1": {"option": {"mark_images": [""]}}']:
		style.read('{"ui_version": 1, "designs": {%s}}' % bad, UiStyle.standard())
		check(not style.error.is_empty(), "Reject " + bad)

func check_templates() -> void:
	for size in [[1920.0, 1080.0], [1080.0, 1920.0], [1440.0, 1080.0], [1280.0, 720.0]]:
		var templates := Templates.new()
		templates.size = size
		var made := templates.several(Templates.KINDS.keys())
		var reader := Screens.new()
		reader.resolve(JSON.parse_string(JSON.stringify({"ui_version": 1, "display": {"size": size}, "screens": made})))
		check(reader.error.is_empty() and reader.warnings.is_empty(), "Every template: %s %s" % [reader.error, reader.warnings])
		for name in made:
			var built := ScreenElements.new()
			built.build(JSON.parse_string(JSON.stringify(made[name].elements)))
			check(built.error.is_empty() and built.get_child_count() == made[name].elements.size(), "%s can be built: %s" % [name, built.error])
			built.free()
			for item in made[name].elements:
				var sides: Dictionary = Place.read(item.place)
				var rect: Array = Place.rect(sides.anchor, sides.offset, size)
				check(rect[0] >= -0.01 and rect[1] >= -0.01 and rect[0] + rect[2] <= size[0] + 0.01 and rect[1] + rect[3] <= size[1] + 0.01, "%s/%s has room on %s: %s" % [name, item.name, size, rect])
	var few := Templates.new()
	check(buttons(few.make("Title")) == ["Start", "Quit"] and buttons(few.make("Menu")) == ["Back", "Title"], "Only buttons which lead somewhere")
	few.screens = ["Books", "Config"]
	check(buttons(few.make("Title")) == ["Start", "Config", "Quit"] and few.make("Title").elements[2].actions == [{"do": "Open", "target": "Books"}], "To the screens which are there")

# What is placed on the nodes is what the file says, and the other way round.
func check_layout_scene() -> void:
	DirAccess.make_dir_recursive_absolute(folder)
	var path := folder + "/Layout.json"
	var elements := [{"name": "Title", "type": "Text", "place": {"offset": [100, 50, 900, 200]}, "settings": {"text": "題", "outline": 2.5, "outline_color": "#102030"}}, button("Go", [{"do": "NewGame"}])]
	FileAccess.open(path, FileAccess.WRITE).store_string(Screens.write({"ui_version": 1, "books": [{"book": "A", "scene": "res://Examples/BookmarkDemoBook.tscn"}], "screens": {"Title": {"elements": elements}, "Config": {}}}))
	var player := Player.new()
	player.screens_file = path
	player.use_file()
	var title: Node = player.get_node("Title")
	check(player.problem.is_empty() and title.get_child_count() == 2 and title.get_node("Go").owner == player, "Elements become nodes: " + player.problem)
	var label: Label = title.get_node("Title")
	check(label.get_theme_constant("outline_size") == 10 and label.get_theme_color("font_outline_color").is_equal_approx(Color("#102030")), "Outline")
	# A file written by hand gets the usual form once.
	check(player.save_file().is_empty(), "Saved without a change")
	var before := FileAccess.get_file_as_string(path)
	check(player.save_file().is_empty() and FileAccess.get_file_as_string(path) == before, "Then nothing changes by saving")
	label.offset_left += 20
	label.offset_right += 20
	check(player.save_file().is_empty(), "Saved")
	var now: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
	check(now.screens.Title.elements[0].place == {"from": "top_left", "distance": [120.0, 50.0], "size": [800.0, 150.0]} and now.screens.has("Config") and now.screens.Title.elements[0].settings.outline == 2.5, "Moved: %s" % [now.screens.Title.elements[0]])
	# What Screens.json has no word for is named, and the rest is still saved.
	var own := Tree.new()
	own.name = "Own"
	title.add_child(own)
	player.get_node("Config").over = true
	check(player.save_file().is_empty() and title.only_godot == PackedStringArray(["Own"]), "Named: %s" % title.only_godot)
	now = JSON.parse_string(FileAccess.get_file_as_string(path))
	check(now.screens.Config.over and now.screens.Title.elements[2].type == "Custom", "The other screens are saved")
	# A change from outside is never overwritten.
	var outside := FileAccess.get_file_as_string(path).replace("\"over\": true", "\"over\": false, \"music_volume\": 50")
	FileAccess.open(path, FileAccess.WRITE).store_string(outside)
	check(player.save_file().contains("outside") and player.conflict and FileAccess.get_file_as_string(path) == outside, "A change from outside stays")
	player.use_file()
	check(player.get_node("Config").music_volume == 50.0 and title.get_node("Own") == own and not player.conflict and player.save_file().is_empty(), "Taken over, with the nodes of Godot")
	player.free()

func wait_until(what: Callable, message: String) -> void:
	for i in 400:
		if what.call(): return
		await process_frame
	check(false, "Never came: " + message)

func check_screens() -> void:
	var title := [button("Go", [{"do": "NewGame", "music_fade": 0.2, "transition": 0.0}]), button("Config", [{"do": "Open", "target": "Config"}], {}, [100, 300, 400, 380]),
		{"name": "Edge", "type": "Button", "place": {"offset": [0, 0, 1920, 40]}, "settings": {"area": true}, "actions": [{"do": "Open", "target": "Speed"}]},
		{"name": "Glow", "type": "Effect", "settings": {"appear": 0.2, "delay": 0.1, "pulse_from": 1.0, "pulse_to": 1.0}, "children": [{"name": "T", "type": "Text", "place": {"offset": [900, 500, 1200, 600]}, "settings": {"text": "a"}}]},
		{"name": "Speed", "type": "Panel", "place": {"offset": [400, 50, 1500, 250]}, "settings": {"close_after": 0.3, "duration": 0.0}, "children": [{"name": "S", "type": "SpeedSlider", "place": {"offset": [20, 20, 900, 120]}, "settings": {"icons": ["UI/Face1.svg", "UI/Face2.svg", "UI/Face3.svg"], "knob_icon": true, "name_place": "Knob"}}]}]
	var game = open(Screens.write({"ui_version": 1, "books": [{"book": "BookmarkDemo", "scene": "res://Examples/BookmarkDemoBook.tscn"}], "screens": {"Title": {"music": "Audio/BGM1.ogg", "elements": title}, "Menu": {"over": true}, "Config": {"over": true, "elements": [button("Back", [{"do": "Back"}])]}}}))
	await settle(game)
	check(game.current_screen() == "Title" and game.get_node("Title").get_child_count() == 5, "The elements are the title")
	var glow: Node = find(game, "Title", "Glow")
	check(glow.modulate.a == 1.0, "The color of the node stays")
	await wait_until(func(): return glow.strength() == 1.0, "Appeared")
	# Another screen lies over it.
	press(game, "Title", "Config")
	await settle(game)
	check(game.current_screen() == "Config" and game.get_node("Title").visible and game.get_node("Title").process_mode == Node.PROCESS_MODE_DISABLED, "The title is seen behind")
	check(game.get_node("Config").layer > game.get_node("Title").layer and game.get_node("Title/Go").mouse_behavior_recursive == Control.MOUSE_BEHAVIOR_DISABLED, "Without taking input")
	game.back()
	await settle(game)
	check(game.current_screen() == "Title" and game.get_node("Title").process_mode == Node.PROCESS_MODE_INHERIT and game.get_node("Title/Go").mouse_behavior_recursive == Control.MOUSE_BEHAVIOR_INHERITED, "Back again")
	# A Panel of the screen closes by itself.
	var panel: Node = find(game, "Title", "Speed")
	check(not panel.is_open(), "Closed at first")
	press(game, "Title", "Edge")
	check(panel.is_open(), "The invisible button opens it")
	var slider: Node = panel.get_node("S")
	await process_frame
	await process_frame
	check(slider._knob != null and slider._knob.texture != null and slider._slider.get_theme_icon("grabber").get_width() == int(slider._knob.size.x), "The picture is the knob")
	var place: float = slider._knob.position.x
	slider._slider.value += 1
	check(slider._knob.position.x > place and absf(slider._readout.position.x + slider._readout.size.x * 0.5 - slider._knob.position.x - slider._knob.size.x * 0.5) < 1.0, "The name goes with it")
	slider._slider.value -= 1
	await wait_until(func(): return not panel.is_open(), "Closes by itself")
	# The music fades before the story begins.
	check(game._music.playing, "Music of the title")
	press(game, "Title", "Go")
	await process_frame
	check(not game.in_story() and game._busy, "Waits for the music")
	await settle(game)
	check(game.in_story() and not game._music.playing, "Then the story")
	game.open_screen("Menu")
	await settle(game)
	check(game.current_screen() == "Menu" and game.get_node("Menu").over, "The menu over the story")
	game.free()
	await process_frame
