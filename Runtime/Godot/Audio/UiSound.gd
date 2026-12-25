extends RefCounted
# A short sound of the UI. It goes on when the screen which played it has closed.
const Mixer = preload("res://Runtime/Godot/Audio/Mixer.gd")
const GodotAssets = preload("res://Runtime/Godot/Text/GodotAssets.gd")

static func play(stream: AudioStream, tree: SceneTree, volume := 100.0) -> void:
	if stream == null or tree == null or Engine.is_editor_hint(): return
	var player := AudioStreamPlayer.new()
	player.stream = stream
	player.bus = Mixer.bus("SE")
	player.volume_linear = volume / 100.0
	tree.root.add_child(player)
	player.finished.connect(player.queue_free)
	player.play()

# place: of the file in Assets, as Style.json and Screens.json have it.
static func from(place: String) -> AudioStream:
	if place.is_empty(): return null
	var path := GodotAssets.runtime_path(place)
	var result: AudioStream = load(path) as AudioStream if ResourceLoader.exists(path) else null
	if result == null: push_error("Missing sound: " + path)
	return result
