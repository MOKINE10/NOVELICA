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
	check(Model.place([240, 756, 1440, 24], 240, [340, 280], [1920, 1080], 12) == [70.0, 464.0], "Above the knob")
	check(Model.place([0, 10, 400, 24], 5, [340, 280], [1920, 1080], 12) == [0.0, 46.0], "Below when there is no room")
	check(Model.place([0, 900, 1920, 24], 1910, [340, 280], [1920, 1080], 12)[0] == 1580.0, "Inside the right edge")
	var scales := [0.0, 0.0415, 0.083, 0.2915, 0.5, 9.0].map(func(age): return snappedf(Model.knob_scale(3.0, age), 0.001))
	check(scales == [1.0, 1.625, 2.25, 2.625, 3.0, 3.0], "Most of the size comes at once: %s" % [scales])
	check([Model.knob_above(20, 50, 1), Model.knob_above(20, 50, -1), Model.knob_above(20, 50, 0)] == [10.0, 40.0, 25.0], "A hanging, a standing and a centered knob")
	print("Core seek preview: %s" % ("PASS" if failures == 0 else "FAIL"))
	quit(mini(failures, 1))
