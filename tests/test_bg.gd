extends SceneTree

const Block = preload("res://Runtime/Godot/Block/Block.gd")
const Segment = preload("res://Runtime/Godot/Book/Segment.gd")
var failures := 0

func _initialize() -> void:
	call_deferred("run")

func check(value: bool, message: String) -> void:
	if not value:
		failures += 1
		push_error(message)

func solid(color: Color) -> ImageTexture:
	var image := Image.create(8,8,false,Image.FORMAT_RGBA8)
	image.fill(color)
	return ImageTexture.create_from_image(image)

func run() -> void:
	var red := solid(Color.RED)
	var blue := solid(Color.BLUE)
	var segment := Segment.new()
	var blocks: Array[Block] = []
	for i in 4:
		var block := Block.new()
		blocks.append(block)
		segment.add_child(block)
	blocks[0].bg_image = red
	blocks[0].bg_duration = 0.5
	blocks[1].bg_image = blue
	blocks[1].bg_duration = 0.8
	blocks[2].bg_image = blue
	blocks[2].bg_duration = 9.0
	blocks[3].bg_duration = 0.3 # Empty image explicitly clears the preceding Bg.
	root.add_child(segment)
	segment.set_process(false)
	var order: Array[int] = []
	segment.block_started.connect(func(index: int, _id: String):
		order.append(index)
		if index == 2:
			check(blocks[2].get_node("Bg").progress == 1.0 and blocks[2].get_playback_duration() == 0.0, "Unchanged Bg must not fade out or restart")
	)
	segment.play()
	check(blocks[0].get_node("Bg").material.get_shader_parameter("from_image") == null, "First Block starts from transparent")
	segment.advance(0.5)
	var bg = blocks[1].get_node("Bg")
	check(bg.material.get_shader_parameter("from_image") == red and bg.material.get_shader_parameter("to_image") == blue, "Next Bg transition must use the previous playback target automatically")
	segment.advance(0.4)
	check(is_equal_approx(bg.progress,0.5), "New Bg respects its configured Fade Duration")
	segment.advance(0.4)
	check(order == [0,1,2,3], "Unchanged Bg skips its transition and waiting time")
	check(not blocks[2].has_node("Bg") and not blocks[2].has_node("Objects"), "Zero-duration Block releases its display immediately")
	check(blocks[3].get_node("Bg").material.get_shader_parameter("from_image") == blue, "Clearing Bg fades from the previous image")
	segment.advance(0.3)
	check(not segment.playing and blocks[3].get_bg_image() == null, "Clearing Bg completes to transparent")
	segment.play()
	check(segment.current_index == 0 and blocks[0].get_node("Bg").material.get_shader_parameter("from_image") == null, "Replay must not leak the last Bg into the first Block")
	segment.stop()
	blocks[1].play()
	check(blocks[1].get_node("Bg").material.get_shader_parameter("from_image") == null, "Standalone Block preview remains independent")
	for property in blocks[1].get_property_list():
		check(not str(property.name).begins_with("background_") and property.name != "bg_from", "Retired fields must not be exported or saved")
	segment.queue_free()
	await process_frame
	# Load old scene data, then serialize only the new names without losing settings.
	var old_text := """[gd_scene load_steps=3 format=3]
[ext_resource type="Script" path="res://Runtime/Godot/Block/Block.gd" id="1"]
[ext_resource type="Texture2D" path="res://icon.svg" id="2"]
[node name="LegacyBlock" type="Control"]
script = ExtResource("1")
background_image = ExtResource("2")
background_from = ExtResource("2")
background_mask = ExtResource("2")
background_mask_channel = 1
background_duration = 2.5
background_softness = 0.2
"""
	var file := FileAccess.open("/tmp/novelica-bg-legacy.tscn",FileAccess.WRITE)
	file.store_string(old_text)
	file.close()
	var restored = load("/tmp/novelica-bg-legacy.tscn").instantiate()
	check(restored.bg_image == load("res://icon.svg") and restored.bg_mask == restored.bg_image, "Old saved image and mask must migrate")
	check(restored.bg_mask_channel == 1 and restored.bg_duration == 2.5 and is_equal_approx(restored.bg_softness,0.2), "Old saved transition parameters must migrate")
	var packed := PackedScene.new()
	check(packed.pack(restored) == OK, "Migrated Block packs")
	check(ResourceSaver.save(packed,"/tmp/novelica-bg-migrated.tscn") == OK, "Migrated Block saves")
	var saved := FileAccess.get_file_as_string("/tmp/novelica-bg-migrated.tscn")
	check(not saved.contains("background_") and not saved.contains("bg_from") and saved.contains("bg_image ="), "Save drops retired fields and uses Bg names")
	restored.free()
	print("Bg checks: %s (%d failures)" % ["PASS" if failures == 0 else "FAIL",failures])
	quit(0 if failures == 0 else 1)
