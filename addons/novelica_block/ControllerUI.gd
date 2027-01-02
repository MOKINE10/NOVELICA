@tool
extends RefCounted
# The live UI is an internal sibling of Root. BookText always reads UI/Root.
# No swap of authored properties, even during nested saves.
const Elements = preload("res://Runtime/Godot/UI/UiElements.gd")
const Shown = preload("res://Runtime/Godot/UI/Shown.gd")
const BookData = preload("res://Runtime/Godot/Book/BookCoreData.gd")
const BookModel = preload("res://Core/Book/BookModel.gd")
const Text = preload("res://Runtime/Godot/UI/UiText.gd")

var original: NovelicaUI
var live: NovelicaUI
var parts := []
# What each of the parts is a copy of.
var sources := []
var warnings := PackedStringArray()
var _texts := Text.new()
var _language: String

func prepare(book: Node, scope: Node) -> void:
	if book == null or not book.get_ui_layer() is NovelicaUI: return
	make(book, scope)
	book._ui_layer = live
	_texts.remember(live.ui_root)

# The copy lies over the UI, which is no longer drawn.
func make(book: Node, scope: Node) -> void:
	original = book.get_ui_layer()
	# Do not instantiate author scripts, even briefly. Their @tool setters
	# and _init could change the work before the copy enters the tree.
	var copy := original.duplicate(0)
	_attach(copy, original, preload("res://Runtime/Godot/UI/UILayer.gd"))
	live = copy as NovelicaUI
	live.name = "ControllerUI"
	live.book = book
	live.preview_scope = scope
	live.get_node("Root").owner = live
	_copy_parts(original.ui_root, live.get_node("Root"))
	_check_events(live)
	original.add_child(live, false, Node.INTERNAL_MODE_BACK)
	# RenderingServer only: the scene eye, metadata and saved layer never change.
	RenderingServer.canvas_item_set_visibility_layer(original.ui_root.get_canvas_item(), 0)

func show_original() -> void:
	var root := original.ui_root
	RenderingServer.canvas_item_set_visibility_layer(root.get_canvas_item(), root.visibility_layer)

func _attach(copy: Node, source: Node, script: Script) -> void:
	copy.set_script(script)
	for property in script.get_script_property_list():
		if property.usage & PROPERTY_USAGE_STORAGE and property.usage & PROPERTY_USAGE_SCRIPT_VARIABLE:
			var value: Variant = source.get(property.name)
			if value is Dictionary or value is Array: value = value.duplicate(true)
			copy.set(property.name, value)

func _copy_parts(source: Node, copy: Node) -> void:
	for child in source.get_children():
		var part := copy.get_node_or_null(NodePath(child.name))
		if part == null: continue
		part.owner = live
		if child.get_script() != null:
			if Elements.type_of(child) == "Custom":
				warnings.append(str(part.name) + ": custom script disabled")
			else:
				_attach(part, child, child.get_script())
		if part is Control:
			part.visible = Shown.authored(child)
			if part is NovelicaInputPanel and not part.missing_element.is_empty():
				var missing := part.get_node_or_null(NodePath(part.missing_element))
				if missing == null or not part.is_ancestor_of(missing): part.missing_element = ""
			if "events" in part: _check_events(part)
			parts.append(part)
			sources.append(child)
		_copy_parts(child, part)

func _check_events(part: Node) -> void:
	for call in Elements.Links.calls(part.events):
		warnings.append("%s · Call %s disabled (script changes cannot be restored)" % [part.name, call])

# Reuse the same UI command ordering and join boundaries as Book.seek_segment.
func restore_path(section: Node, routes: RefCounted, index: int) -> void:
	live.reset_state()
	var path := []
	var all_segments: Array = section.get_segments()
	for i in routes.prefix: path.append(all_segments[i])
	var data: Dictionary = BookData.seek_data(path)
	data.head = routes.head(index)
	var commands: Array = BookModel.seek_commands(data, index)
	Elements.Links.rebuild(func():
		for item in commands:
			var token := live.begin_data(item)
			live.step_data(item, token, item.duration))

func start(scope: Node) -> void:
	if not is_instance_valid(live): return
	live.preview_scope = scope
	for part in parts:
		if part is NovelicaPanel: part.sync_shown()
		if part is NovelicaInputPanel or part is NovelicaForm or part is NovelicaValueText: part.reset()
		if part.has_method("_notice_value"): part._notice_value()
		if part is NovelicaToast: part.clear()
	live._tell_events()

func update() -> bool:
	if not is_instance_valid(live) or not live.in_controller(): return false
	var book := live.book
	var changed: bool = _language != book.settings.language
	if changed:
		_language = book.settings.language
		_texts.apply(live.ui_root, book.translation_entries())
	_texts.fill(live.story_variables())
	return changed

func finish() -> void:
	if not is_instance_valid(live): return
	if is_instance_valid(original):
		if is_instance_valid(live.book) and live.book.get_ui_layer() == live:
			live.book.show_interface()
			live.book._ui_layer = original
		show_original()
	live.preview_scope = null
	if live.get_parent() != null: live.get_parent().remove_child(live)
	live.queue_free()
	live = null
