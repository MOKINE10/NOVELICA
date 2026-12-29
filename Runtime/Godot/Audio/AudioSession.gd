@tool
extends RefCounted

const State = preload("res://Core/Audio/AudioState.gd")
const VoiceCache = preload("res://Runtime/Godot/Audio/VoiceCache.gd")
const Mixer = preload("res://Runtime/Godot/Audio/Mixer.gd")
const GodotAssets = preload("res://Runtime/Godot/Text/GodotAssets.gd")
# Reuse measured durations without retaining the project's audio streams.
static var _measurements := {}
var clock := State.new()
var players := {}
var _host: Node
var _paused := false
var _music_paused := false
var changing_players := false
# Voices prepared for other speeds. Needed whenever the rate is not 1.
var voices: VoiceCache
# Voices which are due but not prepared yet. The story waits for them.
var _awaited := {}
var _holding := false

static func _allowed(path: String) -> bool:
	return GodotAssets._allowed("Audio", path) and not path.contains("::")

static func source(path: String) -> AudioStream:
	path = GodotAssets.current_path(path)
	if not _allowed(path): return null
	if path.get_extension().to_lower() not in ["wav", "ogg", "mp3"]: return null
	if not ResourceLoader.exists(path, "AudioStream"): return null
	return load(path) as AudioStream

static func lengths(operations: Array) -> Dictionary:
	var result := {}
	for op in operations:
		if not op is Dictionary or not op.get("asset") is String or result.has(op.asset): continue
		var path: String = op.asset
		if not _allowed(path):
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

# Stop everything but music, which may play on at the destination of a move.
func carry() -> void:
	clock.carry()
	_awaited.clear()
	_holding = false
	for key in players.keys():
		if not clock.carried.has(key): _release(key)
	pause(false)
	_apply_pause()

func is_carrying() -> bool:
	return clock.carrying

# Release music which does not belong to the destination, before any wait there.
func adopt(plan: Dictionary, time := 0.0) -> void:
	if not clock.carrying: return
	clock.adopt(plan, time)
	for key in players.keys():
		if not clock.carried.has(key): _release(key)

func start(plan: Dictionary) -> void:
	adopt(plan)
	clock.start(plan)
	_sync()

func enter(plan: Dictionary, time: float) -> void:
	adopt(plan, time)
	clock.enter(plan, time)
	_sync()

func begin_exit(durations: Dictionary) -> float:
	var duration := clock.begin_exit(durations)
	_sync()
	return duration

func set_rate(value: float) -> void:
	clock.rate = value

func advance_to(t: float) -> void:
	clock.advance_to(t)
	_sync()

func stop_music(step: Dictionary) -> void:
	clock.stop_music(step)
	_sync()

func advance_functions(seconds: float) -> void:
	if clock.advance_functions(seconds): _sync()

func hold(delta: float) -> void:
	clock.hold(delta)
	_sync()

func skip_to(t: float, cut_from := -1.0, keep_voices := false) -> void:
	clock.skip_to(t, cut_from, keep_voices)
	_sync()

# Stops the sounds of the moment. The music goes on unless it is asked to stop.
func pause(value: bool, music := false) -> void:
	music = music and value
	if value == _paused and music == _music_paused: return
	_paused = value
	_music_paused = music
	_apply_pause()

# Every frame of a pause, so that loops, ends and fades of the music are kept.
func play_on(delta: float) -> void:
	if not _paused or _music_paused: return
	clock.play_on(delta)
	_sync()

# Ask before advancing the story. While it waits, music and effects go on, but
# other voices stop so that they stay in step with it.
func waits_for_voice() -> bool:
	if not _awaited.is_empty(): _sync()
	var value := not _awaited.is_empty()
	if value != _holding:
		_holding = value
		_apply_pause()
	return value

func _apply_pause() -> void:
	for key in players: players[key].node.stream_paused = _is_silent(key)

func _is_silent(key: String) -> bool:
	return (_paused and (_music_paused or not State.is_music(key))) or (_holding and State.follows_story(key))

func is_paused() -> bool:
	return _paused

func _sync() -> void:
	_awaited.clear()
	for key in players.keys():
		if not clock.tracks.has(key) or players[key].serial != clock.tracks[key].serial or players[key].rate != _rate_for(key):
			_release(key)
	for key in clock.tracks:
		var state: Dictionary = clock.tracks[key]
		if not players.has(key): _spawn(key, state)
		if players.has(key):
			var player: AudioStreamPlayer = players[key].node
			player.volume_linear = state.volume

func _rate_for(key: String) -> float:
	return clock.rate if State.follows_story(key) else 1.0

func _spawn(key: String, state: Dictionary) -> void:
	var asset: String = state.asset
	var stream := source(asset)
	if stream == null: return
	var rate := _rate_for(key)
	var pitch: float = state.pitch
	var position: float = state.position
	if rate != 1.0:
		if not voices.is_ready(asset, rate, stream):
			_awaited[key] = true
			return
		var prepared := voices.find(asset, rate)
		if prepared != null:
			stream = prepared
			position /= rate
		else:
			# Never wait forever for a file which cannot be decoded.
			pitch *= rate
	# The same imported clip may be looping music and a one-shot at the same time.
	var local := stream.duplicate() as AudioStream
	if local is AudioStreamWAV:
		local.loop_mode = AudioStreamWAV.LOOP_FORWARD if state.loop else AudioStreamWAV.LOOP_DISABLED
		local.loop_begin = roundi(state.loop_start * local.mix_rate) if state.loop else 0
		local.loop_end = roundi((state.loop_end if state.loop else local.get_length()) * local.mix_rate)
	elif local is AudioStreamOggVorbis or local is AudioStreamMP3:
		local.loop = state.loop
		local.loop_offset = state.loop_start if state.loop else 0.0
		if state.loop and state.loop_end < state.length:
			# These formats have no loop end, but they loop after a number of beats.
			local.beat_count = 1
			local.bpm = 60.0 / state.loop_end
	var player := AudioStreamPlayer.new()
	player.stream = local
	player.pitch_scale = pitch
	player.volume_linear = state.volume
	var bus := ""
	player.bus = Mixer.bus(key.get_slice(" ", 0))
	if state.pan != 0.0:
		bus = "NOVELICA_%d" % player.get_instance_id()
		AudioServer.add_bus()
		var index := AudioServer.bus_count - 1
		AudioServer.set_bus_name(index, bus)
		AudioServer.set_bus_send(index, player.bus)
		var effect := AudioEffectPanner.new()
		effect.pan = state.pan
		AudioServer.add_bus_effect(index, effect)
		player.bus = bus
	changing_players = true
	_host.add_child(player, false, Node.INTERNAL_MODE_BACK)
	changing_players = false
	players[key] = {"node": player, "serial": state.serial, "bus": bus, "rate": rate}
	player.play(position)
	player.stream_paused = _is_silent(key)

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
	_awaited.clear()
	_holding = false
	var rate: float = clock.rate
	clock = State.new()
	clock.rate = rate
