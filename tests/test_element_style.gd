extends SceneTree
# Elements without a style, and with values of their own over their style.
const Inside = preload("res://tests/helpers/Inside.gd")
const UiFile = preload("res://Core/UI/UiFile.gd")
const Screens = preload("res://Core/UI/UiScreens.gd")
const UiStyle = preload("res://Core/UI/UiStyle.gd")
const Styles = preload("res://Runtime/Godot/UI/UiStyles.gd")
const Elements = preload("res://Runtime/Godot/UI/UiElements.gd")
const BAR := {"name": "SeekBar", "type": "SeekBar"}
var failures := 0

func check(ok: bool, message: String) -> void:
	if ok: return
	failures += 1
	printerr("FAIL: " + message)

func _initialize() -> void: run.call_deferred()

func run() -> void:
	check_files()
	check_styles()
	await check_presses()
	await check_elements()
	print("Element style ", "PASS" if failures == 0 else "FAIL")
	quit(0 if failures == 0 else 1)

func file(elements: Array, version := 3) -> String: return JSON.stringify({"ui_version": version, "elements": [BAR] + elements})

func check_files() -> void:
	var reader := UiFile.new()
	var look := {"button": {"look": {"font_size": 60, "normal": {"color": "#204060"}}}}
	for ok in [{"name": "A", "type": "Button", "changes": look}, {"name": "A", "type": "Button", "settings": {"design": 0}}, {"name": "A", "type": "Panel", "changes": {"panel": {"look": {"normal": {"radius": 9}}}}},
			{"name": "A", "type": "Dropdown", "changes": {"button": {"arrow": "UI/Arrow.png"}}}, {"name": "A", "type": "TextInput", "changes": {"submit": {"design": 2}}}]:
		reader.read(file([ok]))
		check(reader.error.is_empty(), "Accept %s: %s" % [ok, reader.error])
	for bad in [{"name": "A", "type": "Text", "changes": look}, {"name": "A", "type": "Panel", "changes": look}, {"name": "A", "type": "Button", "changes": {"button": {"look": {"font_size": "x"}}}}, {"name": "A", "type": "Button", "changes": 1}]:
		reader.read(file([bad]))
		check(not reader.error.is_empty(), "Reject %s" % [bad])
	# What was an area is a button without a style. On a screen as well.
	for version in [1, 2]:
		var read := reader.read(file([{"name": "A", "type": "Button", "settings": {"area": true, "design": 2}}, {"name": "B", "type": "Button", "settings": {"area": false, "design": 2}}], version))
		check(read[1].settings == {"design": 0.0} and read[2].settings == {"design": 2.0}, "Areas of version %d: %s %s" % [version, read, reader.error])
	var screens := Screens.new()
	var read_screens := screens.resolve(JSON.parse_string(JSON.stringify({"ui_version": 2, "screens": {"Title": {"elements": [{"name": "A", "type": "Button", "settings": {"area": true}}]}}})))
	check(screens.error.is_empty() and read_screens.screens.Title.elements[0].settings == {"design": 0.0}, "Area of a screen: " + screens.error)
	# The version only rises for what needs it.
	check(UiFile.version_for([{"name": "A", "type": "Text"}]) == 1 and UiFile.version_for([{"name": "A", "type": "BackButton", "settings": {"design": 1}}]) == 2, "Older versions")
	check(UiFile.version_for([{"name": "A", "type": "Group", "children": [{"name": "B", "type": "Button", "changes": look}]}]) == 3 and UiFile.version_for([{"name": "B", "type": "Button", "settings": {"design": 0}}]) == 3, "Version 3")
	check(Screens.version_for({}) == 2 and Screens.version_for({"T": {"elements": [{"name": "B", "type": "Button", "changes": look}]}}) == 3, "Version of the screens")
	check(Screens.files({"elements": [{"changes": {"button": {"look": {"font": "a.ttf", "normal": {"image": "b.png"}}, "arrow": "c.png"}}}]}).map(func(item): return item[1]) == ["a.ttf", "b.png", "c.png"], "Files in the changes")
	# None has a number, but no place in Style.json.
	var style := UiStyle.new()
	style.read('{"ui_version": 1, "designs": {"Button0": {}}}', UiStyle.standard())
	check(not style.error.is_empty() and "Button0" not in UiStyle.names() and UiStyle.frame_of("Button0") == "Button" and UiStyle.frame_of("Panel0").is_empty(), "None is not in Style.json")

func check_styles() -> void:
	var base := Styles.standard()
	var changes := {"button": {"look": {"font_size": 60, "normal": {"color": "#204060"}}}}
	var own: Styles = base.with("Button1", changes)
	check(base.with("Button1", {}) == base and base.with("Button1", changes) == own, "Only made where it is needed, and once")
	check(own.theme.get_font_size("font_size", "LookButton1Button") == 60 and own.theme.get_stylebox("normal", "LookButton1Button").bg_color == Color("#204060"), "Has the changes")
	check(base.theme.get_font_size("font_size", "LookButton1Button") != 60 and base.look("Button1", "button").font_size != 60, "The style stays")
	check(own.only("LookButton2Button") == base.only("LookButton2Button") and own.only("LookButton1Button") != base.only("LookButton1Button"), "Others come from the style")
	check(Styles.standard(0.5).with("Button1", changes).theme.get_font_size("font_size", "LookButton1Button") == 30, "In a game drawn for another size")
	# Nothing is kept once nobody uses it.
	var weak: WeakRef = weakref(own)
	own = null
	check(weak.get_ref() == null, "Goes with the last element")

func click(at: Vector2) -> void:
	for pressed in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.position = at
		event.global_position = at
		event.pressed = pressed
		root.push_input(event, true)
		await process_frame

# All ways to a button which is not seen take presses on their whole place.
func check_presses() -> void:
	root.size = Vector2i(1000, 1000)
	var ways := {"None": [0, {}], "Color": [1, {"button": {"size": [300, 200], "look": {"text_color": "#ffffff00", "normal": {"color": "#00000000", "border": 0, "text_color": "#ffffff00"}}}}],
		"Image": [1, {"button": {"look": {"normal": {"image": "UI/BarBg.png", "tint": "#ffffff00"}}}}]}
	check(ResourceLoader.exists("res://Assets/UI/BarBg.png"), "Sample")
	for way in ways:
		var button := NovelicaButton.new()
		button.text = "見えない"
		button.position = Vector2(100, 100)
		button.size = Vector2(300, 200)
		button.design = ways[way][0]
		button.changes = ways[way][1]
		root.add_child(button)
		await process_frame
		await process_frame
		var pressed := [0]
		Inside.button(button).pressed.connect(func(): pressed[0] += 1)
		for at in [Vector2(105, 105), Vector2(250, 200), Vector2(395, 295)]: await click(at)
		check(pressed[0] == 3, "%s takes %d of 3 presses, in %s" % [way, pressed[0], Inside.button(button).get_global_rect()])
		await click(Vector2(405, 305))
		check(pressed[0] == 3, way + " ends at its edge")
		if way == "None":
			check(button.size == Vector2(300, 200) and button.get_combined_minimum_size().y < 5.0 and Inside.button(button).text.is_empty(), "None needs no room: %s" % button.get_combined_minimum_size())
			check(Inside.button(button).focus_mode == Control.FOCUS_NONE and button._unseen(), "And no key")
			button.changes = {"button": {"look": {"text_color": "#ff0000"}}}
			check(Inside.button(button).text == "見えない" and not button._unseen() and Inside.button(button).get_theme_color("font_color") == Color.RED, "With a color its text is seen")
			button.changes = {"button": {"look": {"normal": {"color": "#00ff00"}}}}
			check(Inside.button(button).text.is_empty() and not button._unseen() and Inside.button(button).get_theme_stylebox("hover").bg_color == Color.GREEN, "Or its box")
		button.free()

func check_elements() -> void:
	var book: Node = load("res://Examples/InputKitDemo.tscn").instantiate()
	root.add_child(book)
	await process_frame
	var ui: Node = book.get_node("UI")
	var elements := Elements.new()
	var plain: Array = Elements.plain(elements.export_elements(ui))
	check(plain.all(func(item): return not item.has("changes")), "Nothing new in an older work")
	var changes := {"button": {"look": {"font_size": 61.0, "normal": {"color": "#204060"}}}}
	var bar := {"bar": {"look": {"track": {"color": "#112233"}}}}
	var more := plain.duplicate(true) + [{"name": "One", "type": "Button", "settings": {"text": "a"}, "changes": changes}, {"name": "Two", "type": "Button", "settings": {"text": "b"}}, {"name": "Nothing", "type": "Button", "settings": {"design": 0.0}},
		{"name": "Window", "type": "InputPanel", "changes": {"panel": {"look": {"normal": {"color": "#445566"}}}, "timer": {"look": {"fill": {"color": "#778899"}}}}}]
	for item in more:
		if item.type == "SeekBar": item.changes = bar
	check(elements.apply(ui, UiFile.write(more)), "Applied: " + elements.error)
	await process_frame
	var at := func(name: String) -> Node: return ui.get_node("Root/" + name)
	check(Inside.button(at.call("One")).get_theme_font_size("font_size") == 61 and Inside.button(at.call("Two")).get_theme_font_size("font_size") != 61, "Only one element changes")
	check(at.call("Window")._back.get_theme_stylebox("panel").bg_color == Color("#445566") and at.call("Window")._timer.get_theme_stylebox("fill").bg_color == Color("#778899"), "A Panel and its time")
	check(ui.seek_bar.get_theme_stylebox("slider").bg_color == Color("#112233"), "The seek bar")
	check(at.call("Nothing").design == 0 and at.call("Nothing")._unseen(), "Without a style")
	var written: Array = Elements.plain(elements.export_elements(ui))
	var by_name := {}
	for item in written: by_name[item.name] = item
	check(by_name.One.changes == changes and by_name.SeekBar.changes == bar and by_name.Nothing.settings.design == 0.0 and not by_name.Two.has("changes") and not by_name.Nothing.settings.has("area"), "Written: %s" % [by_name.One])
	var text := UiFile.write(written)
	check(text.contains('"ui_version": 3') and elements.apply(ui, text) and Elements.plain(elements.export_elements(ui)) == written, "The same again")
	# Another look alone does not make the parts anew, another size does.
	var painted: Control = at.call("One")
	var part: Button = Inside.button(painted)
	painted.changes = {"button": {"look": {"font_size": 44, "normal": {"color": "#010203"}}}}
	check(Inside.button(painted) == part and part.get_theme_font_size("font_size") == 44 and part.get_theme_stylebox("normal").bg_color == Color("#010203"), "Only painted")
	painted.changes = {}
	check(Inside.button(painted) == part and part.get_theme_font_size("font_size") == Inside.button(at.call("Two")).get_theme_font_size("font_size"), "And back to its style")
	painted.changes = {"button": {"size": [500, 90]}}
	check(Inside.button(painted) != part, "Made anew")
	painted.changes = changes
	# Another style keeps them, and without them it is the style alone.
	at.call("One").design = 2
	check(Inside.button(at.call("One")).get_theme_font_size("font_size") == 61, "They stay with another style")
	check(elements.apply(ui, UiFile.write(plain)) and Elements.plain(elements.export_elements(ui)) == plain and ui.seek_bar_changes.is_empty(), "And back")
	# A scene from before, and a panel cannot be without a style.
	var old := NovelicaButton.new()
	old.design = 2
	old.set("area", true)
	check(old.design == 0 and not old.area, "Area in a scene")
	# As the scene has it, in any order.
	var later := NovelicaButton.new()
	later.set("area", true)
	later.design = 2
	root.add_child(later)
	check(later.design == 0 and later._unseen(), "In any order")
	later.design = 1
	check(later.design == 1, "And can have a style again")
	later.free()
	var holder := Control.new()
	var oldest: Control = load("res://Runtime/Godot/UI/Kit/MenuButton.gd").new()
	oldest.name = "Touch"
	oldest.action = "Actions"
	oldest.area = true
	oldest.design = 3
	holder.add_child(oldest)
	var keeper := NovelicaUI.new()
	load("res://Runtime/Godot/UI/Legacy.gd").upgrade(holder, keeper, false)
	keeper.free()
	check(oldest is NovelicaButton and oldest.design == 0, "An area of ui_version 1")
	holder.free()
	# A panel which a condition opened stays until the condition changes. Others
	# only learn that the story waits.
	holder = Control.new()
	var tied := NovelicaPanel.new()
	tied.condition = "Result == 1"
	var free := NovelicaPanel.new()
	free.pauses_story = false
	for item in [[tied, "Tied"], [free, "Free"]]:
		item[0].name = item[1]
		item[0].closable = true
		item[0].close_after = 2.0
		item[0].start_open = true
		holder.add_child(item[0])
	keeper = NovelicaUI.new()
	load("res://Runtime/Godot/UI/Legacy.gd").upgrade(holder, keeper, false)
	keeper.free()
	check(not tied.closable and tied.close_after == 0.0 and not tied.start_open and tied.condition.is_empty(), "A panel with a condition")
	check(free.closable and free.close_after == 2.0 and free.start_open and free.pauses_story, "A panel without one")
	holder.free()
	var panel := NovelicaPanel.new()
	panel.design = 0
	check(panel.design == 1, "A Panel has a style")
	old.free()
	panel.free()
	book.free()
