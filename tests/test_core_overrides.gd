extends SceneTree
const Overrides = preload("res://Core/Block/Overrides.gd")
const Playback = preload("res://Core/Block/BlockPlayback.gd")
const Entry = preload("res://Runtime/Godot/Block/BlockEntry.gd")
const CoreData = preload("res://Runtime/Godot/Block/CoreData.gd")
var failures := 0

func check(ok: bool, message: String) -> void:
	if ok: return
	failures += 1
	push_error(message)

func _init() -> void:
	check(Overrides.problem("main_text", "quake_enabled", false).is_empty(), "Quake")
	for bad in [["main_text", "text", "x"], ["main_text", "offset", 1.0], ["main_text", "fade_duration", 1.0], ["image", "font_size", 20], ["nothing", "bold", true], ["main_text", "bold", 1], ["main_text", "font_size", "big"], ["main_text", "font_color", "red!"]]:
		check(not Overrides.problem(bad[0], bad[1], bad[2]).is_empty(), "Refuse %s" % [bad])
	var entry := Entry.new()
	for property in Overrides.PROPERTIES:
		var type: String = {TYPE_BOOL: "Bool", TYPE_INT: "Number", TYPE_FLOAT: "Number", TYPE_COLOR: "Color"}.get(typeof(entry.get(property)), "")
		check(type == Overrides.PROPERTIES[property][0], "Type of " + property)
	var chosen := Overrides.set_value({}, "all", "quake_enabled", false)
	chosen = Overrides.set_value(chosen, "main_text", "quake_enabled", true)
	chosen = Overrides.set_value(chosen, "all", "bold", true)
	check(Overrides.values(chosen, "image") == {"quake_enabled": false}, "Only what the kind has")
	check(Overrides.values(chosen, "main_text") == {"quake_enabled": true, "bold": true}, "The kind comes before all")
	check(Overrides.clear(Overrides.clear(chosen, "all", "bold"), "all", "quake_enabled") == {"main_text": {"quake_enabled": true}}, "Clear")
	check(Overrides.normalized({"all": {"bold": true, "text": "x", 3: 4}, "x": {"bold": true}, "image": 5}) == {"all": {"bold": true}} and Overrides.normalized([]) == {}, "Ignore damage")
	var off := {"main_text": {"fade_enabled": false, "window_fade_enabled": false}}
	check(Overrides.values(off, "main_text", {"fade_in": false, "window_fade_in": true}) == {"window_fade_enabled": false}, "What fades out still disappears")
	# The same length, but no movement.
	entry.kind = "main_text"
	entry.quake_enabled = true
	entry.q_duration_y = 0.6
	var still := entry.duplicate()
	still.quake_enabled = false
	var plain := Playback.new()
	var changed := Playback.new()
	plain.start(CoreData.block_data("a", [entry], 0.0, []))
	changed.start(CoreData.block_data("a", [entry], 0.0, [], 0.0, {}, {}, {0: still}))
	check(plain.duration > 0.5 and plain.duration == changed.duration, "Keep the length")
	var moved := false
	for i in 20:
		moved = plain.advance(0.02).objects[0].state.quake_y != 0.0 or moved
		check(changed.advance(0.02).objects[0].state.quake_y == 0.0, "No quake")
	check(moved, "The authored quake moves")
	print("Core overrides ", "PASS" if failures == 0 else "FAIL")
	quit(0 if failures == 0 else 1)
