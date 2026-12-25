extends SceneTree
const Localization = preload("res://Core/Text/Localization.gd")
const Csv = preload("res://Core/Text/CsvText.gd")
var failures := 0
var core := Localization.new()

func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)

func item(key: String, source: String, kind := "text") -> Dictionary:
	return {"key": key, "kind": kind, "speaker": "スウ" if kind == "text" else "", "source": source}

# The table as rows by key, and back again after an edit.
func rows(csv: String) -> Dictionary:
	var result := {}
	var table := Csv.new().parse(csv)
	for i in range(1, table.size()):
		var row := {}
		for j in table[0].size(): row[table[0][j]] = table[i][j]
		result[row.Key] = row
	return result

func edit(csv: String, changes: Dictionary) -> String:
	var table := Csv.new().parse(csv)
	for row in table:
		for column in changes.get(row[0], {}): row[table[0].find(column)] = changes[row[0]][column]
	return Csv.write(table)

func check_csv() -> void:
	var csv := Csv.new()
	var table := [["Key", "Text"], ["a", "one, \"two\"\nthree"], ["", " x "], ["=1", "a;b"]]
	check(csv.parse(Csv.write(table)) == table, "Round trip")
	check(csv.parse("a,b\n1,\n,2") == [["a", "b"], ["1", ""], ["", "2"]], "Empty cells")
	check(csv.parse("a;b\r\n\"1;\r\n2\";3\r\n") == [["a", "b"], ["1;\n2", "3"]], "Semicolons and Windows line ends")
	check(csv.parse("a\tb\n1\t") == [["a", "b"], ["1", ""]] and csv.parse("") == [], "Tabs")
	check(csv.parse("a,b\n\"1,2").is_empty() and csv.error.contains("Line 2"), "Open quotation mark " + csv.error)

func check_update() -> void:
	var items := [item("speaker:スウ", "スウ", "speaker"), item("a/Main", "おはよう"), item("b/Main", "{n}点。"), item("asset:res://a.png", "res://a.png", "asset")]
	var first := core.update(items, {})
	check(first.entries.is_empty() and first.report.total == 3 and first.report.untranslated == 3, "New table")
	check(rows(first.csv).keys() == items.map(func(entry): return entry.key), "In the order of the scenario")
	check(rows(first.csv)["a/Main"].Status == "未翻訳" and rows(first.csv)["asset:res://a.png"].Status == "共通" and rows(first.csv)["a/Main"].Speaker == "スウ", "Statuses")
	var second := core.update(items, first.entries, edit(first.csv, {"speaker:スウ": {"Text": "Su"}, "a/Main": {"Text": "Morning", "Note": "casual"}, "b/Main": {"Text": "Points."}}))
	check(second.report.translated == 3 and second.report.notation == ["b/Main"], "Take three texts %s" % second.report)
	check(rows(second.csv)["a/Main"].Status == "翻訳済み" and second.entries["a/Main"].note == "casual", "Translated")
	check(core.update(items, second.entries, second.csv) == second, "Updating again changes nothing")
	check(core.decode(Localization.encode("en", second.entries), "en") == second.entries and core.error.is_empty(), "Stored file " + core.error)
	check(Localization.text(second.entries, "a/Main", "x") == "Morning" and Localization.text(second.entries, "zz", "x") == "x", "Look up")
	# The scenario goes on: one line changed, one is new and one is gone.
	var later := [items[0], item("c/Main", "新しい"), item("a/Main", "おはよう！"), items[3]]
	var third := core.update(later, second.entries, second.csv)
	var table := rows(third.csv)
	check(table.keys() == ["speaker:スウ", "c/Main", "a/Main", "asset:res://a.png", "b/Main"], "New lines in place, removed lines last")
	check(table["a/Main"].Status == "要確認" and table["a/Main"].Text == "Morning" and table["a/Main"].Note == "casual\n前の原文：おはよう" and table["a/Main"].Source == "おはよう！", "Changed original %s" % table["a/Main"])
	check(table["b/Main"].Status == "削除済み" and table["b/Main"].Text == "Points.", "Keep the text of a removed line")
	check(core.update(later, third.entries, third.csv) == third, "Stable with remarks")
	var confirmed := core.update(later, third.entries, edit(third.csv, {"a/Main": {"Status": "翻訳済み"}}))
	check(rows(confirmed.csv)["a/Main"].Status == "翻訳済み" and rows(confirmed.csv)["a/Main"].Note == "casual", "Confirm the old text")
	confirmed = core.update(later, third.entries, edit(third.csv, {"a/Main": {"Text": "Morning!"}}))
	check(rows(confirmed.csv)["a/Main"].Status == "翻訳済み" and confirmed.entries["a/Main"].text == "Morning!", "A new text is up to date")
	# The table from before the change comes back late.
	var old := core.update(later, third.entries, edit(second.csv, {"a/Main": {"Text": "Hello"}}))
	check(old.entries["a/Main"].text == "Hello" and rows(old.csv)["a/Main"].Status == "要確認", "An old table still needs a review")
	check(core.update(items, third.entries, third.csv).entries["b/Main"].text == "Points.", "A returning line has its text")

func check_merge() -> void:
	var items := [item("a/Main", "あ"), item("b/Main", "い")]
	var start := core.update(items, {}, "Key,Text\na/Main,A1\nb/Main,B1\n")
	check(start.report.translated == 2, "A table with two columns is enough")
	var newer := core.update(items, start.entries, edit(start.csv, {"a/Main": {"Text": "A2"}, "b/Main": {"Text": ""}}))
	check(newer.entries["a/Main"].text == "A2" and newer.entries["b/Main"].text == "B1" and rows(newer.csv)["b/Main"].Text == "B1", "An empty cell removes nothing")
	var stale := core.update(items, newer.entries, start.csv)
	check(stale.entries["a/Main"].text == "A2" and stale.report.conflicts.is_empty(), "An older table cannot undo a newer text")
	var both := core.update(items, newer.entries, edit(start.csv, {"a/Main": {"Text": "A3"}, "b/Main": {"Text": "B3"}}))
	check(both.report.conflicts == ["a/Main"] and both.entries["a/Main"].text == "A2" and both.entries["b/Main"].text == "B3", "Report two versions")
	check(rows(both.csv)["a/Main"].Status == "要確認" and rows(both.csv)["a/Main"].Note == "採用しなかった訳：A3", "Keep the other version in the table")
	var again := core.update(items, both.entries, both.csv)
	check(rows(again.csv)["a/Main"].Note == "採用しなかった訳：A3" and again.report.conflicts.is_empty() and again.report.review == 1, "Until somebody decides")
	var solved := core.update(items, again.entries, edit(again.csv, {"a/Main": {"Text": "A3"}}))
	check(solved.entries["a/Main"] == {"text": "A3", "source": "あ"}, "Choose it %s" % solved.entries["a/Main"])
	solved = core.update(items, again.entries, edit(again.csv, {"a/Main": {"Status": "翻訳済み"}}))
	check(solved.entries["a/Main"] == {"text": "A2", "source": "あ"}, "Or keep the first")
	var doubt := core.update(items, start.entries, edit(start.csv, {"a/Main": {"Status": "要確認"}, "b/Main": {"Text": "B?", "Status": "要確認"}}))
	check(doubt.report.review == 2 and doubt.entries["b/Main"].text == "B?", "A translator may ask for a review")
	var lost := core.update(items, {}, both.csv)
	check(lost.entries["a/Main"].text == "A2" and lost.entries["a/Main"].review and lost.entries["b/Main"].text == "B3", "The table alone restores the texts")
	var twice := core.update(items, start.entries, start.csv.trim_suffix("\r\n") + "\r\na/Main,,,,A9,,\r\n")
	check(twice.report.conflicts == ["a/Main"] and twice.entries["a/Main"].text == "A1", "Repeated key")
	var wide := core.update(items, {}, "Key,Reviewer,Text\na/Main,Ann,A\n")
	check(rows(wide.csv)["a/Main"].Reviewer == "Ann" and rows(wide.csv)["b/Main"].Reviewer == "", "Keep other columns")
	check(core.update(items, wide.entries, wide.csv) == wide, "And keep them again")

func check_moves() -> void:
	var start := core.update([item("a/Main", "あ"), item("b/Main", "い")], {}, "Key,Text\na/Main,A\nb/Main,B\n")
	var moved := core.update([item("a/Name", "あ"), item("x/Main", "い")], start.entries, start.csv)
	check(moved.report.moved == ["a/Name", "x/Main"] and moved.report.removed == 0, "Follow renamed and pasted lines %s" % moved.report)
	check(moved.report.translated == 1 and moved.report.review == 1 and moved.entries["x/Main"].text == "B", "Review a line in a new place")

func check_errors() -> void:
	for bad in ["Text\nA\n", "Key,Source\na,b\n", "Key,Text,Text\n", "Key,Text\n\"a"]:
		check(core.update([item("a/Main", "あ")], {}, bad).is_empty() and not core.error.is_empty(), "Reject " + bad.c_escape())
	for bad in ["", "[]", "{}", "{\"schema_version\":1,\"language\":\"fr\",\"entries\":[]}", "{\"schema_version\":1,\"language\":\"en\",\"entries\":[{\"key\":\"a\"}]}", "{\"schema_version\":1,\"language\":\"en\",\"entries\":[{\"key\":\"a\",\"text\":1,\"source\":\"\"}]}"]:
		check(core.decode(bad, "en").is_empty() and not core.error.is_empty(), "Reject the stored file " + bad)
	for code in ["en", "ko", "zh_TW", "zh-Hant", "pt_BR"]: check(Localization.valid_language(code), code)
	for code in ["", "e", "english", "../en", "en/", "en_", "日本"]: check(not Localization.valid_language(code), "Reject " + code)

func check_size() -> void:
	var items := []
	for i in 3000: items.append(item("%d/Main" % i, "これは%d番目の少し長い台詞です。改行も\n入ります。" % i))
	var first := core.update(items, {})
	var started := Time.get_ticks_msec()
	var result := core.update(items, {}, first.csv.replace("未翻訳", "未翻訳"))
	print("3000 lines: %d ms" % (Time.get_ticks_msec() - started))
	check(result == first, "Large table")

func _init() -> void:
	check_csv()
	check_update()
	check_merge()
	check_moves()
	check_errors()
	check_size()
	print("Core localization ", "PASS" if failures == 0 else "FAIL")
	quit(0 if failures == 0 else 1)
