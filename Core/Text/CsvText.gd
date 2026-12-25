@tool
extends RefCounted
# RFC 4180 tables as arrays of cells. Line breaks inside a cell become "\n".

var error := ""

# Spreadsheets in some regions write semicolons or tabs.
static func _separator(text: String) -> String:
	var line := text.get_slice("\n", 0)
	for mark in [",", "\t", ";"]:
		if line.contains(mark): return mark
	return ","

func parse(text: String) -> Array:
	error = ""
	text = text.trim_prefix("\uFEFF").replace("\r\n", "\n").replace("\r", "\n")
	var separator := _separator(text)
	var rows := []
	var row := []
	var at := 0
	var length := text.length()
	while at < length:
		var cell := ""
		if text[at] == "\"":
			var from := at + 1
			while true:
				var end := text.find("\"", from)
				if end < 0:
					error = "Line %d: a quotation mark is not closed." % (text.left(at).count("\n") + 1)
					return []
				cell += text.substr(from, end - from)
				at = end + 1
				if at >= length or text[at] != "\"": break
				cell += "\""
				from = at + 1
		var stop := at
		while stop < length and text[stop] != separator and text[stop] != "\n": stop += 1
		cell += text.substr(at, stop - at)
		row.append(cell)
		at = stop
		if at < length and text[at] == separator:
			at += 1
			# A separator at the very end still opens one more cell.
			if at < length: continue
			row.append("")
		at += 1
		rows.append(row)
		row = []
	return rows

static func write(rows: Array) -> String:
	var lines := PackedStringArray()
	for row in rows:
		var cells := PackedStringArray()
		for cell in row:
			var quoted: bool = cell.contains("\"") or cell.contains(",") or cell.contains("\n") or cell.contains("\t") or cell.contains(";") or cell != cell.strip_edges()
			cells.append("\"" + cell.replace("\"", "\"\"") + "\"" if quoted else cell)
		lines.append(",".join(cells))
	# Excel recognizes UTF-8 only with the mark.
	return "\uFEFF" + "\r\n".join(lines) + "\r\n"
