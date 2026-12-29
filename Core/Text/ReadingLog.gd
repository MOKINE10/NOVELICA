@tool
extends RefCounted
# What the reader has been shown, the latest last. It names the texts and keeps
# only the values in them, so that they are read again in any language.
const Rules = preload("res://Core/Interaction/InputRules.gd")
const LARGEST := 1000

# {"segment", "window", "parts": [{"block", "values"}]}. A text which another one
# continues is one entry, also when that one is in the next Segment.
var entries: Array = []
# How many are kept. 0 keeps nothing.
var limit := 0
# Counts the changes.
var version := 0
# {window: [speaker, words]} of the Block before, to notice a text which only stays.
var _before := {}
# {window: what it shows}
var _shown := {}
# Windows whose last text has been left out.
var _left_out := {}
# {window: the Block which showed its text last}
var _last := {}

func clear() -> void:
	entries = []
	version += 1
	forget_shown()

# The next text is new, even if it is the same: the story goes on at another place.
func forget_shown() -> void:
	_before = {}
	_shown = {}
	_left_out = {}
	_last = {}

# A Segment begins, with these Blocks. Read once more right after itself, it
# replaces what it left.
func begin(blocks: Array) -> void:
	var changed := false
	# Texts of the Segment before may lie between those which this one continues.
	var home: String = entries.back().segment if not entries.is_empty() else ""
	var passed := {}
	for i in range(entries.size() - 1, -1, -1):
		var entry: Dictionary = entries[i]
		if passed.has(entry.window): break
		var left: int = entry.parts.size()
		while left > 0 and entry.parts[left - 1].block in blocks: left -= 1
		if left == entry.parts.size() and entry.segment != home: break
		if left < entry.parts.size(): changed = true
		if left > 0:
			entry.parts.resize(left)
			passed[entry.window] = true
		else:
			entries.remove_at(i)
			if i == entries.size() and i > 0: home = entries.back().segment
	if not changed: return
	version += 1
	forget_shown()

# A Block shows its texts: [{"window", "speaker", "text", "after", "logged", "values"}].
# text is as it is read, for the comparison. after: the Block whose text it continues. Values are those of its variables.
func show(segment: String, block: String, texts: Array) -> void:
	var now := {}
	for item in texts:
		var words := "".join(str(item.text).split("\n")).replace(" ", "").replace("\t", "").replace("　", "")
		if words.is_empty(): continue
		var window: String = item.window
		var stays: bool = item.after.is_empty() and _before.get(window) == [item.speaker, words]
		_shown[window] = (_shown.get(window, "") if not item.after.is_empty() else "") + words
		now[window] = [item.speaker, _shown[window]]
		var follows: bool = not item.after.is_empty() and _last.get(window) == item.after
		_last[window] = block
		if stays: continue
		if not item.logged:
			_left_out[window] = true
			continue
		_add(segment, window, {"block": block, "values": item.values.duplicate()}, "" if _left_out.has(window) else item.after, follows)
		_left_out.erase(window)
	_before = now

func _add(segment: String, window: String, part: Dictionary, after: String, follows: bool) -> void:
	if limit <= 0: return
	version += 1
	if not after.is_empty():
		# Only what was told last in this window can go on.
		for i in range(entries.size() - 1, -1, -1):
			if entries[i].window != window: continue
			if not follows and entries[i].parts.back().block != after: break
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
