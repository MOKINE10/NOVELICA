extends SceneTree
const Settings = preload("res://Runtime/Godot/Settings/PlayerSettings.gd")
const Mixer = preload("res://Runtime/Godot/Audio/Mixer.gd")
const DataFile = preload("res://Runtime/Godot/Settings/DataFile.gd")
const Book = preload("res://Runtime/Godot/Book/Book.gd")
const Section = preload("res://Runtime/Godot/Book/Section.gd")
const Segment = preload("res://Runtime/Godot/Book/Segment.gd")
const Block = preload("res://Runtime/Godot/Block/Block.gd")
const Entry = preload("res://Runtime/Godot/Block/BlockEntry.gd")
var failures := 0
var path := "user://test_settings_%d/settings.json" % OS.get_process_id()

func check(ok: bool, message: String) -> void:
	if ok: return
	failures += 1
	push_error(message)

func _initialize() -> void: call_deferred("run")

func volume(bus: String) -> float:
	return AudioServer.get_bus_volume_linear(AudioServer.get_bus_index(bus))

func check_saving(settings: Settings) -> void:
	settings.keep(path)
	check(settings.capture() == {"version": 1}, "Nothing chosen yet %s" % settings.capture())
	settings.text_speed = 60
	settings.speed_level = 2
	settings.language = "en"
	settings.set_volume("BGM", 1000)
	settings.set_volume("BGM", 40)
	check(settings.set_override("main_text", "quake_enabled", false) and settings.set_override("all", "font_color", Color.RED), "Override")
	check(not settings.set_override("main_text", "text", "x") and not settings.last_error.is_empty(), "Refuse the text")
	check(not FileAccess.file_exists(path), "Not at every change")
	settings.flush()
	var saved := DataFile.read(path)
	settings.keep("user://none/none.json")
	check(settings.capture() == {"version": 1}, "Another file starts anew %s" % settings.capture())
	settings.keep(path)
	check(settings.text_speed == 60.0 and settings.speed_level == 2 and settings.language == "en" and settings.get_volume("BGM") == 40.0 and settings.get_override("main_text", "quake_enabled") == false and settings.get_override("all", "font_color") == "ff0000ff", "Read again %s" % saved)
	settings.restore({"text_speed": "x", "speed_level": 99.0, "language": 3, "volumes": {"BGM": "x", "Foo": 1.0, "SE": -5.0}, "overrides": {"main_text": {"text": "x"}}})
	check(settings.text_speed == 25.0 and settings.speed_level == 3 and settings.language == "" and settings.get_volume("BGM") == 100.0 and settings.get_volume("SE") == 0.0 and settings.overrides.is_empty(), "Survive damage")
	settings.flush()
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string("{ broken")
	file.close()
	settings.keep(path)
	check(settings.capture() == {"version": 1}, "Survive a broken file")

func check_volume(settings: Settings) -> void:
	AudioServer.set_bus_volume_linear(0, 0.5)
	check(Mixer.bus("SE") == &"NOVELICA_SE" and Mixer.bus("Other") == &"Master", "Buses")
	settings.set_volume("SE", 50)
	settings.set_volume("Master", 50)
	check(is_equal_approx(volume("NOVELICA_SE"), 0.5) and is_equal_approx(volume("Master"), 0.25), "Master counts from the volume of the project")
	settings.set_volume("Master", 100)
	settings.set_volume("SE", 0)
	check(is_equal_approx(volume("Master"), 0.5) and volume("NOVELICA_SE") == 0.0, "Back again and silent")
	settings.set_volume("SE", 100)

func check_overrides() -> void:
	var book := Book.new()
	var section := Section.new()
	var segment := Segment.new()
	for i in 3:
		var block := Block.new()
		block.wait = 0.5
		var entry := Entry.new()
		entry.kind = "main_text"
		entry.quake_enabled = true
		entry.font_size = 30
		block.objects = [entry] as Array[Entry]
		segment.add_child(block)
	section.add_child(segment)
	book.add_child(section)
	book.first_section_id = section.section_id
	root.add_child(book)
	book.set_process(false)
	await process_frame
	book.play()
	var blocks := segment.get_blocks()
	var length: float = blocks[0].get_playback_duration()
	book.advance(0.05)
	check(book.set_override("main_text", "quake_enabled", false) and book.set_override("main_text", "font_size", 50), "Set while playing")
	check(book.playing and segment.current_index == 0, "Playback goes on")
	book.advance(length)
	check(segment.current_index == 1 and is_equal_approx(blocks[1].get_playback_duration(), length), "The next Block has the same length")
	check(blocks[1]._looks.size() == 1 and not blocks[1]._looks[0].quake_enabled and blocks[1]._looks[0].font_size == 50, "It is shown differently")
	check(blocks[1].objects[0].quake_enabled and blocks[1].playback_entries()[0].quake_enabled, "The work itself stays")
	book.clear_override("main_text", "quake_enabled")
	book.clear_override("main_text", "font_size")
	book.advance(length)
	check(segment.current_index == 2 and blocks[2]._looks.is_empty(), "As authored again")
	check(not book.set_override("main_text", "speaker", "x") and not book.last_error.is_empty(), "Tell why")
	book.free()

func run() -> void:
	var settings := Settings.shared()
	check_saving(settings)
	check_volume(settings)
	await check_overrides()
	settings.flush()
	DataFile.remove(path)
	DirAccess.remove_absolute(path.get_base_dir())
	print("Settings ", "PASS" if failures == 0 else "FAIL")
	quit(0 if failures == 0 else 1)
