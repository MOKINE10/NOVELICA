@tool
class_name NovelicaLog
extends "res://Runtime/Godot/UI/Kit/KitControl.gd"
## The texts which have been read, the latest at the bottom. Put it into a Story
## Panel, and let a button show that panel.
const KeyScroll = preload("res://Runtime/Godot/UI/Kit/KeyScroll.gd")
const LogLine = preload("res://Runtime/Godot/UI/Kit/LogLine.gd")
const Wheel = preload("res://Runtime/Godot/UI/Wheel.gd")
const Actions = preload("res://Runtime/Godot/UI/Actions.gd")
const SAMPLES := [["名前", "先に読んだ文章です。"], ["", "話す人のいない文章です。"], ["名前", "一番新しい文章です。"]]

## Older texts are forgotten. Bookmarks keep them as well.
@export_range(1, 1000) var max_entries := 300
@export var show_speaker := true:
	set(value):
		show_speaker = value
		_changed()
## A text without a speaker keeps the room of the name, so that all texts lie
## at the same height.
@export var keep_speaker_space := false:
	set(value):
		keep_speaker_space = value
		_changed()
## Turning the wheel up while the story is read opens the panel around it.
@export var open_with_wheel := true
## While the panel around it is open, the text windows and the elements behind
## that panel are not drawn.
@export_enum("Never", "Opened with Wheel", "Always") var hide_others := "Never"

var _list: PartBox
var _scroll: KeyScroll
var _wheel := Wheel.new()
var _at_end := true
# What is shown now.
var _seen := []
var _by_wheel := false
# {what is not drawn now: its layer before}
var _hidden := {}

func _init() -> void: begin_designed()
func _element() -> String: return "Log"
func _scrolls() -> bool: return true
func _body_part() -> String: return ""

func _validate_property(property: Dictionary) -> void:
	super(property)
	if property.name == "sizing": property.usage = PROPERTY_USAGE_NONE

func _build() -> void:
	_seen = []
	_scroll = KeyScroll.new()
	_scroll.arrows = true
	_list = _scrolled(_scroll, "body")
	# A few texts can also lie at the bottom.
	_list.size_flags_vertical = SIZE_EXPAND_FILL
	_body.add_child(_scroll)
	var bar := _scroll.get_v_scroll_bar()
	_part(bar, "scroll_bar")
	if _frame.scroll_bar.get("hidden", false): _scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	# A list which grows stays at its end, unless the reader has left it.
	bar.changed.connect(func():
		if _at_end: _scroll.scroll_vertical = int(bar.max_value))
	bar.value_changed.connect(func(value): _at_end = value >= bar.max_value - bar.page - 1.0)
	if Engine.is_editor_hint():
		for sample in SAMPLES: _add({"speaker": [["", sample[0], {}]] if not sample[0].is_empty() else [], "text": [["", sample[1], {}]]}, {})
	else: _fill()

func _process(_delta: float) -> void:
	if Engine.is_editor_hint(): return
	_fill()
	_hide_others()

func _exit_tree() -> void: _show_others([])

func _panel() -> Node:
	var panel := get_parent()
	while panel != null and not panel.has_method("open_by_player"): panel = panel.get_parent()
	return panel

# Neither their visibility nor their opacity changes, as the story, bookmarks
# and Events tell from these whether something is shown.
func _hide_others() -> void:
	var panel := _panel()
	var open: bool = panel != null and panel.is_open() and is_visible_in_tree()
	if not open: _by_wheel = false
	if not open or hide_others == "Never" or hide_others != "Always" and not _by_wheel:
		if not _hidden.is_empty(): _show_others([])
		return
	var behind := []
	var book := _find_book()
	if book != null: behind.append_array(book.shown_texts())
	var item: Node = panel
	var root := Actions.root_of(self)
	while item is CanvasItem and item != root:
		for other in item.get_parent().get_children().slice(0, item.get_index()):
			if other is CanvasItem: behind.append(other)
		item = item.get_parent()
	_show_others(behind)
	for other in behind:
		if _hidden.has(other): continue
		_hidden[other] = other.visibility_layer
		other.visibility_layer = 0

func _show_others(but: Array) -> void:
	for other in _hidden.keys():
		if is_instance_valid(other) and other in but: continue
		if is_instance_valid(other): other.visibility_layer = _hidden[other]
		_hidden.erase(other)

# Only while it is seen, as nobody reads it before.
func _fill() -> void:
	if not is_visible_in_tree():
		if not _seen.is_empty(): _at_end = true
		return
	var book := _find_book()
	if book == null: return
	var state := [book.reading_log.version, book.settings.language, book.reading_log]
	if state == _seen: return
	_seen = state
	for child in _list.get_children():
		_list.remove_child(child)
		for part in child.find_children("*", "", true, false): _styled.erase(part)
		_styled.erase(child)
		child.queue_free()
	var names: Dictionary = book.text_names()
	for entry in book.read_texts(): _add(entry, names)
	_update_theme()

func _add(entry: Dictionary, names: Dictionary) -> void:
	var panel := PanelContainer.new()
	panel.mouse_filter = MOUSE_FILTER_PASS
	_part(panel, "entry")
	_list.add_child(panel)
	var box := PartBox.new()
	box.rules = _frame.entry
	panel.add_child(box)
	if show_speaker and (keep_speaker_space or not entry.speaker.is_empty()): box.add_child(_line(entry.speaker if not entry.speaker.is_empty() else [["", "", {}]], names, "speaker"))
	box.add_child(_line(entry.text, names, "text"))

func _line(parts: Array, names: Dictionary, part: String) -> Label:
	var line := LogLine.new()
	line.parts = parts
	line.names = names
	line.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	line.mouse_filter = MOUSE_FILTER_IGNORE
	_part(line, part)
	return line

func _unhandled_input(event: InputEvent) -> void:
	if Engine.is_editor_hint() or not open_with_wheel or is_visible_in_tree(): return
	if _wheel.turned(event) >= 0 or Wheel.is_taken(get_viewport()): return
	var book := _find_book()
	var game := _find_game()
	if book == null or not book.playing or book.interface_hidden or game != null and not game.current_screen().is_empty(): return
	var panel := _panel()
	if panel == null or not (panel.get_parent() is CanvasItem and panel.get_parent().is_visible_in_tree()): return
	# Another window which the reader has open comes first.
	var others := Actions.root_of(self).find_children("*", "Control", true, false).filter(func(node): return node != panel and node.has_method("open_by_player") and node._closes() and node.blocks_clicks)
	if not others.is_empty(): return
	_by_wheel = true
	panel.open_by_player()
	get_viewport().set_input_as_handled()
