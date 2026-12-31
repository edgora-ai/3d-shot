extends SceneTree

## Layer 1 Core Engine Framework & Layer 3 Skywake Data Contract Verification Suite
## Tests all 6 core/ modules + real Blender-socketed GLB + real VRM character IK invariants.

const SOCKET_CONTRACT = preload("res://core/contracts/socket_contract.gd")
const STATE_MATRIX = preload("res://core/contracts/state_matrix.gd")
const MODE_CTRL = preload("res://core/character/mode_state_controller.gd")
const DATA_SCHEMAS = preload("res://core/contracts/data_schemas.gd")
const SOCKET_IK = preload("res://core/ik/socket_arm_ik.gd")
const GROUNDING = preload("res://core/world/grounding_placer.gd")
const INVARIANTS = preload("res://core/qa/geometry_invariants.gd")

var _passed := 0
var _failed := 0


func _check(cond: bool, label: String) -> void:
	if cond:
		_passed += 1
	else:
		_failed += 1
		printerr("FAIL: %s" % label)


func _find_skeleton(n: Node) -> Skeleton3D:
	if n is Skeleton3D:
		return n as Skeleton3D
	for c in n.get_children():
		var hit := _find_skeleton(c)
		if hit != null:
			return hit
	return null


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	# 1. Data Contracts (Skywake Layer 3 JSONs validated by Layer 1 CoreDataSchemas)
	var manifest_v: Variant = DATA_SCHEMAS.load_json("res://data/skywake/asset_manifest.json")
	_check(typeof(manifest_v) == TYPE_DICTIONARY, "asset_manifest.json loads as Dictionary")
	if typeof(manifest_v) == TYPE_DICTIONARY:
		var mres := DATA_SCHEMAS.validate_asset_manifest(manifest_v as Dictionary, false)
		_check(bool(mres["ok"]), "asset_manifest.json passes Gate 4 strict (zero PLACEHOLDER)")
		var bad_m := (manifest_v as Dictionary).duplicate(true)
		(bad_m["assets"] as Array).append({"id": "temp_box", "path": "res://assets/weapons/scatter_cannon.glb", "tier": "PLACEHOLDER", "required_sockets": []})
		_check(not bool(DATA_SCHEMAS.validate_asset_manifest(bad_m, false)["ok"]), "strict manifest rejects PLACEHOLDER")
		_check(bool(DATA_SCHEMAS.validate_asset_manifest(bad_m, true)["ok"]), "graybox manifest allows PLACEHOLDER")

	var weapons_v: Variant = DATA_SCHEMAS.load_json("res://data/skywake/weapons.json")
	_check(typeof(weapons_v) == TYPE_DICTIONARY, "weapons.json loads")
	if typeof(weapons_v) == TYPE_DICTIONARY:
		var wres := DATA_SCHEMAS.validate_weapon_table(weapons_v as Dictionary)
		_check(bool(wres["ok"]) and int(wres["count"]) >= 3, "weapons.json passes schema validation")

	var react_v: Variant = DATA_SCHEMAS.load_json("res://data/skywake/reaction_matrix.json")
	_check(typeof(react_v) == TYPE_DICTIONARY, "reaction_matrix.json loads")
	if typeof(react_v) == TYPE_DICTIONARY:
		var rres := DATA_SCHEMAS.validate_reaction_matrix(react_v as Dictionary)
		_check(bool(rres["ok"]) and int(rres["cells"]) == 25, "reaction_matrix.json defines all 25 living-world cells")

	# 2. CoreStateMatrix completeness & cleanup hook verification
	var sm := STATE_MATRIX.from_json_file("res://data/skywake/state_matrix.json")
	_check(sm != null, "state_matrix.json loads into CoreStateMatrix")
	if sm != null:
		var audit := sm.audit_completeness()
		_check(bool(audit["ok"]), "state_matrix.json 100% complete (0 missing cells, 0 invalid targets)")
		_check(int(audit["state_count"]) == 10 and int(audit["event_count"]) == 8, "state_matrix has 10 states x 8 events")
		var t1 := sm.apply("attack")
		_check(bool(t1["changed"]) and String(t1["next"]) == "COMBAT", "IDLE + attack -> COMBAT")
		var t2 := sm.apply("enter_water")
		_check(String(t2["next"]) == "SWIM" and (t2["cleanup"] as PackedStringArray).has("holster_weapon"), "COMBAT + enter_water -> SWIM with holster_weapon cleanup")
		var t3 := sm.apply("enter_vehicle")
		_check(String(t3["next"]) == "DRIVE" and (t3["cleanup"] as PackedStringArray).has("bind_vehicle_sockets"), "SWIM + enter_vehicle -> DRIVE with bind_vehicle_sockets")
		var t4 := sm.apply("stop")
		_check(String(t4["next"]) == "IDLE" and (t4["cleanup"] as PackedStringArray).has("unbind_vehicle_sockets"), "DRIVE + stop -> IDLE with unbind_vehicle_sockets")

	# 2b. CoreModeStateController deterministic cleanup hook dispatch
	var ctrl := MODE_CTRL.from_json_file("res://data/skywake/state_matrix.json")
	_check(ctrl != null and ctrl.is_valid(), "CoreModeStateController initializes valid matrix")
	if ctrl != null:
		var fired_hooks: Array[String] = []
		ctrl.register_cleanup("holster_weapon", func() -> void: fired_hooks.append("holster_weapon"))
		ctrl.register_cleanup("reset_hand_ik", func() -> void: fired_hooks.append("reset_hand_ik"))
		ctrl.register_cleanup("cancel_aim", func() -> void: fired_hooks.append("cancel_aim"))
		ctrl.dispatch("attack")
		var d_swim := ctrl.dispatch("enter_water")
		_check(ctrl.state() == "SWIM" and fired_hooks.has("holster_weapon") and fired_hooks.has("reset_hand_ik") and fired_hooks.has("cancel_aim"), "CoreModeStateController fires all COMBAT->SWIM cleanup hooks deterministically")
		_check((d_swim["fired_cleanups"] as PackedStringArray).size() == 3, "CoreModeStateController records 3 fired cleanup hooks")

	# 3. CoreSocketContract + CoreSocketArmIK + CoreGeometryInvariants on REAL GLBs
	var holder := Node3D.new()
	root.add_child(holder)

	var char_ps := load("res://assets/chars/muyu_pro.glb") as PackedScene
	var wep_ps := load("res://assets/weapons/scatter_cannon.glb") as PackedScene
	_check(char_ps != null and wep_ps != null, "real hero & weapon GLBs load cleanly")
	if char_ps != null and wep_ps != null:
		var hero := char_ps.instantiate() as Node3D
		hero.scale = Vector3.ONE * 0.965
		holder.add_child(hero)

		var wep := wep_ps.instantiate() as Node3D
		wep.scale = Vector3.ONE * 0.78
		wep.position = Vector3(0.105, 1.245, -0.320)
		wep.rotation_degrees = Vector3(0.0, 6.0, 0.0)
		holder.add_child(wep)

		var req_sock := SOCKET_CONTRACT.validate_required_sockets(
			wep,
			PackedStringArray([SOCKET_CONTRACT.GRIP_R, SOCKET_CONTRACT.GRIP_L, SOCKET_CONTRACT.MUZZLE])
		)
		_check(bool(req_sock["ok"]), "scatter_cannon.glb exposes Blender-injected Socket_GripR/L/Muzzle")

		var grip_r_local := SOCKET_CONTRACT.socket_transform_in(wep, SOCKET_CONTRACT.GRIP_R)
		var grip_l_local := SOCKET_CONTRACT.socket_transform_in(wep, SOCKET_CONTRACT.GRIP_L)
		_check(grip_r_local.origin.distance_to(Vector3(0.015, -0.034, 0.026)) < 0.002, "Socket_GripR exact millimeter round-trip")
		_check(grip_l_local.origin.distance_to(Vector3(-0.006, -0.026, -0.345)) < 0.002, "Socket_GripL exact millimeter round-trip")

		var skel := _find_skeleton(hero)
		_check(skel != null, "muyu_pro.glb exposes Skeleton3D")
		if skel != null:
			await process_frame
			var hips := SOCKET_CONTRACT.find_bone_any(skel, ["J_Bip_C_Hips"])
			var spine := SOCKET_CONTRACT.find_bone_any(skel, ["J_Bip_C_Spine"])
			var mid_chest := SOCKET_CONTRACT.find_bone_any(skel, ["J_Bip_C_Chest"])
			var upper_chest := SOCKET_CONTRACT.find_bone_any(skel, ["J_Bip_C_UpperChest"])
			if hips >= 0: skel.set_bone_pose_rotation(hips, skel.get_bone_rest(hips).basis.get_rotation_quaternion() * Quaternion.from_euler(Vector3(-0.04, -0.26, 0.0)))
			if spine >= 0: skel.set_bone_pose_rotation(spine, skel.get_bone_rest(spine).basis.get_rotation_quaternion() * Quaternion.from_euler(Vector3(-0.08, -0.10, 0.0)))
			if mid_chest >= 0: skel.set_bone_pose_rotation(mid_chest, skel.get_bone_rest(mid_chest).basis.get_rotation_quaternion() * Quaternion.from_euler(Vector3(-0.07, -0.08, 0.0)))
			if upper_chest >= 0: skel.set_bone_pose_rotation(upper_chest, skel.get_bone_rest(upper_chest).basis.get_rotation_quaternion() * Quaternion.from_euler(Vector3(-0.06, -0.08, 0.0)))
			skel.force_update_all_bone_transforms()
			var skel_in_holder := SOCKET_CONTRACT.node_transform_in(skel, holder)
			var wep_in_holder := SOCKET_CONTRACT.node_transform_in(wep, holder)
			var target_r := wep_in_holder * grip_r_local
			var target_l := wep_in_holder * grip_l_local

			var res_r := SOCKET_IK.solve_arm_to_socket(skel, skel_in_holder, true, target_r, Vector3(0.60, -0.76, 0.26), 1.0, 0.068, 0.0, true)
			var res_l := SOCKET_IK.solve_arm_to_socket(skel, skel_in_holder, false, target_l, Vector3(-0.18, -0.95, 0.25), 1.0, 0.068, 0.0, true)
			SOCKET_IK.curl_fingers(skel, true, 0.90, [], false, true)
			SOCKET_IK.curl_fingers(skel, false, 0.58, [], true, false)

			var inv_r := INVARIANTS.check_hand_socket_6dof(res_r["palm_xf_root"], target_r, 0.025, 0.70, "GripR")
			var inv_l := INVARIANTS.check_hand_socket_6dof(res_l["palm_xf_root"], target_l, 0.025, 0.70, "GripL")
			_check(bool(inv_r["ok"]), "6-DOF Right Palm->Socket_GripR passes (%s)" % inv_r["detail"])
			_check(bool(inv_l["ok"]), "6-DOF Left Palm->Socket_GripL passes (%s)" % inv_l["detail"])

	# 3b. Verify Blender-injected 6-DOF sockets across ALL production weapons & vehicles
	for spec in [
		{"path": "res://assets/weapons/rifle_pulse.glb", "req": PackedStringArray([SOCKET_CONTRACT.GRIP_R, SOCKET_CONTRACT.GRIP_L, SOCKET_CONTRACT.MUZZLE])},
		{"path": "res://assets/weapons/bow_composite.glb", "req": PackedStringArray([SOCKET_CONTRACT.GRIP_L, SOCKET_CONTRACT.ARROW_REST, SOCKET_CONTRACT.STRING_NOCK, SOCKET_CONTRACT.MUZZLE])},
		{"path": "res://assets/vehicles/supercar.glb", "req": PackedStringArray([SOCKET_CONTRACT.SEAT_HIPS, SOCKET_CONTRACT.WHEEL_L, SOCKET_CONTRACT.WHEEL_R, SOCKET_CONTRACT.EYE_MIN, SOCKET_CONTRACT.HEAD_MAX])},
		{"path": "res://assets/world/yacht_cruiser.glb", "req": PackedStringArray([SOCKET_CONTRACT.SEAT_HIPS, SOCKET_CONTRACT.WHEEL_L, SOCKET_CONTRACT.WHEEL_R, SOCKET_CONTRACT.EYE_MIN, SOCKET_CONTRACT.HEAD_MAX])},
	]:
		var ps_asset := load(String(spec["path"])) as PackedScene
		_check(ps_asset != null, "socketed asset loads: %s" % String(spec["path"]))
		if ps_asset != null:
			var inst_a := ps_asset.instantiate()
			var sv := SOCKET_CONTRACT.validate_required_sockets(inst_a, spec["req"] as PackedStringArray)
			_check(bool(sv["ok"]), "required 6-DOF sockets present on %s (missing=%s)" % [String(spec["path"]).get_file(), str(sv["missing"])])
			inst_a.free()

	# 4. CoreGroundingPlacer & Spatial Exclusion Invariants
	var steep_slope := func(x: float, _z: float) -> float:
		return 0.7 * x  # 35-degree slope
	var center_xz := Vector2(10.0, 0.0)
	var naive_y := float(steep_slope.call(center_xz.x, center_xz.y))
	var safe_y := GROUNDING.grounded_y(steep_slope, center_xz, 1.2, 0.08, 8)
	var naive_inv := INVARIANTS.check_footprint_grounding(steep_slope, center_xz, naive_y, Vector2(0.85, 0.85), 0.12, "naive_slope")
	var safe_inv := INVARIANTS.check_footprint_grounding(steep_slope, center_xz, safe_y, Vector2(0.85, 0.85), 0.12, "safe_slope")
	_check(not bool(naive_inv["ok"]), "naive center placement caught floating on 35deg slope")
	_check(bool(safe_inv["ok"]), "8-point grounded_y passes with 0 air gap on 35deg slope")

	var zones := [
		{"type": "segment", "a": Vector2(0.0, 0.0), "b": Vector2(50.0, 0.0), "half_width": 4.0},
		{"type": "rect", "rect": Rect2(Vector2(-10.0, 20.0), Vector2(20.0, 15.0))},
		{"type": "circle", "center": Vector2(30.0, 30.0), "radius": 8.0},
	]
	_check(not bool(INVARIANTS.check_exclusion_clear(Vector2(20.0, 2.0), 1.5, zones)["ok"]), "tree inside road segment caught")
	_check(not bool(INVARIANTS.check_exclusion_clear(Vector2(0.0, 25.0), 1.0, zones)["ok"]), "prop inside plaza rect caught")
	_check(not bool(INVARIANTS.check_exclusion_clear(Vector2(35.0, 30.0), 4.0, zones)["ok"]), "prop inside landmark circle caught")
	_check(bool(INVARIANTS.check_exclusion_clear(Vector2(20.0, -12.0), 1.5, zones)["ok"]), "clear terrain placement passes")

	# 5. Cockpit & Capsule Separation Invariants (positive & negative cases)
	_check(bool(INVARIANTS.check_cockpit_clearance(1.18, 1.38, 0.96, 1.48)["ok"]), "valid cockpit eye/head clearance passes")
	_check(not bool(INVARIANTS.check_cockpit_clearance(1.18, 1.52, 0.96, 1.48)["ok"]), "head clipping roof caught")
	_check(not bool(INVARIANTS.check_cockpit_clearance(1.01, 1.30, 0.96, 1.48)["ok"]), "wheel blocking eyes caught")
	_check(bool(INVARIANTS.check_capsule_separation(Vector3(0.32, 0.9, 0.0), 0.08, Vector3(0.0, 0.9, 0.0), 0.22)["ok"]), "clear rider-mount separation passes")
	_check(not bool(INVARIANTS.check_capsule_separation(Vector3(0.20, 0.9, 0.0), 0.08, Vector3(0.0, 0.9, 0.0), 0.22)["ok"]), "rider thigh penetrating mount torso caught")

	holder.queue_free()
	await process_frame
	print("CORE_FRAMEWORK %d/%d checks passed; failures=%d" % [_passed, _passed + _failed, _failed])
	quit(0 if _failed == 0 else 1)
