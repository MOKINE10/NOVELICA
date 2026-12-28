@tool
extends RefCounted
# What the reader has been shown, the latest last. It names the texts and keeps
# only the values in them, so that they are read again in any language.
const Rules = preload("res://Core/Interaction/InputRules.gd")
const LARGEST := 1000

# {"segment", "window", "parts": [{"block", "values"}]}. A text which another one
# continues is one entry.
var entries: Array = []
# How many are kept. 0 keeps nothing.
var limit := 0
# Counts the changes.
var version := 0
# {window: [speaker, words]} of the Block before, to notice a text which only stays.
var _before := {}
# The values at Block start. Never included in a bookmark before completion.
var _pending := {}
# {window: what it shows}
var _shown := {}
# Windows whose last text has been left out.
var _left_out := {}

func clear() -> void:
	entries = []
	version += 1
	forget_shown()

# The next text is new, even if it is the same: the story goes on at another place.
func forget_shown() -> void:
	_pending = {}
	_before = {}
	_shown = {}
	_left_out = {}

# A Segment begins. Read once more right after itself, it replaces what it left.
# kept: the IDs of its Blocks before the one with which it begins.
func begin(segment: String, kept: Array = []) -> void:
	var changed := false
	while not entries.is_empty() and entries.back().segment == segment:
		var last: Dictionary = entries.back()
		var parts: Array = last.parts.filter(func(part): return part.block in kept)
		if parts.size() == last.parts.size(): break
		changed = true
		last.parts = parts
		if not parts.is_empty(): break
		entries.pop_back()
	if not changed: return
	version += 1
	forget_shown()

func prepare(segment: String, block: String, texts: Array) -> void:
	_pending = {"segment": segment, "block": block, "texts": texts}

func complete(segment: String, block: String) -> void:
	if _pending.is_empty() or _pending.segment != segment or _pending.block != block: return
	show(segment, block, _pending.texts)
	_pending = {}

# A Block shows its texts: [{"window", "speaker", "text", "continues", "logged", "values"}].
# text is as it is read, for the comparison. Values are those of its variables.
func show(segment: String, block: String, texts: Array) -> void:
	var now := {}
	for item in texts:
		var words := "".join(str(item.text).split("\n")).replace(" ", "").replace("\t", "").replace("　", "")
		if words.is_empty(): continue
		var window: String = item.window
		var stays: bool = not item.continues and _before.get(window) == [item.speaker, words]
		_shown[window] = (_shown.get(window, "") if item.continues else "") + words
		now[window] = [item.speaker, _shown[window]]
		if stays: continue
		if not item.logged:
			_left_out[window] = true
			continue
		_add(segment, window, {"block": block, "values": item.values.duplicate()}, item.continues and not _left_out.has(window))
		_left_out.erase(window)
	_before = now

func _add(segment: String, window: String, part: Dictionary, continues: bool) -> void:
	if limit <= 0: return
	version += 1
	if continues:
		for i in range(entries.size() - 1, -1, -1):
			if entries[i].segment != segment: break
			if entries[i].window != window: continue
			entries[i].parts.append(part)
			return
	entries.append({"segment": segment, "window": window, "parts": [part]})
	if entries.size() > limit: entries = entries.slice(-limit)

func capture() -> Array: return entries.duplicate(true)

# value: from a bookmark, which may be damaged. Such entries are left out.
func restore(value: Variant) -> void:
	clear()
	if not value is Array: return
	for item in value:
		if not item is Dictionary or not item.get("segment") is String or not item.get("window") is String or not item.get("parts") is Array: continue
		var parts: Array = item.parts.filter(func(part): return part is Dictionary and part.get("block") is String and part.get("values") is Dictionary and part.values.values().all(Rules.scalar))
		if not parts.is_empty(): entries.append({"segment": item.segment, "window": item.window, "parts": parts.duplicate(true)})
	entries = entries.slice(-limit) if limit > 0 else []
