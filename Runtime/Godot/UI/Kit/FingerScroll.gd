@tool
extends RefCounted
# A finger scrolls a list by its entries. Godot's buttons keep the movement for
# themselves, so those inside something which scrolls hand it on.

# A finger never rests exactly where it came down. Up to here it still presses.
const SLACK := 20

# Call it before the button enters the tree.
static func hand_on(button: BaseButton) -> void: button.tree_entered.connect(_entered.bind(button))

static func _entered(button: BaseButton) -> void:
	if Engine.is_editor_hint(): return
	var parent := button.get_parent()
	while parent is Control:
		if parent is ScrollContainer or parent is NovelicaList:
			button.mouse_filter = Control.MOUSE_FILTER_PASS
			if parent is ScrollContainer: parent.scroll_deadzone = SLACK
			return
		if parent.top_level: return
		parent = parent.get_parent()
