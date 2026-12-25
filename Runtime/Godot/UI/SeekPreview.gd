extends PanelContainer
# Shown at the knob of the seek bar while it is dragged or pointed at.
# An internal child: neither saved nor offered as a UI Control target.
const Model = preload("res://Core/UI/SeekPreview.gd")
const LayoutData = preload("res://Runtime/Godot/Display/LayoutData.gd")
const Pictures = preload("res://Runtime/Godot/UI/SeekPictures.gd")
const DEFAULT_THEME = preload("res://Runtime/Godot/UI/Kit/InputTheme.tres")
const GAP := 12.0
# Numbers follow the pointer at once, pictures when it rests for a moment.
const REST := 0.06

var pictures: Pictures
var _picture := TextureRect.new()
var _text := Label.new()
var _chapter := Label.new()
var _tick := -1
var _rested := 0.0

func _init() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	theme_type_variation = &"SeekPreview"
	hide()
	var column := VBoxContainer.new()
	column.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(column)
	_picture.mouse_filter = MOUSE_FILTER_IGNORE
	_picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	column.add_child(_picture)
	for label in [_text, _chapter]:
		label.mouse_filter = MOUSE_FILTER_IGNORE
		label.theme_type_variation = &"SeekPreviewLabel"
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		column.add_child(label)
	# Long chapter names wrap at the width of the picture.
	_chapter.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

func _ready() -> void: _update_theme()

func _notification(what: int) -> void:
	if what == NOTIFICATION_THEME_CHANGED and is_node_ready(): _update_theme()

func _update_theme() -> void:
	var next: Theme = null if get_parent().has_theme_stylebox("panel", &"SeekPreview") else DEFAULT_THEME
	if theme != next: theme = next

func close() -> void:
	hide()
	_tick = -1
	if pictures != null: pictures.want([])

# ahead: also prepare the neighbours, which the pointer reaches next.
func show_at(bar: HSlider, tick: int, book: Node, width: float, ahead: bool, delta: float) -> void:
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
	_text.text = book.localized_seek_text(info.text) if info.index >= 0 else info.text
	_chapter.text = book.localized_seek_text(info.chapter)
	_chapter.visible = not info.chapter.is_empty()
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
	_picture.visible = image != null or drawable
	var wanted := []
	if _rested >= REST:
		for next in ([tick, tick + 1, tick - 1] if ahead else [tick]):
			var index: int = positions.find(next)
			if index >= 0 and data[index].mode == Model.AUTO: wanted.append(segments[index])
	pictures.want(wanted, frame)
	show()
	reset_size()
	var knob := bar.get_theme_icon("grabber").get_width()
	var center := bar.position.x + Model.knob_center(tick, bar.size.x, knob, section.seek_count())
	position = LayoutData.vector(Model.place([bar.position.x, bar.position.y, bar.size.x, bar.size.y], center,
		LayoutData.pair(size), LayoutData.pair(get_parent_area_size()), GAP))
