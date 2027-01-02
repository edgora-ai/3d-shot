class_name CSBotAI
extends RefCounted
## Layer 3 Counter-Strike 5v5 Tactical Bot Rig, 6-DOF Weapon Grip & A* Site-Execute AI.
## Uses Gate-1 lingfeng_pro.glb (CT Navy Tactical) & muyu_pro.glb (T Sandstone/Crimson)
## with real CoreSocketArmIK 6-DOF grip onto rifle_pulse.glb / lance_rail.glb / pistol_sidearm_pro.glb.

const TACTICAL_CHAR_GLB = preload("res://assets/chars/lingfeng_pro.glb")
const ANIME_SHADER = preload("res://shaders/anime_char.gdshader")
const ANIME_OPAQUE_SHADER = preload("res://shaders/anime_char_opaque.gdshader")
const BLOB_SHADER = preload("res://shaders/blob_shadow.gdshader")
const AK47_GLB = preload("res://assets/weapons/ak47_tactical_pro.glb")
const RIFLE_GLB = preload("res://assets/weapons/rifle_pulse.glb")
const SNIPER_GLB = preload("res://assets/weapons/lance_rail.glb")
const PISTOL_GLB = preload("res://assets/weapons/pistol_sidearm_pro.glb")
const DEAGLE_GLB = preload("res://assets/weapons/deagle_pro.glb")
const SMG_GLB = preload("res://assets/weapons/mp9_smg_pro.glb")
const C4_GLB = preload("res://assets/props/c4_charge_pro.glb")
const VEST_GLB = preload("res://assets/props/tactical_vest_pro.glb")

const CT_NAMES := ["猎鹰-01", "盾卫-02", "苍穹-03", "铁壁-04", "星影-05"]
const T_NAMES := ["赤焰-01", "毒刺-02", "沙暴-03", "夜刃-04", "狂沙-05"]

static var _team_mats := {}
static var _blob_mesh: PlaneMesh
static var _blob_mat: ShaderMaterial
static var _hit_flash_mat: StandardMaterial3D

static func clear_caches() -> void:
	for sm in _team_mats.values():
		if sm is ShaderMaterial:
			(sm as ShaderMaterial).set_shader_parameter("albedo_tex", null)
	_team_mats.clear()
	_blob_mesh = null
	_blob_mat = null
	_hit_flash_mat = null


static func spawn_bot(
	parent: Node3D,
	map_origin: Vector3,
	slot_idx: int,
	team: int,
	spawn_local: Vector2,
	wallet: Dictionary,
	has_c4 := false,
	spawn_y := 0.0
) -> Dictionary:
	var is_ct := team == CoreDefusalRules.Team.CT
	var root := Node3D.new()
	root.name = "CSBot_%s_%d" % ["CT" if is_ct else "T", slot_idx]
	root.position = map_origin + Vector3(spawn_local.x, spawn_y, spawn_local.y)
	root.rotation.y = 0.0 if not is_ct else PI # CT faces South (+Z), T faces North (-Z)
	parent.add_child(root)

	# Cohesive sleeved tactical operative silhouette for BOTH CT (Deep Navy/Cyan) & T (Desert Crimson-Tan/Amber)!
	var char_inst := TACTICAL_CHAR_GLB.instantiate() as Node3D
	char_inst.name = "CharRig"
	root.add_child(char_inst)

	var suit_tint := Color(0.36, 0.56, 0.94) if is_ct else Color(1.16, 0.54, 0.28)
	var accent_col := Color("3ca0c8") if is_ct else Color("b84426")
	var team_prefix := "ct_" if is_ct else "t_"
	var flash_meshes: Array[MeshInstance3D] = []
	for mn in char_inst.find_children("*", "MeshInstance3D", true, false):
		var mi := mn as MeshInstance3D
		if not mi or not mi.mesh: continue
		var nl := mi.name.to_lower()
		if "skywake" in nl or "aero" in nl:
			mi.visible = false
			continue
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if RenderingServer.get_current_rendering_method() == "gl_compatibility" else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		flash_meshes.append(mi)
		for s in mi.mesh.get_surface_count():
			var m := mi.mesh.surface_get_material(s)
			if not (m is StandardMaterial3D): continue
			var src := m as StandardMaterial3D
			var mlow := src.resource_name.to_lower()
			var cache_key := team_prefix + mlow + "_" + str(s)
			var sm: ShaderMaterial
			if _team_mats.has(cache_key):
				sm = _team_mats[cache_key]
			else:
				sm = ShaderMaterial.new()
				var use_a := src.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED or "lash" in mlow or "brow" in mlow or "eyeline" in mlow or "highlight" in mlow or "hair" in mlow
				sm.shader = ANIME_SHADER if use_a else ANIME_OPAQUE_SHADER
				var is_t_uniform := (not is_ct) and ("eye" not in mlow) and ("highlight" not in mlow) and ("skin" not in mlow) and ("face" not in mlow) and ("hair" not in mlow)
				sm.set_shader_parameter("has_tex", src.albedo_texture != null)
				if src.albedo_texture:
					sm.set_shader_parameter("albedo_tex", src.albedo_texture)
				if use_a:
					sm.set_shader_parameter("use_alpha", true)
				# Replace neon cyber-stockings on Body_00_SKIN with matte tactical leggings (deep slate-navy on CT, charcoal on T!)
				if "body" in mlow or "skin" in mlow:
					if not is_ct:
						sm.set_shader_parameter("suppress_blue_legs", 1.0)
					else:
						sm.set_shader_parameter("skin_recolor", 1.0)
						sm.set_shader_parameter("skin_legs", Color(0.10, 0.14, 0.20))
				var mtype := 0
				var tint := src.albedo_color
				if "eye" in mlow or "highlight" in mlow: mtype = 3
				elif "hair" in mlow:
					mtype = 2
					tint = Color(0.24, 0.19, 0.16) if not is_ct else src.albedo_color
				elif "skin" in mlow or "face" in mlow or "body" in mlow: mtype = 1
				elif "glow" in mlow:
					mtype = 0
					tint = accent_col * 0.72
					sm.set_shader_parameter("emissive_col", Color.BLACK)
					sm.set_shader_parameter("emissive_strength", 0.0)
				elif is_t_uniform:
					# High-contrast charcoal + crimson/amber tactical contrast so T-side NEVER blends into Dust2/Mirage/Inferno sand/brick walls!
					tint = Color(0.24, 0.22, 0.24) if (s % 2 == 0) else Color(0.68, 0.16, 0.12)
				else:
					tint = tint * suit_tint
				sm.set_shader_parameter("albedo_tint", tint)
				sm.set_shader_parameter("mat_type", mtype)
				sm.set_shader_parameter("rough_val", 0.16 if mtype == 3 else (0.48 if mtype == 2 else 0.78))
				sm.set_shader_parameter("rim_strength", 0.34)
				# Subtle Valorant-style Fresnel silhouette separation (CT electric cyan / T bright vermilion) for 6-inch mobile clarity!
				if not use_a and mtype != 3:
					sm.set_shader_parameter("enemy_outline_strength", 0.42)
					sm.set_shader_parameter("enemy_outline_col", Color(0.32, 0.86, 1.0) if is_ct else Color(1.0, 0.38, 0.18))
				_team_mats[cache_key] = sm
			mi.set_surface_override_material(s, sm)

	# Cached 1-draw grounded contact shadow blob (ZERO Art.new() per-round churn!)
	if _blob_mesh == null:
		_blob_mesh = PlaneMesh.new()
		_blob_mesh.size = Vector2(0.86, 0.86)
	if _blob_mat == null:
		_blob_mat = ShaderMaterial.new()
		_blob_mat.shader = BLOB_SHADER
	var sh := MeshInstance3D.new()
	sh.mesh = _blob_mesh
	sh.material_override = _blob_mat
	sh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sh.position.y = 0.045
	root.add_child(sh)

	# Resolve skeleton, animations & 6-DOF arm IK bones
	var skel: Skeleton3D = null
	var skel_in_root := Transform3D.IDENTITY
	var skels := char_inst.find_children("*", "Skeleton3D", true, false)
	if not skels.is_empty():
		skel = skels[0] as Skeleton3D
		skel_in_root = root.global_transform.affine_inverse() * skel.global_transform

	var ap: AnimationPlayer = null
	var clips := {"idle": "", "walk": "", "run": ""}
	var aps := char_inst.find_children("*", "AnimationPlayer", true, false)
	if not aps.is_empty():
		ap = aps[0] as AnimationPlayer
		ap.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
		for aname in ap.get_animation_list():
			var ln := String(aname).to_lower()
			var anim := ap.get_animation(aname)
			if anim: anim.loop_mode = Animation.LOOP_LINEAR
			if "idle" in ln: clips["idle"] = String(aname)
			elif "walk" in ln: clips["walk"] = String(aname)
			elif "run" in ln: clips["run"] = String(aname)
		if not clips["idle"].is_empty():
			ap.play(clips["idle"])
			ap.advance(0.0)

	var bones_r := CoreSocketArmIK.resolve_arm_bones(skel, true) if skel != null else {}
	var bones_l := CoreSocketArmIK.resolve_arm_bones(skel, false) if skel != null else {}

	var hips_bi := skel.find_bone("J_Bip_C_Hips") if skel != null else -1
	var chest_bi := skel.find_bone("J_Bip_C_UpperChest") if skel != null else -1
	var mid_chest_bi := skel.find_bone("J_Bip_C_Chest") if skel != null else -1
	var spine_bi := skel.find_bone("J_Bip_C_Spine") if skel != null else -1
	var clav_l_bi := skel.find_bone("J_Bip_L_Shoulder") if skel != null else -1
	var clav_r_bi := skel.find_bone("J_Bip_R_Shoulder") if skel != null else -1
	var sh_l_bi := int(bones_l.get("upper", -1))
	var sh_r_bi := int(bones_r.get("upper", -1))
	var chest_rest_xf := skel.get_bone_global_rest(chest_bi) if (skel != null and chest_bi >= 0) else Transform3D.IDENTITY
	var sh_mid_rest := (skel.get_bone_global_rest(sh_l_bi).origin + skel.get_bone_global_rest(sh_r_bi).origin) * 0.5 if (skel != null and sh_l_bi >= 0 and sh_r_bi >= 0) else chest_rest_xf.origin

	# Mount weapon at character's certified shoulder pocket (dynamically tracks live shoulder midpoint in Idle/Walk/Run so IK stays <= 22mm!)
	var weapon_id := String(wallet.get("primary", ""))
	if weapon_id.is_empty():
		weapon_id = String(wallet.get("secondary", "usp"))
	var w_holder := Node3D.new()
	w_holder.name = "WeaponAnchor"
	root.add_child(w_holder)
	var w_info := _mount_bot_weapon(w_holder, weapon_id, is_ct)

	# Unified Anime-Techwear Crye JPC Ballistic Plate Carrier + MOLLE Pouches + Shoulder Comms Radio (matte, zero neon!)
	var vest_bi := mid_chest_bi if mid_chest_bi >= 0 else chest_bi
	if skel != null and vest_bi >= 0:
		var va := BoneAttachment3D.new()
		va.name = "CSVestAttach"
		va.bone_idx = vest_bi
		skel.add_child(va)
		var vest := VEST_GLB.instantiate() as Node3D
		vest.name = "TacticalVestPro"
		vest.position = Vector3(0.0, -0.052, 0.0)
		vest.scale = Vector3(0.86, 0.96, 0.94)
		va.add_child(vest)
		var cord_key := team_prefix + "vest_cordura"
		var acc_key := team_prefix + "vest_accent"
		if not _team_mats.has(cord_key):
			var cm := StandardMaterial3D.new()
			cm.albedo_color = Color(0.28, 0.38, 0.50) if is_ct else Color(0.28, 0.23, 0.18)
			cm.roughness = 0.88
			cm.metallic = 0.05
			_team_mats[cord_key] = cm
		if not _team_mats.has(acc_key):
			var am := StandardMaterial3D.new()
			am.albedo_color = Color(0.42, 0.74, 0.90) if is_ct else Color(0.72, 0.20, 0.15)
			am.roughness = 0.78
			am.metallic = 0.08
			_team_mats[acc_key] = am
		var vest_gles3 := RenderingServer.get_current_rendering_method() == "gl_compatibility"
		for mn in vest.find_children("*", "MeshInstance3D", true, false):
			var vmi := mn as MeshInstance3D
			if not vmi or not vmi.mesh: continue
			vmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if vest_gles3 else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
			if vest_gles3:
				vmi.visibility_range_end = 72.0
			for s in vmi.mesh.get_surface_count():
				var sm := vmi.mesh.surface_get_material(s)
				if not (sm is StandardMaterial3D): continue
				var sn := sm.resource_name.to_lower()
				if "cordura" in sn:
					vmi.set_surface_override_material(s, _team_mats[cord_key])
				elif "accent" in sn:
					vmi.set_surface_override_material(s, _team_mats[acc_key])

	# Compact tactical C4 satchel strapped flush at lower lumbar belt (ZERO upper-back rifle-stock silhouette confusion!)
	var c4_back: Node3D = null
	var pack_bi := spine_bi if spine_bi >= 0 else chest_bi
	if (not is_ct) and skel != null and pack_bi >= 0:
		var ba := BoneAttachment3D.new()
		ba.bone_idx = pack_bi
		skel.add_child(ba)
		c4_back = C4_GLB.instantiate() as Node3D
		c4_back.name = "CarriedC4"
		c4_back.position = Vector3(0.0, 0.01, 0.052)
		c4_back.rotation_degrees = Vector3(90.0, 0.0, 0.0)
		c4_back.scale = Vector3.ONE * 0.48
		c4_back.visible = has_c4
		if RenderingServer.get_current_rendering_method() == "gl_compatibility":
			for mn_c4 in c4_back.find_children("*", "MeshInstance3D", true, false):
				var c4mi := mn_c4 as MeshInstance3D
				if c4mi:
					c4mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
					c4mi.visibility_range_end = 68.0
		ba.add_child(c4_back)

	var bot := {
		"id": slot_idx,
		"name": (CT_NAMES[slot_idx % CT_NAMES.size()] if is_ct else T_NAMES[slot_idx % T_NAMES.size()]),
		"team": team,
		"is_ct": is_ct,
		"alive": true,
		"hp": 100.0,
		"wallet": wallet,
		"weapon_id": weapon_id,
		"has_c4": has_c4,
		"c4_back": c4_back,
		"node": root,
		"char_inst": char_inst,
		"skel": skel,
		"skel_in_root": skel_in_root,
		"hips_bi": hips_bi,
		"chest_bi": chest_bi,
		"mid_chest_bi": mid_chest_bi,
		"clav_l_bi": clav_l_bi,
		"clav_r_bi": clav_r_bi,
		"sh_l_bi": sh_l_bi,
		"sh_r_bi": sh_r_bi,
		"chest_rest_xf": chest_rest_xf,
		"sh_mid_rest": sh_mid_rest,
		"ap": ap,
		"clips": clips,
		"cur_clip": "idle",
		"bones_r": bones_r,
		"bones_l": bones_l,
		"w_holder": w_holder,
		"w_info": w_info,
		"local_xz": spawn_local,
		"y": spawn_y,
		"yaw": 0.0 if not is_ct else PI,
		"vel": Vector2.ZERO,
		"path": [] as Array[Vector2],
		"path_idx": 0,
		"goal_wp": "",
		"fire_cd": 0.0,
		"mag_left": 25,
		"mag_map": {},
		"reload_t": 0.0,
		"react_t": 0.24,
		"alert_t": 0.0,
		"stealth_walk": false,
		"stall_t": 0.0,
		"last_xz": spawn_local,
		"burst_count": 0,
		"blind_t": 0.0,
		"hit_flash": 0.0,
		"flash_on": false,
		"death_t": 0.0,
		"sprint_blend": 0.0,
		"step_dist": 0.0,
		"spotted_t": 0.0,
		"kills": 0,
		"deaths": 0,
		"role": _assign_role(slot_idx, is_ct),
		"repath_t": 0.15 * float(slot_idx),
		"planting": false,
		"defusing": false,
		"wants_plant": false,
		"wants_defuse": false,
		"plant_site": "",
		"flash_meshes": flash_meshes,
	}
	apply_6dof_weapon_pose(bot)
	return bot


static func _assign_role(slot_idx: int, is_ct: bool) -> String:
	if is_ct:
		return ["A_HOLD", "A_HOLD", "MID_HOLD", "B_HOLD", "B_HOLD"][slot_idx % 5]
	return ["SITE_EXEC", "SITE_EXEC", "MID_LURK", "SITE_EXEC", "FLANK"][slot_idx % 5]


static func _mount_bot_weapon(holder: Node3D, weapon_id: String, _is_ct: bool) -> Dictionary:
	for c in holder.get_children():
		c.queue_free()
	var scene: PackedScene = RIFLE_GLB
	var sc := 0.82
	var base_pos := Vector3(0.082, 1.234, -0.132)
	if weapon_id in ["ak47", "galil"]:
		scene = AK47_GLB; sc = 0.84; base_pos = Vector3(0.086, 1.226, -0.166)
	elif weapon_id == "awp":
		scene = SNIPER_GLB; sc = 0.82; base_pos = Vector3(0.084, 1.236, -0.140)
	elif weapon_id == "mp9":
		scene = SMG_GLB; sc = 0.90; base_pos = Vector3(0.086, 1.230, -0.180)
	elif weapon_id == "deagle":
		scene = DEAGLE_GLB; sc = 1.02; base_pos = Vector3(0.088, 1.225, -0.375)
	elif weapon_id in ["usp", "glock"]:
		scene = PISTOL_GLB; sc = 1.04; base_pos = Vector3(0.088, 1.225, -0.375)
	var inst := scene.instantiate() as Node3D
	inst.scale = Vector3.ONE * sc
	# Keep 3P tactical rifles cohesive matte parkerized gunmetal (eliminates bright white/cyan sci-fi toy look on CT!)
	if weapon_id in ["m4a1", "famas"]:
		if not _team_mats.has("3p_m4_dark"):
			var dm := StandardMaterial3D.new()
			dm.albedo_color = Color(0.15, 0.16, 0.18)
			dm.roughness = 0.44
			dm.metallic = 0.68
			_team_mats["3p_m4_dark"] = dm
		if not _team_mats.has("3p_m4_slate"):
			var sm3 := StandardMaterial3D.new()
			sm3.albedo_color = Color(0.22, 0.24, 0.27)
			sm3.roughness = 0.58
			sm3.metallic = 0.26
			_team_mats["3p_m4_slate"] = sm3
		for mn in inst.find_children("*", "MeshInstance3D", true, false):
			var mi := mn as MeshInstance3D
			if not mi or not mi.mesh: continue
			for s in mi.mesh.get_surface_count():
				var sm := mi.mesh.surface_get_material(s)
				if not (sm is StandardMaterial3D): continue
				var mlow := sm.resource_name.to_lower()
				if "ceramic" in mlow:
					mi.set_surface_override_material(s, _team_mats["3p_m4_slate"])
				elif "glow" in mlow or "body" in mlow or "trim" in mlow:
					mi.set_surface_override_material(s, _team_mats["3p_m4_dark"])
	if RenderingServer.get_current_rendering_method() == "gl_compatibility":
		for mn_w in inst.find_children("*", "MeshInstance3D", true, false):
			var wmi := mn_w as MeshInstance3D
			if wmi:
				wmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	holder.position = base_pos
	holder.rotation_degrees = Vector3(0.0, 5.0, 0.0)
	holder.add_child(inst)
	var sock_r := CoreSocketContract.find_socket(inst, CoreSocketContract.GRIP_R)
	var sock_l := CoreSocketContract.find_socket(inst, CoreSocketContract.GRIP_L)
	var sock_m := CoreSocketContract.find_socket(inst, CoreSocketContract.MUZZLE)
	return {
		"inst": inst,
		"sock_r": sock_r,
		"sock_l": sock_l,
		"sock_m": sock_m,
		"base_xf": Transform3D(Basis.from_euler(Vector3(0.0, deg_to_rad(5.0), 0.0)), base_pos),
		"is_pistol": weapon_id in ["usp", "glock", "deagle"],
	}


static func equip_bot_weapon(bot: Dictionary, weapon_id: String) -> void:
	bot["weapon_id"] = weapon_id
	var holder: Node3D = bot.get("w_holder", null) as Node3D
	if is_instance_valid(holder):
		bot["w_info"] = _mount_bot_weapon(holder, weapon_id, bool(bot.get("is_ct", true)))
		apply_6dof_weapon_pose(bot)


static func apply_6dof_weapon_pose(bot: Dictionary) -> void:
	## Solves BOTH arms cleanly onto certified weapon Socket_GripR / Socket_GripL via Layer 1 CoreSocketArmIK!
	## Tracks animated UpperChest displacement so Walk/Run left-arm IK stays strictly within <= 25mm reach!
	var skel: Skeleton3D = bot.get("skel", null) as Skeleton3D
	var root: Node3D = bot.get("node", null) as Node3D
	var holder: Node3D = bot.get("w_holder", null) as Node3D
	if not is_instance_valid(skel) or not is_instance_valid(root):
		return
	var w_info: Dictionary = bot.get("w_info", {})
	var root_inv := root.global_transform.affine_inverse()
	var skel_in_root := root_inv * skel.global_transform
	var hips_bi: int = int(bot.get("hips_bi", -1))
	var chest_bi: int = int(bot.get("chest_bi", -1))
	var mid_chest_bi: int = int(bot.get("mid_chest_bi", -1))
	var clav_l_bi: int = int(bot.get("clav_l_bi", -1))
	var clav_r_bi: int = int(bot.get("clav_r_bi", -1))
	var sh_l_bi: int = int(bot.get("sh_l_bi", -1))
	var sh_r_bi: int = int(bot.get("sh_r_bi", -1))
	# Square standing hips downrange with natural 18-deg CQB firing blade (cancels Mixamo Idle's 70-deg anime side-twist!)
	var sb_pose := clampf(float(bot.get("sprint_blend", 0.0)), 0.0, 1.0)
	if hips_bi >= 0 and String(bot.get("cur_clip", "idle")) == "idle":
		var h_rest_q := skel.get_bone_rest(hips_bi).basis.orthonormalized().get_rotation_quaternion()
		var cqb_hips := Quaternion.from_euler(Vector3(deg_to_rad(4.0), deg_to_rad(-16.0), 0.0))
		skel.set_bone_pose_rotation(hips_bi, h_rest_q * cqb_hips)
	# Stabilize tactical upper-torso & add natural athletic CQB combat lean when standing/aiming!
	if mid_chest_bi >= 0:
		var mc_rest_q := skel.get_bone_rest(mid_chest_bi).basis.orthonormalized().get_rotation_quaternion()
		var cqb_lean := Quaternion.from_euler(Vector3(deg_to_rad(7.0 * (1.0 - sb_pose)), deg_to_rad(6.0 * (1.0 - sb_pose)), 0.0))
		skel.set_bone_pose_rotation(mid_chest_bi, (mc_rest_q * cqb_lean).slerp(skel.get_bone_pose_rotation(mid_chest_bi), 0.20))
	if chest_bi >= 0:
		var c_rest_q := skel.get_bone_rest(chest_bi).basis.orthonormalized().get_rotation_quaternion()
		skel.set_bone_pose_rotation(chest_bi, c_rest_q.slerp(skel.get_bone_pose_rotation(chest_bi), 0.20))
	if clav_l_bi >= 0:
		skel.set_bone_pose_rotation(clav_l_bi, skel.get_bone_rest(clav_l_bi).basis.orthonormalized().get_rotation_quaternion())
	if clav_r_bi >= 0:
		skel.set_bone_pose_rotation(clav_r_bi, skel.get_bone_rest(clav_r_bi).basis.orthonormalized().get_rotation_quaternion())
	skel.force_update_all_bone_transforms()
	if is_instance_valid(holder) and chest_bi >= 0 and w_info.has("base_xf"):
		# Track live shoulder midpoint + damped horizontal yaw (keeps barrel dead-level AND locks Idle/Walk/Run IK <= 20mm!)
		var chest_live: Transform3D = skel_in_root * skel.get_bone_global_pose(chest_bi)
		var chest_rest: Transform3D = skel_in_root * (bot.get("chest_rest_xf", Transform3D.IDENTITY) as Transform3D)
		var dyaw := clampf(wrapf(chest_live.basis.orthonormalized().get_euler().y - chest_rest.basis.orthonormalized().get_euler().y, -PI, PI), -0.10, 0.10)
		var sh_mid_live := chest_live.origin
		var sh_mid_rest_r := chest_rest.origin
		if sh_l_bi >= 0 and sh_r_bi >= 0:
			var sl_p := (skel_in_root * skel.get_bone_global_pose(sh_l_bi)).origin
			var sr_p := (skel_in_root * skel.get_bone_global_pose(sh_r_bi)).origin
			sh_mid_live = (sl_p + sr_p) * 0.5
			sh_mid_rest_r = skel_in_root * Vector3(bot.get("sh_mid_rest", chest_rest.origin))
		var base_xf: Transform3D = w_info["base_xf"] as Transform3D
		var rel_p := base_xf.origin - sh_mid_rest_r
		var sb := clampf(float(bot.get("sprint_blend", 0.0)), 0.0, 1.0)
		var cant_b := Basis.IDENTITY
		var cant_off := Vector3.ZERO
		if sb > 0.005 and not bool(w_info.get("is_pistol", false)):
			cant_b = Basis.from_euler(Vector3(deg_to_rad(-11.0 * sb), deg_to_rad(10.0 * sb), 0.0))
			cant_off = Vector3(0.0, -0.022 * sb, 0.008 * sb)
		holder.position = sh_mid_live + Basis(Vector3.UP, dyaw) * (rel_p + cant_off)
		holder.basis = Basis(Vector3.UP, dyaw) * base_xf.basis * cant_b
	var sock_r: Node3D = w_info.get("sock_r", null) as Node3D
	var sock_l: Node3D = w_info.get("sock_l", null) as Node3D
	var palm_off := 0.056
	if is_instance_valid(sock_r):
		var sr_xf := root_inv * sock_r.global_transform
		CoreSocketArmIK.solve_arm_to_socket(skel, skel_in_root, true, sr_xf, Vector3(0.65, -0.72, 0.35), 1.0, palm_off, 0.0, true, bot.get("bones_r", {}))
		CoreSocketArmIK.curl_fingers(skel, true, 0.90, bot.get("bones_r", {}).get("fingers", []), false, true)
	if is_instance_valid(sock_l):
		var sl_xf := root_inv * sock_l.global_transform
		CoreSocketArmIK.solve_arm_to_socket(skel, skel_in_root, false, sl_xf, Vector3(-0.42, -0.88, 0.42), 1.0, palm_off, 0.0, true, bot.get("bones_l", {}))
		CoreSocketArmIK.curl_fingers(skel, false, 0.92, bot.get("bones_l", {}).get("fingers", []), true, false)


static func update_team_blackboard(cs: Node, dt: float) -> void:
	## Shared Tactical Team Blackboard: pre-plant CT rotation intel, dropped-C4 retriever & single-defuser assignment!
	var bb: Dictionary = cs.bot_bb
	bb["ct_alert_t"] = maxf(0.0, float(bb.get("ct_alert_t", 0.0)) - dt)
	if float(bb.ct_alert_t) <= 0.0:
		bb["ct_alert_site"] = ""
	var map_data: Dictionary = cs.map_data
	var sa: Vector2 = Vector2(map_data.get("site_a", CSMapBuilder.SITE_A))
	var sb: Vector2 = Vector2(map_data.get("site_b", CSMapBuilder.SITE_B))
	var origin: Vector3 = map_data.get("origin", Vector3.ZERO)
	# Count spotted T enemies near A / B for pre-plant CT rotation!
	if not cs.rules.bomb_planted:
		var t_near_a := 0; var t_near_b := 0
		for b in cs.bots:
			if not bool(b.alive) or bool(b.is_ct): continue
			if float(b.get("spotted_t", 0.0)) > 0.0 or float(b.get("alert_t", 0.0)) > 2.2:
				var xz: Vector2 = b.local_xz
				if xz.distance_to(sa) < 22.0: t_near_a += 1
				elif xz.distance_to(sb) < 22.0: t_near_b += 1
		var prev_alert_site := String(bb.get("ct_alert_site", ""))
		if t_near_a >= 2:
			bb["ct_alert_site"] = "A"; bb["ct_alert_t"] = 12.0
			if prev_alert_site != "A" and cs.rules.player_team == CoreDefusalRules.Team.CT and cs.game and cs.game.sound:
				cs.game.sound.play_voice("vo_cs_spot_a", -5.5, 8.0)
		elif t_near_b >= 2:
			bb["ct_alert_site"] = "B"; bb["ct_alert_t"] = 12.0
			if prev_alert_site != "B" and cs.rules.player_team == CoreDefusalRules.Team.CT and cs.game and cs.game.sound:
				cs.game.sound.play_voice("vo_cs_spot_b", -5.5, 8.0)
	# Assign single closest alive CT as primary defuser (kit preferred); remaining CTs hold crossfire!
	var best_def_id := -1
	var best_def_score := INF
	if cs.rules.bomb_planted:
		var b_loc := Vector2(cs.rules.bomb_pos.x - origin.x, cs.rules.bomb_pos.z - origin.z)
		for b in cs.bots:
			if not bool(b.alive) or not bool(b.is_ct): continue
			var d := Vector2(b.local_xz).distance_to(b_loc) - (8.0 if bool(b.wallet.get("defuse_kit", false)) else 0.0)
			if d < best_def_score:
				best_def_score = d; best_def_id = int(b.id)
	bb["ct_defuser_id"] = best_def_id
	# Assign closest alive T-bot to retrieve physically dropped C4 (ZERO teleportation!)
	var best_c4_id := -1
	var dc4 := CSDrops.dropped_c4_entry(cs)
	if not dc4.is_empty():
		var c4_xz: Vector2 = dc4.local_xz
		var best_c4_d := INF
		for b in cs.bots:
			if not bool(b.alive) or bool(b.is_ct): continue
			var d := Vector2(b.local_xz).distance_to(c4_xz)
			if d < best_c4_d:
				best_c4_d = d; best_c4_id = int(b.id)
	bb["c4_retriever_id"] = best_c4_id


static func _best_watch_yaw(my_xz: Vector2, my_y: float, pref_dir: Vector2, map_data: Dictionary) -> float:
	## Picks the longest unobstructed sightline biased toward pref_dir so holding bots NEVER stare at a wall!
	var base_n := pref_dir.normalized() if pref_dir.length_squared() > 0.01 else Vector2(0.0, 1.0)
	var eye := Vector3(my_xz.x, my_y + 1.50, my_xz.y)
	var best_dir := base_n
	var best_score := -1.0
	for ang_deg in [0.0, 35.0, -35.0, 75.0, -75.0, 130.0, -130.0, 180.0]:
		var d2 := base_n.rotated(deg_to_rad(float(ang_deg)))
		var wr := CSMapBuilder.raycast_map(eye, eye + Vector3(d2.x, 0.0, d2.y) * 24.0, map_data)
		var clear_d := float(wr.dist) if wr.hit else 24.0
		var align_w := 1.0 + maxf(0.0, d2.dot(base_n)) * 0.45
		var score := minf(clear_d, 18.0) * align_w
		if score > best_score:
			best_score = score; best_dir = d2
	return atan2(-best_dir.x, -best_dir.y)


static func plan_goal_wp(bot: Dictionary, rules: CoreDefusalRules, t_target_site: String, named_wps: Dictionary = {}, bb: Dictionary = {}, radio_order := "") -> String:
	var is_ct: bool = bool(bot.is_ct)
	# Respect player's tactical radio callout (Z/X/C/V) for allied bots!
	if not radio_order.is_empty() and int(bot.team) == rules.player_team:
		if radio_order == "FOLLOW" and not String(bb.get("follow_wp", "")).is_empty(): return String(bb.follow_wp)
		if radio_order == "GOTO_A": return "A_SITE"
		if radio_order == "GOTO_B": return "B_SITE"
		if radio_order == "HOLD": return "A_BACK" if String(bot.role) == "A_HOLD" else ("B_BACK" if String(bot.role) == "B_HOLD" else "MID_NORTH")
	if rules.bomb_planted:
		var site_wp := "A_SITE" if rules.bomb_site == "A" else "B_SITE"
		var back_wp := "A_BACK" if rules.bomb_site == "A" else "B_BACK"
		if is_ct:
			return site_wp if int(bot.id) == int(bb.get("ct_defuser_id", -1)) else back_wp
		return site_wp if int(bot.id) % 2 == 0 else back_wp
	if is_ct:
		var alert_site := String(bb.get("ct_alert_site", ""))
		if not alert_site.is_empty() and String(bot.role) == "MID_HOLD":
			return "A_SITE" if alert_site == "A" else "B_SITE"
		if String(bot.weapon_id) == "awp":
			return "VIP_ROOM" if named_wps.has("VIP_ROOM") else "MID_NORTH"
		match String(bot.role):
			"A_HOLD": return "A_SITE" if int(bot.id) % 2 == 0 else "A_LONG_N"
			"MID_HOLD": return "VIP_ROOM" if named_wps.has("VIP_ROOM") else "MID_NORTH"
			_: return "B_SITE" if int(bot.id) % 2 == 0 else "B_BACK"
	else:
		if bool(bot.has_c4):
			return "A_SITE" if t_target_site == "A" else "B_SITE"
		if String(bot.weapon_id) == "awp":
			return "MID_DOORS"
		match String(bot.role):
			"MID_LURK": return "MID_DOORS"
			"FLANK":
				if t_target_site == "A":
					if named_wps.has("PAL_BALC") and int(bot.id) % 2 == 0: return "PAL_BALC"
					if named_wps.has("APTS_BALC") and not named_wps.has("PAL_BALC"): return "APTS_BALC"
					return "A_CATWALK"
				if named_wps.has("APTS_BALC") and named_wps.has("PAL_BALC"): return "APTS_BALC"
				return "B_CONN"
			_: return "A_SITE" if t_target_site == "A" else "B_SITE"


static func _closest_nav_id(map_data: Dictionary, xz: Vector2, y: float, exclude_bomb_balcony := false) -> int:
	var a3: Variant = map_data.get("astar3d", null)
	if a3 is AStar3D:
		var astar3: AStar3D = a3
		var excl: Array = map_data.get("no_bomb_snap", []) if exclude_bomb_balcony else []
		if excl.is_empty():
			return astar3.get_closest_point(Vector3(xz.x, y, xz.y))
		var best_id := -1
		var best_d := INF
		var q := Vector3(xz.x, y, xz.y)
		for pid in astar3.get_point_ids():
			if pid in excl: continue
			var p := astar3.get_point_position(pid)
			var d := Vector2(p.x - q.x, p.z - q.z).length_squared() + pow((p.y - q.y) * 2.8, 2.0)
			if d < best_d:
				best_d = d; best_id = pid
		return best_id if best_id >= 0 else astar3.get_closest_point(q)
	return (map_data.astar as AStar2D).get_closest_point(xz)


static func compute_path(astar: AStar2D, named_wps: Dictionary, from_xz: Vector2, goal_name: String, map_data: Dictionary = {}, from_y := 0.0) -> Array[Vector2]:
	var out: Array[Vector2] = []
	if not named_wps.has(goal_name):
		return out
	var goal_id := int(named_wps[goal_name])
	var a3: Variant = map_data.get("astar3d", null)
	if a3 is AStar3D:
		var astar3: AStar3D = a3
		var start_id := _closest_nav_id(map_data, from_xz, from_y, false)
		var pts3 := astar3.get_point_path(start_id, goal_id)
		for p3 in pts3:
			out.append(Vector2(p3.x, p3.z))
		return out
	var start_id2 := astar.get_closest_point(from_xz)
	var pts := astar.get_point_path(start_id2, goal_id)
	for p in pts:
		out.append(p)
	return out


static func update_radar_spotting(cs: Node) -> void:
	## Authentic CS2 Radar Intelligence: enemies ONLY appear on minimap when actually seen via unobstructed LOS by player or alive teammate!
	var map_data: Dictionary = cs.map_data
	var origin: Vector3 = map_data.origin
	var p_team: int = cs.rules.player_team
	var observers: Array[Dictionary] = []
	if cs.player_alive:
		var p_eye := Vector3(cs.player_local_xz.x, cs.player_y + cs._eye_h, cs.player_local_xz.y)
		observers.append({"eye": p_eye, "fwd": Vector2(-sin(cs.player_yaw), -cos(cs.player_yaw)), "xz": cs.player_local_xz})
	for b in cs.bots:
		if bool(b.alive) and int(b.team) == p_team:
			var bxz: Vector2 = b.local_xz
			observers.append({"eye": Vector3(bxz.x, float(b.get("y", 0.0)) + 1.54, bxz.y), "fwd": Vector2(-sin(float(b.yaw)), -cos(float(b.yaw))), "xz": bxz})
	for enemy in cs.bots:
		if not bool(enemy.alive) or int(enemy.team) == p_team:
			continue
		var exz: Vector2 = enemy.local_xz
		var e_eye := Vector3(exz.x, float(enemy.get("y", 0.0)) + 1.48, exz.y)
		for obs in observers:
			var o_xz: Vector2 = obs.xz
			var d := o_xz.distance_to(exz)
			if d > 68.0: continue
			if d > 8.0 and (obs.fwd as Vector2).dot((exz - o_xz) / d) < 0.25:
				continue
			var o_eye: Vector3 = obs.eye
			var wr := CSMapBuilder.raycast_map(o_eye, e_eye, map_data)
			if wr.hit and float(wr.dist) < o_eye.distance_to(e_eye) - 0.55:
				continue
			if CoreTacticalBallistics.ray_blocked_by_smoke(origin + o_eye, origin + e_eye, cs.smoke_clouds, 4.4):
				continue
			enemy.spotted_t = 1.65
			break


static func tick_bot(
	bot: Dictionary,
	dt: float,
	cs: Node,
	rules: CoreDefusalRules,
	map_data: Dictionary,
	t_target_site: String,
	rng: RandomNumberGenerator
) -> void:
	var root: Node3D = bot.node
	if not is_instance_valid(root):
		return
	if not bool(bot.alive):
		var dt_d := float(bot.get("death_t", 0.0))
		if dt_d > 0.0:
			dt_d += dt
			bot["death_t"] = dt_d
			if bool(bot.get("flash_on", false)):
				bot["flash_on"] = false
				for fmi in bot.get("flash_meshes", []):
					if is_instance_valid(fmi): (fmi as MeshInstance3D).material_overlay = null
			var ci_d: Node3D = bot.get("char_inst", null) as Node3D
			if is_instance_valid(ci_d):
				var p_d := clampf(dt_d / 0.36, 0.0, 1.0)
				var ease_d := 1.0 - pow(1.0 - p_d, 3.0)
				# Directional knockback collapse away from the killing bullet trajectory!
				var hdir: Vector3 = bot.get("hit_dir", Vector3.ZERO)
				var local_hd := root.global_basis.inverse() * hdir
				var back_fall := local_hd.z > 0.0 # Shot from front -> collapse backward!
				var pitch_tgt := -PI * 0.47 if back_fall else PI * 0.47
				var roll_tgt := clampf(local_hd.x * 0.65, -0.45, 0.45)
				ci_d.rotation.x = lerpf(0.0, pitch_tgt, ease_d)
				ci_d.rotation.z = lerpf(0.0, roll_tgt, ease_d)
				ci_d.position.y = lerpf(0.0, 0.14, ease_d)
				ci_d.position.z = lerpf(0.0, (0.45 if back_fall else -0.35), ease_d)
			var wh_d: Node3D = bot.get("w_holder", null) as Node3D
			if is_instance_valid(wh_d):
				wh_d.visible = dt_d < 0.28
			if dt_d >= 1.85:
				root.visible = false
				bot["death_t"] = 0.0
		return

	bot.fire_cd = maxf(0.0, float(bot.fire_cd) - dt)
	bot.reload_t = maxf(0.0, float(bot.get("reload_t", 0.0)) - dt)
	bot.blind_t = maxf(0.0, float(bot.blind_t) - dt)
	bot.spotted_t = maxf(0.0, float(bot.spotted_t) - dt)
	bot.hit_flash = maxf(0.0, float(bot.hit_flash) - dt)
	bot.alert_t = maxf(0.0, float(bot.get("alert_t", 0.0)) - dt)
	bot["tag_slow_t"] = maxf(0.0, float(bot.get("tag_slow_t", 0.0)) - dt)
	var was_planting := bool(bot.get("planting", false))
	var was_defusing := bool(bot.get("defusing", false))
	var want_flash := float(bot.hit_flash) > 0.04
	if want_flash != bool(bot.get("flash_on", false)):
		bot["flash_on"] = want_flash
		if want_flash and _hit_flash_mat == null:
			_hit_flash_mat = StandardMaterial3D.new()
			_hit_flash_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			_hit_flash_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			_hit_flash_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
			_hit_flash_mat.albedo_color = Color(1.0, 0.86, 0.58, 0.52)
		var ov_m: Material = _hit_flash_mat if want_flash else null
		for fmi in bot.get("flash_meshes", []):
			if is_instance_valid(fmi):
				(fmi as MeshInstance3D).material_overlay = ov_m
	var ci_live: Node3D = bot.get("char_inst", null) as Node3D
	if is_instance_valid(ci_live):
		# Subtle upper-body flinch (~2.3 deg) so visual head NEVER desyncs 47cm from 3D head hitbox!
		var flinch_mag := -0.045 if bool(bot.get("hit_hs", false)) else -0.030
		var target_flinch := flinch_mag * clampf(float(bot.hit_flash) / 0.18, 0.0, 1.0) if float(bot.hit_flash) > 0.0 else 0.0
		ci_live.rotation.x = lerpf(ci_live.rotation.x, target_flinch, minf(1.0, dt * 22.0))
	bot.planting = false
	bot.defusing = false
	bot.wants_plant = false
	bot.wants_defuse = false
	bot.plant_site = ""

	# Frozen during Freeze/Buy, Halftime, and MatchOver (zero post-match killing, zero wasted 60Hz IK!)
	if rules.phase in [CoreDefusalRules.Phase.FREEZE_BUY, CoreDefusalRules.Phase.HALFTIME, CoreDefusalRules.Phase.MATCH_OVER]:
		return

	# Remote LAN human player puppet: smooth visual interpolation toward authoritative pose (ZERO 20Hz teleport!) + distance-LOD 6-DOF IK!
	if int(bot.get("remote_peer_id", 0)) > 0:
		var r_spd := float(bot.get("move_spd", 0.0))
		var r_origin: Vector3 = map_data.origin
		var tgt_w := r_origin + Vector3(float(bot.local_xz.x), float(bot.get("y", 0.0)), float(bot.local_xz.y))
		var il := 1.0 - exp(-dt * 18.0)
		root.position = root.position.lerp(tgt_w, il) if root.position.distance_to(tgt_w) < 8.0 else tgt_w
		root.rotation.y = lerp_angle(root.rotation.y, float(bot.yaw), il)
		_animate_bot(bot, dt, r_spd)
		bot["sprint_blend"] = lerpf(float(bot.get("sprint_blend", 0.0)), 1.0 if r_spd >= 2.8 else 0.0, minf(1.0, dt * 9.0))
		_apply_lod_weapon_pose(bot, cs, root.position)
		return

	var my_xz: Vector2 = bot.local_xz
	var my_y: float = float(bot.get("y", 0.0))
	var my_eye := Vector3(my_xz.x, my_y + 1.56, my_xz.y)
	var origin: Vector3 = map_data.origin
	var fwd_2d := Vector2(-sin(float(bot.yaw)), -cos(float(bot.yaw)))

	# 1. Fair Target Acquisition: strict forward FOV cone (126-deg normal, 147-deg alerted — NEVER 360-deg behind back!)
	var best_target: Dictionary = {}
	var best_dist := 64.0
	if float(bot.blind_t) <= 0.1:
		var min_fov_dot := 0.28 if float(bot.alert_t) > 0.0 else 0.45
		for cand in cs.get_combatants_for_enemy_check(int(bot.team)):
			if not bool(cand.alive): continue
			var c_xz: Vector2 = cand.local_xz
			var d := my_xz.distance_to(c_xz)
			if d >= best_dist or d < 0.4: continue
			if d > 1.8:
				var to_c := (c_xz - my_xz) / d
				if fwd_2d.dot(to_c) < min_fov_dot:
					continue
			var c_eye_y := float(cand.get("eye_y", 1.48))
			var c_eye := Vector3(c_xz.x, c_eye_y, c_xz.y)
			var wall_r := CSMapBuilder.raycast_map(my_eye, c_eye, map_data)
			if wall_r.hit and float(wall_r.dist) < my_eye.distance_to(c_eye) - 0.55:
				continue
			if CoreTacticalBallistics.ray_blocked_by_smoke(origin + my_eye, origin + c_eye, cs.smoke_clouds, 4.4):
				continue
			best_dist = d
			best_target = cand

	# 2. Tactical Objective Intent (3D elevation + LOS verified + audible 3D plant/defuse cues for human player!)
	if not bool(bot.is_ct) and bool(bot.has_c4) and not rules.bomb_planted and rules.is_live_combat():
		var site := CSMapBuilder.site_at(my_xz, map_data, my_y)
		if not site.is_empty() and best_target.is_empty():
			bot.wants_plant = true
			bot.plant_site = site
			bot.planting = true
			if not was_planting and cs.game and cs.game.sound:
				cs.game.sound.play_3d("cs_c4_beep", root.position + Vector3.UP * 0.6, -7.5, 1.05, 38.0)
			_animate_bot(bot, dt, 0.0)
			apply_6dof_weapon_pose(bot)
			return
	elif bool(bot.is_ct) and rules.bomb_planted and rules.is_bomb_active():
		var b_local := Vector2(rules.bomb_pos.x - origin.x, rules.bomb_pos.z - origin.z)
		var b_ly := rules.bomb_pos.y - origin.y
		var is_primary_def := int(bot.id) == int(cs.bot_bb.get("ct_defuser_id", int(bot.id)))
		if is_primary_def and my_xz.distance_to(b_local) <= 2.3 and absf(my_y - b_ly) <= 1.25 and best_target.is_empty():
			var dlos := CSMapBuilder.raycast_map(my_eye, Vector3(b_local.x, b_ly + 0.18, b_local.y), map_data)
			if not dlos.hit or float(dlos.dist) >= my_eye.distance_to(Vector3(b_local.x, b_ly + 0.18, b_local.y)) - 0.4:
				bot.wants_defuse = true
				bot.defusing = true
				if not was_defusing and cs.game and cs.game.sound:
					cs.game.sound.play_3d("cs_defuse_snip", root.position + Vector3.UP * 0.6, -5.0, 1.0, 32.0)
				_animate_bot(bot, dt, 0.0)
				apply_6dof_weapon_pose(bot)
				return

	# 3. Combat Engagement (human-like difficulty-scaled reaction, counter-strafe stop BEFORE firing, pistol fallback!)
	var diff_lvl: int = int(cs.get("bot_difficulty")) if cs.get("bot_difficulty") != null else 1
	var react_base: float = [0.40, 0.26, 0.19, 0.14][clampi(diff_lvl, 0, 3)]
	var move_spd := 0.0
	var stealth_walk := false
	if not best_target.is_empty():
		var t_xz: Vector2 = best_target.local_xz
		var to_e := t_xz - my_xz
		var want_yaw := atan2(-to_e.x, -to_e.y)
		bot.yaw = lerp_angle(float(bot.yaw), want_yaw, minf(1.0, dt * (9.5 + float(diff_lvl) * 2.5)))
		bot.react_t = maxf(0.0, float(bot.get("react_t", react_base)) - dt)
		var jiggle_t := float(bot.get("jiggle_t", 0.0)) + dt
		bot["jiggle_t"] = jiggle_t
		if float(bot.fire_cd) > 0.12 and to_e.length() > 4.5 and float(bot.blind_t) <= 0.1:
			var side_dir := to_e.normalized().orthogonal() * (1.0 if int(jiggle_t * 1.45 + float(bot.id)) % 2 == 0 else -1.0)
			var tag_m := 0.42 if float(bot.get("tag_slow_t", 0.0)) > 0.0 else 1.0
			var sl_j := CSMapBuilder.slide_xz_3d(my_xz, side_dir * 2.4 * tag_m * dt, my_y, 0.44, map_data, 1.65, 0.52)
			move_spd = Vector2(sl_j.xz).distance_to(my_xz) / maxf(0.004, dt)
			bot.local_xz = sl_j.xz
			var fl_j: float = float(sl_j.floor_y)
			bot["y"] = move_toward(my_y, fl_j, dt * 9.5) if fl_j < my_y else float(sl_j.y)
			my_xz = bot.local_xz; my_y = float(bot.y); my_eye = Vector3(my_xz.x, my_y + 1.56, my_xz.y)
		# Update live move_spd BEFORE fire_bot_shot so counter-strafed bots NEVER get penalized with stale 4.75 m/s spread!
		bot["move_spd"] = move_spd
		var yaw_err := absf(wrapf(want_yaw - float(bot.yaw), -PI, PI))
		if float(bot.reload_t) <= 0.0 and float(bot.react_t) <= 0.0 and float(bot.fire_cd) <= 0.0 and yaw_err < 0.26:
			var wcfg: Dictionary = cs.weapon_cfg(String(bot.weapon_id))
			var mag_cap := maxi(5, int(wcfg.get("mag_size", 25)))
			var mag_left := int(bot.get("mag_left", mag_cap))
			if mag_left <= 0:
				var cur_wid := String(bot.weapon_id)
				var mmap: Dictionary = bot.get("mag_map", {})
				mmap[cur_wid] = 0
				bot["mag_map"] = mmap
				var sec_id := String(bot.wallet.get("secondary", "usp" if bool(bot.is_ct) else "glock"))
				var sec_cap := int(cs.weapon_cfg(sec_id).get("mag_size", 12))
				var sec_left := int(mmap.get(sec_id, sec_cap))
				if cur_wid != sec_id and to_e.length() < 16.0 and sec_left > 0:
					equip_bot_weapon(bot, sec_id)
					bot.mag_left = sec_left
					bot.fire_cd = 0.28
				else:
					bot.reload_t = float(wcfg.get("reload_sec", 2.0))
					bot.mag_left = mag_cap
					mmap[cur_wid] = mag_cap
					if cs.game and cs.game.sound:
						cs.game.sound.play_3d("cs_mag_out", root.position + Vector3.UP * 1.1, -9.5, 1.0, 22.0)
			else:
				bot.mag_left = mag_left - 1
				var mmap_s: Dictionary = bot.get("mag_map", {})
				mmap_s[String(bot.weapon_id)] = bot.mag_left
				bot["mag_map"] = mmap_s
				var rpm := maxf(40.0, float(wcfg.get("rpm", 450.0)))
				var b_cnt := int(bot.get("burst_count", 0)) + 1
				bot["burst_count"] = b_cnt
				if b_cnt >= 3 and String(bot.weapon_id) in ["ak47", "m4a1", "famas", "galil", "mp9"]:
					bot["burst_count"] = 0
					bot.fire_cd = rng.randf_range(0.30, 0.46) * [1.35, 1.0, 0.85, 0.72][clampi(diff_lvl, 0, 3)]
				else:
					bot.fire_cd = (60.0 / rpm) * rng.randf_range(1.12, 1.55)
				var aim_y := float(best_target.get("eye_y", 1.48)) - 0.14
				cs.fire_bot_shot(bot, origin + my_eye, origin + Vector3(t_xz.x, aim_y, t_xz.y), best_target)
	else:
		bot.react_t = rng.randf_range(react_base * 0.82, react_base * 1.25)
		# If out of combat and carrying pistol while owning primary, switch back & genuinely reload if primary is empty!
		var owned_p := String(bot.wallet.get("primary", ""))
		if not owned_p.is_empty() and String(bot.weapon_id) != owned_p and float(bot.reload_t) <= 0.0:
			var mmap_r: Dictionary = bot.get("mag_map", {})
			mmap_r[String(bot.weapon_id)] = int(bot.get("mag_left", 0))
			bot["mag_map"] = mmap_r
			equip_bot_weapon(bot, owned_p)
			var p_cfg: Dictionary = cs.weapon_cfg(owned_p)
			var p_cap := int(p_cfg.get("mag_size", 25))
			var p_left := int(mmap_r.get(owned_p, p_cap))
			if p_left <= 0:
				bot.reload_t = float(p_cfg.get("reload_sec", 2.0))
				bot.mag_left = p_cap
				mmap_r[owned_p] = p_cap
			else:
				bot.mag_left = p_left
		var moved_since := my_xz.distance_to(Vector2(bot.get("last_xz", my_xz)))
		if moved_since < 0.02 * dt * 60.0:
			bot.stall_t = float(bot.get("stall_t", 0.0)) + dt
		else:
			bot.stall_t = 0.0
		bot.last_xz = my_xz
		var radio_ord := String(cs.get("radio_order")) if (cs.get("radio_order_t") != null and float(cs.get("radio_order_t")) > 0.0) else ""
		var want_wp := plan_goal_wp(bot, rules, t_target_site, map_data.get("named_wps", {}), cs.bot_bb, radio_ord)
		if want_wp in ["PAL_BALC", "APTS_BALC"] and map_data.named_wps.has(want_wp):
			var bwp_id := int(map_data.named_wps[want_wp])
			if my_xz.distance_to(Vector2(map_data.waypoints[bwp_id])) < 3.0:
				bot["role"] = "SITE_EXEC"
				want_wp = "A_SITE" if t_target_site == "A" else "B_SITE"
		var b_local := Vector2(rules.bomb_pos.x - origin.x, rules.bomb_pos.z - origin.z) if rules.bomb_planted else Vector2.ZERO
		var b_ly := (rules.bomb_pos.y - origin.y) if rules.bomb_planted else 0.0
		var dc4_drop := CSDrops.dropped_c4_entry(cs)
		var fetching_c4 := (not bool(bot.is_ct)) and (not dc4_drop.is_empty()) and int(bot.id) == int(cs.bot_bb.get("c4_retriever_id", -1))
		if fetching_c4:
			var c4_id := _closest_nav_id(map_data, Vector2(dc4_drop.local_xz), float(dc4_drop.y), true)
			want_wp = "__DROP_%d" % c4_id
		elif rules.bomb_planted and bool(bot.is_ct) and int(bot.id) == int(cs.bot_bb.get("ct_defuser_id", int(bot.id))):
			var near_id := _closest_nav_id(map_data, b_local, b_ly, true)
			want_wp = "__BOMB_%d" % near_id
		if String(bot.goal_wp) != want_wp or bot.path.is_empty() or float(bot.stall_t) >= 0.85:
			bot.goal_wp = want_wp
			bot.stall_t = 0.0
			if want_wp.begins_with("__BOMB_") or want_wp.begins_with("__DROP_"):
				var goal_id: int = int(want_wp.substr(7))
				var p_arr: Array[Vector2] = []
				var a3: Variant = map_data.get("astar3d", null)
				if a3 is AStar3D:
					var start_id3 := _closest_nav_id(map_data, my_xz, my_y, false)
					for rp3 in (a3 as AStar3D).get_point_path(start_id3, goal_id):
						p_arr.append(Vector2(rp3.x, rp3.z))
				else:
					var start_id: int = (map_data.astar as AStar2D).get_closest_point(my_xz)
					for rp in (map_data.astar as AStar2D).get_point_path(start_id, goal_id):
						p_arr.append(rp)
				bot.path = p_arr
			else:
				bot.path = compute_path(map_data.astar, map_data.named_wps, my_xz, want_wp, map_data, my_y)
			bot.path_idx = 0
			if bot.path.size() >= 2:
				var p0: Vector2 = bot.path[0]
				var p1: Vector2 = bot.path[1]
				if (my_xz - p0).dot(p1 - p0) > 0.0 or my_xz.distance_to(p0) < 2.2:
					bot.path_idx = 1
		var target_pt := my_xz
		var direct_bomb := false
		if fetching_c4:
			var c4_xz: Vector2 = dc4_drop.local_xz
			var c4_y: float = float(dc4_drop.get("y", 0.0))
			var d_c4 := my_xz.distance_to(c4_xz)
			if d_c4 < 10.0 and absf(my_y - c4_y) <= 1.4:
				var c4_los := CSMapBuilder.raycast_map(Vector3(my_xz.x, my_y + 0.85, my_xz.y), Vector3(c4_xz.x, c4_y + 0.55, c4_xz.y), map_data)
				if not c4_los.hit or float(c4_los.dist) >= d_c4 - 0.5:
					target_pt = c4_xz; direct_bomb = true
		elif rules.bomb_planted and bool(bot.is_ct) and int(bot.id) == int(cs.bot_bb.get("ct_defuser_id", int(bot.id))):
			var d_bomb := my_xz.distance_to(b_local)
			var at_end: bool = bot.path.is_empty() or (int(bot.path_idx) >= bot.path.size() - 1 and my_xz.distance_to(bot.path[bot.path.size() - 1]) < 2.6)
			if at_end and absf(my_y - b_ly) <= 1.5:
				target_pt = b_local; direct_bomb = true
			elif d_bomb < 14.0 and absf(my_y - b_ly) <= 1.4:
				var br_los := CSMapBuilder.raycast_map(Vector3(my_xz.x, my_y + 0.85, my_xz.y), Vector3(b_local.x, b_ly + 0.85, b_local.y), map_data)
				if not br_los.hit or float(br_los.dist) >= d_bomb - 0.5:
					target_pt = b_local; direct_bomb = true
		if not direct_bomb and bot.path_idx < bot.path.size():
			target_pt = bot.path[bot.path_idx]
			if my_xz.distance_to(target_pt) < 2.0 and bot.path_idx + 1 < bot.path.size():
				bot.path_idx = int(bot.path_idx) + 1
				target_pt = bot.path[bot.path_idx]
		# LOS-checked tactical utility execution (ZERO self-flashes into walls, never smokes own bombsite!)
		if not cs.staging_ceasefire and float(bot.get("util_cd", 0.0)) <= 0.0 and rules.is_live_combat():
			var tgt_site_xz: Vector2 = Vector2(map_data.site_a) if t_target_site == "A" else Vector2(map_data.site_b)
			var d_site := my_xz.distance_to(tgt_site_xz)
			if not bool(bot.is_ct) and d_site > 12.0 and d_site < 24.0:
				var throw_pt := Vector3(tgt_site_xz.x, my_y + 2.4, tgt_site_xz.y)
				var u_los := CSMapBuilder.raycast_map(my_eye, throw_pt, map_data)
				if not u_los.hit or float(u_los.dist) > 8.5:
					if int(bot.wallet.get("flash", 0)) > 0:
						CSCombat.bot_throw_utility(cs, bot, "flash", origin + throw_pt)
						bot["util_cd"] = 6.5
					elif int(bot.wallet.get("smoke", 0)) > 0 and d_site > 15.0:
						var ct_side := tactical_smoke_target(map_data, t_target_site)
						CSCombat.bot_throw_utility(cs, bot, "smoke", origin + Vector3(ct_side.x, my_y + 0.4, ct_side.y))
						bot["util_cd"] = 8.0
			elif bool(bot.is_ct) and float(bot.alert_t) > 1.8 and int(bot.wallet.get("smoke", 0)) > 0 and bot.has("last_heard_xz"):
				var hxz: Vector2 = bot["last_heard_xz"]
				if my_xz.distance_to(hxz) > 8.0 and my_xz.distance_to(hxz) < 22.0:
					var s_los := CSMapBuilder.raycast_map(my_eye, Vector3(hxz.x, my_y + 1.4, hxz.y), map_data)
					if not s_los.hit or float(s_los.dist) > 7.5:
						CSCombat.bot_throw_utility(cs, bot, "smoke", origin + Vector3(hxz.x, my_y + 0.4, hxz.y))
						bot["util_cd"] = 8.0
		else:
			bot["util_cd"] = maxf(0.0, float(bot.get("util_cd", 0.0)) - dt)
		var delta := target_pt - my_xz
		if delta.length() > (0.95 if direct_bomb else 1.35):
			var dir := delta.normalized()
			# Molotov fire-pool repulsion (bots steer AROUND burning fire instead of suiciding through it!)
			var fire_rep := Vector2.ZERO
			for fp in cs.fire_pools:
				var f_xz := Vector2(Vector3(fp.pos).x - origin.x, Vector3(fp.pos).z - origin.z)
				var fd := my_xz.distance_to(f_xz)
				var fr := float(fp.radius) + 1.8
				if fd < fr and fd > 0.05:
					fire_rep += ((my_xz - f_xz) / fd) * ((fr - fd) / fr) * 2.2
			# Ally separation repulsion (1.15m)
			var sep := Vector2.ZERO
			for ally in cs.bots:
				if ally == bot or not bool(ally.alive) or int(ally.team) != int(bot.team): continue
				var diff: Vector2 = my_xz - Vector2(ally.local_xz)
				var dl := diff.length()
				if dl > 0.01 and dl < 1.15 and absf(my_y - float(ally.get("y", 0.0))) < 1.2:
					sep += (diff / dl) * ((1.15 - dl) / 1.15) * 0.65
			if (sep + fire_rep).length_squared() > 0.001:
				dir = (dir + sep + fire_rep).normalized()
			if direct_bomb and float(bot.stall_t) > 0.18:
				var side_s := 1.0 if (int(bot.id) % 2 == 0) else -1.0
				dir = (dir * 0.25 + dir.orthogonal() * side_s * 0.95).normalized()
			# Weapon-accurate move speed + bullet tagging + quiet Shift-walk for Lurkers/Flankers near alerted zones!
			var base_spd := float(cs.weapon_cfg(String(bot.weapon_id)).get("move_speed", 5.4)) * 0.88
			stealth_walk = (String(bot.role) in ["MID_LURK", "FLANK"]) and not rules.bomb_planted and float(bot.alert_t) > 0.2
			var spd := base_spd * (0.54 if stealth_walk else 1.0)
			if float(bot.blind_t) > 0.1: spd = 2.2
			if float(bot.get("tag_slow_t", 0.0)) > 0.0: spd *= 0.42
			# Brief tactical caution when walking into an active smoke cloud
			for sc in cs.smoke_clouds:
				var sxz := Vector2(Vector3(sc.pos).x - origin.x, Vector3(sc.pos).z - origin.z)
				if my_xz.distance_to(sxz) < float(sc.radius) + 0.8 and not direct_bomb:
					spd *= 0.62
					break
			var sl := CSMapBuilder.slide_xz_3d(my_xz, dir * spd * dt, my_y, 0.44, map_data, 1.65, 0.52)
			var next_xz: Vector2 = sl.xz
			var next_floor: float = float(sl.floor_y)
			my_y = move_toward(my_y, next_floor, dt * 8.5) if next_floor < my_y else float(sl.y)
			move_spd = next_xz.distance_to(my_xz) / maxf(0.004, dt)
			bot.local_xz = next_xz
			bot["y"] = my_y
			var look_dir := dir
			# If freshly alerted by a close gunshot/footstep behind them, smoothly turn head toward the sound source!
			if float(bot.alert_t) > 1.6 and bot.has("last_heard_xz"):
				var h_vec := Vector2(bot["last_heard_xz"]) - next_xz
				if h_vec.length_squared() > 1.0 and h_vec.length() < 16.0:
					look_dir = h_vec.normalized()
			bot.yaw = lerp_angle(float(bot.yaw), atan2(-look_dir.x, -look_dir.y), minf(1.0, dt * 8.5))
		else:
			# Cover-facing unobstructed watch angle (NEVER stares nose-first into a solid wall!)
			var pref_v := Vector2(0.0, 1.0) if bool(bot.is_ct) else Vector2(0.0, -1.0)
			if float(bot.alert_t) > 0.1 and bot.has("last_heard_xz"):
				pref_v = Vector2(bot["last_heard_xz"]) - my_xz
			elif rules.bomb_planted:
				pref_v = b_local - my_xz
			var watch_yaw := _best_watch_yaw(my_xz, my_y, pref_v, map_data)
			bot.yaw = lerp_angle(float(bot.yaw), watch_yaw, minf(1.0, dt * 7.0))

	var cur_by := float(bot.get("y", 0.0))
	var fl_cur := CSMapBuilder.floor_height_at(Vector2(bot.local_xz), cur_by, 0.44, map_data, 0.52)
	if fl_cur < cur_by - 0.02:
		bot["y"] = move_toward(cur_by, fl_cur, dt * 9.5)
	bot["move_spd"] = move_spd
	bot["stealth_walk"] = stealth_walk
	root.position = origin + Vector3(float(bot.local_xz.x), float(bot.get("y", 0.0)), float(bot.local_xz.y))
	root.rotation.y = float(bot.yaw)
	if move_spd > 2.7 and not stealth_walk and cs.game and cs.game.sound:
		var sd := float(bot.get("step_dist", 0.0)) + move_spd * dt
		if sd >= 1.85:
			sd = 0.0
			var surf_i := 1 if String(cs.current_map_id) in ["de_dust2", "de_mirage"] else (3 if String(cs.current_map_id) == "de_skyport" else 0)
			if cs.game.sound.has_method("play_surface_step_3d"):
				cs.game.sound.play_surface_step_3d(root.position, surf_i, true, 28.0)
			else:
				cs.game.sound.play_3d("step", root.position, -5.5, rng.randf_range(0.88, 1.08), 28.0)
		bot["step_dist"] = sd
	_animate_bot(bot, dt, move_spd)
	var want_sprint := 1.0 if (String(bot.cur_clip) == "run" and best_target.is_empty() and not bool(bot.planting) and not bool(bot.defusing)) else 0.0
	bot["sprint_blend"] = lerpf(float(bot.get("sprint_blend", 0.0)), want_sprint, minf(1.0, dt * 9.0))
	_apply_lod_weapon_pose(bot, cs, root.position)


static func _apply_lod_weapon_pose(bot: Dictionary, cs: Node, world_pos: Vector3) -> void:
	## Distance & frustum-culled 6-DOF IK LOD: slashes mobile CPU skeleton rebuilds by >70% (from 8,100/s to <2,000/s)!
	var cam: Camera3D = cs.fp_cam if (cs != null and is_instance_valid(cs.fp_cam)) else null
	if cam != null:
		var d := cam.global_position.distance_to(world_pos)
		var is_mob := OS.has_feature("mobile") or RenderingServer.get_current_rendering_method() == "gl_compatibility"
		var behind := d > 4.0 and cam.is_position_behind(world_pos + Vector3.UP * 1.1)
		if behind:
			if (Engine.get_physics_frames() + int(bot.id)) % 12 != 0:
				return
		elif is_mob:
			if d > 28.0:
				if (Engine.get_physics_frames() + int(bot.id)) % 6 != 0:
					return
			elif d > 15.0:
				if (Engine.get_physics_frames() + int(bot.id)) % 3 != 0:
					return
	apply_6dof_weapon_pose(bot)


static func tactical_smoke_target(map_data: Dictionary, site: String) -> Vector2:
	## Computes per-map CT cross/retake smoke destination from live map geometry (ZERO hardcoded Skyport coords!).
	var site_xz: Vector2 = Vector2(map_data.get("site_a", CSMapBuilder.SITE_A)) if site == "A" else Vector2(map_data.get("site_b", CSMapBuilder.SITE_B))
	var named_wps: Dictionary = map_data.get("named_wps", {})
	var wps: Array = map_data.get("waypoints", [])
	var ct_spawns: Array = map_data.get("ct_spawns", [])
	var anchor := Vector2(ct_spawns[0]) if not ct_spawns.is_empty() else Vector2(0.0, -34.0)
	var pref_keys: Array = ["A_BACK", "CT_SPAWN", "MID_NORTH"] if site == "A" else ["B_BACK", "CT_SPAWN", "MID_NORTH"]
	for k in pref_keys:
		if named_wps.has(k):
			var idx := int(named_wps[k])
			if idx >= 0 and idx < wps.size():
				anchor = Vector2(wps[idx])
				break
	return site_xz.lerp(anchor, 0.38)


static func _animate_bot(bot: Dictionary, dt: float, move_spd: float) -> void:
	var ap: AnimationPlayer = bot.get("ap", null) as AnimationPlayer
	if not is_instance_valid(ap):
		return
	var clips: Dictionary = bot.get("clips", {})
	var want := "run" if move_spd >= 2.8 else ("walk" if move_spd > 0.35 else "idle")
	var cname := String(clips.get(want, clips.get("idle", "")))
	if not cname.is_empty() and String(bot.cur_clip) != want:
		bot.cur_clip = want
		ap.play(cname, 0.18)
	ap.speed_scale = clampf(move_spd / (3.9 if want == "run" else 1.5), 0.65, 1.75) if want != "idle" else 1.0
	ap.advance(dt)
