@tool
extends RefCounted

const Command = preload("res://Core/UI/UiCommand.gd")

static func start_time(command: Dictionary, entries: Array) -> float:
	if not command.sync_text_window_appearance: return 0.0
	for entry in entries:
		if entry == null or entry.kind != "main_text": continue
		if not command.text_window_label.is_empty() and entry.label != command.text_window_label: continue
		if entry.window_fade_enabled and not entry.window_fade_in: return -1.0
		return entry.offset + (entry.window_fade_duration if entry.window_fade_enabled else 0.0)
	return -1.0

static func duration(command: Dictionary) -> float:
	return command.fade_duration if command.action in [Command.Action.FADE_IN, Command.Action.FADE_OUT] else 0.0

static func fade_state(action: int, fade_duration: float, elapsed: float) -> Dictionary:
	var progress := clampf(elapsed / fade_duration, 0.0, 1.0) if fade_duration > 0.0 else 1.0
	return {"alpha": progress if action == Command.Action.FADE_IN else 1.0 - progress,
		"hide": action == Command.Action.FADE_OUT and progress >= 1.0}
