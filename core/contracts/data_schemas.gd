class_name CoreDataSchemas
extends RefCounted

## Layer 1 Data Contract Loader & Schema Validator
## Validates asset_manifest.json, weapons.json, and reaction_matrix.json for any game.

const ALLOWED_ASSET_TIERS := ["PRODUCTION", "PLACEHOLDER", "PROCEDURAL_TRIM"]


static func load_json(path: String) -> Variant:
	if not FileAccess.file_exists(path):
		return null
	var txt := FileAccess.get_file_as_string(path)
	return JSON.parse_string(txt)


static func validate_asset_manifest(manifest: Dictionary, allow_placeholders := false) -> Dictionary:
	var errors: Array[String] = []
	var placeholder_ids: Array[String] = []
	var items: Variant = manifest.get("assets", [])
	if typeof(items) != TYPE_ARRAY or (items as Array).is_empty():
		errors.append("Manifest missing non-empty 'assets' array")
		return {"ok": false, "errors": errors, "placeholders": placeholder_ids, "count": 0}
	var seen := {}
	for raw in items as Array:
		if typeof(raw) != TYPE_DICTIONARY:
			errors.append("Asset entry is not a Dictionary")
			continue
		var entry := raw as Dictionary
		var id := String(entry.get("id", ""))
		var path := String(entry.get("path", ""))
		var tier := String(entry.get("tier", ""))
		if id.is_empty():
			errors.append("Asset entry missing 'id'")
		elif seen.has(id):
			errors.append("Duplicate asset id '%s'" % id)
		else:
			seen[id] = true
		if path.is_empty():
			errors.append("Asset '%s' missing 'path'" % id)
		if not ALLOWED_ASSET_TIERS.has(tier):
			errors.append("Asset '%s' has invalid tier '%s'" % [id, tier])
		elif tier == "PLACEHOLDER":
			placeholder_ids.append(id)
			if not allow_placeholders:
				errors.append("Gate 4 violation: PLACEHOLDER asset '%s' forbidden in shipping manifest" % id)
		if not entry.has("required_sockets") or typeof(entry["required_sockets"]) != TYPE_ARRAY:
			errors.append("Asset '%s' missing 'required_sockets' array" % id)
	return {
		"ok": errors.is_empty(),
		"errors": errors,
		"placeholders": placeholder_ids,
		"count": (items as Array).size(),
	}


static func validate_weapon_table(table: Dictionary) -> Dictionary:
	var errors: Array[String] = []
	var weapons: Variant = table.get("weapons", [])
	if typeof(weapons) != TYPE_ARRAY or (weapons as Array).is_empty():
		errors.append("Weapon table missing non-empty 'weapons' array")
		return {"ok": false, "errors": errors, "count": 0}
	for raw in weapons as Array:
		if typeof(raw) != TYPE_DICTIONARY:
			errors.append("Weapon entry is not a Dictionary")
			continue
		var w := raw as Dictionary
		var id := String(w.get("id", ""))
		for req in ["id", "glb_path", "grip_mode", "required_sockets", "scale"]:
			if not w.has(req):
				errors.append("Weapon '%s' missing field '%s'" % [id, req])
		var mode := String(w.get("grip_mode", ""))
		if not ["one_hand", "two_hand", "bow", "gauntlet"].has(mode):
			errors.append("Weapon '%s' invalid grip_mode '%s'" % [id, mode])
	return {
		"ok": errors.is_empty(),
		"errors": errors,
		"count": (weapons as Array).size(),
	}


static func validate_reaction_matrix(matrix: Dictionary) -> Dictionary:
	var errors: Array[String] = []
	var stimuli: Variant = matrix.get("stimuli", [])
	var targets: Variant = matrix.get("target_classes", [])
	var rules: Variant = matrix.get("reactions", {})
	if typeof(stimuli) != TYPE_ARRAY or typeof(targets) != TYPE_ARRAY or typeof(rules) != TYPE_DICTIONARY:
		errors.append("Reaction matrix requires stimuli[], target_classes[], and reactions{}")
		return {"ok": false, "errors": errors, "cells": 0}
	var cells := 0
	var rdict := rules as Dictionary
	for stim in stimuli as Array:
		var s_key := String(stim)
		if not rdict.has(s_key) or typeof(rdict[s_key]) != TYPE_DICTIONARY:
			errors.append("Missing reactions row for stimulus '%s'" % s_key)
			continue
		var row := rdict[s_key] as Dictionary
		for tgt in targets as Array:
			var t_key := String(tgt)
			if not row.has(t_key) or typeof(row[t_key]) != TYPE_DICTIONARY:
				errors.append("Missing reaction cell '%s x %s'" % [s_key, t_key])
				continue
			var cell := row[t_key] as Dictionary
			for req in ["physics", "animation", "audio", "ripple_radius_m"]:
				if not cell.has(req):
					errors.append("Reaction '%s x %s' missing '%s'" % [s_key, t_key, req])
			cells += 1
	return {
		"ok": errors.is_empty(),
		"errors": errors,
		"cells": cells,
	}


static func validate_cs_weapon_catalog(catalog: Dictionary) -> Dictionary:
	var errors: Array[String] = []
	var ws: Variant = catalog.get("weapons", {})
	if typeof(ws) != TYPE_DICTIONARY or (ws as Dictionary).is_empty():
		errors.append("CS weapon catalog missing non-empty 'weapons' dictionary")
		return {"ok": false, "errors": errors, "count": 0}
	var wdict := ws as Dictionary
	for wid in wdict.keys():
		var raw: Variant = wdict[wid]
		if typeof(raw) != TYPE_DICTIONARY:
			errors.append("CS weapon '%s' is not a Dictionary" % String(wid))
			continue
		var w := raw as Dictionary
		for req in ["slot", "damage"]:
			if not w.has(req):
				errors.append("CS weapon '%s' missing required field '%s'" % [String(wid), req])
	return {
		"ok": errors.is_empty(),
		"errors": errors,
		"count": wdict.size(),
	}
