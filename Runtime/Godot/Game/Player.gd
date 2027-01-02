@tool
class_name NovelicaPlayer
extends Control
## A whole work around one or more Books: the screens, the settings and the
## bookmarks. Directly below stand its screens, as NovelicaScreen, and its Books,
## as NovelicaBookEntry. Saving the scene also writes them to Screens.json, which
## says the same to every runtime.

const Settings = preload("res://Runtime/Godot/Settings/PlayerSettings.gd")
const DataFile = preload("res://Runtime/Godot/Settings/DataFile.gd")
const Mixer = preload("res://Runtime/Godot/Audio/Mixer.gd")
const Bookmark = preload("res://Core/Book/Bookmark.gd")
const Bookmarks = preload("res://Runtime/Godot/Game/Bookmarks.gd")
const BookEntry = preload("res://Runtime/Godot/Game/BookEntry.gd")
const Styles = preload("res://Runtime/Godot/UI/UiStyles.gd")
const Windows = preload("res://Runtime/Godot/UI/Windows.gd")
const Variables = preload("res://Core/Interaction/Variables.gd")
const Screen = preload("res://Runtime/Godot/Game/Screen.gd")
const ScreenView = preload("res://Runtime/Godot/Game/ScreenView.gd")
const Builder = preload("res://Runtime/Godot/Game/ScreenBuilder.gd")
const ScreenTranslations = preload("res://Runtime/Godot/Text/ScreenTranslations.gd")

const ScreenFile = preload("res://Runtime/Godot/Game/ScreenFile.gd")
const ShownAlone = preload("res://Runtime/Godot/UI/ShownAlone.gd")
const Shown = preload("res://Runtime/Godot/UI/Shown.gd")
const Places = preload("res://Runtime/Godot/UI/UiPlaces.gd")

## Where the screens and settings are written for every runtime. A change in the
## file is taken over when the scene is opened. Empty keeps them only in Godot.
@export_file("*.json") var screens_file := ""
@export_group("Screen Size")
## The size for which the work is drawn. All places are measured in it. The
## button Change Screen Size above keeps what has already been placed.
@export var screen_size := Vector2i(1920, 1080):
	set(value):
		screen_size = value.clamp(Vector2i(100, 100), Vector2i(ScreenView.Fit.LARGEST, ScreenView.Fit.LARGEST))
		update_configuration_warnings()
		# The designs have another size with it.
		if Engine.is_editor_hint() and is_inside_tree(): Styles.store().changed.emit()
## How the work is shown in a window of another shape.
@export_enum("Contain", "Cover", "Stretch", "Responsive") var fit := "Contain":
	set(value):
		fit = value
		notify_property_list_changed()
## With Responsive, on a screen which is taller than the Screen Size. Zoom enlarges
## the pictures and cuts their sides. Show More keeps their size and shows more
## above and below, for which backgrounds have to be tall enough.
@export_enum("Zoom", "Show More") var pictures := "Zoom"
## Texts and buttons over the story.
@export_range(50, 200, 1, "suffix:%") var ui_scale := 100.0
## With Responsive, the limits of the shape.
@export var narrowest := Vector2(4, 3)
@export var widest := Vector2(12, 5)
@export_color_no_alpha var bars := Color.BLACK
@export var bars_image: Texture2D
## Cover fills the window. Tile repeats at native size from its top left.
@export_enum("Cover", "Tile") var bars_image_mode := "Cover"
@export var bars_image_tint := Color.WHITE
@export var min_window := Vector2(640, 360)
@export_group("Playing")
## The screen which opens when the story has ended. Empty is the title.
@export var ending_screen := ""
## What a right click does during the story. Open Menu opens the screen Menu, as
## Esc always does. Hide Interface leaves only the picture until the next click.
## While a screen or a window is open, a right click goes back or closes it.
@export_enum("Open Menu", "Hide Interface", "Nothing") var story_right_click := "Open Menu"
## Time to fade to black and back between the story and the screens.
@export_range(0.0, 5.0, 0.1, "suffix:s") var transition := 0.6
## Keeps the current place by itself, for Continue.
@export var autosave := true
@export var save_folder := "user://novelica"
@export_group("Messages")
## Which of the designs the window for questions and messages has.
@export_range(1, 2) var dialog_design := 1
@export var yes_text := "はい"
@export var no_text := "いいえ"
@export var close_text := "閉じる"
@export var failed_text := "この場面を開けませんでした。"
@export_group("")
# The text of the file with which the nodes agree.
@export_storage var synced := ""
# The variables of the player, for its screens. They outlive every story, and a
# Book which lists the same name with Save In Shared has the same value.
@export_storage var variable_definitions: Array = []:
	set(value): variable_definitions = Variables.normalized(value)

## The Book is in the tree, but does not play yet. Connect a game script here.
signal story_ready(book: Node)
signal story_ended
signal screen_changed(screen: String)

const SCREEN_LAYER := 130
const FIRST := "Startup"
const TITLE := "Title"
# Opened during the story by the cancel key, and by a right click with Open Menu.
const MENU := "Menu"
# Shown while the Book is still being loaded.
const LOADING := "Loading"

# In the order in which they are offered.
var books: Array[BookEntry] = []:
	get:
		if Engine.is_editor_hint(): books.assign(get_children().filter(func(child): return child is BookEntry))
		return books
var bookmarks: Bookmarks
var settings: Settings:
	get: return Settings.shared()
# The running Book, or null on the title screen.
var book: Node
var _entry: BookEntry
var _story: Node
var _stack: Array[String] = []
var _picture: Image
var _busy := false
var _new_story := false
# {book_id: {variable: value}} with Save In System.
var _system := {}
# {variable: value} with Save In Shared, for the conditions of the Books.
var shared := {}
var _unsaved := false
var _saving_soon := false
var last_error := ""
var _music := AudioStreamPlayer.new()
var _music_screen := ""
var _music_fade: Tween
var _cover := ColorRect.new()
var _backdrop: CanvasLayer
var _stage: Control
var _dialog: CanvasLayer
var _focused: Control
# The dialog is a picture. The press which opened it gets its focus back.
var _viewing := false
var _return_focus: Control
# How the game fits into its window, from Screens.json.
var _display: Dictionary = ScreenView.Fit.DISPLAY
# The file and the scene say something else, and the author has to choose one.
var conflict := false:
	set(value):
		conflict = value
		update_configuration_warnings()
		notify_property_list_changed()
# What is wrong with the file or the screens, for the editor.
var problem := "":
	set(value):
		if problem == value: return
		problem = value
		update_configuration_warnings()
# What the author looks at, while the scene is being saved.
var _eyes := {}
var _locale := ""
var _translation: Translation
# What leads nowhere, such as a button to a missing screen.
var warnings := []:
	set(value):
		if warnings == value: return
		warnings = value
		update_configuration_warnings()
# The screen for which the story waits.
var _wanted := ""
# What the Back button of a phone did before this player took it over.
var _quits_on_back := true

# The lists of Books are ready before the player is.
func _enter_tree() -> void:
	if not Engine.is_editor_hint(): _find_books()

func _find_books() -> void: books.assign(get_children().filter(func(child): return child is BookEntry and not child.path().is_empty()))

func _ready() -> void:
	if Engine.is_editor_hint():
		_open_in_editor()
		Shown.watch(self)
		get_tree().node_added.connect(func(node): if node is Control and is_inside_tree() and is_ancestor_of(node): Shown.watch_new.call_deferred(get_instance_id(), node.get_instance_id()))
		return
	_quits_on_back = get_tree().quit_on_go_back
	get_tree().quit_on_go_back = false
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
	problem = _build_screens()
	# The file can be newer than the scene, also for the variables.
	var types := Variables.types(variable_definitions)
	for variable in types:
		if shared.has(variable) and not Variables.fits(types[variable], shared[variable]): shared.erase(variable)
	Variables.start(shared, variable_definitions, false)
	ScreenView.shared().start(get_tree().root, _display)
	ScreenView.shared().changed.connect(_fit_story)
	_find_books()
	if books.is_empty(): push_warning("NovelicaPlayer has no Books.")
	for entry in books:
		if entry._formula != null and not entry._formula.error.is_empty(): push_warning("%s: %s" % [entry.title, entry._formula.error])
	# The only one can be loaded before the player asks for it.
	if books.size() == 1: ResourceLoader.load_threaded_request(books[0].path())
	_stack = [FIRST if _screen(FIRST) != null else TITLE]
	_refresh()
	if not problem.is_empty(): say(problem)
	elif _screen(_stack[0]) == null: new_game()

# Returns what is wrong with Screens.json, or an empty text.
func _build_screens() -> String:
	var builder: Builder = null
	if not screens_file.is_empty():
		var path := ResourceUID.ensure_path(screens_file)
		builder = Builder.new()
		if not builder.read(path):
			push_error(builder.error)
			return builder.error
		# The nodes are what the author sees, unless the file is newer.
		var text := FileAccess.get_file_as_string(path)
		if text.md5_text() != synced:
			var file := ScreenFile.new()
			if not file.apply(self, text): return file.error
			_own(self)
		_display = builder.data.display
	else: _display = ScreenView.Fit.full(ScreenFile._display(self))
	# Behind the screens while there is no story.
	var black := ColorRect.new()
	black.color = Color.BLACK
	black.mouse_filter = MOUSE_FILTER_IGNORE
	_backdrop = CanvasLayer.new()
	_backdrop.layer = SCREEN_LAYER - 1
	_backdrop.add_child(black)
	black.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(_backdrop, false, INTERNAL_MODE_BACK)
	for screen in _screens():
		screen.layer = SCREEN_LAYER
		screen.visible = false
		if screen.role == "Screen": screen.begin()
		# These grow with the texts of the story.
		else: ScreenView.shared().hold_elements(screen)
	return ""

# --- In the editor

func _path() -> String: return ResourceUID.ensure_path(screens_file) if not screens_file.is_empty() else ""
func _file_text() -> String: return FileAccess.get_file_as_string(_path()) if FileAccess.file_exists(_path()) else ""

# Only the scene which is being edited, not a player inside another one.
func _is_edited() -> bool:
	return Engine.is_editor_hint() and is_inside_tree() and get_tree().edited_scene_root != null and (get_tree().edited_scene_root == self or owner == get_tree().edited_scene_root)

func _open_in_editor() -> void:
	if not _is_edited() or screens_file.is_empty(): return
	var text := _file_text()
	if text.md5_text() == synced: return
	var file := ScreenFile.new()
	if synced.is_empty() and _screens().is_empty(): use_file()
	elif ScreenFile.same(text, file.text_of(self, text)): synced = text.md5_text()
	else: conflict = true

# Takes everything from Screens.json.
func use_file() -> void:
	var text := _file_text()
	var file := ScreenFile.new()
	if not file.apply(self, text):
		problem = "%s: %s" % [_path(), file.error]
		return
	problem = ""
	conflict = false
	synced = text.md5_text()
	_own(self)
	for screen in _screens(): Places.choose(screen, screen_size)

func own_all() -> void: _own(self)

# Chooses the size of the work and of the window in which the project shows it.
func use_size(size: Vector2i) -> void:
	screen_size = size
	if not Engine.is_editor_hint(): return
	ProjectSettings.set_setting("display/window/size/viewport_width", size.x)
	ProjectSettings.set_setting("display/window/size/viewport_height", size.y)
	ProjectSettings.save()

# The editor places an element only when one of its numbers changes.
func place_again() -> void:
	for screen in _screens():
		for node in screen.find_children("*", "Control", true, false):
			if node.get_parent() is Container: continue
			node.offset_left += 1.0
			node.offset_left -= 1.0

# Lets the next save of the scene replace what the file says.
func keep_scene() -> void:
	synced = _file_text().md5_text()
	conflict = false

func _own(parent: Node) -> void:
	for child in parent.get_children():
		if child.owner == null: child.owner = owner if owner != null else self
		_own(child)

# Writes Screens.json. Returns what went wrong, or an empty text.
func save_file() -> String:
	if screens_file.is_empty(): return ""
	var before := _file_text()
	if conflict or not before.is_empty() and before.md5_text() != synced:
		conflict = true
		return "%s was changed outside this scene and was not written. Select the NovelicaPlayer and choose which one to keep." % _path()
	ShownAlone.restore(self)
	for screen in _screens(): Places.choose(screen, screen_size)
	var file := ScreenFile.new()
	var text := file.text_of(self, before)
	for screen in _screens(): screen.only_godot = file.only_godot.get(str(screen.name), PackedStringArray())
	problem = file.error
	warnings = file.warnings
	if not file.error.is_empty(): return "Screens.json was not saved. " + file.error
	# A file of an older version is written anew, although it says the same.
	if not before.is_empty() and ScreenFile.same(before, text) and ScreenFile.version_of(before) == ScreenFile.version_of(text): return ""
	DirAccess.make_dir_recursive_absolute(_path().get_base_dir())
	var target := FileAccess.open(_path(), FileAccess.WRITE)
	if target == null: return "Cannot write " + _path()
	target.store_string(text)
	target.close()
	synced = text.md5_text()
	return ""

func _validate_property(property: Dictionary) -> void:
	if property.name in ["pictures", "narrowest", "widest"] and fit != "Responsive" or property.name in ["bars", "bars_image", "bars_image_mode", "bars_image_tint"] and fit not in ["Contain", "Responsive"]: property.usage &= ~PROPERTY_USAGE_EDITOR
	elif property.name == "ending_screen":
		property.hint = PROPERTY_HINT_ENUM_SUGGESTION
		property.hint_string = ",".join(_screens().filter(func(screen): return screen.role == "Screen").map(func(screen): return str(screen.name)))

func _get_configuration_warnings() -> PackedStringArray:
	var result := PackedStringArray()
	if not problem.is_empty(): result.append(problem)
	result.append_array(PackedStringArray(warnings))
	if conflict: result.append("%s was changed outside this scene. Choose above which one to keep." % _path())
	if Vector2i(ProjectSettings.get_setting("display/window/size/viewport_width", 0), ProjectSettings.get_setting("display/window/size/viewport_height", 0)) != screen_size: result.append("The window of this project has another size than this work. Use Change Size to set both.")
	return result

func _exit_tree() -> void:
	if bookmarks == null: return
	get_tree().quit_on_go_back = _quits_on_back
	_forget_translation()
	_save_picture()
	_save_system()
	settings.flush()
	if settings.language_changed.is_connected(_language_chosen): settings.language_changed.disconnect(_language_chosen)

# The last moment at which the picture of the story can still be taken.
func _notification(what: int) -> void:
	if what in [NOTIFICATION_APPLICATION_RESUMED, NOTIFICATION_APPLICATION_FOCUS_IN]:
		if not Engine.is_editor_hint() and is_node_ready() and is_inside_tree():
			ScreenView.shared().refresh_after_resume()
		return
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		if not Engine.is_editor_hint() and is_node_ready() and is_inside_tree(): _go_back()
		return
	if what == NOTIFICATION_EDITOR_PRE_SAVE and _is_edited():
		# Only while editing are the other screens hidden.
		ShownAlone.restore(self)
		var failed := save_file()
		_eyes = Shown.before_save(self)
		if failed.is_empty(): return
		push_error(failed)
		Engine.get_singleton(&"EditorInterface").get_editor_toaster().push_toast(failed, 2)
	if what == NOTIFICATION_EDITOR_POST_SAVE:
		Shown.after_save(_eyes)
		_eyes = {}
	if what == NOTIFICATION_WM_CLOSE_REQUEST and bookmarks != null:
		if _stack.is_empty(): _take_picture()
		_save_picture()

func _language_chosen(language: String) -> void:
	# Screens use the translations beside Screens.json, and those of the project.
	_forget_translation()
	if not screens_file.is_empty():
		var reader := ScreenTranslations.new()
		_translation = reader.translation(ResourceUID.ensure_path(screens_file), language)
		if not reader.error.is_empty(): push_error(reader.error)
		if _translation != null: TranslationServer.add_translation(_translation)
	TranslationServer.set_locale(_locale if language.is_empty() else language)

func _forget_translation() -> void:
	if _translation != null: TranslationServer.remove_translation(_translation)
	_translation = null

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
	if _backdrop != null: _backdrop.visible = not in_story()
	# The one on top, and those which can be seen behind it.
	var seen := []
	for i in range(_stack.size() - 1, -1, -1):
		var screen := _screen(_stack[i])
		seen.append(_stack[i])
		if screen == null or not screen.over: break
	for screen in _screens():
		var depth: int = seen.find(str(screen.name))
		if screen.role == "Screen": screen.layer = SCREEN_LAYER + (seen.size() - 1 - depth if depth >= 0 else 0)
		screen.set_open(depth >= 0, depth > 0) if screen.role == "Screen" else screen.set_open( _stack.is_empty() and in_story() and not book.interface_hidden)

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
	if _screen(title) == null or _screen(title).role != "Screen":
		push_warning("NovelicaPlayer has no screen named " + title)
		return
	if _stack.is_empty() and in_story():
		book.show_interface()
		_take_picture()
		_save_picture()
		_focused = get_viewport().gui_get_focus_owner()
		book.hold_pause(self)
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
	book.release_pause(self)
	if not _wanted.is_empty():
		_wanted = ""
		book.close_screen()
	if is_instance_valid(_focused) and _focused.is_visible_in_tree(): _focused.grab_focus()
	_focused = null

# Leaves the story, if there is one, and everything which was open.
# under is where Back leads from there.
func go_to(title: String, under := "") -> void:
	if _busy: return
	if _screen(title) == null:
		push_warning("NovelicaPlayer has no screen named " + title)
		title = TITLE
	_save_picture()
	await _change(func():
		_leave_story()
		_stack = [title] as Array[String]
		if not under.is_empty() and under != title: _stack.push_front(under)
		_refresh())

# For the Function Open Screen. False lets the story go on without it.
func _open_for_story(title: String) -> bool:
	if _screen(title) == null or _screen(title).role != "Screen" or title in Builder.UiScreens.NOT_FROM_STORY:
		push_warning("The story cannot open the screen " + title)
		return false
	_wanted = title
	_open_wanted.call_deferred(book)
	return true

func _open_wanted(from: Node) -> void:
	# The story may have just begun behind the black cover.
	while _busy or _dialog != null or not _stack.is_empty() or _cover.visible:
		await get_tree().process_frame
		if not is_instance_valid(from) or book != from: return
	# It may also have been left, or moved to another place.
	if _wanted.is_empty(): return
	if book.wanted_screen() == _wanted: open_screen(_wanted)
	else: _wanted = ""

func show_title() -> void: await go_to(TITLE)

# seconds: to black and back, or negative for those of the game.
func _change(action: Callable, seconds := -1.0) -> void:
	if seconds < 0.0: seconds = transition
	_busy = true
	if seconds > 0.0:
		_cover.show()
		await _fade(1.0, seconds)
	await action.call()
	_busy = false
	if seconds > 0.0:
		await _fade(0.0, seconds)
		if not _busy: _cover.hide()

func _fade(alpha: float, seconds: float) -> void:
	var tween := create_tween()
	tween.tween_property(_cover, "color:a", alpha, seconds * 0.5)
	await tween.finished

# Lets the music of the screens end before something else begins.
func _end_music(seconds: float) -> void:
	if seconds <= 0.0 or not _music.playing: return
	_busy = true
	if _music_fade != null: _music_fade.kill()
	_music_fade = create_tween()
	_music_fade.tween_property(_music, "volume_linear", 0.0, seconds)
	await _music_fade.finished
	_music.stop()
	# It begins anew if the screens stay.
	_music_screen = ""
	_busy = false

# Starts a Book from the beginning, by default the first one.
# leaving: {"music_fade", "transition"} in seconds, how the screens go away.
func new_game(entry: BookEntry = null, leaving := {}) -> void:
	await _start([entry] if entry != null else books.slice(0, 1), "", func():
		_new_story = true
		return book.play_new(), leaving)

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
func _start(entries: Array, book_id: String, action: Callable, leaving := {}) -> void:
	if _busy: return
	await _end_music(leaving.get("music_fade", 0.0))
	await _change(func():
		var running: bool = in_story() and (book.book_id == book_id if not book_id.is_empty() else _entry in entries)
		if not running:
			_leave_story()
			for entry in entries:
				if not await _open_book(entry): continue
				if book_id.is_empty() or book.book_id == book_id: break
				_leave_story()
			if not in_story():
				if _stack.is_empty(): _stack = [TITLE] as Array[String]
				_refresh()
				say(failed_text)
				return
			story_ready.emit(book)
		_wanted = ""
		if action.call():
			_stack.clear()
			_refresh()
			return
		push_warning("Cannot start the story: " + book.last_error)
		# A bookmark which does not fit leaves a running story alone.
		if not running or not book.playing:
			_leave_story()
			if _screen(TITLE) != null and (running or _stack.is_empty()): _stack = [TITLE] as Array[String]
		_refresh()
		say(failed_text), leaving.get("transition", -1.0))

func _open_book(entry: BookEntry) -> bool:
	var path := entry.path()
	if path.is_empty() or not ResourceLoader.exists(path): return false
	# Asking again is harmless when it is loading or loaded already.
	ResourceLoader.load_threaded_request(path)
	if ResourceLoader.load_threaded_get_status(path) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
		if _screen(LOADING) != null:
			_stack.append(LOADING)
			_refresh()
			_cover.color.a = 0.0
		while ResourceLoader.load_threaded_get_status(path) == ResourceLoader.THREAD_LOAD_IN_PROGRESS: await get_tree().process_frame
		_stack.erase(LOADING)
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
	# A node of its own, because the entry of the Book often has the same name.
	if _stage == null:
		_stage = Control.new()
		_stage.mouse_filter = MOUSE_FILTER_IGNORE
		add_child(_stage, false, INTERNAL_MODE_FRONT)
		_stage.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_stage.add_child(_story)
	ScreenView.shared().fit_story(Vector2(book.screen_size))
	_fit_story()
	var kept: Dictionary = _system.get(book.book_id, {}).duplicate()
	for variable in book.shared_variables():
		if shared.has(variable): kept[variable] = shared[variable]
	book.restore_system_variables(kept)
	book.screen_opener = _open_for_story
	book.interface_hidden_changed.connect(func(_value): _show_screens())
	book.variable_changed.connect(_variable_changed)
	book.checkpoint_reached.connect(_checkpoint_reached)
	book.book_finished.connect(func(_id): _finish.call_deferred())
	book.playback_failed.connect(func(message):
		push_warning(message)
		_fail.call_deferred())
	_entry = entry
	return true

# A Book which is drawn for another size lies in its own frame.
func _fit_story() -> void:
	if not is_instance_valid(_story) or not _story is Control: return
	var view := ScreenView.shared()
	if view.story_size == Vector2.ZERO: return
	_story.clip_contents = true
	_story.set_anchors_preset(PRESET_TOP_LEFT)
	_story.position = view.story.position
	_story.scale = Vector2(view.story.scale, view.story.scale)
	_story.size = view.story.area

func _leave_story() -> void:
	ScreenView.shared().fit_story(Vector2.ZERO)
	if in_story(): _remember_system()
	_save_system()
	if is_instance_valid(_story): _story.queue_free()
	_story = null
	book = null
	_entry = null
	_picture = null
	_wanted = ""

func _finish() -> void:
	while _busy: await get_tree().process_frame
	if not in_story() or not book.completed: return
	bookmarks.remove(Bookmarks.AUTO)
	story_ended.emit()
	await go_to(ending_screen if not ending_screen.is_empty() else TITLE, TITLE if not ending_screen.is_empty() else "")

func _fail() -> void:
	while _busy: await get_tree().process_frame
	if not in_story() or book.playing: return
	await go_to(TITLE)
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
	_save_soon()

func _save_soon() -> void:
	_unsaved = true
	if _saving_soon: return
	_saving_soon = true
	get_tree().create_timer(0.5).timeout.connect(func():
		_saving_soon = false
		_save_system())

# A variable of the player, from a screen or a script. The running story sees it
# as well when its Book shares the name.
func set_variable(variable: String, value: Variant) -> bool:
	last_error = Variables.problem(Variables.types(variable_definitions), variable, value)
	if last_error.is_empty() and in_story() and book.shared_variables().has(variable) and not book.set_variable(variable, value): last_error = book.last_error
	if not last_error.is_empty(): return false
	shared[variable] = value
	_save_soon()
	return true

func get_variable(variable: String, fallback: Variant = null) -> Variant: return shared.get(variable, fallback)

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

# The Back button of Android does what Esc does. Only where nothing is left to go
# back to, such as the title, does it end the game.
func _go_back() -> void:
	if _busy: return
	if in_story() and book.interface_hidden:
		book.show_interface()
		return
	var event := InputEventAction.new()
	event.action = "ui_cancel"
	event.pressed = true
	# The screen can change on the way, and the window stays.
	var window := get_viewport()
	window.push_input(event)
	if not window.is_input_handled() and not in_story(): quit()

func quit() -> void:
	_save_picture()
	get_tree().quit()

# Asks before the action. Without a question it runs at once.
func ask(question: String, action: Callable, yes := "", no := "") -> void:
	if question.is_empty(): action.call()
	else: _open_dialog(question, [[yes if not yes.is_empty() else yes_text, action], [no if not no.is_empty() else no_text, Callable()]])

func has_dialog() -> bool:
	return _dialog != null

func say(message: String, close := "") -> void:
	_open_dialog(message, [[close if not close.is_empty() else close_text, Callable()]])

# Shows a picture over the whole screen until the next press.
func show_image(picture: Texture2D) -> void:
	if _busy or _dialog != null or picture == null: return
	_dialog = Windows.picture(picture, _close_dialog)
	_viewing = true
	_return_focus = get_viewport().gui_get_focus_owner()
	get_viewport().gui_release_focus()
	add_child(_dialog, false, INTERNAL_MODE_BACK)

func _open_dialog(message: String, buttons: Array) -> void:
	_close_dialog()
	_dialog = Windows.question(Styles.of(self), dialog_design, self, message, buttons, _close_dialog)
	get_viewport().gui_release_focus()
	add_child(_dialog, false, INTERNAL_MODE_BACK)

func _close_dialog() -> void:
	if _dialog != null: _dialog.queue_free()
	_dialog = null
	if _viewing and is_instance_valid(_return_focus) and _return_focus.is_visible_in_tree(): _return_focus.grab_focus()
	_viewing = false
	_return_focus = null

# The parts of a screen take every click, so that none reaches the story. The
# right one is looked at before them.
func _input(event: InputEvent) -> void:
	if Engine.is_editor_hint(): return
	if not (event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_RIGHT and event.pressed) or _busy: return
	var lists := _screen(current_screen()).find_children("*", "Control", true, false).filter(func(node): return node.get("deleting") == true) if _screen(current_screen()) != null else []
	if _dialog != null: _close_dialog()
	elif not lists.is_empty(): lists[0].deleting = false
	elif can_go_back(): back()
	else: return
	get_viewport().set_input_as_handled()

func _unhandled_input(event: InputEvent) -> void:
	if Engine.is_editor_hint(): return
	var right: bool = event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_RIGHT and event.pressed
	if right or event.is_action_pressed("ui_cancel"):
		if _busy: return
		if _dialog != null: _close_dialog()
		elif can_go_back(): back()
		elif not in_story() or not _stack.is_empty(): return
		elif right and story_right_click == "Hide Interface":
			if not book.hide_interface(): return
		elif right and story_right_click == "Nothing": return
		elif _screen(MENU) != null: open_screen(MENU)
		else: return
		get_viewport().set_input_as_handled()
		return
	if _viewing:
		if event.is_action_pressed("ui_accept"):
			_close_dialog()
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
