@tool
extends HBoxContainer
# The same setting as that of an object of a Block, for every element of a UI.
const Opacity = preload("res://Runtime/Godot/UI/Opacity.gd")

var node: Control
var history: EditorUndoRedoManager
var spin := EditorSpinSlider.new()

func _ready() -> void:
	var label := Label.new()
	label.text = "Opacity"
	label.size_flags_horizontal = SIZE_EXPAND_FILL
	add_child(label)
	tooltip_text = "How strongly this element is drawn, with all that is in it. Show and fades end at this strength."
	label.mouse_filter = MOUSE_FILTER_PASS
	spin.min_value = 0.0
	spin.max_value = Opacity.FULL
	spin.step = 0.1
	spin.suffix = "%"
	spin.size_flags_horizontal = SIZE_EXPAND_FILL
	spin.set_value_no_signal(Opacity.of(node))
	spin.value_changed.connect(choose)
	add_child(spin)

func _process(_delta: float) -> void:
	if is_instance_valid(node) and not is_equal_approx(spin.value, Opacity.of(node)): spin.set_value_no_signal(Opacity.of(node))

func choose(value: float) -> void: put(node, value, history)

static func put(of: Control, value: float, manager: EditorUndoRedoManager) -> void:
	if value == Opacity.of(of): return
	manager.create_action("Opacity of " + str(of.name), UndoRedo.MERGE_ENDS, of)
	manager.add_do_method(Opacity, "put", of, value)
	manager.add_undo_method(Opacity, "put", of, Opacity.of(of))
	manager.commit_action()
