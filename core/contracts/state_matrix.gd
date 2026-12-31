class_name CoreStateMatrix
extends RefCounted

## Layer 1 Data-Driven State Interruption & Cleanup Matrix
## Eliminates implicit boolean flag spaghetti and stuck-mode bugs across any action/open-world game.

var states: PackedStringArray = PackedStringArray()
var events: PackedStringArray = PackedStringArray()
var transitions: Dictionary = {}
var current_state: String = ""
var history: Array[Dictionary] = []


static func from_json_file(path: String) -> CoreStateMatrix:
	if not FileAccess.file_exists(path):
		return null
	var txt := FileAccess.get_file_as_string(path)
	var parsed: Variant = JSON.parse_string(txt)
	if typeof(parsed) != TYPE_DICTIONARY:
		return null
	return from_dict(parsed as Dictionary)


static func from_dict(data: Dictionary) -> CoreStateMatrix:
	var sm := CoreStateMatrix.new()
	for s in data.get("states", []):
		sm.states.append(String(s))
	for e in data.get("events", []):
		sm.events.append(String(e))
	sm.transitions = (data.get("transitions", {}) as Dictionary).duplicate(true)
	sm.current_state = String(data.get("initial_state", sm.states[0] if not sm.states.is_empty() else ""))
	return sm


func has_state(state_name: String) -> bool:
	return states.has(state_name)


func get_rule(from_state: String, event_name: String) -> Dictionary:
	if not transitions.has(from_state):
		return {}
	var row: Variant = transitions[from_state]
	if typeof(row) != TYPE_DICTIONARY:
		return {}
	var row_dict := row as Dictionary
	if not row_dict.has(event_name):
		return {}
	var cell: Variant = row_dict[event_name]
	return cell as Dictionary if typeof(cell) == TYPE_DICTIONARY else {}


func can_transition(event_name: String, from_state := "") -> bool:
	var st := current_state if from_state.is_empty() else from_state
	var rule := get_rule(st, event_name)
	if rule.is_empty():
		return false
	var target := String(rule.get("to", "IGNORE"))
	return target != "IGNORE" and target != "" and has_state(target)


func apply(event_name: String) -> Dictionary:
	var prev := current_state
	var rule := get_rule(prev, event_name)
	var cleanup := PackedStringArray()
	if rule.is_empty():
		return {
			"changed": false,
			"prev": prev,
			"next": prev,
			"cleanup": cleanup,
			"reason": "undefined_cell",
		}
	var target := String(rule.get("to", "IGNORE"))
	for c in rule.get("cleanup", []):
		cleanup.append(String(c))
	if target == "IGNORE" or target == "" or not has_state(target):
		return {
			"changed": false,
			"prev": prev,
			"next": prev,
			"cleanup": cleanup,
			"reason": "ignored",
		}
	current_state = target
	var rec := {
		"changed": prev != target or not cleanup.is_empty(),
		"prev": prev,
		"next": target,
		"event": event_name,
		"cleanup": cleanup,
	}
	history.append(rec)
	return rec


func audit_completeness() -> Dictionary:
	## Verifies every State x Event cell is explicitly declared and targets are valid states or IGNORE.
	var missing_cells: Array[String] = []
	var invalid_targets: Array[String] = []
	for s in states:
		for e in events:
			var rule := get_rule(s, e)
			if rule.is_empty() or not rule.has("to"):
				missing_cells.append("%s x %s" % [s, e])
				continue
			var target := String(rule.get("to", ""))
			if target != "IGNORE" and not has_state(target):
				invalid_targets.append("%s x %s -> %s" % [s, e, target])
	return {
		"ok": missing_cells.is_empty() and invalid_targets.is_empty(),
		"state_count": states.size(),
		"event_count": events.size(),
		"missing_cells": missing_cells,
		"invalid_targets": invalid_targets,
	}
