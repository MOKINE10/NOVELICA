@tool
extends "res://tests/editor_block_review.gd"
# Run only as a temporary plugin in an isolated project copy.
# The order and the reference of a design, the display of a game, and the
# preview of a Block on screens of other shapes.
const Data = preload("res://addons/novelica_block/DesignData.gd")
const Links = preload("res://addons/novelica_block/DesignLinks.gd")
const Styles = preload("res://Runtime/Godot/UI/UiStyles.gd")
const View = preload("res://Runtime/Godot/Game/ScreenView.gd")
const FILE := "res://Assets/UI/GameDemo/GameDemo.json"

func text(path: String) -> String: return FileAccess.get_file_as_string(path)

func save() -> void:
	EditorInterface.save_scene()
	await settle()

func check_design() -> void:
	var before := text(Styles.STANDARD)
	Links.open("PlaybackButtons1", "")
	await settle(10)
	var root: Control = EditorInterface.get_edited_scene_root()
	check(root.get("body/order") == PackedStringArray(["previous", "restart", "pause", "next"]) and root.get("screen/position_from") == 0 and root.get("screen/layer") == 0, "The usual values are shown: %s" % [root.get("body/order")])
	var places := func(): return root.TREES.PlaybackButtons.slice(1).map(func(part): return root._copies[part][0].position.x)
	var first: Array = places.call()
	check(first[0] < first[1] and first[1] < first[2] and first[2] < first[3], "The usual order: %s" % [first])
	root.set("body/order", PackedStringArray(["next", "pause", "restart", "previous"]))
	root.set("screen/position_from", root.UiStyle.references().find("bottom_right"))
	root.set("screen/layer", 5)
	await settle()
	var second: Array = places.call()
	check(second[0] > second[1] and second[1] > second[2] and second[2] > second[3], "The preview follows: %s" % [second])
	await save()
	var design: Dictionary = Styles.standard().data.designs.PlaybackButtons1
	check(design.body.order == ["next", "pause", "restart", "previous"] and design.screen.reference == "bottom_right" and design.screen.layer == 5, "Written to Style.json: %s" % [design.get("screen")])
	root.set("body/order", PackedStringArray(["next", "nothing"]))
	await save()
	check(Styles.standard().data.designs.PlaybackButtons1.body.order.size() == 4, "An unknown part is not saved")
	root.set("body/order", PackedStringArray(["previous", "restart", "pause", "next"]))
	await save()
	Links.open("Menu1", "")
	await settle(10)
	root = EditorInterface.get_edited_scene_root()
	check(root.get("page/order") == PackedStringArray(["title", "buttons"]) and not root.get_property_list().any(func(p): return p.name.begins_with("screen/")), "A frame over the whole screen has no reference")
	var file := FileAccess.open(Styles.STANDARD, FileAccess.WRITE)
	file.store_string(before)
	file.close()
	Styles.renew()

func check_screens() -> void:
	Links.open_screens(FILE)
	await settle(20)
	var root: Control = EditorInterface.get_edited_scene_root()
	var before := text(FILE)
	await save()
	check(text(FILE) == before and root.get("display/fit") == "Contain", "Nothing is written unless changed")
	root.set("display/fit", "Responsive")
	root.set("display/ui_scale", 110.0)
	root.set("display/widest", Vector2(21, 9))
	root.set("display/bars", Color("#224466"))
	root.set("display/bars_image", load("res://Assets/Bg/genkan.png"))
	root.set("show_shape", "4:3")
	await settle()
	check(root.problem.is_empty() and is_equal_approx(root._game.size.x / root._game.size.y, 4.0 / 3.0), "Shown as 4:3: %s %s" % [root._game, root.problem])
	var contents: Control = root._preview.get_child(0)
	check(contents.size.is_equal_approx(Vector2(1920, 1440)), "The screen gets the room of the shape: %s" % contents.size)
	root.set("show_screen", root.STORY)
	await settle()
	check(root._preview != null and is_equal_approx(root._preview.size.x, 1920.0 / 1.1), "Buttons over the story are larger")
	await save()
	var display: Dictionary = JSON.parse_string(text(FILE)).get("display", {})
	check(display == {"fit": "Responsive", "ui_scale": 110.0, "widest": [21.0, 9.0], "bars": "#224466", "bars_image": "Bg/genkan.png"}, "Written: %s" % display)
	root.set("display/fit", "Contain")
	for item in [["ui_scale", 100.0], ["widest", Vector2(12, 5)], ["bars", Color.BLACK], ["bars_image", null]]: root.set("display/" + item[0], item[1])
	await save()
	check(not JSON.parse_string(text(FILE)).has("display"), "The usual display is not written: %s" % [JSON.parse_string(text(FILE)).get("display")])

func check_block() -> void:
	EditorInterface.open_scene_from_path("res://Books/SuKawaii.tscn")
	await settle(20)
	var root: Control = EditorInterface.get_edited_scene_root()
	var block: Control = null
	for section in root.get_sections():
		for segment in section.get_segments():
			for item in segment.get_blocks():
				if block == null and item.objects.any(func(entry): return entry != null and entry.kind == "main_text"):
					block = item
					EditorInterface.edit_node(segment)
	await settle(10)
	EditorInterface.edit_node(block)
	await settle(10)
	var index: int = block.objects.find_custom(func(entry): return entry != null and entry.kind == "main_text")
	var obj: Control = block.get_object(index)
	check(obj != null, "A Block with a text is shown")
	if obj == null: return
	var usual: Vector2 = obj._obj_child.window.position
	View.shared().show_preview(Vector2(1920, 1440), {"fit": "Responsive"})
	await settle()
	obj = block.get_object(index)
	check(obj._obj_child.window.position.is_equal_approx(usual + Vector2(0, 360)) and is_equal_approx(obj.scale.x, 0.75), "The text window on 4:3: %s %s" % [obj._obj_child.window.position, obj.scale])
	check(is_instance_valid(block._edge) and is_equal_approx(block.get_node("Bg").position.x, 240.0), "The rest is covered: %s" % block.get_node("Bg").position)
	View.shared().show_preview(Vector2.ZERO)
	await settle()
	obj = block.get_object(index)
	check(obj._obj_child.window.position == usual and obj.scale == Vector2.ONE and not is_instance_valid(block._edge), "As edited again")
	var packed := PackedScene.new()
	packed.pack(root)
	check(packed.can_instantiate(), "The scene can still be saved")

func _run() -> void:
	await check_design()
	await check_screens()
	await check_block()
	print("Editor display review: %s (%d failures)" % ["PASS" if failures == 0 else "FAIL", failures])
	get_tree().quit(0 if failures == 0 else 1)
