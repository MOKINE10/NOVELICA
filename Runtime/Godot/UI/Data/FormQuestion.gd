@tool
class_name NovelicaFormQuestion
extends "res://Runtime/Godot/UI/Data/UiItem.gd"
## One question of a form. Its answer is stored as variable_name.

@export var name := ""
@export_enum("Choice", "Toggle", "Dropdown", "Text", "Slider", "Scene") var type := "Choice":
	set(value):
		type = value
		notify_property_list_changed()
@export_multiline var label := ""
## One per line. Choice and Dropdown: "Text" or "Text | Value". Toggle: "Text | key".
## Scene: one button per line which takes the number of the shown scene, such as "1st".
@export_multiline var options := ""
## The page cannot be left without an answer.
@export var required := true
@export var placeholder := ""
## 0 means no limit.
@export_range(0, 1000, 1, "or_greater") var max_length := 0
## More than one line gives a larger field.
@export_range(1, 12) var lines := 1
## Accept numbers only and answer with a number.
@export var numeric := false
@export var min_value := 0.0
@export var max_value := 100.0
@export var step := 1.0
@export var initial := 50.0
## The names of the Sections whose Segments are offered, one per line. Empty offers
## all of the Book. Those from the running one on are left out.
@export_multiline var sections := ""

const OF := {"options": ["Choice", "Toggle", "Dropdown", "Scene"], "sections": ["Scene"], "placeholder": ["Dropdown", "Text"], "max_length": ["Text"], "lines": ["Text"], "numeric": ["Text"],
	"min_value": ["Slider"], "max_value": ["Slider"], "step": ["Slider"], "initial": ["Slider"], "required": ["Choice", "Toggle", "Dropdown", "Text", "Scene"]}

func _validate_property(property: Dictionary) -> void:
	if OF.has(property.name) and type not in OF[property.name]: property.usage &= ~PROPERTY_USAGE_EDITOR
