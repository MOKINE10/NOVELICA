@tool
extends RefCounted
# The language with which a game starts on a device.
const AUTO := "auto"

# list: codes such as "ja, en", first that of the original and last the one for
# everybody else. device: the language of the device, such as ja_JP.
# Returns a code of the list, or an empty text for the original.
static func choose(list: String, device: String) -> String:
	var codes := Array(list.split(",", false)).map(func(code): return code.strip_edges()).filter(func(code): return not code.is_empty())
	if codes.is_empty(): return ""
	var wanted := _plain(device)
	var found := -1
	for i in codes.size():
		if _plain(codes[i]) == wanted: found = i; break
	# Any form of the same language is better than another language.
	if found < 0:
		for i in codes.size():
			if _plain(codes[i]).get_slice("_", 0) == wanted.get_slice("_", 0): found = i; break
	if found < 0: found = codes.size() - 1
	return "" if found == 0 else codes[found]

static func _plain(code: String) -> String:
	return code.strip_edges().replace("-", "_").get_slice(".", 0).get_slice("@", 0).to_lower()
