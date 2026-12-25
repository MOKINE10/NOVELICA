@tool
extends RefCounted

const Command = preload("res://Core/UI/UiCommand.gd")
const Timing = preload("res://Core/Block/UiTiming.gd")

# One state per UI layer, shared by all Blocks. Each value contains the local
# visibility and RGBA modulation, never the inherited visibility of a parent.
var _current := {}
var _defaults := {}
var _section := {}
var _section_changed := []
var _active := {}
var _serial := 0

func sync(snapshot: Dictionary) -> void:
	_current = snapshot.duplicate(true)

func observe(id: String, value: Dictionary) -> void:
	_current[id] = value.duplicate(true)

func capture() -> Dictionary:
	return _current.duplicate(true)

func value(id: String) -> Dictionary:
	return _current.get(id, {}).duplicate(true)

func _remember(id: String) -> void:
	if not _defaults.has(id): _defaults[id] = value(id)

# Tokens distinguish identical commands, repeated plays and overlapping fades.
# Reset and seek cancel tokens without recycling them.
func begin(command: Dictionary) -> int:
	var id: String = command.target_id
	if id.is_empty() or not _current.has(id): return 0
	_remember(id)
	_serial += 1
	_active[id] = {"token": _serial, "action": command.action, "duration": command.fade_duration}
	var state: Dictionary = _current[id]
	match command.action:
		Command.Action.SHOW, Command.Action.FADE_OUT:
			state.visible = true
			state.modulate[3] = 1.0
		Command.Action.HIDE:
			state.visible = false
		Command.Action.FADE_IN:
			state.visible = true
			state.modulate[3] = 0.0
	return _serial

func step(id: String, token: int, elapsed: float) -> bool:
	if not _current.has(id) or not _active.has(id): return false
	var active: Dictionary = _active[id]
	if active.token != token or active.action not in [Command.Action.FADE_IN, Command.Action.FADE_OUT]: return false
	var fade := Timing.fade_state(active.action, active.duration, elapsed)
	_current[id].modulate[3] = fade.alpha
	if fade.hide: _current[id].visible = false
	return true

func reset() -> void:
	_active.clear()
	for id in _defaults:
		if _current.has(id): _current[id] = _defaults[id]
	_defaults.clear()

func restore(snapshot: Dictionary) -> void:
	_active.clear()
	for id in snapshot:
		if not _current.has(id): continue
		_remember(id)
		_current[id] = snapshot[id].duplicate(true)

func mark_section() -> void:
	_section = capture()
	_section_changed = _defaults.keys()

func rewind_section() -> void:
	reset()
	restore(_section)

# What the story had changed at the start of the Section, for a bookmark.
func section_changes() -> Dictionary:
	var result := {}
	for id in _section_changed:
		if _section.has(id): result[id] = _section[id].duplicate(true)
	return result

# Saving a preview must leave the current playback and its active tokens intact.
func authored() -> Dictionary:
	var result := capture()
	for id in _defaults:
		if result.has(id): result[id] = _defaults[id].duplicate(true)
	return result
