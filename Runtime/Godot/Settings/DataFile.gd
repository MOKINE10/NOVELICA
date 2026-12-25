@tool
extends RefCounted
# Small JSON files in user://. A write replaces the file only once it is
# complete, so that a crash cannot leave half a file behind.

# Empty when the file is missing or damaged.
static func read(path: String) -> Dictionary:
	if not FileAccess.file_exists(path): return {}
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(path)) == OK and json.data is Dictionary: return json.data
	push_warning("Cannot read " + path)
	return {}

static func write(path: String, data: Dictionary) -> bool:
	return write_bytes(path, (JSON.stringify(data, "\t", false, true) + "\n").to_utf8_buffer())

static func write_bytes(path: String, bytes: PackedByteArray) -> bool:
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var file := FileAccess.open(path + ".tmp", FileAccess.WRITE)
	var done := false
	if file != null:
		done = file.store_buffer(bytes)
		file.close()
		done = done and DirAccess.rename_absolute(path + ".tmp", path) == OK
	if not done: push_warning("Cannot write " + path)
	return done

static func remove(path: String) -> void:
	if FileAccess.file_exists(path): DirAccess.remove_absolute(path)
