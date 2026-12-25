@tool
extends RefCounted

const Formula = preload("res://Core/Interaction/Formula.gd")
# Linear, balanced events keep storage and traversal independent of call depth.
# The prefix contains only real, reachable Segments. Length also counts the
# sealed tail, including estimates for nested, unresolved Groups.
var events: Array = []
var choices := {}
var estimates := {}
var prefix := []
var resets := {}
var frontier := -1
var length := 0
var positions := []
var skipped := {}
var gaps := {}
var _ends := {}
var _segment_events := {}
var _enclosing := {}
var _routes := {}
var _conditions := {}
var error := ""

func build(items: Array, randomize_length := true) -> void:
	events = items
	choices.clear()
	skipped.clear()
	estimates.clear()
	_ends.clear()
	_segment_events.clear()
	_enclosing.clear()
	_routes.clear()
	_conditions.clear()
	error = ""
	var stack := [{"kind": "root", "size": 0}]
	for i in events.size():
		var item: Dictionary = events[i]
		var top: Dictionary = stack.back()
		match item.kind:
			"segment":
				if top.kind == "group": return _fail("Segment must belong to a Route.")
				_segment_events[item.index] = i
				if top.kind == "route": _enclosing[item.index] = stack[-2].index
				top.size += 1
			"group":
				if top.kind == "group": return _fail("Group must belong to a Route.")
				_routes[i] = []
				stack.append({"kind": "group", "index": i, "sizes": []})
			"route":
				if top.kind != "group": return _fail("Route must belong to a Group.")
				_routes[top.index].append(i)
				if not item.condition.strip_edges().is_empty():
					var formula := Formula.new(item.condition)
					if not formula.error.is_empty(): return _fail(item.name + " / " + formula.error)
					_conditions[i] = formula
				stack.append({"kind": "route", "index": i, "size": 0})
			"/route":
				if top.kind != "route" or top.size == 0: return _fail("Each Route needs at least one Segment.")
				stack.pop_back()
				_ends[top.index] = i
				stack.back().sizes.append(top.size)
			"/group":
				if top.kind != "group" or top.sizes.is_empty(): return _fail("Each Group needs a Route.")
				stack.pop_back()
				var index: int = top.index
				_ends[index] = i
				if not estimates.has(index):
					var sizes: Array = top.sizes
					match events[index].mode:
						"Fixed": estimates[index] = maxi(1, events[index].length)
						"Random": estimates[index] = randi_range(sizes.min(), sizes.max()) if randomize_length else sizes.min()
						_: estimates[index] = roundi(float(sizes.reduce(func(a, b): return a + b)) / sizes.size())
				stack.back().size += estimates[index]
			_: return _fail("Unknown route event.")
	if stack.size() != 1: return _fail("Incomplete Group or Route.")
	_project()

func _fail(reason: String) -> void:
	error = reason

func _project() -> void:
	positions.clear()
	gaps.clear()
	prefix.clear()
	resets.clear()
	frontier = -1
	length = 0
	var i := 0
	var reset := false
	while i < events.size():
		var item: Dictionary = events[i]
		match item.kind:
			"segment":
				if frontier == -1:
					if reset: resets[prefix.size()] = true
					prefix.append(item.index)
					positions.append(length)
				reset = false
				length += 1
			"group":
				if choices.has(i):
					i = choices[i]
				else:
					if skipped.has(i):
						if frontier < 0 and not gaps.has(prefix.size()): gaps[prefix.size()] = i
						reset = true
					elif frontier == -1: frontier = i
					length += estimates[i]
					i = _ends[i]
			"/route":
				# Jump over unchosen siblings and mark the next Segment as a join.
				i = _ends[item.parent]
				reset = true
		i += 1

func open(variables: Dictionary, at := -1) -> bool:
	if at == -1: at = frontier
	if at < 0: return false
	for route in _routes[at]:
		if not _conditions.has(route) or _conditions[route].matches(variables):
			choices[at] = route
			skipped.erase(at)
			_project()
			return true
	return false

# A changed answer reopens only the Groups after that Segment.
func forget_after(segment: int) -> void:
	var at: int = _segment_events.get(segment, events.size())
	for record in [choices, skipped]:
		for group in record.keys():
			if group > at: record.erase(group)
	_project()

# One exit per boundary, including a Group at the very end of a Section.
# At a shared boundary the innermost Group finishes the playing tracks.
func exit_fades(index: int, jumping := false, destination := -1) -> Dictionary:
	if not can_seek(index): return {}
	var source: int = prefix[index]
	if not _enclosing.has(source): return {}
	var group: int = _enclosing[source]
	if jumping:
		var target: int = _segment_events.get(destination, -1)
		if target > group and target < _ends[group]: return {}
	else:
		var following: int = _segment_events[source] + 1
		if following >= events.size() or events[following].kind != "/route": return {}
	return events[group].get("fade_out", {"BGM": 2.0, "Ambient": 2.0})

# Segments which can follow this one: the next in order, and the first of every
# Route when a Group comes next. Jumps are not considered.
func following(index: int) -> Array:
	var at: int = _segment_events.get(index, events.size()) + 1
	while at < events.size() and events[at].kind == "/route": at = _ends[events[at].parent] + 1
	return _first_segments(at)

func _first_segments(at: int) -> Array:
	if at >= events.size(): return []
	match events[at].kind:
		"segment": return [events[at].index]
		"group":
			var result := []
			for route in _routes[at]: result.append_array(_first_segments(route + 1))
			return result
	return []

func reveal(index: int, priority := true, check_only := false) -> int:
	var stack := []
	for i in events.size():
		var item: Dictionary = events[i]
		match item.kind:
			"group": stack.append(i)
			"route": stack.append(i)
			"/route", "/group": stack.pop_back()
			"segment":
				if item.index != index: continue
				if not priority:
					for k in range(0, stack.size(), 2):
						if choices.get(stack[k], stack[k + 1]) != stack[k + 1]: return -1
				if check_only: return index
				for k in range(0, stack.size(), 2):
					choices[stack[k]] = stack[k + 1]
					skipped.erase(stack[k])
				_project()
				while frontier != -1 and frontier < i:
					skipped[frontier] = true
					_project()
				return prefix.find(index)
	return -1

func at_position(tick: int) -> int:
	return positions.find(tick)

func can_seek(index: int) -> bool:
	return index >= 0 and index < prefix.size()

func after_join(index: int) -> bool:
	return resets.has(head(index))

func head(index: int) -> int:
	for i in range(index, 0, -1):
		if resets.has(i): return i
	return 0
