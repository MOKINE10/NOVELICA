@tool
extends ConfirmationDialog
# Adds a screen to a player, or to the UI of a Book. A template places the first
# elements. They are nodes like any others, and the template is not kept.
const Screen = preload("res://Runtime/Godot/Game/Screen.gd")
const ScreenFile = preload("res://Runtime/Godot/Game/ScreenFile.gd")
const UiScreens = preload("res://Core/UI/UiScreens.gd")
const Templates = preload("res://Core/UI/ScreenTemplates.gd")
const Styles = preload("res://Runtime/Godot/UI/UiStyles.gd")
const Panel_ = preload("res://Runtime/Godot/UI/Kit/Panel.gd")
const IN_BOOK := {"Always Shown": "Its elements are there while the story runs.", "Opened by a Button": "Closed at first. A button, a function or a condition opens it."}

# The player, or the Root of the UI of a Book.
var parent: Node
var history: EditorUndoRedoManager
var _kind: OptionButton
var _name: LineEdit
var _message: Label

func _init() -> void:
	title = "New Screen"
	ok_button_text = "Create"

func _in_book() -> bool: return parent is Control and not parent.has_method("open_screen")

func kinds() -> Array: return IN_BOOK.keys() if _in_book() else Templates.KINDS.keys()

func _ready() -> void:
	var box := VBoxContainer.new()
	box.custom_minimum_size = Vector2(420, 0)
	add_child(box)
	_label(box, "Template" if not _in_book() else "Kind")
	_kind = OptionButton.new()
	for kind in kinds(): _kind.add_item(kind)
	_kind.item_selected.connect(func(_index): _show())
	box.add_child(_kind)
	_label(box, "Name")
	_name = LineEdit.new()
	_name.tooltip_text = "Buttons open the screen by this name."
	_name.text_changed.connect(func(_text): _check())
	register_text_enter(_name)
	box.add_child(_name)
	_message = Label.new()
	_message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_message.custom_minimum_size = Vector2(420, 0)
	box.add_child(_message)
	confirmed.connect(func():
		var made := create(parent, _kind.get_item_text(_kind.selected), _name.text, history)
		if made != null: EditorInterface.edit_node(made)
		queue_free())
	canceled.connect(queue_free)
	_show()

func _label(box: Control, text: String) -> void:
	var label := Label.new()
	label.text = text
	box.add_child(label)

func _show() -> void:
	var kind := _kind.get_item_text(_kind.selected)
	_name.text = kind if not _in_book() and kind not in ["Empty", "Text"] and not parent.has_node(NodePath(kind)) else ""
	_check()

func _check() -> void:
	var problem := problem_of(parent, _name.text)
	get_ok_button().disabled = not problem.is_empty()
	var kind := _kind.get_item_text(_kind.selected)
	_message.text = problem if not problem.is_empty() and not _name.text.is_empty() else IN_BOOK.get(kind, Templates.KINDS.get(kind, ""))

static func problem_of(parent: Node, name_of: String) -> String:
	if name_of.strip_edges().is_empty(): return "Enter a name."
	if not UiScreens.valid_name(name_of): return "A name must not have one of " + " ".join(UiScreens.FORBIDDEN)
	return "%s is already there." % name_of if parent.has_node(NodePath(name_of)) else ""

# The letters which the texts of this project have.
static func font_of(styles: Styles) -> String: return styles.design("Dialog1").text.get("look", {}).get("font", "")

static func create(parent: Node, kind: String, name_of: String, history: EditorUndoRedoManager) -> Node:
	if not problem_of(parent, name_of).is_empty(): return null
	var made: Node
	if IN_BOOK.has(kind):
		made = Panel_.new() if kind == "Opened by a Button" else Control.new()
		if kind == "Opened by a Button": made.background = false
		made.mouse_filter = Control.MOUSE_FILTER_IGNORE
		made.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	else:
		var templates := Templates.new()
		templates.size = [parent.screen_size.x, parent.screen_size.y]
		templates.font = font_of(Styles.of(parent))
		templates.screens = parent._screens().map(func(screen): return str(screen.name))
		made = Screen.new()
		made.name = name_of
		var file := ScreenFile.new()
		file.apply_entry(made, UiScreens.SCREEN.merged(templates.make(kind, name_of if kind == "Text" else ""), true))
		if not file.error.is_empty():
			push_error(file.error)
			made.free()
			return null
	made.name = name_of
	history.create_action("New Screen", UndoRedo.MERGE_DISABLE, parent)
	history.add_do_method(parent, "add_child", made)
	history.add_do_method(made, "set_owner", parent.owner if parent.owner != null else parent)
	if not IN_BOOK.has(kind): history.add_do_method(parent, "_own", made)
	history.add_do_reference(made)
	history.add_undo_method(parent, "remove_child", made)
	history.commit_action()
	return made
