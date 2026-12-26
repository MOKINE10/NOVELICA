@tool
class_name NovelicaUiAction
extends "res://Runtime/Godot/UI/Data/UiItem.gd"
## One of the things a button does. They run from top to bottom.
const Actions = preload("res://Core/UI/UiActions.gd")
const Rules = preload("res://Core/Interaction/InputRules.gd")
# The words of the Inspector and those of UI.json.
const DO := {"New Game": "NewGame", "Continue": "Continue", "Open": "Open", "Close": "Close", "Back": "Back", "Title": "Title", "Delete Mode": "DeleteMode", "Reset Settings": "ResetSettings", "Quit": "Quit",
	"Set Variable": "SetVariable", "Submit": "Submit", "Next Page": "NextPage", "Previous Page": "PreviousPage", "Go To Segment": "GoTo", "Show Image": "ShowImage", "Play Sound": "PlaySound", "Open Link": "OpenLink", "Send Message": "SendMessage", "Show Toast": "Toast"}
# The values which an action can leave out.
const USUAL := {"music_fade": 0.0, "transition": -1.0, "target": "", "operation": "Set", "volume": 100.0, "payload": {}, "question": "", "condition": ""}

@export_enum("Open", "Close", "Submit", "Next Page", "Previous Page", "Set Variable", "Go To Segment", "Show Image", "Play Sound", "Open Link", "Show Toast", "Send Message", "New Game", "Continue", "Back", "Title", "Delete Mode", "Reset Settings", "Quit") var action := "Open":
	set(value):
		action = value
		notify_property_list_changed()
## A Panel under UILayer/Root, such as Phone/Messages, or a screen of the game.
## Close without a target closes the Panel around the button.
@export var target := ""
## The answer of the Input Panel around the button: true, 3 or a text. Empty
## gives the answers of all elements in it which have an Answer Name.
@export var value := "true"
@export var variable := ""
@export_enum("Set", "Add", "Subtract", "Multiply", "Divide") var operation := "Set"
@export var expression := ""
## The Segment ID, as shown in its Inspector.
@export var segment := ""
@export var picture: Texture2D
@export var sound: AudioStream
@export_range(0, 200, 1, "suffix:%") var volume := 100.0
## Begins with https://. {name} becomes the value of a variable. The player is always asked first.
@export var link := "https://"
@export_multiline var text := ""
@export var message := ""
## A JSON object.
@export var payload := "{}"
## The music of the screen fades away in this time before the story begins.
@export_range(0.0, 10.0, 0.1, "or_greater", "suffix:s") var music_fade := 0.0
## The time to fade to black and back. 0 changes at once, and -1 takes the time
## of the game.
@export_range(-1.0, 10.0, 0.1, "or_greater", "suffix:s") var transition := -1.0
## Asked before this action. Empty does it at once.
@export var question := ""
## Skipped while this is not true, for example score >= 3. Empty always does it.
@export var condition := ""

func _validate_property(property: Dictionary) -> void:
	if property.usage & PROPERTY_USAGE_SCRIPT_VARIABLE and property.name not in ["action", "question", "condition"] and not Actions.FIELDS[DO[action]].has(property.name): property.usage &= ~PROPERTY_USAGE_EDITOR

# As an entry of actions in UI.json, with pictures and sounds themselves.
func entry() -> Dictionary:
	var result := {"do": DO[action]}
	for key in Actions.FIELDS[result.do].merged(Actions.COMMON):
		var now: Variant = get(key)
		if key == "value":
			if value.strip_edges().is_empty(): continue
			now = Rules.literal(value)
		elif key == "payload":
			now = JSON.parse_string(payload)
			if not now is Dictionary: now = {}
		if not USUAL.has(key) or now != USUAL[key]: result[key] = now
	return result

# A list of them, ready for Actions.run().
static func entries(list: Array) -> Array:
	return list.filter(func(item): return item != null).map(func(item): return item.entry())

# asset: turns the place of a file into what Godot loads from it.
static func from(data: Dictionary, asset: Callable) -> Resource:
	var result = load("res://Runtime/Godot/UI/Data/UiAction.gd").new()
	result.action = DO.find_key(data.do)
	if data.do == "Submit" and not data.has("value"): result.value = ""
	for key in data:
		match key:
			"do": pass
			"picture", "sound": result.set(key, asset.call(data[key]))
			"payload": result.payload = JSON.stringify(data[key])
			"value": result.value = written(data[key])
			_: result.set(key, data[key])
	return result

# A value as it is typed, so that a text which looks like a number stays a text.
static func written(from_value: Variant) -> String:
	if from_value is String: return "\"%s\"" % from_value if not Rules.literal(from_value) is String or Rules.literal(from_value) != from_value else from_value
	return str(Rules.number(from_value) if from_value is float else from_value)
