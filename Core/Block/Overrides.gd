@tool
extends RefCounted
# Changes of how objects look, which the player or the game chooses on top of
# the authored work: {kind: {property: value}}. "all" is for every kind. Only
# properties which leave the story and its timing alone can be changed.
const KINDS := ["main_text", "sub_text", "character", "image", "video", "general"]
const TEXTS := ["main_text", "sub_text"]
const WINDOW := ["main_text"]
# {property: [type, kinds]}. A Color is written as "rrggbbaa".
const PROPERTIES := {
	"fade_enabled": ["Bool", KINDS], "slide_enabled": ["Bool", KINDS], "quake_enabled": ["Bool", KINDS],
	"q_gain_x": ["Number", KINDS], "q_gain_y": ["Number", KINDS],
	"q_jitter": ["Bool", KINDS], "q_jitter_amount": ["Number", KINDS],
	"font_size": ["Number", TEXTS], "font_color": ["Color", TEXTS], "bold": ["Bool", TEXTS], "italic": ["Bool", TEXTS],
	"line_spacing": ["Number", TEXTS], "letter_spacing": ["Number", TEXTS], "ruby_size": ["Number", TEXTS],
	"edge": ["Bool", TEXTS], "edge_color": ["Color", TEXTS], "edge_size": ["Number", TEXTS],
	"shadow": ["Bool", TEXTS], "shadow_color": ["Color", TEXTS],
	"speaker_text_visible": ["Bool", WINDOW], "window_rect_visible": ["Bool", WINDOW],
	"window_color": ["Color", WINDOW], "window_fade_enabled": ["Bool", WINDOW],
}
# An object which fades out has to disappear, also without the effect.
const LEAVING := {"fade_enabled": "fade_in", "window_fade_enabled": "window_fade_in"}

static func problem(kind: String, property: String, value: Variant) -> String:
	if not PROPERTIES.has(property): return "This property cannot be overridden: " + property
	if kind != "all" and kind not in PROPERTIES[property][1]: return "%s has no %s." % [kind, property]
	var type: String = PROPERTIES[property][0]
	var fits := false
	match type:
		"Bool": fits = value is bool
		"Number": fits = value is int or (value is float and is_finite(value))
		"Color": fits = value is String and Color.html_is_valid(value)
	return "" if fits else "%s needs a %s." % [property, type]

# The usable part of a saved or hand-written set.
static func normalized(overrides: Variant) -> Dictionary:
	var result := {}
	if not overrides is Dictionary: return result
	for kind in overrides:
		if not kind is String or not overrides[kind] is Dictionary: continue
		if kind != "all" and kind not in KINDS: continue
		for property in overrides[kind]:
			if not property is String or not problem(kind, property, overrides[kind][property]).is_empty(): continue
			if not result.has(kind): result[kind] = {}
			result[kind][property] = overrides[kind][property]
	return result

static func set_value(overrides: Dictionary, kind: String, property: String, value: Variant) -> Dictionary:
	var result := overrides.duplicate(true)
	if not result.has(kind): result[kind] = {}
	result[kind][property] = value
	return result

static func clear(overrides: Dictionary, kind: String, property: String) -> Dictionary:
	var result := overrides.duplicate(true)
	if result.has(kind):
		result[kind].erase(property)
		if result[kind].is_empty(): result.erase(kind)
	return result

# What applies to one object. leaving has the authored fade_in and window_fade_in.
static func values(overrides: Dictionary, kind: String, leaving := {}) -> Dictionary:
	var result := {}
	for source in ["all", kind]:
		for property in overrides.get(source, {}):
			if kind not in PROPERTIES[property][1]: continue
			var value: Variant = overrides[source][property]
			if LEAVING.has(property) and not value and not leaving.get(LEAVING[property], true): continue
			result[property] = value
	return result
