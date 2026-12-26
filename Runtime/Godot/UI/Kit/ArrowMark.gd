@tool
extends Control
# The arrow at the right end of a button which offers a list. It lies over the
# button, so that it stays in its place however long the text is.
const TEXT := "▼"

# A file in Assets, or null for the character.
var picture: Texture2D
# Its height. 0 is that of the text.
var height := 0.0

func _init() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	set_anchors_preset(PRESET_FULL_RECT)

func _enter_tree() -> void:
	if not get_parent().draw.is_connected(queue_redraw): get_parent().draw.connect(queue_redraw)

func _exit_tree() -> void:
	if get_parent().draw.is_connected(queue_redraw): get_parent().draw.disconnect(queue_redraw)

# The room it takes.
func measure() -> Vector2:
	var button: Button = get_parent()
	var high := height if height > 0.0 else float(button.get_theme_font_size("font_size"))
	if picture != null: return Vector2(high * picture.get_width() / maxf(1.0, picture.get_height()), high)
	return Vector2(button.get_theme_font("font").get_string_size(TEXT, HORIZONTAL_ALIGNMENT_LEFT, -1, int(high)).x, high)

func _draw() -> void:
	var button: Button = get_parent()
	var room := measure()
	var place := Vector2(button.size.x - button.get_theme_stylebox("normal").get_margin(SIDE_RIGHT) - room.x, (button.size.y - room.y) * 0.5)
	if picture != null:
		draw_texture_rect(picture, Rect2(place, room), false)
		return
	var font := button.get_theme_font("font")
	var line := font.get_height(int(room.y))
	var state: String = {BaseButton.DRAW_HOVER: "font_hover_color", BaseButton.DRAW_PRESSED: "font_pressed_color", BaseButton.DRAW_HOVER_PRESSED: "font_hover_pressed_color",
		BaseButton.DRAW_DISABLED: "font_disabled_color"}.get(button.get_draw_mode(), "font_focus_color" if button.has_focus() else "font_color")
	draw_string(font, Vector2(place.x, (button.size.y - line) * 0.5 + font.get_ascent(int(room.y))), TEXT, HORIZONTAL_ALIGNMENT_LEFT, -1, int(room.y), button.get_theme_color(state))
