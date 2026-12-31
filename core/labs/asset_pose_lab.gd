extends SceneTree

## Layer 1 Reusable 1-Second Isolated Asset & Pose Lab (core/labs/asset_pose_lab.gd)
## Zero game-specific dependencies. Parameterized completely via CLI arguments:
##   godot --path . --windowed --resolution 1280x720 --script core/labs/asset_pose_lab.gd -- \
##     --char res://path/to/hero.glb \
##     --asset res://path/to/weapon.glb \
##     --out /abs/path/to/captures \
##     --anchor 0.16,1.16,-0.34 \
##     --pole-r 0.70,-0.45,0.55 \
##     --pole-l -0.65,-0.50,0.55 \
##     --char-scale 0.965

const SOCKET_CONTRACT = preload("res://core/contracts/socket_contract.gd")
const SOCKET_IK = preload("res://core/ik/socket_arm_ik.gd")
const INVARIANTS = preload("res://core/qa/geometry_invariants.gd")

var _cfg := {}


func _parse_vec3(raw: String, fallback: Vector3) -> Vector3:
	var parts := raw.split(",")
	if parts.size() != 3:
		return fallback
	return Vector3(float(parts[0]), float(parts[1]), float(parts[2]))


func _parse_args() -> Dictionary:
	var out := {
		"char": "",
		"asset": "",
		"out": "/tmp/asset_pose_lab",
		"anchor": Vector3(0.145, 1.245, -0.225),
		"rot_deg": Vector3(0.0, 5.0, 0.0),
		"pole_r": Vector3(0.75, -0.55, 0.45),
		"pole_l": Vector3(-0.55, -0.72, 0.45),
		"char_scale": 1.0,
		"char_yaw": 0.0,
		"asset_scale": 1.0,
		"hide_mesh": "",
		"palm_offset": 0.068,
		"curl_r": 0.90,
		"curl_l": 0.96,
		"grip_mode": "firearm",
		"socket_r": "Socket_GripR",
		"lean_mult": 1.0,
		"head_tuck": 0.0,
	}
	var args := OS.get_cmdline_user_args()
	var i := 0
	while i < args.size():
		var k := args[i]
		var v := args[i + 1] if i + 1 < args.size() else ""
		if k == "--char":
			out["char"] = v; i += 2
		elif k == "--asset":
			out["asset"] = v; i += 2
		elif k == "--out":
			out["out"] = v; i += 2
		elif k == "--anchor":
			out["anchor"] = _parse_vec3(v, out["anchor"]); i += 2
		elif k == "--rot-deg":
			out["rot_deg"] = _parse_vec3(v, out["rot_deg"]); i += 2
		elif k == "--pole-r":
			out["pole_r"] = _parse_vec3(v, out["pole_r"]); i += 2
		elif k == "--pole-l":
			out["pole_l"] = _parse_vec3(v, out["pole_l"]); i += 2
		elif k == "--char-scale":
			out["char_scale"] = float(v); i += 2
		elif k == "--char-yaw":
			out["char_yaw"] = float(v); i += 2
		elif k == "--asset-scale":
			out["asset_scale"] = float(v); i += 2
		elif k == "--hide-mesh":
			out["hide_mesh"] = v; i += 2
		elif k == "--palm-offset":
			out["palm_offset"] = float(v); i += 2
		elif k == "--curl-r":
			out["curl_r"] = float(v); i += 2
		elif k == "--curl-l":
			out["curl_l"] = float(v); i += 2
		elif k == "--grip-mode":
			out["grip_mode"] = v.to_lower(); i += 2
		elif k == "--socket-r":
			out["socket_r"] = v; i += 2
		elif k == "--lean-mult":
			out["lean_mult"] = float(v); i += 2
		elif k == "--head-tuck":
			out["head_tuck"] = float(v); i += 2
		else:
			i += 1
	return out


func _find_skeleton(node: Node) -> Skeleton3D:
	if node is Skeleton3D:
		return node as Skeleton3D
	for c in node.get_children():
		var hit := _find_skeleton(c)
		if hit != null:
			return hit
	return null


func _build_studio_stage(stage: Node3D) -> void:
	# Neutral Look-Dev cyclorama floor + 3-point studio lighting
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.18, 0.21, 0.26)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.80, 0.86, 0.96)
	env.ambient_light_energy = 0.62
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_white = 6.0
	var we := WorldEnvironment.new()
	we.environment = env
	stage.add_child(we)

	var key := DirectionalLight3D.new()
	key.light_color = Color(1.0, 0.97, 0.93)
	key.light_energy = 0.96
	key.shadow_enabled = true
	key.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	key.directional_shadow_max_distance = 6.0
	key.shadow_bias = 0.048
	key.shadow_normal_bias = 2.10
	key.shadow_blur = 0.25
	key.shadow_opacity = 0.38
	key.rotation_degrees = Vector3(-46.0, -34.0, 0.0)
	stage.add_child(key)

	var fill_l := DirectionalLight3D.new()
	fill_l.light_color = Color(0.82, 0.89, 1.0)
	fill_l.light_energy = 0.56
	fill_l.rotation_degrees = Vector3(10.0, -116.0, 0.0)
	stage.add_child(fill_l)

	var fill_r := DirectionalLight3D.new()
	fill_r.light_color = Color(0.84, 0.90, 1.0)
	fill_r.light_energy = 0.52
	fill_r.rotation_degrees = Vector3(12.0, 62.0, 0.0)
	stage.add_child(fill_r)

	var rim := DirectionalLight3D.new()
	rim.light_color = Color(0.94, 0.97, 1.0)
	rim.light_energy = 0.42
	rim.rotation_degrees = Vector3(-16.0, 172.0, 0.0)
	stage.add_child(rim)

	var floor_mi := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(14.0, 14.0)
	floor_mi.mesh = plane
	var fmat := StandardMaterial3D.new()
	fmat.albedo_color = Color(0.24, 0.27, 0.32)
	fmat.roughness = 0.86
	floor_mi.material_override = fmat
	stage.add_child(floor_mi)


func _apply_neutral_hero_stance(skel: Skeleton3D) -> void:
	## Subtle combat-ready stance so the character reads naturally in studio shots (not robotic T-pose)
	var hips := SOCKET_CONTRACT.find_bone_any(skel, ["J_Bip_C_Hips", "mixamorig_Hips"])
	var spine := SOCKET_CONTRACT.find_bone_any(skel, ["J_Bip_C_Spine", "mixamorig_Spine"])
	var mid_chest := SOCKET_CONTRACT.find_bone_any(skel, ["J_Bip_C_Chest", "mixamorig_Spine1"])
	var upper_chest := SOCKET_CONTRACT.find_bone_any(skel, ["J_Bip_C_UpperChest", "mixamorig_Spine2"])
	var neck := SOCKET_CONTRACT.find_bone_any(skel, ["J_Bip_C_Neck", "mixamorig_Neck"])
	var head := SOCKET_CONTRACT.find_bone_any(skel, ["J_Bip_C_Head", "mixamorig_Head"])
	var leg_l := SOCKET_CONTRACT.find_bone_any(skel, ["J_Bip_L_UpperLeg", "mixamorig_LeftUpLeg"])
	var knee_l := SOCKET_CONTRACT.find_bone_any(skel, ["J_Bip_L_LowerLeg", "mixamorig_LeftLeg"])
	var leg_r := SOCKET_CONTRACT.find_bone_any(skel, ["J_Bip_R_UpperLeg", "mixamorig_RightUpLeg"])
	var knee_r := SOCKET_CONTRACT.find_bone_any(skel, ["J_Bip_R_LowerLeg", "mixamorig_RightLeg"])
	if String(_cfg["grip_mode"]) == "bow":
		# Authentic Olympic side-on archer stance (hero shoots along -Z; torso bladed ~46 deg right so left shoulder
		# points toward target, right shoulder draws straight back along arrow line, upright legs keep pleated skirt 100% clean!)
		if hips >= 0:
			skel.set_bone_pose_rotation(hips, skel.get_bone_rest(hips).basis.get_rotation_quaternion() * Quaternion.from_euler(Vector3(-0.02, -0.44, 0.0)))
		if spine >= 0:
			skel.set_bone_pose_rotation(spine, skel.get_bone_rest(spine).basis.get_rotation_quaternion() * Quaternion.from_euler(Vector3(-0.02, -0.12, 0.0)))
		if mid_chest >= 0:
			skel.set_bone_pose_rotation(mid_chest, skel.get_bone_rest(mid_chest).basis.get_rotation_quaternion() * Quaternion.from_euler(Vector3(-0.02, -0.08, 0.0)))
		if upper_chest >= 0:
			skel.set_bone_pose_rotation(upper_chest, skel.get_bone_rest(upper_chest).basis.get_rotation_quaternion() * Quaternion.from_euler(Vector3(-0.02, -0.08, 0.0)))
		if neck >= 0:
			skel.set_bone_pose_rotation(neck, skel.get_bone_rest(neck).basis.get_rotation_quaternion() * Quaternion.from_euler(Vector3(0.02, 0.28, 0.0)))
		if head >= 0:
			skel.set_bone_pose_rotation(head, skel.get_bone_rest(head).basis.get_rotation_quaternion() * Quaternion.from_euler(Vector3(0.03, 0.42, 0.0)))
		if leg_l >= 0:
			skel.set_bone_pose_rotation(leg_l, skel.get_bone_rest(leg_l).basis.get_rotation_quaternion() * Quaternion.from_euler(Vector3(-0.03, 0.0, -0.09)))
		if knee_l >= 0:
			skel.set_bone_pose_rotation(knee_l, skel.get_bone_rest(knee_l).basis.get_rotation_quaternion() * Quaternion.from_euler(Vector3(0.06, 0.0, 0.0)))
		if leg_r >= 0:
			skel.set_bone_pose_rotation(leg_r, skel.get_bone_rest(leg_r).basis.get_rotation_quaternion() * Quaternion.from_euler(Vector3(0.03, 0.0, 0.09)))
		if knee_r >= 0:
			skel.set_bone_pose_rotation(knee_r, skel.get_bone_rest(knee_r).basis.get_rotation_quaternion() * Quaternion.from_euler(Vector3(0.06, 0.0, 0.0)))
		skel.force_update_all_bone_transforms()
		return
	# Authentic athletic tactical shotgun aim stance (hero faces -Z):
	# Torso bladed ~28 deg right (left shoulder leads forward, right shoulder pocket pulls back),
	# noticeable athletic forward lean (-X), head counter-rotated & tucked down into cheek-weld!
	var lm: float = float(_cfg["lean_mult"])
	var ht: float = float(_cfg["head_tuck"])
	if hips >= 0:
		skel.set_bone_pose_rotation(hips, skel.get_bone_rest(hips).basis.get_rotation_quaternion() * Quaternion.from_euler(Vector3(-0.04 * lm, -0.26, 0.0)))
	if spine >= 0:
		skel.set_bone_pose_rotation(spine, skel.get_bone_rest(spine).basis.get_rotation_quaternion() * Quaternion.from_euler(Vector3(-0.08 * lm, -0.10, 0.0)))
	if mid_chest >= 0:
		skel.set_bone_pose_rotation(mid_chest, skel.get_bone_rest(mid_chest).basis.get_rotation_quaternion() * Quaternion.from_euler(Vector3(-0.07 * lm, -0.08, 0.0)))
	if upper_chest >= 0:
		skel.set_bone_pose_rotation(upper_chest, skel.get_bone_rest(upper_chest).basis.get_rotation_quaternion() * Quaternion.from_euler(Vector3(-0.06 * lm, -0.08, 0.0)))
	if neck >= 0:
		skel.set_bone_pose_rotation(neck, skel.get_bone_rest(neck).basis.get_rotation_quaternion() * Quaternion.from_euler(Vector3(0.08 + 0.05 * ht, 0.22 + 0.04 * ht, -0.06 - 0.04 * ht)))
	if head >= 0:
		skel.set_bone_pose_rotation(head, skel.get_bone_rest(head).basis.get_rotation_quaternion() * Quaternion.from_euler(Vector3(0.14 + 0.09 * ht, 0.30 + 0.04 * ht, -0.10 - 0.06 * ht)))
	if leg_l >= 0:
		skel.set_bone_pose_rotation(leg_l, skel.get_bone_rest(leg_l).basis.get_rotation_quaternion() * Quaternion.from_euler(Vector3(-0.22, 0.0, -0.08)))
	if knee_l >= 0:
		skel.set_bone_pose_rotation(knee_l, skel.get_bone_rest(knee_l).basis.get_rotation_quaternion() * Quaternion.from_euler(Vector3(0.28, 0.0, 0.0)))
	if leg_r >= 0:
		skel.set_bone_pose_rotation(leg_r, skel.get_bone_rest(leg_r).basis.get_rotation_quaternion() * Quaternion.from_euler(Vector3(0.14, 0.0, 0.08)))
	if knee_r >= 0:
		skel.set_bone_pose_rotation(knee_r, skel.get_bone_rest(knee_r).basis.get_rotation_quaternion() * Quaternion.from_euler(Vector3(0.20, 0.0, 0.0)))
	skel.force_update_all_bone_transforms()


func _initialize() -> void:
	_cfg = _parse_args()
	_run.call_deferred()


func _project_norm(cam: Camera3D, vp_size: Vector2, world_pos: Vector3) -> Vector2:
	var px := cam.unproject_position(world_pos)
	return Vector2(clampf(px.x / maxf(1.0, vp_size.x), 0.14, 0.86), clampf(px.y / maxf(1.0, vp_size.y), 0.14, 0.86))


func _run() -> void:
	var char_path := String(_cfg["char"])
	var asset_path := String(_cfg["asset"])
	var out_dir := String(_cfg["out"])
	if char_path.is_empty() or asset_path.is_empty():
		printerr("ASSET_LAB FAIL: --char and --asset are required")
		quit(1)
		return
	DirAccess.make_dir_recursive_absolute(out_dir)

	var stage := Node3D.new()
	stage.name = "AssetPoseLabStage"
	root.add_child(stage)
	_build_studio_stage(stage)

	var actor_root := Node3D.new()
	actor_root.name = "LabActorRoot"
	stage.add_child(actor_root)

	var char_packed := load(char_path) as PackedScene
	var asset_packed := load(asset_path) as PackedScene
	if char_packed == null or asset_packed == null:
		printerr("ASSET_LAB FAIL: could not load char or asset scene")
		stage.queue_free()
		quit(1)
		return

	var char_inst := char_packed.instantiate() as Node3D
	var cscale := float(_cfg["char_scale"])
	char_inst.scale = Vector3.ONE * cscale
	char_inst.rotation_degrees = Vector3(0.0, float(_cfg["char_yaw"]), 0.0)
	actor_root.add_child(char_inst)
	var hide_raw := String(_cfg["hide_mesh"])
	if not hide_raw.is_empty():
		var tokens := hide_raw.split(",")
		for n in char_inst.find_children("*", "MeshInstance3D", true, false):
			var mi := n as MeshInstance3D
			var low := mi.name.to_lower()
			for tok in tokens:
				var t := tok.strip_edges().to_lower()
				if not t.is_empty() and t in low:
					mi.visible = false
					break

	var asset_inst := asset_packed.instantiate() as Node3D
	asset_inst.scale = Vector3.ONE * float(_cfg["asset_scale"])
	asset_inst.position = _cfg["anchor"] as Vector3
	asset_inst.rotation_degrees = _cfg["rot_deg"] as Vector3
	actor_root.add_child(asset_inst)

	var skel := _find_skeleton(char_inst)
	if skel == null:
		printerr("ASSET_LAB FAIL: no Skeleton3D in character")
		stage.queue_free()
		quit(1)
		return

	var sock_r_name := String(_cfg["socket_r"])
	var sock_check := SOCKET_CONTRACT.validate_required_sockets(
		asset_inst,
		PackedStringArray([sock_r_name, SOCKET_CONTRACT.GRIP_L, SOCKET_CONTRACT.MUZZLE])
	)
	if not bool(sock_check["ok"]):
		printerr("ASSET_LAB FAIL: missing required sockets: %s" % [sock_check["missing"]])
		stage.queue_free()
		quit(1)
		return

	await process_frame
	_apply_neutral_hero_stance(skel)

	var skel_in_actor := SOCKET_CONTRACT.node_transform_in(skel, actor_root)
	var asset_in_actor := SOCKET_CONTRACT.node_transform_in(asset_inst, actor_root)
	var grip_r_xf := asset_in_actor * SOCKET_CONTRACT.socket_transform_in(asset_inst, sock_r_name)
	var grip_l_xf := asset_in_actor * SOCKET_CONTRACT.socket_transform_in(asset_inst, SOCKET_CONTRACT.GRIP_L)
	var muzzle_xf := asset_in_actor * SOCKET_CONTRACT.socket_transform_in(asset_inst, SOCKET_CONTRACT.MUZZLE)

	var palm_off := float(_cfg["palm_offset"])
	var res_r := SOCKET_IK.solve_arm_to_socket(
		skel, skel_in_actor, true, grip_r_xf, _cfg["pole_r"] as Vector3, 1.0, palm_off, 0.0, true
	)
	var res_l := SOCKET_IK.solve_arm_to_socket(
		skel, skel_in_actor, false, grip_l_xf, _cfg["pole_l"] as Vector3, 1.0, palm_off, 0.0, true
	)
	var gmode := String(_cfg["grip_mode"])
	if gmode == "melee":
		SOCKET_IK.curl_fingers(skel, true, float(_cfg["curl_r"]), [], false, false, false, true)
		SOCKET_IK.curl_fingers(skel, false, float(_cfg["curl_l"]), [], false, false, false, true)
	elif gmode == "bow":
		SOCKET_IK.curl_fingers(skel, true, float(_cfg["curl_r"]), [], false, false, false, true)
		SOCKET_IK.curl_fingers(skel, false, float(_cfg["curl_l"]), [], false, false, false, true)
	else:
		SOCKET_IK.curl_fingers(skel, true, float(_cfg["curl_r"]), [], false, true)
		SOCKET_IK.curl_fingers(skel, false, float(_cfg["curl_l"]), [], true, false)

	var inv_r := INVARIANTS.check_hand_socket_6dof(res_r["palm_xf_root"], grip_r_xf, 0.025, 0.70, sock_r_name)
	var inv_l := INVARIANTS.check_hand_socket_6dof(res_l["palm_xf_root"], grip_l_xf, 0.025, 0.70, "Socket_GripL")
	var inv_summary := INVARIANTS.summarize([inv_r, inv_l])
	print("ASSET_LAB INVARIANT R: %s | %s" % ["PASS" if inv_r["ok"] else "FAIL", inv_r["detail"]])
	print("ASSET_LAB INVARIANT L: %s | %s" % ["PASS" if inv_l["ok"] else "FAIL", inv_l["detail"]])

	# QA-owned standardized 4-view camera rig computed deterministically from grip midpoint
	var focus := (grip_r_xf.origin + grip_l_xf.origin) * 0.5
	var cam := Camera3D.new()
	cam.fov = 39.0
	cam.current = true
	stage.add_child(cam)

	var lbl_1 := "Front 3/4 Hilt Grips (L+R)" if gmode == "melee" else ("Front 3/4 Bow Riser (L)" if gmode == "bow" else "Front 3/4 Forend Grip (L)")
	var lbl_2 := "Right Side Upper Grip (R)" if gmode == "melee" else ("Right Side String Nock (R)" if gmode == "bow" else "Right Side Pistol Grip (R)")
	var lbl_3 := "Left Side Lower Grip (L)" if gmode == "melee" else ("Left Side Riser Grip (L)" if gmode == "bow" else "Left Side Forend Grip (L)")
	var lbl_4 := "Rear 3/4 Katana Grips (R+L)" if gmode == "melee" else ("Rear 3/4 Bow Draw (R)" if gmode == "bow" else "Rear 3/4 Stock & Grip (R)")
	var f_mid := (grip_r_xf.origin + grip_l_xf.origin) * 0.5
	var cam_sc := 1.44 if gmode == "melee" else (1.46 if gmode == "bow" else 1.0)
	var look_y := 0.32 if gmode == "melee" else (0.08 if gmode == "bow" else 0.15)
	var shots := [
		{"file": "01_front_34.png", "eye": focus + Vector3(-0.94, 0.22, -1.56) * cam_sc, "look": focus + Vector3(0.02, look_y, 0.04), "focus_pt": f_mid if gmode == "melee" else grip_l_xf.origin, "crop_label": lbl_1},
		{"file": "02_side_right.png", "eye": focus + Vector3(1.76, 0.20, -0.06) * cam_sc, "look": focus + Vector3(0.0, look_y, -0.04), "focus_pt": f_mid if gmode == "melee" else grip_r_xf.origin, "crop_label": lbl_2},
		{"file": "03_side_left.png", "eye": focus + Vector3(-1.76, 0.20, -0.10) * cam_sc, "look": focus + Vector3(0.0, look_y, -0.06), "focus_pt": f_mid if gmode == "melee" else grip_l_xf.origin, "crop_label": lbl_3},
		{"file": "04_back_34.png", "eye": focus + Vector3(1.08, 0.26, 1.50) * cam_sc, "look": focus + Vector3(0.0, look_y + 0.02, -0.10), "focus_pt": f_mid if gmode == "melee" else grip_r_xf.origin, "crop_label": lbl_4},
	]

	var crops_out: Array[Dictionary] = []
	var vp := root
	for sh in shots:
		cam.look_at_from_position(sh["eye"] as Vector3, sh["look"] as Vector3, Vector3.UP)
		await process_frame
		await process_frame
		await process_frame
		await RenderingServer.frame_post_draw
		var img := vp.get_texture().get_image()
		var fpath := out_dir.path_join(String(sh["file"]))
		img.save_png(fpath)
		var uv := _project_norm(cam, Vector2(img.get_width(), img.get_height()), sh["focus_pt"] as Vector3)
		crops_out.append({
			"file": String(sh["file"]),
			"box": [snappedf(uv.x, 0.001), snappedf(uv.y, 0.001), 0.28, 0.42],
			"label": String(sh["crop_label"]),
		})

	var crops_file := FileAccess.open(out_dir.path_join("crops.json"), FileAccess.WRITE)
	if crops_file:
		crops_file.store_string(JSON.stringify(crops_out, "  "))
		crops_file.close()

	var report := {
		"ok": bool(inv_summary["ok"]),
		"invariants": [inv_r, inv_l],
		"muzzle_pos": [muzzle_xf.origin.x, muzzle_xf.origin.y, muzzle_xf.origin.z],
		"shots": shots.size(),
	}
	var rep_file := FileAccess.open(out_dir.path_join("lab_report.json"), FileAccess.WRITE)
	if rep_file:
		rep_file.store_string(JSON.stringify(report, "  "))
		rep_file.close()

	print("ASSET_LAB DONE: ok=%s shots=%d out=%s" % [str(report["ok"]), shots.size(), out_dir])
	stage.queue_free()
	await process_frame
	quit(0 if bool(report["ok"]) else 1)
