@tool
extends CheckBox
# The box at the top of every element of a UI: with what the game begins. The
# eye in the scene tree only changes what the author sees.
const Shown = preload("res://Runtime/Godot/UI/Shown.gd")

var node: Control
var history: EditorUndoRedoManager

func _ready() -> void:
	text = "Is Shown"
	tooltip_text = "The game begins with this element shown. The story, a button or a script (is_shown) can change it later. The eye in the scene tree is only for looking while editing."
	set_pressed_no_signal(Shown.authored(node))
	toggled.connect(choose)

func _process(_delta: float) -> void:
	if is_instance_valid(node) and button_pressed != Shown.authored(node): set_pressed_no_signal(Shown.authored(node))

func choose(value: bool) -> void: put(node, value, history)

static func put(of: Control, value: bool, manager: EditorUndoRedoManager) -> void:
	manager.create_action("Is Shown " + str(of.name), UndoRedo.MERGE_DISABLE, of)
	for change in Shown.changes(of, value):
		manager.add_do_property(of, change[0], change[1])
		manager.add_undo_property(of, change[0], Shown.authored(of))
	manager.commit_action()
