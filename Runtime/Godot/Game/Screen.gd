class_name NovelicaScreen
extends CanvasLayer
## One screen of a NovelicaGame, such as the title or the settings. Place it
## directly below the game. Its node name is the name which buttons open.

## Screen is opened by a button. Story lies over the running story while no
## screen is open, for example with a menu button.
@export_enum("Screen", "Story") var role := "Screen"
## Played while this screen is open, also under screens opened from it.
@export var music: AudioStream
@export_range(0.0, 100.0, 1.0, "suffix:%") var music_volume := 100.0

signal opened
signal closed

func is_screen() -> bool: return true

func set_open(value: bool) -> void:
	process_mode = Node.PROCESS_MODE_INHERIT if value else Node.PROCESS_MODE_DISABLED
	if visible == value: return
	visible = value
	if value: opened.emit()
	else: closed.emit()
