extends Node
# One adapter per destination. Anonymous sessions stay in memory for this run.
var _session := {}
var _identity := []

func _matches(pattern: String, value: String) -> bool:
	var regex := RegEx.new()
	return regex.compile(pattern) == OK and regex.search(value) != null

func problem(service: String, project: String, key: String) -> String:
	if service == "Supabase":
		if not _matches("^https://[a-z0-9-]+[.]supabase[.]co$", project): return "Check Project URL"
		if not _matches("^sb_publishable_[A-Za-z0-9_-]+$", key): return "Use a Publishable key"
	elif service == "Firebase":
		if not _matches("^[a-z][a-z0-9-]{4,28}[a-z0-9]$", project): return "Check Project ID"
		if not _matches("^AIza[A-Za-z0-9_-]+$", key): return "Check Web API key"
	else: return "Unknown service"
	return ""

func _post(url: String, headers: PackedStringArray, body: Dictionary) -> Dictionary:
	var request := HTTPRequest.new()
	request.timeout = 15
	request.max_redirects = 0
	add_child(request)
	headers.append("Content-Type: application/json")
	var err := request.request(url, headers, HTTPClient.METHOD_POST, JSON.stringify(body))
	if err != OK:
		request.queue_free()
		return {"error": error_string(err)}
	var response: Array = await request.request_completed
	request.queue_free()
	if response[0] != HTTPRequest.RESULT_SUCCESS:
		return {"error": "Network / TLS error (%d)" % response[0]}
	var status: int = response[1]
	if status < 200 or status >= 300:
		return {"error": "HTTP %d" % status}
	if response[3].is_empty(): return {}
	var parsed: Variant = JSON.parse_string(response[3].get_string_from_utf8())
	return parsed if parsed is Dictionary else {"error": "Invalid response"}

func send(service: String, project: String, key: String, record: Dictionary) -> String:
	var issue := problem(service, project, key)
	if not issue.is_empty(): return issue
	var supa := service == "Supabase"
	var identity := [service, project, key]
	if _identity != identity:
		_identity = identity
		_session.clear()
	if _session.is_empty():
		var login: Dictionary
		if supa:
			login = await _post(project + "/auth/v1/signup", ["apikey: " + key], {"data": {}})
		else:
			login = await _post("https://identitytoolkit.googleapis.com/v1/accounts:signUp?key=" + key, [], {"returnSecureToken": true})
		if login.has("error"): return "Auth · " + str(login.error)
		var token: String = login.get("access_token" if supa else "idToken", "")
		var uid: String = login.get("localId", "")
		if token.is_empty() or (not supa and uid.is_empty()): return "Auth · Missing session"
		_session = {"token": token, "uid": uid}
	var headers := PackedStringArray(["Authorization: Bearer " + _session.token])
	var result: Dictionary
	var path := "novelica_trial"
	if supa:
		headers.append("apikey: " + key)
		headers.append("Prefer: return=minimal")
		result = await _post(project + "/rest/v1/" + path, headers, record)
	else:
		path = "trial_users/%s/novelica_trial" % _session.uid.uri_encode()
		var fields := {}
		for field in record: fields[field] = {"stringValue": record[field]}
		var url := "https://firestore.googleapis.com/v1/projects/%s/databases/(default)/documents/%s?documentId=%s" % [project, path, record.run_id.uri_encode()]
		result = await _post(url, headers, {"fields": fields})
	if result.has("error"):
		if result.error == "HTTP 401": _session.clear()
		return "Write · " + str(result.error)
	return "OK · " + path + " / " + record.run_id
