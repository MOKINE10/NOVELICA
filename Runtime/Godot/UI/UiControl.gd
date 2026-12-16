@tool
class_name NovelicaUiControl
extends Resource

enum Target { ALL_UI, SEEK_BAR, CUSTOM }
enum Action { SHOW, HIDE, FADE_IN, FADE_OUT }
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
	if not sync_text_window_appearance: return 0.0
	for entry in entries:
		if entry == null or entry.kind != "main_text": continue
		if not text_window_label.is_empty() and entry.display_name != text_window_label: continue
		if entry.window_fade_enabled and not entry.window_fade_in: return -1.0
		return entry.offset + (entry.window_fade_duration if entry.window_fade_enabled else 0.0)
	return -1.0

func duration() -> float:
	return fade_duration if action in [Action.FADE_IN,Action.FADE_OUT] else 0.0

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
