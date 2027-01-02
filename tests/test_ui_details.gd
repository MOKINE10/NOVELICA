extends "res://tests/test_input_kit.gd"
# A Book played without a game, and smaller settings of the text window and of
# the inputs.
const Layout = preload("res://Core/Layout/TextLayout.gd")
const StartLanguage = preload("res://Core/Text/StartLanguage.gd")
const Entry = preload("res://Runtime/Godot/Block/BlockEntry.gd")
const Actions = preload("res://Runtime/Godot/UI/Actions.gd")
const Styles = preload("res://Runtime/Godot/UI/UiStyles.gd")
const UiStyle = preload("res://Core/UI/UiStyle.gd")
const ScenarioScript = preload("res://Runtime/Godot/Text/Scenario.gd")

func run() -> void:
	await check_openers()
	check_speaker()
	check_language()
	check_rules()
	await check_inputs()
	await check_knob()
	await check_texts()
	print("UI details ", "PASS" if failures == 0 else "FAIL")
	quit(0 if failures == 0 else 1)

# Wherever the button is, and also when it comes before the Panel.
func check_openers() -> void:
	var book: Node = load("res://Examples/UiPartsDemo.tscn").instantiate()
	var ui: Node = book.get_node("UI/Root")
	var group := Control.new()
	var holder := NovelicaPanel.new()
	var made := []
	for item in [[ui, ^"../Target"], [group, ^"../../Target"], [holder, ^"../../Target"]]:
		var opener := NovelicaButton.new()
		opener.events = {"pressed": [{"target": item[1], "do": "Show"}]}
		item[0].add_child(opener)
		made.append(opener)
	var alone := NovelicaOpenScreenButton.new()
	alone.screen = "Nothing"
	ui.add_child(alone)
	made.append(alone)
	var target := NovelicaPanel.new()
	target.name = "Target"
	for node in [group, holder, target]: ui.add_child(node)
	root.add_child(book)
	await process_frame
	check(made.map(func(item): return item.visible) == [true, true, true, false], "Buttons which open a Panel stay without a game: %s" % [made.map(func(item): return item.visible)])
	made[1].press()
	await process_frame
	check(target.is_open(), "And open it")
	book.queue_free()
	await process_frame

func check_speaker() -> void:
	var usual := Layout.regions([800, 300], 42)
	check(usual.speaker_font_size == 34 and usual.body_position[1] == 68.0, "Usual speaker")
	var own := Layout.regions([800, 300], 42, Layout.PADDING, 27, 36.0)
	check(own.speaker_font_size == 27 and own.body_position == [28.0, 50.0] and own.body_size[1] == 230.0, "Own size and gap: %s" % [own])
	var entry := Entry.new()
	check(entry.speaker_font_size == 0 and entry.speaker_gap == Layout.SPEAKER_ROOM, "Initial values")
	for key in ["speaker_font_size", "speaker_gap"]: check(key in ScenarioScript.CoreParser.TEXT_STYLE and key in ScenarioScript.CoreParser.WINDOW_STATIC, "Only saved when changed: " + key)

func check_language() -> void:
	for item in [["ja, en", "ja_JP", ""], ["ja, en", "en_US", "en"], ["ja, en", "fr", "en"], ["ja, zh_TW, zh_CN, en", "zh-CN", "zh_CN"], ["ja, zh, en", "zh_TW", "zh"], ["en, ja", "ja_JP.UTF-8", "ja"], ["", "ja", ""]]:
		check(StartLanguage.choose(item[0], item[1]) == item[2], "Start with %s on %s: %s" % [item[0], item[1], StartLanguage.choose(item[0], item[1])])
	var before: Variant = ProjectSettings.get_setting("novelica/settings/language", "")
	ProjectSettings.set_setting("novelica/settings/language", "auto")
	ProjectSettings.set_setting("novelica/settings/auto_languages", "xx, yy")
	check(NovelicaSettings.initial("language") == "yy", "From the project")
	ProjectSettings.set_setting("novelica/settings/language", before)
	ProjectSettings.set_setting("novelica/settings/auto_languages", "ja, en")

func check_rules() -> void:
	for item in [['"Dropdown1": {"button": {"arrow": "UI/a.png", "arrow_size": 20}}', true], ['"Slider1": {"slider": {"knob_zoom": 2.6}}', true], ['"TextInput1": {"field": {"placeholder_italic": true}}', true],
			['"Dropdown1": {"item": {"arrow": "UI/a.png"}}', false], ['"SeekBar1": {"bar": {"knob_zoom": 2}}', false], ['"Slider1": {"slider": {"knob_zoom": 0.5}}', false], ['"TextInput1": {"field": {"placeholder_italic": 1}}', false],
			['"SeekBar1": {"bar": {"look": {"knob_image_size": 30}}}', true], ['"SeekBar1": {"bar": {"look": {"knob_image_size": -1}}}', false], ['"SeekBar1": {"number": {"look": {"knob_image_size": 30}}}', false]]:
		var reader := UiStyle.new()
		reader.read('{"ui_version": 1, "designs": {%s}}' % item[0], UiStyle.standard())
		check(reader.error.is_empty() == item[1], "%s: %s" % [item[0], reader.error])

func check_inputs() -> void:
	var designs: Dictionary = Styles.standard().data.designs
	designs.TextInput1.field.placeholder_italic = true
	designs.Dropdown1.button.arrow_size = 20
	var dropdown := NovelicaDropdown.new()
	dropdown.options = "とても長い項目の名前がここに入ります\n短い"
	var toggle := NovelicaToggle.new()
	toggle.toggles = "かわいいから\\n始めた | cute"
	var field := NovelicaTextInput.new()
	for item in [dropdown, toggle, field]:
		item.sizing = "Design"
		root.add_child(item)
	await process_frame
	Inside.dropdown(dropdown).selected = 0
	check(Inside.dropdown(dropdown).text == "とても長い項目の名前がここに入ります" and Inside.dropdown(dropdown).icon.get_width() > 20 and Inside.dropdown(dropdown)._arrow.measure().y == 20, "The arrow is not a part of the text")
	check(toggle._items[0].text.ends_with("かわいいから\n始めた") and toggle._items[0].text.count("\n") == 1, "A line break in a toggle: " + toggle._items[0].text)
	check(toggle.current_value() == {"cute": false}, "Its key stays")
	# Fields are drawn only in a window, so that the drawing is asked for here.
	Inside.field(field).draw.emit()
	await process_frame
	check(Inside.field(field).has_theme_font_override("font") and Inside.field(field).get_theme_font("font") is FontVariation, "Slanted placeholder")
	Inside.field(field).text = "字"
	Inside.field(field).draw.emit()
	await process_frame
	check(not Inside.field(field).has_theme_font_override("font"), "The text itself is upright")
	designs.TextInput1.field.erase("placeholder_italic")
	designs.Dropdown1.button.erase("arrow_size")
	for item in [dropdown, toggle, field]: item.queue_free()

func check_knob() -> void:
	var designs: Dictionary = Styles.standard().data.designs
	# A picture as the knob keeps its form, and its own size without a setting.
	var picture := ImageTexture.create_from_image(Image.create_empty(9, 21, false, Image.FORMAT_RGBA8))
	check(Styles.resized(picture, 0) == picture and Styles.resized(picture, 42).get_size() == Vector2(18, 42) and picture.get_size() == Vector2(9, 21), "Size of a picture")
	var own_picture := {"image": "UI/Face1.svg"}
	var natural: Vector2 = Styles.knob(own_picture).get_size()
	check(maxf(Styles.knob(own_picture, 30).get_size().x, Styles.knob(own_picture, 30).get_size().y) == 30 and Styles.knob(own_picture).get_size() == natural, "The file itself stays")
	check(Styles.resized(picture, 42).get_meta("height_before") == 21, "The line of the seek bar can stay")
	check(Styles.knob({"size": 20}, 30).get_size() == Vector2(20, 20), "A round one has its own size")
	var usual := NovelicaSlider.new()
	root.add_child(usual)
	check(not Inside.slider(usual).has_node("Knob"), "Nothing is added without a zoom")
	designs.Slider1.slider.knob_zoom = 2.5
	var slider := NovelicaSlider.new()
	slider.initial_value = 100
	slider.sizing = "Design"
	slider.position = Vector2(400, 200)
	root.add_child(slider)
	await process_frame
	await process_frame
	# The editor searches the Theme of what is in the Inspector for every node of a scene.
	var types: PackedStringArray = Inside.slider(slider).theme.get_type_list()
	check(types == PackedStringArray([Inside.slider(slider).theme_type_variation]) and Inside.slider(slider).theme.is_type_variation(types[0], "HSlider"), "Only the look of its own: %s" % [types])
	var knob: Control = Inside.slider(slider).get_node("Knob")
	check(not knob.visible, "As usual at first")
	# An input is hidden until something shows it.
	slider.is_shown = true
	Inside.slider(slider).drag_started.emit()
	knob._process(1.0)
	var bar: HSlider = Inside.slider(slider)
	check(knob.visible and is_equal_approx(knob.current(), 2.5) and is_equal_approx(knob.position.x + knob.size.x * 0.5, bar.size.x - bar.get_theme_icon("grabber").get_width() * 0.5), "Grown at its place: %s" % [[knob.visible, knob.current(), knob.position, knob.size, bar.size, bar.value, bar.get_theme_icon("grabber").get_width()]])
	check(shown_pixels(bar) == 0 and knob.texture.get_image().get_used_rect().has_area(), "The usual knob does not show through")
	bar.drag_ended.emit(true)
	knob._process(1.0)
	check(not knob.visible and shown_pixels(bar) > 0 and not bar.has_theme_icon_override("grabber"), "And small again")
	# An icon of the author's own comes back too.
	var own := PlaceholderTexture2D.new()
	own.size = Vector2(12, 12)
	bar.add_theme_icon_override("grabber_highlight", own)
	bar.add_theme_icon_override("grabber", Styles.resized(ImageTexture.create_from_image(Image.create_empty(9, 21, false, Image.FORMAT_RGBA8)), 42))
	bar.drag_started.emit()
	knob._process(1.0)
	check(bar.get_theme_icon("grabber_highlight") != own, "Also hidden")
	check(bar.get_theme_icon("grabber").get_size() == Vector2(18, 42) and bar.get_theme_icon("grabber").get_meta("height_before", 0) == 21, "The line stays while a picture is held")
	bar.hide()
	knob._process(1.0)
	check(bar.get_theme_icon("grabber_highlight") == own, "Back when the slider goes away")
	designs.Slider1.slider.erase("knob_zoom")
	for item in [usual, slider]: item.queue_free()

func shown_pixels(bar: HSlider) -> int:
	var used := 0
	for item in ["grabber", "grabber_highlight", "grabber_disabled"]: used += bar.get_theme_icon(item).get_image().get_used_rect().get_area()
	return used

func check_texts() -> void:
	var book: Node = load("res://Examples/UiPartsDemo.tscn").instantiate()
	root.add_child(book)
	await process_frame
	var segment: Node = book.get_sections()[0].get_segments()[0]
	var block: Node = segment.get_blocks()[0]
	var entries := []
	for text in ["一つめ\n続き", "", "二つめ"]:
		var entry := Entry.new()
		entry.kind = "main_text"
		entry.text = text
		entry.speaker = "藍"
		entries.append(entry)
	block.objects.assign(entries)
	check(book.describe_segment(segment).text == "一つめ 続き", "The first text")
	var whole: Dictionary = book.describe_segment(segment, true)
	check(whole.text.begins_with("一つめ 続き 二つめ") and whole.speaker == "藍", "All texts: " + whole.text)
	# A Block which only keeps the same words on the screen adds nothing.
	var section: Node = book.get_sections()[0]
	for item in [
			[[["こいつ……"], ["厳守してやがる", "Same Line"], ["こいつ……厳守してやがる"]], "こいつ…… 厳守してやがる"],
			[[["一行め"], ["二行め", "New Line"], ["一行め\n二行め"]], "一行め 二行め"],
			[[["します！"], ["します！"], ["します！"]], "します！"],
			[[["f！"], ["f！", "Same Line"], ["f！", "Same Line"], ["f！f！f！"]], "f！ f！ f！"],
			[[["え"], ["なに"], ["え"]], "え なに え"],
			[[["え"], [""], ["え"]], "え え"],
			[[["え"], ["え", "Off", "翠"]], "え え"],
			[[["え"], ["え", "Off", "藍", "Sub"]], "え え"],
			[[["え"], ["え……"]], "え え……"]]:
		var made: Node = load("res://Runtime/Godot/Book/Segment.gd").new()
		for line in item[0]:
			var part: Node = load("res://Runtime/Godot/Block/Block.gd").new()
			var entry := Entry.new()
			entry.kind = "main_text"
			entry.text = line[0]
			entry.append = line[1] if line.size() > 1 else "Off"
			entry.speaker = line[2] if line.size() > 2 else "藍"
			entry.display_name = line[3] if line.size() > 3 else "Main"
			part.objects.assign([entry])
			made.add_child(part)
		section.add_child(made)
		var shown: String = book.describe_segment(made, true).text
		check(shown == item[1], "%s: %s" % [item[1], shown])
		made.free()
	book.queue_free()
	await process_frame
