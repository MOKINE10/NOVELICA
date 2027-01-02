@tool
extends "res://tests/editor_controller_review.gd"

func part(parent: Node, child: Control, title: String) -> Control:
	child.name = title
	parent.add_child(child)
	child.owner = book
	return child

func button_for(title: String) -> Button:
	for item in pad.screen.items:
		if item[0].name == title and item[1] is Button: return item[1]
	return null

func _run() -> void:
	await settle(30)
	await open_demo("BookDemo")
	var root: Control = book.get_node("UI/Root")
	var start = book.get_node("Bell/Segment1")
	var second_segment = start.get_parent().get_segments()[1]
	second_segment.get_blocks()[0].wait = 10.0
	second_segment.audio_controls = [
		{"track":"BGM", "action":"Play", "asset":"res://Assets/Audio/Chime.wav"},
		{"track":"Voice", "action":"Play", "asset":"res://Assets/Audio/PlaceholderVoice1.wav"}]
	start.on_start = [{"action": "Wait Input", "input": "Survey", "variable": "response"}]
	var open = part(root, NovelicaButton.new(), "Open")
	var window = part(root, NovelicaStoryPanel.new(), "Phone")
	var label = part(window, Label.new(), "Title")
	label.text = "Before"
	var picture = part(window, TextureRect.new(), "Picture")
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	var close = part(window, NovelicaButton.new(), "Close")
	var toggle = part(window, NovelicaToggle.new(), "Switch")
	toggle.start_open = true
	var level = part(window, NovelicaSlider.new(), "Level")
	level.start_open = true
	var blocked = part(root, NovelicaButton.new(), "Blocked")
	part(root, NovelicaLinkButton.new(), "External")
	part(root, NovelicaQuitButton.new(), "Quit")
	part(root, NovelicaHideButton.new(), "HideUI")
	var survey = part(root, NovelicaInputPanel.new(), "Survey")
	survey.paged = true
	var page = part(survey, NovelicaPanel.new(), "Page1")
	var gauge = part(page, NovelicaGauge.new(), "Score")
	gauge.reveal = "Shuffle"
	gauge.reveal_seconds = 10.0
	var forward = part(page, NovelicaButton.new(), "Forward")
	forward.text = ""
	var second = part(survey, NovelicaPanel.new(), "Page2")
	var picker = part(second, NovelicaScenePicker.new(), "Scenes")
	picker.answer_name = "scene"
	picker.required = false
	var done = part(second, NovelicaButton.new(), "Done")
	done.text = ""
	var count = part(root, NovelicaValueText.new(), "Count")
	count.format = "{value}点"
	count.empty_text = "なし"
	open.events = {"pressed": [
		{"do":"Show", "target":^"../Phone"},
		{"do":"SetText", "target":^"../Phone/Title", "text":"Changed"},
		{"do":"SetText", "target":^"../Phone/Title", "text":"Wrong", "when":"false"},
		{"do":"SetImage", "target":^"../Phone/Picture", "image":load("res://icon.svg")},
		{"do":"SetEnabled", "target":^"../Blocked", "value":"false"},
		{"do":"SetVariable", "variable":"trial", "expression":"7"},
		{"do":"SetValue", "target":^"../Phone/Level", "value":"10"},
		{"do":"AddValue", "target":^"../Phone/Level", "value":"2"},
		{"do":"ToggleValue", "target":^"../Phone/Switch"},
		{"do":"SetValue", "target":^"../Count", "from":^"../Phone/Level", "value":"value + 1"},
		{"do":"Call", "target":^"../Phone/Title", "method":"hide"}]}
	close.events = {"pressed":[{"do":"Hide", "target":^".."}]}
	toggle.events = {"turned_off":[{"do":"SetText", "target":^"../Title", "text":"Off"}]}
	forward.events = {"pressed":[{"do":"NextPage", "target":^"../.."}]}
	done.events = {"pressed":[{"do":"Submit", "target":^"../..", "value":"42"}]}
	await settle(12)
	await baseline()
	window.hide()
	await play_book()
	var live: Node = book.get_ui_layer().ui_root
	check(live != root and not button_for("Close").visible and button_for("External").disabled and button_for("Quit").disabled, "Only available controls work")
	check(not pad.preview.warnings.is_empty(), "Call is named")
	check(live.get_node("Count").text == "なし" and count.text == "{value}点", "A Value Text begins empty: %s, %s" % [live.get_node("Count").text, count.text])
	button_for("Open").pressed.emit()
	await settle()
	check(book.paused and live.get_node("Phone").visible and button_for("Close").visible, "Open Story Panel")
	check(live.get_node("Phone/Title").text == "Changed" and live.get_node("Phone/Title").visible, "SetText, condition and disabled Call")
	check(live.get_node("Phone/Picture").texture != null and button_for("Blocked").disabled, "Image and disabled button")
	check(book.variables.get("trial") == 7 and live.get_node("Phone/Level").current_value() == 12, "SetVariable, SetValue, AddValue")
	check(live.get_node("Phone/Switch").held_value() == [true], "ToggleValue")
	check(live.get_node("Count").text == "13点" and count.value == null and count.text == "{value}点", "Value From: %s, %s" % [live.get_node("Count").text, count.text])
	check(label.text == "Before" and picture.texture == null and level.current_value() == 50 and blocked.enabled, "Original untouched")
	await compare_files("Open panel")
	check(live.get_node("Phone/Title").text == "Changed" and book.paused, "Save retains live preview")
	button_for("Switch").pressed.emit()
	await settle()
	check(live.get_node("Phone/Title").text == "Off", "Switch event")
	button_for("Close").pressed.emit()
	await settle()
	check(not book.paused and not button_for("Close").visible, "Close resumes")
	check(button_for("Forward").visible and not button_for("Done").visible, "Survey starts at page 1")
	check(live.get_node("Survey/Page1/Score")._revealing and not gauge._revealing, "Shuffle only in preview")
	check(button_for("Forward").text == "Button" and pad._choices.get_child(0).text == "Button", "Empty control and answer labels")
	# Simulate the page being closed at a Section boundary.
	var active = live.get_node("Survey")
	book.get_ui_layer().take_back(active)
	active.get_node("Page1").hide()
	book.get_ui_layer().lend(active)
	await settle()
	check(active.get_node("Page1").is_visible_in_tree(), "Reopen the current page at Wait Input")
	button_for("Forward").pressed.emit()
	await settle()
	check(button_for("Done").visible and not button_for("Forward").visible, "Page 2")
	await compare_files("Page and values")
	button_for("Done").pressed.emit()
	book.advance(0.1)
	check(book.variables.get("response") == 42, "Button submits the held input")
	button_for("HideUI").pressed.emit()
	check(book.interface_hidden and book.paused, "Hide interface")
	await compare_files("Hidden interface")
	pad.pause.pressed.emit()
	check(not book.interface_hidden and not book.paused, "Resume after hiding")
	pad._stop()
	await settle()
	check(book.get_ui_layer().ui_root == root and not window.visible and label.text == "Before" and survey.page == 0, "Restored")
	await compare_files("Stopped")
	open.press()
	check(not window.visible and label.text == "Before", "Editing never executes Events")
	var plugin = find_panel(get_tree().root, "res://addons/novelica_block/plugin.gd")
	for scope in [start.get_parent(), start]:
		EditorInterface.edit_node(scope)
		await settle()
		var local = plugin.segment_panel if scope == start else plugin.section_panel
		Inside.play_segment(local)
		await settle()
		check(pad.current() == start and not pad.pause.disabled and not pad.next.disabled and pad.seek.editable and pad.speed.disabled, "Local scope " + scope.name)
		pad.pause.pressed.emit()
		await settle()
		check(pad.pause.text == "Resume" and not start.submit_input(9) and pad.submit.disabled, "Local pause protects input")
		await compare_files("Local paused " + scope.name)
		pad.pause.pressed.emit()
		button_for("Open").pressed.emit()
		await settle()
		check(scope.variables.get("trial") == 7 and not book.paused, "Local event")
		await compare_files("Local preview " + scope.name)
		pad.next.pressed.emit()
		await settle()
		if scope == start: check(local.timeline.segment == pad.current(), "Timeline follows manual move")
		check(pad.current() == start.get_parent().get_segments()[1] and pad.next.disabled and not book.playing, "Local next")
		pad.pause.pressed.emit()
		var where = pad.current()
		var elapsed = where.elapsed
		var players = where.audio_session.players
		check(players.has("Voice 0") and players["Voice 0"].node.stream_paused and players.has("BGM") and not players.BGM.node.stream_paused, "Pause keeps music only")
		await settle(6)
		check(where.elapsed == elapsed and where.playing, "Paused clock")
		await compare_files("Local after moving " + scope.name)
		pad.pause.pressed.emit()
		await settle()
		check(where.elapsed > elapsed and not where.audio_session.is_paused(), "Resume advances with editor frames")
		pad.previous.pressed.emit()
		await settle()
		check(pad.current() == start and pad.previous.disabled and pad.answers.visible, "Previous returns to input")
		pad.seek.drag_started.emit()
		pad.seek.value = 1
		await settle()
		pad.seek.drag_ended.emit(true)
		await settle()
		check(pad.current() == where and where.playing, "Local seek")
		pad.pause.pressed.emit()
		pad.restart.pressed.emit()
		check(pad.current() == where and pad.pause.text == "Pause" and where.elapsed == 0.0, "Restart resumes the current Segment")
		pad._stop()
		check(not where.playing, "Stop reaches the destination")
		if scope == start: check(local.timeline.segment == start, "Timeline returns to the selection")
		await settle()
		await compare_files("Local stopped " + scope.name)
	await ui_parts()
	print("Controller UI editor PASS" if failures == 0 else "Controller UI editor FAIL")
	get_tree().quit(failures)

func ui_parts() -> void:
	await open_demo("UiPartsDemo")
	await baseline()
	await play_book()
	var live: Node = book.get_ui_layer().ui_root
	var map = live.get_node("Map")
	for i in 80:
		pad.refresh()
		if pad.answers.visible: break
		if pad.click.visible: pad.click.pressed.emit()
		book.advance(0.2)
	await settle(8)
	check(map.is_open() and map.suggestions().size() == 2, "Map filters the locked spot")
	if DisplayServer.get_name() != "headless":
		var shot := get_tree().root.get_texture().get_image()
		shot.resize(1050, roundi(1050.0 * shot.get_height() / shot.get_width()))
		shot.save_png("res://.godot/map.png")
	button_for("OpenPhone").pressed.emit()
	await settle(6)
	check(live.get_node("Phone").visible and book.variables.unread == 0 and map.suggestions().size() == 3, "Phone unlocks another spot")
	await compare_files("Phone open during map input")
	button_for("Close").pressed.emit()
	await settle()
	for i in 400:
		if not book.playing: break
		pad.refresh()
		if pad.answers.visible:
			if pad.current().input_control() == map: button_for("Map").pressed.emit()
			elif pad.current().input_control().name == &"Ready": button_for("Yes").pressed.emit()
			else: pad._choices.get_child(0).pressed.emit()
		elif pad.click.visible: pad.click.pressed.emit()
		book.advance(0.2)
		if i % 8 == 0: await settle(1)
	await settle()
	check(book.completed, "UiPartsDemo completes: " + book.last_error)
	await compare_files("UiPartsDemo complete")
