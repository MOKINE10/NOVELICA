extends SceneTree
const Inline = preload("res://Core/Text/InlineText.gd")
const Layout = preload("res://Core/Layout/TextLayout.gd")
const Parser = preload("res://Core/Text/ScenarioParser.gd")
const NAMES := {"colors": {"強調": true}, "fonts": {"筆": true}, "images": {"星": true}}
var failures := 0

func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)

# The styles which differ from plain text, one entry for each run.
func read(source: String, variables := {}) -> Array:
	return Inline.parse(source, variables, NAMES).map(func(run):
		var style: Dictionary = run.duplicate()
		style.erase("text")
		if not style.sup: style.erase("sup")
		return [run.text, style])

func same(source: String, expected: Array, variables := {}) -> void:
	check(read(source, variables) == expected, "%s reads as %s" % [source, read(source, variables)])

func literal(source: String) -> void:
	same(source, [[source, {}]])

func check_tags() -> void:
	for tag in Inline.SWITCHES: same("あ[%s]い[/%s]う" % [tag, tag], [["あ", {}], ["い", {Inline.SWITCHES[tag]: true}], ["う", {}]])
	same("[b=off]い[/b]", [["い", {"bold": false}]])
	same("[edge=red]い[/edge][shadow=#102030]う[/shadow][edge=強調]え[/edge]", [["い", {"edge": "red"}], ["う", {"shadow": "#102030"}], ["え", {"edge": "強調"}]])
	same("[size=150%]い[/size][size=50]う[/size]", [["い", {"size": 1.5}], ["う", {"size": 0.5}]])
	same("[red]い[/red][強調]う[/強調][color=#00ff00]え[/color][color=強調]お[/color]", [["い", {"color": "red"}], ["う", {"color": "強調"}], ["え", {"color": "#00ff00"}], ["お", {"color": "強調"}]])
	same("[font=筆]い[/font]", [["い", {"font": "筆"}]])
	same("[ruby=かん]漢[/ruby][ruby=\"かん\"]漢[/ruby]", [["漢", {"ruby": "かん", "ruby_id": 0}], ["漢", {"ruby": "かん", "ruby_id": 1}]])
	same("あ[img=星]い", [["あ", {}], ["", {"image": "星"}], ["い", {}]])
	same("H_{2}O^{+}", [["H", {}], ["2", {"sub": true}], ["O", {}], ["+", {"sup": true}]])

func check_nesting() -> void:
	same("[b]あ[i]い\n[/i][red]う[/red][/b]", [["あ", {"bold": true}], ["い\n", {"bold": true, "italic": true}], ["う", {"bold": true, "color": "red"}]])
	same("[red]あ[blue]い[red]う[/red][/blue]え[/red]", [["あ", {"color": "red"}], ["い", {"color": "blue"}], ["うえ", {"color": "red"}]])
	same("[ruby=じ][b]字[/b]体[/ruby]", [["字", {"ruby": "じ", "ruby_id": 0, "bold": true}], ["体", {"ruby": "じ", "ruby_id": 0}]])
	same("[b]{n}点^{{n}}[/b]", [["3点", {"bold": true}], ["3", {"bold": true, "sup": true}]], {"n": 3.0})
	same("{t}", [["[b]x[/b]", {}]], {"t": "[b]x[/b]"})
	same("[ruby={yomi}]{name}[/ruby]", [["数", {"ruby": "スウ", "ruby_id": 0}]], {"yomi": "スウ", "name": "数"})
	check(Inline.names("[ruby={a}]{b}[/ruby][none]{c}[/none]_{{d}}") == ["a", "b", "c", "d"], "Variables inside tags")
	check(Inline.plain("[b]あ[/b]い[img=星]", {}, NAMES) == "あい", "Plain text")

func check_literal() -> void:
	for source in ["[注]あ[/注]", "[b]あ", "あ[/b]", "[]", "[", "a[0]", "[size=0]あ[/size]", "[size=x]あ[/size]", "[size=nan]あ[/size]", "[font=無]あ[/font]", "[img=無]", "[img]", "[ruby=]あ[/ruby]", "[ruby]あ[/ruby]",
			"[color=無]あ[/color]", "[edge=無]あ[/edge]", "[b=red]あ[/b]", "[B]あ[/B]", "[#ff0000]あ[/#ff0000]", "[b\n]あ[/b]", "\\[注]", "x_y", "_{}", "[red=1]あ[/red]"]: literal(source)
	same("\\[b]あ[/b]", [["[b]あ[/b]", {}]])
	same("[b]あ[i]い[/b]う[/i]", [["あ[i]い", {"bold": true}], ["う[/i]", {}]])
	check(Inline.valid_name("強調") and Inline.valid_name("dark red"), "Names")
	for name in ["", " a", "a ", "b", "size", "a=b", "a]", "/a", "#a", "a\nb"]: check(not Inline.valid_name(name), "Reject the name " + name.c_escape())

func check_layout() -> void:
	var part := {"ascent": 43.0, "descent": 13.0, "size": 40.0}
	check(Layout.line_room(43, 13, [part]) == [0.0, 0.0], "Plain lines stay")
	var ruby := Layout.line_room(43, 13, [part, part.merged({"ruby": 20.0})])
	check(ruby[0] > 10 and ruby[0] < 20 and ruby[1] == 0.0, "Room for a reading %s" % [ruby])
	check(Layout.line_room(43, 13, [part.merged({"ruby": 20.0})], 30.0)[0] == 0.0, "Line Spacing is used first")
	check(Layout.line_room(43, 13, [{"ascent": 86.0, "descent": 26.0, "size": 80.0}]) == [43.0, 13.0], "Large characters")
	check(Layout.ruby_spread(40, 60, 1) == 20 and Layout.ruby_spread(80, 60, 2) == 0, "Long readings")
	check(Layout.ruby_part("かんじ", 0, 1, 2) + Layout.ruby_part("かんじ", 1, 2, 2) == "かんじ" and Layout.ruby_part("かんじ", 0, 2, 2) == "かんじ", "Divide a reading")

func check_scenario() -> void:
	var parser := Parser.new()
	var source := "[Segment a]\n[Block b]\n[エーコ]\n[ruby=きょう]今日[/ruby]は\n[強調]晴れ[/強調]だよ\n[img=星]\n[O Pic] [Type]Img [Img]\n[Block c]\n[red]\nあ\n"
	var segments := parser.parse(source, "x")
	check(parser.error.is_empty(), "Short form " + parser.error)
	if parser.error.is_empty():
		var items: Array = segments[0].blocks[0].items
		check(items.size() == 2 and items[0].speaker == "エーコ" and items[0].text == "[ruby=きょう]今日[/ruby]は\n[強調]晴れ[/強調]だよ\n[img=星]", "Dialogue which starts with a tag %s" % [items])
		check(segments[0].blocks[1].items[0].speaker == "red" and segments[0].blocks[1].items[0].text == "あ", "A name alone is a speaker")
	for bad in ["[Bgg]res://a.png", "[注]あ"]:
		parser.parse("[Segment a]\n[Block b]\n%s\n" % bad, "x")
		check(not parser.error.is_empty(), "Still report " + bad)

func _init() -> void:
	check_tags()
	check_nesting()
	check_literal()
	check_layout()
	check_scenario()
	var long := "[b]あ[/b][ruby=い]う[/ruby][".repeat(500)
	var started := Time.get_ticks_msec()
	Inline.parse(long, {})
	check(Time.get_ticks_msec() - started < 1000, "Long text: %d ms" % (Time.get_ticks_msec() - started))
	print("Core decoration ", "PASS" if failures == 0 else "FAIL")
	quit(0 if failures == 0 else 1)
