@tool
extends RefCounted

# Texts of one language by key. The host lists what a Book shows as items:
#   {"key", "kind": speaker / text / ui / asset, "speaker", "source"}
# Where the key is the text itself, "places" tells where it is shown. A text
# which has been changed there keeps its translation, to be looked at again.
# An entry holds the text and the original it was made from:
#   {"text", "source", "note", "review", "other", "places"}, the last four only if needed
const Csv = preload("res://Core/Text/CsvText.gd")
const Inline = preload("res://Core/Text/InlineText.gd")
const VERSION := 1
const COLUMNS := ["Key", "Status", "Speaker", "Source", "Text", "Note", "Check"]
enum { UNTRANSLATED, REVIEW, DONE, REMOVED, SHARED }
const STATUSES := ["未翻訳", "要確認", "翻訳済み", "削除済み", "共通"]
# Remarks written by the update itself. They are not part of a translator's note.
const FORMER := "前の原文："
const OTHER := "採用しなかった訳："

var error := ""

static func valid_language(code: String) -> bool:
	return RegEx.create_from_string("^[A-Za-z]{2,3}([_-][A-Za-z0-9]{2,8})*$").search(code) != null

static func dialogue_key(block_id: String, name: String) -> String:
	return "%s/%s" % [block_id, name]

static func blank(text: String) -> bool:
	return text.strip_edges().is_empty()

# The original stands in for everything that has no text in this language.
static func text(entries: Dictionary, key: String, source: String) -> String:
	var found: String = entries[key].text if entries.has(key) else ""
	return source if blank(found) else found

# One language as the file which keeps it between updates.
static func encode(language: String, entries: Dictionary) -> String:
	var records := []
	for key in entries:
		var entry: Dictionary = entries[key]
		var record := {"key": key}
		for field in ["source", "text", "note", "other", "review", "places"]:
			if entry.has(field): record[field] = entry[field]
		records.append(record)
	return JSON.stringify({"schema_version": VERSION, "language": language, "entries": records}, "\t", false) + "\n"

func decode(source: String, language: String) -> Dictionary:
	error = ""
	var json := JSON.new()
	if json.parse(source) != OK:
		error = "Line %d: %s" % [json.get_error_line(), json.get_error_message()]
		return {}
	var data: Variant = json.data
	if not data is Dictionary or data.get("schema_version") != float(VERSION) or data.get("language") != language or not data.get("entries") is Array:
		error = "Unsupported or malformed translation."
		return {}
	var result := {}
	for record in data.entries:
		if not record is Dictionary or not record.get("key") is String or record.key.is_empty() or result.has(record.key):
			error = "Invalid or repeated key."
			return {}
		var entry := {}
		for field in record:
			if field == "key": continue
			if field not in ["source", "text", "note", "other", "review", "places"] or typeof(record[field]) != {"review": TYPE_BOOL, "places": TYPE_ARRAY}.get(field, TYPE_STRING):
				error = "Invalid field %s in %s." % [field, record.key]
				return {}
			entry[field] = record[field]
		if not entry.has("text") or not entry.has("source"):
			error = "Missing text or source in " + record.key
			return {}
		result[record.key] = entry
	return result

static func status(item: Dictionary, entry: Dictionary) -> int:
	if blank(entry.get("text", "")): return SHARED if item.kind == "asset" else UNTRANSLATED
	return REVIEW if entry.get("review", false) or entry.source != item.source else DONE

static func _hash(text: String) -> String:
	return text.sha256_text().left(8)

# What a row contained when it was written. It tells edits by the translator
# from rows which are merely older than the stored text.
static func _check(text: String, state: int, note: String) -> String:
	return "v1-%s-%d-%s" % [_hash(text), state, _hash(note)]

static func _read_check(cell: String) -> Dictionary:
	var parts := cell.strip_edges().split("-")
	if parts.size() != 4 or parts[0] != "v1" or not parts[2].is_valid_int(): return {}
	return {"text": parts[1], "status": parts[2].to_int(), "note": parts[3]}

static func _own_note(cell: String) -> String:
	var lines := Array(cell.split("\n")).filter(func(line): return not line.begins_with(FORMER) and not line.begins_with(OTHER))
	return "\n".join(lines).strip_edges()

static func _full_note(entry: Dictionary, source: Variant) -> String:
	var lines := []
	if not entry.get("note", "").is_empty(): lines.append(entry.note)
	if source != null and entry.has("source") and not blank(entry.get("text", "")) and entry.source != source: lines.append(FORMER + entry.source.replace("\n", " / "))
	if entry.has("other"): lines.append(OTHER + entry.other.replace("\n", " / "))
	return "\n".join(lines)

# Returns false when both the row and the stored text were edited.
static func _merge(entry: Dictionary, row: Dictionary, current: String) -> bool:
	var base := _read_check(row.Check)
	var stored: String = entry.text
	var written: int = base.get("status", -1)
	var state := STATUSES.find(row.Status.strip_edges())
	var source: String = current if blank(row.Source) else row.Source
	var agreed := true
	var row_note := _own_note(row.Note)
	if base.is_empty() and not row_note.is_empty() or not base.is_empty() and _hash(row_note) != base.note:
		entry.note = row_note
		if row_note.is_empty(): entry.erase("note")
	# An empty cell never removes a translation.
	if blank(row.Text): return true
	var row_changed: bool = row.Text != stored if base.is_empty() else _hash(row.Text) != base.text
	var stored_changed: bool = base.is_empty() or _hash(stored) != base.text
	var accepted := false
	var review := false
	if blank(stored):
		accepted = true
		review = state == REVIEW
	elif row_changed:
		if row.Text == stored or not stored_changed:
			accepted = true
			review = state == REVIEW and written != REVIEW
		else:
			entry.other = row.Text
			entry.review = true
			agreed = false
	elif state != written:
		if state == REVIEW: entry.review = true
		elif state == DONE and row.Text == stored: accepted = true
	if accepted:
		entry.text = row.Text
		entry.source = source
		entry.erase("other")
		entry.erase("review")
		if review: entry.review = true
	return agreed

func _rows(csv: String) -> Dictionary:
	var parser := Csv.new()
	var table := parser.parse(csv)
	if not parser.error.is_empty():
		error = parser.error
		return {}
	if table.is_empty(): return {"rows": [], "extra": []}
	var header: Array = table[0].map(func(cell): return cell.strip_edges())
	for column in ["Key", "Text"]:
		if header.count(column) != 1:
			error = "The first line must name the columns, with one \"%s\"." % column
			return {}
	var extra := []
	for i in header.size():
		if header[i] not in COLUMNS and not header[i].is_empty(): extra.append([header[i], i])
	var rows := []
	for i in range(1, table.size()):
		var cells: Array = table[i]
		var row := {"extra": []}
		for column in COLUMNS:
			var at := header.find(column)
			row[column] = cells[at] if at >= 0 and at < cells.size() else ""
		row.Key = row.Key.strip_edges()
		if row.Key.is_empty(): continue
		for column in extra: row.extra.append(cells[column[1]] if column[1] < cells.size() else "")
		rows.append(row)
	return {"rows": rows, "extra": extra.map(func(column): return column[0])}

# First takes the translations of the table, then brings both forms in line
# with the items. Nothing is returned when the table cannot be read.
func update(items: Array, stored: Dictionary, csv := "") -> Dictionary:
	error = ""
	var table := _rows(csv)
	if not error.is_empty(): return {}
	var current := {}
	for item in items: current[item.key] = item
	var entries := stored.duplicate(true)
	var conflicts := []
	var extras := {}
	var seen := {}
	for row in table.rows:
		if not seen.has(row.Key): extras[row.Key] = row.extra
		elif seen[row.Key] == row.Text or blank(row.Text): continue
		else:
			# A repeated row may hold another version of the text.
			row.Check = ""
		seen[row.Key] = row.Text
		if not entries.has(row.Key):
			if blank(row.Text) and _own_note(row.Note).is_empty(): continue
			entries[row.Key] = {"text": "", "source": row.Source}
		if not _merge(entries[row.Key], row, current[row.Key].source if current.has(row.Key) else row.Source) and row.Key not in conflicts: conflicts.append(row.Key)
	var moved := _follow(items, current, entries) + _adopt(items, current, entries)
	var ordered := {}
	var rows := [COLUMNS + table.extra]
	var report := {"total": 0, "translated": 0, "review": 0, "untranslated": 0, "removed": 0, "conflicts": conflicts, "moved": moved, "notation": []}
	var padding := []
	for i in table.extra.size(): padding.append("")
	for item in items:
		if ordered.has(item.key): continue
		var entry: Dictionary = entries.get(item.key, {})
		if item.has("places") and not blank(entry.get("text", "")): entry.places = item.places
		var state := status(item, entry)
		ordered[item.key] = entry
		if state != SHARED:
			report.total += 1
			report[["untranslated", "review", "translated"][state]] += 1
		if state in [REVIEW, DONE] and item.kind != "asset" and _names(entry.text) != _names(item.source): report.notation.append(item.key)
		rows.append([item.key, STATUSES[state], item.get("speaker", ""), item.source, entry.get("text", ""), _full_note(entry, item.source),
			_check(entry.get("text", ""), state, entry.get("note", ""))] + extras.get(item.key, padding))
	for key in entries:
		if ordered.has(key): continue
		var entry: Dictionary = entries[key]
		ordered[key] = entry
		report.removed += 1
		rows.append([key, STATUSES[REMOVED], "", entry.source, entry.text, _full_note(entry, null),
			_check(entry.text, REMOVED, entry.get("note", ""))] + extras.get(key, padding))
	for key in ordered.keys():
		if ordered[key].is_empty(): ordered.erase(key)
	return {"entries": ordered, "csv": Csv.write(rows), "report": report}

static func _names(source: String) -> Array:
	var result := Inline.names(source).duplicate()
	result.sort()
	return result

# The text at a known place has been changed.
func _follow(items: Array, current: Dictionary, entries: Dictionary) -> Array:
	var former := {}
	for key in entries:
		if current.has(key) or blank(entries[key].text): continue
		for place in entries[key].get("places", []): former[place] = key
	var moved := []
	for item in items:
		if not blank(entries.get(item.key, {}).get("text", "")): continue
		for place in item.get("places", []):
			if not former.has(place) or not entries.has(former[place]): continue
			var entry: Dictionary = entries[former[place]]
			entries.erase(former[place])
			if entries.has(item.key) and entries[item.key].has("note"): entry.note = entries[item.key].note
			entries[item.key] = entry
			moved.append(item.key)
			break
	return moved

# A line which was cut and pasted has a new key. Its text is still useful, but
# somebody should look at it in its new place.
func _adopt(items: Array, current: Dictionary, entries: Dictionary) -> Array:
	var removed := {}
	for key in entries:
		if not current.has(key) and not blank(entries[key].text) and not removed.has(entries[key].source): removed[entries[key].source] = key
	var moved := []
	for item in items:
		if item.kind == "asset" or not blank(entries.get(item.key, {}).get("text", "")) or not removed.has(item.source): continue
		var former: String = removed[item.source]
		var entry: Dictionary = entries[former].duplicate()
		# Only the name of the object changed, not its Block.
		if former.get_base_dir() != item.key.get_base_dir(): entry.review = true
		if entries.has(item.key) and entries[item.key].has("note"): entry.note = entries[item.key].note
		entries[item.key] = entry
		entries.erase(former)
		removed.erase(item.source)
		moved.append(item.key)
	return moved
