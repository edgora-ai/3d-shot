class_name CoreModeStateController
extends RefCounted

## Layer 1 Reusable Data-Driven Mode & Action State Controller
## Wraps CoreStateMatrix with registered cleanup hooks so interrupting any mode
## (e.g. COMBAT -> SWIM, GLIDE -> STAGGER, DRIVE -> IDLE) deterministically fires
## every declared cleanup handler with zero forgotten flag resets.

var matrix: CoreStateMatrix = null
var _cleanup_handlers: Dictionary = {}
var _executed_cleanups: Array[Dictionary] = []


static func from_json_file(path: String) -> CoreModeStateController:
	var ctrl := CoreModeStateController.new()
	ctrl.matrix = CoreStateMatrix.from_json_file(path)
	return ctrl


static func from_matrix(sm: CoreStateMatrix) -> CoreModeStateController:
	var ctrl := CoreModeStateController.new()
	ctrl.matrix = sm
	return ctrl


func is_valid() -> bool:
	return matrix != null and bool(matrix.audit_completeness().get("ok", false))


func state() -> String:
	return matrix.current_state if matrix != null else ""


func register_cleanup(hook_name: String, handler: Callable) -> void:
	if hook_name.is_empty() or not handler.is_valid():
		return
	_cleanup_handlers[hook_name] = handler


func dispatch(event_name: String) -> Dictionary:
	if matrix == null:
		return {"changed": false, "prev": "", "next": "", "fired_cleanups": PackedStringArray()}
	var res := matrix.apply(event_name)
	var fired := PackedStringArray()
	var missing := PackedStringArray()
	for hook in res.get("cleanup", PackedStringArray()) as PackedStringArray:
		if _cleanup_handlers.has(hook):
			var fn: Callable = _cleanup_handlers[hook]
			fn.call()
			fired.append(hook)
		else:
			missing.append(hook)
	if not fired.is_empty() or not missing.is_empty():
		_executed_cleanups.append({
			"event": event_name,
			"prev": String(res.get("prev", "")),
			"next": String(res.get("next", "")),
			"fired": fired,
			"missing": missing,
		})
	res["fired_cleanups"] = fired
	res["unhandled_cleanups"] = missing
	return res


func cleanup_log() -> Array[Dictionary]:
	return _executed_cleanups


func clear_log() -> void:
	_executed_cleanups.clear()
