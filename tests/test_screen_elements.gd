extends "res://tests/test_screens.gd"
# Screens whose elements the author has placed, and what is new for them.
const UiFile = preload("res://Core/UI/UiFile.gd")
const UiActions = preload("res://Core/UI/UiActions.gd")
const Motion = preload("res://Core/UI/UiMotion.gd")
const Texts = preload("res://Core/UI/ScreenTexts.gd")
const UiStyle = preload("res://Core/UI/UiStyle.gd")
const ScreenElements = preload("res://Runtime/Godot/Game/ScreenElements.gd")
const Layout = preload("res://addons/novelica_block/ScreenLayout.gd")
const ONE := '"books": [{"book": "A"}]'

func run() -> void:
	check_rules()
	check_starter()
	check_layout_scene()
	await check_screens()
	print("Screen elements ", "PASS" if failures == 0 else "FAIL")
	quit(0 if failures == 0 else 1)

func with_elements(elements: Array, screen := "Title", more := "") -> Dictionary:
	return plan(ONE + ', "screens": {"%s": {"elements": %s}}%s' % [screen, JSON.stringify(elements), more])

func button(name: String, actions: Array, settings := {}, place := [100, 100, 400, 180]) -> Dictionary:
	return {"name": name, "type": "Button", "place": {"offset": place}, "settings": {"text": name}.merged(settings), "actions": actions}

func check_rules() -> void:
	check(plan(ONE).screens.Title.elements == [] and not plan(ONE).screens.Menu.over, "The frames stay without elements")
	var good := [button("Go", [{"do": "NewGame", "music_fade": 1.5, "transition": 0}]), {"name": "Glow", "type": "Effect", "settings": {"appear": 1.0}, "children": [button("In", [{"do": "Open", "target": "Speed"}])]}, {"name": "Speed", "type": "Panel", "children": [{"name": "S", "type": "SpeedSlider"}]}]
	with_elements(good)
	check(last.is_empty(), "Elements: " + last)
	for bad in [[{"name": "A", "type": "SeekBar"}], [{"name": "A", "type": "Choice"}], [{"name": "A", "type": "Form"}], [button("A", [{"do": "Open", "target": "Nowhere"}])], [button("A", [{"do": "Close", "target": "Nowhere"}])], [button("A", [{"do": "GoTo", "place": "x"}])],
			[button("A", [{"do": "SetVariable", "variable": "a", "expression": "1"}])], [button("A", [{"do": "Submit"}])], [button("A", [{"do": "NextPage"}])], [button("A", []), button("A", [])]]:
		with_elements(bad)
		check(not last.is_empty(), "Reject %s" % [bad])
	for screen in ["Startup", "Gallery", "Encyclopedia"]:
		plan(ONE + ', "screens": {"%s": {"elements": []}}' % screen)
		check(not last.is_empty(), "No elements on " + screen)
	plan(ONE + ', "screens": {"Title": {"over": true}}')
	check(not last.is_empty(), "Nothing lies below the title")
	check(plan(ONE + ', "pages": [{"name": "P", "over": true, "elements": [%s]}]' % JSON.stringify(button("A", [{"do": "Back"}]))).screens.P.over and last.is_empty(), "A page: " + last)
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

func check_starter() -> void:
	var data := plan('"books": [{"book": "A"}, {"book": "B"}], "pages": [{"name": "Staff", "text": "a"}], "screens": {"Load": {}, "Save": {}, "Config": {}, "Books": {}, "Loading": {}}')
	for name in Screens.FREE + ["Staff"]:
		var file := UiFile.new()
		var starter: Array = JSON.parse_string(JSON.stringify(Screens.starter(name, data)))
		file.check_screen(starter, name, data.screens.keys())
		check(file.error.is_empty() and not starter.is_empty(), "A beginning for %s: %s" % [name, file.error])
		var built := ScreenElements.new()
		built.build(starter)
		check(built.error.is_empty(), "%s can be built: %s" % [name, built.error])
		built.free()

func check_layout_scene() -> void:
	DirAccess.make_dir_recursive_absolute(folder)
	var path := folder + "/Layout.json"
	var elements := [{"name": "Title", "type": "Text", "place": {"offset": [100, 50, 900, 200]}, "settings": {"text": "題", "outline": 2.5, "outline_color": "#102030"}}, button("Go", [{"do": "NewGame"}])]
	FileAccess.open(path, FileAccess.WRITE).store_string(Screens.write({"ui_version": 1, "books": [{"book": "A", "scene": "res://Examples/BookmarkDemoBook.tscn"}], "screens": {"Title": {"elements": elements}, "Config": {}}}))
	var scene := Layout.create("Title", path)
	root.add_child(scene)
	check(scene.problem.is_empty() and scene.get_child_count() == 2 and scene.get_node("Go").owner == scene, "Elements become nodes: " + scene.problem)
	var label: Label = scene.get_node("Title")
	check(label.get_theme_constant("outline_size") == 10 and label.get_theme_color("font_outline_color").is_equal_approx(Color("#102030")), "Outline")
	# A file written by hand gets the usual form once.
	check(scene.save_file().is_empty(), "Saved without a change")
	var before := FileAccess.get_file_as_string(path)
	check(scene.save_file().is_empty() and FileAccess.get_file_as_string(path) == before, "Then nothing changes by saving")
	label.position.x += 20
	check(scene.save_file().is_empty(), "Saved")
	var now: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
	check(now.screens.Title.elements[0].place.offset == [120.0, 50.0, 920.0, 200.0] and now.screens.has("Config") and now.screens.Title.elements[0].settings.outline == 2.5, "Moved: %s" % [now.screens.Title.elements[0]])
	before = FileAccess.get_file_as_string(path)
	scene.add_child(Tree.new())
	check(not scene.save_file().is_empty() and FileAccess.get_file_as_string(path) == before, "Unknown nodes are not lost silently")
	scene.free()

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
	var game = open(Screens.write({"ui_version": 1, "books": [{"book": "BookmarkDemo", "scene": "res://Examples/BookmarkDemoBook.tscn"}], "screens": {"Title": {"music": "Audio/BGM1.ogg", "elements": title}, "Menu": {"over": true}, "Config": {"over": true}}}))
	await settle(game)
	check(game.current_screen() == "Title" and game.get_node("Title/Contents/Elements").get_child_count() == 5, "The elements are the title")
	var glow: Node = find(game, "Title", "Glow")
	check(glow.modulate.a == 1.0, "The color of the node stays")
	await wait_until(func(): return glow.strength() == 1.0, "Appeared")
	# Another screen lies over it.
	press(game, "Title", "Config")
	await settle(game)
	check(game.current_screen() == "Config" and game.get_node("Title").visible and game.get_node("Title").process_mode == Node.PROCESS_MODE_DISABLED, "The title is seen behind")
	check(game.get_node("Config").layer > game.get_node("Title").layer and game.get_node("Title/Contents").mouse_behavior_recursive == Control.MOUSE_BEHAVIOR_DISABLED, "Without taking input")
	game.back()
	await settle(game)
	check(game.current_screen() == "Title" and game.get_node("Title").process_mode == Node.PROCESS_MODE_INHERIT and game.get_node("Title/Contents").mouse_behavior_recursive == Control.MOUSE_BEHAVIOR_INHERITED, "Back again")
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
