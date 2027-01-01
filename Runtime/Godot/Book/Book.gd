@tool
class_name NovelicaBook
extends Control

const ScreenView = preload("res://Runtime/Godot/Game/ScreenView.gd")
const CorePlayback = preload("res://Core/Book/BookPlayback.gd")
const CoreModel = preload("res://Core/Book/BookModel.gd")
const CoreData = preload("res://Runtime/Godot/Book/BookCoreData.gd")
const Links = preload("res://Runtime/Godot/UI/Links.gd")
const Places = preload("res://Runtime/Godot/UI/UiPlaces.gd")
const Styles = preload("res://Runtime/Godot/UI/UiStyles.gd")
const UILayerScene = preload("res://Runtime/Godot/UI/UILayer.tscn")
const Functional = preload("res://Runtime/Godot/Book/Functional.gd")
const Section = preload("res://Runtime/Godot/Book/Section.gd")
const CharacterDatabase = preload("res://Runtime/Godot/Character/CharacterDatabase.gd")
const UniqueIds = preload("res://Runtime/Godot/Book/UniqueIds.gd")
const TextPaths = preload("res://Runtime/Godot/Text/Paths.gd")
const AudioSession = preload("res://Runtime/Godot/Audio/AudioSession.gd")
const VoiceCache = preload("res://Runtime/Godot/Audio/VoiceCache.gd")
const Prefetch = preload("res://Runtime/Godot/Character/Prefetch.gd")
const UiText = preload("res://Runtime/Godot/UI/UiText.gd")
const Localization = preload("res://Core/Text/Localization.gd")
const Speed = preload("res://Core/Book/PlaybackSpeed.gd")
const Settings = preload("res://Runtime/Godot/Settings/PlayerSettings.gd")
var audio_session: AudioSession
signal data_block_started(segment: Node)
signal data_input_submitted(input_path: String, variable: String, value: Variant)
signal data_seek(segment_id: String)
signal game_message(message: String, payload: Dictionary)
const Variables = preload("res://Core/Interaction/Variables.gd")
const Bookmark = preload("res://Core/Book/Bookmark.gd")
const GodotAssets = preload("res://Runtime/Godot/Text/GodotAssets.gd")
const Translations = preload("res://Runtime/Godot/Text/Translations.gd")
const SeekModel = preload("res://Core/UI/SeekPreview.gd")
const Inline = preload("res://Core/Text/InlineText.gd")
const Steps = preload("res://Core/Interaction/Functions.gd")
const ReadingLog = preload("res://Core/Text/ReadingLog.gd")
var _store := Variables.new()
# The shared values. set_variable() also checks the type.
var variables: Dictionary:
	get: return _store.values
	set(value): _store.values = value
var answers := {}
# What has been read, for the element Log. Empty in works without one.
var reading_log := ReadingLog.new()
var _video_suspended := false
var _voices := VoiceCache.new()
var _prefetch := Prefetch.new()
var paused := false
# BGM and Ambient play on during a pause. Set this to stop them as well, for
# example under a screen which has its own music.
var music_paused := false:
	set(value):
		if music_paused == value: return
		music_paused = value
		_apply_halt()
# True while only the picture is shown. See hide_interface().
var interface_hidden := false
var _hidden := []
var _manual_pause := false
var _pause_owners := {}
# The last place where a bookmark can continue, with its values.
var _checkpoint := {}

# Sent once for every change, also those made by the script. Null means removed.
signal variable_changed(variable: String, value: Variant)
signal paused_changed(value: bool)
signal interface_hidden_changed(value: bool)
signal configuration_changed
signal window_defaults_changed
signal playback_changed
signal section_started(index: int, section_id: String)
# A Segment, or a Block of a Segment read by clicks, has just begun.
signal checkpoint_reached
signal book_finished(book_id: String)
signal playback_failed(message: String)

# Called with the name when the Function Open Screen is reached. True keeps the
# story waiting until close_screen(). Without it the story goes on at once.
var screen_opener: Callable

@export_storage var book_id: String = Crypto.new().generate_random_bytes(8).hex_encode()
@export var first_section_id: String = ""
@export var title: String = ""
@export_multiline var memo: String = ""
@export var autoplay := false
@export var play_trigger := false
@export var reset_trigger := false
# {"name", "type": Number / Text / Bool, "initial", "save_in": Bookmark / System / Shared}. Saved in Variables.yaml.
@export_storage var variable_definitions: Array = []:
	set(value):
		variable_definitions = Variables.normalized(value)
		_store.definitions = variable_definitions
		if is_node_ready(): _definitions_changed()
# The file as last read or written, for its comments.
@export_storage var variable_source := ""
# {language: {key: {"text", "source", ...}}}. Saved in Translations/<language>.json.
@export_storage var translations: Dictionary = {}:
	set(value):
		translations = value
		if is_node_ready(): _update_language()
# Names for [name], [font=name] and [img=name] in texts. Assign a new
# Dictionary to change the look of a running game.
@export_storage var text_colors: Dictionary = {}:
	set(value):
		text_colors = value
		_text_names_changed()
@export_storage var text_fonts: Dictionary = {}:
	set(value):
		text_fonts = value
		_text_names_changed()
@export_storage var text_images: Dictionary = {}:
	set(value):
		text_images = value
		_text_names_changed()
# The choices of the player are shared by all Books.
var settings: Settings:
	get: return Settings.shared()
var _ui_text := UiText.new()
var _localized_assets := {}
# The next start leaves restored values, or values entered for a test, alone.
var keep_variables_once := false
## How background pictures fill a screen of another shape. Cover keeps their shape
## and cuts what does not fit, Contain shows them whole, Stretch distorts them.
@export_enum("Cover", "Contain", "Stretch") var bg_fit := "Cover":
	set(value):
		bg_fit = value
		if not is_node_ready(): return
		var block := _shown_block()
		if block != null and not block.playing: block.rebuild_preview(false)
## The size for which this Book is drawn. A game of another size fits it into its
## own. Choose it before placing anything.
@export var screen_size := Vector2i(1920, 1080):
	set(value):
		screen_size = value.clamp(Vector2i(100, 100), Vector2i(ScreenView.Fit.LARGEST, ScreenView.Fit.LARGEST))
		if Engine.is_editor_hint() and is_inside_tree(): Styles.store().changed.emit()
@export_group("Text Sync")
@export_storage var text_data_directory := ""
@export_storage var text_subdirectory := ""
@export var sync_text_on_save := true
@export_storage var text_window_defaults: Dictionary = {}:
	set(value):
		text_window_defaults = value
		window_defaults_changed.emit()
@export var character_database: CharacterDatabase
@export_group("")
var text_sync_error := ""
var _ui_layer: CanvasLayer
var _initial_bg: Texture2D
var playing := false
var completed := false
var current_index := -1
var elapsed := 0.0
var last_error := ""
var _sections: Array[Section] = []
var _driving := false
var _queued := false
var _core_playback := CorePlayback.new()
var _bg: Texture2D

func _notification(what: int) -> void:
	if what == NOTIFICATION_EDITOR_PRE_SAVE and has_node("UI/Root"):
		# Playback may be using a disposable editor UI.
		var authored := get_node("UI")
		# Elements which were placed by hand get the nearest side or corner.
		Places.choose(authored.get_node("Root"), screen_size, authored._text_window())
	if what == NOTIFICATION_EDITOR_PRE_SAVE: UniqueIds.separate(self)
	if what == NOTIFICATION_EDITOR_PRE_SAVE and Engine.is_editor_hint() and sync_text_on_save:
		var sync = load("res://Runtime/Godot/Text/BookText.gd").new()
		var folder := TextPaths.directory_for(self)
		if folder.is_empty():
			text_sync_error = "Configure NOVELICA Script Root in Project Settings."
			return
		sync.save_book(self, folder)
		text_sync_error = sync.error
		if not text_sync_error.is_empty(): push_error(text_sync_error)

func _ready() -> void:
	_ensure_ui()
	if not Engine.is_editor_hint(): ScreenView.shared().start_alone(self)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	if not child_order_changed.is_connected(_queue_sync):
		child_order_changed.connect(_queue_sync)
	_sync()
	if not Engine.is_editor_hint(): _ui_text.remember(_ui_layer.get_node("Root"))
	if not settings.language_changed.is_connected(_language_chosen):
		settings.language_changed.connect(_language_chosen)
		settings.speed_changed.connect(_speed_chosen)
	if not settings.language.is_empty(): _update_language()
	if autoplay and not Engine.is_editor_hint(): call_deferred("play")

func get_sections() -> Array[Section]:
	var result: Array[Section] = []
	for child in get_children():
		if child is Section and not child is Functional: result.append(child)
	return result

# Where the Functional Segments lie, or null.
func get_functional() -> Section:
	for child in get_children():
		if child is Functional: return child
	return null

# Everything which holds Segments, also those which the story does not pass.
func get_all_sections() -> Array:
	var result: Array = get_sections()
	if get_functional() != null: result.append(get_functional())
	return result

func functional_segment(id: String) -> Node:
	var place := get_functional()
	if place != null:
		for segment in place.get_segments():
			if segment.segment_id == id: return segment
	return null

func _functional_edited() -> void:
	for section in _sections:
		for segment in section.get_segments(): segment.forget_calls()
	_edited()

func get_current_section() -> Section:
	if current_index >= 0 and current_index < _sections.size() and is_instance_valid(_sections[current_index]):
		return _sections[current_index]
	return null

func _queue_sync() -> void:
	if audio_session != null and audio_session.changing_players: return
	if not _queued:
		_queued = true
		call_deferred("_flush_sync")

func _flush_sync() -> void:
	if _queued and is_inside_tree(): _sync()

func _sync() -> void:
	_queued = false
	stop()
	for section in _sections:
		if is_instance_valid(section):
			if section.configuration_changed.is_connected(_edited): section.configuration_changed.disconnect(_edited)
			section.book_managed = section.get_parent() == self
			if not section.book_managed:
				section.process_mode = Node.PROCESS_MODE_INHERIT
				section.set_process(true)
	var functional := get_functional()
	if functional != null:
		functional.book_managed = true
		functional.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		# In the editor it stays in view while it is edited.
		if not Engine.is_editor_hint() or not functional.editing: functional.hide()
		if not functional.configuration_changed.is_connected(_functional_edited): functional.configuration_changed.connect(_functional_edited)
	_sections = get_sections()
	for section in _sections:
		section.book_managed = true
		section.configuration_changed.connect(_edited)
		section.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	reset_preview()
	configuration_changed.emit()

func _edited() -> void:
	if _driving: return
	# A deferred edit in another branch must not stop a standalone preview.
	if playing or completed: stop()
	configuration_changed.emit()

func claim_section(section: Control) -> void:
	if _driving: return
	stop()
	_core_playback.select_preview(_sections.find(section), _sections.size(), false)
	_sync_playback_state()
	if is_instance_valid(_ui_layer): _ui_layer.mark_section()
	for child in get_all_sections(): child.visible = child == section
	if get_functional() != null: get_functional().editing = section == get_functional()
	section.process_mode = Node.PROCESS_MODE_INHERIT
	section.set_process(true)

func _capture_core(include_seek := false) -> Dictionary:
	return CoreData.capture(book_id, first_section_id, get_sections(), include_seek)

func validate() -> String:
	var problem := Variables.validate(variable_definitions)
	if problem.is_empty(): problem = CoreModel.validate(_capture_core())
	if problem.is_empty() and get_functional() != null: problem = get_functional().validate()
	return problem

func text_names() -> Dictionary:
	return {"colors": text_colors, "fonts": text_fonts, "images": text_images}

func _text_names_changed() -> void:
	if not is_node_ready(): return
	var block := _shown_block()
	if block != null: block.update_text_names()
	if Engine.is_editor_hint(): configuration_changed.emit()

func get_languages() -> Array:
	return translations.keys()

func translation_entries() -> Dictionary:
	return translations.get(settings.language, {})

func _language_chosen(_language: String) -> void:
	_update_language()

func _speed_chosen(_level: int) -> void:
	prepare_voices()

func localized_asset(asset: Resource) -> Resource:
	var path := Translations.asset_path(translation_entries(), asset.resource_path)
	if path.is_empty(): return asset
	if not _localized_assets.has(path):
		var found: Resource = load(path) if ResourceLoader.exists(path) else null
		if found == null: push_warning("Missing translated asset: " + path)
		_localized_assets[path] = found
	var result: Resource = _localized_assets[path]
	return result if (asset is Texture2D and result is Texture2D) or (asset is VideoStream and result is VideoStream) else asset

# A chapter or a label of the seek bar.
func localized_seek_text(source: String) -> String:
	return Localization.text(translation_entries(), "seek:" + source, source)

# What Show Toast and the questions of buttons say.
func localized_message(source: String) -> String:
	return Localization.text(translation_entries(), "message:" + source, source) if not source.is_empty() else source

func _shown_block() -> Node:
	var section := get_current_section()
	var segment := section.get_shown_segment() if section != null else null
	return segment.get_current_block() if segment != null else null

# The Main Texts on the screen.
func shown_texts() -> Array:
	var block := _shown_block()
	return block.main_texts() if block != null else []

func _update_language() -> void:
	_localized_assets.clear()
	var block := _shown_block()
	if block != null:
		block.update_language()
		if block.playing and block.get_parent().has_method("update_reading"): block.get_parent().update_reading()
	# The editor shows and saves the authored elements themselves.
	if not Engine.is_editor_hint() and is_instance_valid(_ui_layer): _ui_text.apply(_ui_layer.get_node("Root"), translation_entries())
	fill_ui()

# The elements show the values of the story as it stands.
func fill_ui() -> void:
	if Engine.is_editor_hint(): return
	var section := get_current_section()
	var segment := section.get_current_segment() if section != null else null
	_ui_text.fill(segment.variables if segment != null and segment.playing else variables)

func _definitions_changed() -> void:
	_edited()
	var block := _shown_block()
	if block != null and not block.playing: block.rebuild_preview(false)

# False when the value does not fit the listed type. The old value stays.
func set_variable(variable: String, value: Variant) -> bool:
	if not _store.set_value(variable, value):
		last_error = _store.error
		return false
	_notify_variables()
	return true

func get_variable(variable: String, fallback: Variant = null) -> Variant:
	return variables.get(variable, fallback)

# The same expressions as in Conditions. Null when it cannot be evaluated.
func evaluate(expression: String) -> Variant:
	var result: Variant = _store.evaluate(expression)
	if result == null: last_error = _store.error
	return result

func reset_variables() -> void:
	keep_variables_once = false
	_store.reset()
	_notify_variables()

# Plain data for a save file.
func capture_variables() -> Dictionary:
	return _store.capture()

func restore_variables(state: Dictionary) -> bool:
	if not _store.restore(state):
		last_error = _store.error
		return false
	keep_variables_once = not playing
	_notify_variables()
	return true

# {name: value} of the variables with Save In System or Shared.
func capture_system_variables() -> Dictionary:
	return _store.capture_part(true)

func restore_system_variables(state: Dictionary) -> void:
	_store.restore_part(true, state)
	_notify_variables()

func is_system_variable(variable: String) -> bool:
	return Variables.system(variable_definitions).has(variable)

# {name: true} of those which all Books of a game have in common.
func shared_variables() -> Dictionary:
	return Variables.shared(variable_definitions)

# Shows one property of all objects of a kind differently, for example
# set_override("main_text", "quake_enabled", false). Shared by all Books.
func set_override(kind: String, property: String, value: Variant) -> bool:
	if settings.set_override(kind, property, value): return true
	last_error = settings.last_error
	return false

func clear_override(kind: String, property: String) -> void:
	settings.clear_override(kind, property)

func _notify_variables() -> void:
	var changes := _store.take_changes()
	for variable in changes: variable_changed.emit(variable, changes[variable])

func _sync_playback_state() -> void:
	playing = _core_playback.playing
	completed = _core_playback.completed
	current_index = _core_playback.current_index
	elapsed = _core_playback.elapsed

func play(previous_bg: Texture2D = null) -> bool:
	if Engine.is_editor_hint(): UniqueIds.separate(self)
	_initial_bg = previous_bg
	if not is_inside_tree(): return false
	if _queued or _sections != get_sections(): _sync()
	stop()
	reading_log.clear()
	reading_log.limit = _ui_layer.log_size() if is_instance_valid(_ui_layer) else 0
	answers = {}
	var problem := Variables.validate(variable_definitions)
	if not problem.is_empty():
		_fail_core(problem)
		return false
	_store.begin(not keep_variables_once)
	keep_variables_once = false
	_notify_variables()
	for section in _sections: section.reset_routes()
	var success := _core_playback.start(_capture_core())
	last_error = _core_playback.last_error
	_sync_playback_state()
	if not success:
		playback_failed.emit(last_error)
		playback_changed.emit()
		return false
	if is_instance_valid(_ui_layer): _ui_layer.reset_state()
	_bg = _initial_bg
	for section in _sections: section.hide()
	_drain_core()
	return true

# Other Sections evaluate their Groups again when they are next entered.
func reroute(source: Section) -> void:
	if not playing: return
	for section in _sections:
		if section != source: section.reset_routes()

func _section_audio(section: Section) -> AudioSession:
	if audio_session == null and section.has_audio():
		audio_session = AudioSession.new(self)
		audio_session.voices = _voices
	return audio_session

func playback_rate() -> float:
	return Speed.rate(settings.speed_level)

# Voices take a moment to prepare, so have the coming ones ready for this speed.
# The current Block keeps its own speed until it ends, so keep its voices too.
func prepare_voices() -> void:
	var wanted := []
	var section := get_current_section()
	var current := section.get_current_segment() if section != null else null
	if current != null: _add_voices(wanted, current.shown_segment(), current.shown_segment().current_rate())
	if settings.speed_level != 0:
		if section == null and not _sections.is_empty(): section = _sections[0]
		var segments := section.nearby_segments() if section != null else []
		for next in get_sections():
			if section != null and next.section_id == section.next_section_id: segments.append_array(next.nearby_segments().slice(0, 1))
		for segment in segments:
			_add_voices(wanted, segment, playback_rate())
			for other in segment.called_segments(): _add_voices(wanted, other, playback_rate())
	_voices.prepare(wanted, AudioSession.source)

func _add_voices(wanted: Array, segment: Node, rate: float) -> void:
	if rate == 1.0: return
	for op in segment.audio_controls:
		if op is Dictionary and op.get("track") == "Voice" and op.get("action") == "Play" and op.get("asset") is String:
			wanted.append([op.asset, rate])

func can_pause() -> bool:
	return playing and not paused

# Stops the story, voices, effects, videos and the animations of General scenes.
# Inputs are not accepted until it continues from the same place.
func pause() -> void:
	if not playing: return
	_manual_pause = true
	_refresh_pause()

func resume() -> void:
	_manual_pause = false
	if interface_hidden: show_interface()
	else: _refresh_pause()

# A closing panel, screen or dialog releases only its own reason to wait.
func hold_pause(owner: Object) -> void:
	if not playing: return
	_pause_owners[owner.get_instance_id()] = true
	_refresh_pause()

func release_pause(owner: Object) -> void:
	if _pause_owners.erase(owner.get_instance_id()): _refresh_pause()

func _refresh_pause() -> void:
	if playing: _set_paused(_manual_pause or interface_hidden or not _pause_owners.is_empty())

# Leaves only the picture: hides the Main Texts and the UILayer. The story waits
# until the next click or key, which brings them back and does nothing else.
func hide_interface() -> bool:
	if not playing or interface_hidden: return false
	if Engine.is_editor_hint() and (not is_instance_valid(_ui_layer) or not _ui_layer.in_controller()): return false
	interface_hidden = true
	_refresh_pause()
	_hidden = [_ui_layer] if is_instance_valid(_ui_layer) else []
	_hidden.append_array(shown_texts())
	_hidden = _hidden.filter(func(item): return item.visible)
	for item in _hidden: item.hide()
	interface_hidden_changed.emit(true)
	return true

func show_interface() -> void:
	if not interface_hidden: return
	interface_hidden = false
	for item in _hidden:
		if is_instance_valid(item): item.show()
	_hidden = []
	_refresh_pause()
	interface_hidden_changed.emit(false)

func _input(event: InputEvent) -> void:
	if Engine.is_editor_hint() or not interface_hidden or not _brings_back(event): return
	get_viewport().set_input_as_handled()
	show_interface()

# Keys for the system, such as the ones which take a picture of the screen, do not count.
static func _brings_back(event: InputEvent) -> bool:
	if not event.is_pressed() or event.is_echo(): return false
	if event is InputEventMouseButton: return event.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT, MOUSE_BUTTON_MIDDLE]
	if event is InputEventScreenTouch: return not Input.emulate_mouse_from_touch
	if event is InputEventKey: return event.keycode not in [KEY_SHIFT, KEY_CTRL, KEY_ALT, KEY_META, KEY_CAPSLOCK, KEY_PRINT] and not (event.ctrl_pressed or event.alt_pressed or event.meta_pressed)
	return event is InputEventJoypadButton

func _set_paused(value: bool) -> void:
	if value == paused: return
	paused = value
	if is_instance_valid(_ui_layer): _ui_layer.notice_pause(value)
	_apply_halt()
	paused_changed.emit(value)

func _apply_halt() -> void:
	var seeking: bool = is_instance_valid(_ui_layer) and _ui_layer.is_seeking()
	var halted := seeking or paused
	if audio_session != null: audio_session.pause(halted, music_paused)
	_video_suspended = halted
	var section := get_current_section()
	var segment := section.get_current_segment() if section != null else null
	if playing:
		if section != null: section.process_mode = Node.PROCESS_MODE_DISABLED if paused else Node.PROCESS_MODE_INHERIT
		if segment != null: segment.shown_segment().halt_input(paused)
	var block: Node = segment.shown_segment().get_current_block() if segment != null else null
	if block != null and block.playing: block.pause_videos(halted)

# Index of a neighbouring Segment on the path within this Section, or -1.
func _neighbor(offset: int) -> int:
	var section := get_current_section()
	if section == null or section.current_index < 0: return -1
	var index := section.current_index + offset
	return section.routes.positions[index] if section.routes.can_seek(index) else -1

func can_move(offset: int) -> bool:
	return _neighbor(offset) >= 0

# Moving always continues playback, also from a pause.
func previous_segment() -> bool:
	return _move(-1)

func restart_segment() -> bool:
	return _move(0)

func next_segment() -> bool:
	return _move(1)

func _move(offset: int) -> bool:
	if not can_move(offset) or not seek_segment(_neighbor(offset)): return false
	if is_instance_valid(_ui_layer): _ui_layer.show_moved()
	return true

# Goes on at any Segment, like the Function Set Next Segment. For buttons.
func go_to_segment(id: String) -> bool:
	var section := get_current_section()
	if not playing or section == null: return false
	var location := resolve_jump(id, false)
	if location.is_empty(): return false
	section.pending_jump = location
	resume()
	_drain_core()
	return playing

func _playing_segment() -> Node:
	var section := get_current_section()
	return section.get_shown_segment() if playing and section != null else null

# The screen for which the story waits now, or an empty text.
func wanted_screen() -> String:
	var segment := _playing_segment()
	return segment.waiting.get("screen", "") if segment != null and segment.waiting.get("action") == "Open Screen" else ""

# The screen has been closed, and the story goes on.
func close_screen() -> void:
	if not wanted_screen().is_empty(): _playing_segment().close_screen()

# Whether the video shown now may be left before its end.
func can_skip_video() -> bool:
	var segment := _playing_segment()
	return segment != null and segment.can_skip_video()

# Ends the current Block together with its videos and goes on with the next one.
func skip_video() -> bool:
	return can_skip_video() and _playing_segment().skip_video()

# Remembers the values before anything of this Segment has run. Bookmarks of older
# versions may begin at a later Block.
func checkpoint(segment: Node, block: int) -> void:
	if Engine.is_editor_hint(): return
	_checkpoint = {"segment": segment, "block": block, "variables": _store.capture_part(false), "answers": answers.duplicate(true)}
	checkpoint_reached.emit.call_deferred()

# Plain data to continue from here later, at the head of this Segment. Empty when
# no story is running.
func capture_bookmark() -> Dictionary:
	var section := get_current_section()
	if not playing or section == null or _checkpoint.is_empty(): return {}
	var segment: Node = _checkpoint.segment
	if not is_instance_valid(segment) or section.path_segments().find(segment) < 0: return {}
	var blocks: Array = segment.get_blocks()
	var path := []
	for item in section.path_segments():
		path.append(item.segment_id)
		if item == segment: break
	var state := {
		"book_id": book_id, "section_id": section.section_id, "segment_id": segment.segment_id,
		"block_id": blocks[_checkpoint.block].block_id if _checkpoint.block > 0 else "", "block_index": _checkpoint.block,
		"path": path, "variables": _checkpoint.variables, "answers": Bookmark.merge_done(_checkpoint.answers, answers),
		"entry": section.capture_entry(), "ui": _ui_layer.section_changes()}
	if not reading_log.entries.is_empty(): state.log = reading_log.capture()
	return Bookmark.pack(state)

# Continues from a bookmark. When it cannot, the running story stays as it is.
func restore_bookmark(bookmark: Dictionary) -> bool:
	if Engine.is_editor_hint() or not is_inside_tree(): return false
	last_error = Bookmark.problem(bookmark, book_id)
	if last_error.is_empty(): last_error = validate()
	if not last_error.is_empty(): return false
	if _queued or _sections != get_sections(): _sync()
	var data := Bookmark.unpack(bookmark)
	for key in data.entry.audio: data.entry.audio[key].asset = GodotAssets.current_path(data.entry.audio[key].asset)
	var place := Bookmark.locate(data, _capture_core())
	if place.is_empty():
		last_error = "The scene of this bookmark no longer exists."
		return false
	_stop_except_music()
	reading_log.limit = _ui_layer.log_size()
	reading_log.restore(data.get("log"))
	keep_variables_once = false
	_store.restore_part(false, data.variables)
	answers = data.answers
	for section in _sections:
		section.reset_routes()
		section.hide()
	var section := _sections[place.section]
	var ids := section.get_segments().map(func(item): return item.segment_id)
	for id in data.path:
		if ids.has(id): section.routes.reveal(ids.find(id))
	var index: int = section.routes.reveal(place.segment)
	section.restore_entry(data.entry, _find_block(data.entry.block))
	_ui_layer.reset_state()
	_ui_layer.restore_state(data.ui)
	_ui_layer.mark_section()
	var success := _prepare_seek(place.section, index, place.block)
	_notify_variables()
	if success: _drain_core()
	return playing

func _find_block(id: String) -> Node:
	if id.is_empty(): return null
	for section in _sections:
		for segment in section.get_segments():
			for block in segment.get_blocks():
				if block.block_id == id: return block
	return null

# What a list of bookmarks shows: {"chapter", "speaker", "text"}, in the
# language of the player.
func describe_scene() -> Dictionary:
	var result := {"chapter": "", "speaker": "", "text": ""}
	var section := get_current_section()
	var block := _shown_block()
	if section == null: return result
	var segments: Array = section.path_segments().map(func(segment): return {"chapter": segment.chapter, "label": segment.seek_label, "mode": segment.seek_preview})
	if section.current_index >= 0 and section.current_index < segments.size():
		result.chapter = localized_seek_text(SeekModel.describe(segments, range(segments.size()), section.current_index).chapter)
	if block != null: result.merge(_first_text(block), true)
	return result

func _first_text(block: Node) -> Dictionary:
	var found := _texts(block)
	return found[0] if not found.is_empty() else {}

func _texts(block: Node) -> Array:
	var result := []
	for entry in block.objects:
		if entry == null or entry.kind != "main_text" or entry.text.strip_edges().is_empty(): continue
		result.append(_plain_text(block, entry))
	return result

# With the arguments, when it is a called one.
func _values(block: Node) -> Dictionary:
	var segment := block.get_parent()
	return segment.with_locals(variables) if segment != null and segment.has_method("with_locals") else variables

func _plain_text(block: Node, entry: Resource) -> Dictionary:
	var values := _values(block)
	return {"speaker": Inline.plain(block._localized_speaker(entry), values, text_names()),
		"text": Inline.plain(block._localized_text(entry), values, text_names()).replace("\n", " ").strip_edges()}

# The story has entered a Segment: all of its texts are told, however the reader
# goes on. from: its first Block, unless an older bookmark led into the middle.
func record_texts(segment: Node, from: int) -> void:
	if reading_log.limit <= 0 or Engine.is_editor_hint() or not (playing or _driving): return
	var blocks: Array = segment.get_blocks().slice(from)
	reading_log.begin(blocks.map(func(block): return block.block_id))
	for block in blocks: reading_log.show(segment.segment_id, block.block_id, _told_texts(block))

func _told_texts(block: Node) -> Array:
	var texts := []
	var known := _values(block)
	for entry in block.objects:
		if entry == null or entry.kind != "main_text": continue
		var values := {}
		for source in [entry.text, entry.speaker, block._localized_text(entry), block._localized_speaker(entry)]:
			for name in Inline.names(source):
				if known.has(name): values[name] = known[name]
		var continued: Array = block._continued(entry)
		texts.append({"window": entry.display_name, "speaker": block._speaker(entry), "text": Inline.plain(entry.text, known, text_names()),
			"after": continued.back().block.block_id if not continued.is_empty() else "", "logged": entry.show_in_log, "values": values})
	return texts

# The log in the language of the player, the latest last: [{"speaker", "text"}],
# each as [[what joins it to the one before, text, values]]. Texts which the
# work does not have any more are left out.
func read_texts() -> Array:
	var blocks := {}
	for section in _sections:
		for segment in section.get_segments():
			for part in [segment] + segment.called_segments():
				for block in part.get_blocks(): blocks[block.block_id] = block
	var result := []
	for item in reading_log.entries:
		var found := {"speaker": [], "text": []}
		for part in item.parts:
			var block: Node = blocks.get(part.block)
			if block == null: continue
			# Arguments are read again, in the language of now.
			var values: Dictionary = part.values.merged(block.get_parent().locals(), true)
			for entry in block.objects:
				if entry == null or entry.kind != "main_text" or entry.display_name != item.window: continue
				var speaker: String = block._localized_speaker(entry)
				if found.speaker.is_empty() and not speaker.strip_edges().is_empty(): found.speaker = [["", speaker, values]]
				found.text.append([block._joint(entry), block._localized_text(entry), values])
				break
		if not found.text.is_empty(): result.append(found)
	return result

# The Segments before the running one, on the path which has been taken.
# names: of the Sections, one per line, or empty for all of them.
func scenes(names := "") -> Array:
	var wanted := Array(names.split("\n", false)).map(func(line): return line.strip_edges()).filter(func(line): return not line.is_empty())
	var result := []
	for section in _sections:
		var now: bool = section == get_current_section()
		if wanted.is_empty() or str(section.name) in wanted:
			var segments: Array = section.path_segments()
			result.append_array(segments.slice(0, maxi(0, section.current_index)) if now else segments)
		if now: break
	return result

# The same as describe_scene(), for any Segment.
# whole: every text of it, one after another, instead of the first. A text which
# is only shown again to stay on the screen is not told twice.
func describe_segment(segment: Node, whole := false) -> Dictionary:
	var result := {"chapter": "", "speaker": "", "text": ""}
	for section in _sections:
		var segments: Array = section.path_segments()
		var index := segments.find(segment)
		if index < 0: continue
		var data := segments.map(func(item): return {"chapter": item.chapter, "label": item.seek_label, "mode": item.seek_preview})
		result.chapter = localized_seek_text(SeekModel.describe(data, range(data.size()), index).chapter)
	var blocks: Array = segment.get_blocks()
	if not whole:
		for block in blocks:
			var first := _first_text(block)
			if not first.is_empty(): return result.merged(first, true)
		return result
	var entries := blocks.map(func(block): return block.objects.filter(func(entry): return entry != null and entry.kind == "main_text"))
	var news := SeekModel.new_texts(range(blocks.size()).map(func(i): return entries[i].map(func(entry):
		return {"window": entry.display_name, "speaker": blocks[i]._speaker(entry), "text": Inline.plain(entry.text, variables, text_names()), "continues": entry.append != "Off"})))
	var texts := PackedStringArray()
	for i in blocks.size():
		for j in entries[i].size():
			if not news[i][j]: continue
			var found := _plain_text(blocks[i], entries[i][j])
			if texts.is_empty(): result.speaker = found.speaker
			texts.append(found.text)
	result.text = " ".join(texts)
	return result

# Starts from the very beginning: also variables which are not listed go, and
# only those for the whole game stay.
func play_new() -> bool:
	stop()
	_store.restore_part(false, {})
	keep_variables_once = false
	return play()

func _end_audio() -> void:
	if audio_session != null: audio_session.close()
	audio_session = null

func resolve_jump(target: String, priority: bool) -> Dictionary:
	var location := CoreModel.find_segment(_capture_core(), target)
	if location.is_empty(): return {}
	if _sections[location.section].routes.reveal(location.segment, priority, true) < 0: return {}
	location.same_section = location.section == current_index
	location.id = target
	return location

func _drain_core() -> void:
	var visited := {}
	while true:
		_dispatch()
		var section := get_current_section()
		if not playing or section == null or section.pending_jump.is_empty(): return
		var location := section.pending_jump
		var target: String = location.id
		if visited.has(target):
			_fail_core("Segment jump cycle without elapsed time.")
			return
		visited[target] = true
		var destination := _sections[location.section]
		var index := destination.routes.reveal(location.segment)
		Steps.repeat_results(answers, true)
		if destination != section:
			section.hide()
			_ui_layer.reset_state()
			_ui_layer.mark_section()
			destination.clear_entry()
		if not _prepare_seek(location.section, index):
			_fail_core("Cannot jump to Segment: " + target)
			return

func _dispatch() -> void:
	var generation := _core_playback.generation
	while generation == _core_playback.generation:
		var command := _core_playback.next_command()
		_sync_playback_state()
		if command.is_empty(): return
		match command.kind:
			"start_section", "finished":
				var previous: Section = _sections[command.previous_index] if command.previous_index >= 0 else null
				if previous != null:
					_bg = previous.get_bg_image()
					previous.process_mode = Node.PROCESS_MODE_DISABLED
				if command.kind == "finished":
					_end_audio()
					book_finished.emit(command.book_id)
					playback_changed.emit()
					return
				var entries := previous.playback_entries() if previous != null else []
				var segment := previous.get_current_segment() if previous != null else null
				var last_block := segment.get_current_block() if segment != null else null
				var textures: Array = last_block.character_textures() if last_block != null else []
				if previous != null: previous.hide()
				var section := get_current_section()
				if section == null:
					stop()
					return
				section.show()
				if is_instance_valid(_ui_layer): _ui_layer.mark_section()
				section.process_mode = Node.PROCESS_MODE_INHERIT
				section.set_process(false)
				section.entry_block = last_block.block_id if last_block != null else ""
				_driving = true
				var success := section.play(_bg, entries, _section_audio(section))
				textures.clear()
				_driving = false
				if generation != _core_playback.generation: return
				if not success:
					_fail_core(section.last_error)
					return
				_core_playback.acknowledge_start(command.token)
				section_started.emit(command.index, command.section_id)
				if generation != _core_playback.generation: return
				playback_changed.emit()
			"advance_section":
				var section := get_current_section()
				if section == null:
					stop()
					return
				var before := section.elapsed
				if section.pending_jump.is_empty(): section.advance(command.delta)
				if generation != _core_playback.generation: return
				if not section.last_error.is_empty():
					_fail_core(section.last_error)
					return
				_core_playback.acknowledge_advance(command.token, maxf(0.0, section.elapsed - before), section.playing, section.completed)
				_sync_playback_state()
			"seek_segment":
				var section := get_current_section()
				if section == null:
					stop()
					return
				if is_instance_valid(_ui_layer):
					if section.routes.after_join(command.segment_index): _ui_layer.reset_state()
					else: _ui_layer.rewind_section()
					if generation != _core_playback.generation: return
					Links.rebuild(_restore_ui_commands.bind(command.ui_commands, generation))
				if generation != _core_playback.generation: return
				section.show()
				section.process_mode = Node.PROCESS_MODE_INHERIT
				section.set_process(false)
				_driving = true
				section.variables = variables
				section.answers = answers
				var success := section.seek_segment(command.segment_index, _section_audio(section), command.get("block_index", 0))
				_driving = false
				if generation != _core_playback.generation: return
				_core_playback.acknowledge_seek(command.token, success, section.last_error)
				_sync_playback_state()
				playback_changed.emit()
			"failed":
				_fail_core(command.message)
				return
			"stopped":
				_stop_children()
				playback_changed.emit()
				return

func _restore_ui_commands(commands: Array, generation: int) -> void:
	for item in commands:
		var token: int = _ui_layer.begin_data(item)
		if generation != _core_playback.generation: return
		_ui_layer.step_data(item, token, item.duration)
		if generation != _core_playback.generation: return

func _fail_core(message: String) -> void:
	_core_playback.fail(message)
	last_error = message
	_sync_playback_state()
	_stop_children()
	playback_changed.emit()
	playback_failed.emit(message)

func advance(delta: float) -> void:
	if paused or (playing and audio_session != null and audio_session.waits_for_voice()): return
	if _core_playback.begin_frame(delta): _drain_core()
	_notify_variables()

func stop() -> void:
	_manual_pause = true
	show_interface()
	# Nothing may sound again on the way, so the pause ends after the stop.
	var was_paused := paused
	_core_playback.stop()
	reading_log.forget_shown()
	_sync_playback_state()
	Links.rebuild(_stop_children)
	_manual_pause = false
	_pause_owners.clear()
	paused = false
	if was_paused: paused_changed.emit(false)
	playback_changed.emit()

func _stop_children() -> void:
	_end_audio()
	_driving = true
	for section in _sections:
		if is_instance_valid(section):
			section.stop()
			section.set_process(false)
			section.process_mode = Node.PROCESS_MODE_DISABLED
	_driving = false

func preview_section(index: int) -> void:
	stop()
	_core_playback.select_preview(index, _sections.size())
	_sync_playback_state()
	if is_instance_valid(_ui_layer): _ui_layer.mark_section()
	_driving = true
	if get_functional() != null and not get_functional().editing: get_functional().hide()
	for i in _sections.size():
		_sections[i].visible = i == current_index
		if i == current_index:
			_sections[i].process_mode = Node.PROCESS_MODE_INHERIT
			_sections[i].set_process(true)
			_sections[i].reset_preview()
	_driving = false
	playback_changed.emit()

func reset_preview() -> void:
	for section in _sections: section.reset_routes()
	if is_instance_valid(_ui_layer): _ui_layer.reset_state()
	preview_section(CoreModel.preview_index(_capture_core()))

func _process(delta: float) -> void:
	if reset_trigger:
		reset_trigger = false
		reset_preview()
	if play_trigger:
		play_trigger = false
		play()
		return
	_prefetch.update(self, _shown_block() if playing else null)
	# Keep the Section and slider range stable while the user chooses a destination.
	var seeking: bool = is_instance_valid(_ui_layer) and _ui_layer.is_seeking()
	if paused or seeking or seeking != _video_suspended or (audio_session != null and audio_session.is_paused()): _apply_halt()
	if seeking or paused:
		if audio_session != null: audio_session.play_on(delta)
		return
	advance(delta)

func _exit_tree() -> void:
	var functional := get_functional()
	if functional != null and functional.configuration_changed.is_connected(_functional_edited): functional.configuration_changed.disconnect(_functional_edited)
	_manual_pause = false
	_pause_owners.clear()
	paused = false
	_end_audio()
	_voices.clear()
	_prefetch.close()
	request_ready()
	if settings.language_changed.is_connected(_language_chosen):
		settings.language_changed.disconnect(_language_chosen)
		settings.speed_changed.disconnect(_speed_chosen)
	_core_playback.stop()
	_sync_playback_state()
	for section in _sections:
		if is_instance_valid(section) and section.configuration_changed.is_connected(_edited):
			section.configuration_changed.disconnect(_edited)

func get_bg_image() -> Texture2D:
	var current := get_current_section()
	return current.get_bg_image() if current != null else _initial_bg

func _ensure_ui() -> void:
	_ui_layer=get_node_or_null("UI") as CanvasLayer
	if _ui_layer==null:
		_ui_layer=get_node_or_null("UILayer") as CanvasLayer
		if _ui_layer!=null: _ui_layer.name="UI"
	if _ui_layer == null:
		_ui_layer=UILayerScene.instantiate()
		add_child(_ui_layer)
		if Engine.is_editor_hint():
			var scene_root: Node = Engine.get_singleton(&"EditorInterface").get_edited_scene_root()
			if scene_root == self or (scene_root != null and scene_root.is_ancestor_of(self)):
				_ui_layer.owner=scene_root
	_ui_layer.book=self

func get_ui_layer() -> CanvasLayer:
	return _ui_layer

func get_character_database() -> Resource:
	return character_database if character_database != null else CharacterDatabase.project_database()

func seek_segment(index: int) -> bool:
	var section := get_current_section()
	if section == null: return false
	index = section.routes.at_position(index)
	if not section.routes.can_seek(index): return false
	var error := validate()
	if not error.is_empty():
		last_error=error
		playback_failed.emit(error)
		return false
	Steps.repeat_results(answers, false)
	_store.begin()
	# A place on the way which the story took, not in the order of the scene.
	var destination: String = section.path_segments()[index].segment_id
	if not _prepare_seek(current_index, index): return false
	if data_seek.has_connections(): data_seek.emit(destination)
	_drain_core()
	return playing

# The music which the destination uses as well is not interrupted.
func _stop_except_music() -> void:
	var session := audio_session
	if session != null:
		session.carry()
		if session.players.is_empty(): session = null
	audio_session = null
	stop()
	audio_session = session

func _prepare_seek(section_index: int, index: int, block := 0) -> bool:
	_stop_except_music()
	var data := _capture_core(true)
	data.sections[section_index].head = _sections[section_index].routes.head(index)
	var success := _core_playback.start_seek(data, section_index, index, block)
	_sync_playback_state()
	if not success: _end_audio()
	return success
