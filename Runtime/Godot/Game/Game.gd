class_name NovelicaGame
extends Control
## A whole game around one or more Books: the screens, the settings and the bookmarks.
## Its children are NovelicaScreen nodes. Templates/Game.tscn has a set to
## start from.

const Settings = preload("res://Runtime/Godot/Settings/PlayerSettings.gd")
const DataFile = preload("res://Runtime/Godot/Settings/DataFile.gd")
const Mixer = preload("res://Runtime/Godot/Audio/Mixer.gd")
const Bookmark = preload("res://Core/Book/Bookmark.gd")
const Bookmarks = preload("res://Runtime/Godot/Game/Bookmarks.gd")
const BookEntry = preload("res://Runtime/Godot/Game/BookEntry.gd")
const DEFAULT_THEME = preload("res://Runtime/Godot/UI/Kit/InputTheme.tres")
const Variables = preload("res://Core/Interaction/Variables.gd")
const Screen = preload("res://Runtime/Godot/Game/Screen.gd")

## In the order in which the player sees them.
@export var books: Array[BookEntry] = []
@export_group("Screens")
@export var first_screen := "Startup"
@export var title_screen := "Title"
## Opened during the story by the cancel key or a right click.
@export var menu_screen := "Menu"
## Opened when the story has ended.
@export var ending_screen := "Title"
## Shown while the Book is still being loaded. It may be missing.
@export var loading_screen := "Loading"
## Time to fade to black and back between the story and the screens.
@export_range(0.0, 5.0, 0.1, "suffix:s") var transition := 0.6
@export_group("Saving")
## Keeps the current place by itself, for Continue.
@export var autosave := true
@export var save_folder := "user://novelica"
@export_group("Messages")
@export var yes_text := "はい"
@export var no_text := "いいえ"
@export var close_text := "閉じる"
@export var failed_text := "この場面を開けませんでした。"

## The Book is in the tree, but does not play yet. Connect a game script here.
signal story_ready(book: Node)
signal story_ended
signal screen_changed(screen: String)

var bookmarks: Bookmarks
var settings: Settings:
	get: return Settings.shared()
# The running Book, or null on the title screen.
var book: Node
var _entry: BookEntry
var _story: Node
var _stack: Array[String] = []
var _was_paused := false
var _picture: Image
var _busy := false
var _new_story := false
# {book_id: {variable: value}} with Save In System.
var _system := {}
# {variable: value} with Save In Shared, for the conditions of the Books.
var shared := {}
var _unsaved := false
var _music := AudioStreamPlayer.new()
var _music_screen := ""
var _music_fade: Tween
var _cover := ColorRect.new()
var _dialog: CanvasLayer
var _focused: Control
var _locale := ""

func _ready() -> void:
	settings.keep(save_folder.path_join("settings.json"))
	bookmarks = Bookmarks.new(save_folder.path_join("bookmarks"))
	var file := DataFile.read(save_folder.path_join("system.json"))
	if file.get("shared") is Dictionary: shared = Bookmark.decode(file.shared)
	var saved: Variant = file.get("books")
	if saved is Dictionary:
		for id in saved:
			if saved[id] is Dictionary: _system[id] = Bookmark.decode(saved[id])
	_locale = TranslationServer.get_locale()
	settings.language_changed.connect(_language_chosen)
	_language_chosen(settings.language)
	get_tree().root.size_changed.connect(_window_changed)
	add_child(_music, false, INTERNAL_MODE_BACK)
	_music.bus = Mixer.bus("BGM")
	_music.finished.connect(func():
		if not _music_screen.is_empty(): _music.play())
	var layer := CanvasLayer.new()
	layer.layer = 250
	_cover.color = Color(0, 0, 0, 0)
	_cover.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_cover.hide()
	layer.add_child(_cover)
	add_child(layer, false, INTERNAL_MODE_BACK)
	books = books.filter(func(entry): return entry != null and not entry.path().is_empty())
	if books.is_empty(): push_warning("NovelicaGame has no Books.")
	for entry in books:
		if entry._formula != null and not entry._formula.error.is_empty(): push_warning("%s: %s" % [entry.title, entry._formula.error])
	# The only one can be loaded before the player asks for it.
	if books.size() == 1: ResourceLoader.load_threaded_request(books[0].path())
	_stack = [first_screen if _screen(first_screen) != null else title_screen]
	_refresh()
	if _screen(_stack[0]) == null: new_game()

func _exit_tree() -> void:
	_save_picture()
	_save_system()
	settings.flush()
	if settings.language_changed.is_connected(_language_chosen): settings.language_changed.disconnect(_language_chosen)

# The last moment at which the picture of the story can still be taken.
func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST and bookmarks != null:
		if _stack.is_empty(): _take_picture()
		_save_picture()

func _language_chosen(language: String) -> void:
	# Screens use the translations of the Godot project.
	TranslationServer.set_locale(_locale if language.is_empty() else language)

func _window_changed() -> void:
	# The window can also be changed from outside, and takes a moment for it.
	await get_tree().create_timer(1.0).timeout
	settings.follow_window()

func _screens() -> Array:
	return get_children().filter(func(child): return child is Screen)

func _screen(title: String) -> Screen:
	return get_node_or_null(NodePath(title)) as Screen if not title.is_empty() else null

func current_screen() -> String:
	return _stack.back() if not _stack.is_empty() else ""

func in_story() -> bool:
	return is_instance_valid(book)

func _show_screens() -> void:
	for screen in _screens():
		screen.set_open(str(screen.name) == current_screen() if screen.role == "Screen" else _stack.is_empty() and in_story() and not book.interface_hidden)

func _refresh() -> void:
	_show_screens()
	_update_music()
	screen_changed.emit(current_screen())

func _update_music() -> void:
	var wanted := ""
	for title in _stack:
		if _screen(title) != null and _screen(title).music != null: wanted = title
	# Two songs never play at once.
	if in_story(): book.music_paused = not wanted.is_empty()
	if wanted == _music_screen: return
	_music_screen = wanted
	if _music_fade != null: _music_fade.kill()
	if wanted.is_empty():
		_music_fade = create_tween()
		_music_fade.tween_property(_music, "volume_linear", 0.0, maxf(0.05, transition))
		_music_fade.tween_callback(_music.stop)
		return
	_music.stream = _screen(wanted).music
	_music.volume_linear = _screen(wanted).music_volume / 100.0
	_music.play()

# Opens a screen on top. The story stops until the last one is closed.
func open_screen(title: String) -> void:
	if _busy or _dialog != null: return
	if _screen(title) == null:
		push_warning("NovelicaGame has no screen named " + title)
		return
	if _stack.is_empty() and in_story():
		book.show_interface()
		_was_paused = book.paused
		_take_picture()
		_save_picture()
		_focused = get_viewport().gui_get_focus_owner()
		book.pause()
	get_viewport().gui_release_focus()
	if _stack.has(title): _stack.resize(_stack.find(title) + 1)
	else: _stack.append(title)
	_refresh()

func can_go_back() -> bool:
	return _stack.size() > 1 or (in_story() and not _stack.is_empty())

func back() -> void:
	if _busy or not can_go_back(): return
	_stack.pop_back()
	get_viewport().gui_release_focus()
	_refresh()
	if not _stack.is_empty(): return
	if not _was_paused: book.resume()
	if is_instance_valid(_focused) and _focused.is_visible_in_tree(): _focused.grab_focus()
	_focused = null

# Leaves the story, if there is one, and everything which was open.
func go_to(title: String) -> void:
	if _busy: return
	if _screen(title) == null:
		push_warning("NovelicaGame has no screen named " + title)
		title = title_screen
	_save_picture()
	await _change(func():
		_leave_story()
		_stack = [title] as Array[String]
		_refresh())

func show_title() -> void: await go_to(title_screen)

func _change(action: Callable) -> void:
	_busy = true
	if transition > 0.0:
		_cover.show()
		await _fade(1.0)
	await action.call()
	_busy = false
	if transition > 0.0:
		await _fade(0.0)
		if not _busy: _cover.hide()

func _fade(alpha: float) -> void:
	var tween := create_tween()
	tween.tween_property(_cover, "color:a", alpha, transition * 0.5)
	await tween.finished

# Starts a Book from the beginning, by default the first one.
func new_game(entry: BookEntry = null) -> void:
	await _start([entry] if entry != null else books.slice(0, 1), "", func():
		_new_story = true
		return book.play_new())

func can_continue() -> bool:
	return not bookmarks.newest().is_empty()

func continue_game() -> void:
	if can_continue(): await load_bookmark(bookmarks.newest())

func load_bookmark(slot: String) -> void:
	var data := bookmarks.read(slot)
	if data.is_empty():
		say(failed_text)
		return
	# The remembered scene comes first. The others are tried when it has moved.
	var entries := books.filter(func(entry): return entry.path() == data.get("scene", ""))
	entries.append_array(books.filter(func(entry): return not entry in entries))
	await _start(entries, str(data.state.get("book_id", "")), func():
		_new_story = false
		return book.restore_bookmark(data.state))

# The Book is only named when there is more than one.
func _describe() -> Dictionary:
	var result: Dictionary = book.describe_scene()
	result.scene = _entry.path()
	result.book = _entry.title if books.size() > 1 else ""
	return result

func save_bookmark(slot: String) -> bool:
	return in_story() and bookmarks.write(slot, book.capture_bookmark(), _describe(), _picture)

# Plays from one of the entries. The id picks the right Book for a bookmark.
func _start(entries: Array, book_id: String, action: Callable) -> void:
	if _busy: return
	await _change(func():
		var running: bool = in_story() and (book.book_id == book_id if not book_id.is_empty() else _entry in entries)
		if not running:
			_leave_story()
			for entry in entries:
				if not await _open_book(entry): continue
				if book_id.is_empty() or book.book_id == book_id: break
				_leave_story()
			if not in_story():
				if _stack.is_empty(): _stack = [title_screen] as Array[String]
				_refresh()
				say(failed_text)
				return
			story_ready.emit(book)
		if action.call():
			_stack.clear()
			_refresh()
			return
		push_warning("Cannot start the story: " + book.last_error)
		# A bookmark which does not fit leaves a running story alone.
		if not running or not book.playing:
			_leave_story()
			if _screen(title_screen) != null and (running or _stack.is_empty()): _stack = [title_screen] as Array[String]
		_refresh()
		say(failed_text))

func _open_book(entry: BookEntry) -> bool:
	var path := entry.path()
	if path.is_empty() or not ResourceLoader.exists(path): return false
	# Asking again is harmless when it is loading or loaded already.
	ResourceLoader.load_threaded_request(path)
	if ResourceLoader.load_threaded_get_status(path) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
		if _screen(loading_screen) != null:
			_stack.append(loading_screen)
			_refresh()
			_cover.color.a = 0.0
		while ResourceLoader.load_threaded_get_status(path) == ResourceLoader.THREAD_LOAD_IN_PROGRESS: await get_tree().process_frame
		_stack.erase(loading_screen)
	var packed := ResourceLoader.load_threaded_get(path) as PackedScene
	if packed == null: return false
	_story = packed.instantiate()
	book = _story if _story.has_method("restore_bookmark") else null
	if book == null:
		for node in _story.find_children("*", "Control", true, false):
			if node.has_method("restore_bookmark"):
				book = node
				break
	if book == null:
		_story.free()
		_story = null
		push_warning("No Book in " + path)
		return false
	book.autoplay = false
	add_child(_story)
	move_child(_story, 0)
	var kept: Dictionary = _system.get(book.book_id, {}).duplicate()
	for variable in book.shared_variables():
		if shared.has(variable): kept[variable] = shared[variable]
	book.restore_system_variables(kept)
	book.interface_hidden_changed.connect(func(_value): _show_screens())
	book.variable_changed.connect(_variable_changed)
	book.checkpoint_reached.connect(_checkpoint_reached)
	book.book_finished.connect(func(_id): _finish.call_deferred())
	book.playback_failed.connect(func(message):
		push_warning(message)
		_fail.call_deferred())
	_entry = entry
	return true

func _leave_story() -> void:
	if in_story(): _remember_system()
	_save_system()
	if is_instance_valid(_story): _story.queue_free()
	_story = null
	book = null
	_entry = null
	_picture = null
	_was_paused = false

func _finish() -> void:
	while _busy: await get_tree().process_frame
	if not in_story() or not book.completed: return
	bookmarks.remove(Bookmarks.AUTO)
	story_ended.emit()
	await go_to(ending_screen)

func _fail() -> void:
	while _busy: await get_tree().process_frame
	if not in_story() or book.playing: return
	await go_to(title_screen)
	say(failed_text)

func _checkpoint_reached() -> void:
	if not in_story() or not book.playing: return
	# The start of a new story does not take the place of the last one yet.
	if _new_story:
		_new_story = false
		return
	if autosave: bookmarks.write(Bookmarks.AUTO, book.capture_bookmark(), _describe())

func _variable_changed(variable: String, _value: Variant) -> void:
	if not book.is_system_variable(variable): return
	_remember_system()
	if _unsaved: return
	_unsaved = true
	get_tree().create_timer(0.5).timeout.connect(_save_system)

func _remember_system() -> void:
	var now: Dictionary = book.capture_system_variables()
	var before := shared.duplicate()
	for variable in Variables.share(shared, now, book.shared_variables()):
		push_warning("%s has another type in this Book. Its shared value stays as it was." % variable)
	if now == _system.get(book.book_id, {}) and shared == before: return
	_system[book.book_id] = now
	_unsaved = true

func _save_system() -> void:
	if not _unsaved: return
	_unsaved = false
	DataFile.write(save_folder.path_join("system.json"), {"version": 1, "books": Bookmark.encode(_system), "shared": Bookmark.encode(shared)})

func _take_picture() -> void:
	_picture = null
	if not in_story() or DisplayServer.get_name() == "headless": return
	var image := get_viewport().get_texture().get_image()
	if image == null or image.is_empty(): return
	image.convert(Image.FORMAT_RGB8)
	image.resize(Bookmarks.PICTURE.x, maxi(1, roundi(Bookmarks.PICTURE.x * image.get_height() / float(image.get_width()))), Image.INTERPOLATE_BILINEAR)
	_picture = image

func _save_picture() -> void:
	if autosave and _picture != null and in_story() and book.playing and bookmarks.has(Bookmarks.AUTO) and not _new_story: bookmarks.set_picture(Bookmarks.AUTO, _picture)

func quit() -> void:
	_save_picture()
	get_tree().quit()

# Asks before the action. Without a question it runs at once.
func ask(question: String, action: Callable) -> void:
	if question.is_empty(): action.call()
	else: _open_dialog(question, action)

func has_dialog() -> bool:
	return _dialog != null

func say(message: String) -> void:
	_open_dialog(message, Callable())

func _open_dialog(message: String, action: Callable) -> void:
	_close_dialog()
	_dialog = CanvasLayer.new()
	_dialog.layer = 240
	var shade := ColorRect.new()
	shade.color = Color(0, 0, 0, 0.6)
	_dialog.add_child(shade)
	shade.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var center := CenterContainer.new()
	center.theme = theme if theme != null else DEFAULT_THEME
	_dialog.add_child(center)
	center.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var panel := PanelContainer.new()
	panel.theme_type_variation = &"GameDialog"
	center.add_child(panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 32)
	panel.add_child(column)
	var label := Label.new()
	label.text = message
	label.theme_type_variation = &"InputLabel"
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(label)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 24)
	column.add_child(row)
	for item in [[yes_text, action], [no_text, Callable()]] if action.is_valid() else [[close_text, Callable()]]:
		var button := Button.new()
		button.text = item[0]
		button.theme_type_variation = &"InputButton"
		button.custom_minimum_size = Vector2(240, 76)
		button.pressed.connect(func():
			_close_dialog()
			if item[1].is_valid(): item[1].call())
		row.add_child(button)
	get_viewport().gui_release_focus()
	add_child(_dialog, false, INTERNAL_MODE_BACK)

func _close_dialog() -> void:
	if _dialog != null: _dialog.queue_free()
	_dialog = null

func _unhandled_input(event: InputEvent) -> void:
	var right: bool = event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_RIGHT and event.pressed
	if right or event.is_action_pressed("ui_cancel"):
		if _busy: return
		if _dialog != null: _close_dialog()
		elif can_go_back(): back()
		elif in_story() and _stack.is_empty() and _screen(menu_screen) != null: open_screen(menu_screen)
		else: return
		get_viewport().set_input_as_handled()
		return
	# Keys and controllers start from the first control of the shown screen.
	var top: Node = _dialog if _dialog != null else _screen(current_screen())
	if top == null or get_viewport().gui_get_focus_owner() != null: return
	for action in ["ui_up", "ui_down", "ui_left", "ui_right", "ui_focus_next"]:
		if not event.is_action_pressed(action): continue
		for control in top.find_children("*", "Control", true, false):
			if control.focus_mode != FOCUS_ALL or not control.is_visible_in_tree() or (control is BaseButton and control.disabled): continue
			control.grab_focus()
			get_viewport().set_input_as_handled()
			return
