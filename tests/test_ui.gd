extends SceneTree
const Book = preload("res://Runtime/Godot/Book/Book.gd")
const Section = preload("res://Runtime/Godot/Book/Section.gd")
const Segment = preload("res://Runtime/Godot/Book/Segment.gd")
const Block = preload("res://Runtime/Godot/Block/Block.gd")
const Entry = preload("res://Runtime/Godot/Block/BlockEntry.gd")
const Command = preload("res://Runtime/Godot/UI/UiControl.gd")
const Actions = preload("res://addons/novelica_block/BlockActions.gd")
var failures := 0
func _initialize() -> void:call_deferred("run")
func check(ok: bool,message: String) -> void:
	if not ok:
		failures+=1
		push_error(message)
func run() -> void:
	var book:=Book.new()
	book.size=Vector2(1920,1080)
	var section:=Section.new()
	book.add_child(section)
	book.first_section_id=section.section_id
	var blocks: Array[Block]=[]
	for i in 3:
		var segment:=Segment.new()
		section.add_child(segment)
		var block:=Block.new()
		segment.add_child(block)
		var entry:=Entry.new()
		entry.kind="main_text"
		entry.display_name="Main"
		entry.layer=20
		entry.offset=0.5
		entry.window_fade_enabled=true
		entry.window_fade_duration=1.0
		block.objects.assign([entry])
		blocks.append(block)
	var hide:=Command.new()
	hide.action=Command.Action.HIDE
	var show:=Command.new()
	show.action=Command.Action.FADE_IN
	show.fade_duration=0.5
	show.sync_text_window_appearance=true
	# Intentionally reverse declaration order: execution must follow start times.
	blocks[0].ui_controls.assign([show,hide])
	root.add_child(book)
	book.set_process(false)
	for i in 3:await process_frame
	var ui=book.get_ui_layer()
	check(ui!=null and ui.layer==128,"Mandatory UI has separate top CanvasLayer")
	book.play()
	ui._process(0.0)
	check(ui.seek_bar.value==0.0,"Seek bar starts at its left edge")
	check(not ui.seek_bar.visible,"Immediate Hide applies")
	check(blocks[0].get_playback_duration()==2.0,"UI duration includes Offset plus Window Fade plus UI Fade")
	book.advance(1.4)
	ui._process(0.0)
	check(ui.seek_bar.value==0.0,"Seek position stays fixed while Segment effects advance")
	check(not ui.seek_bar.visible,"Sync waits for window appearance")
	book.advance(0.1)
	check(ui.seek_bar.visible and is_zero_approx(ui.seek_bar.modulate.a),"UI fade starts after window reaches 100 percent")
	book.advance(0.25)
	check(is_equal_approx(ui.seek_bar.modulate.a,0.5),"UI uses playback clock")
	book.advance(0.25)
	check(ui.seek_bar.modulate.a==1.0,"UI fade reaches its end")
	ui._process(0.0)
	check(is_equal_approx(ui.seek_bar.value,1.0),"Segment switch advances exactly one interval")
	var parent:=Control.new()
	parent.name="Buttons"
	ui.ui_root.add_child(parent)
	var child:=Button.new()
	parent.add_child(child)
	var custom:=Command.new()
	custom.target=Command.Target.CUSTOM
	custom.target_path=NodePath("Buttons")
	custom.action=Command.Action.HIDE
	ui.begin_command(custom)
	check(not child.is_visible_in_tree(),"Parent hide applies to descendants")
	custom.action=Command.Action.FADE_IN
	ui.begin_command(custom)
	ui.step_command(custom,custom.duration()/2.0)
	check(child.is_visible_in_tree() and is_equal_approx(parent.modulate.a,0.5),"Parent opacity controls descendant rendering")
	var snapshot: Dictionary = ui.capture_state()
	check(snapshot.has(".") and snapshot.has("SeekBar") and snapshot.has("Buttons"),"UI state uses paths relative to Root")
	for id in snapshot:
		check(id is String and snapshot[id].modulate is Array and snapshot[id].modulate.size()==4,"No Control or Color is needed to identify and restore UI")
	var other = load("res://Runtime/Godot/UI/UILayer.tscn").instantiate()
	root.add_child(other)
	var replacement := Control.new()
	replacement.name = "Buttons"
	replacement.modulate = Color(0.25, 1, 0.5, 0.75)
	other.ui_root.add_child(replacement)
	var transferred: Dictionary = JSON.parse_string(JSON.stringify(snapshot))
	other.restore_state(transferred)
	check(replacement.modulate==parent.modulate,"A second UI tree restores a JSON snapshot even with a missing child")
	other.reset_state()
	check(replacement.modulate==Color(0.25, 1, 0.5, 0.75),"Reset keeps the receiving tree's authored state")
	other.free()
	ui.reset_state()
	check(parent.visible and parent.modulate.a==1.0,"Reset restores authored UI state")
	check(book.seek_segment(2) and section.current_index==2 and section.get_current_segment().get_current_block().elapsed==0.0,"Seek jumps directly to Segment start")
	check(book.seek_segment(0) and section.current_index==0 and not ui.seek_bar.visible,"Backward seek cancels previous UI effects and restarts destination")
	ui.seek_bar.set_value_no_signal(1.6)
	check(ui.seek_bar.value==2.0,"Slider snaps to the nearest Segment boundary")
	ui._request_seek(ui.seek_bar.value)
	for i in 3:await process_frame
	check(section.current_index==2,"Snapped slider position selects its Segment")
	book.advance(0.75)
	ui._process(0.0)
	check(ui.seek_bar.value==2.0,"Final Segment stays at its boundary until completion")
	book.advance(0.75)
	ui._process(0.0)
	check(ui.seek_bar.value==ui.seek_bar.max_value,"Completion reaches the right edge")
	ui._request_seek(3.0)
	for i in 3:await process_frame
	check(section.current_index==2 and blocks[2].elapsed==0.0,"Right edge seeks to final Segment start")
	check(ui.seek_bar.position==Vector2(240,756) and ui.seek_bar.size.x==1440,"Default seek bar touches the window top and matches its width")
	check(not book.seek_segment(9),"Invalid seek is rejected")
	var preview_segment=section.get_segments()[0]
	preview_segment.preview_block(0)
	blocks[0].set_process(false)
	blocks[0].play()
	check(not ui.seek_bar.visible,"Block-only playback runs its UI Controls")
	blocks[0].advance(1.75)
	ui._process(0.0)
	check(is_equal_approx(ui.seek_bar.modulate.a,0.5) and ui.seek_bar.value==0.0,"Block-only playback runs UI Fade while retaining Segment position")
	ui._request_seek(1.2)
	for i in 3:await process_frame
	check(book.playing and section.current_index==1 and not blocks[0].playing,"Seeking from Block-only playback hands control back to Book")
	var copied=Actions.clone_data(Actions.snapshot(blocks[0]))
	check(copied.ui_controls[0]!=show,"Block copying isolates UI control resources")
	show.text_window_label="Missing"
	check(show.start_time(blocks[0].objects)<0,"Missing window cannot trigger sync")
	show.text_window_label="Main"
	blocks[0].objects[0].window_fade_in=false
	check(show.start_time(blocks[0].objects)<0,"Fade Out never satisfies a fully-appeared window")
	blocks[0].objects[0].window_fade_in=true
	custom.action=Command.Action.HIDE
	blocks[2].ui_controls.assign([custom])
	var next_section:=Section.new()
	for i in 2:
		var segment:=Segment.new()
		var block:=Block.new()
		var entry:=Entry.new()
		entry.offset=1.0
		block.objects.assign([entry])
		segment.add_child(block)
		next_section.add_child(segment)
	section.next_section_id=next_section.section_id
	book.add_child(next_section)
	for i in 3:await process_frame
	book.play()
	book.advance(5.0)
	check(book.get_current_section()==next_section and not parent.visible,"UI state carries into the next Section")
	book.seek_segment(1)
	check(not parent.visible,"Seek retains UI state inherited from previous Section")
	book.reset_preview()
	check(parent.visible,"Reset restores original authored UI state across Section seeks")
	book.queue_free()
	await process_frame
	print("UI checks: %s (%d failures)"%["PASS" if failures==0 else "FAIL",failures])
	quit(0 if failures==0 else 1)
