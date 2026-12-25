extends SceneTree
const VariableFile = preload("res://Core/Text/VariableFile.gd")
const Variables = preload("res://Core/Interaction/Variables.gd")
var failures := 0
var file := VariableFile.new()

func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)

func item(name: String, initial: Variant, bookmark := true) -> Dictionary:
	return {"name": name, "type": {TYPE_STRING: "Text", TYPE_BOOL: "Bool"}.get(typeof(initial), "Number"), "initial": initial, "save_in": "Bookmark" if bookmark else "System"}

func check_values() -> void:
	for value in [["0", 0], ["-12", -12], ["2.0", 2], ["0.5  # half", 0.5], [".5", 0.5], ["1e3", 1000], ["true", true], ["false # x", false], ["スウ", "スウ"], ["a#b", "a#b"], ["赤 青 # 色", "赤 青"],
			["\"\"", ""], ["\"85\"", "85"], ["\"a: \\\"b\\\" # c\\n\\\\\"  # d", "a: \"b\" # c\n\\"], ["\"\\u30b9\"", "ス"], ["'it''s # \\n'", "it's # \\n"], ["12:30", "12:30"], ["3人", "3人"]]:
		var items := file.parse("bookmark:\n  a: %s\n" % value[0])
		check(items.size() == 1 and is_same(items[0].initial, value[1]), "%s gives %s %s" % [value[0], items, file.error])

func check_errors() -> void:
	for bad in [["bookmark:\n  a:0", 2], ["bookmark:\n  a: ", 2], ["bookmark:\n  a: # x", 2], ["bookmark:\n  a：0", 2], ["bookmark:\n  a", 2], ["bookmark:\n\ta: 0", 2], ["bookmark:\n　a: 0", 2], ["bookmark:\n  a: 0\n   b: 0", 3],
			["a: 0", 1], ["  a: 0", 1], ["bookmark: 1", 1], ["bookmark:\nbookmark:", 2], ["other:\n", 1], ["bookmark:\n  a: 0\nsystem:\n  a: 1", 4], ["bookmark:\n  1a: 0", 2], ["bookmark:\n  点数: 0", 2], ["bookmark:\n  and: 0", 2],
			["bookmark:\n  a: \"x", 2], ["bookmark:\n  a: \"x\" y", 2], ["bookmark:\n  a: \"\\q\"", 2], ["bookmark:\n  a: [1, 2]", 2], ["bookmark:\n  a: {}", 2], ["bookmark:\n  a: &x 1", 2], ["bookmark:\n  a: |", 2], ["bookmark:\n  a: ~", 2], ["bookmark:\n  a: null", 2], ["bookmark:\n  a: yes", 2], ["bookmark:\n  a: True", 2], ["bookmark:\n  a: x: y", 2], ["bookmark:\n  - a", 2], ["bookmark:\n\n# c\n  a: b:", 4]]:
		check(file.parse(bad[0]).is_empty() and file.error.begins_with("Variables.yaml:%d: " % bad[1]), "Reject %s: %s" % [bad[0].c_escape(), file.error])
	check(file.parse("").is_empty() and file.error.is_empty() and file.parse("bookmark:\n# none\nsystem:\n").is_empty() and file.error.is_empty(), "Empty files are fine")

func check_write() -> void:
	var items := [item("score", 0), item("ratio", 0.25), item("text", "85\n\"a\" \\ #"), item("on_", true), item("player", "スウ", false)]
	var text := file.write(items)
	check(text == "# ブックマークごとに残す。はじめからで初期値に戻る\nbookmark:\n  score: 0\n  ratio: 0.25\n  text: \"85\\n\\\"a\\\" \\\\ #\"\n  on_: true\n\n# ゲーム全体で残す\nsystem:\n  player: \"スウ\"\n", "New file " + text)
	check(file.parse(text) == items and file.write(items, text) == text, "Round trip")
	items = [item("score", 0), item("player", "スウ", false), item("cleared", false).merged({"save_in": "Shared"}, true)]
	var three := file.write(items)
	check(three.ends_with("\n\n# ゲームのすべてのBookで共有する\nshared:\n  cleared: false\n") and file.parse(three) == items, "Shared group " + three)
	check(file.write([items[2], items[0], items[1]], three) == three, "Three groups in a fixed order")
	check(file.write([]) == "" and file.write([], text) == "", "No variables, no file")
	for value in [1e20, -0.000001, 123456789012, "\t", "：", "null", "'"]:
		check(file.parse(file.write([item("a", value)])) == Variables.normalized([item("a", value)]), "Round trip %s %s" % [value, file.write([item("a", value)])])

func check_comments() -> void:
	var source := "# この作品の変数\r\n\r\nsystem:\r\n    player: スウ   # 主人公\r\n\r\nbookmark:  # 毎回\r\n  # 点数\r\n  score:   0\r\n  bonus: 1  # おまけ\r\n\r\n  # 出会い\r\n  met: false\r\n# 終わり\r\n"
	var items := file.parse(source)
	check(items.map(func(entry): return entry.name) == ["score", "bonus", "met", "player"], "Bookmark variables first " + file.error)
	check(file.write(items, source) == source, "An unchanged list keeps every byte")
	source = source.replace("\r\n", "\n")
	items[0].initial = 5
	check(file.write(items, source) == source.replace("score:   0", "score: 5"), "Change one line")
	items[1].name = "extra"
	check(file.write(items, source) == source.replace("score:   0", "score: 5").replace("bonus:", "extra:"), "Renaming keeps the place and the comment")
	items = file.parse(source)
	items.remove_at(2)
	check(file.write(items, source) == source.replace("  met: false\n", ""), "Removing keeps the other comments " + file.write(items, source))
	items = file.parse(source)
	items[1].save_in = "System"
	check(file.write(items, source) == source.replace("  bonus: 1  # おまけ\n", "").replace("主人公\n", "主人公\n    bonus: 1  # おまけ\n") or file.write(items, source) == source.replace("  bonus: 1  # おまけ\n", "").replace("    player", "    bonus: 1  # おまけ\n    player"), "Move to the other group " + file.write(items, source))
	items = Variables.normalized(items)
	check(file.parse(file.write(items, source)) == items, "In the same order")
	items = file.parse(source) + [item("last", "x")]
	check(file.write(items, source) == source.replace("  met: false\n", "  met: false\n  last: \"x\"\n"), "Add at the end " + file.write(items, source))
	check(file.write([], source).contains("# 点数") and not file.write([], source).contains("score") and file.error.is_empty(), "Keep remarks without variables")
	check(file.parse(file.write([], source)).is_empty() and file.error.is_empty(), "Still readable")
	check(file.write([item("a", 1)], "broken") == file.write([item("a", 1)]), "Replace a broken text")

func check_former_names() -> void:
	var source := "# 点数など\nreset:  # 毎回\n  score: 0\n\nkeep:\n  seen: false  # 動画\n"
	var items := file.parse(source)
	check(items == [item("score", 0), item("seen", false, false)] and file.error.is_empty(), "Read reset and keep " + file.error)
	check(file.write(items, source) == source, "Leave them until something changes")
	items[0].initial = 1
	check(file.write(items, source) == source.replace("reset:", "bookmark:").replace("keep:", "system:").replace("score: 0", "score: 1"), "Then use the new names " + file.write(items, source))
	check(file.parse("reset:\n  a: 0\nbookmark:\n  b: 0").is_empty() and not file.error.is_empty(), "Not both")
	check(Variables.normalized([{"name": "a", "type": "Number", "initial": 0, "reset": false}, {"name": "b", "type": "Bool", "initial": true, "reset": true}]) == [item("b", true), item("a", 0, false)], "Older scenes")

func _init() -> void:
	check_former_names()
	check_values()
	check_errors()
	check_write()
	check_comments()
	print("Core variable file ", "PASS" if failures == 0 else "FAIL")
	quit(0 if failures == 0 else 1)
