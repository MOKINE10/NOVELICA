@tool
extends RefCounted

const Effects = preload("res://Core/Effects/ObjectEffects.gd")
const UiTiming = preload("res://Core/Block/UiTiming.gd")
const Transition = preload("res://Core/Block/CharacterTransition.gd")

static func normalized_wait(seconds: float) -> float:
	return roundf(seconds * 100.0) / 100.0 if seconds > 0.0 and is_finite(seconds * 100.0) else 0.0

var hold_start := 0.0
var gaps: Array = []
var entry_durations: Array[float] = []
var _changes := {}
# {index: {"start", "duration"}} of the texts shown one character after another.
var _typing := {}
# {index: data} of objects shown differently. The timing stays as authored.
var _shown := {}
var elapsed := 0.0
var duration := 0.0
var _data: Dictionary = {}
var _objects: Array = []
var _commands: Array = []

func start(data: Dictionary) -> void:
	# Authoring data and runtime state never share mutable arrays/dictionaries.
	_data = data.duplicate(true)
	elapsed = 0.0
	hold_start = _data.bg_duration
	_changes = _data.get("changes", {}).duplicate()
	_typing = _data.get("typing", {})
	_shown = _data.get("shown", {})
	gaps.clear()
	entry_durations.clear()
	var spans := []
	_objects.clear()
	_commands.clear()
	for i in _data.objects.size():
		var entry = _data.objects[i]
		var span := Effects.duration(entry) if entry != null else 0.0
		if _changes.has(i): span = maxf(span, Transition.DURATION)
		if _typing.has(i): span = maxf(span, _typing[i].start + _typing[i].duration)
		entry_durations.append(span)
		_objects.append({"started": false, "time": 0.0, "state": {}})
		if entry != null:
			spans.append([entry.offset, entry.offset + span])
	for i in _data.ui_commands.size():
		var command: Dictionary = _data.ui_commands[i]
		var at := UiTiming.start_time(command, _data.objects)
		if at < 0.0: continue
		_commands.append({"index": i, "at": at, "started": false})
		spans.append([at, at + UiTiming.duration(command)])
	# Only uncovered intervals are idle. Instant appearances divide idle spans.
	spans.sort_custom(func(a, b): return a[0] < b[0])
	for span in spans:
		if span[0] > hold_start + 0.000001: gaps.append([hold_start, span[0]])
		hold_start = maxf(hold_start, span[1])
	duration = hold_start + normalized_wait(_data.get("wait", 0.0))
	_commands.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return a.index < b.index if a.at == b.at else a.at < b.at)

static func typed_share(typing: Dictionary, time: float) -> float:
	if time + 0.000001 < typing.start: return 0.0
	return clampf((time - typing.start) / typing.duration, 0.0, 1.0) if typing.duration > 0.0 else 1.0

func advance(delta: float) -> Dictionary:
	if _data.is_empty() or delta < 0.0 or not is_finite(delta): return {}
	elapsed += delta
	var frame := {"elapsed": elapsed, "transitions": {}, "started": [], "objects": [], "ui": [],
		"bg_progress": Effects.progress(elapsed, _data.bg_duration)}
	for command in _commands:
		if elapsed + 0.000000001 < command.at: continue
		var event: Dictionary = _data.ui_commands[command.index].duplicate()
		event["index"] = command.index
		event["begin"] = not command.started
		event["elapsed"] = maxf(0.0, elapsed - command.at)
		frame.ui.append(event)
		command.started = true
	for i in _changes.keys():
		var blend := Transition.sample(elapsed - _data.objects[i].offset)
		frame.transitions[i] = blend
		if blend.finished: _changes.erase(i)
	# All starts precede all steps, preserving simultaneous starts and the legacy
	# Jitter sampling order (a zero-time sample on begin, then one per update).
	for i in _data.objects.size():
		var entry = _data.objects[i]
		if entry == null or _objects[i].started: continue
		if entry.offset <= elapsed + 0.000001:
			_objects[i].started = true
			_objects[i].state = _evaluate(_shown.get(i, entry), _objects[i], 0.0)
			frame.started.append({"index": i, "block_id": _data.block_id,
				"label": entry.label, "offset": entry.offset})
	for i in _data.objects.size():
		if not _objects[i].started: continue
		var entry: Dictionary = _data.objects[i]
		var runtime: Dictionary = _objects[i]
		runtime.time += minf(delta, maxf(0.0, elapsed - entry.offset))
		runtime.state = _evaluate(_shown.get(i, entry), runtime, runtime.time)
		if _typing.has(i): runtime.state.typed = typed_share(_typing[i], runtime.time)
		if frame.transitions.has(i): runtime.state.alpha = frame.transitions[i].incoming
		frame.objects.append({"index": i, "block_id": _data.block_id,
			"label": entry.label, "state": runtime.state.duplicate()})
	return frame

func _evaluate(entry: Dictionary, runtime: Dictionary, time: float) -> Dictionary:
	var noise_x := 0.0
	var noise_y := 0.0
	var was_quaking: bool = runtime.state.get("quaking", entry.quake_enabled and Effects.quake_duration(entry) > 0.0)
	if was_quaking and entry.q_jitter and entry.q_decay_enabled:
		# Preserve the existing global RNG and update-dependent sampling policy.
		noise_x = randf_range(-1.0, 1.0)
		noise_y = randf_range(-1.0, 1.0)
	return Effects.evaluate(entry, time, noise_x, noise_y)
