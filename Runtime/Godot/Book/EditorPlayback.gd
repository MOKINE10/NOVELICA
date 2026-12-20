@tool
extends RefCounted
# Editor-only policy injected by the plugin. Runtime playback never opens editor UI.
static var handler: Callable
static var bypass := false

static func allow(scope: Node, resume: Callable) -> bool:
	if not Engine.is_editor_hint() or bypass or not handler.is_valid(): return true
	var parent := scope.get_parent()
	while parent != null and parent.has_method("branch_kind"): parent = parent.get_parent()
	if parent != null:
		if "_driving" in parent and parent._driving: return true
		if "_updating" in parent and parent._updating: return true
	return handler.call(scope, resume)

static func run(resume: Callable) -> void:
	if not resume.is_valid(): return
	bypass=true
	resume.call()
	bypass=false
