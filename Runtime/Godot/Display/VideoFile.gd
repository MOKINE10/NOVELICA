@tool
extends RefCounted
# Native Video opens its files by itself and cannot look into an exported game.
# There, a copy next to the player's data takes the place of the packed file.

const FOLDER := "user://video_cache"
const SAMPLE := 65536
const CHUNK := 4194304
# {packed path: stream}. Every video is looked up once in each run.
static var _copies := {}

static func playable(stream: VideoStream) -> VideoStream:
	if stream == null or not stream.is_class("NativeVideoStream") or not stream.file.begins_with("res://"): return stream
	# In a project folder, res:// has a place on the disk.
	if ProjectSettings.globalize_path(stream.file).is_absolute_path(): return stream
	if not _copies.has(stream.file):
		var path := unpack(stream.file)
		var copy: VideoStream = stream
		if not path.is_empty():
			copy = stream.duplicate()
			copy.file = ProjectSettings.globalize_path(path)
		_copies[stream.file] = copy
	return _copies[stream.file]

# The path of the copy, or empty. A copy from another version of the game is replaced.
static func unpack(source: String, folder := FOLDER) -> String:
	var input := FileAccess.open(source, FileAccess.READ)
	if input == null:
		push_warning("Cannot read " + source)
		return ""
	var length := input.get_length()
	var context := HashingContext.new()
	context.start(HashingContext.HASH_MD5)
	context.update(input.get_buffer(mini(SAMPLE, length)))
	input.seek(maxi(0, length - SAMPLE))
	context.update(input.get_buffer(mini(SAMPLE, length)))
	var prefix := source.md5_text().left(16) + "-"
	var path := folder.path_join("%s%d-%s.%s" % [prefix, length, context.finish().hex_encode().left(16), source.get_extension()])
	if FileAccess.file_exists(path): return path
	DirAccess.make_dir_recursive_absolute(folder)
	for file in DirAccess.get_files_at(folder):
		if file.begins_with(prefix): DirAccess.remove_absolute(folder.path_join(file))
	var output := FileAccess.open(path + ".tmp", FileAccess.WRITE)
	var done := output != null
	input.seek(0)
	while done and input.get_position() < length: done = output.store_buffer(input.get_buffer(mini(CHUNK, length - input.get_position())))
	if output != null: output.close()
	if done and DirAccess.rename_absolute(path + ".tmp", path) == OK: return path
	DirAccess.remove_absolute(path + ".tmp")
	push_warning("Cannot unpack " + source)
	return ""
