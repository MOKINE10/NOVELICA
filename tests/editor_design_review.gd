@tool
extends "res://tests/editor_block_review.gd"
# Run only as a temporary plugin in an isolated project copy.
const Data = preload("res://addons/novelica_block/DesignData.gd")
const Links = preload("res://addons/novelica_block/DesignLinks.gd")
const Styles = preload("res://Runtime/Godot/UI/UiStyles.gd")
const WORK := "res://Assets/Books/BookDemo"

func text(path: String) -> String: return FileAccess.get_file_as_string(path)

func opened(frame: String, folder: String) -> Control:
	Links.open(frame, folder)
	await settle(10)
	return EditorInterface.get_edited_scene_root()

func _run() -> void:
	# Saving without a change leaves every file as it is.
	for frame in ["Button1", "Toggle4", "Slider1", "TextInput3", "Gauge2", "Choice1", "PlaybackButtons2", "SeekBar1", "BookList2", "BookmarkList1", "Dialog2", "Menu1", "Screen2", "Settings1", "Slides2", "StoryButtons2", "Page1", "Gallery2", "Encyclopedia1"]:
		var scene := Data.scene_path(frame, "")
		var before := [text(Styles.STANDARD), text(scene)]
		var root: Control = await opened(frame, "")
		check(root != null and root.scene_file_path == scene, "Open " + frame)
		check(EditorInterface.save_scene() == OK, "Save " + frame)
		await settle()
		check(text(Styles.STANDARD) == before[0], frame + " keeps Style.json")
		# Godot adds the ids of the script by itself.
		check(not text(scene).contains("StyleBox") and not text(scene).contains("theme_override"), frame + ": the design is not in the scene")
		check(root._nodes.keys().all(func(part): return root._nodes[part].get(root._items(part)[0]) != null), "The design is still shown after saving")
	# The shared Button 2.
	var root: Control = await opened("Button2", "")
	var main: Button = root.part_node("button")
	main.size = Vector2(500, 120)
	main.get_theme_stylebox("normal").bg_color = Color("#123456")
	main.get_theme_stylebox("normal").corner_radius_top_left = 30
	main.add_theme_font_size_override("font_size", 50)
	EditorInterface.save_scene()
	await settle()
	var shared: Dictionary = Styles.standard().data
	check(shared.designs.Button2.button.size == [500.0, 120.0], "Size of the button")
	check(shared.designs.Button2.button.look.normal.color == "#123456" and shared.designs.Button2.button.look.normal.radius == [30.0, 12.0, 12.0, 12.0] and shared.designs.Button2.button.look.font_size == 50.0, "Look of the button")
	check(shared.designs.Button1.button.look.font_size == 34.0 and shared.designs.Button2.has("bar"), "Nothing else changes")
	# A slider with its knob, and the button it is confirmed with.
	root = await opened("Slider2", "")
	root.set("knob/size", 60.0)
	root.set("knob/color", Color("#ff0000"))
	root.set("submit/design", 3)
	root.part_node("slider").size = Vector2(800, 60)
	EditorInterface.save_scene()
	await settle()
	var slider: Dictionary = Styles.standard().data.designs.Slider2
	check(slider.slider.look.knob.size == 60.0 and slider.slider.look.knob.color == "#ff0000" and slider.slider.size == [800.0, 60.0] and slider.submit.design == 3.0, "Slider: " + str(slider.slider))
	# The sound of a press is a part of the design.
	root = await opened("Button3", "")
	check(root.get("button/sound") == null and root.get_property_list().any(func(p): return p.name == "button/sound"), "Sound in the Inspector")
	root.set("button/sound", load("res://Assets/Audio/Tap.wav"))
	EditorInterface.save_scene()
	await settle()
	check(Styles.standard().data.designs.Button3.button.get("sound") == "Audio/Tap.wav" and root.get("button/sound") is AudioStream, "Sound of a button")
	root.set("button/sound", null)
	EditorInterface.save_scene()
	await settle()
	check(not Styles.standard().data.designs.Button3.button.has("sound"), "And none again")
	root = await opened("Toggle1", "")
	root.set("option/mark_on", "★ ")
	EditorInterface.save_scene()
	await settle()
	check(Styles.standard().data.designs.Toggle1.option.marks == ["○  ", "★ "], "Marks of a toggle")
	# The options of one Book.
	var standard := text(Styles.STANDARD)
	root = await opened("Choice1", WORK)
	check(root.folder() == WORK and root.scene_file_path == "res://Books/BookDemo/Designs/Choice1.tscn", "Scene of the Book")
	EditorInterface.save_scene()
	await settle()
	check(not FileAccess.file_exists(WORK + "/Style.json"), "The same design needs no file")
	main = root.part_node("option")
	main.size = Vector2(600, 100)
	root.set("options/direction", 2)
	root.set("options/gap", Vector2(10, 20))
	var picture := StyleBoxTexture.new()
	picture.texture = load("res://Assets/UI/SystemButton.png")
	picture.set_texture_margin_all(12)
	for side in 4: picture.set_content_margin(side, main.get_theme_stylebox("normal").get_margin(side))
	main.add_theme_stylebox_override("normal", picture)
	EditorInterface.save_scene()
	await settle()
	var own: Dictionary = JSON.parse_string(text(WORK + "/Style.json"))
	check(own.designs.keys() == ["Choice1"] and own.designs.Choice1.options == {"direction": "grid", "gap": [10.0, 20.0]} and own.designs.Choice1.option.size == [600.0, 100.0] and own.designs.Choice1.size() == 2, "Only the difference: " + str(own.designs))
	check(own.designs.Choice1.option.look.keys() == ["normal"] and own.designs.Choice1.option.look.normal.image == "UI/SystemButton.png", "Only the changed look: " + str(own.designs))
	check(text(Styles.STANDARD) == standard, "The shared design stays")
	check(Styles.at(WORK).design("Choice1").option.size == [600.0, 100.0] and Styles.standard().design("Choice1").option.size == [720.0, 96.0], "The Book uses its own")
	# Closing and opening shows what the files say.
	EditorInterface.close_scene()
	await settle(10)
	root = await opened("Choice1", WORK)
	check(root.part_node("option").size == Vector2(600, 100) and root.get("options/direction") == 2 and root.get("options/gap") == Vector2(10, 20) and root.part_node("option").get_theme_stylebox("normal") is StyleBoxTexture, "Opens the saved design")
	# An image outside Assets cannot be used by another runtime.
	var before := text(WORK + "/Style.json")
	picture = StyleBoxTexture.new()
	picture.texture = load("res://icon.svg")
	if picture.texture != null:
		root.part_node("option").add_theme_stylebox_override("normal", picture)
		check(not root.save_design().is_empty() and text(WORK + "/Style.json") == before, "Reject an image outside Assets")
	EditorInterface.edit_node(root)
	await settle()
	var reset: Button = find_panel(EditorInterface.get_inspector(), "res://addons/novelica_block/DesignLinks.gd").get_child(1)
	reset.pressed.emit()
	await settle()
	check(root.get("options/direction") == 0 and root.part_node("option").size == Vector2(720, 96) and root.part_node("option").get_theme_stylebox("normal") is StyleBoxFlat, "Use Shared Design")
	var manager := EditorInterface.get_editor_undo_redo()
	var undo := manager.get_history_undo_redo(manager.get_object_history_id(root))
	undo.undo()
	check(root.get("options/direction") == 2 and root.part_node("option").size == Vector2(600, 100) and root.part_node("option").get_theme_stylebox("normal") is StyleBoxTexture, "Undo")
	undo.redo()
	EditorInterface.save_scene()
	await settle()
	check(not text(WORK + "/Style.json").contains("Choice"), "Back to the shared design: " + text(WORK + "/Style.json"))
	# A part which the author adds uses the design. Loaded ones stay as they are.
	EditorInterface.open_scene_from_path("res://Examples/InputKitDemo.tscn")
	await settle(10)
	var book := EditorInterface.get_edited_scene_root()
	var ui := book.get_node("UILayer/Root")
	check(ui.get_node("Season").sizing == "Fit Node", "Loaded part")
	var button := NovelicaPressButton.new()
	ui.add_child(button)
	button.owner = book
	await settle()
	check(button.sizing == "Design" and button.size == Vector2(360, 88), "New part: " + str(button.size))
	for object in [button, book, root]:
		var inspector := EditorInterface.get_inspector()
		EditorInterface.edit_node(object) if object != root else null
		await settle()
		if object != root: check(find_panel(inspector, "res://addons/novelica_block/DesignLinks.gd") != null, "Design buttons in the Inspector")
	print("DESIGN REVIEW ", "PASS" if failures == 0 else "FAIL")
	get_tree().quit(0 if failures == 0 else 1)
