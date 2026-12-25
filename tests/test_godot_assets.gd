extends SceneTree

const Assets = preload("res://Core/Assets/AssetReference.gd")
const Adapter = preload("res://Runtime/Godot/Text/GodotAssets.gd")
const Scenario = preload("res://Runtime/Godot/Text/Scenario.gd")
const Section = preload("res://Runtime/Godot/Book/Section.gd")
const Text = preload("res://Runtime/Godot/Text/BookText.gd")
const Values = preload("res://Runtime/Godot/Text/Values.gd")
const Session = preload("res://Runtime/Godot/Audio/AudioSession.gd")
const Fg = preload("res://Runtime/Godot/Obj/NodeObjFg.gd")
const ROOM := "res://Assets/Bg/classroom1.png"
const OTHER := "res://Assets/Bg/classroom2.png"
var failures := 0

func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)

func check_mapping() -> void:
	var a := Scenario.new()
	var b := Scenario.new()
	check(a.assets.bind_asset("Bg", "room.day", ROOM), "First binding")
	check(b.assets.bind_asset("Bg", "room.day", OTHER), "Independent second binding")
	check(a.assets.bind_asset("Img", "room.day", OTHER), "Separate namespaces for the same name")
	check(not a.assets.bind_asset("Bg", "room.day", OTHER), "Conflicting ID rejected")
	check(not a.assets.bind_asset("Bg", "another", ROOM), "Do not lose the original ID on export")
	check(not a.assets.bind_asset("Img", "@detail", ROOM), "Embedded name reserved")
	check(not a.assets.bind_asset("Img", "escape", "res://Resources/../Scenes/a.png"), "Binding cannot bypass folder constraints")
	var source := "[Segment s]\n[Block b]\n[Bg]room.day\n[O Art] [Type]Img [Img]room.day\n"
	for parser in [a, b]:
		var section := Section.new()
		var input := source if parser == a else source.get_slice("[O Art]", 0)
		for segment in parser.parse(input, "ids.txt"): section.add_child(segment)
		check(parser.error.is_empty() and section.get_segments().size() == 1, "Resolve ID through adapter: " + parser.error)
		if not section.get_segments().is_empty():
			var block = section.get_segments()[0].get_blocks()[0]
			check(block.bg_image.resource_path == (ROOM if parser == a else OTHER), "Same ID resolves independently")
			var output: String = parser.write(section)
			check(output.contains("[Bg]room.day") and not output.contains("res://"), "Retain bound ID on export")
			if parser == a:
				check(block.objects[0].image.resource_path == OTHER and output.contains("[Img]room.day"), "Different image sharing a name")
		section.free()

# Inside Godot, in the files, and as older works say it.
func check_places() -> void:
	for place in [[ROOM, "Bg/classroom1.png", "res://Resources/Assets/Bg/classroom1.png"],
			["res://Assets/Font/mplus-1c-regular.ttf", "Font/mplus-1c-regular.ttf", "res://Resources/mplus-1c-regular.ttf"],
			["res://Assets/UI/window1.png", "UI/window1.png", "res://Resources/window1.png"],
			["res://Assets/Img/white.png", "Img/white.png", "res://Resources/Assets/BasicImages/white.png"],
			["res://Assets/UI/bar.png", "UI/bar.png", "res://Resources/bar.png"],
			["res://Assets/Fg/", "Fg/", "res://Resources/Assets/Fg/"], ["res://Assets/Fg/su", "Fg/su", "res://Resources/Assets/Fg/su"]]:
		check(Adapter.stored_path(place[0]) == place[1] and Adapter.stored_path(place[2]) == place[1], "Stored place of " + place[0])
		check(Adapter.runtime_path(place[1]) == place[0] and Adapter.runtime_path(place[2]) == place[0], "Runtime place of " + place[0])
	check(Adapter.current_path("res://Resources/Assets/Image/white.png") == "res://Assets/Img/white.png", "Former folder of pictures")
	check(Adapter.runtime_path("") == "" and Adapter.stored_path("") == "", "No asset")
	check(Adapter.runtime_path("res://Resources/absent.png") == "res://Resources/absent.png", "A missing asset is named as written")
	check(Adapter.runtime_path("res://Resources/CharacterSettings.tres") == "res://Runtime/Godot/Character/CharacterSettings.tres", "Shared characters")
	var adapter := Adapter.new()
	for item in [["Bg", "Bg/classroom1.png", ROOM], ["Bg", "classroom1.png", ROOM], ["Img", "Bg/classroom1.png", ROOM], ["Font", "mplus-1c-regular.ttf", "res://Assets/Font/mplus-1c-regular.ttf"],
			["bg_mask", "Assets/BasicImages/clear", "res://Assets/Img/clear.png"], ["Bg", "Bg/absent.png", "res://Assets/Bg/absent.png"], ["Video", "Motion", "res://Assets/Video/Motion.ogv"]]:
		check(adapter.resolve(Assets.from_tag(item[0], item[1], 1)).get("path") == item[2], "Resolve " + item[1])
	check(adapter.resolve(Assets.from_tag("Bg", "../project.godot", 1)).has("error"), "Stay inside Assets")
	var codec := Values.new()
	var audio := {"track": "BGM", "action": "Play", "asset": "res://Assets/Audio/BGM1.ogg"}
	var data = codec.encode([audio, {&"track": "SE", &"action": "Play", &"asset": "res://Resources/Assets/Audio/Tap.wav"}, {"asset": "res://Assets/a"}])
	check(not JSON.stringify(data[0]).contains("res://") and not JSON.stringify(data[1]).contains("res://") and data[2].asset == "res://Assets/a", "Places of sounds only")
	check(audio.asset == "res://Assets/Audio/BGM1.ogg", "The settings themselves stay")
	var back = codec.decode(JSON.parse_string(JSON.stringify(data)))
	check(back[0].asset == audio.asset and back[1].asset == "res://Assets/Audio/Tap.wav", "Sounds come back")
	check(Session.source("res://Resources/Assets/Audio/Tap.wav") != null and Session.lengths([{"asset": "res://Resources/Assets/Audio/Tap.wav"}])["res://Resources/Assets/Audio/Tap.wav"] > 0, "A scene with the former place of a sound")
	for script in ["CharacterMaterial", "res://Character/CharacterMaterial.gd"]:
		var row = codec.decode({"$type": "DataResource", "script": script, "properties": {"material": "res://Resources/Assets/Fg/su/base/su.png"}})
		check(row != null and row.material == "res://Assets/Fg/su/base/su.png", "Former place of a material")
		var stored = codec.encode(row)
		check(stored.script == "CharacterMaterial" and stored.properties.material == "Fg/su/base/su.png", "Stored without Godot")

func check_book() -> void:
	var text := Text.new()
	var book = load("res://Examples/BookDemo.tscn").instantiate()
	var path: String = book.get_sections()[0].get_segments()[0].get_blocks()[0].bg_image.resource_path
	check(text.assets.bind_asset("Bg", "opening", path), "Bind demo background")
	var files := text.export_files(book)
	book.free()
	check(text.error.is_empty() and files.values().any(func(v): return v.contains("[Bg]opening ")), "Book exports bound IDs")
	var restored := text.import_files(files)
	check(restored != null and text.error.is_empty(), "Import a book with logical references: " + text.error)
	if restored != null:
		check(restored.get_sections()[0].get_segments()[0].get_blocks()[0].bg_image.resource_path == path, "Book resolves ID")
		restored.free()

func _initialize() -> void:
	var adapter := Adapter.new()
	var general := "res://Examples/GeneralSample.tscn"
	for path in ["res://Scenes/Display/GeneralSample.tscn", "res://Examples/GeneralSample.tscn", general]:
		check(adapter.resolve(Assets.from_tag("Scene", path, 1)).path == general, "Resolve GeneralSample: " + path)
	check(load(general) is PackedScene, "BlockDemo's General scene loads")
	check(Adapter.stored_path(general) == "res://Scenes/Display/GeneralSample.tscn", "Keep schema 1 GeneralSample path")
	check(adapter.resolve(Assets.from_tag("Img", "a", 8)).path == "res://Assets/Img/a.png", "Schema 1 image")
	check(adapter.resolve(Assets.from_tag("Scene", "A.tscn", 8)).path == "res://Scenes/A.tscn", "Scene folder")
	check(adapter.resolve(Assets.from_tag("Bg", "classroom1", 8)).path == ROOM, "Legacy short name")
	check(adapter.stored("font", "res://source.tscn::1", "detail").source == "detail", "Embedded resource")
	var invalid := Scenario.new()
	invalid.parse("[Segment s]\n[Block b]\n[O A] [Type]Img [Img]res://Resources/../Scenes/a.png\n", "test.txt")
	check(invalid.error == "test.txt:3: Asset must be under Assets: res://Resources/../Scenes/a.png", "Report unsafe paths on the source line")
	check_places()
	var fg := Fg.new()
	fg.character_id = "a"
	fg.asset_root_path = "root/"
	check(fg._layer_path("base", "body") == "root/a/base/body.png", "Legacy path without a DB")
	fg.set_material_paths({"base": ""})
	check(fg._layer_path("base", "body") == Fg.CLEAR_PATH, "No fallback for an empty DB row")
	fg.free()
	check_mapping()
	check_book()
	print("Godot asset checks: %s (%d failures)" % ["PASS" if failures == 0 else "FAIL", failures])
	quit(0 if failures == 0 else 1)
