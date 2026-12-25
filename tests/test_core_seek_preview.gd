extends SceneTree
const Model = preload("res://Core/UI/SeekPreview.gd")
var failures := 0

func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)

func item(chapter := "", label := "", mode := "Auto") -> Dictionary:
	return {"chapter": chapter, "label": label, "mode": mode}

func _initialize() -> void:
	var segments := [item(), item("はじめに"), item(), item("歌", "Song", "None")]
	var positions := [0, 1, 4, 5]
	check(Model.describe(segments, positions, 0) == {"index": 0, "text": "1", "chapter": "", "mode": "Auto"}, "Before the first chapter")
	check(Model.describe(segments, positions, 4) == {"index": 2, "text": "5", "chapter": "はじめに", "mode": "Auto"}, "A chapter continues")
	check(Model.describe(segments, positions, 5) == {"index": 3, "text": "Song", "chapter": "歌", "mode": "None"}, "A label replaces the number")
	check(Model.describe(segments, positions, 2) == {"index": -1, "text": "3", "chapter": "", "mode": "None"}, "An undecided interval tells only its number")
	check(Model.tick_at(8, 416, 16, 4) == 0 and Model.tick_at(208, 416, 16, 4) == 2 and Model.tick_at(999, 416, 16, 4) == 3 and Model.tick_at(-5, 416, 16, 4) == 0, "Pointer to interval")
	check(Model.tick_at(5, 100, 16, 0) == -1, "No Segment")
	for tick in 4: check(Model.tick_at(Model.knob_center(tick, 416, 16, 4), 416, 16, 4) == tick, "Knob and pointer agree")
	check(Model.place([240, 756, 1440, 24], 240, [340, 280], [1920, 1080], 12) == [70.0, 464.0], "Above the knob")
	check(Model.place([0, 10, 400, 24], 5, [340, 280], [1920, 1080], 12) == [0.0, 46.0], "Below when there is no room")
	check(Model.place([0, 900, 1920, 24], 1910, [340, 280], [1920, 1080], 12)[0] == 1580.0, "Inside the right edge")
	print("Core seek preview: %s" % ("PASS" if failures == 0 else "FAIL"))
	quit(mini(failures, 1))
