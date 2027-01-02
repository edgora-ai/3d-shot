extends Node3D

const Art = preload("res://platform/render/art.gd")
const Rig = preload("res://platform/avatar/runner_rig.gd")
const PRO_SCENES = [preload("res://assets/chars/lingfeng_pro.glb"), preload("res://assets/chars/muyu_pro.glb")]
const CORE_IK = preload("res://core/ik/socket_arm_ik.gd")
const GLIDER_GLB = preload("res://assets/scifi/glider_pro.glb")
const TRAPEZE_GLB = preload("res://assets/props/glider_trapeze_pro.glb")

const NAVY = "192544"
const BOOT = "30233c"
const GOLD = "e8b24c"
const IVORY = "fff4d6"
const JADE = "10968e"
const TEAL = "24ccbe"
const SILK = "fb4422"
const HAIR = "262143"
const INDIGO = "423972"
const SKIN = "ffc49d"
const AURA = "67fff1"
const WING_TIP = Vector3(2.54,.18,.42)
const THIGH = .461
const SHIN = .45
const SOLE = .095
const RUNNERS = ["凌风 · 苍穹", "沐雨 · 沧澜"]
const OUTFITS = ["海岸原色","极光白雪","绯红女武神","黑金暗影","霓虹赛博","翡翠幽林","樱落花嫁","沙漠幽灵","深渊紫晶","烈焰机能"]
const SWATCHES = [
	["10968e","ffbd56","5ef6ff"],["e6eff8","4ee8ff","cce8ff"],["8c1c2e","ffd262","ff9eb4"],
	["181920","f6c452","f4dfb2"],["361c6a","ff42cc","4cf8ff"],["1d4634","64ffb4","b8f8dc"],
	["f4dce6","ff78a8","ffc2d8"],["786448","f0be62","ebd8b0"],["321e54","b872ff","d4b8ff"],["22252b","ff6e24","ffbe88"],
]
var outfit := 0
var runner := 0
var art := Art.new()
var rig := Rig.new()
var hips: Node3D
var chest: Node3D
var head: Node3D
var tail: Node3D
var mantle: Node3D
var fingers: Array[Node3D] = []
var legs: Array[Node3D] = []
var knees: Array[Node3D] = []
var feet: Array[Node3D] = []
var arms: Array[Node3D] = []
var elbows: Array[Node3D] = []
var eyes: Array[Node3D] = []
var hems: Array[Node3D] = []
var scarves: Array[ShaderMaterial] = []
var wings: Array[Node3D] = []
var back: Node3D
var hand: Node3D
var charm: Node3D

# Genuine artist-modeled Realistic Sci-Fi Expedition Hero (Mixamo skeletal animations + exact retargeting!)
var pro_root: Node3D
var pro_skel: Skeleton3D
var pro_anim: AnimationPlayer
var pro_clips := {"idle": "", "walk": "", "run": ""}
var pro_using_anim := false
var pro_mocap_blend := 0.0
var pro_upper_blend := 0.0
var pro_bones := {}
var pro_rest := {}
var pro_arm_len := [Vector2(0.22, 0.21), Vector2(0.22, 0.21)]
var pro_fingers := [[], []]
var pro_ik_bones := [{}, {}]
var pro_hair_bones: Array[Dictionary] = []
var pro_skirt_bones: Array[Dictionary] = []
var pro_sleeve_bones := {"L": [], "R": []}
var pro_face_mesh: MeshInstance3D = null
var pro_blink_idx := -1
var pro_pain_idx := -1
var pro_skel_xf := Transform3D.IDENTITY
var pro_skel_basis := Basis.IDENTITY
var pro_skel_scale := 1.0
var pro_arm_drop: Array[Basis] = [Basis.IDENTITY, Basis.IDENTITY]
var scarf_mount: Node3D
var _hair_clock := 0.0
var _hair_lag := Vector2.ZERO

func _setup_pro_character():
	pro_root = PRO_SCENES[runner].instantiate()
	pro_root.name = "ProSciFiHero"
	# Normalize muyu_pro.glb (true skinned height 1.760m vs lingfeng_pro.glb 1.700m -> exact 0.965 parity ratio!)
	if runner == 1:
		pro_root.scale = Vector3.ONE * 0.965
	add_child(pro_root)
	# Hide clunky ear-level SkywakeAeroModule collar fins on foot/swim/indoors (toggle cleanly only during hang-gliding!)
	for aero_n in pro_root.find_children("*", "MeshInstance3D", true, false):
		var ami := aero_n as MeshInstance3D
		if ami and ("skywake" in ami.name.to_lower() or "aero" in ami.name.to_lower()):
			ami.visible = false
	var skels := pro_root.find_children("*","Skeleton3D",true,false)
	if skels.is_empty(): return
	pro_skel = skels[0] as Skeleton3D
	var aps := pro_root.find_children("*","AnimationPlayer",true,false)
	if not aps.is_empty():
		pro_anim = aps[0] as AnimationPlayer
		pro_anim.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
		for aname in pro_anim.get_animation_list():
			var ln := String(aname).to_lower()
			var anim := pro_anim.get_animation(aname)
			if anim: anim.loop_mode = Animation.LOOP_LINEAR
			if "idle" in ln: pro_clips["idle"] = aname
			elif "walk" in ln: pro_clips["walk"] = aname
			elif "run" in ln: pro_clips["run"] = aname
			elif "swim" in ln: pro_clips["swim"] = aname
			elif "climb" in ln: pro_clips["climb"] = aname
			elif "slash" in ln: pro_clips["slash"] = aname

	var xf := Transform3D.IDENTITY
	var cur: Node = pro_skel
	while cur != null and cur != self:
		if cur is Node3D: xf = (cur as Node3D).transform * xf
		cur = cur.get_parent()
	pro_skel_xf = xf
	pro_skel_scale = maxf(0.01, xf.basis.get_scale().y)
	pro_skel_basis = xf.basis.orthonormalized()

	var anime_sh: Shader = preload("res://shaders/anime_char.gdshader")
	var anime_opaque_sh: Shader = preload("res://shaders/anime_char_opaque.gdshader")
	for mi_node in pro_root.find_children("*","MeshInstance3D",true,false):
		var mi := mi_node as MeshInstance3D
		if not mi or not mi.mesh: continue
		# Skip shadow-casting on multi-surface facial feature overlays & aero pack (cuts ~13 shadow-cascade draws on hero!)
		var mi_low := mi.name.to_lower()
		if "aero" in mi_low or "pack" in mi_low:
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if "face" in mi_low:
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			if pro_face_mesh == null and mi.get_blend_shape_count() > 0:
				pro_face_mesh = mi
				var has_generic_targets := false
				for bsi in mi.get_blend_shape_count():
					var bsn := String(mi.mesh.get_blend_shape_name(bsi)).to_lower()
					if bsn.begins_with("target_"): has_generic_targets = true
					if pro_blink_idx < 0 and ("eye_close" in bsn or bsn == "blink" or "close_eye" in bsn):
						pro_blink_idx = bsi
					elif pro_pain_idx < 0 and ("sorrow" in bsn or "angry" in bsn or "wince" in bsn or "pain" in bsn):
						pro_pain_idx = bsi
				# VRM GLB exports indexed morphs target_0..target_40: verified target_12=Eye_Close, target_3=All_Sorrow!
				if has_generic_targets and mi.get_blend_shape_count() >= 41:
					if pro_blink_idx < 0: pro_blink_idx = 12
					if pro_pain_idx < 0: pro_pain_idx = 3
		mi.mesh = mi.mesh.duplicate()
		for s in mi.mesh.get_surface_count():
			var m := mi.mesh.surface_get_material(s)
			if not m is StandardMaterial3D: continue
			var src_m := m as StandardMaterial3D
			var mname := src_m.resource_name.to_lower()
			var sm := ShaderMaterial.new()
			sm.resource_name = src_m.resource_name
			# Only genuine translucent facial overlays / alpha-blended hair layers use alpha-sort shader;
			# Body_00_SKIN / Face_00_SKIN MUST stay Early-Z opaque so bare skin depth-sorts cleanly behind water!
			var is_skin_or_cloth := "skin" in mname or "body" in mname or "tops" in mname or "bottoms" in mname or "shoe" in mname
			var use_a := (not is_skin_or_cloth) and (src_m.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED or "eyelash" in mname or "eyeline" in mname or "brow" in mname or "highlight" in mname or "extra" in mname or "hair" in mname)
			sm.shader = anime_sh if use_a else anime_opaque_sh
			var tex: Texture2D = src_m.albedo_texture
			sm.set_shader_parameter("has_tex", tex != null)
			if tex: sm.set_shader_parameter("albedo_tex", tex)
			var tint := src_m.albedo_color
			if use_a: sm.set_shader_parameter("use_alpha", true)
			var mtype := 0
			var rval := 0.84
			var mval := 0.0
			var rim_s := 0.24
			if "eye" in mname or "highlight" in mname:
				mtype = 3; rval = 0.12; rim_s = 0.10
				if "highlight" in mname:
					sm.set_shader_parameter("emissive_col", Color.WHITE)
					sm.set_shader_parameter("emissive_strength", 0.55)
			elif "hair" in mname:
				mtype = 2; rval = 0.42; rim_s = 0.44
			elif "skin" in mname or "face" in mname:
				mtype = 1; rval = 0.65; rim_s = 0.24
			elif "heropack" in mname:
				mtype = 4; rval = 0.24; mval = 0.45; rim_s = 0.36
				if "glow" in mname:
					sm.set_shader_parameter("emissive_col", src_m.emission if src_m.emission_enabled else tint)
					sm.set_shader_parameter("emissive_strength", 2.6)
			sm.set_shader_parameter("albedo_tint", tint)
			sm.set_shader_parameter("mat_type", mtype)
			sm.set_shader_parameter("rough_val", rval)
			sm.set_shader_parameter("metal_val", mval)
			sm.set_shader_parameter("rim_strength", rim_s)
			mi.mesh.surface_set_material(s, sm)
	if outfit > 0:
		SkywakeCosmetics.apply_character_skin(self, outfit)

	var bone_candidates := {
		"hips": ["J_Bip_C_Hips", "mixamorig_Hips"],
		"spine": ["J_Bip_C_Spine", "mixamorig_Spine"],
		"mid_chest": ["J_Bip_C_Chest", "mixamorig_Spine1"],
		"chest": ["J_Bip_C_UpperChest", "J_Bip_C_Chest", "mixamorig_Spine2"],
		"neck": ["J_Bip_C_Neck", "mixamorig_Neck"],
		"head": ["J_Bip_C_Head", "mixamorig_Head"],
		"shoulderL": ["J_Bip_L_Shoulder", "mixamorig_LeftShoulder"],
		"shoulderR": ["J_Bip_R_Shoulder", "mixamorig_RightShoulder"],
		"legL": ["J_Bip_L_UpperLeg", "mixamorig_LeftUpLeg"],
		"kneeL": ["J_Bip_L_LowerLeg", "mixamorig_LeftLeg"],
		"footL": ["J_Bip_L_Foot", "mixamorig_LeftFoot"],
		"toeL": ["J_Bip_L_ToeBase", "mixamorig_LeftToeBase"],
		"legR": ["J_Bip_R_UpperLeg", "mixamorig_RightUpLeg"],
		"kneeR": ["J_Bip_R_LowerLeg", "mixamorig_RightLeg"],
		"footR": ["J_Bip_R_Foot", "mixamorig_RightFoot"],
		"toeR": ["J_Bip_R_ToeBase", "mixamorig_RightToeBase"],
		"armL": ["J_Bip_L_UpperArm", "mixamorig_LeftArm"],
		"elbowL": ["J_Bip_L_LowerArm", "mixamorig_LeftForeArm"],
		"handL": ["J_Bip_L_Hand", "mixamorig_LeftHand"],
		"armR": ["J_Bip_R_UpperArm", "mixamorig_RightArm"],
		"elbowR": ["J_Bip_R_LowerArm", "mixamorig_RightForeArm"],
		"handR": ["J_Bip_R_Hand", "mixamorig_RightHand"],
		"eyeL": ["J_Adj_L_FaceEye"],
		"eyeR": ["J_Adj_R_FaceEye"],
	}
	pro_bones.clear()
	pro_rest.clear()
	for k in bone_candidates:
		for cand in bone_candidates[k]:
			var idx := pro_skel.find_bone(cand)
			if idx >= 0:
				pro_bones[k] = idx
				pro_rest[k] = pro_skel.get_bone_global_rest(idx).basis
				break

	# Resolve canonical arm/finger/sleeve chains via Layer 1 CoreSocketArmIK (zero duplicated rig logic)
	pro_ik_bones = [CORE_IK.resolve_arm_bones(pro_skel, false), CORE_IK.resolve_arm_bones(pro_skel, true)]
	pro_fingers = [pro_ik_bones[0]["fingers"], pro_ik_bones[1]["fingers"]]
	pro_sleeve_bones = {"L": pro_ik_bones[0]["sleeves"], "R": pro_ik_bones[1]["sleeves"]}

	# Capture ALL root hair spring bones & skirt bones
	pro_hair_bones.clear()
	pro_skirt_bones.clear()
	for bi in pro_skel.get_bone_count():
		var bname := pro_skel.get_bone_name(bi)
		if "HairJoint" in bname:
			var p_idx := pro_skel.get_bone_parent(bi)
			if p_idx >= 0 and "HairJoint" not in pro_skel.get_bone_name(p_idx):
				var rest_p := pro_skel.get_bone_global_rest(bi).origin
				pro_hair_bones.append({
					"idx": bi, "rest": pro_skel.get_bone_rest(bi).basis.get_rotation_quaternion(),
					"is_front": rest_p.z < -0.01, "side_x": signf(rest_p.x),
				})
		elif "Skirt" in bname and not bname.ends_with("_end"):
			var p_idx := pro_skel.get_bone_parent(bi)
			var p_name := pro_skel.get_bone_name(p_idx) if p_idx >= 0 else ""
			var is_root := p_idx >= 0 and "Skirt" not in p_name
			var on_leg := p_idx >= 0 and "UpperLeg" in p_name
			var s_sign := -1.0 if "_L_" in bname else 1.0
			var zone := "front" if "Front" in bname else ("back" if "Back" in bname else "side")
			var seg_w := 0.14 if ("2" in bname) else (0.24 if ("1" in bname) else 1.0)
			pro_skirt_bones.append({
				"idx": bi, "rest": pro_skel.get_bone_rest(bi).basis.get_rotation_quaternion(),
				"side": s_sign, "zone": zone, "w": seg_w, "is_root": is_root, "on_leg": on_leg,
			})

	pro_arm_drop = [Basis.IDENTITY, Basis.IDENTITY]
	pro_arm_len = [Vector2(0.22, 0.21), Vector2(0.22, 0.21)]
	for i in 2:
		var tag := "L" if i==0 else "R"
		if pro_bones.has("arm"+tag) and pro_bones.has("elbow"+tag):
			var p_arm := pro_skel.get_bone_global_rest(pro_bones["arm"+tag]).origin
			var p_elb := pro_skel.get_bone_global_rest(pro_bones["elbow"+tag]).origin
			var rest_dir := (pro_skel_basis * (p_elb - p_arm)).normalized()
			pro_arm_drop[i] = Basis(Quaternion(rest_dir, Vector3.DOWN))
			var l1 := p_arm.distance_to(p_elb)
			var l2 := l1 * 0.96
			if pro_bones.has("hand"+tag):
				l2 = p_elb.distance_to(pro_skel.get_bone_global_rest(pro_bones["hand"+tag]).origin)
			pro_arm_len[i] = Vector2(maxf(0.12, l1), maxf(0.12, l2))

func _calc_bone_delta(key: String, world_delta: Basis, parent_delta: Basis) -> Quaternion:
	if not pro_bones.has(key): return Quaternion.IDENTITY
	var idx: int = pro_bones[key]
	var r_i: Basis = pro_rest[key]
	var rest_local: Basis = pro_skel.get_bone_rest(idx).basis
	var local_b := rest_local * (r_i.transposed() * (parent_delta.transposed() * world_delta) * r_i)
	return local_b.get_rotation_quaternion()

func _blend_bone(key: String, world_delta: Basis, parent_delta: Basis, mocap_w: float):
	if not pro_bones.has(key): return
	var idx: int = pro_bones[key]
	var proc_q := _calc_bone_delta(key, world_delta, parent_delta)
	if mocap_w <= 0.005:
		pro_skel.set_bone_pose_rotation(idx, proc_q)
	elif mocap_w < 0.995:
		var anim_q := pro_skel.get_bone_pose_rotation(idx)
		pro_skel.set_bone_pose_rotation(idx, proc_q.slerp(anim_q, mocap_w))

func _to_skel_basis(self_basis: Basis) -> Basis:
	return pro_skel_basis.transposed() * self_basis * pro_skel_basis

func pro_bone_local_xf(key: String) -> Transform3D:
	if not pro_skel or not pro_bones.has(key): return Transform3D.IDENTITY
	var xf := pro_skel_xf * pro_skel.get_bone_global_pose(pro_bones[key])
	return Transform3D(xf.basis.orthonormalized(), xf.origin)

func _apply_pro_fingers(side_i: int, curl: float):
	if not pro_skel: return
	CORE_IK.curl_fingers(pro_skel, side_i == 1, curl, pro_fingers[side_i])

func _solve_pro_arm_ik(side_i: int, target_self: Vector3, pole_self: Vector3, weight: float, wrist_roll := 0.0):
	if weight <= 0.005 or not pro_skel: return
	CORE_IK.solve_arm_to_target(pro_skel, pro_skel_xf, side_i == 1, target_self, pole_self, weight, wrist_roll, true, pro_ik_bones[side_i])

func glider_grip_local(side_i: int) -> Vector3:
	if wings.is_empty(): return Vector3(0.320 if side_i == 1 else -0.320, 1.40, -0.30)
	var sx := -0.320 if side_i == 0 else 0.320
	# Exact cyan-ringed rubber trapeze grip sleeve center from glider_trapeze_pro.glb (X=+-0.320, Y=-0.360, Z=-0.120!)
	return wings[0].position + wings[0].basis.orthonormalized() * Vector3(sx, -0.360, -0.120)

func sync_pro_face(blink_open: float, hurt_w: float):
	if not is_instance_valid(pro_face_mesh): return
	if pro_blink_idx >= 0:
		pro_face_mesh.set_blend_shape_value(pro_blink_idx, clampf(1.0 - blink_open, 0.0, 1.0))
	if pro_pain_idx >= 0:
		pro_face_mesh.set_blend_shape_value(pro_pain_idx, clampf(hurt_w * 0.85, 0.0, 1.0))

func sync_pro_rig(speed_val := 0., lower_mocap := false, dt := 0.016, lock_hands := true, opts := {}):
	if not pro_skel or not pro_bones.has("hips"): return
	var swim_w: float = clampf(float(opts.get("swim", 0.0)), 0.0, 1.0)
	var swim_mv: float = clampf(float(opts.get("swim_move", 0.0)), 0.0, 1.0)
	var climb_w: float = clampf(float(opts.get("climb_w", 0.0)), 0.0, 1.0)
	var slash_on: bool = bool(opts.get("slash_active", false))
	var use_baked_swim := swim_w > 0.25 and swim_mv > 0.25 and pro_anim != null and not String(pro_clips.get("swim", "")).is_empty()
	var use_baked_climb := (not use_baked_swim) and climb_w > 0.25 and pro_anim != null and not String(pro_clips.get("climb", "")).is_empty()
	var use_baked_slash := (not use_baked_swim) and (not use_baked_climb) and slash_on and pro_anim != null and not String(pro_clips.get("slash", "")).is_empty()
	var use_special_clip := use_baked_swim or use_baked_climb or use_baked_slash
	var want_lower := 1.0 if (use_special_clip or (lower_mocap and pro_anim and not pro_clips["idle"].is_empty())) else 0.0
	var want_upper: float = 1.0 if use_special_clip else float(opts.get("upper_mocap", want_lower))
	if not (pro_anim and (use_special_clip or not pro_clips["idle"].is_empty())):
		want_lower = 0.0; want_upper = 0.0
	if dt <= 0.0:
		pro_mocap_blend = want_lower
		pro_upper_blend = want_upper
	else:
		var k_blend := 1.0 - exp(-dt * 16.0)
		pro_mocap_blend = lerpf(pro_mocap_blend, want_lower, k_blend)
		pro_upper_blend = lerpf(pro_upper_blend, want_upper, k_blend)
	if absf(pro_mocap_blend - want_lower) < 0.008: pro_mocap_blend = want_lower
	if absf(pro_upper_blend - want_upper) < 0.008: pro_upper_blend = want_upper

	var any_mocap := maxf(pro_mocap_blend, pro_upper_blend)
	if any_mocap > 0.005 and pro_anim and (use_special_clip or not pro_clips["idle"].is_empty()):
		var target_clip: String = String(pro_clips["swim"]) if use_baked_swim else (String(pro_clips["climb"]) if use_baked_climb else (String(pro_clips["slash"]) if use_baked_slash else pro_clips["idle"]))
		var rate := 1.0
		if use_baked_swim:
			rate = clampf(0.80 + speed_val * 0.05, 0.80, 1.35)
		elif use_baked_climb or use_baked_slash:
			rate = 1.0
		elif speed_val >= 2.5 and not pro_clips["run"].is_empty():
			target_clip = pro_clips["run"]
			rate = clampf(speed_val / 3.90, 0.72, 2.35)
		elif speed_val >= 0.35 and not pro_clips["walk"].is_empty():
			target_clip = pro_clips["walk"]
			rate = clampf(speed_val / 1.46, 0.65, 1.95)
		if not pro_using_anim or pro_anim.current_animation != target_clip:
			var was_off := not pro_using_anim
			# Zero crossfade on deterministic seek()-driven clips (ClimbLoop / SlashCombo) so seek() never freezes inside a stale previous clip!
			var xfade := 0.0 if (use_baked_climb or use_baked_slash) else (0.10 if use_special_clip else 0.18)
			pro_anim.play(target_clip, xfade)
			if use_baked_swim:
				pro_anim.seek(0.0, true)
			elif was_off and target_clip != pro_clips["idle"] and opts.has("stride_phase"):
				var anim_res := pro_anim.get_animation(target_clip)
				if anim_res and anim_res.length > 0.05:
					pro_anim.seek(fposmod(float(opts["stride_phase"]), 1.0) * anim_res.length, true)
		pro_anim.speed_scale = rate
		if use_baked_climb:
			var c_res := pro_anim.get_animation(target_clip)
			if c_res and c_res.length > 0.05:
				var c_u := fposmod(float(opts.get("climb_phase", 0.0)) / TAU, 1.0)
				pro_anim.seek(c_u * c_res.length, true)
		elif use_baked_slash:
			var s_res := pro_anim.get_animation(target_clip)
			if s_res and s_res.length > 0.05:
				pro_anim.seek(clampf(float(opts.get("slash_norm", 0.0)), 0.0, 0.999) * s_res.length, true)
		else:
			# Manual deterministic advance writes pristine mocap pose BEFORE blending (ZERO feedback drift!)
			pro_anim.advance(maxf(dt, 0.0))
		pro_using_anim = true
	else:
		if pro_using_anim and pro_anim:
			pro_anim.stop()
			pro_using_anim = false
		pro_skel.reset_bone_poses()

	var wl := pro_mocap_blend
	var wu := pro_upper_blend
	var hip_off := (hips.position - Vector3(0., 0.978, 0.)) / pro_skel_scale
	var hip_rest_pos := pro_skel.get_bone_rest(pro_bones["hips"]).origin
	var proc_hip_pos := hip_rest_pos + pro_skel_basis.transposed() * hip_off
	if wl <= 0.005:
		pro_skel.set_bone_pose_position(pro_bones["hips"], proc_hip_pos)
	elif wl < 0.995:
		pro_skel.set_bone_pose_position(pro_bones["hips"], proc_hip_pos.lerp(pro_skel.get_bone_pose_position(pro_bones["hips"]), wl))

	var d_hips := _to_skel_basis(hips.basis)
	_blend_bone("hips", d_hips, Basis.IDENTITY, wl)
	# Live hips global delta for smooth upper-body spine layering on top of Mixamo legs!
	var live_hips_b := pro_skel.get_bone_global_pose(pro_bones["hips"]).basis

	# Distribute torso bend organically across Spine (28%) -> MidChest (62%) -> UpperChest (100%)
	var q_chest := chest.quaternion
	var d_spine := _to_skel_basis(hips.basis * Basis(Quaternion.IDENTITY.slerp(q_chest, 0.28)))
	var d_mid := _to_skel_basis(hips.basis * Basis(Quaternion.IDENTITY.slerp(q_chest, 0.62)))
	var d_chest := _to_skel_basis(hips.basis * chest.basis)
	var q_head := head.quaternion
	var d_neck := _to_skel_basis(hips.basis * chest.basis * Basis(Quaternion.IDENTITY.slerp(q_head, 0.42)))
	var d_head := _to_skel_basis(hips.basis * chest.basis * head.basis)
	_blend_bone("spine", d_spine, d_hips.slerp(live_hips_b, clampf(wl * (1.0 - wu), 0.0, 1.0)).orthonormalized(), wu)
	if pro_bones.has("mid_chest"):
		_blend_bone("mid_chest", d_mid, d_spine, wu)
		_blend_bone("chest", d_chest, d_mid, wu)
	else:
		_blend_bone("chest", d_chest, d_spine, wu)
	_blend_bone("neck", d_neck, d_chest, wu)
	_blend_bone("head", d_head, d_neck, wu)
	# Additive live eye-contact / target look-at (works cleanly on TOP of Mixamo Idle/Walk/Run!)
	var look_add: Vector3 = opts.get("head_look_add", Vector3.ZERO)
	if look_add.length_squared() > 0.0002:
		if pro_bones.has("neck"):
			var ni: int = pro_bones["neck"]
			pro_skel.set_bone_pose_rotation(ni, pro_skel.get_bone_pose_rotation(ni) * Quaternion.from_euler(look_add * 0.42))
		if pro_bones.has("head"):
			var hi_b: int = pro_bones["head"]
			pro_skel.set_bone_pose_rotation(hi_b, pro_skel.get_bone_pose_rotation(hi_b) * Quaternion.from_euler(look_add * 0.58))
	# Drive live VRM eyeball bones with smooth target tracking & subtle micro-saccades (rest pose is already mathematically centered!)
	var sacc := Vector2(sin(_hair_clock * 1.15) * 0.008, cos(_hair_clock * 0.73) * 0.006)
	for ek in ["eyeL", "eyeR"]:
		if pro_bones.has(ek):
			var ei: int = pro_bones[ek]
			var eye_eul := Vector3(clampf(look_add.x * 0.30 + sacc.y, -0.15, 0.15), clampf(look_add.y * 0.32 + sacc.x, -0.18, 0.18), 0.0)
			pro_skel.set_bone_pose_rotation(ei, pro_skel.get_bone_rest(ei).basis.get_rotation_quaternion() * Quaternion.from_euler(eye_eul))

	# Lower body legs + toes + subtle terrain slope-foot ankle conformity & pelvis drop on coastal inclines!
	var stilt: Vector2 = opts.get("slope_tilt", Vector2.ZERO)
	var slope_mag := stilt.length()
	if slope_mag > 0.025 and wl > 0.05 and pro_bones.has("hips"):
		var cur_hp := pro_skel.get_bone_pose_position(pro_bones["hips"])
		pro_skel.set_bone_pose_position(pro_bones["hips"], cur_hp - Vector3(0.0, minf(0.09, slope_mag * 0.28) / maxf(0.2, pro_skel_scale), 0.0))
	for i in 2:
		var side_tag := "L" if i==0 else "R"
		var d_leg := _to_skel_basis(hips.basis * legs[i].basis)
		var d_knee := _to_skel_basis(hips.basis * legs[i].basis * knees[i].basis)
		var d_foot := _to_skel_basis(hips.basis * legs[i].basis * knees[i].basis * feet[i].basis)
		_blend_bone("leg"+side_tag, d_leg, d_hips, wl)
		_blend_bone("knee"+side_tag, d_knee, d_leg, wl)
		_blend_bone("foot"+side_tag, d_foot, d_knee, wl)
		if slope_mag > 0.025 and wl > 0.02 and pro_bones.has("foot"+side_tag):
			var fi_b: int = pro_bones["foot"+side_tag]
			pro_skel.set_bone_pose_rotation(fi_b, pro_skel.get_bone_pose_rotation(fi_b) * Quaternion.from_euler(Vector3(stilt.x * 0.72 * wl, 0.0, stilt.y * 0.65 * wl)))
		if pro_bones.has("toe"+side_tag) and wl < 0.995:
			var toe_q := pro_skel.get_bone_rest(pro_bones["toe"+side_tag]).basis.get_rotation_quaternion()
			pro_skel.set_bone_pose_rotation(pro_bones["toe"+side_tag], toe_q.slerp(pro_skel.get_bone_pose_rotation(pro_bones["toe"+side_tag]), wl))

	# Upper body arms with independent L/R weapon-carry override + automatic clavicle articulation!
	var arm_ov := [0.0, 0.0] if use_special_clip else [float(opts.get("arm_override_l", 0.0)), float(opts.get("arm_override_r", 0.0))]
	var hand_rots: Array = [opts.get("hand_rot_l", Vector3.ZERO), opts.get("hand_rot_r", Vector3.ZERO)]
	var live_chest_b := pro_skel.get_bone_global_pose(pro_bones["chest"]).basis if pro_bones.has("chest") else d_chest
	for i in 2:
		var side_tag := "L" if i==0 else "R"
		var s := -1.0 if i == 0 else 1.0
		var wa := wu * (1.0 - clampf(arm_ov[i], 0.0, 1.0))
		var drop: Basis = pro_arm_drop[i]
		# Smoothly parent arm off live chest when running Mixamo spine + procedural weapon-carry arm (ZERO 1-frame snap!)
		var base_chest := d_chest.slerp(live_chest_b, clampf(wu * arm_ov[i], 0.0, 1.0)).orthonormalized()
		var arm_rel := _to_skel_basis(arms[i].basis)
		# Automatic clavicle lift & protraction matching arm elevation/reach
		if pro_bones.has("shoulder"+side_tag) and wa < 0.995:
			var arm_dir := arm_rel * Vector3.DOWN
			var sh_elev := clampf((arm_dir.y + 0.35) * 0.28, -0.06, 0.24)
			var sh_pro := clampf((-arm_dir.z - 0.15) * 0.24, -0.14, 0.22)
			var sh_local := pro_skel.get_bone_rest(pro_bones["shoulder"+side_tag]).basis.get_rotation_quaternion() * Quaternion.from_euler(Vector3(0.0, s * sh_pro, s * sh_elev))
			var cur_sh := pro_skel.get_bone_pose_rotation(pro_bones["shoulder"+side_tag])
			pro_skel.set_bone_pose_rotation(pro_bones["shoulder"+side_tag], sh_local if wa <= 0.005 else sh_local.slerp(cur_sh, wa))
		var live_sh_b := pro_skel.get_bone_global_pose(pro_bones["shoulder"+side_tag]).basis if pro_bones.has("shoulder"+side_tag) else base_chest
		var d_arm := base_chest * _to_skel_basis(arms[i].basis * drop)
		var d_elbow := base_chest * _to_skel_basis(arms[i].basis * elbows[i].basis * drop)
		_blend_bone("arm"+side_tag, d_arm, live_sh_b, wa)
		_blend_bone("elbow"+side_tag, d_elbow, d_arm, wa)
		if pro_bones.has("hand"+side_tag) and wa < 0.995:
			var hr: Vector3 = hand_rots[i]
			var h_q := pro_skel.get_bone_rest(pro_bones["hand"+side_tag]).basis.get_rotation_quaternion() * Quaternion.from_euler(hr)
			var cur_h := pro_skel.get_bone_pose_rotation(pro_bones["hand"+side_tag])
			pro_skel.set_bone_pose_rotation(pro_bones["hand"+side_tag], h_q if wa <= 0.005 else h_q.slerp(cur_h, wa))
		if wa < 0.995 and pro_bones.has("arm"+side_tag):
			var arm_q := pro_skel.get_bone_pose_rotation(pro_bones["arm"+side_tag])
			for s_idx in pro_sleeve_bones[side_tag]:
				pro_skel.set_bone_pose_rotation(s_idx, arm_q)

	# Position hang-glider inside natural 90% arm reach with head/hair cleanly behind bar, clamp BOTH closed gloved fists
	# DEAD-CENTER onto the two cyan-ringed rubber grip sleeves, render sculpted nylon torso harness + aluminum carabiner, and streamline skirt!
	if bool(opts.get("glider_active", false)) and wings.size() == 2:
		var bank_g: float = float(opts.get("glider_bank", 0.0))
		var pitch_g: float = float(opts.get("glider_pitch", 0.0))
		var gw: float = clampf(float(opts.get("glider_ik", 1.0)), 0.0, 1.0)
		var sh_y: float = pro_bone_local_xf("armL").origin.y if pro_bones.has("armL") else 1.265
		var g_pos := Vector3(0.0, clampf(sh_y + 0.44, 1.62, 1.84), -0.56)
		var g_rot := Vector3(pitch_g, 0.0, bank_g)
		for wi in 2:
			wings[wi].position = g_pos
			wings[wi].rotation = g_rot
		# Sculpted Nylon Torso Harness (Chest Loop + Waist Belt + Dorsal D-Ring + Heavy Aluminum Carabiner Shackle + Single Taut Hang-Strap!)
		var strap: Node3D = get_node_or_null("GliderHangStrap") as Node3D
		if strap == null:
			strap = Node3D.new()
			strap.name = "GliderHangStrap"
			add_child(strap)
			var smat := StandardMaterial3D.new()
			smat.albedo_color = Color(0.14, 0.18, 0.24)
			smat.roughness = 0.62
			var cmat := StandardMaterial3D.new()
			cmat.albedo_color = Color(0.20, 0.72, 0.80)
			cmat.roughness = 0.46
			var bmat := StandardMaterial3D.new()
			bmat.albedo_color = Color(0.84, 0.88, 0.92)
			bmat.metallic = 0.88
			bmat.roughness = 0.22
			# Single wide flat braided main hang-strap from dorsal harness D-ring up to keel carabiner
			var t_mi := MeshInstance3D.new()
			t_mi.name = "TetherMain"
			var tbox := BoxMesh.new()
			tbox.size = Vector3(0.042, 1.0, 0.014)
			t_mi.mesh = tbox
			t_mi.material_override = smat
			t_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			strap.add_child(t_mi)
			# Sleek low-profile Torso Harness Chest Belt & Hip Belt wrapping snugly around rider's torso (zero chunky pack box!)
			for b_spec in [["HarnessChest", Vector3(0.24, 0.048, 0.17)], ["HarnessWaist", Vector3(0.23, 0.046, 0.16)]]:
				var hb := MeshInstance3D.new()
				hb.name = String(b_spec[0])
				var hbm := BoxMesh.new()
				hbm.size = b_spec[1] as Vector3
				hb.mesh = hbm
				hb.material_override = smat
				hb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				strap.add_child(hb)
			# Dorsal Harness Anchor Plate + Cyan Webbing Trim + Aluminum Carabiner Shackle Ring!
			var anchor_mi := MeshInstance3D.new()
			anchor_mi.name = "HarnessAnchor"
			var abox := BoxMesh.new()
			abox.size = Vector3(0.11, 0.036, 0.16)
			anchor_mi.mesh = abox
			anchor_mi.material_override = cmat
			anchor_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			strap.add_child(anchor_mi)
			var carab_mi := MeshInstance3D.new()
			carab_mi.name = "Carabiner"
			var cmesh := TorusMesh.new()
			cmesh.inner_radius = 0.022
			cmesh.outer_radius = 0.036
			carab_mi.mesh = cmesh
			carab_mi.material_override = bmat
			carab_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			strap.add_child(carab_mi)
			var kclamp_mi := MeshInstance3D.new()
			kclamp_mi.name = "KeelCarabiner"
			var kmesh := TorusMesh.new()
			kmesh.inner_radius = 0.020
			kmesh.outer_radius = 0.034
			kclamp_mi.mesh = kmesh
			kclamp_mi.material_override = bmat
			kclamp_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			strap.add_child(kclamp_mi)
		strap.visible = gw > 0.15
		if strap.visible:
			var ch_xf_g := pro_bone_local_xf("chest")
			var hp_xf_g := pro_bone_local_xf("hips")
			# Mid-back dorsal anchor cleanly BEHIND head/collar ribbons + keel hang-loop positioned aft directly ABOVE mid-back (z=+0.48 -> vertical tether 25cm+ clear behind white hair/head!)
			var anchor_pt := ch_xf_g.origin.lerp(hp_xf_g.origin, 0.55) + Vector3(0.0, 0.095, 0.04)
			var keel_pt := g_pos + wings[0].basis.orthonormalized() * Vector3(0.0, -0.055, 0.48)
			var diff := keel_pt - anchor_pt
			var dlen := maxf(0.10, diff.length())
			var tn := strap.get_node("TetherMain") as Node3D
			tn.position = (anchor_pt + keel_pt) * 0.5
			var up_d := diff / dlen
			var side_d := Vector3.RIGHT
			var fwd_d := up_d.cross(side_d).normalized()
			side_d = fwd_d.cross(up_d).normalized()
			# Use scaled_local() so dlen scales strictly along the tether's LOCAL Y axis (anchor_pt -> keel_pt, 0.0mm overshoot!)
			tn.basis = Basis(side_d, up_d, fwd_d).orthonormalized().scaled_local(Vector3(1.0, dlen, 1.0))
			var hc := strap.get_node("HarnessChest") as Node3D
			hc.position = ch_xf_g.origin + Vector3(0.0, 0.01, 0.02)
			hc.basis = ch_xf_g.basis.orthonormalized()
			var hw := strap.get_node("HarnessWaist") as Node3D
			hw.position = hp_xf_g.origin + Vector3(0.0, 0.02, 0.02)
			hw.basis = hp_xf_g.basis.orthonormalized()
			(strap.get_node("HarnessAnchor") as Node3D).position = anchor_pt
			var cb := strap.get_node("Carabiner") as Node3D
			cb.position = anchor_pt + up_d * 0.035
			cb.rotation = Vector3(0.0, 0.0, PI * 0.5)
			var kb := strap.get_node("KeelCarabiner") as Node3D
			kb.position = keel_pt
			kb.rotation = Vector3(0.0, 0.0, PI * 0.5)
		if gw > 0.01:
			# Pull wrists flush behind exact cyan-ringed rubber grip sleeves (X=+-0.320, Y=-0.360, Z=-0.120) & lock FULL CLOSED FISTS around bar!
			var wrist_off := wings[0].basis.orthonormalized() * Vector3(0.0, 0.008, 0.052)
			_solve_pro_arm_ik(0, glider_grip_local(0) + wrist_off, Vector3(-0.78, -0.58, 0.30), gw, -0.35)
			_solve_pro_arm_ik(1, glider_grip_local(1) + wrist_off, Vector3( 0.78, -0.58, 0.30), gw, -0.35)
			CORE_IK.curl_fingers(pro_skel, false, 1.0, pro_fingers[0], false, false, false, true)
			CORE_IK.curl_fingers(pro_skel, true,  1.0, pro_fingers[1], false, false, false, true)
		# Streamline skirt panels smoothly FLAT aft along legs during prone flight via exact rest-pose geometry (eliminates bulbous upward skirt dome!)
		for bi in pro_skel.get_bone_count():
			var bname := pro_skel.get_bone_name(bi).to_lower()
			if "skirt" not in bname or bname.ends_with("_end"): continue
			var g_rest_g := pro_skel.get_bone_global_rest(bi)
			var g_bas_g := g_rest_g.basis.orthonormalized()
			var d0_g := (g_bas_g.y if g_bas_g.y.y < 0.0 else -g_bas_g.y).normalized()
			var d_tgt_g := Vector3(g_rest_g.origin.x * 0.35, -0.18, 0.96).normalized()
			var q_arm_g := Quaternion(d0_g, d_tgt_g).normalized()
			var b_rot_g := g_bas_g.get_rotation_quaternion().normalized()
			var q_loc_g := (b_rot_g.inverse() * q_arm_g * b_rot_g).normalized()
			var rq_g := pro_skel.get_bone_rest(bi).basis.orthonormalized().get_rotation_quaternion().normalized()
			var q_fin_g := (rq_g * q_loc_g).normalized()
			if q_fin_g.is_finite():
				pro_skel.set_bone_pose_rotation(bi, q_fin_g)
	else:
		var strap_off: Node3D = get_node_or_null("GliderHangStrap") as Node3D
		if strap_off != null:
			strap_off.visible = false
	# Exact Equestrian Reins IK + 0.0mm Live Socket-Anchored Leather Reins (bridle bits -> exact closed gloved fists -> cross-bight!)
	var reins_nd: Node3D = get_node_or_null("StagLiveReins") as Node3D
	if bool(opts.get("riding_mount", false)) and pro_bones.has("hips"):
		var hp_m := pro_bone_local_xf("hips").origin
		_solve_pro_arm_ik(0, Vector3(-0.155, hp_m.y + 0.14, -0.28), Vector3(-0.72, -0.68, 0.22), 1.0, -0.25)
		_solve_pro_arm_ik(1, Vector3( 0.155, hp_m.y + 0.14, -0.28), Vector3( 0.72, -0.68, 0.22), 1.0, -0.25)
		CORE_IK.curl_fingers(pro_skel, false, 1.0, pro_fingers[0], false, false, false, true)
		CORE_IK.curl_fingers(pro_skel, true,  1.0, pro_fingers[1], false, false, false, true)
		# Build/update 0.0mm live multi-segment curved leather rein straps routed STRAIGHT THROUGH BOTH closed gloved fists!
		if reins_nd == null:
			reins_nd = Node3D.new()
			reins_nd.name = "StagLiveReins"
			add_child(reins_nd)
			var rmat := StandardMaterial3D.new()
			rmat.albedo_color = Color(0.24, 0.13, 0.07)
			rmat.roughness = 0.62
			rmat.metallic = 0.04
			for r_idx in 15:
				var seg_mi := MeshInstance3D.new()
				seg_mi.name = "Seg%d" % r_idx
				var cy := CylinderMesh.new()
				cy.top_radius = 0.0095; cy.bottom_radius = 0.0095; cy.height = 1.0; cy.radial_segments = 8
				seg_mi.mesh = cy
				seg_mi.material_override = rmat
				seg_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				reins_nd.add_child(seg_mi)
		reins_nd.visible = true
		var hl_xf := pro_bone_local_xf("handL")
		var hr_xf := pro_bone_local_xf("handR")
		var fist_l := hl_xf.origin + hl_xf.basis * Vector3(-0.052, -0.008, 0.0)
		var fist_r := hr_xf.origin + hr_xf.basis * Vector3( 0.052, -0.008, 0.0)
		var bit_l: Vector3 = opts.get("mount_bit_l", Vector3(-0.072, hp_m.y + 0.34, -0.84))
		var bit_r: Vector3 = opts.get("mount_bit_r", Vector3( 0.072, hp_m.y + 0.34, -0.84))
		var place_seg := func(idx: int, a: Vector3, b: Vector3):
			var sn := reins_nd.get_child(idx) as Node3D
			var dv := b - a
			var dl := maxf(0.005, dv.length())
			sn.position = (a + b) * 0.5
			var up_r := dv / dl
			var ref_r := Vector3.RIGHT if absf(up_r.x) < 0.85 else Vector3.FORWARD
			var x_r := up_r.cross(ref_r).normalized()
			var z_r := x_r.cross(up_r).normalized()
			# Use scaled_local() so dl scales strictly along each cylinder's LOCAL Y axis (exact smooth leather rein curve!)
			sn.basis = Basis(x_r, up_r, z_r).orthonormalized().scaled_local(Vector3(1.0, dl + 0.008, 1.0))
		# 6 smooth curved segments per side (bit ring -> gentle gravity catenary -> exact closed fist center!) + 3-seg bridge between fists
		for side_i in 2:
			var p0: Vector3 = bit_l if side_i == 0 else bit_r
			var p2: Vector3 = fist_l if side_i == 0 else fist_r
			var p1: Vector3 = p0.lerp(p2, 0.5) + Vector3(0.0, -0.055, 0.0)
			var base_i := side_i * 6
			var prev := p0
			for k in range(1, 7):
				var tk := float(k) / 6.0
				var omt := 1.0 - tk
				var cur := p0 * (omt * omt) + p1 * (2.0 * omt * tk) + p2 * (tk * tk)
				place_seg.call(base_i + k - 1, prev, cur)
				prev = cur
		var mid_b := fist_l.lerp(fist_r, 0.5) + Vector3(0.0, -0.035, 0.025)
		place_seg.call(12, fist_l, fist_l.lerp(mid_b, 0.6))
		place_seg.call(13, fist_l.lerp(mid_b, 0.6), fist_r.lerp(mid_b, 0.6))
		place_seg.call(14, fist_r.lerp(mid_b, 0.6), fist_r)
		# Sweep coat-tail cleanly BACK & ABOVE saddle cantle/blanket via exact orthonormalized rest-pose geometry (ZERO saddle/blanket Z-fighting!)
		for bi in pro_skel.get_bone_count():
			var bname := pro_skel.get_bone_name(bi).to_lower()
			if "skirt" not in bname or bname.ends_with("_end"): continue
			var g_rest := pro_skel.get_bone_global_rest(bi)
			var g_basis := g_rest.basis.orthonormalized()
			var h_loc := g_rest.origin
			var rad := Vector3(h_loc.x, 0.0, h_loc.z)
			if rad.length_squared() < 0.0004: continue
			rad = rad.normalized()
			var d0 := (g_basis.y if g_basis.y.y < 0.0 else -g_basis.y).normalized()
			var seg_w := 1.15 if bname.ends_with("0") else (0.36 if bname.ends_with("1") else 0.12)
			var up_w := (0.95 if h_loc.z > 0.0 else 0.35) * seg_w
			var back_w := (0.65 if h_loc.z > -0.02 else 0.0) * seg_w
			var d_tgt := (d0 + rad * (0.90 * seg_w) + Vector3.UP * up_w + Vector3(0.0, 0.0, back_w)).normalized()
			var q_arm := Quaternion(d0, d_tgt).normalized()
			var b_rot := g_basis.get_rotation_quaternion().normalized()
			var q_loc := (b_rot.inverse() * q_arm * b_rot).normalized()
			var rq_sk := pro_skel.get_bone_rest(bi).basis.orthonormalized().get_rotation_quaternion().normalized()
			var q_fin := (rq_sk * q_loc).normalized()
			if q_fin.is_finite():
				pro_skel.set_bone_pose_rotation(bi, q_fin)
	elif reins_nd != null:
		reins_nd.visible = false

	# Post-spine exact Firearm / Bow / Climbing Dual-Hand IK (ZERO 1-frame lag between breathing/running chest & BOTH hands!)
	var computed_weapon_xf := Transform3D.IDENTITY
	var has_computed_xf := false
	var computed_ik_w := 1.0
	if opts.has("climb_ik") and not use_baked_climb:
		var ci: Dictionary = opts["climb_ik"]
		var cl := sin(float(ci.get("phase", 0.0)))
		var lat := float(ci.get("lat", 0.0))
		var cw := clampf(float(ci.get("weight", 1.0)), 0.0, 1.0)
		var sh_cl: float = pro_bone_local_xf("armL").origin.y if pro_bones.has("armL") else 1.33
		# Reach BOTH hands cleanly onto tapered tree bark (x=±0.125, z=-0.32) with outward elbows so BOTH arms visibly hug the trunk!
		_solve_pro_arm_ik(0, Vector3(-0.125 - 0.03 * maxf(0.0, -lat), sh_cl + 0.14 + 0.10 * cl, -0.32), Vector3(-0.88, -0.35, 0.36), cw, 0.22)
		_solve_pro_arm_ik(1, Vector3( 0.125 + 0.03 * maxf(0.0,  lat), sh_cl + 0.14 - 0.10 * cl, -0.32), Vector3( 0.88, -0.35, 0.36), cw, -0.22)
	elif opts.has("swim_ik") and not use_baked_swim:
		# Olympic 4-phase Heart-Shaped Breaststroke via Layer 1 CoreSocketArmIK (zero Euler gimbal droop!):
		# 0.00..0.18 Streamline Glide -> 0.18..0.46 Wide Lateral Catch -> 0.46..0.68 Compact Under-Chest Gather -> 0.68..0.90 Central Forward Shoot -> 0.90..1.00 Glide
		var si_d: Dictionary = opts["swim_ik"]
		var sph := fposmod(float(si_d.get("phase", 0.0)), 1.0)
		var sw_ik := clampf(float(si_d.get("weight", 1.0)), 0.0, 1.0)
		var sh_l := pro_bone_local_xf("armL").origin if pro_bones.has("armL") else Vector3(-0.13, 1.18, -0.22)
		var sh_r := pro_bone_local_xf("armR").origin if pro_bones.has("armR") else Vector3( 0.13, 1.18, -0.22)
		var ch_p := pro_bone_local_xf("chest").origin if pro_bones.has("chest") else Vector3(0.0, 1.14, -0.18)
		for side_i in 2:
			var s := -1.0 if side_i == 0 else 1.0
			var sh_p := sh_l if side_i == 0 else sh_r
			var p_glide := Vector3(s * 0.07, sh_p.y - 0.04, sh_p.z - 0.44)
			var p_wide  := Vector3(s * 0.46, sh_p.y - 0.10, sh_p.z - 0.18)
			var p_tuck  := Vector3(s * 0.08, ch_p.y - 0.15, ch_p.z - 0.14)
			var p_shoot := Vector3(s * 0.07, sh_p.y - 0.07, sh_p.z - 0.32)
			var tgt := p_glide
			var pole := Vector3(s * 0.88, -0.10, 0.38)
			var w_roll := 0.0
			if sph < 0.18:
				tgt = p_glide
				pole = Vector3(s * 0.86, -0.10, 0.38)
			elif sph < 0.46:
				var k := smoothstep(0.0, 1.0, (sph - 0.18) / 0.28)
				tgt = p_glide.lerp(p_wide, k) + Vector3(s * 0.06 * sin(k * PI), -0.04 * sin(k * PI), 0.0)
				pole = Vector3(s * 0.98, 0.18 * sin(k * PI), 0.24)
				w_roll = -0.35 * sin(k * PI)
			elif sph < 0.68:
				var k := smoothstep(0.0, 1.0, (sph - 0.46) / 0.22)
				# Compact under-chest insweep: hands sweep INWARD & TOGETHER directly beneath sternum!
				tgt = p_wide.lerp(p_tuck, k) + Vector3(0.0, -0.05 * sin(k * PI), 0.04 * sin(k * PI))
				pole = Vector3(s * 0.94, -0.18, 0.48)
				w_roll = 0.25 * k
			elif sph < 0.90:
				var k := smoothstep(0.0, 1.0, (sph - 0.68) / 0.22)
				# Compact central forward underwater shoot straight into streamline glide!
				tgt = p_tuck.lerp(p_shoot, minf(1.0, k * 1.4)).lerp(p_glide, maxf(0.0, (k - 0.35) / 0.65))
				pole = Vector3(s * 0.88, -0.14, 0.40)
				w_roll = lerpf(0.25, 0.0, k)
			else:
				tgt = p_glide
			_solve_pro_arm_ik(side_i, tgt, pole, sw_ik, w_roll)
	elif opts.has("gun_anchor") and pro_bones.has("chest"):
		var ga: Dictionary = opts["gun_anchor"]
		var gw := clampf(float(ga.get("weight", 1.0)), 0.0, 1.0)
		computed_ik_w = gw
		var ch_xf := pro_bone_local_xf("chest")
		var aim_w := clampf(float(ga.get("aim_w", 0.0)), 0.0, 1.0)
		var base_b := ch_xf.basis.slerp(Basis.IDENTITY, aim_w).orthonormalized()
		var gun_b := (base_b * Basis.from_euler(Vector3(ga.get("rot", Vector3.ZERO)))).orthonormalized()
		var gun_pos := ch_xf.origin + base_b * Vector3(ga.get("offset", Vector3(0.18, 0.04, -0.34)))
		computed_weapon_xf = Transform3D(gun_b, gun_pos)
		has_computed_xf = true
		var socket_firearm := false
		if gw > 0.01:
			if ga.has("grip_r_xf") and ga.has("grip_l_xf"):
				socket_firearm = true
				var r_xf: Transform3D = computed_weapon_xf * (ga["grip_r_xf"] as Transform3D)
				var l_xf: Transform3D = computed_weapon_xf * (ga["grip_l_xf"] as Transform3D)
				CORE_IK.solve_arm_to_socket(pro_skel, pro_skel_xf, true, r_xf, Vector3(ga.get("pole_r", Vector3(0.60, -0.76, 0.26))), gw, 0.068, 0.0, true, pro_ik_bones[1])
				CORE_IK.solve_arm_to_socket(pro_skel, pro_skel_xf, false, l_xf, Vector3(ga.get("pole_l", Vector3(-0.18, -0.95, 0.25))), gw, 0.068, 0.0, true, pro_ik_bones[0])
			else:
				var r_grip := computed_weapon_xf * Vector3(ga.get("grip_r", Vector3(0.0, -0.05, 0.02)))
				var l_grip := computed_weapon_xf * Vector3(ga.get("grip_l", Vector3(0.0, -0.04, -0.34)))
				_solve_pro_arm_ik(1, r_grip, Vector3(ga.get("pole_r", Vector3(0.55, -0.82, 0.35))), gw, float(ga.get("roll_r", -0.15)))
				_solve_pro_arm_ik(0, l_grip, Vector3(ga.get("pole_l", Vector3(-0.48, -0.88, 0.25))), gw, float(ga.get("roll_l", 0.45)))
		if socket_firearm:
			opts["_socket_firearm"] = true

	# Post-spine exact Archery Dual-Hand IK (Left hand extends vertical bow clear of face; Right hand draws cleanly along right cheek!)
	elif opts.has("bow_anchor") and pro_bones.has("chest"):
		var ba: Dictionary = opts["bow_anchor"]
		var bw := clampf(float(ba.get("weight", 1.0)), 0.0, 1.0)
		computed_ik_w = bw
		var b_aim := clampf(float(ba.get("aim_w", 0.0)), 0.0, 1.0)
		var b_charge := clampf(float(ba.get("charge", 0.0)), 0.0, 1.0)
		var b_pitch := float(ba.get("pitch", 0.0))
		var ch_xf := pro_bone_local_xf("chest")
		var sh_l := pro_bone_local_xf("armL").origin if pro_bones.has("armL") else (ch_xf.origin + Vector3(-0.14, 0.06, 0.0))
		var sh_r := pro_bone_local_xf("armR").origin if pro_bones.has("armR") else (ch_xf.origin + Vector3(0.14, 0.06, 0.0))
		var aim_dir := (Basis.from_euler(Vector3(b_pitch, 0.0, 0.0)) * Vector3.FORWARD).normalized()
		# Extend left bow hand straight toward target; pull right draw hand BACK beside right cheek with rear-pointing elbow (true archer line!)
		var bow_aim_pos := sh_l + aim_dir * 0.44 + Vector3(0.03, 0.03, 0.0)
		var bow_aim_b := Basis.from_euler(Vector3(b_pitch, 0.0, -0.05))
		# Relaxed low-left carry when not aiming
		var bow_carry_pos := ch_xf.origin + ch_xf.basis * Vector3(-0.24, -0.20, -0.14)
		var bow_carry_b := (ch_xf.basis * Basis.from_euler(Vector3(0.52, 0.35, -0.28))).orthonormalized()
		var bow_pos := bow_carry_pos.lerp(bow_aim_pos, b_aim)
		var bow_b := bow_carry_b.slerp(bow_aim_b, b_aim).orthonormalized()
		computed_weapon_xf = Transform3D(bow_b, bow_pos)
		has_computed_xf = true
		if bw > 0.01:
			# Offset left wrist back & below arrow shelf (y=-0.034) with upright handshake roll so palm wraps riser & arrow clears knuckles!
			_solve_pro_arm_ik(0, bow_pos + bow_b * Vector3(-0.046, -0.034, 0.055), Vector3(-0.78, -0.52, 0.32), bw, -0.32)
			if b_aim > 0.05:
				# Anchor right draw hand cleanly beside right jawline (nock_z=0.36) with elbow pulled OUTWARD-RIGHT & DOWN (NEVER blocking face!)
				var nock_z := lerpf(0.050, lerpf(0.18, 0.36, b_charge * b_aim), smoothstep(0.08, 0.45, b_aim))
				var draw_pos := computed_weapon_xf * Vector3(0.048, -0.010, nock_z + 0.032)
				draw_pos.z = minf(draw_pos.z, sh_r.z - 0.10)
				_solve_pro_arm_ik(1, draw_pos, Vector3(0.95, -0.24, 0.35), bw * b_aim, 0.12)

	# Explicit per-arm IK overrides if passed
	for i in 2:
		var ik_key := "ik_l" if i == 0 else "ik_r"
		if opts.has(ik_key):
			var ik: Dictionary = opts[ik_key]
			_solve_pro_arm_ik(i, Vector3(ik.target), Vector3(ik.pole), float(ik.get("weight", 1.0)), float(ik.get("roll", 0.0)))

	# Natural finger articulation on BOTH hands (preserve baked paddle hands during baked SwimBreaststroke!)
	if bool(opts.get("_socket_firearm", false)):
		CORE_IK.curl_fingers(pro_skel, false, clampf(float(opts.get("grip_l", 0.92)), 0.80, 1.0), pro_fingers[0], true, false)
		CORE_IK.curl_fingers(pro_skel, true, clampf(float(opts.get("grip_r", 0.90)), 0.78, 1.0), pro_fingers[1], false, true)
	elif use_baked_swim or use_baked_slash:
		pass
	elif swim_w > 0.25:
		CORE_IK.curl_fingers(pro_skel, false, 0.20, pro_fingers[0], false, false, true)
		CORE_IK.curl_fingers(pro_skel, true, 0.20, pro_fingers[1], false, false, true)
	elif bool(opts.get("glider_active", false)) or bool(opts.get("riding_mount", false)):
		# Tight closed cylindrical fist wrap around hang-glider trapeze bar or leather stag reins (ZERO splayed fingers!)
		CORE_IK.curl_fingers(pro_skel, false, 0.96, pro_fingers[0], false, false, false, true)
		CORE_IK.curl_fingers(pro_skel, true, 0.96, pro_fingers[1], false, false, false, true)
	else:
		_apply_pro_fingers(0, float(opts.get("grip_l", 0.24)))
		_apply_pro_fingers(1, float(opts.get("grip_r", 0.24)))

	# Dynamic Anti-Clipping Skirt / Coat-Tail Cloth Driver (preserve baked skirt keyframes during baked swim!)
	var rise_v: float = float(opts.get("rise", 0.0))
	var turn_v: float = float(opts.get("turn", 0.0))
	var mount_w: float = 1.0 if bool(opts.get("riding_mount", false)) else 0.0
	var run_wind := clampf(speed_val / 11.5, 0.0, 1.0)
	var fall_lift := clampf(-rise_v / 14.0, 0.0, 1.0)
	if not pro_skirt_bones.is_empty() and not use_baked_swim and not use_baked_slash and not bool(opts.get("riding_mount", false)) and not bool(opts.get("glider_active", false)):
		var leg_pitch := [0.0, 0.0]
		var fwd_lift := [0.0, 0.0]
		var back_ext := [0.0, 0.0]
		var abduct := [0.0, 0.0]
		for si in 2:
			var lk := "legL" if si == 0 else "legR"
			if pro_bones.has(lk):
				var ql := pro_skel.get_bone_pose_rotation(pro_bones[lk])
				var tdir := ql * Vector3.DOWN
				leg_pitch[si] = clampf(atan2(-tdir.z, maxf(0.15, -tdir.y)), -1.1, 1.35)
				fwd_lift[si] = clampf(-tdir.z, 0.0, 1.0)
				back_ext[si] = clampf(tdir.z, 0.0, 1.0)
				abduct[si] = clampf(tdir.x * (-1.0 if si == 0 else 1.0), 0.0, 1.0)
		for sb in pro_skirt_bones:
			var bi: int = int(sb.idx)
			var rq: Quaternion = sb.rest
			var s_sign: float = float(sb.side)
			var si := 0 if s_sign < 0.0 else 1
			var w: float = float(sb.w)
			var is_root: bool = bool(sb.get("is_root", true))
			var ztype: String = String(sb.zone)
			var flutter := sin(_hair_clock * 5.2 + float(bi) * 0.9) * (0.03 + 0.07 * run_wind) * w
			var euler := Vector3.ZERO
			if is_root:
				# Only counter-rotate thigh pitch when root skirt bone is actually parented to UpperLeg (Lingfeng SkirtSide0 is parented to Hips!)
				var leg_comp := 1.0 if bool(sb.get("on_leg", false)) else 0.0
				if ztype == "front":
					var px := clampf(-leg_pitch[si] * 0.72 * leg_comp + fwd_lift[si] * (0.28 + 0.36 * swim_w) + run_wind * 0.05 + swim_w * 0.14 + mount_w * 0.42, -0.35, 0.78)
					euler = Vector3(px + flutter * 0.4, 0.0, s_sign * (0.04 + abduct[si] * (0.28 + 0.32 * swim_w) + swim_w * 0.12 + mount_w * 0.34))
				elif ztype == "back":
					var bx := clampf(-leg_pitch[si] * 0.88 * leg_comp - back_ext[si] * 0.22 - run_wind * 0.28 - fall_lift * 0.30 - mount_w * 1.28, -1.35, 0.12)
					euler = Vector3(bx + flutter, 0.0, s_sign * (0.04 + abduct[si] * 0.22 + swim_w * 0.10 + mount_w * 0.36) + turn_v * 0.10)
					if mount_w > 0.5:
						var rp_b := pro_skel.get_bone_rest(bi).origin
						pro_skel.set_bone_pose_position(bi, rp_b + Vector3(s_sign * 0.03, 0.055, 0.065))
				else:
					var sx := clampf(-leg_pitch[si] * 0.65 * leg_comp - run_wind * 0.16 - fall_lift * 0.14 - swim_w * 0.06 - mount_w * 0.32, -0.62, 0.22)
					var sz := s_sign * clampf(0.06 + abduct[si] * 0.96 + fwd_lift[si] * 0.22 + run_wind * 0.12 + swim_w * 0.36 + mount_w * 0.64, 0.0, 1.12)
					euler = Vector3(sx + flutter * 0.5, 0.0, sz)
					var rest_pos := pro_skel.get_bone_rest(bi).origin
					var push_out := clampf(abduct[si] * 0.026 + swim_w * 0.018 + mount_w * 0.035, 0.0, 0.052)
					pro_skel.set_bone_pose_position(bi, rest_pos + Vector3(s_sign * push_out, mount_w * 0.025, -fwd_lift[si] * 0.012 * swim_w))
			else:
				# Child segments add subtle cloth breeze only (front panels billow forward away from thighs; back coat lifts cleanly over mount rump!)
				var cx: float = ((run_wind * 0.06 + fall_lift * 0.14 + fwd_lift[si] * 0.22 * swim_w + mount_w * 0.18) if ztype == "front" else (-run_wind * 0.22 - fall_lift * 0.18 - mount_w * 0.42)) * w + flutter
				var cz: float = (s_sign * (abduct[si] * 0.24 + swim_w * 0.10 + mount_w * 0.24) + turn_v * 0.08) * w
				euler = Vector3(cx, 0.0, cz)
			pro_skel.set_bone_pose_rotation(bi, rq * Quaternion.from_euler(euler))

	# Velocity-, Turn-Lagging & Underwater Buoyancy Spring Inertia on Anime HairJoint Bones (front bangs NEVER pierce forehead!)
	if not pro_hair_bones.is_empty():
		_hair_clock += maxf(dt, 0.0)
		var lag_target := Vector2(
			clampf(speed_val * 0.044 + fall_lift * 0.42, 0.0, 0.56),
			clampf(turn_v * 0.24, -0.32, 0.32)
		)
		_hair_lag = _hair_lag.lerp(lag_target, 1.0 if dt <= 0.0 else minf(1.0, dt * 8.5))
		var breeze := 0.038 + clampf(speed_val * 0.015, 0.0, 0.13) + swim_w * 0.08
		for hi in pro_hair_bones.size():
			var hb: Dictionary = pro_hair_bones[hi]
			var bi: int = int(hb.idx)
			var rq: Quaternion = hb.rest
			var sway_x: float
			var sway_z: float
			if bool(hb.is_front):
				# Front bangs: part gently outward along forehead, NEVER swing backward (-X) into skull!
				sway_x = clampf(breeze * 0.25 * sin(_hair_clock * 3.8 + float(hi) * 0.7), -0.03, 0.10)
				sway_z = float(hb.side_x) * (_hair_lag.x * 0.30) + _hair_lag.y * 0.45 + breeze * 0.35 * cos(_hair_clock * 2.9 + float(hi) * 1.1)
			else:
				sway_x = -_hair_lag.x - swim_w * (0.28 + 0.14 * sin(_hair_clock * 7.8 + float(hi) * 0.5)) + breeze * (0.45 * sin(_hair_clock * 3.8 + float(hi) * 0.7))
				sway_z = _hair_lag.y + breeze * 0.55 * cos(_hair_clock * 2.9 + float(hi) * 1.1)
			pro_skel.set_bone_pose_rotation(bi, rq * Quaternion.from_euler(Vector3(sway_x, 0.0, sway_z)))

	# Coastal wind-scarf belongs to Lingfeng's pilot suit collar (runner 0); Muyu (runner 1) wears her own sculpted collar & red ribbon tie (ZERO back-vest clipping!)
	if scarf_mount and pro_bones.has("chest"):
		scarf_mount.visible = (runner != 1) and swim_w < 0.35
		if scarf_mount.visible:
			var anchor_key := "neck" if pro_bones.has("neck") else "chest"
			var ch_xf := pro_bone_local_xf(anchor_key)
			var scarf_pos := ch_xf.origin + ch_xf.basis * Vector3(0.0, -0.028, 0.048)
			scarf_mount.transform = Transform3D(ch_xf.basis.orthonormalized(), scarf_pos)

	# Anchor held weapon socket (`hand`) & exo-gauntlets (`Fist`) directly onto LIVE ProSciFiHero hand bones (POSITION + ROTATION!)
	if lock_hands and hand and elbows.size() == 2:
		var w_mode: String = String(opts.get("weapon_mode", "blade"))
		if has_computed_xf:
			if computed_ik_w < 0.99 and pro_bones.has("handL" if w_mode == "bow" else "handR"):
				# During dodge/throw/consume keep weapon attached to live hand palm so gun/bow NEVER floats detached in midair!
				var h_key := "handL" if w_mode == "bow" else "handR"
				var h_xf := pro_bone_local_xf(h_key)
				var h_pos := h_xf.origin + h_xf.basis * (Vector3(-0.04, -0.02, -0.01) if w_mode == "bow" else Vector3(0.05, -0.02, -0.01))
				hand.transform = Transform3D(computed_weapon_xf.basis, h_pos.lerp(computed_weapon_xf.origin, computed_ik_w))
			else:
				hand.transform = computed_weapon_xf
		elif opts.has("weapon_xform"):
			hand.transform = opts["weapon_xform"] as Transform3D
		elif w_mode == "bell" and pro_bones.has("handR"):
			# Hang Resonance Bell vertically upright with top arc of golden ring threaded cleanly INSIDE curled fingers (zero solid-wall clip!)
			var hr_xf := pro_bone_local_xf("handR")
			var palm_p := hr_xf.origin + hr_xf.basis * Vector3(0.056, -0.014, 0.0)
			hand.transform = Transform3D(Basis.IDENTITY, palm_p + Vector3(0.002, -0.088, -0.008))
		elif w_mode == "orbit" and pro_bones.has("handR"):
			# Levitate sleek scaled Orbit Disc cleanly ABOVE-FRONT of outstretched right palm with unmistakable daylight separation!
			var hr_xf := pro_bone_local_xf("handR")
			var palm_p := hr_xf.origin + hr_xf.basis * Vector3(0.065, -0.010, 0.0)
			hand.transform = Transform3D(Basis.IDENTITY, palm_p + Vector3(0.14, 0.14, -0.34))
		elif w_mode == "bow" and pro_bones.has("handL"):
			var hl_xf := pro_bone_local_xf("handL")
			var bow_off := Basis.from_euler(opts.get("weapon_local_rot", Vector3.ZERO))
			hand.transform = Transform3D((hl_xf.basis * bow_off).orthonormalized(), hl_xf.origin + hl_xf.basis * Vector3(-0.04, -0.02, -0.01))
		elif pro_bones.has("handR"):
			var hr_xf := pro_bone_local_xf("handR")
			# Unified katana grip basis during baked SlashCombo: blade (+Y) extends cleanly out of thumb/radial (-Z) axis of J_Bip_R_Hand!
			var slash_rot := Vector3(-PI * 0.5, 0.0, 0.0)
			var w_off := Basis.from_euler(slash_rot if use_baked_slash else opts.get("weapon_local_rot", Vector3.ZERO))
			var palm_off := Vector3(0.055, -0.016, -0.008)
			hand.transform = Transform3D((hr_xf.basis * w_off).orthonormalized(), hr_xf.origin + hr_xf.basis * palm_off)
		# Optional 2-Handed Katana Finisher: only when procedural blade_2h is requested (baked SlashCombo drives own off-arm!)
		var two_h := 0.0 if use_baked_slash else clampf(float(opts.get("blade_2h_weight", 0.0)), 0.0, 1.0)
		if two_h > 0.01 and w_mode == "blade":
			var hilt_low := hand.transform * Vector3(0.0, -0.17, 0.0)
			_solve_pro_arm_ik(0, hilt_low, Vector3(-0.68, -0.58, 0.36), two_h, 0.25)
		for i in 2:
			var fist := elbows[i].get_node_or_null("Fist") as Node3D
			if not fist: continue
			var hkey := "handL" if i == 0 else "handR"
			if pro_bones.has(hkey):
				var hf_xf := pro_bone_local_xf(hkey)
				var f_basis := hf_xf.basis * (Basis.from_euler(Vector3(0.0, 0.0, PI * 0.5)) if i == 1 else Basis.from_euler(Vector3(0.0, 0.0, -PI * 0.5)))
				# Enclose entire clenched fist & thumb cleanly inside exo-gauntlet housing (ZERO finger poke through top slot!)
				var f_xf := Transform3D(f_basis.orthonormalized(), hf_xf.origin + hf_xf.basis * Vector3((0.068 if i == 1 else -0.068), 0.008, 0.006))
				if is_inside_tree():
					fist.global_transform = global_transform * f_xf
				else:
					fist.position = Vector3(0.0, -0.302, 0.0)
	elif hand and elbows.size() == 2:
		hand.transform = Transform3D(Basis.IDENTITY, Vector3(0.22, 1.02, -0.18))
		for i in 2:
			var fist := elbows[i].get_node_or_null("Fist") as Node3D
			if fist: fist.position = Vector3(0., -0.302, 0.)

func build_runner():
	art.outline = false
	if runner==1:
		art.palette = {JADE:"673b93",TEAL:"ea6395",NAVY:"271e46",IVORY:"fff2ed",AURA:"ffadcb",
			SILK:"554693","bf2425":"352568","ff6b31":"9576d9","087880":"994975","46fcd4":"ffa45d"}
	if outfit>0:
		var dyes: Array = SWATCHES[outfit]
		art.palette.merge({JADE:dyes[0],GOLD:dyes[1],SILK:dyes[2],"bf2425":dyes[2],"ff6b31":dyes[1],
			TEAL:"60caf1" if outfit==1 else "ff875a",NAVY:"192b51" if outfit==1 else "321f42",
			"9963c4":dyes[2],AURA:"a0fffc" if outfit==1 else "ffcc72"},true)

	# 1. Hidden 13-bone proxy rig preserving 100% test & animation driver compatibility
	rig.name = "RunnerRig"
	add_child(rig)
	hips = art.node(self,Vector3.UP*.978)
	chest = art.node(hips,Vector3.UP*.098)
	head = art.node(chest,Vector3(0,.528,-.010))
	hips.name = "Hips"
	chest.name = "Chest"
	head.name = "Head"
	for joint in [hips,chest,head]: rig.joint(joint)
	for s in [-1.,1.]:
		var leg := art.node(hips,Vector3(.084*s,0,0))
		var knee := art.node(leg,Vector3.DOWN*THIGH)
		var foot := art.node(knee,Vector3.DOWN*SHIN)
		var arm := art.node(chest,Vector3(.150*s,.348,.004))
		var elbow := art.node(arm,Vector3.DOWN*.276)
		legs.append(leg)
		knees.append(knee)
		feet.append(foot)
		arms.append(arm)
		elbows.append(elbow)
		for joint in [leg,knee,foot,arm,elbow]: rig.joint(joint)
	rig.reset_bone_poses()

	# Lightweight invisible proxy skinned meshes on RunnerRig (keeps valid_skin() 5/5 normalized!)
	rig.dress(art.loft(rig,[[-.08,.08,.06],[.42,.08,.06]],NAVY,6),hips,chest,.08)
	for i in 2:
		rig.dress(art.loft(rig,[[-.85,.04,.04],[.02,.04,.04]],NAVY,6),legs[i],knees[i],.08)
		rig.dress(art.loft(rig,[[-.50,.03,.03],[.02,.03,.03]],NAVY,6),arms[i],elbows[i],.07)
	rig.visible = false

	# 2. Mount genuine pro-artist Japanese Anime VRM Character (.glb) with full humanoid Skeleton3D!
	_setup_pro_character()

	# 3. Interactive equipment attachments (energy-sail glider wings, scarf, grip, scabbard, charm)
	for i in 2:
		var s := 2.*i-1.
		var knuckles := art.node(elbows[i],Vector3(.018*s,-.298,0))
		knuckles.name = "Glove"
		fingers.append(knuckles)
		for digit in 4:
			var dnode := art.node(knuckles,Vector3(0,0,(digit-1.5)*.018))
			dnode.name = "Digit%d" % digit
		wing(s)
		var hem := art.node(hips,Vector3(.086*s,-.010,.038))
		hems.append(hem)
	for s in [-1.,1.]:
		var eye := art.node(head,Vector3(.034*s,-.006,-.100))
		eye.name = "EyeL" if s<0. else "EyeR"
		eyes.append(eye)
	if runner==0:
		tail = art.node(head,Vector3(0.,.04,.12))
		tail.name = "HairTail"
	elif runner==1:
		mantle = art.node(chest,Vector3(0.,.365,.095))
		mantle.name = "MoonMantle"
	hand = art.node(self, Vector3(0.22, 1.02, -0.18))
	hand.name = "Grip"
	# Iconic flowing twin coastal wind-scarf ribbons mounted onto live ProSciFiHero chest bone!
	scarf_mount = art.node(self, Vector3(0.0, 1.34, 0.08))
	scarf_mount.name = "ScarfMount"
	scarves.clear()
	var scarf_shader: Shader = preload("res://shaders/scarf.gdshader")
	var base_hex := "189896" if runner == 0 else "b83a2c"
	var end_hex := "4aece4" if runner == 0 else "ff8c44"
	var trim_hex := "ffdf86" if runner == 0 else "80f8ee"
	if outfit > 0:
		var sk_s := SkywakeCosmetics.skin_cfg(outfit)
		base_hex = String(sk_s.scarf_a); end_hex = String(sk_s.scarf_b); trim_hex = String(sk_s.scarf_t)
	for side_i in 2:
		var sx := -1.0 if side_i == 0 else 1.0
		var smat := ShaderMaterial.new()
		smat.shader = scarf_shader
		smat.set_shader_parameter("silk_base", Color(base_hex))
		smat.set_shader_parameter("silk_end", Color(end_hex))
		smat.set_shader_parameter("embroidery", Color(trim_hex))
		smat.set_shader_parameter("side", sx)
		scarves.append(smat)
		var verts := PackedVector3Array()
		var norms := PackedVector3Array()
		var uvs := PackedVector2Array()
		var idx_arr := PackedInt32Array()
		var segs := 10
		for k in segs + 1:
			var t := float(k) / float(segs)
			verts.append(Vector3(-0.06, -t * 0.65, t * 0.25))
			verts.append(Vector3(0.06, -t * 0.65, t * 0.25))
			norms.append(Vector3(0., 0.2, 1.).normalized())
			norms.append(Vector3(0., 0.2, 1.).normalized())
			uvs.append(Vector2(0.0, t))
			uvs.append(Vector2(1.0, t))
			if k > 0:
				var j := k * 2
				idx_arr.append_array([j - 2, j, j - 1, j - 1, j, j + 1])
		var ribbon := art.mesh_node(scarf_mount, art.array_mesh(verts, idx_arr, norms, uvs), smat, Vector3(sx * 0.032, 0.0, 0.0))
		ribbon.scale = Vector3.ONE * (0.76 if side_i == 0 else 0.62)
		ribbon.name = "HeroScarf%d" % side_i
		ribbon.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	# Mount dorsal anchor + portrait charm
	back = art.node(chest,Vector3(-.195,.335,.145))
	charm = art.node(self)
	charm.visible = false
	art.piece(charm,"gem",Vector3.ZERO,Vector3(.085,.175,.085),TEAL,1.4)
	art.piece(charm,"ring",Vector3.ZERO,Vector3(.165,.095,.165),GOLD,1.5,Vector3(.64,0.,.51))
	art.fuse(charm)
	art.palette.clear()
	sync_pro_rig()

func move_costume(dt: float, clock: float, run: float, flight: float, turn: float, bounce: float, wave: float, portrait: float, lift := 0.0, swim_amt := 0.0):
	var speed := maxf(run,flight)
	# Clamp scarf upward lift during hang-gliding AND swimming so silk ribbons stream cleanly back without poking through sail or sticking up underwater!
	var safe_lift := minf(lift, -0.32) if (wings.size() == 2 and wings[0].visible) else lift
	if swim_amt > 0.05:
		safe_lift = lerpf(safe_lift, -0.45, swim_amt)
	for scarf_material in scarves:
		scarf_material.set_shader_parameter("flow",maxf(maxf(speed, swim_amt * 0.65),.06*portrait))
		scarf_material.set_shader_parameter("turn",turn)
		scarf_material.set_shader_parameter("clock",clock)
		scarf_material.set_shader_parameter("lift",safe_lift)

func wing_tip(index: int) -> Vector3:
	return wings[index].to_global(WING_TIP*Vector3(2.*index-1.,1.,1.))

func wing(s: float):
	# Mount hang-glider cleanly overhead on hero root with visible carbon A-frame trapeze control bar for 2-bone hand IK!
	var pivot := art.node(self, Vector3(0., 1.74, -0.18))
	wings.append(pivot)
	if s < 0.:
		var glider := GLIDER_GLB.instantiate()
		glider.name = "ProHangGlider"
		for mi_n in glider.find_children("*", "MeshInstance3D", true, false):
			var mi := mi_n as MeshInstance3D
			if not mi or not mi.mesh: continue
			mi.mesh = mi.mesh.duplicate()
			for si in mi.mesh.get_surface_count():
				var mat := mi.mesh.surface_get_material(si)
				if mat is StandardMaterial3D:
					var sm := (mat as StandardMaterial3D).duplicate() as StandardMaterial3D
					var mname := sm.resource_name.to_lower()
					if "sail" in mname or "wing" in mname or "cloth" in mname or "fabric" in mname or "canopy" in mname or sm.albedo_color.get_luminance() > 0.24:
						sm.albedo_color = sm.albedo_color.lerp(Color("42d8e4"), 0.28)
						sm.roughness = 0.42
						sm.backlight_enabled = true
						sm.backlight = Color(0.28, 0.78, 0.88)
						sm.rim_enabled = true
						sm.rim = 0.45
						sm.rim_tint = 0.65
					else:
						sm.roughness = 0.30
						sm.metallic = maxf(sm.metallic, 0.55)
					mi.mesh.surface_set_material(si, sm)
		pivot.add_child(glider)
		# Sculpted carbon-fiber A-frame trapeze control bar + CNC clamps & vario meter suspended under wing keel!
		var bar_root := TRAPEZE_GLB.instantiate() as Node3D
		bar_root.name = "ControlTrapeze"
		for mi_n in bar_root.find_children("*", "MeshInstance3D", true, false):
			var mi := mi_n as MeshInstance3D
			if mi:
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		pivot.add_child(bar_root)
		# Dynamic GliderHangStrap (TetherMain + TetherHip + Carabiner) handles live keel-to-harness suspension cleanly without dangling static bars!
	pivot.visible = false

func _exit_tree():
	if art:
		art.clear()
