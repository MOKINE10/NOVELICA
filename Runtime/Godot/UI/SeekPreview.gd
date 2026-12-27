extends PanelContainer
# Shown at the knob of the seek bar while it is dragged.
# An internal child: neither saved nor offered as a UI Control target.
const Model = preload("res://Core/UI/SeekPreview.gd")
const LayoutData = preload("res://Runtime/Godot/Display/LayoutData.gd")
const Pictures = preload("res://Runtime/Godot/UI/SeekPictures.gd")
const Styles = preload("res://Runtime/Godot/UI/UiStyles.gd")
const PartBox = preload("res://Runtime/Godot/UI/Kit/PartBox.gd")
const GAP := 12.0
# Numbers follow the pointer at once, pictures when it rests for a moment.
const REST := 0.06

var pictures: Pictures
# The large number in the middle, a neighbour of this node.
var center_number := Label.new()
# The number alone at the knob, also a neighbour.
var tag := PanelContainer.new()
var _tag_text := Label.new()
var number_place := Model.KNOB
# A knob which has grown needs more room.
var knob_zoom := 1.0
var picture_place := Model.KNOB
var _column := PartBox.new()
var _picture := TextureRect.new()
var _picture_frame := PanelContainer.new()
var _text := Label.new()
var _chapter := Label.new()
var _frame := {}
var _tick := -1
var _rested := 0.0

func _init() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	hide()
	center_number.mouse_filter = MOUSE_FILTER_IGNORE
	center_number.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	center_number.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	center_number.hide()
	tag.mouse_filter = MOUSE_FILTER_IGNORE
	tag.hide()
	tag.add_child(_tag_text)
	add_child(_column)
	_picture.mouse_filter = MOUSE_FILTER_IGNORE
	_picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_picture_frame.mouse_filter = MOUSE_FILTER_IGNORE
	_picture_frame.add_child(_picture)
	_column.add_child(_picture_frame)
	for label in [_text, _chapter, _tag_text]:
		label.mouse_filter = MOUSE_FILTER_IGNORE
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		if label != _tag_text: _column.add_child(label)
	# Long chapter names wrap at the width of the picture.
	_chapter.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

func _ready() -> void:
	Styles.store().changed.connect(func(): if Styles.concerns(_design()): refresh())
	refresh()

func _notification(what: int) -> void:
	if what == NOTIFICATION_THEME_CHANGED and is_node_ready(): refresh()

func _layer() -> Node:
	var layer := get_parent()
	while layer != null and not "seek_bar_design" in layer: layer = layer.get_parent()
	return layer

func _design() -> String:
	var layer := _layer()
	return "SeekBar%d" % (layer.seek_bar_design if layer != null else 1)

func refresh() -> void:
	var layer := _layer()
	var styles: Styles = layer.seek_style() if layer != null else Styles.of(self)
	_frame = styles.design(_design())
	_column.rules = _frame.preview
	for item in [[_picture_frame, "picture"], [_text, "number"], [_chapter, "chapter"]]: item[0].set_meta(PartBox.PART, item[1])
	if _frame.frame.get("hidden", false) or styles.look(_design(), "frame").is_empty(): _picture_frame.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	else:
		_picture_frame.remove_theme_stylebox_override("panel")
		styles.dress(_picture_frame, _frame.frame.drawn, get_parent())
	center_number.text = ""
	for item in [[self, "preview"], [_text, "number"], [_chapter, "chapter"], [tag, "preview"], [_tag_text, "number"], [center_number, "center_number"]]:
		styles.dress(item[0], _frame[item[1]].drawn, get_parent())

func is_shown() -> bool: return _tick >= 0 or tag.visible or center_number.visible

func close() -> void:
	hide()
	center_number.hide()
	tag.hide()
	_tick = -1
	if pictures != null: pictures.want([])

# Also prepares the neighbours, which the knob reaches next.
func show_at(bar: HSlider, tick: int, book: Node, width: float, delta: float) -> void:
	var section = book.get_current_section()
	if section == null or tick < 0:
		close()
		return
	if pictures == null:
		pictures = Pictures.new()
		add_child(pictures, false, INTERNAL_MODE_BACK)
	var opened := _tick < 0
	if opened: pictures.refresh(book)
	_rested = 0.0 if tick != _tick else _rested + delta
	_tick = tick
	var segments: Array = section.path_segments()
	var data := segments.map(func(segment): return {"chapter": segment.chapter, "label": segment.seek_label, "mode": segment.seek_preview})
	var positions: Array = section.routes.positions
	var info := Model.describe(data, positions, tick)
	_text.text = _number(info, book)
	_chapter.text = book.localized_seek_text(info.chapter)
	var centered := number_place == Model.CENTER
	var small: bool = not centered and not _frame.number.get("hidden", false)
	var apart := picture_place == Model.TOP_LEFT
	_text.visible = small and not apart
	_show_center(centered, _text.text, 1.0)
	_show_tag(small and apart, _text.text, 1.0, bar, tick, section)
	_chapter.visible = not info.chapter.is_empty() and not _frame.chapter.get("hidden", false)
	var frame := Pictures.frame(book, width)
	_chapter.custom_minimum_size.x = frame.x
	_picture.custom_minimum_size = Vector2(frame)
	var image: Texture2D = null
	var drawable := false
	if info.mode == Model.IMAGE:
		image = book.localized_asset(segments[info.index].seek_image) if segments[info.index].seek_image != null else null
	elif info.mode == Model.AUTO:
		image = pictures.picture(segments[info.index])
		drawable = pictures.can_draw(segments[info.index])
	# Keep the space while a picture is on its way.
	_picture.texture = image
	_picture_frame.visible = (image != null or drawable) and not _frame.picture.get("hidden", false)
	var wanted := []
	if _rested >= REST:
		for next in [tick, tick + 1, tick - 1]:
			var index: int = positions.find(next)
			if index >= 0 and data[index].mode == Model.AUTO: wanted.append(segments[index])
	pictures.want(wanted, frame)
	# Nothing to tell beside the number in the middle.
	visible = _text.visible or _chapter.visible or _picture_frame.visible
	reset_size()
	var corner: Array = _frame.preview.get("corner", [Model.MARGIN, Model.MARGIN])
	position = Vector2(corner[0], corner[1]) if apart else _at_knob(size, bar, tick, section)

# The number alone, just after the player has moved to a Segment.
func show_moved(bar: HSlider, tick: int, book: Node, strength: float) -> void:
	var section = book.get_current_section()
	if section == null: return
	var info := Model.describe(section.path_segments().map(func(segment): return {"chapter": "", "label": segment.seek_label, "mode": Model.NONE}), section.routes.positions, tick)
	var text := _number(info, book)
	if number_place == Model.CENTER: _show_center(true, text, strength)
	else: _show_tag(not _frame.number.get("hidden", false), text, strength, bar, tick, section)

func _number(info: Dictionary, book: Node) -> String:
	return book.localized_seek_text(info.text) if info.index >= 0 else info.text

func _at_knob(wanted: Vector2, bar: HSlider, tick: int, section: Node) -> Vector2:
	var knob := bar.get_theme_icon("grabber").get_width()
	var center := bar.position.x + Model.knob_center(tick, bar.size.x, knob, section.seek_count())
	return LayoutData.vector(Model.place([bar.position.x, bar.position.y, bar.size.x, bar.size.y], center,
		LayoutData.pair(wanted), LayoutData.pair(get_parent_area_size()), GAP + maxf(0.0, (knob * knob_zoom - maxf(knob, bar.size.y)) * 0.5)))

func _show_tag(wanted: bool, text: String, strength: float, bar: HSlider, tick: int, section: Node) -> void:
	tag.visible = wanted
	if not wanted: return
	tag.modulate.a = strength
	_tag_text.text = text
	tag.reset_size()
	tag.position = _at_knob(tag.size, bar, tick, section)

func _show_center(wanted: bool, text: String, strength: float) -> void:
	center_number.visible = wanted and not _frame.center_number.get("hidden", false)
	if not center_number.visible: return
	center_number.modulate.a = strength
	var area := get_parent_area_size()
	if center_number.text != text or center_number.size != area:
		center_number.text = text
		center_number.remove_theme_font_size_override("font_size")
		var usual := center_number.get_theme_font_size("font_size")
		var fitting := Model.fitting(usual, center_number.get_theme_font("font").get_string_size(center_number.text, HORIZONTAL_ALIGNMENT_LEFT, -1, usual).x, area.x)
		if fitting != usual: center_number.add_theme_font_size_override("font_size", fitting)
	center_number.position = Vector2.ZERO
	center_number.size = area
