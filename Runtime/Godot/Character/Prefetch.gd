@tool
extends RefCounted
# Loads the pictures of the characters who come next in the background, so that
# the story does not stop for them. It only holds what is near.
const BLOCKS := 6
# The pictures are large, so it is their size and not their number that counts.
const BUDGET := 512 * 1024 * 1024

var _block: Node
# Nearest first.
var _wanted := []
var _held := {}
var _loading := ""

# Call it every frame.
func update(book: Node, block: Node) -> void:
	if block != _block:
		_block = block
		_wanted = _near(book, block) if block != null else []
		for path in _held.keys():
			if path not in _wanted: _held.erase(path)
	if not _loading.is_empty():
		if ResourceLoader.load_threaded_get_status(_loading) == ResourceLoader.THREAD_LOAD_IN_PROGRESS: return
		_take()
	_next()

func _take() -> void:
	var path := _loading
	_loading = ""
	var picture := ResourceLoader.load_threaded_get(path)
	if path in _wanted: _held[path] = picture

func _next() -> void:
	var size := 0
	for path in _wanted:
		if not _held.has(path):
			# One which cannot be loaded is not tried again.
			if ResourceLoader.exists(path) and ResourceLoader.load_threaded_request(path) == OK: _loading = path
			else: _held[path] = null
			return
		var picture := _held[path] as Texture2D
		if picture != null: size += picture.get_width() * picture.get_height() * 4
		if size >= BUDGET: return

# The Blocks which follow, and the places to which the buttons for the previous
# and the next Segment lead.
static func _near(book: Node, block: Node) -> Array:
	var section: Node = book.get_current_section()
	var segments: Array = section.path_segments()
	var at: int = segments.find(block.get_parent())
	if at < 0: return []
	var blocks := []
	var own: Array = segments[at].get_blocks()
	blocks.append_array(own.slice(own.find(block), own.find(block) + BLOCKS))
	for i in range(at + 1, segments.size()):
		if blocks.size() >= BLOCKS: break
		blocks.append_array(segments[i].get_blocks().slice(0, BLOCKS - blocks.size()))
	if blocks.size() < BLOCKS and not section.next_section_id.is_empty():
		for other in book.get_sections():
			if other.section_id == section.next_section_id:
				for segment in other.path_segments().slice(0, 1): blocks.append_array(segment.get_blocks().slice(0, 1))
	for i in [at + 1, at, at - 1]:
		if i >= 0 and i < segments.size(): blocks.append_array(segments[i].get_blocks().slice(0, 1))
	var paths := {}
	for near in blocks:
		for entry in near.objects:
			if entry == null or entry.kind != "character": continue
			for path in near.character_paths(entry).values():
				if not path.is_empty(): paths[path] = true
	return paths.keys()

# A request which nobody collects would stay in the loader.
func close() -> void:
	_block = null
	_wanted = []
	if not _loading.is_empty(): _take()
	_held.clear()
