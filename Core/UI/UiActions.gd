@tool
extends RefCounted
# The actions of ui_version 1. Only scenes which were saved then still have
# them, until UiUpgrade.gd turns them into links.
# {name: {field: what it holds, with ? when it may be left out}}
const FIELDS := {"NewGame": {"music_fade": "number?", "transition": "number?"}, "Continue": {}, "Open": {"target": "text"}, "Close": {"target": "text?"}, "Back": {}, "Title": {}, "DeleteMode": {}, "ResetSettings": {}, "Quit": {},
	"SetVariable": {"variable": "name", "operation": "operation?", "expression": "formula"}, "Submit": {"value": "value?"}, "NextPage": {}, "PreviousPage": {}, "GoTo": {"segment": "text"},
	"ShowImage": {"picture": "text"}, "PlaySound": {"sound": "text", "volume": "number?"}, "OpenLink": {"link": "link"},
	"SendMessage": {"message": "text", "payload": "object?"}, "Toast": {"text": "text"}}
# Any action can have these. question is asked first, condition skips the action.
const COMMON := {"question": "text?", "condition": "formula?"}
