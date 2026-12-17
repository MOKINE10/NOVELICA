@tool
class_name NovelicaUiControl
extends Resource

const CoreData = preload("res://Runtime/Godot/Block/CoreData.gd")
const Timing = preload("res://Core/Block/UiTiming.gd")
const Command = preload("res://Core/UI/UiCommand.gd")

enum Target { ALL_UI = Command.Target.ALL_UI, SEEK_BAR = Command.Target.SEEK_BAR, CUSTOM = Command.Target.CUSTOM }
enum Action { SHOW = Command.Action.SHOW, HIDE = Command.Action.HIDE,
	FADE_IN = Command.Action.FADE_IN, FADE_OUT = Command.Action.FADE_OUT }
@export var target: Target = Target.SEEK_BAR:
	set(value): target=value; notify_property_list_changed(); emit_changed()
## Relative to UILayer/Root. A parent affects its descendants.
@export var target_path: NodePath:
	set(value): target_path=value; emit_changed()
@export var action: Action = Action.SHOW:
	set(value): action=value; notify_property_list_changed(); emit_changed()
@export_range(0,10,0.1,"or_greater") var fade_duration := 0.3:
	set(value): fade_duration=maxf(0.0,value) if is_finite(value) else 0.0; emit_changed()
@export var sync_text_window_appearance := false:
	set(value): sync_text_window_appearance=value; notify_property_list_changed(); emit_changed()
## Empty selects the first Main Text in this Block.
@export var text_window_label: String = "":
	set(value): text_window_label=value; emit_changed()

func start_time(entries: Array) -> float:
	return Timing.start_time(CoreData.command_data(self), CoreData.entries_data(entries))

func duration() -> float:
	return Timing.duration(CoreData.command_data(self))

static func ordered(commands: Array, entries: Array) -> Array:
	var result := commands.duplicate()
	# Stable insertion sort preserves array order for simultaneous commands.
	for i in range(1, result.size()):
		var j := i
		while j > 0 and result[j] != null and (result[j-1] == null or result[j].start_time(entries) < result[j-1].start_time(entries)):
			var previous = result[j-1]
			result[j-1] = result[j]
			result[j] = previous
			j -= 1
	return result

func _validate_property(property: Dictionary) -> void:
	if property.name == "target_path" and target != Target.CUSTOM: property.usage &= ~PROPERTY_USAGE_EDITOR
	if property.name == "fade_duration" and action not in [Action.FADE_IN,Action.FADE_OUT]: property.usage &= ~PROPERTY_USAGE_EDITOR
	if property.name == "text_window_label" and not sync_text_window_appearance: property.usage &= ~PROPERTY_USAGE_EDITOR
