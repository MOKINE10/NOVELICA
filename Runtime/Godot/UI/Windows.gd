extends RefCounted
# Windows over everything else: a question with buttons, and a large picture.
# The caller adds them to the tree and frees them.
const PartBox = preload("res://Runtime/Godot/UI/Kit/PartBox.gd")
const UiSound = preload("res://Runtime/Godot/Audio/UiSound.gd")
const LAYER := 240

# buttons: [[text, Callable or an empty one]]. close is called before them.
# around: whose Themes count.
static func question(styles: RefCounted, design: int, around: Control, message: String, buttons: Array, close: Callable) -> CanvasLayer:
	var result := CanvasLayer.new()
	result.layer = LAYER
	var shade := ColorRect.new()
	shade.color = Color(0, 0, 0, 0.6)
	result.add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center := CenterContainer.new()
	var frame: Dictionary = styles.design("Dialog%d" % clampi(design, 1, 2))
	center.theme = around.theme
	result.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var panel := PanelContainer.new()
	styles.dress(panel, frame.window.drawn, around)
	center.add_child(panel)
	var column := PartBox.new()
	column.rules = frame.window
	panel.add_child(column)
	var label := Label.new()
	label.text = message
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	styles.dress(label, frame.text.drawn, around)
	label.set_meta(PartBox.PART, "text")
	column.add_child(label)
	var row := PartBox.new()
	row.rules = frame.buttons
	row.set_meta(PartBox.PART, "buttons")
	column.add_child(row)
	for item in buttons:
		var button := Button.new()
		button.text = item[0]
		styles.dress(button, frame.button.drawn, around)
		button.set_meta(PartBox.RULES, frame.button)
		button.custom_minimum_size = Vector2(frame.button.size[0], frame.button.size[1])
		button.pressed.connect(func():
			UiSound.play(UiSound.from(frame.button.sound), button.get_tree())
			close.call()
			if item[1].is_valid(): item[1].call())
		row.add_child(button)
	return result

static func picture(texture: Texture2D, close: Callable) -> CanvasLayer:
	var result := CanvasLayer.new()
	result.layer = LAYER
	var back := ColorRect.new()
	back.color = Color.BLACK
	back.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	back.gui_input.connect(func(event: InputEvent):
		if event is InputEventMouseButton and event.pressed and event.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]:
			back.accept_event()
			close.call())
	result.add_child(back)
	back.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var image := TextureRect.new()
	image.texture = texture
	image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	image.mouse_filter = Control.MOUSE_FILTER_IGNORE
	back.add_child(image)
	image.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return result
