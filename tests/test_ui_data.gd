extends "res://tests/test_choice.gd"
# The look, the placement and the elements of a UI as data in Assets.
const Style = preload("res://Core/UI/UiStyle.gd")
const Layout = preload("res://Core/UI/UiLayout.gd")
const PressButton = preload("res://Runtime/Godot/UI/Kit/PressButton.gd")
const File = preload("res://Core/UI/UiFile.gd")
const Styles = preload("res://Runtime/Godot/UI/UiStyles.gd")
const Elements = preload("res://Runtime/Godot/UI/UiElements.gd")
const FOLDER := "user://ui_data_test"

func run() -> void:
	check_layout()
	check_style()
	check_file()
	check_standard()
	await check_parts()
	await check_elements()
	check_books()
	for file in DirAccess.get_files_at(FOLDER): DirAccess.remove_absolute(FOLDER.path_join(file))
	DirAccess.remove_absolute(FOLDER)
	print("UI data ", "PASS" if failures == 0 else "FAIL")
	quit(0 if failures == 0 else 1)

func check_layout() -> void:
	var two := [{"min": [100.0, 40.0], "grow": 1}, {"min": [50.0, 60.0], "grow": 3}]
	check(Layout.minimum({"direction": "row", "gap": 10, "padding": [1, 2, 3, 4]}, two) == [164.0, 66.0], "Minimum of a row")
	check(Layout.minimum({"direction": "column", "gap": 10}, two) == [100.0, 110.0], "Minimum of a column")
	check(Layout.arrange({"direction": "row", "gap": 10}, two, [810.0, 100.0]) == [[0.0, 0.0, 200.0, 100.0], [210.0, 0.0, 600.0, 100.0]], "Shares of a row")
	check(Layout.arrange({"direction": "row", "gap": 10}, two, [250.0, 100.0])[0][2] == 100.0, "A share is never below the minimum")
	check(Layout.arrange({"direction": "row", "align": ["center", "end"]}, two, [250.0, 100.0]) == [[50.0, 60.0, 100.0, 40.0], [150.0, 40.0, 50.0, 60.0]], "Aligned row")
	check(Layout.arrange({"direction": "row", "gap": 10, "padding": [20, 5, 30, 15], "align": ["end", "center"]}, two, [300.0, 120.0]) == [[110.0, 35.0, 100.0, 40.0], [220.0, 25.0, 50.0, 60.0]], "Items stay inside the padding: %s" % [Layout.arrange({"direction": "row", "gap": 10, "padding": [20, 5, 30, 15], "align": ["end", "center"]}, two, [300.0, 120.0])])
	var five := range(5).map(func(_i): return {"min": [10.0, 20.0]})
	var grid := Layout.arrange({"direction": "grid", "columns": 3, "gap": [6, 4], "align": ["center", "start"]}, five, [312.0, 100.0])
	check(grid[0] == [0.0, 0.0, 100.0, 20.0] and grid[3] == [53.0, 24.0, 100.0, 20.0], "Centered last row of a grid")
	check(Layout.minimum({"direction": "grid", "columns": 3, "gap": [6, 4]}, five) == [42.0, 44.0], "Minimum of a grid")
	check(Layout.arrange({"direction": "grid", "columns": 3}, [], [10.0, 10.0]) == [] and Layout.minimum({}, []) == [0.0, 0.0], "Nothing to place")

func style(text: String) -> String:
	var reader := Style.new()
	reader.read(text, Styles.standard().data)
	return reader.error

func check_style() -> void:
	var standard: Dictionary = Styles.standard().data
	var reader := Style.new()
	var own := reader.read('{"ui_version": 1, "designs": {"Choice1": {"options": {"gap": 9}, "option": {"look": {"font_size": 20, "normal": {"radius": 40}}}}, "Button1": {"button": {"look": {"normal": {"image": "UI/a.png"}}}}}}', standard)
	check(reader.error.is_empty(), "Reads a style: " + reader.error)
	var option: Dictionary = own.designs.Choice1.option
	check(option.look.font_size == 20.0 and option.look.normal.radius == 40.0 and option.look.normal.color == standard.designs.Choice1.option.look.normal.color, "A look keeps what it does not change")
	check(own.designs.Choice1.options == {"direction": "column", "columns": 2.0, "gap": 9.0} and option.size == [720.0, 96.0], "A design keeps what it does not change")
	check(standard.designs.Choice1.options.gap == 24.0 and own.designs.Choice2 == standard.designs.Choice2, "The standard style and the other designs stay")
	check(not Style.merged(own.designs.Button1.button.look, {"normal": {"color": "#ffffff"}}).normal.has("image"), "A color replaces a picture")
	check(JSON.parse_string(Style.write(standard)) == JSON.parse_string(JSON.stringify(standard)), "Writes a style")
	check(Style.frame_of("Button4") == "Button" and Style.frame_of("Button5").is_empty() and Style.frame_of("Choice3").is_empty() and Style.frame_of("Choice").is_empty(), "Four small and two large designs")
	var placed := Style.placed(standard.designs.Toggle1, true, {})
	check(placed.option.min_size == [360.0, 88.0] and placed.option.align_self == "center", "The design decides the size")
	check(Style.placed(standard.designs.Toggle1, false, standard.fit_node.Toggle).option.grow == 1.0, "Fit Node shares the place")
	for bad in ["", "[]", "{}", '{"ui_version": 2}', '{"ui_version": 1, "color": {}}', '{"ui_version": 1, "designs": {"Mine1": {}}}', '{"ui_version": 1, "designs": {"Choice3": {}}}', '{"ui_version": 1, "fit_node": {"Mine": {}}}']:
		check(not style(bad).is_empty(), "Reject style: " + bad)
	for bad in ['"card": {}', '"option": {"width": 1}', '"options": {"direction": "left"}', '"options": {"columns": 0}', '"options": {"look": {}}', '"option": {"design": 2}', '"option": {"marks": ["a", "b"]}', '"option": {"size": 5}',
			'"option": {"look": {"normal": {"color": "blau!"}}}', '"option": {"look": {"on": {}}}', '"option": {"look": {"size": 1}}', '"option": {"look": {"padding": [1, 2]}}']:
		check(not style('{"ui_version": 1, "designs": {"Choice1": {%s}}}' % bad).is_empty(), "Reject part: " + bad)

func check_file() -> void:
	var seek := '{"name": "SeekBar", "type": "SeekBar"}'
	var reader := File.new()
	var read := func(more: String) -> String:
		reader.read('{"ui_version": 1, "elements": [%s%s]}' % [seek, more])
		return reader.error
	check(read.call("").is_empty() and read.call(', {"name": "A", "type": "Group", "children": [{"name": "B", "type": "Choice"}]}').is_empty(), "Reads elements: " + reader.error)
	for bad in [', {"name": "A"}', ', {"name": "A", "type": "Window"}', ", " + seek, ', {"name": "A/B", "type": "Group"}', ', {"name": "A", "type": "Choice", "children": [{}]}',
			', {"name": "A", "type": "Text", "place": {"anchor": [0, 0]}}', ', {"name": "A", "type": "Choice", "layout": {}}', ', {"name": "A", "type": "Button", "events": {"pressed": [{"do": "Explode"}]}}', ', {"name": "A", "type": "Text", "size": 1}']:
		check(not read.call(bad).is_empty(), "Reject element: " + bad)
	reader.read('{"ui_version": 1, "elements": []}')
	check(reader.error.contains("SeekBar"), "The SeekBar is needed")

# Assets/UI/Style.json says the same as what is built in.
func check_standard() -> void:
	check(FileAccess.file_exists(Styles.STANDARD), "The standard style is in Assets")
	var standard: Styles = Styles.standard()
	for name in Style.names():
		var design: Dictionary = standard.data.designs[name]
		var kinds: Dictionary = Style.PARTS[Style.frame_of(name)]
		for part in kinds: check(design.has(part) and (not Style.STATES.has(kinds[part]) or design[part].has("look")), "Complete: %s/%s" % [name, part])
		check(FileAccess.file_exists("res://Designs/%s.tscn" % name), "Scene of " + name)
	check(JSON.parse_string(JSON.stringify(standard.data.fit_node)) == JSON.parse_string(JSON.stringify(Style.FIT_NODE)), "Standard placement in a node")
	# The first design of every frame looks as the kit did before.
	var built_in := Styles.BUILT_IN_THEME
	for former in Styles.FORMER:
		var type: StringName = Styles.FORMER[former]
		if type not in Array(built_in.get_type_list()): continue
		var now := Styles.type_of([former.get_slice(".", 0) + "1", former.get_slice(".", 1)])
		# Cards hold their own texts.
		var card: bool = former.ends_with("card")
		for key in built_in.get_stylebox_list(type):
			var a := built_in.get_stylebox(key, type)
			var b := standard.theme.get_stylebox(key, now)
			var place := "%s/%s" % [type, key]
			if a is StyleBoxFlat:
				check(b is StyleBoxFlat and near(a.bg_color, b.bg_color) and a.border_width_left == b.border_width_left and a.corner_radius_top_left == b.corner_radius_top_left, "Same box: " + place)
				check(a.border_width_left == 0 or near(a.border_color, b.border_color), "Same border: " + place)
				for side in 4: check(card or a.get_margin(side) == b.get_margin(side), "Same margin: " + place)
		for key in built_in.get_color_list(type): check(card or near(built_in.get_color(key, type), standard.theme.get_color(key, now)), "Same color: %s/%s" % [type, key])
		for key in built_in.get_font_size_list(type): check(card or built_in.get_font_size(key, type) == standard.theme.get_font_size(key, now), "Same size: %s/%s" % [type, key])
		for key in built_in.get_font_list(type): check(card or built_in.get_font(key, type) == standard.theme.get_font(key, now), "Same font: %s/%s" % [type, key])

func near(a: Color, b: Color) -> bool:
	return maxf(maxf(absf(a.r - b.r), absf(a.g - b.g)), maxf(absf(a.b - b.b), absf(a.a - b.a))) < 0.004

func store(file: String, text: String) -> void:
	DirAccess.make_dir_recursive_absolute(FOLDER)
	FileAccess.open(FOLDER.path_join(file), FileAccess.WRITE).store_string(text)

func parts(node: Node) -> Array:
	return node.find_children("*", "Button", true, false).filter(func(b): return not b.is_queued_for_deletion())

class Work extends Control:
	var text_data_directory := FOLDER

func check_parts() -> void:
	store("Style.json", '{"ui_version": 1, "designs": {"Choice1": {"options": {"gap": 8}, "option": {"size": [300, 90], "look": {"normal": {"image": "UI/SystemButton.png", "slice": 12}, "text_align": "start"}}}, "Button3": {"button": {"size": [500, 100]}}}}')
	var work := Work.new()
	root.add_child(work)
	var choice := Choice.new()
	choice.options = "a\nb"
	choice.size = Vector2(408, 300)
	work.add_child(choice)
	choice.fade_duration = 0.0
	choice.is_shown = true
	await process_frame
	var buttons := parts(choice)
	check(choice.sizing == "Fit Node" and buttons[0].size == Vector2(200, 300) and buttons[1].position.x == 208.0, "Older parts fill the node in a row")
	check(buttons[0].get_theme_stylebox("normal") is StyleBoxTexture and buttons[0].alignment == HORIZONTAL_ALIGNMENT_LEFT, "The Book draws the options")
	choice.sizing = "Design"
	await process_frame
	await process_frame
	buttons = parts(choice)
	check(buttons[0].size == Vector2(300, 90) and buttons[0].get_global_rect().position == Vector2(54, 56) and buttons[1].get_global_rect().position == Vector2(54, 154), "Design in the middle of the node: " + str(buttons[0].get_global_rect()))
	choice.options = "a\nb\nc\nd\ne"
	await process_frame
	await process_frame
	check(parts(choice).all(func(b): return b.size == Vector2(300, 90)) and choice.size == Vector2(408, 482), "More options keep their size: " + str(choice.size))
	choice.options = "a"
	await process_frame
	await process_frame
	check(parts(choice)[0].get_global_rect().get_center() == choice.get_global_rect().get_center(), "Fewer options go back to the middle")
	# Buttons choose one of four designs.
	var press := PressButton.new()
	press.sizing = "Design"
	press.design = 3
	work.add_child(press)
	press.fade_duration = 0.0
	press.is_shown = true
	await process_frame
	await process_frame
	check(parts(press)[0].size == Vector2(500, 100) and parts(press)[0].theme_type_variation == Styles.type_of(["Button3", "button"]), "Third button")
	press.text = "とても長い文字を入れたボタンは幅を保って下へ伸びるので、ほかの部品と揃ったままになる。これは三行くらいになるはず。"
	for i in 4: await process_frame
	check(parts(press)[0].size.x == 500.0 and parts(press)[0].size.y > 100.0, "A long text grows downwards: " + str(parts(press)[0].size))
	choice.design = 2
	choice.options = "a\nb\nc"
	await process_frame
	await process_frame
	buttons = parts(choice)
	check(buttons.all(func(b): return b.size == Vector2(560, 88)) and buttons[1].position == Vector2(592, 0) and buttons[2].position == Vector2(0, 112), "The second design is a grid: " + str(buttons.map(func(b): return b.position)))
	choice.design = 9
	check(choice.design_name() == "Choice2" and choice.design_count() == 2, "Only two designs")
	choice.design = 1
	# Every element in every design, in the size which the design gives it.
	for item in [["ToggleInput", "Button", "option"], ["SliderInput", "HSlider", "slider"], ["VolumeSlider", "HSlider", "slider"], ["TextInput", "LineEdit", "field"], ["Gauge", "ProgressBar", "bar"], ["SettingToggle", "Button", "option"], ["HideButton", "Button", "button"], ["PlaybackButtons", "Button", "previous"]]:
		var element: Control = load("res://Runtime/Godot/UI/Kit/%s.gd" % item[0]).new()
		element.sizing = "Design"
		work.add_child(element)
		if "is_shown" in element: element.is_shown = true
		for i in element.design_count():
			element.design = i + 1
			await process_frame
			await process_frame
			var wanted: Array = Styles.at(FOLDER).design(element.design_name())[item[2]].size
			var shown: Control = element.find_children("*", item[1], true, false).filter(func(c): return not c.is_queued_for_deletion())[0]
			check(shown.size == Vector2(wanted[0], wanted[1]), "%s in design %d: %s" % [item[0], i + 1, shown.size])
		element.free()
	var list: Control = load("res://Runtime/Godot/UI/Kit/BookmarkList.gd").new()
	list.sizing = "Design"
	list.design = 2
	list.size = Vector2(1800, 700)
	work.add_child(list)
	await process_frame
	await process_frame
	var cards := parts(list)
	check(cards.size() == 13 and cards[0].size == Vector2(820, 220) and cards[1].position.x - cards[0].position.x == 848.0 and list.size == Vector2(1800, 700), "Cards within the node: " + str(cards[0].get_rect()))
	list.free()
	# A changed file reaches the parts on screen.
	store("Style.json", '{"ui_version": 1, "designs": {"Choice1": {"option": {"size": [200, 100]}}}}')
	Styles.store().cache[FOLDER.path_join("Style.json")]._time = 0
	Styles.refresh()
	await process_frame
	await process_frame
	buttons = parts(choice)
	check(buttons[0].get_theme_stylebox("normal") is StyleBoxFlat and buttons[0].size == Vector2(200, 100), "Changed file")
	# The Theme of a scene stands above the files.
	var theme := Theme.new()
	var box := StyleBoxEmpty.new()
	theme.set_type_variation(&"InputButton", &"Button")
	theme.set_stylebox("normal", &"InputButton", box)
	work.theme = theme
	await process_frame
	check(buttons[0].get_theme_stylebox("normal") == box, "Theme of the scene")
	work.free()

func check_elements() -> void:
	var ui: Node = load(Text.STANDARD_UI).instantiate()
	root.add_child(ui)
	var source := '''{"ui_version": 1, "elements": [{"name": "SeekBar", "type": "SeekBar", "settings": {"follow_text_window": false, "height": 30}, "place": {"anchor": [0, 1, 1, 1], "offset": [10, -40, -10, -10]}},
		{"name": "Panel", "type": "Box", "visible": false, "place": {"anchor": [0, 0, 1, 1], "offset": [0, 0, 0, 0]}, "settings": {"color": "#102030"}, "children": [
			{"name": "Row", "type": "Row", "settings": {"gap": 5}, "children": [{"name": "Back", "type": "Button", "settings": {"text": "戻る"}, "actions": [{"do": "Open", "target": "Load", "question": "?"}]}]},
			{"name": "Title", "type": "Text", "settings": {"text": "題", "align": ["center", "center"], "font": "Font/mplus-1c-regular.ttf", "font_size": 40, "color": "#ffcc00"}}]},
		{"name": "Icon", "type": "Image", "settings": {"image": "UI/window1.png", "fit": "contain"}},
		{"name": "Answers", "type": "Choice", "settings": {"options": "a", "vertical": true, "sizing": "Design"}},
		{"name": "Charge", "type": "Press", "settings": {"mode": "Hold", "design": 2}},
		{"name": "Scenes", "type": "ScenePicker", "settings": {"buttons": "", "start_open": true}},
		{"name": "Rank", "type": "ValueText", "settings": {"answer_name": "fun_1", "required": false, "format": "{value}位", "empty_text": "-", "align": ["end", "center"], "wrap": false, "font_size": 30, "color": "#ffcc00", "outline": 2}},
		{"name": "Own", "type": "Custom"}]}'''
	var elements := Elements.new()
	check(elements.apply(ui, source), "Builds the UI: " + elements.error)
	var base := ui.get_node("Root")
	check(base.get_children().map(func(n): return str(n.name)) == ["SeekBar", "Panel", "Icon", "Answers", "Charge", "Scenes", "Rank", "Own"], "Elements in their order")
	check(base.get_node("SeekBar").anchor_top == 1.0 and ui.seek_bar_height == 30.0 and not ui.follow_text_window, "Seek bar")
	check(base.get_node("Panel/Row/Back").screen == "Load" and base.get_node("Panel/Row/Back").question == "?", "Action")
	check(base.get_node("Answers").vertical and base.get_node("Answers").sizing == "Design" and base.get_node("Charge").mode == 1 and base.get_node("Charge").design == 2 and base.get_node("Icon").texture != null, "Settings")
	var rank: Node = base.get_node("Rank")
	check(rank is NovelicaValueText and rank.answer_name == "fun_1" and not rank.required and rank.text == "-" and rank.horizontal_alignment == HORIZONTAL_ALIGNMENT_RIGHT and rank.get_theme_font_size("font_size") == 30 and not base.get_node("Scenes").has_buttons(), "A value with the look of a text")
	var written := File.write(elements.export_elements(ui))
	check(written.contains('"format": "{value}位"') and not written.contains('"text": "-"'), "Its text is not written")
	check(Array(elements.only_godot) == ["Own"], "Names what only Godot has: " + str(elements.only_godot))
	var again: Node = load(Text.STANDARD_UI).instantiate()
	root.add_child(again)
	check(elements.apply(again, written) and File.write(elements.export_elements(again)) == written, "Round trip")
	# A changed entry keeps the node, a missing one removes it.
	var title: Node = again.get_node("Root/Panel/Title")
	check(elements.apply(again, written.replace("題", "新")) and again.get_node("Root/Panel/Title") == title and title.text == "新", "Changes the node in place")
	for bad in [['"Hold"', '"Push"'], ['"design": 2', '"design": 5'], ['"Design"', '"Big"'], ["window1", "nothing"], ['"text": "戻る"', '"texts": "戻る"'], ['"contain"', '"big"']]:
		check(written.contains(bad[0]) and not elements.apply(again, written.replace(bad[0], bad[1])) and not elements.error.is_empty(), "Reject " + bad[1])
	check(not elements.apply(again, source.replace('"options": "a"', '"options": "a", "design": 3')) and elements.error.contains("1 to 2"), "Reject the third design of the options")
	# Where the seek bar shows its number is only written when it is not usual.
	check(not written.contains("number_place") and not written.contains("picture_place"), "Older works stay as they are")
	again.seek_number_place = "Center"
	again.seek_picture_place = "Top Left"
	var placed := File.write(elements.export_elements(again))
	check(placed.contains('"number_place": "Center"') and placed.contains('"picture_place": "Top Left"'), "Places of the number and the picture")
	check(elements.apply(again, written) and again.seek_number_place == "Knob" and again.seek_picture_place == "Knob", "Back to the usual places")
	check(elements.apply(again, placed) and again.seek_number_place == "Center" and again.seek_picture_place == "Top Left", "And there again")
	check(not elements.apply(again, placed.replace('"Center"', '"Middle"')) and elements.error.contains("Knob, Center"), "Reject an unknown place")
	ui.free()
	again.free()
	await process_frame

# The UI of a Book can be built without anything of Godot.
func check_books() -> void:
	for name in DirAccess.get_directories_at("res://Assets/Books"):
		var text := Text.new()
		var files := text.read_files("res://Assets/Books/" + name)
		check(files.has(File.PATH), name + " has UI.json")
		var scene := files.duplicate()
		scene.erase(File.PATH)
		var linked := text.import_files(scene, "res://Assets/Books/" + name)
		if linked == null: check(false, name + ": " + text.error); continue
		check(text.export_files(linked)[File.PATH] == files[File.PATH], name + ": UI.json agrees with UI.tscn")
		files.erase("UI.tscn")
		var alone := text.import_files(files, "res://Assets/Books/" + name)
		if alone == null: check(false, name + ": " + text.error); continue
		var custom := files[File.PATH].contains('"Custom"') as bool
		check(custom or text.export_files(alone)[File.PATH] == files[File.PATH], name + ": the same UI from UI.json alone")
		linked.free()
		alone.free()
