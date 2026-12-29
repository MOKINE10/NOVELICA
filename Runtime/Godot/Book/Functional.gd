@tool
class_name NovelicaFunctional
extends "res://Runtime/Godot/Book/Section.gd"
## Holds the Functional Segments of a Book. The story does not pass through here:
## Call Segment plays a copy of one of them. Each keeps the name which it is given.

# What is shown below in the 2D view, instead of the story.
var editing := false
var _shown: Control
# The stage of the preview is no change of the work.
var _arranging := false

func _ready() -> void:
	super()
	if not Engine.is_editor_hint(): process_mode = Node.PROCESS_MODE_DISABLED

func _renumber() -> void: pass

func _queue_sync() -> void:
	if not _arranging: super()

# They do not follow each other, so none of them begins with another's picture.
func _preview_path(segment: Node) -> Dictionary:
	return {"segments": [segment], "reset": true}

func validate() -> String:
	var problem := super()
	if not problem.is_empty(): return problem
	for child in get_children():
		if child.has_method("branch_kind"): return "Functional cannot contain a Group."
	for segment in get_segments():
		problem = segment.arguments_problem()
		if not problem.is_empty(): return "%s: %s" % [segment.name, problem]
		for step in segment.on_start + segment.on_end:
			if step.action == "Call Segment": return "%s: A Functional Segment cannot call another one." % segment.name
	return ""

# None of these has a meaning here.
func _validate_property(property: Dictionary) -> void:
	super(property) # Keep the Section rule for transient visibility and process mode.
	if property.name in ["next_section_id", "title", "autoplay", "play_trigger", "reset_trigger"]: property.usage &= ~PROPERTY_USAGE_EDITOR

# Preview With. Plays a copy with the values of a call, and leaves the original
# as it is. Without a step the initial values are played.
func play_with(source: Node, step: Dictionary) -> Control:
	leave_preview()
	source.stop()
	claim_segment(source)
	var stage := Control.new()
	stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_arranging = true
	add_child(stage, false, Node.INTERNAL_MODE_BACK)
	_arranging = false
	stage.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_shown = Segment.Calls.make(source, step if not step.is_empty() else {"action": "Call Segment", "call_id": "preview", "segment": source.segment_id, "arguments": {}})
	stage.add_child(_shown)
	_shown.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	source.hide()
	_shown.show()
	_shown.play()
	return _shown

func previews(source: Node) -> bool: return is_instance_valid(_shown) and get_current_segment() == source

func leave_preview() -> void:
	if not is_instance_valid(_shown): return
	_shown.stop()
	var stage := _shown.get_parent()
	_arranging = true
	remove_child(stage)
	_arranging = false
	stage.queue_free()
	_shown = null
	var source := get_current_segment()
	if source != null: source.show()
