extends SceneTree
const Variables = preload("res://Core/Interaction/Variables.gd")
const Formula = preload("res://Core/Interaction/Formula.gd")
const Functions = preload("res://Core/Interaction/Functions.gd")
const Inline = preload("res://Core/Text/InlineText.gd")
var failures := 0

func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)

func check_store() -> void:
	var store := Variables.new()
	store.definitions = [{"name":"Result","type":"Number","initial":0,"save_in":"Bookmark"}, {"name":"player","type":"Text","initial":"スウ","save_in":"System"}, {"name":"seen","type":"Bool","initial":false,"save_in":"Bookmark"}]
	check(Variables.validate(store.definitions).is_empty(), "Valid list")
	for bad in [[{"name":"1a","type":"Number","initial":0}], [{"name":"a","type":"Number","initial":""}], [{"name":"a","type":"Date","initial":0}], [{"name":"a","type":"Bool"}], [Variables.define("a"), Variables.define("a")], [3]]:
		check(not Variables.validate(bad).is_empty(), "Reject %s" % [bad])
	store.values.Result = 85
	store.begin()
	check(store.values == {"Result":85, "player":"スウ", "seen":false}, "Keep what the game set and fill in the rest")
	store.values.merge({"seen":true, "player":"エーコ", "free":1}, true)
	store.begin(true)
	check(store.values == {"Result":0, "player":"エーコ", "seen":false, "free":1}, "A fresh start resets only what is marked")
	store.values = {"Result":85, "player":"スウ", "seen":false}
	check(store.take_changes().size() == 3 and store.take_changes().is_empty(), "Report each change once")
	check(not store.set_value("Result", "85") and store.values.Result == 85 and not store.error.is_empty(), "Reject another type")
	check(not store.set_value("Result", NAN) and not store.set_value("two words", 1) and not store.set_value("free", []), "Reject unusable values")
	check(store.set_value("Result", 70.5) and store.set_value("free", "x"), "Accept both kinds of numbers and unlisted names")
	store.values.erase("free")
	store.values.seen = true
	check(store.take_changes() == {"Result":70.5, "seen":true}, "Direct writes are noticed")
	check(store.evaluate("Result >= 70 and seen") == true and store.evaluate("Result >=") == null and not store.error.is_empty(), "Evaluate")
	var state := store.capture()
	store.reset()
	check(store.values.Result == 0 and not store.values.seen, "Reset")
	check(not store.restore({"player":"A", "Result":"broken"}) and store.values.player == "スウ", "A bad state changes nothing")
	store.values.typed_by_the_game = 1
	check(store.restore(store.capture()) and store.values.size() == 4, "Keys set as properties")
	check(store.restore(state) and store.values.Result == 70.5, "Restore")

func check_formula() -> void:
	for item in [["min(3, 1, 2)", 1], ["max(score, 10) + 1", 11], ["clamp(score * 100, 0, 50)", 50], ["round(2.0 / 3 * 100)", 67.0], ["floor(2.9)", 2.0], ["ceil(2.1)", 3.0],
			["abs(-(4))", 4], ["17 % 5", 2], ["min(max(1, 2), (3 + 4))", 2], ["2 / 3", 0], ["min + 1", 8], ["min(min, 9)", 7]]:
		var formula := Formula.new(item[0])
		check(formula.error.is_empty() and is_same(formula.evaluate({"score":2, "min":7}), item[1]), "%s gives %s" % [item[0], formula.evaluate({"score":2, "min":7})])
	for bad in ["min()", "min(1)", "clamp(1, 2)", "abs(1, 2)", "round 2", "(1, 2)", "1, 2", "min(1,)", "min(1, 2", "sqrt(4)", "load(\"a\")", "5 %"]:
		check(not Formula.new(bad).error.is_empty(), "Reject " + bad)
	check(Formula.new("min(a, 1) + b").names() == ["a", "b"], "Names")

func check_inline() -> void:
	var values := {"score":85.0, "ratio":2.0 / 3, "name":"{score}^{2}", "n":3, "ok":true}
	for item in [["{score}点。", "85点。"], ["{ratio}", "0.666667"], ["{ok}", "true"], ["\\{score}", "{score}"], ["{unknown} { score } {笑} {", "{unknown} { score } {笑} {"],
			["{name}", "{score}^{2}"], ["^ ^{} ^{2", "^ ^{} ^{2"], ["x^\\{2}", "x^{2}"], ["a\\b", "a\\b"]]:
		check(Inline.parse(item[0], values) == [{"text":item[1], "sup":false}], "%s shows %s" % [item[0], Inline.parse(item[0], values)])
	check(Inline.parse("f(x)=x^{2}+x^{{n}-1}。", values) == [{"text":"f(x)=x","sup":false}, {"text":"2","sup":true}, {"text":"+x","sup":false}, {"text":"3-1","sup":true}, {"text":"。","sup":false}], "Superscripts")
	check(Inline.parse("x^{a\nb}", {}).size() == 1 and Inline.parse("", {}).is_empty(), "One line only")
	check(Inline.names("{a}^{{b}}\\{c}{a}") == ["a", "b"], "Names in a text")

func run_steps(functions: Functions, steps: Array, variables: Dictionary, scope := "s") -> Dictionary:
	check(Functions.validate(steps).is_empty(), "Valid steps " + Functions.validate(steps))
	functions.start(steps, scope)
	return functions.step(0.0, variables)

func check_steps() -> void:
	var functions := Functions.new()
	var add := {"action":"Update Variable","variable":"score","operation":"Add","expression":"10"}
	var former := {}
	run_steps(functions, [add.merged({"action":"Set Variable"}, true)], former)
	check(former == {"score":10}, "The former name still works")
	var once := add.merged({"run_again":false})
	var variables := {}
	for i in 2: run_steps(functions, [add], variables)
	check(variables.score == 20 and functions.answers.is_empty(), "Without the property it runs every time")
	variables = {"score":5}
	for i in 3: run_steps(functions, [once], variables)
	check(variables.score == 15, "Rewinding does not count again")
	variables.score = 99
	run_steps(functions, [once], variables)
	check(variables.score == 15, "Rewinding restores the first result")
	Functions.repeat_results(functions.answers, true)
	run_steps(functions, [once], variables)
	check(variables.score == 25, "An authored loop counts again")
	run_steps(functions, [once], variables)
	check(variables.score == 25, "Once per round")
	for item in [["Subtract", 15], ["Multiply", 250], ["Divide", 2]]:
		variables = {"score":25}
		run_steps(functions, [add.merged({"operation":item[0]}, true)], variables)
		check(variables.score == item[1], item[0])
	check(run_steps(functions, [add.merged({"operation":"Divide","expression":"0"}, true)], {"score":1}).kind == "failed", "Division by zero")
	variables = {"text":"a"}
	run_steps(functions, [{"action":"Update Variable","variable":"text","operation":"Add","expression":"\"b\""}], variables)
	check(variables.text == "ab", "Join text")
	functions.types = {"score":"Number"}
	variables = {"score":1}
	check(run_steps(functions, [{"action":"Update Variable","variable":"score","expression":"\"high\""}], variables).kind == "failed" and variables.score == 1, "Keep the listed type")
	for bad in [{"operation":"Power"}, {"run_again":1}]: check(not Functions.validate([add.merged(bad, true)]).is_empty(), "Reject %s" % bad)
	# A changed answer invalidates later results, but not earlier ones.
	functions = Functions.new()
	variables = {}
	var ask := {"action":"Wait Input","input":"Q","variable":"q","save_answer": false}
	var before := once.merged({"variable":"before"}, true)
	run_steps(functions, [before], variables, "a")
	run_steps(functions, [ask], variables, "b")
	functions.submit(1)
	functions.step(0.0, variables)
	var after := once.merged({"expression":"q"}, true)
	run_steps(functions, [after], variables, "c")
	check(variables.score == 1 and variables.before == 10, "First answer")
	run_steps(functions, [ask], variables, "b")
	functions.submit(5)
	check(functions.step(0.0, variables).kind == "reroute", "Another answer")
	variables.score = 0
	run_steps(functions, [before], variables, "a")
	run_steps(functions, [after], variables, "c")
	check(variables.before == 10 and variables.score == 5, "Calculate again behind the new answer")

func check_shared() -> void:
	var items := []
	for place in ["Shared", "System", "Bookmark"]: items.append(Variables.define(place.to_lower()).merged({"save_in": place}, true))
	items = Variables.normalized(items)
	check(items.map(func(item): return item.save_in) == Variables.PLACES and Variables.validate(items).is_empty(), "Order of the places")
	check(Variables.system(items) == {"system": true, "shared": true} and Variables.shared(items) == {"shared": true}, "Both outlive a run")
	var store := Variables.new()
	store.definitions = items
	store.begin()
	for name in ["shared", "system", "bookmark"]: store.set_value(name, 5)
	store.begin(true)
	check(store.values == {"shared": 5, "system": 5, "bookmark": 0}, "A new run keeps them %s" % store.values)
	var everyone := {"clears": 1}
	var values := {"clears": 2, "name": "スウ", "own": 3}
	check(Variables.share(everyone, values, {"clears": true, "name": true, "missing": true}).is_empty() and everyone == {"clears": 2, "name": "スウ"} and values == {"own": 3}, "Hand over to all Books")
	check(Variables.share(everyone, {"clears": "two"}, {"clears": true}) == ["clears"] and everyone.clears == 2, "Never change the type for the others")

func _init() -> void:
	check_shared()
	check_store()
	check_formula()
	check_inline()
	check_steps()
	print("Core variables ", "PASS" if failures == 0 else "FAIL")
	quit(0 if failures == 0 else 1)
