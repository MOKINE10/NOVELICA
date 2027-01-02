@tool
extends RefCounted
# Runs the links of an element: when it tells an event, functions of other
# elements, variables and methods of scripts are called from top to bottom.
# A node keeps them in events as {event: [link]}. A link is one of UiLinks.gd,
# with its elements as paths from the node, so that Godot follows a new name and
# a copy leads to its own elements. The picture of SetImage is the picture itself.
const Core = preload("res://Core/UI/UiLinks.gd")
const Formula = preload("res://Core/Interaction/Formula.gd")
const Variables = preload("res://Core/Interaction/Variables.gd")
const Inline = preload("res://Core/Text/InlineText.gd")
const Actions = preload("res://Runtime/Godot/UI/Actions.gd")
const Shown = preload("res://Runtime/Godot/UI/Shown.gd")
# A method of a script. Only Godot knows it, so UI.json leaves it out.
const CALL := "Call"
const DEEPEST := 32
# The entries of a link which lead to an element.
const PATHS := ["target", "from"]

static var _depth := 0
static var _at_once := false
static var _formulas := {}

# Value and variable changes are reported on a later frame. Continue the
# same chain only if that change is still the one being reported.
class Pending:
	var depth := 0
	var at_once := false
	var expected: Variant

static func remember(pending: Pending, expected: Variant) -> void:
	pending.depth = _depth
	pending.at_once = _at_once
	pending.expected = expected

static func report(pending: Pending, current: Variant, work: Callable) -> void:
	var matches: bool = pending.depth > 0 and typeof(current) == typeof(pending.expected) and current == pending.expected
	var depth := pending.depth if matches else 0
	var instant := matches and pending.at_once
	pending.depth = 0
	pending.expected = null
	_scoped(depth, instant, work)

static func rebuild(work: Callable) -> void:
	_scoped(_depth, true, work)

static func _scoped(depth: int, instant: bool, work: Callable) -> void:
	var previous_depth := _depth
	var previous_mode := _at_once
	_depth = depth
	_at_once = instant
	work.call()
	_depth = previous_depth
	_at_once = previous_mode

static func has(source: Node, event: String) -> bool:
	return not source.events.get(event, []).is_empty() or not source.get_signal_connection_list(event).is_empty()

# Editor Events only run on the unowned copy. No author Call or path
# escaping the copy can write back to the scene, even through nested links.
static func preview(source: Node) -> bool:
	if not Engine.is_editor_hint(): return false
	var layer := Actions.layer_of(source)
	return layer != null and layer.has_method("in_controller") and layer.in_controller()

# at_once: puts things where they belong, without any motion. fits: leaves out
# the links for which it is not true.
static func tell(source: Node, event: String, value: Variant = null, at_once := false, fits := Callable()) -> void:
	if not source.is_inside_tree() or Engine.is_editor_hint() and not preview(source): return
	if not has(source, event): return
	if _depth >= DEEPEST:
		push_warning("%s: the links of %s lead in a circle." % [source.name, event])
		return
	_scoped(_depth + 1, _at_once or at_once, _dispatch.bind(source, event, value, fits))

static func _dispatch(source: Node, event: String, value: Variant, fits: Callable) -> void:
	if value == null and event != "value_changed": source.emit_signal(event)
	else: source.emit_signal(event, value)
	if not is_instance_valid(source): return
	var list: Array = source.events.get(event, [])
	if list.is_empty(): return
	# Elements get ready before the Book does. It tells everything again later.
	var layer := Actions.layer_of(source)
	if layer != null and not is_instance_valid(layer.book): return
	for link in list:
		if not is_instance_valid(source) or not source.is_inside_tree(): break
		if fits.is_valid() and not fits.call(link): continue
		if not _run(link, source, value, _at_once): break

static func evaluate(expression: String, values: Dictionary) -> Variant:
	if not _formulas.has(expression): _formulas[expression] = Formula.new(expression)
	return _formulas[expression].evaluate(values)

static func values(source: Node, value: Variant) -> Dictionary:
	var result := Actions.values(source)
	if typeof(value) in [TYPE_BOOL, TYPE_INT, TYPE_FLOAT, TYPE_STRING]: result = result.merged({"value": value}, true)
	return result

# False stops those which come after it.
static func _run(link: Dictionary, source: Node, value: Variant, at_once: bool) -> bool:
	if Engine.is_editor_hint() and link.do in [CALL, "ToggleDeleting"]: return true
	if link.do != CALL and Core.unfinished(link): return true
	if link.has("from") and not str(link.from).is_empty():
		var giver := source.get_node_or_null(link.from)
		if Engine.is_editor_hint() and giver != null and not Actions.root_of(source).is_ancestor_of(giver): return true
		if giver == null or not giver.has_method("current_value"):
			push_warning("%s: %s takes the value of a node which has none: %s" % [source.name, link.do, link.from])
			return true
		value = giver.current_value()
		if value == null: return true
	var known := values(source, value)
	if not link.get("when", "").strip_edges().is_empty() and not is_same(evaluate(link.when, known), true): return true
	# A place in the story brings its variables with it.
	if link.do == "SetVariable":
		if not at_once or Actions.book_of(source) == null: _set_variable(link, source, known)
		return true
	var target: Node = source.get_node_or_null(link.target) if link.has("target") and not str(link.target).is_empty() else null
	if Engine.is_editor_hint() and target != null and not Actions.root_of(source).is_ancestor_of(target): return true
	if link.do == "ShowToast":
		_toast(link, source, target, known)
		return true
	if target == null:
		push_warning("%s: %s leads to a node which is not there: %s" % [source.name, link.do, link.get("target", "")])
		return true
	if link.do == CALL:
		if not target.has_method(link.method): push_warning("%s has no method %s." % [target.name, link.method])
		else: target.callv(link.method, [value] if value != null and target.get_method_argument_count(link.method) > 0 else [])
		return true
	var given: Variant = null
	if link.has("value"):
		given = evaluate(link.value, known)
		if given == null:
			push_warning("%s: %s cannot be worked out." % [source.name, link.value])
			return true
	match link.do:
		"Show": show(target, true, at_once)
		"Hide": show(target, false, at_once)
		"ToggleShown": show(target, not Shown.now(target), at_once)
		"SetShown": show(target, is_same(given, true), at_once)
		"SetEnabled": _change(target, "enabled", is_same(given, true))
		"SetText": _change(target, "text", _written(link.text, source, known))
		"SetImage": _change(target, "texture", link.get("image"))
		"SetValue", "AddValue", "ToggleValue":
			match link.do:
				"SetValue": target.set_value(given)
				"AddValue": target.add_value(given)
				"ToggleValue": target.toggle_value()
			if "value_link" in target: remember(target.value_link, target.current_value())
		"Reset": target.reset()
		"Submit":
			# Nothing goes on while an answer is still missing.
			if given == null:
				if not target.ready_to_submit(): return false
				given = target.collected()
			target.submit(given)
		"NextPage": target.turn_page(1)
		"PreviousPage": target.turn_page(-1)
		"ToggleDeleting": target.deleting = not target.deleting
	return true

static func _written(text: String, source: Node, known: Dictionary) -> String:
	var book := Actions.book_of(source)
	return Inline.plain(Actions.spoken(text, source), known, book.text_names() if book != null else {})

static func _toast(link: Dictionary, source: Node, target: Node, known: Dictionary) -> void:
	var layer := Actions.layer_of(source)
	if layer != null: layer.show_toast(_written(link.text, source, known), str(layer.ui_root.get_path_to(target)) if target != null else "")

static func _set_variable(link: Dictionary, source: Node, known: Dictionary) -> void:
	# A screen has the variables of the player, a UI those of its Book.
	var owner := Actions.book_of(source)
	if owner == null: owner = Actions.game_of(source)
	if owner == null: return
	var next: Variant = evaluate(link.expression, known)
	if next != null: next = Variables.combine(link.get("operation", "Set"), Actions.values(source).get(link.variable), next)
	if next == null: push_warning("Cannot set %s: %s cannot be worked out." % [link.variable, link.expression])
	elif Engine.is_editor_hint() and Actions.layer_of(source).preview_scope != owner:
		var error := Variables.problem(Variables.types(owner.variable_definitions), link.variable, next)
		if error.is_empty():
			var layer := Actions.layer_of(source)
			layer.preview_scope.variables[link.variable] = next
			remember(layer.variable_link, layer.story_variables().duplicate(true))
		else: push_warning(error)
	elif not owner.set_variable(link.variable, next): push_warning("Cannot set %s: %s" % [link.variable, owner.last_error])
	else:
		var layer := Actions.layer_of(source)
		var keeper := layer if layer != null else Actions.root_of(source)
		if keeper != null and "variable_link" in keeper:
			remember(keeper.variable_link, owner.variables.duplicate(true) if layer != null else owner.shared.duplicate(true))

# --- What links have changed goes back when the player moves to another place,
# or when the screen is closed.

static func _keeper(target: Node) -> Node:
	var parent := target.get_parent()
	while parent != null and not "firsts" in parent: parent = parent.get_parent()
	return parent

static func _remember(target: Node, property: String) -> void:
	var keeper := _keeper(target)
	if keeper != null and not keeper.firsts.get_or_add(target, {}).has(property): keeper.firsts[target][property] = target.get(property)

static func _change(target: Node, property: String, value: Variant) -> void:
	if not property in target or target.get(property) == value: return
	_remember(target, property)
	target.set(property, value)

static func show(target: Control, value: bool, at_once := false) -> void:
	if Shown.now(target) == value: return
	if target.has_method("open_by_player"):
		if value: target.open_by_player(at_once)
		else: target.close_by_player(at_once)
		return
	_remember(target, "visible")
	if at_once: target.visible = value
	else: Shown.apply(target, value)

# Tells again what the elements below root depend on, after restore().
static func settle(root: Node) -> void:
	for node in root.find_children("*", "Control", true, false):
		if node.has_method("tell_again"): node.tell_again()

static func restore(keeper: Node) -> void:
	var firsts: Dictionary = keeper.firsts
	keeper.firsts = {}
	for node in firsts:
		if not is_instance_valid(node): continue
		for property in firsts[node]: node.set(property, firsts[node][property])

# --- What an author looks for

# Every link of an element, one after the other.
static func all(events: Dictionary) -> Array:
	var result := []
	for event in events: result.append_array(events[event])
	return result

# --- As UI.json writes them

# The path of the UI of a Book, which holds the root with the elements.
const ABOVE := ".."

# path: of the node which has them, from the root. asset: writes a picture.
static func plain(events: Dictionary, path: String, asset: Callable) -> Dictionary:
	var result := {}
	# A scene keeps no order of its own, and the file always has the same one.
	for event in Core.EVENTS:
		if not events.has(event): continue
		var list := []
		for link in events[event]:
			if link.do == CALL or Core.unfinished(link): continue
			var copy := {}
			for key in ["target", "do", "from"] + Core.FUNCTIONS[link.do].keys() + ["at", "when"]:
				if not link.has(key) or key in PATHS and str(link[key]).is_empty(): continue
				copy[key] = link[key]
				if key in PATHS: copy[key] = str(link[key]).trim_prefix("Root/") if path == ABOVE else Core.to_absolute(path, str(link[key]))
				elif key == "image": copy.image = asset.call(link.image)
				elif link[key] is String and link[key].is_empty() and key != "text": copy.erase(key)
			for key in PATHS:
				if copy.get(key) == "": copy.erase(key)
			if copy.get("operation") == "Set": copy.erase("operation")
			list.append(copy)
		if not list.is_empty(): result[event] = list
	return result

# before: what the node has now. Its calls of scripts stay, at the end.
static func native(events: Dictionary, path: String, asset: Callable, before := {}) -> Dictionary:
	var result := {}
	for event in events:
		result[event] = events[event].map(func(link):
			var copy: Dictionary = link.duplicate()
			for key in PATHS:
				if copy.has(key): copy[key] = NodePath("Root/" + copy[key] if path == ABOVE else Core.to_relative(path, copy[key]))
			if copy.has("image"): copy.image = asset.call(copy.image)
			return copy)
	for event in before:
		var calls: Array = before[event].filter(func(link): return link.do == CALL)
		if not calls.is_empty(): result[event] = result.get(event, []) + calls
	return result

static func calls(events: Dictionary) -> Array:
	var result := []
	for event in events: result.append_array(events[event].filter(func(link): return link.do == CALL).map(func(link): return "%s: %s" % [event, link.method]))
	return result
