@tool
extends RefCounted

# Values match the schema 1 UiControl enums. IDs use the path relative to Root.
enum Target { ALL_UI, SEEK_BAR, CUSTOM }
enum Action { SHOW, HIDE, FADE_IN, FADE_OUT }
const ROOT := "."
const SEEK_BAR := "SeekBar"

static func target_id(target: int, path: String) -> String:
	match target:
		Target.ALL_UI: return ROOT
		Target.SEEK_BAR: return SEEK_BAR
		Target.CUSTOM:
			if path.is_empty() or path.begins_with("/"): return ""
			var parts := PackedStringArray()
			for name in path.split("/", false):
				if name == ".": continue
				if name == "..":
					if parts.is_empty(): return ""
					parts.remove_at(parts.size() - 1)
				else: parts.append(name)
			return ROOT if parts.is_empty() else "/".join(parts)
	return ""

static func capture(target: int, path: String, action: int, duration: float, sync: bool, label: String) -> Dictionary:
	var id := target_id(target, path)
	var result := {"target_id": id, "action": action, "fade_duration": duration,
		"sync_text_window_appearance": sync, "text_window_label": label}
	# The host must still check that intermediate nodes in a relative path exist.
	if target == Target.CUSTOM and path != id and not id.is_empty(): result["lookup"] = path
	return result
