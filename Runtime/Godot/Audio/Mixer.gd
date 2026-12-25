@tool
extends RefCounted
# One audio bus for each kind of sound, so that the player can set their
# volumes. Master is the bus of the whole game, with everything it plays.
const MASTER := "Master"
const BUSES := {"BGM": "NOVELICA_BGM", "Ambient": "NOVELICA_Ambient", "Voice": "NOVELICA_Voice", "SE": "NOVELICA_SE", "Video": "NOVELICA_Video"}
const KINDS := ["Master", "BGM", "Ambient", "Voice", "SE", "Video"]
# The volume of Master which the project itself has set.
const AUTHORED := &"novelica_master_volume"

# The buses are made when they are first needed. The editor has no player and
# shares its buses with the project, so nothing changes there.
static func bus(kind: String) -> StringName:
	if Engine.is_editor_hint() or not BUSES.has(kind): return MASTER
	if AudioServer.get_bus_index(BUSES[kind]) < 0: _build()
	return BUSES[kind]

static func _build() -> void:
	for kind in BUSES:
		if AudioServer.get_bus_index(BUSES[kind]) >= 0: continue
		AudioServer.add_bus()
		var index := AudioServer.bus_count - 1
		AudioServer.set_bus_name(index, BUSES[kind])
		AudioServer.set_bus_send(index, MASTER)
	apply()

static func apply() -> void:
	if Engine.is_editor_hint(): return
	var settings = load("res://Runtime/Godot/Settings/PlayerSettings.gd").shared()
	for kind in KINDS: set_volume(kind, settings.get_volume(kind))

# percent: 100 leaves the sound as authored.
static func set_volume(kind: String, percent: float) -> void:
	if Engine.is_editor_hint(): return
	var share := percent / 100.0
	if kind == MASTER:
		var game := Engine.get_main_loop()
		if not game.has_meta(AUTHORED):
			if share == 1.0: return
			game.set_meta(AUTHORED, AudioServer.get_bus_volume_linear(0))
		AudioServer.set_bus_volume_linear(0, share * float(game.get_meta(AUTHORED)))
		return
	var index := AudioServer.get_bus_index(BUSES[kind])
	if index >= 0: AudioServer.set_bus_volume_linear(index, share)
