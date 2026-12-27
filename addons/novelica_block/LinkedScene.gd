@tool
extends RefCounted
# Saving a scene can rebuild the Inspector, so this is neither part of it nor
# called right from one of its buttons.
static func save(target: Node) -> void:
	if not is_instance_valid(target): return
	var root := EditorInterface.get_edited_scene_root()
	var active := root!=null and (target==root or root.is_ancestor_of(target))
	if not active or root.scene_file_path.is_empty() or EditorInterface.save_scene()!=OK:
		target.text_sync_error="TXT saved for the entire Book. Save the scene with Cmd/Ctrl+S."
