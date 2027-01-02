extends SceneTree
# What elements tell, and what links do with it: on the UI of a Book and on a
# screen of a NovelicaPlayer.
const Inside = preload("res://tests/helpers/Inside.gd")
const Core = preload("res://Core/UI/UiLinks.gd")
const Upgrade = preload("res://Core/UI/UiUpgrade.gd")
const UiFile = preload("res://Core/UI/UiFile.gd")
const Screens = preload("res://Core/UI/UiScreens.gd")
const Elements = preload("res://Runtime/Godot/UI/UiElements.gd")
const Links = preload("res://Runtime/Godot/UI/Links.gd")
const ScreenFile = preload("res://Runtime/Godot/Game/ScreenFile.gd")
const Player = preload("res://Runtime/Godot/Game/Player.gd")
var failures := 0
var folder := "user://test_events_%d" % OS.get_process_id()

class Helper extends Node:
	var calls := []
	func plain() -> void: calls.append("plain")
	func taking(value) -> void: calls.append(value)

func check(ok: bool, message: String) -> void:
	if ok: return
	failures += 1
	push_error(message)

func frames(count := 2) -> void:
	for i in count: await process_frame

func _initialize() -> void: call_deferred("run")
func run() -> void:
	root.size = Vector2i(1920, 1080)
	DirAccess.make_dir_recursive_absolute(folder)
	check_paths()
	check_upgrade()
	await check_book()
	check_from()
	await check_places()
	await check_restore()
	await check_circle()
	await check_screen()
	print("Events ", "PASS" if failures == 0 else "FAIL")
	quit(0 if failures == 0 else 1)

func check_paths() -> void:
	for item in [["A", "B", "../B"], ["P/A", "P/B", "../B"], ["P/A", "P", ".."], ["P", "P/A", "A"], ["A", "A", "."], ["P/Q/A", "B", "../../../B"], ["", "P/A", "P/A"]]:
		check(Core.to_relative(item[0], item[1]) == item[2] and Core.to_absolute(item[0], item[2]) == item[1], "Path %s: %s, %s" % [item, Core.to_relative(item[0], item[1]), Core.to_absolute(item[0], item[2])])
	check(Core.to_absolute("A", "../../B") == "", "Outside the UI")
	for name in Core.FUNCTIONS:
		if Core.OF.has(name):
			for type in Core.OF[name]: check(UiFile.FRAMES.has(type) or type in UiFile.BASIC, "%s: there is a type %s" % [name, type])
	for type in Elements.SCRIPTS:
		var node: Object = load(Elements.KIT + Elements.SCRIPTS[type] + ".gd").new()
		for event in Core.events_of(type): check("events" in node and node.has_signal(event), "%s has the signal %s" % [type, event])
		var calls := {"SetValue": "set_value", "AddValue": "add_value", "ToggleValue": "toggle_value", "Reset": "reset", "Submit": "submit", "NextPage": "turn_page", "ShowToast": "show_toast"}
		for function in Core.functions_of(type):
			if calls.has(function): check(node.has_method(calls[function]), "%s can %s" % [type, function])
			if function == "SetEnabled": check("enabled" in node, type + " can be off")
			if function == "SetText": check("text" in node, type + " has a text")
		node.free()

# Every action and condition of the version before.
func check_upgrade() -> void:
	var upgrade := Upgrade.new()
	var button := func(name: String, actions: Array, more := {}) -> Dictionary: return {"name": name, "type": "Button", "settings": {"text": name, "needs_bookmark": false, "active_text": "x"}, "actions": actions}.merged(more)
	var made: Array = upgrade.elements([
		button.call("Go", [{"do": "SetVariable", "variable": "a", "expression": "1"}, {"do": "GoTo", "segment": "s", "question": "?"}], {"condition": "story_paused and a > 1"}),
		button.call("Open", [{"do": "Close", "target": "Q"}, {"do": "Open", "target": "P", "condition": "a > 1"}]),
		button.call("Menu", [{"do": "Open", "target": "Menu"}]), button.call("Send", [{"do": "SendMessage", "message": "x"}]),
		{"name": "P", "type": "Panel", "settings": {"pauses_story": true}, "children": [button.call("X", [{"do": "Close"}])]}, {"name": "Q", "type": "Panel", "settings": {"pauses_story": true}, "condition": "a > 2"},
		{"name": "I", "type": "InputPanel", "settings": {"paged": true}, "children": [button.call("Y", [{"do": "Submit", "value": "ja"}], {"condition": "page == pages"}), button.call("Z", [{"do": "Submit", "value": 2.0}, {"do": "NextPage"}])]},
		{"name": "M", "type": "FreeMap", "settings": {"spots": [{"label": "a", "actions": [{"do": "Open", "target": "P"}]}, {"label": "b", "value": "3"}]}}], false)
	var all := Upgrade.by_path(made)
	check(all.Go.type == "SegmentButton" and all.Go.settings.segment == "s" and all.Go.settings.question == "?" and all.Go.events.pressed == [{"do": "SetVariable", "variable": "a", "expression": "1"}] and not all.Go.visible, "A button with a function: %s" % [all.Go])
	check(all.Open.type == "Button" and all.Open.events.pressed == [{"target": "Q", "do": "Hide"}, {"target": "P", "do": "Show", "when": "a > 1"}] and all.Menu.type == "OpenScreenButton" and all.Menu.settings.screen == "Menu", "Open and close: %s" % [all.Open])
	check(all.P.type == "StoryPanel" and all["P/X"].events.pressed == [{"target": "P", "do": "Hide"}] and all.Q.type == "Panel" and not all.Q.settings.closable, "Panels")
	check(all["I/Y"].events.pressed == [{"target": "I", "do": "Submit", "value": "\"ja\""}] and all["I/Z"].events.pressed[0].value == "2" and all.I.events.page_changed == [{"target": "I/Y", "do": "SetShown", "value": "page == pages"}], "Input Panel: %s" % [all.I.events])
	check(all.M.events.spot_pressed == [{"target": "P", "do": "Show", "when": "value == \"a\""}] and all.M.settings.spots[0].answers == false and not all.M.settings.spots[1].has("answers"), "Spots: %s" % [all.M])
	check(upgrade.events.pause_changed.size() == 1 and upgrade.events.variables_changed.map(func(link): return link.target) == ["Go", "Q"] and upgrade.lost == ["Send: SendMessage"], "The UI: %s %s" % [upgrade.events, upgrade.lost])
	var written := UiFile.write([{"name": "SeekBar", "type": "SeekBar"}] + made, upgrade.events)
	var file := UiFile.new()
	file.read(written)
	check(file.error.is_empty(), "And can be read: " + file.error)
	check(UiFile.write([{"name": "SeekBar", "type": "SeekBar"}]).contains('"ui_version": 1'), "Older files stay as they are")

func link(target: String, function: String, more := {}) -> Dictionary: return {"target": NodePath(target), "do": function}.merged(more)

func book_with(elements: Array) -> Node:
	var book: Node = load("res://Examples/BookDemo.tscn").instantiate()
	book.autoplay = false
	var ui: Node = book.get_node("UI/Root")
	for node in elements: ui.add_child(node)
	root.add_child(book)
	await frames(3)
	book.play()
	await frames(3)
	return book

func named(node: Control, name: String) -> Control:
	node.name = name
	node.size = Vector2(300, 80)
	return node

func check_book() -> void:
	var plus := named(NovelicaButton.new(), "Plus")
	var slider := named(NovelicaSlider.new(), "Level")
	slider.max_value = 10; slider.initial_value = 0; slider.start_open = true
	var number := named(Label.new(), "Number")
	number.text = "-"
	var add := named(NovelicaButton.new(), "Add")
	var count := named(Label.new(), "Count")
	count.text = "{count}回"
	var toggle := named(NovelicaToggle.new(), "Switch")
	toggle.toggles = "a | key"; toggle.start_open = true
	var own := Helper.new()
	own.name = "Own"
	# A counter in an element, and one in a variable.
	plus.events = {"pressed": [link("../Level", "AddValue", {"value": "1"})]}
	slider.events = {"value_changed": [link("../Number", "SetText", {"text": "今は{value}"})], "reached": [link("../Add", "SetEnabled", {"value": "false", "at": 2.0}), link("../Own", "Call", {"method": "taking", "at": 2.0})], "dropped": [link("../Add", "SetEnabled", {"value": "true", "at": 1.0})]}
	add.events = {"pressed": [{"do": "SetVariable", "variable": "count", "operation": "Add", "expression": "1"}, link("../Own", "Call", {"method": "plain"})], "released": [link("../Own", "Call", {"method": "plain"})]}
	toggle.events = {"turned_on": [link("../Count", "Hide")], "turned_off": [link("../Count", "Show")]}
	var book: Node = await book_with([plus, slider, number, add, count, toggle, own])
	book.set_variable("count", 0)
	book._ui_text.remember(book.get_ui_layer().ui_root)
	for node in [count]: node.owner = book
	book._ui_text._find_filled(book.get_ui_layer().ui_root)
	plus.press()
	await frames()
	check(slider.value == 1.0 and number.text == "今は1" and add.enabled, "A button, a slider and a text: %s %s" % [slider.value, number.text])
	plus.press()
	await frames()
	check(number.text == "今は2" and not add.enabled and Inside.button(add).disabled and own.calls.size() == 1 and own.calls[0] == 2.0, "Reaches 2: %s" % [own.calls])
	slider.value = 0
	await frames()
	check(add.enabled and number.text == "今は0", "Drops to 1 or less, from a script as well")
	own.calls.clear()
	for i in 3: add.press()
	await frames()
	check(is_same(book.get_variable("count"), 3) and count.text == "3回" and own.calls == ["plain", "plain", "plain"], "A button, a variable and a text: %s %s" % [book.get_variable("count"), count.text])
	Inside.button(add).button_up.emit()
	check(own.calls.size() == 4, "Released")
	toggle.set_value(true)
	await frames()
	check(not count.visible, "Turned on")
	toggle.toggle_value()
	await frames()
	check(count.visible, "Turned off")
	# Condition, text and variable all mean the value of the other element.
	slider.value = 7
	plus.events = {"pressed": [link("../Number", "SetText", {"from": ^"../Level", "text": "値{value}", "when": "value > 5"}), {"do": "SetVariable", "variable": "count", "expression": "value * 2", "from": ^"../Level"}]}
	plus.press()
	check(number.text == "値7" and is_same(book.get_variable("count"), 14), "Value From: %s %s" % [number.text, book.get_variable("count")])
	slider.value = 3
	plus.press()
	check(number.text == "値7" and is_same(book.get_variable("count"), 6), "Left out by its condition: %s %s" % [number.text, book.get_variable("count")])
	plus.events = {"pressed": [link("../Level", "AddValue", {"value": "1"})]}
	slider.value = 0
	book.set_variable("count", 3)
	await frames()
	slider.enabled = false
	check(Inside.frame(slider).mouse_behavior_recursive == Control.MOUSE_BEHAVIOR_DISABLED, "Does not react")
	# What the links have changed goes back, what the player has entered stays.
	slider.enabled = true
	plus.press()
	toggle.set_value(true)
	await frames()
	check(not count.visible and number.text == "今は1" and not book.get_ui_layer().capture_state().is_empty(), "Changed")
	book.get_ui_layer().reset_state()
	check(count.visible and number.text == "-" and slider.value == 1.0, "Back at another place: %s" % number.text)
	# The file has everything but the scripts.
	var elements := Elements.new()
	var layer: Node = book.get_ui_layer()
	var plain := Elements.plain(elements.export_elements(layer))
	var found := Upgrade.by_path(plain)
	check(found.Plus.events == {"pressed": [{"target": "Level", "do": "AddValue", "value": "1"}]} and found.Level.events.reached == [{"target": "Add", "do": "SetEnabled", "value": "false", "at": 2.0}], "In UI.json: %s" % [found.Level.events])
	check(elements.only_godot.has("Level (reached: taking)"), "Scripts are named: %s" % [elements.only_godot])
	var text := UiFile.write(plain, elements.export_events(layer, Links.ABOVE))
	var before: Dictionary = slider.events
	check(elements.apply(layer, text) and slider.events == before, "Nothing changes: " + elements.error)
	check(elements.apply(layer, text.replace('"今は{value}"', '"{value}"')) and slider.events.value_changed[0].text == "{value}" and slider.events.reached.size() == 2, "A change in the file keeps the calls of scripts")
	book.free()

# The value of another element instead of that of the event.
func check_from() -> void:
	var types := {"A": "Button", "P": "Panel", "P/S": "Slider", "P/T": "Text", "V": "ValueText"}
	var made := {"target": "V", "do": "SetValue", "from": "P/S", "value": "value"}
	check(Core.validate({"pressed": [made]}, "Button", types).is_empty() and Core.validate({"pressed": [{"do": "SetVariable", "variable": "a", "expression": "value", "from": "P/S"}]}, "Button", types).is_empty(), "Takes a value")
	check(Core.validate({"pressed": [made.merged({"from": "P/T"}, true)]}, "Button", types).contains("no value"), "A text has none")
	check(Core.missing({"pressed": [made.merged({"from": "Gone"}, true)]}, types) == ["Gone"], "One which is not there")
	check(Core.events_of("ValueText") == ["value_changed"] and ["SetValue", "AddValue", "Reset"].all(func(name): return name in Core.functions_of("ValueText")), "A Value Text")
	for item in [["P/S", "A", ^"P/S"], ["P/B", "P/S", ^"../S"], [Links.ABOVE, "P/S", ^"Root/P/S"]]:
		var wanted: NodePath = item[2] if item[0] != "P/S" else ^"../../A"
		var from: String = item[1]
		var native: Dictionary = Links.native({"pressed": [{"target": "V", "do": "SetValue", "from": from, "value": "value"}]}, item[0], Callable())
		check(native.pressed[0].from == wanted, "From %s: %s" % [item[0], native.pressed[0].from])
		check(Links.plain(native, item[0], Callable()) == {"pressed": [{"target": "V", "do": "SetValue", "from": from, "value": "value"}]}, "And back: %s" % [Links.plain(native, item[0], Callable())])
	check(Links.plain({"pressed": [{"target": ^"../V", "do": "Show", "from": NodePath()}]}, "A", Callable()) == {"pressed": [{"target": "V", "do": "Show"}]}, "An empty one is not written")

# The UI itself tells when the story stops, when a variable changes and when the
# player comes to another place.
func check_places() -> void:
	var mark := named(NovelicaButton.new(), "Mark")
	mark.visible = false
	var panel := named(NovelicaPanel.new(), "Window")
	panel.duration = 0.5
	var story := named(NovelicaStoryPanel.new(), "Story")
	story.duration = 0.0
	var other := named(NovelicaStoryPanel.new(), "Other")
	other.duration = 0.0
	var book: Node = await book_with([mark, panel, story, other])
	var layer: Node = book.get_ui_layer()
	layer.events = {"pause_changed": [link("Root/Mark", "SetShown", {"value": "story_paused"})], "variables_changed": [link("Root/Window", "SetShown", {"value": "score > 1"}), {"do": "SetVariable", "variable": "seen", "expression": "score"}]}
	book.set_variable("score", 1)
	await frames()
	check(not mark.visible and not panel.is_open() and book.get_variable("seen") == 1, "Not yet")
	book.pause()
	await frames()
	check(mark.visible, "Stopped")
	check(not layer._read(mark).visible, "The story does not know of it")
	book.resume()
	book.set_variable("score", 2)
	await frames()
	check(not mark.visible and panel.is_open() and panel._tween != null, "The window comes with its motion")
	book.set_variable("seen", 0)
	await frames()
	book.seek_segment(0)
	book.set_variable("score", 2)
	await frames()
	check(panel.is_open() and panel._tween == null, "At another place it is there at once")
	Links.show(story, true)
	await frames()
	check(story.is_open() and book.paused, "The story waits for a Story Panel")
	Links.show(other, true)
	Links.show(story, false)
	await frames()
	check(book.paused and other.is_open(), "The second panel keeps the story paused")
	Links.show(other, false)
	check(not book.paused and not story.visible, "The last panel releases playback")
	book.pause()
	Links.show(other, true)
	Links.show(other, false)
	check(book.paused, "Manual pause stays")
	book.resume()
	Links.show(other, true)
	book.hide_interface()
	other.free()
	check(book.paused, "Hidden interface still holds playback")
	book.show_interface()
	check(not book.paused, "Removed panel releases playback")
	# A Block has the last word.
	Links.show(mark, true)
	layer.set_shown("Mark", true)
	check(layer._read(mark).visible, "The story has taken it over")
	book.free()

func check_restore() -> void:
	var mark := named(NovelicaButton.new(), "Mark")
	mark.visible = false
	var slider := named(NovelicaSlider.new(), "Slider")
	slider.initial_value = 0
	slider.start_open = true
	var book: Node = await book_with([mark, slider])
	book.set_process(false)
	var layer: Node = book.get_ui_layer()
	mark.events = {"shown_changed": [{"do": "SetVariable", "variable": "visits", "operation": "Add", "expression": "1"}]}
	slider.events = {"value_changed": [{"do": "SetVariable", "variable": "moves", "operation": "Add", "expression": "1"}]}
	layer.events = {"variables_changed": [link("Root/Mark", "SetShown", {"value": "unlocked"})],
		"started": [link("Root/Slider", "AddValue", {"value": "1"})]}
	book.set_variable("visits", 0)
	book.set_variable("moves", 0)
	book.set_variable("unlocked", true)
	await frames(4)
	check(mark.visible and book.get_variable("visits") == 1, "A normal chain counts once")
	for i in 3:
		check(book.seek_segment(0), "Seek")
		await frames(4)
		check(mark.visible and book.get_variable("visits") == 1 and book.get_variable("moves") == 0, "Restoring does not add to variables")
	var mark_data: Dictionary = book.capture_bookmark()
	check(book.restore_bookmark(mark_data), "Restore a bookmark with links")
	await frames(5)
	check(mark.visible and book.get_variable("visits") == 1 and book.get_variable("moves") == 0, "Bookmark restores the same values")
	slider.value = 10
	await frames(3)
	check(book.get_variable("moves") == 1, "A later input still counts")
	book.free()

# Links which lead to each other come to rest.
func check_circle() -> void:
	var a := named(NovelicaSlider.new(), "A")
	var b := named(NovelicaSlider.new(), "B")
	for node in [a, b]:
		node.max_value = 10; node.initial_value = 0; node.start_open = true
	a.events = {"value_changed": [link("../B", "SetValue", {"value": "value"})]}
	b.events = {"value_changed": [link("../A", "SetValue", {"value": "value"})]}
	var x := named(NovelicaStoryPanel.new(), "X")
	x.duration = 0.0
	var book: Node = await book_with([a, b, x])
	a.value = 7
	await frames(6)
	check(a.value == 7.0 and b.value == 7.0, "Both the same")
	book.set_process(false)
	a.events = {"value_changed": [link(".", "SetValue", {"value": "1 - value"})]}
	var calls := [0]
	a.value_changed.connect(func(_v): calls[0] += 1)
	a.value = 1
	await frames(75)
	check(calls[0] == Links.DEEPEST, "An alternating loop stops across frames %s" % [calls])
	a.events = {}
	a.value = 5
	await frames()
	check(calls[0] == Links.DEEPEST + 1, "A new input begins a new chain")
	book.get_ui_layer().events = {"variables_changed": [{"do":"SetVariable", "variable":"turns", "expression":"1", "operation":"Add"}]}
	book.set_variable("turns", 0)
	await frames(75)
	check(book.get_variable("turns") == Links.DEEPEST, "Variable changes stop as well")
	var ui: Node = book.get_ui_layer()
	ui.events = {"pause_changed": [link("Root/X", "ToggleShown")]}
	calls[0] = 0
	ui.pause_changed.connect(func(_v): calls[0] += 1)
	Links.show(x, true)
	await frames(75)
	check(calls[0] == Links.DEEPEST, "Opening and closing a panel also has a limit")
	book.free()

# The same counters on a screen. Its variables belong to the player.
func check_screen() -> void:
	var data := {"ui_version": 2, "books": [{"book": "BookmarkDemo", "scene": "res://Examples/BookmarkDemoBook.tscn"}], "variables": [{"name": "count", "type": "Number", "initial": 5}], "screens": {"Title": {"events": {"opened": [{"do": "SetVariable", "variable": "visits", "operation": "Add", "expression": "1"}], "variables_changed": [{"target": "Done", "do": "SetShown", "value": "count >= 7"}]},
		"elements": [{"name": "Plus", "type": "Button", "settings": {"text": "+"}, "events": {"pressed": [{"do": "SetVariable", "variable": "count", "operation": "Add", "expression": "1"}, {"target": "Level", "do": "AddValue", "value": "1"}]}},
			{"name": "Count", "type": "Text", "settings": {"text": "{count}回"}}, {"name": "Done", "type": "Text", "visible": false, "settings": {"text": "済"}},
			{"name": "Level", "type": "Slider", "settings": {"max_value": 10, "initial_value": 0, "start_open": true}, "events": {"value_changed": [{"target": "Number", "do": "SetText", "text": "{value}"}]}}, {"name": "Number", "type": "Text", "settings": {"text": "-"}}]}, "Other": {}}}
	var reader := Screens.new()
	reader.resolve(JSON.parse_string(JSON.stringify(data)))
	check(reader.error.is_empty() and reader.warnings.is_empty(), "The file: %s %s" % [reader.error, reader.warnings])
	for bad in [[{"name": "a b", "type": "Number", "initial": 0}], [{"name": "a", "type": "Number", "initial": "x"}], [{"name": "a", "save_in": "System"}], [1]]:
		reader.resolve(JSON.parse_string(JSON.stringify(data.merged({"variables": bad}, true))))
		check(not reader.error.is_empty(), "Reject %s" % [bad])
	FileAccess.open(folder + "/Screens.json", FileAccess.WRITE).store_string(Screens.write(data))
	var open := func() -> Node:
		var player := Player.new()
		player.screens_file = folder + "/Screens.json"
		player.save_folder = folder + "/saves"
		player.transition = 0.0
		root.add_child(player)
		return player
	var game: Node = open.call()
	await frames(4)
	var title: Node = game.get_node("Title")
	check(game.get_variable("count") == 5 and title.get_node("Count").text == "5回" and game.get_variable("visits") == 1 and not title.get_node("Done").visible, "At first: %s %s" % [game.shared, title.get_node("Count").text])
	title.get_node("Plus").press()
	title.get_node("Plus").press()
	await frames()
	check(is_same(game.get_variable("count"), 7) and title.get_node("Count").text == "7回" and title.get_node("Done").visible and title.get_node("Number").text == "2", "Both counters: %s %s" % [title.get_node("Count").text, title.get_node("Number").text])
	check(not game.set_variable("count", "text") and not game.last_error.is_empty(), "Keeps its type")
	game.open_screen("Other")
	await frames()
	game.back()
	await frames()
	check(title.get_node("Done").visible and title.get_node("Number").text == "-" and game.get_variable("visits") == 2, "A screen begins anew, its variables stay: %s" % [game.shared])
	var text := ScreenFile.new().text_of(game)
	check(ScreenFile.same(text, FileAccess.get_file_as_string(folder + "/Screens.json")) or JSON.parse_string(text).variables == JSON.parse_string(JSON.stringify(data)).variables, "Written: " + text.left(200))
	await create_timer(0.7).timeout
	game.free()
	await frames()
	game = open.call()
	await frames(4)
	check(game.get_variable("count") == 7 and game.get_node("Title/Count").text == "7回", "Kept for the next time: %s" % [game.shared])
	game.free()
