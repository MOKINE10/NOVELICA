@tool
extends EditorPlugin
# Run only as a temporary plugin in an isolated project copy.
const Inside = preload("res://tests/helpers/Inside.gd")

var failures := 0

func _enter_tree() -> void:
	call_deferred("_start")

# The editor opens the main scene or the previous tabs on its own after startup.
# Wait for that first, or it can replace the scene under test and be saved instead.
func _start() -> void:
	var deadline := Time.get_ticks_msec() + 10000
	while Time.get_ticks_msec() < deadline:
		if not EditorInterface.get_resource_filesystem().is_scanning() and EditorInterface.get_edited_scene_root() != null:
			break
		await get_tree().process_frame
	await _run()

func check(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		push_error(message)

func settle(count := 5) -> void:
	for i in count:
		await get_tree().process_frame

func find_panel(node: Node, script_path := "res://addons/novelica_block/Timeline.gd") -> Node:
	var script = node.get_script()
	if script != null and script.resource_path == script_path:
		return node
	for child in node.get_children():
		var found := find_panel(child, script_path)
		if found != null:
			return found
	return null

func check_hidden_layout(block: Control) -> void:
	for i in block.objects.size():
		var obj = block.get_object(i)
		if block.objects[i].kind == "main_text":
			var display = obj.get_node("VP/DrawRoot").get_child(0)
			check(obj.visible and not display.text_root.visible, "Main Text Editor Visible must hide only the body")
			check(display.window.is_visible_in_tree() and display.get_node("Window/Speaker").is_visible_in_tree(), "Hidden body must leave the window and speaker visible")
		else:
			check(not obj.visible, "Editor Visible must hide other object kinds entirely")

func find_asset_picker(node: Node, property: String) -> Node:
	var script = node.get_script()
	if script != null and script.resource_path == "res://addons/novelica_block/AssetPicker.gd" and node.get_edited_property() == property:
		return node
	for child in node.get_children():
		var found := find_asset_picker(child, property)
		if found != null:
			return found
	return null

func find_property_editor(node: Node, property: String) -> EditorProperty:
	if node is EditorProperty and node.get_edited_property() == property:
		return node
	for child in node.get_children():
		var found := find_property_editor(child, property)
		if found != null:
			return found
	return null

func check_asset_pickers(block: Control, panel: Control) -> void:
	var picker = find_asset_picker(EditorInterface.get_inspector(), "bg_image")
	check(picker != null, "Bg must use the scoped asset picker")
	if picker == null:
		return
	check(picker.dialog.root_subfolder == picker.BG and not picker.dialog.use_native_dialog, "Bg dialog must be rooted in Bg")
	picker._browse()
	await settle()
	check(picker.dialog.visible and picker.is_within(picker.dialog.current_dir, picker.BG), "Bg chooser must open inside Bg")
	if DisplayServer.get_name() != "headless":
		picker.dialog.get_texture().get_image().save_png("/tmp/novelica-bg-picker.png")
	picker.dialog.hide()
	var original: Resource = block.bg_image
	check(not Inside.select_path(picker, "res://icon.svg") and block.bg_image == original, "Bg selection must reject files outside Bg")
	check(not Inside.select_path(picker, "res://Assets/Bg/../Fg/su/base/su.png"), "Path traversal must not escape the picker folder")
	check(not picker.is_within("res://Assets/BgExtra/image.png", picker.BG), "Sibling folders must not match a root prefix")
	check(Inside.select_path(picker, "res://Assets/Bg/classroom1.png"), "Bg chooser must accept a Bg image")
	await settle()
	check(block.bg_image.resource_path == "res://Assets/Bg/classroom1.png", "Bg selection must update Block")
	var history: UndoRedo = panel.history.get_history_undo_redo(panel.history.get_object_history_id(block))
	history.undo()
	await settle()
	check(block.bg_image == original, "Bg asset edits must support Undo")
	var list = find_panel(EditorInterface.get_inspector(), "res://addons/novelica_block/InspectorObjects.gd")
	var image_picker = list.cards[2].editors.image
	check(image_picker.root_path == picker.IMAGES, "Image objects must browse the Image folder")
	check(not image_picker._can_drop_data(Vector2.ZERO, {"type": "files", "files": ["res://icon.svg"]}), "Out-of-folder drag and drop must be rejected")
	var original_image: Resource = block.objects[2].image
	var image_path: String = picker.IMAGES.path_join("picker_%s.tres" % Crypto.new().generate_random_bytes(8).hex_encode())
	check(ResourceSaver.save(GradientTexture2D.new(), image_path) == OK, "Create temporary picker texture")
	check(Inside.select_path(image_picker, image_path), "Image picker must accept in-folder image files")
	await settle()
	check(block.objects[2].image.resource_path == image_path, "Component picker must edit the Block entry")
	history.undo()
	await settle()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(image_path))
	check(block.objects[2].image == original_image, "Picker Undo must preserve previously saved out-of-folder assets")
	check(not list.cards[1].editors.has("asset_root_path"), "Character material assignments must be edited in Character Settings")
	check(list.cards[0].editors.font.root_path == picker.ASSETS and list.cards[3].editors.scene.root_path == "res://" and picker.is_within("res://Examples/GeneralSample.tscn", "res://"), "Other assets must be rooted in Resources")
	var font_picker = list.cards[0].editors.font
	check(not Inside.select_path(font_picker, "res://Assets/Bg/classroom1.png"), "Picker must reject resources of the wrong type")
	check(Inside.select_path(font_picker, "res://Assets/Font/mplus-1c-regular.ttf"), "Font picker must accept a font of Assets")

func choose_character_value(picker: EditorProperty, value: String) -> void:
	for i in picker._choose.item_count:
		if picker._choose.get_item_metadata(i) == value:
			picker._choose.select(i)
			picker._choose.item_selected.emit(i)
			return
	check(false, "Missing dropdown choice: " + value)

func check_character_pickers(block: Control, panel: Control) -> void:
	var list = find_panel(EditorInterface.get_inspector(), "res://addons/novelica_block/InspectorObjects.gd")
	var card = list.cards[1]
	var entry: Resource = block.objects[1]
	var picker = card.editors.character_id
	check(picker.get_script().resource_path.ends_with("CharacterPicker.gd"), "Character must use dropdown editor")
	card.expand()
	await settle()
	picker._choose.show_popup()
	await settle()
	check(picker._choose.get_popup().visible, "Character dropdown must open")
	picker._choose.get_popup().hide()
	var original_id: String = entry.character_id
	var original_base: String = entry.base_name
	var history: UndoRedo = panel.history.get_history_undo_redo(panel.history.get_object_history_id(block))
	choose_character_value(picker, "chika")
	await settle()
	check(entry.character_id == "chika" and entry.base_name == "chika", "Character selection must apply its default label")
	var base = card.editors.base_name
	check(base.options_for(entry, "base_name").has("chika") and not base.options_for(entry, "base_name").has("su"), "Label candidates must follow selected character")
	var fg = block.get_object(1).get_node("VP/DrawRoot").get_child(0)
	check(fg.texture.resource_path.ends_with("chika/base/chika.png"), "Selected character part must render")
	choose_character_value(base, "[clear]")
	await settle()
	check(entry.base_name == "[clear]", "Clear must remain selectable")
	history.undo()
	await settle()
	check(entry.base_name == "chika", "Undo must restore the selected label")
	history.redo()
	await settle()
	check(entry.base_name == "[clear]", "Redo must restore the dropdown selection")
	history.undo()
	history.undo()
	await settle()
	check(entry.character_id == original_id and entry.base_name == original_base, "Undo must restore original character and part")
	var isolated = entry.duplicate()
	isolated.character_id = "unregistered_character"
	check(picker.options_for(isolated, "base_name") == PackedStringArray(["[clear]"]), "Unregistered characters must not offer raw disk candidates")
	for property in ["expression_name", "accessory_name"]:
		var part = card.editors[property]
		check(part.get_script() == picker.get_script() and part.options_for(entry, property).has("[clear]"), "Each part must use a dropdown with clear")
	EditorInterface.inspect_object(entry)
	await settle()
	var direct := find_property_editor(EditorInterface.get_inspector(), "character_id")
	check(direct != null and direct.get_script() == preload("res://addons/novelica_block/CharacterPicker.gd"), "Direct Resource Inspector must also use the dropdown")
	EditorInterface.edit_node(block)
	await settle()

func check_components(block: Control, panel: Control) -> void:
	# These checks require a delayed entry and initially enabled decay, regardless of demo edits.
	block.objects[4].offset = 0.5
	block.objects[4].q_decay_enabled = true
	await settle()
	var list = find_panel(EditorInterface.get_inspector(), "res://addons/novelica_block/InspectorObjects.gd")
	check(list != null, "Block Inspector must show object components")
	if list == null:
		return
	check(list.cards.size() == block.objects.size(), "Inspector must show one component per object")
	for i in block.objects.size():
		check(block.objects[i].editor_visible and block.get_object(i).visible, "Editor objects must be visible by default")
		list.cards[i].editors.editor_visible.emit_changed("editor_visible", false)
	await settle()
	check_hidden_layout(block)
	check(EditorInterface.save_scene() == OK, "Save isolated scene before preview")
	panel._play()
	block.set_process(false)
	check(not block.get_object(4).visible, "Editor playback must still respect delayed offsets")
	block.advance(5.0)
	for i in block.objects.size():
		check(block.get_object(i).visible and not block.objects[i].editor_visible, "Playback must show hidden objects without changing their editor setting")
	check(block.get_object(4).get_node("VP/DrawRoot").get_child(0).text_root.visible, "Playback must restore the hidden Main Text body")
	panel._reset()
	check_hidden_layout(block)
	var visibility_history: UndoRedo = panel.history.get_history_undo_redo(panel.history.get_object_history_id(block))
	for i in block.objects.size():
		visibility_history.undo()
	await settle()
	for i in block.objects.size():
		check(block.objects[i].editor_visible and block.get_object(i).visible, "Undo must restore editor visibility")
	check(block.get_object(4).get_node("VP/DrawRoot").get_child(0).text_root.visible, "Undo must restore body visibility")
	var main_card = list.cards[4]
	for key in block.objects[4].EFFECT_PROPERTIES:
		var expected_label: String = {"fade_in": "Direction", "obj_opacity": "Opacity"}.get(key, String(key).capitalize())
		check(main_card.editors[key].label == expected_label, "Unexpected effect label: " + key)
	for key in ["character_id", "base_name", "expression_name", "accessory_name"]:
		check(list.cards[1].editors[key].label == String(key).capitalize(), "Shared NodeObjFg label must be preserved: " + key)
	var group_titles: Array[String] = []
	for child in main_card._body.get_children():
		if child is Button:
			group_titles.append(child.text)
	check(group_titles.has("Quake") and group_titles.has("Slide") and not group_titles.has("Shake") and not group_titles.has("Tween"), "Effect groups must use original Quake and Slide names")
	main_card.editors.q_jitter.emit_changed("q_jitter", true)
	main_card.editors.q_decay_enabled.emit_changed("q_decay_enabled", false)
	await settle()
	check(not block.objects[4].q_jitter and main_card.editors.q_jitter.is_read_only() and main_card.editors.q_jitter_amount.is_read_only(), "Undamped mode must clear Jitter and disable its editor controls")
	var quake_history: UndoRedo = panel.history.get_history_undo_redo(panel.history.get_object_history_id(block))
	quake_history.undo()
	await settle()
	check(block.objects[4].q_decay_enabled and block.objects[4].q_jitter and not main_card.editors.q_jitter.is_read_only(), "Undo must restore decay, Jitter and editable controls together")
	quake_history.redo()
	await settle()
	check(not block.objects[4].q_decay_enabled and not block.objects[4].q_jitter, "Redo must disable decay and Jitter together")
	main_card.editors.q_decay_enabled.emit_changed("q_decay_enabled", true)
	await settle()
	check(main_card.editors.fade_duration.label == "Fade Duration" and main_card.editors.window_fade_duration.label == "Fade Duration", "Both Fade durations must have explicit labels")
	var bg_duration := find_property_editor(EditorInterface.get_inspector(), "bg_duration")
	check(bg_duration != null and bg_duration.label == "Fade Duration", "Bg duration label must say Fade Duration")
	main_card.editors.window_fade_enabled.emit_changed("window_fade_enabled", true)
	main_card.editors.window_fade_duration.emit_changed("window_fade_duration", 6.0)
	main_card.editors.window_fade_in.emit_changed("window_fade_in", false)
	await settle()
	check(is_equal_approx(block.objects[4].animation_duration(), 6.0), "Window Fade edits must extend the timeline span")
	check(EditorInterface.save_scene() == OK, "Save isolated scene before preview")
	panel._play()
	block.set_process(false)
	block.advance(block.objects[4].offset + 7.0)
	check(block.get_object(4).get_node("Output").modulate.a == 0.0, "Editor playback must apply Window Fade to the final composite")
	panel._reset()
	check(block.get_object(4).get_node("Output").modulate.a == 1.0, "Editor Reset must restore Window Fade opacity")
	main_card.editors.window_fade_enabled.emit_changed("window_fade_enabled", false)
	await settle()
	check(main_card.editors.speaker.get_parent() == main_card.editors.text.get_parent(), "Speaker name must remain beside the body in the Text group")
	check(main_card.editors.window_color.get_parent() == main_card._body.get_child(main_card._body.get_child_count() - 1), "Text Window must remain the final group")
	main_card.editors.horizontal_alignment.emit_changed("horizontal_alignment", HORIZONTAL_ALIGNMENT_CENTER)
	main_card.editors.speaker_align_to_text.emit_changed("speaker_align_to_text", true)
	main_card.editors.speaker_offset_x.emit_changed("speaker_offset_x", 12.0)
	main_card.editors.speaker_image.emit_changed("speaker_image", load("res://icon.svg"))
	main_card.editors.window_image.emit_changed("window_image", load("res://icon.svg"))
	main_card.editors.speaker_text_visible.emit_changed("speaker_text_visible", false)
	main_card.editors.window_rect_visible.emit_changed("window_rect_visible", false)
	await settle()
	var appearance = block.get_object(4).get_node("VP/DrawRoot").get_child(0)
	check(appearance.body.horizontal_alignment == HORIZONTAL_ALIGNMENT_CENTER and appearance.get_node("Window/Speaker").position.x > 40.0, "Inspector alignment and offset must update the speaker anchor")
	check(appearance.get_node("Window/SpeakerImage").texture != null and not appearance.get_node("Window/Speaker").visible, "Inspector must support image-only speakers")
	check(appearance.get_node("Window/Image").texture != null and not appearance.get_node("Window/Bg").visible, "Inspector must support image-only windows")
	main_card.editors.speaker_text_visible.emit_changed("speaker_text_visible", true)
	main_card.editors.window_rect_visible.emit_changed("window_rect_visible", true)
	main_card.editors.speaker_image.emit_changed("speaker_image", null)
	main_card.editors.window_image.emit_changed("window_image", null)
	await settle()
	check(main_card.editors.has("obj_pos_x") and main_card.editors.has("slide_enabled") and main_card.editors.has("quake_enabled"), "Main text Inspector must expose Transform, Tween and Shake")
	main_card.editors.obj_pos_x.emit_changed("obj_pos_x", 50.0)
	main_card.editors.slide_enabled.emit_changed("slide_enabled", true)
	# Isolate this duration check from effects the user may have enabled in the demo.
	main_card.editors.quake_enabled.emit_changed("quake_enabled", false)
	main_card.editors.fade_enabled.emit_changed("fade_enabled", false)
	main_card.editors.slide_duration.emit_changed("slide_duration", 3.0)
	await settle()
	var main_display = block.get_object(4).get_node("VP/DrawRoot").get_child(0)
	check(main_display.window.position == block.objects[4].window_position and main_display.text_root.position.x > main_display.window.position.x, "Inspector text placement must preserve window placement")
	check(is_equal_approx(block.objects[4].animation_duration(), 3.0), "Main text Tween duration must reach the timeline")
	var card = list.cards[0]
	check(card.editors.has("offset") and card.editors.has("obj_scale"), "Components must expose native property editors")
	var original: float = block.objects[0].offset
	card.editors.offset.emit_changed("offset", 1.23)
	await settle()
	check(is_equal_approx(block.objects[0].offset, 1.2), "Component offset edits must snap to tenths")
	check(list.cards[0] == card, "Property edits must preserve component controls and focus")
	var history: UndoRedo = panel.history.get_history_undo_redo(panel.history.get_object_history_id(block))
	history.undo()
	await settle()
	check(is_equal_approx(block.objects[0].offset, original), "Component edits must use scene Undo")
	history.redo()
	await settle()
	check(is_equal_approx(block.objects[0].offset, 1.2), "Component edits must support Redo")
	card.editors.display_name.emit_changed("display_name", "Inspector test")
	await settle()
	check(Inside.header(card).text.contains("Inspector test"), "Component title must follow its object name")
	var initial_count: int = block.objects.size()
	list._kind.selected = 1
	list._add()
	await settle()
	check(block.objects.size() == initial_count + 1 and list.cards.size() == initial_count + 1, "Inspector Add must append a component")
	var added = list.cards[initial_count]
	check(added.editors.has("image") and not added.editors.has("text"), "Image component must show image settings")
	added.editors.kind.emit_changed("kind", "sub_text")
	await settle()
	check(added.editors.has("text") and not added.editors.has("image"), "Changing kind must refresh visible fields")
	added.editors.font_color.emit_changed("font_color", Color.CORAL)
	await settle()
	check(block.objects[initial_count].font_color == Color.CORAL, "Native color editors must update settings")
	list._remove(initial_count)
	await settle()
	check(block.objects.size() == initial_count and list.cards.size() == initial_count, "Inspector Remove must remove its component")
	history.undo()
	await settle()
	check(block.objects.size() == initial_count + 1 and list.cards.size() == initial_count + 1, "Undo must restore removed components")
	list._remove(initial_count)
	await settle()
	panel.select_entry(2)
	await settle()
	check(EditorInterface.get_inspector().get_edited_object() == block, "Timeline selection must keep Block in the Inspector")
	list = find_panel(EditorInterface.get_inspector(), "res://addons/novelica_block/InspectorObjects.gd")
	check(list.cards[2]._body.visible, "Timeline selection must expand the selected component")

func _run() -> void:
	await settle(40)
	EditorInterface.open_scene_from_path("res://Examples/BlockDemo.tscn")
	await settle(20)
	var block = EditorInterface.get_edited_scene_root()
	check(block != null and block.has_method("play"), "Block demo must open in the actual editor")
	if block == null or not block.has_method("play"):
		get_tree().quit(1)
		return
	EditorInterface.edit_node(block)
	await settle(10)
	var panel = find_panel(EditorInterface.get_base_control())
	check(panel != null and panel.block == block, "Selecting a Block must bind the editor timeline")
	if panel == null or panel.block != block:
		get_tree().quit(1)
		return
	check(block.get_node("Objects").owner == null, "Editor preview objects must not be saved into the scene")
	await check_asset_pickers(block, panel)
	await check_character_pickers(block, panel)
	await check_components(block, panel)
	panel.select_entry(0)
	panel._offset.value = 0.8
	await settle()
	check(is_equal_approx(block.objects[0].offset, 0.8), "Timeline numeric editing must update the Resource")
	block.objects[0].offset = 0.4
	await settle()
	check(is_equal_approx(panel._offset.value, 0.4), "Resource/Inspector changes must update the timeline numeric field")
	var canvas = panel.canvas
	var press := InputEventMouseButton.new()
	press.button_index = MOUSE_BUTTON_LEFT
	press.pressed = true
	press.position = Vector2(canvas.LEFT + 0.4 * canvas.pixels_per_second + 5, canvas.TOP + canvas.ROW + 20) * canvas.display_scale()
	canvas._gui_input(press)
	var motion := InputEventMouseMotion.new()
	motion.position = press.position + Vector2(0.3 * canvas.pixels_per_second, 0) * canvas.display_scale()
	canvas._gui_input(motion)
	var release := InputEventMouseButton.new()
	release.button_index = MOUSE_BUTTON_LEFT
	release.position = motion.position
	canvas._gui_input(release)
	await settle()
	check(is_equal_approx(block.objects[0].offset, 0.7) and is_equal_approx(panel._offset.value, 0.7), "Dragging a bar must snap to tenths and update the same offset")
	var history: UndoRedo = panel.history.get_history_undo_redo(panel.history.get_object_history_id(block))
	history.undo()
	await settle()
	check(is_equal_approx(block.objects[0].offset, 0.4), "Undo must restore the previous drag offset")
	history.redo()
	await settle()
	check(is_equal_approx(block.objects[0].offset, 0.7), "Redo must restore the dragged offset")
	panel._layer.value = -50
	await settle()
	check(block.get_node("Objects").get_child(0) == block.get_object(0), "Layer edit must reorder the actual preview")
	block.objects[0].fade_duration = 2.5
	await settle()
	check(is_equal_approx(panel.canvas.block.objects[0].animation_duration(), 2.5), "Effect time changes must reach the timeline")
	var initial_count: int = block.objects.size()
	panel._kind.selected = 1
	panel._add()
	await settle()
	check(block.objects.size() == initial_count + 1 and panel.selected == initial_count, "Add must create and select an editable entry")
	panel._remove_selected()
	await settle()
	check(block.objects.size() == initial_count, "Remove must delete only the selected entry")
	history.undo()
	await settle()
	check(block.objects.size() == initial_count + 1, "Undo must restore a removed entry")
	history.undo()
	await settle()
	check(block.objects.size() == initial_count, "Undo must remove the added entry")
	check(EditorInterface.save_scene() == OK, "Save isolated scene before preview")
	panel._play()
	await settle(3)
	check(block.playing, "Editor preview must start from the timeline")
	block.set_process(false)
	block.advance(5.0)
	check(block.playing and block.get_object(4).visible, "Editor preview must keep final output without completing the Block")
	panel._reset()
	check(not block.playing, "Reset must return to the layout preview")
	check(EditorInterface.save_scene() == OK, "Editor must save Block settings")
	var saved := FileAccess.get_file_as_string("res://Examples/BlockDemo.tscn")
	check(not saved.contains('name="Objects"') and not saved.contains('name="Output"'), "Saved scene must not contain generated preview nodes")
	if DisplayServer.get_name() != "headless":
		EditorInterface.edit_node(block)
		await settle(8)
		await RenderingServer.frame_post_draw
		EditorInterface.get_base_control().get_viewport().get_texture().get_image().save_png("/tmp/novelica-block-editor.png")
	print("Block editor checks: ", "PASS" if failures == 0 else "FAIL (%d)" % failures)
	get_tree().quit(0 if failures == 0 else 1)
