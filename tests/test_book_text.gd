extends SceneTree
const Text = preload("res://Runtime/Godot/Text/BookText.gd")
const Values = preload("res://Runtime/Godot/Text/Values.gd")
var failures := 0
func _initialize() -> void: call_deferred("run")
func check(ok: bool, message: String) -> void:
	if not ok: failures+=1; push_error(message)
func run() -> void:
	var text:=Text.new()
	var book=load("res://Examples/BookDemo.tscn").instantiate()
	book.autoplay=false
	var detailed=book.get_node("LastPudding/Segment1/Block1")
	detailed.objects[0].text="\n  日本語 [タグ] \\\n[/W]は本文\n\n末尾改行\n"
	detailed.objects[0].speaker="話者 [A] \"引用\""
	detailed.objects[0].speaker_offset_x=17.5
	detailed.objects[0].window_position=Vector2(123,456)
	var gradient:=GradientTexture2D.new()
	gradient.gradient=Gradient.new()
	gradient.width=32; gradient.height=16
	for kind in ["image","sub_text","general","main_text"]:
		var entry=load("res://Runtime/Godot/Block/BlockEntry.gd").new()
		entry.kind=kind
		entry.display_name="Label ["+kind+"]"
		entry.layer=3+detailed.objects.size()
		entry.image=gradient
		entry.text="  quotes \"[]\"\nsecond line\\"
		entry.font_color=Color(0.123456,0.234567,0.345678,0.456789)
		entry.scene=load("res://Runtime/Godot/Display/TextureDisplay.tscn")
		entry.capture_size=Vector2(321,456)
		entry.window_image=gradient
		entry.quake_enabled=true
		entry.q_decay_enabled=false
		entry.slide_enabled=true
		entry.slide_type=3
		detailed.objects.append(entry)
	detailed.inspector_order=PackedInt32Array([6,2,0,3,1,5,4])
	root.add_child(book)
	book.set_process(false)
	for i in 3: await process_frame
	var files:=text.export_files(book)
	check(text.error.is_empty(),"Export: " + text.error)
	if files.is_empty(): book.free(); quit(1); return
	check(files.has("Bell.txt") and files.has("Sprint.txt") and files.has("LastPudding.txt"),"Section names are readable scenario filenames")
	check(str(files.get("Bell.txt","")).count("[Segment ")==2 and str(files.get("Bell.txt","")).count("[Block ")==4,"One Section TXT contains all its Segments and Blocks")
	check_readable_scenarios(files)
	check_plain_text(files)
	var restored=text.import_files(files)
	check(restored!=null,"Import: " + text.error)
	if restored==null: book.free(); quit(1); return
	root.add_child(restored)
	restored.set_process(false)
	for i in 3: await process_frame
	var codec:=Values.new()
	for si in book.get_sections().size():
		var original_section=book.get_sections()[si]
		var imported_section=restored.get_sections()[si]
		check(original_section.section_id==imported_section.section_id and original_section.next_section_id==imported_section.next_section_id,"Section links survive")
		for gi in original_section.get_segments().size():
			var original=original_section.get_segments()[gi].get_blocks()
			var imported=imported_section.get_segments()[gi].get_blocks()
			for bi in original.size():
				check(codec.properties(original[bi].objects[0])==codec.properties(imported[bi].objects[0]),"Main Text properties survive %d/%d/%d"%[si,gi,bi])
				for original_entry in original[bi].objects:
					var imported_entry: Resource
					for candidate in imported[bi].objects:
						if candidate.display_name==original_entry.display_name: imported_entry=candidate
					check(imported_entry!=null and codec.properties(original_entry)==codec.properties(imported_entry),"All object properties survive: " + original_entry.display_name)
	check(restored.play(),"Imported Book plays")
	restored.advance(100)
	check(restored.completed,"Imported Book completes route")
	var folder: String="/tmp/book_text_test_"+Crypto.new().generate_random_bytes(6).hex_encode()
	check(text.save_book(book,folder),"Save: " + text.error)
	var manifest: Dictionary=JSON.parse_string(files["Book.json"])
	var path: String=manifest.sections[1].scenario
	var changed: String=files[path].replace("チャイム！","書き換えた本文！").replace(" [FI]0.15 [FT]Linear", "")
	var handle:=FileAccess.open(folder.path_join(path),FileAccess.WRITE)
	handle.store_string(changed); handle.close()
	check(not text.save_book(book,folder) and text.error.contains("changed outside"),"External edits block automatic overwrite")
	var edited=text.load_book(folder)
	check(edited!=null,"Reload edited TXT: " + text.error)
	if edited!=null:
		var entry=edited.get_node("Bell").get_segments()[0].get_blocks()[0].objects[0]
		check(entry.text=="書き換えた本文！" and not entry.fade_enabled,"TXT changes body and removes Fade, overriding cached JSON")
		edited.free()
	var broken:=files.duplicate()
	broken[path]=str(files[path]).replace("[FI]0.15", "[FI]nope")
	var invalid=text.import_files(broken)
	check(invalid==null and text.error.contains(path+":"),"Invalid TXT reports filename and line")
	if invalid!=null: invalid.free()
	for suffix in ["[Block duplicate]\n[Block duplicate]\n", "[Block]\n[W Main]\na\n[/W]\n[W Main]\nb\n[/W]\n", "[Block]\n[W Main]\na\n[/W]\n[O Picture] [Type]Img [L]20\n", "[Block]\n[Bg]missing_asset_xyz\n"]:
		broken=files.duplicate()
		broken[path]=str(files[path])+suffix
		invalid=text.import_files(broken)
		check(invalid==null and text.error.contains(path+":"),"Duplicate IDs/labels/layers and missing assets reject the import")
		if invalid!=null: invalid.free()
	broken=files.duplicate()
	broken[path]=str(files[path])+"[Segment]\n[Block]\n[W Main]\n新しいブロック\n[/W]\n"
	var added=text.import_files(broken)
	check(added!=null,"ID-less Segment and Block can be added: " + text.error)
	if added!=null:
		var added_segment=added.get_node("Bell").get_segments().back()
		check(added_segment.segment_id.length()==16 and added_segment.get_blocks()[0].block_id.length()==16,"New IDs are generated independently of order")
		added.free()
	broken=files.duplicate()
	broken["Direction/Blocks.json"]="{\"bad\":5}"
	invalid=text.import_files(broken)
	check(invalid==null and not text.error.is_empty(),"Malformed JSON structure is rejected without applying changes")
	if invalid!=null: invalid.free()
	book.free(); restored.free()
	print("Book TXT checks: %s (%d failures)"%["PASS" if failures==0 else "FAIL",failures])
	quit(0 if failures==0 else 1)

func check_plain_text(files: Dictionary) -> void:
	var text := Text.new()
	var draft := files.duplicate()
	var path := "Bell.txt"
	var windows: Dictionary=JSON.parse_string(files["Database/Windows.json"])
	windows["Main Text 2"]={"layer":21,"font_size":43}
	draft["Database/Windows.json"]=JSON.stringify(windows)
	draft[path] += """[Block]
[スウ]
[W "Main Text 2"] [L]25
前の台詞
[/W] [FO]1.0
[Segment]
****************************************
[Block]
[シキネ]
ねえ、何を書いてるの？

****************************************
[Block]
[スウ]
……ひみつ。

[Segment]
[Block]
うーん、教えてくれないものなんだなあ……

[Block]
誰かに聞いてみようかな？"""
	var book=text.import_files(draft)
	check(book!=null,"Read plain dialogue and narration: "+text.error)
	if book==null: return
	var segments=book.get_node("Bell").get_segments()
	var blocks=segments[-2].get_blocks()+segments[-1].get_blocks()
	var speakers := ["シキネ","スウ","",""]
	var bodies := ["ねえ、何を書いてるの？","……ひみつ。","うーん、教えてくれないものなんだなあ……","誰かに聞いてみようかな？"]
	check(segments.size()==4 and blocks.size()==4,"Draft appends two Segments and four Blocks")
	var normalized := text.export_files(book)
	check(not normalized.is_empty(),"Export normalized draft: "+text.error)
	if normalized.is_empty(): book.free(); return
	var details: Dictionary=JSON.parse_string(normalized["Direction/Blocks.json"])
	for i in 4:
		var block=blocks[i]
		var entry=block.objects[0]
		check(block.objects.size()==1 and entry.kind=="main_text" and entry.speaker==speakers[i] and entry.text==bodies[i],"Draft speaker and text %d"%i)
		check(entry.display_name=="Main Text 2" and entry.layer==21 and entry.font_size==43 and not entry.fade_enabled,"Only registered defaults carry over")
		check(block.wait==0 and block.bg_image==null,"Draft adds no Wait or Bg")
		check(normalized[path].contains("[Block "+block.block_id+"]\n["+('""' if speakers[i]=="" else speakers[i])+']\n[W "Main Text 2"]\n'+bodies[i]+"\n[/W]"),"Canonical TXT %d"%i)
		check(details[block.block_id].objects.has(entry.display_name),"Draft has regular Block metadata")
	var restored=text.import_files(normalized)
	check(restored!=null,"Reload normalized draft: "+text.error)
	if restored!=null:
		var last=restored.get_node("Bell").get_segments().back().get_blocks().back()
		check(last.block_id==blocks.back().block_id and last.objects[0].text==bodies.back(),"Draft ID and last line survive reload")
		restored.free()
	book.free()
	var scenario=Text.Scenario.new()
	var parsed=scenario.parse("[Segment]\r\n[Block]\r\n  本文 [語]\r\n\r\n次の行\r\n\r\n[Wait]1.5","draft.txt")
	check(not parsed.is_empty(),"A new Book needs no window registration: "+scenario.error)
	if not parsed.is_empty():
		var block=parsed[0].get_blocks()[0]
		check(block.objects[0].text=="  本文 [語]\n\n次の行" and block.wait==1.5,"Keep internal blank lines and parse trailing tags")
		check(block.objects[0].display_name=="Main" and block.objects[0].layer==20,"Built-in Main starts at Layer 20")
		parsed[0].free()
	for bad in ["本文","[Segment]\n本文","[Segment]\n[Block]\n[W Unknown]\n本文\n[/W]","[Segment]\n[Block]\n本文\n[Wait]bad"]:
		scenario=Text.Scenario.new()
		check(scenario.parse(bad,"draft.txt").is_empty() and scenario.error.begins_with("draft.txt:"),"Keep validation for misplaced text and invalid tags")

func check_readable_scenarios(files: Dictionary) -> void:
	var text := Text.new()
	var legacy := files.duplicate()
	var divider := "*".repeat(40)+"\n"
	var bell_txt: String=files["Bell.txt"]
	check(bell_txt.begins_with(divider+"[Segment ") and bell_txt.count(divider+"[Segment ")==2 and bell_txt.count(divider+"[Block ")==4,"Each Segment and Block starts with a 40-star divider")
	var manifest: Dictionary=JSON.parse_string(legacy["Book.json"])
	var old_paths := []
	for section in manifest.sections:
		var path: String="Scenario/%s.txt" % (section.name if section.name == "Bell" else section.properties.section_id)
		legacy[path]=legacy[section.scenario].replace(divider+"[Segment ","[Segment ")
		legacy.erase(section.scenario)
		section.scenario=path
		old_paths.append(path)
	legacy["Book.json"]=JSON.stringify(manifest,"\t")+"\n"
	var folder := "/tmp/book_text_names_"+Crypto.new().generate_random_bytes(6).hex_encode()
	check(text.write_transaction(folder,legacy),"Stage legacy filenames")
	var book=text.load_book(folder)
	check(book!=null,"Read old ID-based scenarios: " + text.error)
	if book==null: return
	var conflict := folder.path_join("Bell.txt")
	var draft := FileAccess.open(conflict, FileAccess.WRITE)
	draft.store_string("Unmanaged draft")
	draft.close()
	check(not text.save_book(book,folder) and text.error.contains("Untracked"),"Do not overwrite root TXT during migration")
	check(FileAccess.get_file_as_string(conflict)=="Unmanaged draft" and text.read_files(folder)==legacy,"Both copies survive a blocked migration")
	DirAccess.remove_absolute(conflict)
	check(text.save_book(book,folder),"Migrate legacy scenarios: " + text.error)
	for path in old_paths: check(not FileAccess.file_exists(folder.path_join(path)),"Retire migrated legacy filename")
	check(FileAccess.file_exists(folder.path_join("Bell.txt")),"Migration writes readable filename")
	var bell=book.get_node("Bell")
	var identity: String=bell.section_id
	bell.name="放課後のチャイム"
	check(text.save_book(book,folder),"Save Japanese Section rename: " + text.error)
	check(not FileAccess.file_exists(folder.path_join("Bell.txt")),"Rename retires old managed filename")
	var path := folder.path_join("放課後のチャイム.txt")
	var source := FileAccess.get_file_as_string(path)
	check(source==bell_txt,"Legacy TXT gains Segment dividers once and stays identical after another save")
	var handle := FileAccess.open(path,FileAccess.WRITE)
	handle.store_string(source.replace("チャイム！","人間が編集した本文！")); handle.close()
	check(not text.save_book(book,folder) and text.error.contains("changed outside"),"Named scenarios still protect external edits")
	book.free()
	book=text.load_book(folder)
	check(book!=null,"Read manually edited Japanese filename: " + text.error)
	if book==null: return
	bell=book.get_node("放課後のチャイム")
	check(bell.section_id==identity and book.first_section_id==identity,"Renaming retains Section identity and routing")
	check(bell.get_segments()[0].get_blocks()[0].objects[0].text=="人間が編集した本文！","Named TXT edits restore the body")
	bell.name="bell"
	check(text.save_book(book,folder),"Save ASCII rename: " + text.error)
	bell.name="Bell"
	check(text.save_book(book,folder),"Save case-only rename: " + text.error)
	var existing := FileAccess.get_file_as_string(folder.path_join("Bell.txt"))
	bell.name="Draft"
	handle=FileAccess.open(folder.path_join("Draft.txt"),FileAccess.WRITE)
	handle.store_string("An unrelated writer's draft"); handle.close()
	check(not text.save_book(book,folder) and text.error.contains("Untracked"),"Never overwrite unrelated files during rename")
	check(FileAccess.get_file_as_string(folder.path_join("Bell.txt"))==existing,"Rejected rename leaves original scenario intact")
	bell.name="sprint"
	check(text.export_files(book).is_empty() and text.error.contains("same TXT filename"),"Reject case-insensitive filename collisions")
	check(Text.scenario_path("日本語 ? 場面.")=="日本語 _ 場面.txt","Sanitize filesystem characters while preserving readable Japanese")
	check(Text.scenario_path("CON")=="_CON.txt","Avoid Windows device filenames")
	book.free()
	# A failed replacement must restore both overwritten and retired files.
	text=Text.new()
	var rollback_folder := folder.path_join("rollback")
	check(text.write_transaction(rollback_folder,{"Old.txt":"original","Book.json":"old manifest"}),"Stage rollback fixture")
	DirAccess.make_dir_recursive_absolute(rollback_folder.path_join("blocked"))
	check(not text.write_transaction(rollback_folder,{"New.txt":"new","Book.json":"new manifest","blocked":"cannot replace a directory"},["Old.txt"]),"Replacement failure is reported")
	check(FileAccess.get_file_as_string(rollback_folder.path_join("Old.txt"))=="original" and FileAccess.get_file_as_string(rollback_folder.path_join("Book.json"))=="old manifest" and not FileAccess.file_exists(rollback_folder.path_join("New.txt")),"Failed migration restores the previous bundle")
