@tool
extends RefCounted
# Shows one scene of the story under a slider, for a question of a form and for
# the Scene Picker.
#   view: {"scenes", "slider", "number", "picture", "text", "shown"} and, when the
#   chapter has a label of its own, "chapter".
#   "whole" shows all texts of the scene and not only the first.
#   host: the element, which keeps the pictures in _pictures.
const Pictures = preload("res://Runtime/Godot/UI/SeekPictures.gd")

static func show(host: Control, view: Dictionary, lines: int, least: Array) -> void:
	var index := int(view.slider.value) - 1
	view.number.text = str(index + 1)
	var own: bool = view.has("chapter")
	if index >= view.scenes.size():
		if not Engine.is_editor_hint(): return
		if own: view.chapter.text = "章の名前"
		view.text.text = "場面の最初の文章" if own else "章の名前\n場面の最初の文章"
		return
	var info: Dictionary = host._find_book().describe_segment(view.scenes[index], view.get("whole", false))
	if own: view.chapter.text = info.chapter
	view.text.text = info.text if own else "\n".join([info.chapter, info.text].filter(func(text): return not text.is_empty()))
	view.shown = index
	draw(host, view, lines, least)

# The pictures are drawn one after another, so they come a little later.
# lines: for which room is kept. least: the smallest size of the picture.
static func draw(host: Control, view: Dictionary, lines: int, least: Array) -> void:
	# The room for every text is kept, so that nothing moves with the slider.
	var height: float = view.text.get_line_height() * lines
	if view.text.custom_minimum_size.y < height: view.text.custom_minimum_size.y = height
	if view.shown < 0: return
	var book: Node = host._find_book()
	var segment: Node = view.scenes[view.shown]
	if book == null or not is_instance_valid(segment): return
	if segment.seek_preview == "Image":
		view.picture.texture = book.localized_asset(segment.seek_image) if segment.seek_image != null else null
		return
	if segment.seek_preview == "None":
		view.picture.texture = null
		return
	if host._pictures == null:
		host._pictures = Pictures.new()
		host.add_child(host._pictures, false, Node.INTERNAL_MODE_BACK)
		host._pictures.refresh(book)
	view.picture.texture = host._pictures.picture(segment)
	if view.picture.texture != null: return
	var area: Vector2 = book.size.max(Vector2.ONE)
	host._pictures.want([segment], Pictures.frame(book, maxf(160.0, least[1] * area.x / area.y)))
