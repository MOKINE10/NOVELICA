@tool
extends VBoxContainer
# The buttons in the Inspector of a NovelicaPlayer, of its screens and of its Books.
const NewScreen = preload("res://addons/novelica_block/NewScreen.gd")
const NewUi = preload("res://addons/novelica_block/NewUi.gd")
const ElementList = preload("res://addons/novelica_block/ElementList.gd")
const ScreenSize = preload("res://addons/novelica_block/ScreenSize.gd")
const BookEntry = preload("res://Runtime/Godot/Game/BookEntry.gd")

var history: EditorUndoRedoManager

func setup_player(player: Node) -> void:
	if player.conflict:
		_label("%s and this scene say something else. Which one do you want to keep?" % player._path().get_file())
		_button("Use " + player._path().get_file(), "Takes the screens and settings from the file. What was changed only in this scene is lost.", func():
			player.use_file()
			EditorInterface.mark_scene_as_unsaved())
		_button("Keep This Scene", "The file is written from this scene at the next save.", func():
			player.keep_scene()
			EditorInterface.mark_scene_as_unsaved())
		return
	_button("+ New Screen", "Adds a screen below this player, with the elements of a template.", func(): new_screen(player))
	_button("+ Add Book", "Adds an entry for a Book. Choose its scene in the Inspector.", func(): add_book(player))
	_button("Change Screen Size", "Shows first what happens to the elements which are already placed.", func():
		var dialog := ScreenSize.new()
		dialog.player = player
		dialog.history = history
		_open(dialog))

func setup_screen(screen: Node) -> void:
	var player := screen.get_parent()
	if player == null or not player.has_method("save_file"): return
	if not screen.only_godot.is_empty(): _label("Only in Godot: " + ", ".join(screen.only_godot))
	_button("+ New UI", "Adds an element to this screen.", func(): new_ui(screen))
	_button("+ New Screen", "Adds another screen to this player, with the elements of a template.", func(): new_screen(player))
	_list(screen)

func setup_book(entry: Node) -> void:
	var path: String = entry.path()
	var button := _button("Open Book", "Opens the scene of this Book.", func(): EditorInterface.open_scene_from_path(entry.path()))
	button.disabled = path.is_empty() or not ResourceLoader.exists(path)

func setup_ui(ui: Node) -> void:
	_button("+ New UI", "Adds an element to the UI of this Book.", func(): new_ui(ui.get_node("Root")))
	_list(ui.get_node("Root"))

func new_ui(parent: Node) -> void:
	var dialog := NewUi.new()
	dialog.parent = parent
	dialog.history = history
	_open(dialog)

func _list(root: Node) -> void:
	var list := ElementList.new()
	list.history = history
	list.setup(root)
	add_child(list)

func new_screen(parent: Node) -> void:
	var dialog := NewScreen.new()
	dialog.parent = parent
	dialog.history = history
	_open(dialog)

func add_book(player: Node) -> void:
	var entry := BookEntry.new()
	entry.name = "Book"
	history.create_action("Add Book", UndoRedo.MERGE_DISABLE, player)
	history.add_do_method(player, "add_child", entry, true)
	history.add_do_method(entry, "set_owner", player.owner if player.owner != null else player)
	history.add_do_reference(entry)
	history.add_undo_method(player, "remove_child", entry)
	history.commit_action()
	EditorInterface.edit_node(entry)

func _open(dialog: Window) -> void:
	EditorInterface.popup_dialog_centered(dialog)
	# A text which wraps counts as very tall until it has its width.
	await dialog.get_tree().process_frame
	if is_instance_valid(dialog): dialog.reset_size()

func _label(text: String) -> void:
	var label := Label.new()
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(label)

func _button(text: String, tip: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.tooltip_text = tip
	button.pressed.connect(action)
	add_child(button)
	return button
