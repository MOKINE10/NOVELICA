extends SceneTree

class Fake:
	extends "res://Examples/BackendAdapter.gd"
	var requests := []
	var fail := false
	func _post(url: String, headers: PackedStringArray, body: Dictionary) -> Dictionary:
		requests.append([url, headers, body])
		await get_tree().process_frame
		if url.contains("signup"): return {"access_token": "token"}
		if url.contains("signUp"): return {"idToken": "token", "localId": "visitor"}
		if fail: return {"error": "HTTP 403"}
		return {}

var failures := 0

func check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		push_error(label)

func _initialize(): call_deferred("run")

func run():
	var demo = load("res://Examples/BackendDemo.tscn").instantiate()
	root.add_child(demo)
	await process_frame
	await process_frame
	check(demo.record.size() == 4 and demo.record.event == "block_started", "First BookDemo event")
	check(demo.send.disabled, "Default off")
	var s = demo.destinations.Supabase
	var f = demo.destinations.Firebase
	for dest in [s, f]:
		dest.adapter = Fake.new()
		demo.add_child(dest.adapter)
	s.toggle.button_pressed = true
	s.project.text = "https://invalid.example"
	s.key.text = "sb_publishable_test"
	demo._send()
	check(s.adapter.requests.is_empty(), "Invalid URL")
	s.project.text = "https://demo.supabase.co"
	demo._send()
	check(demo.send.disabled and demo.renew.disabled, "Locked during send")
	for i in 4: await process_frame
	check(s.done and f.adapter.requests.is_empty(), "Only enabled service")
	check(s.adapter.requests[1][2] == demo.record and "Authorization: Bearer token" in s.adapter.requests[1][1], "Supabase insert")
	demo._renew()
	f.toggle.button_pressed = true
	f.project.text = "test-project"
	f.key.text = "AIzaDummy"
	f.adapter.fail = true
	demo._send()
	for i in 4: await process_frame
	check(s.done and not f.done and f.status.text.contains("403"), "Independent failures")
	f.adapter.fail = false
	demo._send()
	for i in 3: await process_frame
	check(f.done and s.adapter.requests.size() == 3 and f.adapter.requests.size() == 3, "Retry only failed service")
	var write = f.adapter.requests.back()
	check(write[0].ends_with("trial_users/visitor/novelica_trial?documentId=" + demo.record.run_id), "Firestore path")
	for field in demo.record:
		check(write[2].fields[field].stringValue == demo.record[field], "Firestore value")
	demo.free()
	print("Backend demo ", "PASS" if failures == 0 else "FAIL")
	quit(0 if failures == 0 else 1)
