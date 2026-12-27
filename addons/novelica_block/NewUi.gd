@tool
extends ConfirmationDialog
# Adds an element to the UI of a Book. It is a node like any other.
const Elements = preload("res://Runtime/Godot/UI/UiElements.gd")
const UiScreens = preload("res://Core/UI/UiScreens.gd")
const KINDS := {"Panel": "Holds other elements, which come and go together.", "Button": "Tells that it is pressed. What happens then is chosen under its Events.", "Text": "A line of text, also with the value of a variable.",
	"Image": "A picture.", "Gauge": "Shows the value of a variable.", "List": "Places what lies in it one after the other, and scrolls.",
	"Choice": "Takes one of several answers.", "TextInput": "Takes a text.", "Slider": "Takes a number.", "Toggle": "Takes on or off.", "InputPanel": "Takes several inputs together.",
	"StoryPanel": "A Panel for which the story waits while the player has it open.", "OpenScreenButton": "A button which opens a screen of the NovelicaPlayer.", "SegmentButton": "A button which goes to a Segment.", "LinkButton": "A button which opens a page in the browser.", "ImageButton": "A button which shows a picture large."}
const SIZES := {"Panel": Vector2(960, 540), "StoryPanel": Vector2(960, 540), "InputPanel": Vector2(960, 540), "Text": Vector2(480, 60), "Image": Vector2(320, 320), "List": Vector2(480, 540)}

# The Root of the UI.
var parent: Node
var history: EditorUndoRedoManager
var _kind: OptionButton
var _name: LineEdit
var _message: Label

func _init() -> void:
	title = "New UI"
	ok_button_text = "Create"

func _ready() -> void:
	var box := VBoxContainer.new()
	box.custom_minimum_size = Vector2(420, 0)
	add_child(box)
	_label(box, "Kind")
	_kind = OptionButton.new()
	for kind in KINDS: _kind.add_item(kind)
	_kind.item_selected.connect(func(_index): _show())
	box.add_child(_kind)
	_label(box, "Name")
	_name = LineEdit.new()
	_name.tooltip_text = "Functions, buttons and scripts find it by this name."
	_name.text_changed.connect(func(_text): _check())
	register_text_enter(_name)
	box.add_child(_name)
	_message = _label(box, "")
	_message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_message.custom_minimum_size = Vector2(420, 0)
	confirmed.connect(func():
		var made := create(parent, _kind.get_item_text(_kind.selected), _name.text, history)
		if made != null: EditorInterface.edit_node(made)
		queue_free())
	canceled.connect(queue_free)
	_show()

func _label(box: Control, text: String) -> Label:
	var label := Label.new()
	label.text = text
	box.add_child(label)
	return label

func _show() -> void:
	var kind := _kind.get_item_text(_kind.selected)
	_name.text = kind if not parent.has_node(NodePath(kind)) else ""
	_check()

func _check() -> void:
	var problem := problem_of(parent, _name.text)
	get_ok_button().disabled = not problem.is_empty()
	_message.text = problem if not problem.is_empty() and not _name.text.is_empty() else KINDS[_kind.get_item_text(_kind.selected)]

static func problem_of(parent: Node, name_of: String) -> String:
	if name_of.strip_edges().is_empty(): return "Enter a name."
	if name_of != name_of.validate_node_name() or not UiScreens.valid_name(name_of): return "A name must not have one of " + " ".join(UiScreens.FORBIDDEN)
	return "%s is already there." % name_of if parent.has_node(NodePath(name_of)) else ""

static func create(parent: Node, kind: String, name_of: String, history: EditorUndoRedoManager) -> Node:
	if not problem_of(parent, name_of).is_empty(): return null
	var made: Control = Elements.new()._create(kind)
	if "sizing" in made: made.sizing = "Design"
	if kind == "Text": made.text = name_of
	made.name = name_of
	# In the middle of the screen.
	made.size = SIZES.get(kind, Vector2(320, 80))
	made.set_anchors_and_offsets_preset(Control.PRESET_CENTER, Control.PRESET_MODE_KEEP_SIZE)
	history.create_action("New UI", UndoRedo.MERGE_DISABLE, parent)
	history.add_do_method(parent, "add_child", made)
	history.add_do_method(made, "set_owner", parent.owner if parent.owner != null else parent)
	history.add_do_reference(made)
	history.add_undo_method(parent, "remove_child", made)
	history.commit_action()
	return made
