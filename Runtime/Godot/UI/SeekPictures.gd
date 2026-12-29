@tool
extends Node
# Draws the first Block of a Segment in a small, separate view and remembers
# the picture. Nothing here plays, sounds or touches the running Book.
const Block = preload("res://Runtime/Godot/Block/Block.gd")
const Entry = preload("res://Runtime/Godot/Block/BlockEntry.gd")
const Stage = preload("res://Runtime/Godot/UI/SeekStage.gd")
# Drawn larger and halved, so that thin lines do not break up.
const DETAIL := 2
# Nested views report their size first and are drawn after that.
const FRAMES := 4
const LIMIT := 128

var _view: SubViewport
var _stage: Stage
var _pictures := {}
var _state := 0
var _wanted: Array = []
var _frame := Vector2i.ZERO
var _segment: Node
var _block: Block
var _loading: Array = []
# Shared layers of the characters stay loaded between two pictures.
var _loaded := {}
var _frames := 0

static func frame(book: Control, width: float) -> Vector2i:
	var area := book.size if book.size.x > 0.0 and book.size.y > 0.0 else Vector2(16, 9)
	return Vector2i(roundi(width), maxi(1, roundi(width * area.y / area.x)))

static func can_draw(segment: Node) -> bool:
	return segment != null and not segment.get_blocks().is_empty()

func picture(segment: Node) -> Texture2D:
	return _pictures.get(segment.get_instance_id())

# Another language, variable or palette changes what the pictures show.
func refresh(book: Node) -> void:
	var shown = book.get_current_section().get_current_segment()
	var variables: Dictionary = shown.shown_variables() if shown != null else {}
	var state := hash([book.settings.language, book.translation_entries(), variables, book.text_names()])
	if state != _state: clear()
	_state = state
	if _view == null:
		_view = SubViewport.new()
		_view.disable_3d = true
		_view.gui_disable_input = true
		_view.size_2d_override_stretch = true
		_view.render_target_update_mode = SubViewport.UPDATE_DISABLED
		add_child(_view)
		_stage = Stage.new()
		_view.add_child(_stage)
	_stage.book = book
	_stage.variables = variables

func clear() -> void:
	_cancel()
	_pictures.clear()

func want(segments: Array, size := Vector2i.ZERO) -> void:
	if segments.is_empty():
		if _wanted.is_empty(): return
	elif size != _frame:
		clear()
		_frame = size
	_wanted = segments.filter(func(segment): return can_draw(segment) and not _pictures.has(segment.get_instance_id()))

func _cancel() -> void:
	if is_instance_valid(_block): _block.free()
	_block = null
	_segment = null
	_loading.clear()
	if _view != null: _view.render_target_update_mode = SubViewport.UPDATE_DISABLED

func _process(_delta: float) -> void:
	if _segment != null and not is_instance_valid(_segment): _cancel()
	if _segment == null:
		while not _wanted.is_empty():
			var next = _wanted.pop_front()
			if not is_instance_valid(next) or _pictures.has(next.get_instance_id()): continue
			_begin(next)
			return
	elif not _loading.is_empty(): _load()
	elif _block == null: _build()
	else:
		_frames += 1
		if _frames > FRAMES: _finish()

func _begin(segment: Node) -> void:
	_segment = segment
	var source: Block = segment.get_blocks()[0]
	_loading = []
	for entry in source.objects:
		if entry == null or entry.kind != "character": continue
		for path in source.character_paths(entry).values():
			if path.is_empty() or _loaded.has(path) or _loading.has(path) or not ResourceLoader.exists(path): continue
			if ResourceLoader.load_threaded_request(path) == OK: _loading.append(path)

func _load() -> void:
	for path in _loading.duplicate():
		var status := ResourceLoader.load_threaded_get_status(path)
		if status == ResourceLoader.THREAD_LOAD_IN_PROGRESS: continue
		_loading.erase(path)
		if status == ResourceLoader.THREAD_LOAD_LOADED: _loaded[path] = ResourceLoader.load_threaded_get(path)
	while _loaded.size() > 32: _loaded.erase(_loaded.keys()[0])

func _build() -> void:
	var source: Block = _segment.get_blocks()[0]
	var book: Control = _stage.book
	_view.size = _frame * DETAIL
	_view.size_2d_override = Vector2i(book.size) if book.size.x > 0.0 and book.size.y > 0.0 else _view.size
	_stage.size = Vector2(_view.size_2d_override)
	_block = Block.new()
	_block.block_id = source.block_id
	_block.size = _stage.size
	_block.bg_image = source.bg_image
	# Videos and separate scenes would start running, so they are left out.
	var objects: Array[Entry] = []
	for entry in source.objects:
		if entry != null and entry.kind not in ["video", "general"]: objects.append(entry)
	_block.objects = objects
	_stage.add_child(_block)
	_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_frames = 0

func _finish() -> void:
	var image := _view.get_texture().get_image()
	if image != null and not image.is_empty():
		image.convert(Image.FORMAT_RGB8)
		image.shrink_x2()
		_pictures[_segment.get_instance_id()] = ImageTexture.create_from_image(image)
		if _pictures.size() > LIMIT: _pictures.erase(_pictures.keys()[0])
	_cancel()
