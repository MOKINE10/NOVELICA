@tool
extends RefCounted
# A place in a story and everything needed to continue from it, as plain data.
# Scenes are named by their IDs, so that bookmarks outlive edits of the work.
const Rules = preload("res://Core/Interaction/InputRules.gd")
const Steps = preload("res://Core/Interaction/Functions.gd")
const FORMAT := "novelica-bookmark"
const VERSION := 1
const FIELDS := {"book_id": TYPE_STRING, "section_id": TYPE_STRING, "segment_id": TYPE_STRING, "block_id": TYPE_STRING,
	"block_index": TYPE_INT, "path": TYPE_ARRAY, "variables": TYPE_DICTIONARY, "answers": TYPE_DICTIONARY,
	"entry": TYPE_DICTIONARY, "ui": TYPE_DICTIONARY}
# JSON has one type of number. Whole numbers are integers, others say so. No
# variable or key of an answer can have this name.
const FLOAT := "$float"

static func encode(value: Variant) -> Variant:
	if value is float: return {FLOAT: value} if value == floorf(value) else value
	if value is Array: return value.map(encode)
	if value is Dictionary:
		var result := {}
		for key in value: result[str(key)] = encode(value[key])
		return result
	return value

static func decode(value: Variant) -> Variant:
	if value is float: return int(value) if value == floorf(value) and absf(value) < 1e15 else value
	if value is Array: return value.map(decode)
	if value is Dictionary:
		if value.size() == 1 and (value.get(FLOAT) is float or value.get(FLOAT) is int): return float(value[FLOAT])
		var result := {}
		for key in value: result[key] = decode(value[key])
		return result
	return value

static func pack(state: Dictionary) -> Dictionary:
	return {"format": FORMAT, "version": VERSION}.merged(encode(state))

static func problem(bookmark: Dictionary, book_id: String) -> String:
	if bookmark.get("format") != FORMAT: return "This is not a bookmark."
	var version: Variant = bookmark.get("version")
	if not (version is int or version is float) or version < 1: return "The bookmark is damaged."
	if version > VERSION: return "This bookmark was made by a newer version."
	for field in FIELDS:
		if typeof(decode(bookmark.get(field))) != FIELDS[field]: return "The bookmark is damaged."
	if bookmark.book_id != book_id: return "This bookmark belongs to another Book."
	var entry: Dictionary = decode(bookmark.entry)
	if not entry.get("block") is String or not entry.get("audio") is Dictionary or not entry.get("serial") is int: return "The bookmark is damaged."
	for key in entry.audio:
		if not _track(entry.audio[key]): return "The bookmark is damaged."
	return ""

static func _number(value: Variant) -> bool:
	return (value is int or value is float) and is_finite(value)

static func _track(state: Variant) -> bool:
	if not state is Dictionary or not state.get("asset") is String: return false
	for key in ["length", "position", "volume", "serial", "pitch", "loop_start", "loop_end", "pan", "target", "remaining"]:
		if not _number(state.get(key)): return false
	for key in ["loop", "persistent", "stopping"]:
		if not state.get(key) is bool: return false
	return state.pitch > 0 and state.length > 0 and (not state.loop or state.loop_end > state.loop_start)

# Call problem() first. Single values which are wrong are left out.
static func unpack(bookmark: Dictionary) -> Dictionary:
	var result := {}
	for field in FIELDS: result[field] = decode(bookmark[field])
	# Only works with a Log have it. ReadingLog.gd checks its entries.
	if bookmark.has("log"): result.log = decode(bookmark.log)
	for name in result.variables.keys():
		if not Rules.scalar(result.variables[name]): result.variables.erase(name)
	for key in result.answers.keys():
		var answer: Variant = result.answers[key]
		if key.begins_with(Steps.RESULT):
			if not answer is Dictionary or not Rules.scalar(answer.get("value")) or not answer.get("repeat") is bool: result.answers.erase(key)
		elif not Rules.valid_answer(answer): result.answers.erase(key)
	for id in result.ui.keys():
		var look: Variant = result.ui[id]
		if not look is Dictionary or not look.get("visible") is bool or not look.get("modulate") is Array or look.modulate.size() != 4 or not look.modulate.all(_number): result.ui.erase(id)
	return result

# A variable of the whole game is not taken back, so what has been done to it
# since the checkpoint must not be done again.
static func merge_done(before: Dictionary, now: Dictionary) -> Dictionary:
	var result := before.duplicate(true)
	for key in now:
		if key.begins_with(Steps.RESULT) and now[key].get("system", false): result[key] = now[key].duplicate()
	return result

# book: the Core data of the Book with all authored Segments. A Block which is
# gone gives way to its neighbour, a Segment to the start of its Section. Empty
# when the Section is gone as well.
static func locate(data: Dictionary, book: Dictionary) -> Dictionary:
	var home := -1
	var found := {}
	for i in book.sections.size():
		var section: Dictionary = book.sections[i]
		if section.section_id == data.section_id: home = i
		for j in section.segments.size():
			if section.segments[j].segment_id == data.segment_id and (found.is_empty() or home == i): found = {"section": i, "segment": j, "block": 0}
	if found.is_empty():
		return {} if home < 0 or book.sections[home].segments.is_empty() else {"section": home, "segment": 0, "block": 0}
	var blocks: Array = book.sections[found.section].segments[found.segment].blocks
	if data.block_index > 0 and not blocks.is_empty():
		var at := blocks.map(func(block): return block.block_id).find(data.block_id)
		found.block = at if at >= 0 else mini(data.block_index, blocks.size() - 1)
	return found
