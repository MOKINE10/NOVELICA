@tool
extends RefCounted

const Entry = preload("res://Runtime/Godot/Block/BlockEntry.gd")
const FADE_IN := 0.2
const FADE_OUT_START := 0.15
const FADE_OUT := 0.1
const DURATION := maxf(FADE_IN, FADE_OUT_START + FADE_OUT)

# Match the same authored object, even when multiple copies of a character are on screen.
static func changes(entries: Array, previous: Array, database: Resource) -> Dictionary:
	var result := {}
	if previous.is_empty(): return result
	var by_name := {}
	for old in previous:
		if old == null or old.kind != "character" or (old.fade_enabled and not old.fade_in):
			continue
		by_name[old.display_name] = old
	for i in entries.size():
		var item: Entry = entries[i]
		if item == null or item.kind != "character" or item.fade_enabled or item.character_id.is_empty():
			continue
		var old: Entry = by_name.get(item.display_name)
		if old != null and old.character_id == item.character_id and _different(old, item, database):
			result[i] = old
	return result

static func _different(old: Entry, item: Entry, database: Resource) -> bool:
	for key in Entry.TRANSFORM_PROPERTIES:
		if old.get(key) != item.get(key): return true
	var profile: Resource = database.find_character(item.character_id) if database != null else null
	if database == null and old.asset_root_path != item.asset_root_path: return true
	# Two labels can resolve to the same image.
	const PARTS := {"base": "base_name", "ex": "expression_name", "ac": "accessory_name"}
	for part in PARTS:
		var key: String = PARTS[part]
		if old.get(key) == item.get(key): continue
		if profile == null or profile.resolve_material(part, old.get(key)) != profile.resolve_material(part, item.get(key)):
			return true
	return false

var _old: Control
var _incoming: TextureRect
var _outgoing: TextureRect
var _offset: float

func _init(old: Control, current: Control, offset: float) -> void:
	_old = old
	_outgoing = old.get_node("Output")
	_incoming = current.get_node("Output")
	_offset = offset
	_incoming.modulate.a = 0.0

func advance(seconds: float) -> bool:
	var time := seconds - _offset
	_incoming.modulate.a = clampf(time / FADE_IN, 0.0, 1.0)
	_outgoing.modulate.a = 1.0 - clampf((time - FADE_OUT_START) / FADE_OUT, 0.0, 1.0)
	if time + 0.000000001 < DURATION: return false
	_old.hide()
	_old.queue_free()
	return true
