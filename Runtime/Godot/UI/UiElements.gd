@tool
extends RefCounted
# Turns the UI tree of Godot into the elements of UI.json and back. What only
# Godot knows stays in UI.tscn and is named in only_godot.
const UiFile = preload("res://Core/UI/UiFile.gd")
const GodotAssets = preload("res://Runtime/Godot/Text/GodotAssets.gd")
const Styles = preload("res://Runtime/Godot/UI/UiStyles.gd")
const Places = preload("res://Runtime/Godot/UI/UiPlaces.gd")
const Opacity = preload("res://Runtime/Godot/UI/Opacity.gd")
const Shown = preload("res://Runtime/Godot/UI/Shown.gd")
static var Legacy: Script = load("res://Runtime/Godot/UI/Legacy.gd")
const KIT := "res://Runtime/Godot/UI/Kit/"
const SCRIPTS := {"Choice": "Choice", "Press": "PressButton", "Slider": "SliderInput", "Toggle": "ToggleInput", "TextInput": "TextInput", "Gauge": "Gauge",
	"PlaybackButtons": "PlaybackButtons", "SpeedSlider": "SpeedSlider", "TextSpeedSlider": "TextSpeedSlider", "VolumeSlider": "VolumeSlider",
	"SettingToggle": "SettingToggle", "LanguageButtons": "LanguageButtons", "HideButton": "HideButton", "SkipButton": "SkipButton",
	"Button": "Button", "StartButton": "StartButton", "ContinueButton": "ContinueButton", "OpenScreenButton": "OpenScreenButton", "BackButton": "BackButton", "TitleButton": "TitleButton", "QuitButton": "QuitButton",
	"SegmentButton": "SegmentButton", "LinkButton": "LinkButton", "ResetSettingsButton": "ResetSettingsButton", "ImageButton": "ImageButton", "ClickMark": "ClickMark", "BookList": "BookList", "BookmarkList": "BookmarkList",
	"Panel": "Panel", "StoryPanel": "StoryPanel", "InputPanel": "InputPanel", "List": "List", "Dropdown": "Dropdown", "Form": "Form", "FreeMap": "FreeMap", "Toast": "Toast", "Effect": "Effect", "ScenePicker": "ScenePicker", "ValueText": "ValueText",
	"UiScaleSlider": "UiScaleSlider", "Gallery": "Gallery", "Encyclopedia": "Encyclopedia", "PageText": "PageText", "Slides": "Slides", "Log": "Log"}
# Settings which came later. They are only written when they have another value,
# so that the files of older works stay as they are.
const ADDED := {"Gauge.reveal": "None", "Gauge.reveal_seconds": 3.0, "TextInput.lines": 1, "SeekBar.number_place": "Knob", "SeekBar.picture_place": "Knob", "SeekBar.knob_zoom": 1.0, "SeekBar.grab_height": 96.0,
	"Slider.grab_height": 48.0, "SpeedSlider.grab_height": 48.0, "TextSpeedSlider.grab_height": 48.0, "VolumeSlider.grab_height": 48.0, "UiScaleSlider.grab_height": 48.0,
	"Gauge.reveal_sound": null, "SpeedSlider.icons": [], "SpeedSlider.hide_after": 0.0, "Form.confirm_text": "", "Form.yes_text": "はい", "Form.no_text": "修正する", "Form.sent_text": "", "Form.close_text": "OK",
	"Log.keep_speaker_space": false, "Log.hide_others": "Never", "Form.cancel_text": "", "Form.cancel_question": "", "Panel.close_after": 0.0, "ScenePicker.shown_text": "First", "ScenePicker.lines": 3, "InputPanel.paged": false, "InputPanel.missing_element": "",
	"SpeedSlider.knob_icon": false, "SpeedSlider.name_place": "Beside", "ClickMark.image_last": null, "ClickMark.place_at": "Node", "ClickMark.gap": 8.0, "ClickMark.pulse_from": 1.0, "ClickMark.pulse_to": 1.0,
	"Choice.start_open": false, "Press.start_open": false, "Slider.start_open": false, "Toggle.start_open": false, "TextInput.start_open": false, "Dropdown.start_open": false, "Form.start_open": false, "ScenePicker.start_open": false, "FreeMap.start_open": false, "InputPanel.start_open": false}
# The same for a setting which many elements have.
const ADDED_TO_ALL := {"press_sound": null, "answer_name": "", "required": true, "enabled": true, "question": ""}
# Elements of the kit which hold others.
const HOLDERS := ["Panel", "StoryPanel", "InputPanel", "List", "Effect"]
const UiItem = preload("res://Runtime/Godot/UI/Data/UiItem.gd")
const Links = preload("res://Runtime/Godot/UI/Links.gd")
const GrabSlider = preload("res://Runtime/Godot/UI/GrabSlider.gd")
# Written in another place, or only for scenes of ui_version 1.
const APART := ["area", "changes", "events", "condition", "pauses_story"]
# The entries of a list in the settings.
const LISTS := {"pages": preload("res://Runtime/Godot/UI/Data/FormPage.gd"), "questions": preload("res://Runtime/Godot/UI/Data/FormQuestion.gd"), "spots": preload("res://Runtime/Godot/UI/Data/MapSpot.gd"),
	"pictures": preload("res://Runtime/Godot/Game/GalleryItem.gd"), "items": preload("res://Runtime/Godot/Game/EncyclopediaEntry.gd"), "parts": preload("res://Runtime/Godot/Game/PagePart.gd"), "slides": preload("res://Runtime/Godot/Game/Slide.gd")}
const CLASSES := {"Group": "Control", "Row": "HBoxContainer", "Column": "VBoxContainer", "Grid": "GridContainer", "Text": "Label", "Image": "TextureRect", "Box": "ColorRect"}
const SEEK_SETTINGS := {"follow_text_window": "follow_text_window", "text_window_label": "text_window_label", "height": "seek_bar_height", "design": "seek_bar_design", "preview": "seek_preview", "preview_width": "seek_preview_width", "number_place": "seek_number_place", "picture_place": "seek_picture_place", "knob_zoom": "seek_knob_zoom", "grab_height": "seek_grab_height"}
# The words which such a setting of the seek bar may have.
const SEEK_WORDS := {"number_place": ["Knob", "Center"], "picture_place": ["Knob", "Top Left"]}
# Numbers of an enum, written as words.
const WORDS := {"Press.mode": ["Press", "Hold", "Repeat"], "Gauge.display": ["BarAndValue", "Bar", "Value"]}
# Marks the empty place of a custom part which this project does not have.
const CUSTOM := &"novelica_custom"
const ALIGNS := ["start", "center", "end", "stretch"]
const FITS := {"stretch": TextureRect.STRETCH_SCALE, "tile": TextureRect.STRETCH_TILE, "original": TextureRect.STRETCH_KEEP, "original_centered": TextureRect.STRETCH_KEEP_CENTERED,
	"contain_start": TextureRect.STRETCH_KEEP_ASPECT, "contain": TextureRect.STRETCH_KEEP_ASPECT_CENTERED, "cover": TextureRect.STRETCH_KEEP_ASPECT_COVERED}
# Part of the place, or only of interest while editing.
const COMMON := ["script", "layout_mode", "anchors_preset", "anchor_left", "anchor_top", "anchor_right", "anchor_bottom", "offset_left", "offset_top", "offset_right", "offset_bottom",
	"grow_horizontal", "grow_vertical", "custom_minimum_size", "visible", "mouse_filter", "unique_name_in_owner", "editor_description", "metadata/_edit_lock_", "metadata/_edit_group_", "metadata/_edit_use_anchors_", "metadata/novelica_from", "metadata/_is_shown", "metadata/novelica_opacity",
	"rotation", "scale", "pivot_offset", "pivot_offset_ratio"]
const LABEL_OVERRIDES := {"theme_override_fonts/font": "font", "theme_override_font_sizes/font_size": "font_size", "theme_override_colors/font_color": "color",
	"theme_override_constants/outline_size": "outline", "theme_override_colors/font_outline_color": "outline_color"}
# Types whose look is that of a Label of Godot.
const LABELS := ["Text", "ValueText"]

var error := ""
var only_godot := PackedStringArray()

static func type_of(node: Node) -> String:
	if node.has_meta(CUSTOM): return "Custom"
	var script: Script = node.get_script()
	# The running game gives the seek bar a larger place for presses.
	if script == null or script == GrabSlider:
		if node.name == UiFile.SEEK_BAR and node is HSlider: return "SeekBar"
		var found: Variant = CLASSES.find_key(node.get_class())
		return found if found != null else "Custom"
	var file := script.resource_path
	if not file.begins_with(KIT): return "Custom"
	var type: Variant = SCRIPTS.find_key(file.get_file().get_basename())
	return type if type != null else "Custom"

static func is_added(type: String, key: String) -> bool: return ADDED_TO_ALL.has(key) or ADDED.has("%s.%s" % [type, key])
static func usual(type: String, key: String) -> Variant: return ADDED_TO_ALL.get(key, ADDED.get("%s.%s" % [type, key]))

# ui: the UILayer.
func export_elements(ui: Node) -> Array:
	error = ""
	only_godot.clear()
	for child in ui.get_children():
		if child.name != "Root": only_godot.append(str(child.name))
	var root: Node = ui.get_node_or_null("Root")
	return _children(root, ui, "") if root != null else []

func _children(parent: Node, ui: Node, path: String) -> Array:
	var result := []
	for child in parent.get_children():
		var place := path + str(child.name)
		# A node of Godot may bring some of its own.
		if place.contains("@"): continue
		if child is Control: result.append(_element(child, ui, place))
		else: only_godot.append(place)
	return result

func _element(node: Control, ui: Node, path: String) -> Dictionary:
	var type := type_of(node)
	var result := {"name": str(node.name), "type": type}
	# The seek bar moves with the text window by itself.
	if not node.get_parent() is Container and not (type == "SeekBar" and ui.follow_text_window):
		result.place = Places.write(node)
	if node.custom_minimum_size != Vector2.ZERO: result.min_size = [node.custom_minimum_size.x, node.custom_minimum_size.y]
	if Shown.key_of(node).is_empty() and not Shown.authored(node): result.visible = false
	if Opacity.of(node) != Opacity.FULL: result.opacity = Opacity.of(node)
	if type == "Custom": only_godot.append(path)
	elif SCRIPTS.has(type): _export_kit(node, type, result, path)
	else: _export_basic(node, ui, type, result, path)
	var changes := _changes_of(node, type, ui)
	if not changes.is_empty(): result.changes = changes
	if not SCRIPTS.has(type) or type in HOLDERS:
		var children := _children(node, ui, path + "/")
		if not children.is_empty(): result.children = children
	elif node.get_child_count() > 0: only_godot.append(path + "/" + str(node.get_child(0).name))
	return result

# What an element has otherwise than its style.
static func _changes_of(node: Control, type: String, ui: Node) -> Dictionary:
	if type == "SeekBar": return ui.seek_bar_changes
	return node.changes if SCRIPTS.has(type) and "changes" in node else {}

static func _fields(node: Object) -> Array:
	return node.get_property_list().filter(func(p): return p.usage & PROPERTY_USAGE_STORAGE and p.usage & PROPERTY_USAGE_SCRIPT_VARIABLE and p.name != "fits_node")

func _export_kit(node: Control, type: String, result: Dictionary, path: String) -> void:
	var settings := {}
	for p in _fields(node):
		if p.name in APART: continue
		if is_added(type, p.name) and usual(type, p.name) == node.get(p.name): continue
		settings[p.name] = _write(node.get(p.name), "%s.%s" % [type, p.name], path)
	var known := _fields(node).map(func(p): return p.name)
	if type in LABELS: known.append_array(_export_label(node, settings, path))
	result.settings = settings
	var events := export_events(node, path)
	if not events.is_empty(): result.events = events
	_extras(node, known, path)

# Writes the look of a Label into settings, and returns the properties it stands for.
func _export_label(node: Label, settings: Dictionary, path: String) -> Array:
	settings.align = [ALIGNS[node.horizontal_alignment], ALIGNS[node.vertical_alignment]]
	settings.wrap = node.autowrap_mode != TextServer.AUTOWRAP_OFF
	for key in LABEL_OVERRIDES:
		if node.get(key) == null: continue
		settings[LABEL_OVERRIDES[key]] = node.get(key) / float(Styles.OUTLINE_UNIT) if LABEL_OVERRIDES[key] == "outline" else _write(node.get(key), "", path)
	var known := ["text", "horizontal_alignment", "vertical_alignment"] + LABEL_OVERRIDES.keys()
	if node.autowrap_mode in [TextServer.AUTOWRAP_OFF, TextServer.AUTOWRAP_WORD_SMART]: known.append("autowrap_mode")
	return known

# What a node tells, with paths from the root.
func export_events(node: Node, path: String) -> Dictionary:
	if not "events" in node: return {}
	for item in Links.calls(node.events): only_godot.append("%s (%s)" % [path if path not in ["", Links.ABOVE] else str(node.name), item])
	return Links.plain(node.events, path, func(picture): return _write(picture, "", path) if picture != null else "")

func apply_events(node: Node, path: String, events: Dictionary) -> void:
	if Links.Core.same(export_events(node, path), events): return
	node.events = Links.native(events, path, func(place): return _read(place, TYPE_OBJECT, path + ": image") if not place.is_empty() else null, node.events)

func _export_basic(node: Control, ui: Node, type: String, result: Dictionary, path: String) -> void:
	var settings := {}
	var known := []
	match type:
		"SeekBar":
			for key in SEEK_SETTINGS:
				var value: Variant = ui.get(SEEK_SETTINGS[key])
				if not is_added("SeekBar", key) or usual("SeekBar", key) != value: settings[key] = value
			known = ["max_value", "min_value", "step", "value", "editable", "tooltip_text"]
			if ui._styled: known.append_array(["theme", "theme_type_variation"])
		"Text":
			settings.text = node.text
			known = _export_label(node, settings, path)
		"Image":
			settings.image = _write(node.texture, "", path)
			settings.fit = FITS.find_key(node.stretch_mode)
			known = ["texture", "stretch_mode", "expand_mode"]
		"Box":
			settings.color = _write(node.color, "", path)
			known = ["color"]
		"Row", "Column":
			settings.gap = node.get_theme_constant("separation")
			settings.align = ALIGNS[node.alignment]
			known = ["theme_override_constants/separation", "alignment"]
		"Grid":
			settings.columns = node.columns
			settings.gap = [node.get_theme_constant("h_separation"), node.get_theme_constant("v_separation")]
			known = ["columns", "theme_override_constants/h_separation", "theme_override_constants/v_separation"]
	if type != "SeekBar": settings.blocks_clicks = node.mouse_filter == Control.MOUSE_FILTER_STOP
	result.settings = settings
	_extras(node, known, path)

# Anything set on the node which UI.json has no word for.
func _extras(node: Control, known: Array, path: String) -> void:
	for p in node.get_property_list():
		if not p.usage & PROPERTY_USAGE_STORAGE or p.name in COMMON or p.name in known or p.name == "fits_node" or p.name == "modulate" and Opacity.is_all(node): continue
		var value: Variant = node.get(p.name)
		if value == null or value == ClassDB.class_get_property_default_value(node.get_class(), p.name): continue
		only_godot.append("%s (%s)" % [path, p.name])

func _write(value: Variant, key: String, path: String) -> Variant:
	if WORDS.has(key): return WORDS[key][value]
	if value is Vector2: return [snappedf(value.x, 0.0001), snappedf(value.y, 0.0001)]
	# An empty place keeps the others where they are.
	if value is Array and value.get_typed_class_name() == &"Texture2D": return value.map(func(item): return "" if item == null else _write(item, "", path))
	if value is Array: return value.filter(func(item): return item != null).map(func(item): return _entry(item, path))
	if value is Color: return "#" + value.to_html()
	if value is PackedStringArray: return Array(value)
	if value is Resource:
		if value.resource_path.is_empty() or "::" in value.resource_path:
			only_godot.append("%s (%s)" % [path, value.get_class()])
			return null
		return GodotAssets.stored_path(value.resource_path)
	return value

# One entry of a list, without what nobody has changed.
func _entry(item: Resource, path: String) -> Dictionary:
	var usual: Resource = item.get_script().new()
	var result := {}
	for p in _fields(item):
		if p.name == "actions": continue
		var value: Variant = item.get(p.name)
		if value is Array and value.is_empty() or not value is Array and value == usual.get(p.name): continue
		result[p.name] = _write(value, "", path)
	return result

# The same for the elements of a screen, which lie directly below root.
func export_screen(root: Node) -> Array:
	error = ""
	only_godot.clear()
	return _children(root, null, "")

func build(root: Node, elements: Array) -> bool:
	error = ""
	_arrange(root, plain(elements), null, "")
	return error.is_empty()

# As the numbers of a file, so that two versions can be compared.
static func plain(elements: Array) -> Array:
	return JSON.parse_string(JSON.stringify(elements, "", false))

# Makes the tree agree with UI.json. A tree which already does is not touched.
func apply(ui: Node, text: String) -> bool:
	error = ""
	var file := UiFile.new()
	var wanted := file.read(text)
	if not file.error.is_empty(): _fail(file.error)
	else:
		Legacy.upgrade(ui.get_node("Root"), ui, false)
		if plain(export_elements(ui)) != plain(wanted): _arrange(ui.get_node("Root"), plain(wanted), ui, "")
		apply_events(ui, Links.ABOVE, file.events)
	return error.is_empty()

func _fail(message: String) -> void:
	if error.is_empty(): error = message

func _arrange(parent: Node, elements: Array, ui: Node, path: String) -> void:
	var names := elements.map(func(item): return item.name)
	for child in parent.get_children():
		if child is Control and str(child.name) not in names:
			parent.remove_child(child)
			child.free()
	for i in elements.size():
		var item: Dictionary = elements[i]
		var place: String = path + item.name
		var node: Node = parent.get_node_or_null(NodePath(item.name))
		if node != null and type_of(node) != item.type:
			parent.remove_child(node)
			node.free()
			node = null
		if node == null:
			node = _create(item.type)
			node.name = item.name
			parent.add_child(node)
		parent.move_child(node, i)
		_apply(node, item, ui, place)
		if not error.is_empty(): return
		if not SCRIPTS.has(item.type) or item.type in HOLDERS: _arrange(node, item.get("children", []), ui, place + "/")

func _create(type: String) -> Control:
	if SCRIPTS.has(type):
		var result: Control = load(KIT + SCRIPTS[type] + ".gd").new()
		# Only what an author adds by hand begins with the size of its design.
		if "sizing" in result: result.sizing = result.sizing
		return result
	if type == "SeekBar": return HSlider.new()
	# The place of a custom part stays, so that UI Controls still find it.
	var node: Control = ClassDB.instantiate(CLASSES.get(type, "Control"))
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if type == "Custom": node.set_meta(CUSTOM, true)
	return node

func _apply(node: Control, item: Dictionary, ui: Node, path: String) -> void:
	var now: Dictionary = plain([_element(node, ui, path)])[0]
	if item.has("place") and item.place != now.get("place"):
		Places.read(node, item.place)
	if item.get("min_size", [0.0, 0.0]) != now.get("min_size", [0.0, 0.0]):
		var least: Array = item.get("min_size", [0, 0])
		node.custom_minimum_size = Vector2(least[0], least[1])
	if item.get("visible", true) != now.get("visible", true): Shown.author(node, item.get("visible", true))
	if item.get("opacity", Opacity.FULL) != now.get("opacity", Opacity.FULL): Opacity.put(node, item.get("opacity", Opacity.FULL))
	if item.type == "Custom": return
	var settings: Dictionary = item.get("settings", {})
	var before: Dictionary = now.get("settings", {})
	for key in settings:
		if not before.has(key) and not is_added(item.type, key) and not (item.type in LABELS and key in LABEL_OVERRIDES.values()): _fail("%s: unknown setting %s" % [path, key]); return
		if settings[key] == before.get(key): continue
		if item.type in LABELS and key in LABEL_OVERRIDES.values() + ["align", "wrap"]: _set_basic(node, ui, "Text", key, settings[key], path)
		elif SCRIPTS.has(item.type): _set_kit(node, item.type, key, settings[key], path)
		else: _set_basic(node, ui, item.type, key, settings[key], path)
	if item.get("changes", {}) != now.get("changes", {}):
		if item.type == "SeekBar": ui.seek_bar_changes = item.get("changes", {})
		else: node.changes = item.get("changes", {})
	if item.type == "SeekBar":
		for key in SEEK_SETTINGS:
			if is_added("SeekBar", key) and not settings.has(key) and ui.get(SEEK_SETTINGS[key]) != usual("SeekBar", key): ui.set(SEEK_SETTINGS[key], usual("SeekBar", key))
	if not SCRIPTS.has(item.type): return
	for key in before:
		if not is_added(item.type, key) or settings.has(key): continue
		var value: Variant = usual(item.type, key)
		if value is Array: _set_pictures(node, key, value, path)
		else: node.set(key, value)
	apply_events(node, path, item.get("events", {}))

func _set_kit(node: Control, type: String, key: String, value: Variant, path: String) -> void:
	var known := _fields(node).filter(func(p): return p.name == key)
	if known.is_empty(): _fail("%s: unknown setting %s" % [path, key]); return
	var property: Dictionary = known[0]
	var word := "%s.%s" % [type, key]
	if WORDS.has(word):
		if value not in WORDS[word]: _fail("%s: %s must be one of %s" % [path, key, ", ".join(WORDS[word])]); return
		node.set(key, WORDS[word].find(value))
		return
	if property.hint == PROPERTY_HINT_ENUM and property.type == TYPE_STRING and value not in Array(property.hint_string.split(",")):
		_fail("%s: %s must be one of %s" % [path, key, property.hint_string]); return
	if property.type == TYPE_ARRAY and LISTS.has(key):
		var typed: Array = node.get(key).duplicate()
		typed.assign(_items(value, key, path))
		if error.is_empty(): node.set(key, typed)
		return
	if property.type == TYPE_ARRAY:
		_set_pictures(node, key, value, path)
		return
	var next: Variant = _read(value, property.type, "%s: %s" % [path, key])
	if error.is_empty() and key == "design" and (next < (0 if node.can_be_none() else 1) or next > node.design_count()): _fail("%s: design must be 1 to %d" % [path, node.design_count()])
	if error.is_empty(): node.set(key, next)

func _set_pictures(node: Control, key: String, value: Variant, path: String) -> void:
	var where := "%s: %s" % [path, key]
	if not value is Array: _fail(where + " must be a list"); return
	var pictures: Array[Texture2D] = []
	for item in value: pictures.append(_read(item, TYPE_OBJECT, where) as Texture2D if not str(item).is_empty() else null)
	if error.is_empty(): node.set(key, pictures)

# Entries of a list in the settings, as resources.
func _items(value: Variant, key: String, path: String) -> Array:
	var where := "%s: %s" % [path, key]
	if not value is Array: _fail(where + " must be a list"); return []
	return range(value.size()).map(func(i):
		var result: Resource = LISTS[key].new()
		if not value[i] is Dictionary: _fail(where + ": an entry must be an object"); return result
		for name in value[i]:
			var here := "%s/%d/%s" % [where, i, name]
			var known := _fields(result).filter(func(p): return p.name == name)
			if known.is_empty(): _fail(here + ": unknown setting"); return result
			if known[0].hint == PROPERTY_HINT_ENUM and known[0].type == TYPE_STRING and value[i][name] not in Array(known[0].hint_string.split(",")): _fail("%s must be one of %s" % [here, known[0].hint_string]); return result
			if known[0].type == TYPE_ARRAY:
				var typed: Array = result.get(name)
				typed.assign(_items(value[i][name], name, path))
				result.set(name, typed)
			else:
				var read: Variant = _read(value[i][name], known[0].type, here)
				if error.is_empty(): result.set(name, read)
		return result)

func _set_basic(node: Control, ui: Node, type: String, key: String, value: Variant, path: String) -> void:
	var where := "%s: %s" % [path, key]
	if key == "blocks_clicks":
		if value is bool: node.mouse_filter = Control.MOUSE_FILTER_STOP if value else Control.MOUSE_FILTER_IGNORE
		else: _fail(where + " must be true or false")
		return
	match type:
		"SeekBar":
			var next: Variant = _read(value, typeof(ui.get(SEEK_SETTINGS[key])), where)
			if error.is_empty() and SEEK_WORDS.has(key) and next not in SEEK_WORDS[key]: _fail(where + " must be one of " + ", ".join(SEEK_WORDS[key]))
			if error.is_empty(): ui.set(SEEK_SETTINGS[key], next)
		"Text":
			match key:
				"text": node.text = str(value)
				"wrap": node.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART if value else TextServer.AUTOWRAP_OFF
				"align":
					if not value is Array or value.size() != 2 or value[0] not in ALIGNS or value[1] not in ALIGNS: _fail(where + " needs 2 of " + ", ".join(ALIGNS)); return
					node.horizontal_alignment = ALIGNS.find(value[0])
					node.vertical_alignment = ALIGNS.find(value[1])
				_:
					var next: Variant = _read(value, {"font": TYPE_OBJECT, "font_size": TYPE_INT, "color": TYPE_COLOR, "outline": TYPE_FLOAT, "outline_color": TYPE_COLOR}[key], where)
					if key == "outline" and error.is_empty(): next = roundi(maxf(0.0, next) * Styles.OUTLINE_UNIT)
					if error.is_empty(): node.set(LABEL_OVERRIDES.find_key(key), next)
		"Image":
			if key == "fit":
				if not FITS.has(value): _fail(where + " must be one of " + ", ".join(FITS.keys())); return
				node.stretch_mode = FITS[value]
				node.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			else: node.texture = _read(value, TYPE_OBJECT, where)
		"Box": node.color = _read(value, TYPE_COLOR, where) if value is String else node.color
		_:
			if key == "columns" and value is float: node.columns = maxi(1, int(value))
			elif key == "align" and value in ALIGNS: node.alignment = mini(2, ALIGNS.find(value))
			elif key == "gap" and value is float and type != "Grid": node.add_theme_constant_override("separation", int(value))
			elif key == "gap" and value is Array and value.size() == 2 and type == "Grid":
				node.add_theme_constant_override("h_separation", int(value[0]))
				node.add_theme_constant_override("v_separation", int(value[1]))
			else: _fail(where + " is not valid")

func _read(value: Variant, type: int, where: String) -> Variant:
	match type:
		TYPE_BOOL:
			if value is bool: return value
		TYPE_STRING:
			if value is String: return value
		TYPE_INT:
			if value is float and value == floorf(value): return int(value)
		TYPE_FLOAT:
			if value is float or value is int: return float(value)
		TYPE_VECTOR2:
			if value is Array and value.size() == 2 and value.all(func(item): return item is float or item is int): return Vector2(value[0], value[1])
		TYPE_COLOR:
			if value is String and value.is_valid_html_color(): return Color.html(value)
			_fail(where + " must be a color such as #ffcc00")
			return Color.WHITE
		TYPE_PACKED_STRING_ARRAY:
			if value is Array and value.all(func(item): return item is String): return PackedStringArray(value)
		TYPE_OBJECT:
			if value == null: return null
			if value is String:
				var path := GodotAssets.runtime_path(value)
				if path.begins_with(GodotAssets.ROOT) and ResourceLoader.exists(path): return load(path)
				_fail("%s: Missing asset: %s" % [where, path])
				return null
	_fail(where + " is not valid")
	return null
