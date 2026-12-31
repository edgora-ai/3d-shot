class_name CoreSocketArmIK
extends RefCounted

## Layer 1 Canonical 6-DOF Paired-Socket Analytical 2-Bone Arm IK + Finger Curl Solver
## Replaces duplicated hand/arm IK across weapons, gliders, vehicles, boats, and mounts.
## Solves Character Palm Center (Char_PalmGripR/L) directly onto Asset Socket (Socket_GripR/L).

const SHOULDER_R := ["J_Bip_R_Shoulder", "mixamorig_RightShoulder", "RightShoulder"]
const SHOULDER_L := ["J_Bip_L_Shoulder", "mixamorig_LeftShoulder", "LeftShoulder"]
const UPPER_R := ["J_Bip_R_UpperArm", "mixamorig_RightArm", "RightUpperArm"]
const UPPER_L := ["J_Bip_L_UpperArm", "mixamorig_LeftArm", "LeftUpperArm"]
const LOWER_R := ["J_Bip_R_LowerArm", "mixamorig_RightForeArm", "RightLowerArm"]
const LOWER_L := ["J_Bip_L_LowerArm", "mixamorig_LeftForeArm", "LeftLowerArm"]
const FINGER_GROUPS := ["Index", "Middle", "Ring", "Little", "Thumb"]


static func resolve_arm_bones(skel: Skeleton3D, is_right: bool) -> Dictionary:
	var shoulder := CoreSocketContract.find_bone_any(skel, SHOULDER_R if is_right else SHOULDER_L)
	var upper := CoreSocketContract.find_bone_any(skel, UPPER_R if is_right else UPPER_L)
	var lower := CoreSocketContract.find_bone_any(skel, LOWER_R if is_right else LOWER_L)
	var hand := CoreSocketContract.find_hand_bone_idx(skel, is_right)
	var l1 := 0.26
	var l2 := 0.25
	if skel != null and upper >= 0 and lower >= 0 and hand >= 0:
		var p_u := skel.get_bone_global_rest(upper).origin
		var p_l := skel.get_bone_global_rest(lower).origin
		var p_h := skel.get_bone_global_rest(hand).origin
		l1 = maxf(0.05, p_u.distance_to(p_l))
		l2 = maxf(0.05, p_l.distance_to(p_h))
	var fingers: Array[Dictionary] = []
	var sleeves: Array[int] = []
	if skel != null:
		var side_tag := "_R_" if is_right else "_L_"
		var alt_tag := "Right" if is_right else "Left"
		for bi in skel.get_bone_count():
			var bn := skel.get_bone_name(bi)
			if bn.ends_with("_end"):
				continue
			if ("Sleeve" in bn or "sleeve" in bn or "TopsUpperArm" in bn) and (side_tag in bn or alt_tag in bn):
				sleeves.append(bi)
				continue
			if not (side_tag in bn or (alt_tag in bn and "Hand" in bn)):
				continue
			for fg in FINGER_GROUPS:
				if fg in bn:
					var seg := 0
					if bn.ends_with("2") or "Intermediate" in bn:
						seg = 1
					elif bn.ends_with("3") or "Distal" in bn:
						seg = 2
					fingers.append({
						"idx": bi,
						"rest": skel.get_bone_rest(bi).basis.get_rotation_quaternion(),
						"thumb": fg == "Thumb",
						"index": fg == "Index",
						"group": fg,
						"seg": seg,
					})
					break
	return {
		"ok": skel != null and upper >= 0 and lower >= 0 and hand >= 0,
		"is_right": is_right,
		"shoulder": shoulder,
		"upper": upper,
		"lower": lower,
		"hand": hand,
		"l1": l1,
		"l2": l2,
		"fingers": fingers,
		"sleeves": sleeves,
	}


static func solve_arm_to_target(
	skel: Skeleton3D,
	skel_in_root: Transform3D,
	is_right: bool,
	wrist_target_root: Vector3,
	pole_root: Vector3,
	weight := 1.0,
	wrist_roll := 0.0,
	use_clavicle := true,
	bones: Dictionary = {}
) -> Dictionary:
	var b := bones if not bones.is_empty() else resolve_arm_bones(skel, is_right)
	if weight <= 0.005 or not bool(b.get("ok", false)):
		return {"ok": false, "reach_clamped": false}

	var s := 1.0 if is_right else -1.0
	var sh_idx: int = b["shoulder"]
	var arm_idx: int = b["upper"]
	var elb_idx: int = b["lower"]
	var hand_idx: int = b["hand"]
	var l1: float = b["l1"]
	var l2: float = b["l2"]

	var inv_xf := skel_in_root.affine_inverse()
	var target_sk: Vector3 = inv_xf * wrist_target_root
	var pole_sk: Vector3 = (inv_xf.basis * pole_root).normalized()

	if use_clavicle and sh_idx >= 0:
		var sh_p := skel.get_bone_parent(sh_idx)
		var sh_p_xf := skel.get_bone_global_pose(sh_p) if sh_p >= 0 else Transform3D.IDENTITY
		var sh_o := (sh_p_xf * skel.get_bone_rest(sh_idx)).origin
		var rel_sh := sh_p_xf.basis.transposed() * (target_sk - sh_o)
		var elev := clampf((rel_sh.y - 0.02) * 0.55, -0.10, 0.28)
		var protr := clampf((-rel_sh.z - 0.14) * 0.42, -0.18, 0.24)
		var sh_q := skel.get_bone_rest(sh_idx).basis.get_rotation_quaternion() * Quaternion.from_euler(Vector3(0.0, s * protr, s * elev))
		var cur_sh := skel.get_bone_pose_rotation(sh_idx)
		skel.set_bone_pose_rotation(sh_idx, cur_sh.slerp(sh_q, weight * 0.72))
		skel.force_update_all_bone_transforms()

	var arm_p := skel.get_bone_parent(arm_idx)
	var arm_p_xf := skel.get_bone_global_pose(arm_p) if arm_p >= 0 else Transform3D.IDENTITY
	var shoulder_pos := (arm_p_xf * skel.get_bone_rest(arm_idx)).origin
	var to_t := target_sk - shoulder_pos
	var raw_dist := to_t.length()
	if raw_dist < 0.001:
		return {"ok": false, "reach_clamped": true}

	var dir := to_t / raw_dist
	var max_reach := (l1 + l2) * 0.996
	var min_reach := absf(l1 - l2) + 0.025
	var dist := clampf(raw_dist, min_reach, max_reach)
	var reach_clamped := raw_dist > max_reach or raw_dist < min_reach

	var cos_a := clampf((l1 * l1 + dist * dist - l2 * l2) / (2.0 * l1 * dist), -1.0, 1.0)
	var sin_a := sqrt(maxf(0.0, 1.0 - cos_a * cos_a))
	var bend_dir := pole_sk - dir * pole_sk.dot(dir)
	if bend_dir.length_squared() < 0.0004:
		bend_dir = Vector3.DOWN - dir * Vector3.DOWN.dot(dir)
	if bend_dir.length_squared() < 0.0004:
		bend_dir = Vector3.BACK - dir * Vector3.BACK.dot(dir)
	bend_dir = bend_dir.normalized()

	var u_want := (dir * cos_a + bend_dir * sin_a).normalized()
	var elbow_pos := shoulder_pos + u_want * l1
	var wrist_pos := shoulder_pos + dir * dist
	var f_want := (wrist_pos - elbow_pos).normalized()

	var hinge := (bend_dir.cross(dir) if s > 0.0 else dir.cross(bend_dir)).normalized()
	if hinge.length_squared() < 0.001:
		hinge = Vector3.UP
	var x_u := u_want * s
	var z_u := x_u.cross(hinge).normalized()
	var y_u := z_u.cross(x_u).normalized()
	var g_upper := Basis(x_u, y_u, z_u).orthonormalized()

	var x_f := f_want * s
	var z_f := x_f.cross(hinge).normalized()
	var y_f := z_f.cross(x_f).normalized()
	var g_lower := Basis(x_f, y_f, z_f).orthonormalized()

	var q_upper := (arm_p_xf.basis.transposed() * g_upper).get_rotation_quaternion()
	var q_lower := (g_upper.transposed() * g_lower).get_rotation_quaternion()

	var cur_u := skel.get_bone_pose_rotation(arm_idx)
	var cur_l := skel.get_bone_pose_rotation(elb_idx)
	var final_u := cur_u.slerp(q_upper, weight) if weight < 0.995 else q_upper
	var final_l := cur_l.slerp(q_lower, weight) if weight < 0.995 else q_lower
	skel.set_bone_pose_rotation(arm_idx, final_u)
	skel.set_bone_pose_rotation(elb_idx, final_l)

	var q_hand_rest := skel.get_bone_rest(hand_idx).basis.get_rotation_quaternion()
	if absf(wrist_roll) > 0.001:
		var q_hand := q_hand_rest * Quaternion(Vector3.RIGHT, wrist_roll * s)
		skel.set_bone_pose_rotation(hand_idx, skel.get_bone_pose_rotation(hand_idx).slerp(q_hand, weight))
	else:
		skel.set_bone_pose_rotation(hand_idx, skel.get_bone_pose_rotation(hand_idx).slerp(q_hand_rest, weight))

	for s_idx in b["sleeves"]:
		skel.set_bone_pose_rotation(s_idx, final_u)
	skel.force_update_all_bone_transforms()

	return {
		"ok": true,
		"reach_clamped": reach_clamped,
		"forearm_dir_root": (skel_in_root.basis.orthonormalized() * f_want).normalized(),
		"elbow_root": skel_in_root * elbow_pos,
		"wrist_root": skel_in_root * wrist_pos,
	}


static func solve_arm_to_socket(
	skel: Skeleton3D,
	skel_in_root: Transform3D,
	is_right: bool,
	socket_xf_root: Transform3D,
	pole_root: Vector3,
	weight := 1.0,
	palm_offset := 0.068,
	wrist_roll := 0.0,
	align_hand_orientation := true,
	bones: Dictionary = {}
) -> Dictionary:
	## 6-DOF Paired-Socket Solver:
	## Places Char_PalmGrip (offset `palm_offset` distal to wrist) directly onto `socket_xf_root.origin`
	## and aligns hand dorsal/roll orientation to `socket_xf_root.basis` within anatomical wrist limits.
	var b := bones if not bones.is_empty() else resolve_arm_bones(skel, is_right)
	if weight <= 0.005 or not bool(b.get("ok", false)):
		return {"ok": false, "palm_err_m": 999.0}

	var upper_idx: int = b["upper"]
	var hand_idx: int = b["hand"]
	var s := 1.0 if is_right else -1.0
	var shoulder_root := (skel_in_root * skel.get_bone_global_pose(upper_idx)).origin
	var init_dir := (socket_xf_root.origin - shoulder_root).normalized()
	if init_dir.length_squared() < 1e-4:
		init_dir = -socket_xf_root.basis.z.normalized()

	# 2-pass exact palm back-projection eliminates the 6.8cm wrist-vs-palm overshoot error
	var wrist_target := socket_xf_root.origin - init_dir * palm_offset
	var res := solve_arm_to_target(skel, skel_in_root, is_right, wrist_target, pole_root, weight, wrist_roll, true, b)
	if bool(res.get("ok", false)):
		var f_dir: Vector3 = res["forearm_dir_root"]
		wrist_target = socket_xf_root.origin - f_dir * palm_offset
		res = solve_arm_to_target(skel, skel_in_root, is_right, wrist_target, pole_root, weight, wrist_roll, true, b)

	# Keep LowerArm 100% twist-free (VRM rigs lack an intermediate forearm-twist bone, so twisting
	# LowerArm collapses the elbow mesh). Achieve palm-up cradle via biomechanical elbow-drop pole
	# vector + smooth anatomical Hand roll!
	if align_hand_orientation and bool(res.get("ok", false)):
		var lower_idx: int = b["lower"]
		skel.force_update_all_bone_transforms()
		var lower_xf := skel_in_root * skel.get_bone_global_pose(lower_idx)
		var lower_b := lower_xf.basis.orthonormalized()
		var f_axis: Vector3 = (lower_b.x * s).normalized()
		var cur_up := lower_b.y.normalized()
		var want_up := socket_xf_root.basis.y - f_axis * socket_xf_root.basis.y.dot(f_axis)
		if want_up.length_squared() > 0.04:
			want_up = want_up.normalized()
			var sin_r := f_axis.dot(cur_up.cross(want_up))
			var cos_r := cur_up.dot(want_up)
			var hand_twist := clampf(atan2(sin_r, cos_r), -1.85, 1.85) + wrist_roll
			var q_rest := skel.get_bone_rest(hand_idx).basis.get_rotation_quaternion()
			var q_roll := q_rest * Quaternion(Vector3.RIGHT, hand_twist * s)
			skel.set_bone_pose_rotation(hand_idx, skel.get_bone_pose_rotation(hand_idx).slerp(q_roll, weight))
		skel.force_update_all_bone_transforms()

	var palm_xf := CoreSocketContract.char_palm_transform_in(skel, skel_in_root, is_right, palm_offset)
	var palm_err := palm_xf.origin.distance_to(socket_xf_root.origin)
	res["palm_xf_root"] = palm_xf
	res["palm_err_m"] = palm_err
	return res


static func curl_fingers(
	skel: Skeleton3D,
	is_right: bool,
	curl: float,
	cached_fingers: Array = [],
	thumb_adduct_only := false,
	trigger_finger := false,
	swim_paddle := false,
	melee_grip := false
) -> void:
	## Verified VRM/Humanoid finger + thumb wrap.
	## Right-hand rule on VRM rest thumb (+-X, -Z):
	##   ry = -s * a adducts thumb FORWARD toward fingertips/grip (never backward toward wrist!)
	##   rz = -s * b curls distal thumb cleanly inward toward -Y palm.
	##   thumb_adduct_only=true keeps thumb sleekly tucked low along ribbed forend handguards.
	##   trigger_finger=true extends Index finger forward cleanly onto/alongside trigger guard.
	##   swim_paddle=true aligns all digits into a flat, tightly adducted hydrodynamic swimmer's paddle.
	##   melee_grip=true wraps all 4 tightly adducted fingers AND curls thumb DOWN & INWARD over index/middle.
	if skel == null:
		return
	var fingers := cached_fingers
	if fingers.is_empty():
		fingers = resolve_arm_bones(skel, is_right)["fingers"]
	var s := 1.0 if is_right else -1.0
	var c := clampf(curl, 0.0, 1.0)
	for f in fingers:
		var bi: int = f["idx"]
		var rest_q: Quaternion = f["rest"]
		var seg: int = f["seg"]
		var dq: Quaternion
		if swim_paddle:
			if bool(f["thumb"]):
				# Tuck thumb completely flush alongside index finger (watertight swimmer paddle, zero splay!)
				var tk: float = float([0.65, 0.34, 0.22][clampi(seg, 0, 2)])
				dq = Quaternion.from_euler(Vector3(0.10 * tk, -s * 0.78 * tk, -s * 0.16 * tk))
			else:
				# Adduct all 4 fingers tightly together laterally (eliminate VRM bind-pose starfish gaps!) + subtle cup
				var grp: String = String(f.get("group", "Middle"))
				var add_y := 0.0
				if seg == 0:
					if grp == "Index":
						add_y = -s * 0.17
					elif grp == "Ring":
						add_y = s * 0.15
					elif grp == "Little":
						add_y = s * 0.28
				var fk: float = float([0.12, 0.14, 0.10][clampi(seg, 0, 2)])
				dq = Quaternion.from_euler(Vector3(0.0, add_y, -s * fk))
		elif melee_grip:
			if bool(f["thumb"]):
				# Firm closed fist / katana / bow-riser thumb lock: positive rx tilts thumb DOWN toward palm, ry adducts forward over index finger!
				var rx_m := 0.36 * c if seg == 0 else (0.28 * c if seg == 1 else 0.18 * c)
				var ry_m := -s * 0.78 * c if seg == 0 else (-s * 0.44 * c if seg == 1 else -s * 0.28 * c)
				var rz_m := -s * 0.24 * c if seg == 0 else (-s * 0.42 * c if seg == 1 else -s * 0.46 * c)
				dq = Quaternion.from_euler(Vector3(rx_m, ry_m, rz_m))
			else:
				# Tightly closed, vertically adducted 4-finger cylindrical handle wrap (ZERO finger spread or loose pinky!)
				var grp_m: String = String(f.get("group", "Middle"))
				var add_ym := 0.0
				if seg == 0:
					if grp_m == "Index": add_ym = -s * 0.14
					elif grp_m == "Ring": add_ym = s * 0.14
					elif grp_m == "Little": add_ym = s * 0.26
				var pinky_boost := 1.12 if grp_m == "Little" else 1.0
				var km: float = float([1.08, 1.44, 1.04][clampi(seg, 0, 2)]) * c * pinky_boost
				dq = Quaternion.from_euler(Vector3(0.0, add_ym, -s * km))
		elif bool(f["thumb"]):
			var k: float = float([0.70, 0.80, 0.68][clampi(seg, 0, 2)]) * c
			if thumb_adduct_only:
				# Cradling a rifle/shotgun forend palm-up: relaxed thumb resting cleanly OUTSIDE left chamfer (ZERO wall penetration!)
				var rx_t := 0.14 * c if seg == 0 else (0.06 * c if seg == 1 else 0.02 * c)
				var ry_t := -s * 0.34 * c if seg == 0 else (-s * 0.12 * c if seg == 1 else -s * 0.06 * c)
				var rz_t := 0.0 if seg == 0 else (-s * 0.04 * c if seg == 1 else -s * 0.06 * c)
				dq = Quaternion.from_euler(Vector3(rx_t, ry_t, rz_t))
			else:
				# Wrapping around a vertical pistol grip: snug thumb tucked neatly along upper-left grip cheek (ZERO medial splay & ZERO front flare!)
				var rx_p := 0.34 * c if seg == 0 else (0.24 * c if seg == 1 else 0.16 * c)
				var ry_p := -s * 0.62 * c if seg == 0 else (-s * 0.32 * c if seg == 1 else -s * 0.22 * c)
				var rz_p := -s * 0.36 * c if seg == 0 else (-s * 0.44 * c if seg == 1 else -s * 0.46 * c)
				dq = Quaternion.from_euler(Vector3(rx_p, ry_p, rz_p))
		elif trigger_finger and bool(f.get("index", false)):
			# Natural isolated index finger reaching cleanly forward inside the 29mm trigger window onto front face of brass trigger
			if seg == 0:
				dq = Quaternion.from_euler(Vector3(0.0, -s * 0.04 * c, -s * 0.04 * c))
			elif seg == 1:
				dq = Quaternion.from_euler(Vector3(0.0, 0.0, -s * 0.38 * c))
			else:
				dq = Quaternion.from_euler(Vector3(0.0, 0.0, -s * 0.42 * c))
		elif thumb_adduct_only:
			# Tightly adducted cylindrical forend cradle (eliminates loose C-hook & finger spread!)
			var grp: String = String(f.get("group", "Middle"))
			var add_y := 0.0
			if seg == 0:
				if grp == "Index": add_y = -s * 0.14
				elif grp == "Ring": add_y = s * 0.12
				elif grp == "Little": add_y = s * 0.24
			var k: float = float([1.02, 1.38, 0.96][clampi(seg, 0, 2)]) * c
			dq = Quaternion.from_euler(Vector3(0.0, add_y, -s * k))
		elif trigger_finger:
			# Snug, tightly adducted 3-finger pistol-grip wrap BELOW trigger guard (ZERO splayed rake/claw gaps!)
			var grp: String = String(f.get("group", "Middle"))
			var add_y := 0.0
			if seg == 0:
				if grp == "Ring": add_y = s * 0.14
				elif grp == "Little": add_y = s * 0.28
			var k: float = float([1.14, 1.48, 1.08][clampi(seg, 0, 2)]) * c
			dq = Quaternion.from_euler(Vector3(0.0, add_y, -s * k))
		else:
			var k: float = float([0.78, 1.02, 0.74][clampi(seg, 0, 2)]) * c
			dq = Quaternion.from_euler(Vector3(0.0, 0.0, -s * k))
		skel.set_bone_pose_rotation(bi, rest_q * dq)
	skel.force_update_all_bone_transforms()
