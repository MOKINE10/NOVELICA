extends RefCounted
# The bookmarks of the player as files: <slot>.json and a picture <slot>.jpg.
# "auto" is the slot which the game writes by itself.
const DataFile = preload("res://Runtime/Godot/Settings/DataFile.gd")
const AUTO := "auto"
const PICTURE := Vector2i(480, 270)

signal changed
var folder: String
# {slot: {"saved_at", "book", "chapter", "speaker", "text"}}, without the state.
var _known := {}
var _pictures := {}

func _init(directory: String) -> void:
	folder = directory
	for name in DirAccess.get_files_at(folder) if DirAccess.dir_exists_absolute(folder) else PackedStringArray():
		if name.get_extension() != "json": continue
		var data := read(name.get_basename())
		if not data.is_empty(): _known[name.get_basename()] = _describe(data)

static func _describe(data: Dictionary) -> Dictionary:
	var result := {"saved_at": float(data.saved_at)}
	for key in ["book", "chapter", "speaker", "text"]: result[key] = str(data.get(key, ""))
	return result

func _path(slot: String, extension: String) -> String:
	return folder.path_join(slot.validate_filename() + "." + extension)

# Empty when there is none, or when the file is damaged.
func read(slot: String) -> Dictionary:
	var data := DataFile.read(_path(slot, "json"))
	return data if data.get("saved_at") is float and data.get("state") is Dictionary else {}

func has(slot: String) -> bool: return _known.has(slot)
func info(slot: String) -> Dictionary: return _known.get(slot, {})

func newest() -> String:
	var result := ""
	for slot in _known:
		if result.is_empty() or _known[slot].saved_at > _known[result].saved_at: result = slot
	return result

# description: "chapter", "speaker" and "text", as from Book.describe_scene(),
# with the title of the Book as "book" and its file as "scene".
func write(slot: String, state: Dictionary, description: Dictionary, picture: Image = null) -> bool:
	if state.is_empty(): return false
	var data := {"saved_at": Time.get_unix_time_from_system()}
	data.merge(description)
	data.state = state
	# An old picture must never stand beside a new place.
	set_picture(slot, null)
	if not DataFile.write(_path(slot, "json"), data): return false
	_known[slot] = _describe(data)
	if picture != null: set_picture(slot, picture)
	changed.emit()
	return true

func set_picture(slot: String, picture: Image) -> void:
	_pictures.erase(slot)
	if picture == null: DataFile.remove(_path(slot, "jpg"))
	else: DataFile.write_bytes(_path(slot, "jpg"), picture.save_jpg_to_buffer(0.85))
	changed.emit()

func picture(slot: String) -> Texture2D:
	if not _pictures.has(slot):
		var path := _path(slot, "jpg")
		var image := Image.new()
		var ready := FileAccess.file_exists(path) and image.load_jpg_from_buffer(FileAccess.get_file_as_bytes(path)) == OK
		_pictures[slot] = ImageTexture.create_from_image(image) if ready else null
	return _pictures[slot]

func remove(slot: String) -> void:
	_known.erase(slot)
	_pictures.erase(slot)
	DataFile.remove(_path(slot, "json"))
	DataFile.remove(_path(slot, "jpg"))
	changed.emit()
