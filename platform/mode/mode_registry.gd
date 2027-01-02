class_name PlatformModeRegistry
extends RefCounted
## Layer 2 Platform Mode Registry: Owns all registered independent games in priority order
## and provides a single uniform entry point for mode queries, switching, modal close & audio state.

const _GameMode = preload("res://platform/mode/game_mode.gd")

var _modes: Array[_GameMode] = []
var _by_id := {}


func register(mode: _GameMode) -> void:
	if mode == null or mode.id.is_empty():
		return
	if _by_id.has(mode.id):
		var old: _GameMode = _by_id[mode.id]
		_modes.erase(old)
	_modes.append(mode)
	_by_id[mode.id] = mode


func unregister(mode_id: String) -> void:
	if not _by_id.has(mode_id):
		return
	var old: _GameMode = _by_id[mode_id]
	_modes.erase(old)
	_by_id.erase(mode_id)


func get_mode(mode_id: String) -> _GameMode:
	return _by_id.get(mode_id, null)


func list_ids() -> Array[String]:
	var out: Array[String] = []
	for m in _modes:
		out.append(m.id)
	return out


func active_mode() -> _GameMode:
	for m in _modes:
		if m.is_active():
			return m
	return null


func active_mode_id() -> String:
	var m := active_mode()
	return m.id if m != null else ""


func switch_to(mode_id: String, opts: Dictionary = {}) -> bool:
	var target := get_mode(mode_id)
	if target == null:
		return false
	var cur := active_mode()
	if cur != null and cur.id != target.id and cur.id != "open_world":
		cur.leave()
	target.enter(opts)
	return true


func leave_active() -> bool:
	var cur := active_mode()
	if cur == null or cur.id == "open_world":
		return false
	cur.leave()
	return true


func has_open_modal() -> bool:
	var cur := active_mode()
	return cur != null and cur.has_open_modal()


func close_active_modal() -> bool:
	var cur := active_mode()
	return cur != null and cur.close_active_modal()


func wants_visible_cursor() -> bool:
	var cur := active_mode()
	return cur != null and cur.wants_visible_cursor()
