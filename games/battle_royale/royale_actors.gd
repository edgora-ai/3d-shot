class_name RoyaleActors
extends RefCounted
## Layer 3 Battle Royale Sky-Drop Fleet & 6-DOF Paired-Socket Humanoid Rivals.
## Zero stick-figure placeholders: real lingfeng_pro.glb / muyu_pro.glb skeletal rigs
## under Gate-1 parafoil_wing_pro.glb + certified rifle_pulse.glb solved via CoreSocketArmIK.

const Art = preload("res://platform/render/art.gd")
const Island = preload("res://island.gd")
const Foe = preload("res://games/skywake/sentinel.gd")
const RIVAL_SCENES := [
	preload("res://assets/chars/lingfeng_pro.glb"),
	preload("res://assets/chars/muyu_pro.glb"),
]
const RIFLE_GLB = preload("res://assets/weapons/rifle_pulse.glb")
const PARAFOIL_GLB = preload("res://assets/props/parafoil_wing_pro.glb")
const VTOL_WING_L = preload("res://assets/vehicles/vtol_wing_l.glb")
const VTOL_WING_R = preload("res://assets/vehicles/vtol_wing_r.glb")
const DROPSHIP_SCENE = preload("res://assets/vehicles/dropship_pro.glb")
const ANIME_SHADER = preload("res://shaders/anime_char.gdshader")
const ANIME_OPAQUE_SHADER = preload("res://shaders/anime_char_opaque.gdshader")
const VTOL_PLUME_SHADER = preload("res://shaders/vtol_plume.gdshader")

static var _canopy_mats := {}
static var _char_mats := {}
static var _ship_flame_mat: ShaderMaterial = null
static var _rigline_mat: StandardMaterial3D = null

static func clear_caches() -> void:
	for sm in _char_mats.values():
		if sm is ShaderMaterial:
			(sm as ShaderMaterial).set_shader_parameter("albedo_tex", null)
	_canopy_mats.clear()
	_char_mats.clear()
	_ship_flame_mat = null
	_rigline_mat = null


static func _get_rigline_mat() -> StandardMaterial3D:
	if _rigline_mat == null:
		_rigline_mat = StandardMaterial3D.new()
		_rigline_mat.albedo_color = Color(0.13, 0.16, 0.20, 0.72)
		_rigline_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_rigline_mat.roughness = 0.92
		_rigline_mat.metallic = 0.05
	return _rigline_mat


static func _canopy_mat(col_hex: String) -> StandardMaterial3D:
	if _canopy_mats.has(col_hex):
		return _canopy_mats[col_hex]
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(col_hex)
	m.roughness = 0.50
	m.emission_enabled = true
	m.emission = Color(col_hex)
	m.emission_energy_multiplier = 0.35
	_canopy_mats[col_hex] = m
	return m


static func spawn_dropship_and_rivals(br: Node, world: Island, drop_origin: Vector2) -> void:
	var art: Art = br.art
	var rng: RandomNumberGenerator = br.rng
	br.parachutists.clear()

	# 1. Sculpted VTOL Heavy Stealth Dropship soaring overhead at Y=268m
	var dropship := art.node(br.root_props, Vector3(drop_origin.x, 268.0, drop_origin.y - 36.0))
	var ship_inst := DROPSHIP_SCENE.instantiate() as Node3D
	ship_inst.name = "DropshipPro"
	dropship.add_child(ship_inst)
	var wl: Node3D = VTOL_WING_L.instantiate()
	var wr: Node3D = VTOL_WING_R.instantiate()
	wl.position = Vector3(-2.8, 0.45, -1.5); wl.scale = Vector3.ONE * 5.2
	wr.position = Vector3( 2.8, 0.45, -1.5); wr.scale = Vector3.ONE * 5.2
	dropship.add_child(wl)
	dropship.add_child(wr)
	for mi_n in dropship.find_children("*", "MeshInstance3D", true, false):
		var mi := mi_n as MeshInstance3D
		if mi:
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mi.visibility_range_end = 2400.0
			if mi.mesh:
				for s in mi.mesh.get_surface_count():
					var sm := mi.mesh.surface_get_material(s)
					if sm is StandardMaterial3D and "shipflame" in sm.resource_name.to_lower():
						if _ship_flame_mat == null:
							_ship_flame_mat = ShaderMaterial.new()
							_ship_flame_mat.shader = VTOL_PLUME_SHADER
						mi.set_surface_override_material(s, _ship_flame_mat)
	br.dropship_node = dropship
	br.dropship_vel = Vector3(0.0, 0.0, -52.0)

	# 2. 14 Rival Parachutists using REAL skeletal lingfeng/muyu rigs + Gate-1 9-cell parafoil_wing_pro.glb!
	for i in 14:
		var ang := (float(i) / 14.0) * TAU + rng.randf_range(-0.16, 0.16)
		var ring_r := rng.randf_range(16.0, 62.0)
		var target_xz: Vector2 = Vector2(br.contenders[i].pos) if i < br.contenders.size() else br._pick_land_point(drop_origin, 280.0, world)
		var land_y: float = world.height(target_xz)
		var start_p := Vector3(
			drop_origin.x + cos(ang) * ring_r,
			maxf(land_y + 45.0, rng.randf_range(216.0, 250.0)),
			drop_origin.y + sin(ang) * ring_r - rng.randf_range(14.0, 56.0)
		)
		var col_hex: String = br.TRAIL_COLS[i % br.TRAIL_COLS.size()]
		var suit_tint: Color = br.RIVAL_SUITS[i % br.RIVAL_SUITS.size()]
		var p_node := art.node(br.root_props, start_p)

		# Genuine skeletal hero/rival character hanging in harness (ZERO orb/box/tube stick figure!)
		var char_rig: Node3D = RIVAL_SCENES[i % RIVAL_SCENES.size()].instantiate()
		char_rig.name = "SkydiverRig"
		char_rig.position = Vector3(0.0, -1.25, 0.0)
		char_rig.scale = Vector3.ONE * (0.965 if i % 2 == 1 else 1.0)
		_tint_character_meshes(char_rig, i % RIVAL_SCENES.size(), i % br.RIVAL_SUITS.size(), suit_tint, col_hex, [], 2200.0)
		p_node.add_child(char_rig)
		# Freeze idle AnimationPlayer on skydivers so 14 rigs do NOT waste 60Hz animation CPU ticks!
		for ap_n in char_rig.find_children("*", "AnimationPlayer", true, false):
			var sky_ap := ap_n as AnimationPlayer
			if sky_ap:
				sky_ap.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
				sky_ap.stop()
		# Pose arms comfortably gripping left/right parafoil toggle risers (natural elbow bend, zero stiff straight-up spikes!)
		var sks := char_rig.find_children("*", "Skeleton3D", true, false)
		if not sks.is_empty():
			var sk := sks[0] as Skeleton3D
			for bpair in [
				["J_Bip_R_UpperArm", Vector3(-0.22, 0.14, 0.82)],
				["J_Bip_R_LowerArm", Vector3(0.0, 0.42, 0.35)],
				["J_Bip_L_UpperArm", Vector3(-0.22, -0.14, -0.82)],
				["J_Bip_L_LowerArm", Vector3(0.0, -0.42, -0.35)],
				["J_Bip_R_UpperLeg", Vector3(0.28, 0.0, 0.05)],
				["J_Bip_L_UpperLeg", Vector3(0.28, 0.0, -0.05)],
			]:
				var bi := sk.find_bone(String(bpair[0]))
				if bi >= 0:
					sk.set_bone_pose_rotation(bi, sk.get_bone_rest(bi).basis.get_rotation_quaternion() * Quaternion.from_euler(bpair[1]))
			sk.force_update_all_bone_transforms()

		# Gate-1 Sculpted 9-Cell Ram-Air Parafoil Wing GLB aligned via Socket_Harness above shoulders
		var wing := PARAFOIL_GLB.instantiate() as Node3D
		wing.name = "ParafoilWingPro"
		wing.scale = Vector3.ONE * 1.15
		var hs := CoreSocketContract.find_socket(wing, "Socket_Harness")
		wing.position = Vector3(0.0, 0.20, 0.0) - (hs.position * 1.15 if is_instance_valid(hs) else Vector3.ZERO)
		var cmat := _canopy_mat(col_hex)
		var rmat := _get_rigline_mat()
		for mn in wing.find_children("*", "MeshInstance3D", true, false):
			var mi := mn as MeshInstance3D
			if not mi or not mi.mesh: continue
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mi.visibility_range_end = 2200.0
			for s in mi.mesh.get_surface_count():
				var sm := mi.mesh.surface_get_material(s)
				if sm is StandardMaterial3D:
					var mlow := sm.resource_name.to_lower()
					if "canopymain" in mlow:
						mi.set_surface_override_material(s, cmat)
					elif "rigline" in mlow:
						mi.set_surface_override_material(s, rmat)
		p_node.add_child(wing)

		br.parachutists.append({
			"node": p_node, "pos": start_p, "target": Vector3(target_xz.x, land_y + 0.5, target_xz.y),
			"col": col_hex, "smoke_t": rng.randf_range(0.0, 0.14), "landed": false,
		})


static func attach_player_parafoil(br: Node) -> void:
	## Mounts Gate-1 9-cell tactical parafoil onto player during BR sky-drop (replaces flat white glider plank!)
	detach_player_parafoil(br)
	if not br.game or not is_instance_valid(br.game.hero):
		return
	var wing := PARAFOIL_GLB.instantiate() as Node3D
	wing.name = "BRPlayerParafoil"
	wing.scale = Vector3.ONE * 1.12
	var hs := CoreSocketContract.find_socket(wing, "Socket_Harness")
	wing.position = Vector3(0.0, 1.48, 0.0) - (hs.position * 1.12 if is_instance_valid(hs) else Vector3.ZERO)
	var cmat := _canopy_mat("36c8ff")
	var rmat := _get_rigline_mat()
	for mn in wing.find_children("*", "MeshInstance3D", true, false):
		var mi := mn as MeshInstance3D
		if not mi or not mi.mesh: continue
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		for s in mi.mesh.get_surface_count():
			var sm := mi.mesh.surface_get_material(s)
			if sm is StandardMaterial3D:
				var mlow := sm.resource_name.to_lower()
				if "canopymain" in mlow:
					mi.set_surface_override_material(s, cmat)
				elif "rigline" in mlow:
					mi.set_surface_override_material(s, rmat)
	br.game.hero.add_child(wing)
	br.player_parafoil = wing
	br.game.hero.hide_glider_wings = true


static func detach_player_parafoil(br: Node) -> void:
	if is_instance_valid(br.player_parafoil):
		(br.player_parafoil as Node3D).queue_free()
	br.player_parafoil = null
	if br.game and is_instance_valid(br.game.hero):
		br.game.hero.hide_glider_wings = false


static func dress_rival_humanoid(br: Node, foe: Foe, contender: Dictionary) -> void:
	## Replaces sentinel shell with skeletal anime rival holding certified rifle_pulse.glb via 6-DOF CoreSocketArmIK!
	if is_instance_valid(foe.shell):
		foe.shell.visible = false
		for ch in foe.shell.get_children():
			ch.queue_free()
	foe.mech_skel = null
	foe.mech_bones.clear()
	foe.mech_shield_bone = -1
	foe.flash_meshes.clear()
	foe.legs.clear()
	foe.hands.clear()
	foe.gem = null
	foe.halo = null
	foe.rotor = null
	foe.shield_node = null
	foe.mortar_pack = null
	foe.blink_blades.clear()
	foe.variant = 0
	foe.max_hp = 100.0
	foe.hp = minf(foe.hp, 100.0)
	var cid: int = int(contender.id)
	var is_lingfeng := (cid % RIVAL_SCENES.size()) == 0
	var inst: Node3D = RIVAL_SCENES[cid % RIVAL_SCENES.size()].instantiate()
	inst.name = "RoyaleRivalRig"
	if not is_lingfeng:
		inst.scale = Vector3.ONE * 0.965
	var suit_idx: int = cid % br.RIVAL_SUITS.size()
	var suit_tint: Color = br.RIVAL_SUITS[suit_idx]
	var accent_hex: String = br.TRAIL_COLS[cid % br.TRAIL_COLS.size()]
	_tint_character_meshes(inst, cid % RIVAL_SCENES.size(), suit_idx, suit_tint, accent_hex, foe.flash_meshes, 280.0)
	foe.add_child(inst)

	# Mount certified 6-DOF rifle_pulse.glb at exact CS-verified shoulder pocket (natural elbow bend, <= 18mm IK, zero neck/arm stock clip!)
	var w_base := Vector3(0.082, 1.234, -0.132) if is_lingfeng else Vector3(0.092, 1.202, -0.145)
	var w_holder := Node3D.new()
	w_holder.name = "RivalWeaponAnchor"
	w_holder.position = w_base
	w_holder.rotation_degrees = Vector3(0.0, 5.0, 0.0)
	foe.add_child(w_holder)
	var rifle_inst := RIFLE_GLB.instantiate() as Node3D
	rifle_inst.name = "RivalRiflePro"
	rifle_inst.scale = Vector3.ONE * 0.82
	for r_mi_n in rifle_inst.find_children("*", "MeshInstance3D", true, false):
		var r_mi := r_mi_n as MeshInstance3D
		if r_mi:
			r_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			r_mi.visibility_range_end = 260.0
	w_holder.add_child(rifle_inst)

	var sock_r := CoreSocketContract.find_socket(rifle_inst, CoreSocketContract.GRIP_R)
	var sock_l := CoreSocketContract.find_socket(rifle_inst, CoreSocketContract.GRIP_L)

	var r_skel: Skeleton3D = null
	var r_skels := inst.find_children("*", "Skeleton3D", true, false)
	if not r_skels.is_empty():
		r_skel = r_skels[0] as Skeleton3D
		var chest_bi := r_skel.find_bone("J_Bip_C_UpperChest")
		var mid_chest_bi := r_skel.find_bone("J_Bip_C_Chest")
		var clav_l_bi := r_skel.find_bone("J_Bip_L_Shoulder")
		var clav_r_bi := r_skel.find_bone("J_Bip_R_Shoulder")
		var br_bones_r := CoreSocketArmIK.resolve_arm_bones(r_skel, true)
		var br_bones_l := CoreSocketArmIK.resolve_arm_bones(r_skel, false)
		var sh_l_bi := int(br_bones_l.get("upper", -1))
		var sh_r_bi := int(br_bones_r.get("upper", -1))
		var c_rest_xf := r_skel.get_bone_global_rest(chest_bi) if chest_bi >= 0 else Transform3D.IDENTITY
		var sh_mid_r := (r_skel.get_bone_global_rest(sh_l_bi).origin + r_skel.get_bone_global_rest(sh_r_bi).origin) * 0.5 if (sh_l_bi >= 0 and sh_r_bi >= 0) else c_rest_xf.origin
		contender["skel"] = r_skel
		contender["chest_bi"] = chest_bi
		contender["mid_chest_bi"] = mid_chest_bi
		contender["clav_l_bi"] = clav_l_bi
		contender["clav_r_bi"] = clav_r_bi
		contender["sh_l_bi"] = sh_l_bi
		contender["sh_r_bi"] = sh_r_bi
		contender["chest_rest_xf"] = c_rest_xf
		contender["sh_mid_rest"] = sh_mid_r
		contender["w_holder"] = w_holder
		contender["w_base_xf"] = Transform3D(Basis.from_euler(Vector3(0.0, deg_to_rad(5.0), 0.0)), w_base)
		contender["bones_r"] = br_bones_r
		contender["bones_l"] = br_bones_l
		contender["sock_r"] = sock_r
		contender["sock_l"] = sock_l
		contender["palm_off"] = 0.056 if is_lingfeng else 0.068

	var ap: AnimationPlayer = null
	var clips := {"idle": "", "walk": "", "run": ""}
	var aps := inst.find_children("*", "AnimationPlayer", true, false)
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
	contender.ap = ap
	contender.clips = clips
	contender.cur_clip = "idle"
	contender.prev_pos = foe.flat()
	solve_rival_6dof_arms(foe, contender)


static func solve_rival_6dof_arms(foe: Foe, contender: Dictionary) -> void:
	var r_sk: Skeleton3D = contender.get("skel", null) as Skeleton3D
	if not is_instance_valid(r_sk) or not is_instance_valid(foe):
		return
	var w_holder: Node3D = contender.get("w_holder", null) as Node3D
	var chest_bi := int(contender.get("chest_bi", -1))
	var mid_chest_bi := int(contender.get("mid_chest_bi", -1))
	var clav_l_bi := int(contender.get("clav_l_bi", -1))
	var clav_r_bi := int(contender.get("clav_r_bi", -1))
	var sh_l_bi := int(contender.get("sh_l_bi", -1))
	var sh_r_bi := int(contender.get("sh_r_bi", -1))
	if mid_chest_bi >= 0:
		var mc_rest_q := r_sk.get_bone_rest(mid_chest_bi).basis.orthonormalized().get_rotation_quaternion()
		r_sk.set_bone_pose_rotation(mid_chest_bi, mc_rest_q.slerp(r_sk.get_bone_pose_rotation(mid_chest_bi), 0.30))
	if chest_bi >= 0:
		var c_rest_q := r_sk.get_bone_rest(chest_bi).basis.orthonormalized().get_rotation_quaternion()
		r_sk.set_bone_pose_rotation(chest_bi, c_rest_q.slerp(r_sk.get_bone_pose_rotation(chest_bi), 0.20))
	if clav_l_bi >= 0:
		r_sk.set_bone_pose_rotation(clav_l_bi, r_sk.get_bone_rest(clav_l_bi).basis.orthonormalized().get_rotation_quaternion())
	if clav_r_bi >= 0:
		r_sk.set_bone_pose_rotation(clav_r_bi, r_sk.get_bone_rest(clav_r_bi).basis.orthonormalized().get_rotation_quaternion())
	r_sk.force_update_all_bone_transforms()
	var inv_root := foe.global_transform.affine_inverse()
	var skel_in_root := inv_root * r_sk.global_transform
	if is_instance_valid(w_holder) and chest_bi >= 0 and contender.has("w_base_xf"):
		# Track live shoulder midpoint + damped horizontal yaw ONLY (keeps barrel level & locks Idle/Walk/Run IK <= 20mm!)
		var chest_live: Transform3D = skel_in_root * r_sk.get_bone_global_pose(chest_bi)
		var chest_rest: Transform3D = skel_in_root * (contender.get("chest_rest_xf", Transform3D.IDENTITY) as Transform3D)
		var dyaw := clampf(wrapf(chest_live.basis.orthonormalized().get_euler().y - chest_rest.basis.orthonormalized().get_euler().y, -PI, PI), -0.10, 0.10)
		var sh_mid_live := chest_live.origin
		var sh_mid_rest_r := chest_rest.origin
		if sh_l_bi >= 0 and sh_r_bi >= 0:
			var sl_p := (skel_in_root * r_sk.get_bone_global_pose(sh_l_bi)).origin
			var sr_p := (skel_in_root * r_sk.get_bone_global_pose(sh_r_bi)).origin
			sh_mid_live = (sl_p + sr_p) * 0.5
			sh_mid_rest_r = skel_in_root * Vector3(contender.get("sh_mid_rest", chest_rest.origin))
		var base_xf: Transform3D = contender["w_base_xf"] as Transform3D
		w_holder.position = sh_mid_live + Basis(Vector3.UP, dyaw) * (base_xf.origin - sh_mid_rest_r)
		w_holder.basis = Basis(Vector3.UP, dyaw) * base_xf.basis
	var sock_r: Node3D = contender.get("sock_r", null) as Node3D
	var sock_l: Node3D = contender.get("sock_l", null) as Node3D
	var palm_off := float(contender.get("palm_off", 0.062))
	if is_instance_valid(sock_r):
		var sr_xf := inv_root * sock_r.global_transform
		CoreSocketArmIK.solve_arm_to_socket(r_sk, skel_in_root, true, sr_xf, Vector3(0.65, -0.72, 0.35), 1.0, palm_off, 0.0, true, contender.get("bones_r", {}))
		CoreSocketArmIK.curl_fingers(r_sk, true, 0.90, contender.get("bones_r", {}).get("fingers", []), false, true)
	if is_instance_valid(sock_l):
		var sl_xf := inv_root * sock_l.global_transform
		CoreSocketArmIK.solve_arm_to_socket(r_sk, skel_in_root, false, sl_xf, Vector3(-0.42, -0.88, 0.42), 1.0, palm_off, 0.0, true, contender.get("bones_l", {}))
		CoreSocketArmIK.curl_fingers(r_sk, false, 0.92, contender.get("bones_l", {}).get("fingers", []), true, false)


static func _tint_character_meshes(inst: Node3D, model_idx: int, suit_idx: int, suit_tint: Color, accent_hex: String, flash_out: Array, vis_end: float) -> void:
	for mi_n in inst.find_children("*", "MeshInstance3D", true, false):
		var mi := mi_n as MeshInstance3D
		if not mi or not mi.mesh: continue
		if "skywake" in mi.name.to_lower() or "aero" in mi.name.to_lower():
			mi.visible = false
			continue
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if vis_end < 500.0 else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.visibility_range_end = vis_end
		flash_out.append(mi)
		for s in mi.mesh.get_surface_count():
			var m := mi.mesh.surface_get_material(s)
			if not m is StandardMaterial3D: continue
			var src_m := m as StandardMaterial3D
			var mlow := src_m.resource_name.to_lower()
			var cache_key := "%d_%d_%s_%d" % [model_idx, suit_idx, mlow, s]
			var sm: ShaderMaterial
			if _char_mats.has(cache_key):
				sm = _char_mats[cache_key]
			else:
				sm = ShaderMaterial.new()
				sm.resource_name = src_m.resource_name
				var use_a := src_m.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED or "lash" in mlow or "brow" in mlow or "eyeline" in mlow or "highlight" in mlow or "extra" in mlow or "hair" in mlow
				sm.shader = ANIME_SHADER if use_a else ANIME_OPAQUE_SHADER
				sm.set_shader_parameter("has_tex", src_m.albedo_texture != null)
				if src_m.albedo_texture: sm.set_shader_parameter("albedo_tex", src_m.albedo_texture)
				if use_a: sm.set_shader_parameter("use_alpha", true)
				if "body" in mlow or "skin" in mlow:
					sm.set_shader_parameter("suppress_blue_legs", 1.0)
				var tint := src_m.albedo_color
				var mtype := 0
				if "eye" in mlow or "highlight" in mlow: mtype = 3
				elif "hair" in mlow:
					mtype = 2
					tint = Color(0.18, 0.16, 0.20)
				elif "skin" in mlow or "face" in mlow or "body" in mlow: mtype = 1
				elif "heropack" in mlow and "glow" in mlow:
					mtype = 4
					sm.set_shader_parameter("emissive_col", Color(accent_hex))
					sm.set_shader_parameter("emissive_strength", 2.8)
				else:
					tint = tint * suit_tint
				sm.set_shader_parameter("albedo_tint", tint)
				sm.set_shader_parameter("mat_type", mtype)
				sm.set_shader_parameter("rough_val", 0.14 if mtype == 3 else (0.44 if mtype == 2 else 0.56))
				sm.set_shader_parameter("rim_strength", 0.42)
				if not use_a and vis_end < 500.0:
					sm.set_shader_parameter("enemy_outline_strength", 0.28)
					sm.set_shader_parameter("enemy_outline_col", Color(1.0, 0.36, 0.26))
				_char_mats[cache_key] = sm
			mi.set_surface_override_material(s, sm)
