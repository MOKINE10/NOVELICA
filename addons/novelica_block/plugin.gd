@tool
extends EditorPlugin

const BlockScript = preload("res://Runtime/Godot/Block/Block.gd")
const Entry = preload("res://Runtime/Godot/Block/BlockEntry.gd")
const Timeline = preload("res://addons/novelica_block/Timeline.gd")
const Inspector = preload("res://addons/novelica_block/BlockInspector.gd")
const CharacterSettings = preload("res://addons/novelica_block/CharacterSettings.gd")
const Book = preload("res://Runtime/Godot/Book/Book.gd")
const TreeData = preload("res://Runtime/Godot/Book/BranchTree.gd")
const Functional = preload("res://Runtime/Godot/Book/Functional.gd")
const Section = preload("res://Runtime/Godot/Book/Section.gd")
const Segment = preload("res://Runtime/Godot/Book/Segment.gd")
const SegmentPlayback = preload("res://addons/novelica_block/SegmentPlayback.gd")
const TextPaths = preload("res://Runtime/Godot/Text/Paths.gd")
const PlayerSettings = preload("res://Runtime/Godot/Settings/PlayerSettings.gd")
const FreeMap = preload("res://Runtime/Godot/UI/Kit/FreeMap.gd")
var _map: FreeMap
var _spot := -1
var _spot_was := Vector2.ZERO
var controller: SegmentPlayback.Controller
var book_panel: VBoxContainer
var _editing_book := false
var panel: VBoxContainer
var section_panel: VBoxContainer
var _editing_section := false
# What was edited last. Only compared, as it may be gone.
var _previewed: Variant
var segment_panel: VBoxContainer
var _editing_segment := false
var character_settings: VBoxContainer
const UiStyles = preload("res://Runtime/Godot/UI/UiStyles.gd")
const Elements = preload("res://Runtime/Godot/UI/UiElements.gd")
const GrabSlider = preload("res://Runtime/Godot/UI/GrabSlider.gd")
const ScreenView = preload("res://Runtime/Godot/Game/ScreenView.gd")
const ScreenDesk = preload("res://addons/novelica_block/ScreenDesk.gd")
const UiPreview = preload("res://addons/novelica_block/UiPreview.gd")
const NewPlayer = preload("res://addons/novelica_block/NewPlayer.gd")
const NEW_PLAYER := "New NOVELICA Player..."
var desk: ScreenDesk
var ui_preview: UiPreview
var inspector: EditorInspectorPlugin
# The shape of the screen in which the Blocks are shown.
var _shape: OptionButton
var _runtime_files := preload("res://addons/novelica_block/RuntimeFiles.gd").new()

func _enter_tree() -> void:
	TextPaths.register()
	add_export_plugin(_runtime_files)
	PlayerSettings.register()
	EditorInterface.get_resource_filesystem().filesystem_changed.connect(UiStyles.refresh)
	desk = ScreenDesk.new()
	add_child(desk)
	desk.drawn.connect(update_overlays)
	ui_preview = UiPreview.new()
	add_child(ui_preview)
	add_tool_menu_item(NEW_PLAYER, func(): EditorInterface.popup_dialog_centered(NewPlayer.new()))
	inspector = Inspector.new()
	inspector.desk = desk
	inspector.history = get_undo_redo()
	inspector.entry_selected.connect(_select_from_inspector)
	add_inspector_plugin(inspector)
	panel = Timeline.new()
	panel.name = "NovelicaBlockTimeline"
	panel.history = get_undo_redo()
	panel.inspect_entry.connect(_inspect_entry)
	add_control_to_bottom_panel(panel, "Block Timeline")
	controller = SegmentPlayback.Controller.new()
	EditorInterface.get_base_control().add_child(controller)
	segment_panel = SegmentPlayback.new()
	segment_panel.controller = controller
	segment_panel.history = get_undo_redo()
	segment_panel.inspect_block.connect(func(block: Control): EditorInterface.inspect_object(block))
	add_control_to_bottom_panel(segment_panel, "Segment Playback")
	section_panel = SegmentPlayback.new()
	section_panel.controller = controller
	section_panel.section_mode = true
	section_panel.inspect_block.connect(func(segment: Control): EditorInterface.inspect_object(segment))
	add_control_to_bottom_panel(section_panel, "Section Playback")
	book_panel = SegmentPlayback.new()
	book_panel.controller = controller
	book_panel.book_mode = true
	book_panel.inspect_block.connect(func(section: Control): EditorInterface.inspect_object(section))
	add_control_to_bottom_panel(book_panel,"Book Playback")
	character_settings = CharacterSettings.new()
	character_settings.history = get_undo_redo()
	add_control_to_bottom_panel(character_settings, "Character Settings")
	_shape = OptionButton.new()
	_shape.tooltip_text = "Shows a Block, or a screen of a NovelicaPlayer, as in a window of this shape."
	_shape.add_item("Screen: As Edited")
	for name_of in ScreenDesk.SHAPES: _shape.add_item("Screen: " + name_of)
	_shape.item_selected.connect(_show_shape)
	add_control_to_container(CONTAINER_CANVAS_EDITOR_MENU, _shape)
	scene_changed.connect(_scene_changed)
	set_force_draw_over_forwarding_enabled()
	# The first tells of new actions, the second of Undo and Redo.
	for item in [get_undo_redo().history_changed, get_undo_redo().version_changed]:
		item.connect(func():
			if is_instance_valid(ui_preview): ui_preview.renew()
			update_overlays())
	ScreenView.shared().changed.connect(update_overlays)

# Nothing in the scene changes.
func _show_shape(index: int) -> void:
	desk.shape = ScreenDesk.SHAPES.keys()[index - 1] if index > 0 else ""
	if index == 0:
		ScreenView.shared().show_preview(Vector2.ZERO)
		return
	var display := ScreenView.standard_display()
	var window := ScreenDesk.window_of(desk.shape, Vector2(display.size[0], display.size[1]))
	var layout: Dictionary = ScreenView.Fit.layout(window, display)
	# A Block shows only the game, which may not fill the window.
	var bars: bool = layout.rect[2] < roundf(window[0]) - 1.0 or layout.rect[3] < roundf(window[1]) - 1.0
	ScreenView.shared().show_preview(Vector2(layout.area[0], layout.area[1]), display, desk.shape + (" (without its bars)" if bars else ""))

func _handles(object: Object) -> bool:
	return object is FreeMap or object is BlockScript or object is Entry or object is Segment or object is Section or object is Book

# Shows where a selected slider takes presses, when that is more than one sees.
func _forward_canvas_force_draw_over_viewport(overlay: Control) -> void:
	_name_preview(overlay)
	for node in EditorInterface.get_selection().get_selected_nodes():
		if not node is Control or not node.is_visible_in_tree(): continue
		var slider: Control = null
		var height := 0.0
		if Elements.type_of(node) == "SeekBar":
			var layer: Node = node.get_parent().get_parent() if node.get_parent() != null else null
			if layer is NovelicaUI:
				slider = node
				height = layer.seek_grab_height
		elif node.get("grab_height") != null:
			slider = node.get("_slider")
			height = node.grab_height
		if not is_instance_valid(slider) or not slider.is_visible_in_tree() or height <= 0.0: continue
		var view: Transform2D = EditorInterface.get_editor_viewport_2d().get_global_canvas_transform() * slider.get_global_transform_with_canvas()
		var place := GrabSlider.place(slider, height)
		var corners := PackedVector2Array([place.position, Vector2(place.end.x, place.position.y), place.end, Vector2(place.position.x, place.end.y), place.position])
		overlay.draw_polyline(view * corners, Color(1.0, 0.75, 0.2, 0.9), 1.0)

# Says over everything else that this is not the screen which is edited: the frame
# of a selected element lies where the element is without the preview.
func _name_preview(overlay: Control) -> void:
	var root := EditorInterface.get_edited_scene_root() as Control
	if desk.shape.is_empty() or root == null: return
	var view := ScreenView.shared()
	var place: Rect2 = desk.frame if root == desk.player else view.preview_rect(root.size)
	if root != desk.player and not (root is BlockScript or root is Segment or root is Section or root is Book): return
	var corner: Vector2 = EditorInterface.get_editor_viewport_2d().get_global_canvas_transform() * (root.get_global_transform() * place.position)
	var unit := EditorInterface.get_editor_scale()
	var font := overlay.get_theme_font("bold", "EditorFonts")
	var size := roundi(22.0 * unit)
	# It stays in sight beside the rulers, also when the corner does not.
	var spot := corner.max(Vector2(20.0, 20.0) * unit) + Vector2(12.0 * unit, 6.0 * unit + font.get_ascent(size))
	var text := preview_text()
	overlay.draw_string_outline(font, spot, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, roundi(6.0 * unit), Color.WHITE)
	overlay.draw_string(font, spot, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, Color("#e02020"))

func preview_text() -> String:
	var name_of: String = desk.shape if EditorInterface.get_edited_scene_root() == desk.player else ScreenView.shared().preview_name
	return name_of.insert(desk.shape.length(), " in preview")

# The places of a free map are moved in the 2D view.
func _forward_canvas_gui_input(event: InputEvent) -> bool:
	if not is_instance_valid(_map): return false
	var to_canvas := EditorInterface.get_editor_viewport_2d().get_global_canvas_transform().affine_inverse()
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			_spot = _map.spot_at(to_canvas * event.position)
			if _spot < 0: return false
			_spot_was = _map.shown_spots()[_spot].position
			return true
		if _spot < 0: return false
		var spot: Resource = _map.shown_spots()[_spot]
		_spot = -1
		if spot.position == _spot_was: return true
		var history := get_undo_redo()
		history.create_action("Move Spot", UndoRedo.MERGE_DISABLE, _map)
		history.add_do_property(spot, "position", spot.position)
		history.add_undo_property(spot, "position", _spot_was)
		history.commit_action()
		return true
	if event is InputEventMouseMotion and _spot >= 0:
		_map.shown_spots()[_spot].position = _map.share_at(to_canvas * event.position)
		return true
	return false

func _edit(object: Object) -> void:
	_map = object if object is FreeMap else null
	_spot = -1
	if _map != null: return
	_editing_book = object is Book
	_editing_section = object is Section
	_editing_segment = object is Segment
	# A new preview shows and hides nodes. Godot answers that by asking to edit the
	# same object again, which never ended while it restored the last session.
	var again: bool = _previewed == object and _is_previewed(object)
	_previewed = object
	if object is Book:
		book_panel.bind_segment(object)
	elif object is Section:
		if again: pass
		elif object is Functional:
			object.preview_segment(0 if object.get_segments().is_empty() else maxi(object.current_index, 0))
		elif object.get_parent() is Book:
			object.get_parent().preview_section(object.get_parent().get_sections().find(object))
		section_panel.bind_segment(object)
	elif object is Segment:
		var section := TreeData.section_of(object)
		# Godot may ask again for what is already edited, in the middle of Preview With.
		if section != null and not again and not (section is Functional and section.previews(object)): section.preview_segment(section.get_segments().find(object))
		segment_panel.bind_segment(object)
	elif object is BlockScript:
		if object.get_parent() is Segment:
			var segment = object.get_parent()
			segment_panel.bind_segment(segment)
			if segment.get_current_block() != object or segment.playing or not object.is_processing():
				segment.preview_block(segment.get_blocks().find(object))
		if panel.block != object:
			panel.bind_block(object)
	elif object is Entry and is_instance_valid(panel.block):
		var index: int = panel.block.objects.find(object)
		if index >= 0:
			panel.selected = index
			panel._refresh()

# Whether the start of this Section or Segment is still in view.
func _is_previewed(object: Object) -> bool:
	if not (object is Section or object is Segment) or not object.visible or object.playing or object.completed: return false
	if object is Segment:
		var section := TreeData.section_of(object)
		return section != null and section.get_current_segment() == object and object.current_index == 0
	return object is Functional or object.current_index == 0

func _make_visible(visible: bool) -> void:
	# A free map has no panel of its own.
	if visible and _map == null:
		make_bottom_panel_item_visible(book_panel if _editing_book else (section_panel if _editing_section else (segment_panel if _editing_segment else panel)))

func _inspect_entry(entry: Resource) -> void:
	if is_instance_valid(panel.block):
		var block = panel.block
		EditorInterface.inspect_object(block)
		inspector.call_deferred("focus_entry", block, entry)
	else:
		EditorInterface.inspect_object(entry)

func _select_from_inspector(entry: Resource) -> void:
	var block = EditorInterface.get_inspector().get_edited_object()
	if block is BlockScript:
		if panel.block != block:
			panel.bind_block(block)
		panel.selected = block.objects.find(entry)
		panel._refresh()

func _scene_changed(_root: Node) -> void:
	if is_instance_valid(controller): controller.finish()
	_previewed = null
	if is_instance_valid(panel):
		panel.bind_block(null)
	if is_instance_valid(segment_panel):
		segment_panel.bind_segment(null)

	if is_instance_valid(section_panel):
		section_panel.bind_segment(null)

	if is_instance_valid(book_panel): book_panel.bind_segment(null)

func _exit_tree() -> void:
	remove_export_plugin(_runtime_files)
	if is_instance_valid(controller): controller.free()
	var filesystem := EditorInterface.get_resource_filesystem()
	if filesystem.filesystem_changed.is_connected(UiStyles.refresh): filesystem.filesystem_changed.disconnect(UiStyles.refresh)
	if is_instance_valid(_shape):
		remove_control_from_container(CONTAINER_CANVAS_EDITOR_MENU, _shape)
		_shape.queue_free()
		ScreenView.shared().show_preview(Vector2.ZERO)
	remove_tool_menu_item(NEW_PLAYER)
	if is_instance_valid(desk): desk.free()
	if is_instance_valid(ui_preview): ui_preview.free()
	if ScreenView.shared().changed.is_connected(update_overlays): ScreenView.shared().changed.disconnect(update_overlays)
	if inspector != null:
		remove_inspector_plugin(inspector)
		inspector = null
	if is_instance_valid(panel):
		remove_control_from_bottom_panel(panel)
		panel.queue_free()
	if is_instance_valid(character_settings):
		remove_control_from_bottom_panel(character_settings)
		character_settings.queue_free()
	if is_instance_valid(segment_panel):
		remove_control_from_bottom_panel(segment_panel)
		segment_panel.queue_free()

	if is_instance_valid(section_panel):
		remove_control_from_bottom_panel(section_panel)
		section_panel.queue_free()

	if is_instance_valid(book_panel):
		remove_control_from_bottom_panel(book_panel)
		book_panel.queue_free()

func _save_external_data() -> void:
	if is_instance_valid(character_settings):
		character_settings.save_database(true)
