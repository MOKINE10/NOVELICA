@tool
extends Resource
const GodotAssets = preload("res://Runtime/Godot/Text/GodotAssets.gd")

@export var label_name := "":
	set(value):
		label_name = value
		emit_changed()

## Exact resource path, not a filename pattern. Images are loaded only when selected.
@export_file("*.png", "*.webp", "*.jpg", "*.svg") var material := "":
	set(value):
		material = GodotAssets.current_path(value)
		emit_changed()

## Reserved for future game flags. Blank is true; nonblank is unresolved for now.
@export_multiline var condition := "":
	set(value):
		condition = value
		emit_changed()
