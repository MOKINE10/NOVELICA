@tool
extends Control

# Shape and wrap with Godot, but place every baseline using the selected font.
# A fallback glyph with different ascent/descent must not move the other glyphs.
const Inline = preload("res://Core/Text/InlineText.gd")
const Layout = preload("res://Core/Layout/TextLayout.gd")
const Typing = preload("res://Core/Text/Typing.gd")
const DEFAULT_FONT := preload("res://Assets/Font/mplus-1c-regular.ttf")
const WRAP_FLAGS := TextServer.BREAK_MANDATORY | TextServer.BREAK_WORD_BOUND | TextServer.BREAK_ADAPTIVE | TextServer.BREAK_TRIM_EDGE_SPACES
# Keeps the characters below one reading on the same line.
const JOINER := "\u2060"
const EMBOLDEN := 0.8
const SLANT := 0.2
# Godot counts the outline in quarters of a visible pixel.
const OUTLINE_UNIT := 4

signal layout_changed

# As shown: variables are replaced and the notation is gone.
var text := ""
var _source := ""
var _variables := {}
# {"colors", "fonts", "images"} of the Book, by name.
var _names := {}
var _entry: Resource
var horizontal_alignment := HORIZONTAL_ALIGNMENT_LEFT
var font: Font
var font_size: int
var _paragraphs: Array[TextParagraph] = []
# For every paragraph its text and, in the same order, the spans which use it.
var _texts := PackedStringArray()
var _spans := []
# Room which the decorations of a line need, added up from the top.
var _offsets := PackedFloat64Array()
var _below := 0.0
var _line_step: float
var _wrap := false
var _padded := false
var _margin := 0.0
# Text without colors, lines or readings of its own is drawn as a whole.
var _decorated := false
var _faces := {}
# Texts of earlier Blocks which stay in front of this one, and what joins them.
var _before: Array = []
var _joint := ""
# Characters of _before with their joints. A picture counts as one, as in Typing.
var _kept := 0
# How many characters of the own text are shown. Negative for all.
var _revealed := -1
# The own text can still fade in while the earlier one stays.
var _added_alpha := 1.0
# Counts the layouts, for end_point.
var _laid_out := 0
var _end_key := []
var _end := Vector2.ZERO

# padded reserves room around the text for edges and shadows. It is needed
# where the size of the text also limits what is visible.
func configure(value: String, entry: Resource, size_px: int, wrap := false, variables := {}, names := {}, padded := false) -> void:
	_source = value
	# The text keeps the values of this moment while it is shown.
	_variables = variables.duplicate()
	_names = names
	_entry = entry
	font = entry.font if entry.font != null else DEFAULT_FONT
	font_size = size_px
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_wrap = wrap
	_padded = padded
	clip_contents = wrap
	if wrap:
		horizontal_alignment = entry.horizontal_alignment
		resized.connect(_layout)
	font.changed.connect(_layout)
	_layout()

# before holds [joint, text] of the texts to keep, the earliest first.
func continue_from(before: Array, joint: String) -> void:
	if before == _before and joint == _joint: return
	_before = before
	_joint = joint
	_layout()

# Several texts as one, each with the values of its own moment: [[joint, text, values]].
func show_parts(parts: Array) -> void:
	_before = parts.slice(0, -1)
	_joint = parts.back()[0]
	_source = parts.back()[1]
	_variables = parts.back()[2]
	_layout()

func continues() -> bool:
	return not _before.is_empty()

func reveal(count: int) -> void:
	if count == _revealed: return
	_revealed = count
	queue_redraw()

func fade_added(alpha: float) -> void:
	if alpha == _added_alpha: return
	_added_alpha = alpha
	queue_redraw()

# The same text continued by another one. Every part is read on its own, so an
# open tag of one never reaches into the next.
func _all_runs() -> Array:
	var result := []
	var count := 0
	var ruby := 0
	for part in _before + [[_joint, _source]]:
		_kept = count
		var first_ruby := ruby
		var runs := Inline.parse(atr(part[1]), part[2] if part.size() > 2 else _variables, _names)
		if not part[0].is_empty() and count > 0: runs.push_front({"sup": false, "text": part[0]})
		for run in runs:
			if run.has("ruby_id"):
				run.ruby_id += first_ruby
				ruby = maxi(ruby, run.ruby_id + 1)
			count += Typing.length(run)
			_append(result, run)
		if not part[0].is_empty() and _kept > 0: _kept += Typing.length(runs[0])
	return result

# Parts which only differ in how they are typed are shaped as one text.
static func _append(runs: Array, run: Dictionary) -> void:
	run.erase("speed")
	run.erase("nowait")
	if not runs.is_empty() and not run.has("image") and not runs.back().has("image") and runs.back().merged({"text": ""}, true) == run.merged({"text": ""}, true):
		runs.back().text += run.text
	else: runs.append(run)

# Another language of the same text. Variables keep the values already shown, but
# the texts which a call gives have a language as well.
func set_source(value: String, given := {}) -> void:
	var known := _variables.merged(given, true)
	if value == _source and known == _variables: return
	_source = value
	_variables = known
	_layout()

func set_names(value: Dictionary) -> void:
	_names = value
	_layout()

# Measures without being displayed.
func fits(value: String, entry: Resource, area: Vector2, variables: Dictionary, names := {}) -> bool:
	_source = value
	_variables = variables
	_names = names
	_entry = entry
	font = entry.font if entry.font != null else DEFAULT_FONT
	font_size = entry.font_size
	size = area
	_wrap = true
	_layout()
	return get_text_height() <= area.y + 1.0

func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSLATION_CHANGED and font != null:
		_layout()

# The font of one style. The same style always gives the same object.
func _face(run: Dictionary, spread := 0) -> Font:
	var base: Font = _names.get("fonts", {}).get(run.get("font", ""), font)
	if base == null: base = font
	var bold: bool = run.get("bold", _entry.bold)
	var italic: bool = run.get("italic", _entry.italic)
	var spacing: int = _entry.letter_spacing + spread
	if not (bold or italic or run.sup or run.has("sub") or spacing != 0): return base
	var key := [base, bold, italic, run.sup, run.has("sub"), spacing]
	if not _faces.has(key):
		var face := FontVariation.new()
		face.base_font = base
		if bold: face.variation_embolden = EMBOLDEN
		if italic: face.variation_transform = Transform2D(Vector2(1, SLANT), Vector2(0, 1), Vector2.ZERO)
		if run.sup: face.baseline_offset = -Layout.SUPERSCRIPT_RAISE
		elif run.has("sub"): face.baseline_offset = Layout.SUBSCRIPT_DROP
		face.spacing_glyph = spacing
		_faces[key] = face
	return _faces[key]

func _size_of(run: Dictionary) -> int:
	var share: float = run.get("size", 1.0) * (Layout.SUPERSCRIPT_SIZE if run.sup or run.has("sub") else 1.0)
	return maxi(1, roundi(font_size * share))

func _color_of(value: Variant, fallback: Color) -> Color:
	if not value is String: return fallback
	var own: Variant = _names.get("colors", {}).get(value)
	return own if own is Color else Color.html(Inline.COLORS.get(value, value))

func _ruby_size(run: Dictionary) -> int:
	return maxi(1, roundi(font_size * run.get("size", 1.0) * _entry.ruby_size / 100.0))

func _shape(value: String, face: Font, px: int) -> TextLine:
	var line := TextLine.new()
	line.add_string(value, face, px)
	return line

func _layout() -> void:
	_laid_out += 1
	_paragraphs.clear()
	_texts.clear()
	_spans.clear()
	_faces.clear()
	_line_step = font.get_height(font_size) + _entry.line_spacing
	if not _wrap:
		_line_step += get_theme_constant("line_spacing", "Label")
	_line_step = maxf(1.0, _line_step)
	var width := 0.0
	# Shaping separate paragraphs preserves empty lines and their direction.
	var runs := _all_runs()
	text = "".join(runs.map(func(run): return run.text))
	_decorated = _entry.edge or _entry.shadow or runs.any(func(run): return ["color", "ruby", "strike", "underline", "dot", "edge", "shadow", "image"].any(func(key): return run.has(key)))
	_measure_margin(runs)
	for line in _lines(runs):
		var paragraph := TextParagraph.new()
		if _wrap:
			paragraph.width = maxf(1.0, size.x)
			paragraph.break_flags = WRAP_FLAGS
		_fill(paragraph, line)
		_paragraphs.append(paragraph)
		width = maxf(width, paragraph.get_size().x)
	_place_lines()
	if not _wrap:
		custom_minimum_size = Vector2(ceilf(width + 2.0 * _margin), ceilf(get_text_height() + 2.0 * _margin))
	queue_redraw()
	layout_changed.emit()

func _measure_margin(runs: Array) -> void:
	_margin = 0.0
	for run in runs:
		var reach := 0.0
		if not run.get("edge", _entry.edge) is bool or run.get("edge", _entry.edge): reach = _entry.edge_size
		if not run.get("shadow", _entry.shadow) is bool or run.get("shadow", _entry.shadow): reach += maxf(absf(_entry.shadow_offset.x), absf(_entry.shadow_offset.y))
		if run.get("italic", _entry.italic): reach = maxf(reach, _size_of(run) * SLANT)
		_margin = maxf(_margin, ceilf(reach))
	# Edges may reach out of the text area, which has room inside the window.
	if _wrap: clip_contents = _margin == 0.0
	if not _padded: _margin = 0.0

func _fill(paragraph: TextParagraph, line: Array) -> void:
	var spans := []
	var content := ""
	var groups := {}
	for run in line:
		if not run.has("ruby"): continue
		var group: Dictionary = groups.get_or_add(run.ruby_id, {"text": run.ruby, "size": 0, "width": 0.0, "count": 0, "color": run.get("color")})
		group.size = maxi(group.size, _ruby_size(run))
		group.width += _shape(run.text, _face(run), _size_of(run)).get_line_width()
		group.count += run.text.length()
	for group in groups.values():
		group.spread = Layout.ruby_spread(group.width, _shape(group.text, font, group.size).get_line_width(), group.count)
	for i in line.size():
		var run: Dictionary = line[i]
		var px := _size_of(run)
		var span := {"run": run, "start": content.length(), "size": px, "unit": run.get("unit", 0)}
		if run.has("image"):
			var image: Texture2D = _names.get("images", {}).get(run.image)
			var height := float(px)
			var wide := height if image == null or image.get_height() == 0 else height * image.get_width() / image.get_height()
			span.width = wide
			paragraph.add_object(i, Vector2(wide, height), INLINE_ALIGNMENT_CENTER, 1)
			content += "\uFFFC"
			span.face = font
		else:
			var shown: String = run.text
			var spread := 0
			if run.has("ruby"):
				span.group = groups[run.ruby_id]
				spread = span.group.spread
				shown = JOINER.join(shown.split(""))
				if i + 1 < line.size() and line[i + 1].get("ruby_id") == run.ruby_id: shown += JOINER
			span.face = _face(run, spread)
			span.shift = spread * 0.5
			paragraph.add_string(shown, span.face, px)
			content += shown
		span.end = content.length()
		spans.append(span)
	# Godot drops the space after the very last character, which a spread
	# reading needs for its right half.
	if not spans.is_empty() and spans.back().has("group") and spans.back().group.spread > 0:
		paragraph.add_string(JOINER, font, spans.back().size)
		content += JOINER
		spans.back().end += 1
	_texts.append(content)
	_spans.append(spans)

func _place_lines() -> void:
	_offsets.clear()
	var ascent := font.get_ascent(font_size)
	var descent := font.get_descent(font_size)
	var offset := 0.0
	_below = 0.0
	for i in _paragraphs.size():
		var plain: bool = _spans[i].all(func(span): return span.face == font and span.size == font_size and not span.has("group") and not span.run.has("dot"))
		for line in _paragraphs[i].get_line_count():
			offset += _below
			_below = 0.0
			if not plain:
				var bounds := _paragraphs[i].get_line_range(line)
				var parts := []
				for span in _spans[i]:
					if span.end <= bounds.x or span.start >= bounds.y: continue
					# Small characters never need more room than the line has.
					var small: bool = span.run.sup or span.run.has("sub")
					parts.append({"ascent": 0.0 if small else span.face.get_ascent(span.size), "descent": 0.0 if small else span.face.get_descent(span.size), "size": span.size,
						"ruby": float(span.group.size) if span.has("group") else 0.0, "dot": span.run.get("dot", false)})
				var room := Layout.line_room(ascent, descent, parts, maxf(0.0, _entry.line_spacing) if not _offsets.is_empty() else 0.0)
				offset += room[0]
				_below = room[1]
			_offsets.append(offset)

func _lines(runs: Array) -> Array:
	var result := [[]]
	var unit := 0
	for run in runs:
		if run.has("image"):
			result.back().append(run.merged({"unit": unit}))
			unit += 1
			continue
		var parts: PackedStringArray = run.text.split("\n")
		for i in parts.size():
			if i > 0: result.append([])
			if not parts[i].is_empty(): result.back().append(run.merged({"text": parts[i], "unit": unit}, true))
			unit += parts[i].length() + (1 if i + 1 < parts.size() else 0)
	# An empty line still has the height and direction of its text.
	for line in result:
		if line.is_empty(): line.append({"text": "", "sup": false})
	return result

func get_baseline(line: int) -> float:
	return font.get_ascent(font_size) + line * _line_step + (_offsets[line] if line < _offsets.size() else 0.0)

func get_text_height() -> float:
	return get_baseline(get_line_count() - 1) + font.get_descent(font_size) + _below

func get_line_count() -> int:
	var count := 0
	for paragraph in _paragraphs:
		count += paragraph.get_line_count()
	return count

# Where the last shown character ends, on its baseline. It is looked for again
# only when something has changed.
func end_point() -> Vector2:
	var key := [_revealed, _laid_out, size.x, horizontal_alignment]
	if key == _end_key: return _end
	_end_key = key
	var server := TextServerManager.get_primary_interface()
	var index := 0
	_end = Vector2(_line_x(2.0 * _margin) + _margin, get_baseline(0) + _margin)
	for i in _paragraphs.size():
		var at := 0
		for line in _paragraphs[i].get_line_count():
			if _wrap and get_baseline(index) > size.y: return _end
			var x := _line_x(_paragraphs[i].get_line_width(line) + 2.0 * _margin) + _margin
			for glyph in server.shaped_text_get_glyphs(_paragraphs[i].get_line_rid(line)):
				while at < _spans[i].size() - 1 and glyph.start >= _spans[i][at].end: at += 1
				while at > 0 and glyph.start < _spans[i][at].start: at -= 1
				var span: Dictionary = _spans[i][at]
				if _revealed >= 0 and span.unit + (int(glyph.start - span.start) >> (1 if span.has("group") else 0)) >= _kept + _revealed: return _end
				x += glyph.advance * glyph.repeat
				_end = Vector2(x, get_baseline(index) + _margin)
			index += 1
	return _end

func first_line_width() -> float:
	return _paragraphs[0].get_line_width(0) if not _paragraphs.is_empty() else 0.0

func _line_x(width: float) -> float:
	return maxf(0.0, size.x - width) * float(horizontal_alignment) / 2.0

func _draw() -> void:
	var server := TextServerManager.get_primary_interface()
	var index := 0
	for i in _paragraphs.size():
		var paragraph := _paragraphs[i]
		for line in paragraph.get_line_count():
			if _wrap and (index * _line_step + _offsets[index] >= size.y if clip_contents else get_baseline(index) > size.y):
				return
			var origin := Vector2(_line_x(paragraph.get_line_width(line) + 2.0 * _margin) + _margin, get_baseline(index) + _margin)
			if _decorated or _revealed >= 0 or _added_alpha < 1.0: _draw_line(server, i, line, origin)
			else: server.shaped_text_draw(paragraph.get_line_rid(line), get_canvas_item(), origin, -1, -1, _entry.font_color)
			index += 1

func _look(span: Dictionary) -> Dictionary:
	if not span.has("look"):
		var run: Dictionary = span.run
		var edge: Variant = run.get("edge", _entry.edge)
		var shadow: Variant = run.get("shadow", _entry.shadow)
		span.look = {"color": _color_of(run.get("color"), _entry.font_color),
			"edge": null if edge is bool and not edge else _color_of(edge, _entry.edge_color),
			"shadow": null if shadow is bool and not shadow else _color_of(shadow, _entry.shadow_color)}
	return span.look

# Everything is collected first: shadows lie below all edges, and edges below
# all characters of the line.
func _draw_line(server: TextServer, i: int, line: int, origin: Vector2) -> void:
	var paragraph := _paragraphs[i]
	var marks := []
	var bars := []
	var readings := {}
	var x := origin.x
	var at := 0
	for glyph in server.shaped_text_get_glyphs(paragraph.get_line_rid(line)):
		var spans: Array = _spans[i]
		while at < spans.size() - 1 and glyph.start >= spans[at].end: at += 1
		while at > 0 and glyph.start < spans[at].start: at -= 1
		var span: Dictionary = spans[at]
		var look := _look(span)
		var advance: float = glyph.advance * glyph.repeat
		var unit: int = span.unit + (int(glyph.start - span.start) >> (1 if span.has("group") else 0))
		if _revealed >= 0 and unit >= _kept + _revealed:
			# Its place is already taken, so nothing moves while typing.
			if span.has("group") and readings.has(span.run.ruby_id): _reach(readings[span.run.ruby_id], glyph, x + advance)
			x += advance
			continue
		if _added_alpha < 1.0 and unit >= _kept: look = look.merged({"alpha": _added_alpha})
		if span.run.has("image"):
			marks.append({"look": look, "image": _names.get("images", {}).get(span.run.image), "rect": Rect2(x, origin.y - Layout.EM_TOP * span.size, span.width, span.size)})
		elif not glyph.flags & TextServer.GRAPHEME_IS_VIRTUAL:
			for n in glyph.repeat:
				marks.append({"look": look, "glyph": glyph, "at": Vector2(x + n * glyph.advance + span.shift, origin.y) + glyph.offset})
			if span.run.get("dot", false) and glyph.count > 0 and not _texts[i].substr(glyph.start, 1).strip_edges().is_empty() and _texts[i][glyph.start] != JOINER:
				var radius: float = maxf(1.0, span.size * Layout.DOT_RADIUS)
				marks.append({"look": look, "dot": Vector2(x + advance * 0.5, origin.y - Layout.reading_bottom(span.size, false) - radius), "radius": radius})
		if span.has("group"):
			var id: int = span.run.ruby_id
			var reading: Dictionary = readings.get_or_add(id, {"span": span, "look": look, "from": x, "first": glyph.start, "bottom": 0.0})
			_reach(reading, glyph, x + advance)
			reading.bottom = maxf(reading.bottom, Layout.reading_bottom(span.size, span.run.get("dot", false)))
		for kind in ["underline", "strike"]:
			if not span.run.get(kind, false) or advance <= 0.0: continue
			if not bars.is_empty() and bars.any(func(bar): return bar.kind == kind and bar.span == at):
				for bar in bars:
					if bar.kind == kind and bar.span == at: bar.rect.end.x = x + advance
				continue
			var face: Font = _face({"sup": false}.merged({"font": span.run.get("font", "")}))
			var px: int = maxi(1, roundi(font_size * span.run.get("size", 1.0)))
			var thick := maxf(1.0, roundf(px * 0.05))
			var y: float = face.get_underline_position(px) if kind == "underline" else -px * (Layout.EM_TOP - 0.5)
			bars.append({"kind": kind, "span": at, "look": look, "rect": Rect2(x, origin.y + y - thick * 0.5, advance, thick)})
		x += advance
	for reading in readings.values(): marks.append(_reading(i, reading, origin.y))
	marks.append_array(bars)
	for mark in marks:
		if mark.look.shadow != null: _draw_mark(server, mark, _entry.shadow_offset, mark.look.shadow, true, mark.look.edge != null)
	for mark in marks:
		if mark.look.edge != null: _draw_mark(server, mark, Vector2.ZERO, mark.look.edge, false, true)
	for mark in marks: _draw_mark(server, mark, Vector2.ZERO, mark.look.color, true, false)

func _reach(reading: Dictionary, glyph: Dictionary, to: float) -> void:
	reading.to = to
	reading.last = glyph.end

func _reading(i: int, reading: Dictionary, baseline: float) -> Dictionary:
	var group: Dictionary = reading.span.group
	var before := 0
	var inside := 0
	for span in _spans[i]:
		if span.run.get("ruby_id", -1) != reading.span.run.ruby_id: continue
		for n in range(span.start, span.end):
			if _texts[i][n] == JOINER: continue
			if n < reading.first: before += 1
			elif n < reading.last: inside += 1
	var line := _shape(Layout.ruby_part(group.text, before, before + inside, group.count), font, group.size)
	var x: float = (reading.from + reading.to - line.get_line_width()) * 0.5
	return {"look": reading.look, "reading": line, "at": Vector2(x, baseline - reading.bottom - group.size * (1.0 - Layout.EM_TOP))}

# One layer of one mark: its body, its edge, or both in the color of a shadow.
func _draw_mark(server: TextServer, mark: Dictionary, offset: Vector2, color: Color, body: bool, edge: bool) -> void:
	var canvas := get_canvas_item()
	var wide: int = _entry.edge_size
	color.a *= mark.look.get("alpha", 1.0)
	if mark.has("glyph"):
		var glyph: Dictionary = mark.glyph
		if not glyph.font_rid.is_valid():
			if body: server.draw_hex_code_box(canvas, glyph.font_size, mark.at + offset, glyph.index, color)
			return
		if edge: server.font_draw_glyph_outline(glyph.font_rid, canvas, glyph.font_size, wide * OUTLINE_UNIT, mark.at + offset, glyph.index, color)
		if body: server.font_draw_glyph(glyph.font_rid, canvas, glyph.font_size, mark.at + offset, glyph.index, color)
	elif mark.has("reading"):
		var rid: RID = mark.reading.get_rid()
		if edge: server.shaped_text_draw_outline(rid, canvas, mark.at + offset, -1, -1, ceili(wide * 0.5) * OUTLINE_UNIT, color)
		if body: server.shaped_text_draw(rid, canvas, mark.at + offset, -1, -1, color)
	elif mark.has("dot"):
		draw_circle(mark.dot + offset, mark.radius + (ceili(wide * 0.5) if edge else 0), color, true, -1.0, true)
	elif mark.has("rect") and mark.has("kind"):
		draw_rect(Rect2(mark.rect.position + offset, mark.rect.size).grow(ceili(wide * 0.5) if edge else 0), color)
	elif mark.image != null and body and offset == Vector2.ZERO:
		# A picture keeps its own colors and has neither edge nor shadow.
		draw_texture_rect(mark.image, mark.rect, false, Color(1, 1, 1, color.a))
