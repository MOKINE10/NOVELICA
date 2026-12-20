@tool
extends RefCounted

const State = preload("res://Core/Audio/AudioState.gd")
const ROOT := "res://Resources/"
# Reuse measured durations without retaining the project's audio streams.
static var _measurements := {}
var clock := State.new()
var players := {}
var _host: Node
var _paused := false
var changing_players := false

static func source(path: String) -> AudioStream:
	if not path.simplify_path().begins_with(ROOT) or path.contains("::"): return null
	if path.get_extension().to_lower() not in ["wav", "ogg", "mp3"]: return null
	if not ResourceLoader.exists(path, "AudioStream"): return null
	return load(path) as AudioStream

static func lengths(operations: Array) -> Dictionary:
	var result := {}
	for op in operations:
		if not op is Dictionary or not op.get("asset") is String or result.has(op.asset): continue
		var path: String = op.asset
		if not path.simplify_path().begins_with(ROOT) or path.contains("::"):
			result[path] = 0.0
			continue
		var modified := FileAccess.get_modified_time(path) if Engine.is_editor_hint() and FileAccess.file_exists(path) else 0
		var cached: Dictionary = _measurements.get(path, {})
		if cached.get("modified", -1) == modified and ResourceLoader.exists(path, "AudioStream"):
			result[path] = cached.length
			continue
		var stream := source(path)
		result[path] = stream.get_length() if stream != null else 0.0
		if result[path] > 0.0: _measurements[path] = {"modified":modified, "length":result[path]}
	return result

func _init(host: Node) -> void:
	_host = host

func start(plan: Dictionary) -> void:
	clock.start(plan)
	_sync()

func begin_exit(durations: Dictionary) -> float:
	var duration := clock.begin_exit(durations)
	_sync()
	return duration

func advance_to(t: float) -> void:
	clock.advance_to(t)
	_sync()

func pause(value: bool) -> void:
	if value == _paused: return
	_paused = value
	for item in players.values(): item.node.stream_paused = value

func _sync() -> void:
	for key in players.keys():
		if not clock.tracks.has(key) or players[key].serial != clock.tracks[key].serial:
			_release(key)
	for key in clock.tracks:
		var state: Dictionary = clock.tracks[key]
		if not players.has(key): _spawn(key, state)
		if players.has(key):
			var player: AudioStreamPlayer = players[key].node
			player.volume_linear = state.volume

func _spawn(key: String, state: Dictionary) -> void:
	var asset: String = state.asset
	var stream := source(asset)
	if stream == null: return
	# The same imported clip may be looping music and a one-shot at the same time.
	var local := stream.duplicate() as AudioStream
	if local is AudioStreamWAV:
		local.loop_mode = AudioStreamWAV.LOOP_FORWARD if state.loop else AudioStreamWAV.LOOP_DISABLED
		local.loop_begin = 0
		local.loop_end = roundi(local.get_length() * local.mix_rate)
	elif local is AudioStreamOggVorbis or local is AudioStreamMP3:
		local.loop = state.loop
		local.loop_offset = 0.0
	var player := AudioStreamPlayer.new()
	player.stream = local
	player.pitch_scale = state.pitch
	player.volume_linear = state.volume
	var bus := ""
	if state.pan != 0.0:
		bus = "NOVELICA_%d" % player.get_instance_id()
		AudioServer.add_bus()
		var index := AudioServer.bus_count - 1
		AudioServer.set_bus_name(index, bus)
		var effect := AudioEffectPanner.new()
		effect.pan = state.pan
		AudioServer.add_bus_effect(index, effect)
		player.bus = bus
	changing_players = true
	_host.add_child(player, false, Node.INTERNAL_MODE_BACK)
	changing_players = false
	players[key] = {"node": player, "serial": state.serial, "bus": bus}
	player.play(state.position)
	player.stream_paused = _paused

func _release(key: String) -> void:
	var item: Dictionary = players[key]
	players.erase(key)
	if is_instance_valid(item.node):
		var player: AudioStreamPlayer = item.node
		player.stop()
		changing_players = true
		if player.is_inside_tree() and not _host.is_queued_for_deletion():
			_host.remove_child(player)
		player.queue_free()
		changing_players = false
	if item.bus != "":
		var index := AudioServer.get_bus_index(item.bus)
		if index > 0: AudioServer.remove_bus(index)

func close() -> void:
	for key in players.keys(): _release(key)
	clock = State.new()
