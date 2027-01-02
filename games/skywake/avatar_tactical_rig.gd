class_name AvatarTacticalRig
extends RefCounted
## Layer 3 Tactical Posture Pose Layer (Prone Crawling/Aiming, Q/E Lean Peek, Vaulting, 3P Reload/Cook)
## + Visible 3-Tier PUBG Armor/Backpack Mounting + 6-DOF Certified BR Firearm Mounting.
## Returns immediately when inactive -> ZERO pixel impact on Golden Baselines #01-#20!

const HELMET_GLB = preload("res://assets/props/tactical_helmet_pro.glb")
const VEST_GLB = preload("res://assets/props/tactical_vest_pro.glb")
const BACKPACK_GLB = preload("res://assets/props/tactical_backpack_pro.glb")

const BR_WEAPON_SCENES := {
	"ak47": preload("res://assets/weapons/ak47_tactical_pro.glb"),
	"m4a1": preload("res://assets/weapons/rifle_pulse.glb"),
	"mp9": preload("res://assets/weapons/mp9_smg_pro.glb"),
	"shotgun": preload("res://assets/weapons/scatter_cannon.glb"),
	"awp": preload("res://assets/weapons/lance_rail.glb"),
	"deagle": preload("res://assets/weapons/deagle_pro.glb"),
	"usp": preload("res://assets/weapons/pistol_sidearm_pro.glb"),
	"knife": preload("res://assets/weapons/tactical_knife_pro.glb"),
	"frag": preload("res://assets/props/frag_grenade_pro.glb"),
	"smoke": preload("res://assets/props/frag_grenade_pro.glb"),
	"flash": preload("res://assets/props/flashbang_pro.glb"),
	"molotov": preload("res://assets/props/molotov_bottle_pro.glb"),
	"c4": preload("res://assets/props/c4_charge_pro.glb"),
}

const TIER_SHELL_COLS := [
	Color(0.28, 0.34, 0.26), # Lv1 Olive tactical
	Color(0.18, 0.24, 0.32), # Lv2 Slate-Navy ballistic
	Color(0.13, 0.15, 0.18), # Lv3 Spetsnaz Charcoal + Gold trim
]
const TIER_ACCENT_COLS := [
	Color(0.46, 0.56, 0.44),
	Color(0.32, 0.80, 0.96),
	Color(0.94, 0.74, 0.24),
]

static var _tier_mats := {}

static func clear_caches() -> void:
	_tier_mats.clear()
	SkywakeCosmetics.clear_caches()


static func _get_tier_mat(key: String, col: Color, metal: float, rough: float) -> StandardMaterial3D:
	if _tier_mats.has(key):
		return _tier_mats[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.metallic = metal
	m.roughness = rough
	_tier_mats[key] = m
	return m


static func _ensure_gear_mounts(hero: Node3D) -> Dictionary:
	if hero.has_meta("_br_gear_mounts"):
		var cached: Dictionary = hero.get_meta("_br_gear_mounts")
		if is_instance_valid(cached.get("helmet_att", null)):
			return cached
	var skel: Skeleton3D = hero.pro_skel
	if not is_instance_valid(skel):
		return {}
	var head_bi := skel.find_bone("J_Bip_C_Head")
	var chest_bi := skel.find_bone("J_Bip_C_Chest")
	var uchest_bi := skel.find_bone("J_Bip_C_UpperChest")
	var out := {}
	if head_bi >= 0:
		var ha := BoneAttachment3D.new()
		ha.name = "BRHelmetAttach"
		ha.bone_idx = head_bi
		skel.add_child(ha)
		var h_inst := HELMET_GLB.instantiate() as Node3D
		h_inst.name = "TacticalHelmetPro"
		# Seat cleanly on anime head crown: encloses ear tufts completely while keeping eyes & bangs clear below raised visor!
		h_inst.position = Vector3(0.0, 0.048, 0.004)
		h_inst.scale = Vector3(1.04, 1.15, 1.05)
		h_inst.visible = false
		ha.add_child(h_inst)
		out["helmet_att"] = ha
		out["helmet"] = h_inst
	if chest_bi >= 0:
		var va := BoneAttachment3D.new()
		va.name = "BRVestAttach"
		va.bone_idx = chest_bi
		skel.add_child(va)
		var v_inst := VEST_GLB.instantiate() as Node3D
		v_inst.name = "TacticalVestPro"
		v_inst.position = Vector3(0.0, -0.055, 0.0)
		v_inst.scale = Vector3.ONE * 0.92
		v_inst.visible = false
		va.add_child(v_inst)
		out["vest_att"] = va
		out["vest"] = v_inst
	if uchest_bi >= 0:
		var ba := BoneAttachment3D.new()
		ba.name = "BRBackpackAttach"
		ba.bone_idx = uchest_bi
		skel.add_child(ba)
		var b_inst := BACKPACK_GLB.instantiate() as Node3D
		b_inst.name = "TacticalBackpackPro"
		# Flush behind upper back shoulder blades (+Z rear in skeleton bone space)
		b_inst.position = Vector3(0.0, -0.175, 0.120)
		b_inst.scale = Vector3.ONE * 0.88
		b_inst.visible = false
		ba.add_child(b_inst)
		out["backpack_att"] = ba
		out["backpack"] = b_inst
	hero.set_meta("_br_gear_mounts", out)
	return out


static func _tint_gear_tier(inst: Node3D, kind: String, tier: int) -> void:
	if not is_instance_valid(inst) or tier <= 0:
		return
	var ti := clampi(tier - 1, 0, 2)
	var shell_m := _get_tier_mat("%s_sh_%d" % [kind, ti], TIER_SHELL_COLS[ti], 0.34 if ti == 2 else 0.18, 0.48 if ti == 2 else 0.68)
	# Helmet top rail uses stealth ballistic gunmetal (never bright yellow stripe poking out top of black Altyn dome!)
	var acc_col: Color = Color(0.20, 0.24, 0.30) if kind == "helm" else TIER_ACCENT_COLS[ti]
	var acc_m := _get_tier_mat("%s_ac_%d" % [kind, ti], acc_col, 0.58 if kind == "helm" else 0.65, 0.38 if kind == "helm" else 0.32)
	for mn in inst.find_children("*", "MeshInstance3D", true, false):
		var mi := mn as MeshInstance3D
		if not mi or not mi.mesh: continue
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		for s in mi.mesh.get_surface_count():
			var sm := mi.mesh.surface_get_material(s)
			if not (sm is StandardMaterial3D): continue
			var sn := sm.resource_name.to_lower()
			if "shell" in sn or "cordura" in sn or "canvas" in sn:
				mi.set_surface_override_material(s, shell_m)
			elif "accent" in sn or "buckle" in sn:
				mi.set_surface_override_material(s, acc_m)


static func sync_visible_gear(hero: Node3D, helmet_tier: int, vest_tier: int, backpack_tier: int) -> void:
	if not is_instance_valid(hero):
		return
	if helmet_tier <= 0 and vest_tier <= 0 and backpack_tier <= 0:
		if hero.has_meta("_br_gear_mounts"):
			var cached: Dictionary = hero.get_meta("_br_gear_mounts")
			for k in ["helmet", "vest", "backpack"]:
				var n: Node3D = cached.get(k, null) as Node3D
				if is_instance_valid(n): n.visible = false
		return
	var m := _ensure_gear_mounts(hero)
	if m.is_empty():
		return
	var hn: Node3D = m.get("helmet", null) as Node3D
	if is_instance_valid(hn):
		hn.visible = helmet_tier > 0
		if helmet_tier > 0:
			var hsc: float = [0.95, 0.98, 1.01][clampi(helmet_tier - 1, 0, 2)]
			hn.scale = Vector3(1.04, 1.15, 1.05) * hsc
			_tint_gear_tier(hn, "helm", helmet_tier)
	var vn: Node3D = m.get("vest", null) as Node3D
	if is_instance_valid(vn):
		vn.visible = vest_tier > 0
		if vest_tier > 0:
			var vsc: float = [0.86, 0.89, 0.91][clampi(vest_tier - 1, 0, 2)]
			# Slimmer X-width keeps clavicle straps cleanly inside shoulders (zero armpit sleeve clipping while crawling!)
			vn.scale = Vector3(0.84, 0.95, 0.92) * vsc
			_tint_gear_tier(vn, "vest", vest_tier)
	var bn: Node3D = m.get("backpack", null) as Node3D
	if is_instance_valid(bn):
		bn.visible = backpack_tier > 0
		if backpack_tier > 0:
			bn.scale = Vector3.ONE * [0.74, 0.82, 0.90][clampi(backpack_tier - 1, 0, 2)]
			_tint_gear_tier(bn, "pack", backpack_tier)


static func _ensure_br_weapon_holder(hero: Node3D) -> Node3D:
	var h: Node3D = hero.get_node_or_null("BRTacticalWeaponHolder") as Node3D
	if not is_instance_valid(h):
		h = Node3D.new()
		h.name = "BRTacticalWeaponHolder"
		hero.add_child(h)
	return h


static func sync_br_weapon(hero: Node3D, wid: String, active: bool) -> void:
	if not is_instance_valid(hero):
		return
	hero.br_tactical_weapon = wid if active else ""
	var holder := _ensure_br_weapon_holder(hero)
	if not active or wid.is_empty():
		holder.visible = false
		if hero.hand: hero.hand.visible = true
		return
	holder.visible = true
	if hero.hand: hero.hand.visible = false # Hide legacy sci-fi open-world weapon cleanly while holding real BR firearm/bomb!
	var cur_id := String(holder.get_meta("wid", ""))
	var want_fin: int = int(hero.finish)
	if cur_id == wid and holder.get_child_count() > 0:
		if int(holder.get_meta("finish", 0)) != want_fin and wid not in ["frag", "smoke", "flash", "molotov", "c4"]:
			SkywakeCosmetics.apply_weapon_finish(holder, want_fin)
			holder.set_meta("finish", want_fin)
		return
	for c in holder.get_children():
		c.queue_free()
	var sc_res: PackedScene = BR_WEAPON_SCENES.get(wid, BR_WEAPON_SCENES["m4a1"])
	var inst := sc_res.instantiate() as Node3D
	inst.name = "BRWeapon_" + wid
	var w_scale := 0.82
	if wid in ["usp", "deagle"]: w_scale = 1.02
	elif wid == "mp9": w_scale = 0.88
	elif wid == "ak47": w_scale = 0.84
	elif wid == "shotgun": w_scale = 0.78
	elif wid == "knife": w_scale = 1.08
	elif wid in ["frag", "smoke", "flash", "molotov", "c4"]: w_scale = 1.42
	inst.scale = Vector3.ONE * w_scale
	if wid == "smoke":
		var smat := _get_tier_mat("smoke_can", Color("36b8cc"), 0.36, 0.38)
		for mn in inst.find_children("*", "MeshInstance3D", true, false):
			var mi := mn as MeshInstance3D
			if mi and mi.mesh:
				for s in mi.mesh.get_surface_count():
					var m := mi.mesh.surface_get_material(s)
					if m is StandardMaterial3D and ("olive" in m.resource_name.to_lower() or s == 0):
						mi.set_surface_override_material(s, smat)
	if wid not in ["frag", "smoke", "flash", "molotov", "c4"] and want_fin > 0:
		SkywakeCosmetics.apply_weapon_finish(inst, want_fin)
	holder.add_child(inst)
	if wid in ["awp", "ak47", "m4a1"]:
		_attach_prone_bipod(holder, wid)
	holder.set_meta("wid", wid)
	holder.set_meta("finish", want_fin)
	var sr_n := CoreSocketContract.find_socket(inst, CoreSocketContract.GRIP_R)
	var sl_n := CoreSocketContract.find_socket(inst, CoreSocketContract.GRIP_L)
	var sm_n := CoreSocketContract.find_socket(inst, CoreSocketContract.MUZZLE)
	if is_instance_valid(sr_n): holder.set_meta("sock_r", sr_n)
	elif holder.has_meta("sock_r"): holder.remove_meta("sock_r")
	if is_instance_valid(sl_n): holder.set_meta("sock_l", sl_n)
	elif holder.has_meta("sock_l"): holder.remove_meta("sock_l")
	if is_instance_valid(sm_n): holder.set_meta("sock_m", sm_n)
	elif holder.has_meta("sock_m"): holder.remove_meta("sock_m")


static func _attach_prone_bipod(holder: Node3D, wid: String) -> void:
	var bp := Node3D.new()
	bp.name = "BRProneBipod"
	bp.visible = false
	var z_mount := -0.52 if wid == "awp" else -0.34
	bp.position = Vector3(0.0, 0.018, z_mount)
	var m_gun := _get_tier_mat("bipod_steel", Color(0.14, 0.16, 0.19), 0.72, 0.36)
	var m_pad := _get_tier_mat("bipod_pad", Color(0.07, 0.08, 0.09), 0.10, 0.85)
	var yoke := MeshInstance3D.new()
	var ym := BoxMesh.new(); ym.size = Vector3(0.052, 0.036, 0.048)
	yoke.mesh = ym; yoke.material_override = m_gun
	bp.add_child(yoke)
	var leg_m := CylinderMesh.new()
	leg_m.top_radius = 0.011; leg_m.bottom_radius = 0.009; leg_m.height = 0.30; leg_m.radial_segments = 8
	var foot_m := CylinderMesh.new()
	foot_m.top_radius = 0.016; foot_m.bottom_radius = 0.022; foot_m.height = 0.022; foot_m.radial_segments = 8
	for side in [-1.0, 1.0]:
		var leg := MeshInstance3D.new()
		leg.mesh = leg_m; leg.material_override = m_gun
		leg.position = Vector3(side * 0.072, -0.14, 0.0)
		leg.rotation.z = side * 0.42
		bp.add_child(leg)
		var foot := MeshInstance3D.new()
		foot.mesh = foot_m; foot.material_override = m_pad
		foot.position = Vector3(side * 0.132, -0.275, 0.0)
		bp.add_child(foot)
	holder.add_child(bp)


static func get_br_muzzle_world(hero: Node3D) -> Vector3:
	var h: Node3D = hero.get_node_or_null("BRTacticalWeaponHolder") as Node3D
	if is_instance_valid(h) and h.visible:
		var sm: Node3D = (h.get_meta("sock_m") as Node3D) if h.has_meta("sock_m") else null
		if is_instance_valid(sm):
			return sm.global_position
		return h.global_position - h.global_basis.z * 0.45
	return hero.muzzle_global()


static func _set_bone_rel(skel: Skeleton3D, bi: int, euler: Vector3, weight: float) -> void:
	if bi < 0 or weight <= 0.002:
		return
	var rest_q := skel.get_bone_rest(bi).basis.orthonormalized().get_rotation_quaternion()
	var tgt_q := rest_q * Quaternion.from_euler(euler)
	if weight >= 0.995:
		skel.set_bone_pose_rotation(bi, tgt_q)
	else:
		skel.set_bone_pose_rotation(bi, skel.get_bone_pose_rotation(bi).slerp(tgt_q, weight))


static func apply_post_rig(hero: Node3D, dt: float, opts: Dictionary) -> void:
	## Runs at the very end of Windrunner.sync_pro_rig(). ZERO-OP when no tactical posture or BR firearm is active!
	var p_b: float = float(hero.prone_blend)
	var l_b: float = float(hero.lean_dir)
	var v_b: float = float(hero.vault_blend)
	var r_b: float = float(hero.reload_blend)
	var c_b: float = float(hero.cook_blend)
	var wid: String = String(hero.br_tactical_weapon)
	var has_br_w := not wid.is_empty()
	if p_b < 0.005 and absf(l_b) < 0.005 and v_b < 0.005 and r_b < 0.005 and c_b < 0.005 and not has_br_w:
		return

	var skel: Skeleton3D = hero.pro_skel
	if not is_instance_valid(skel):
		return
	var pb: Dictionary = hero.pro_bones
	var sk_xf: Transform3D = hero.pro_skel_xf
	var sk_scale: float = maxf(0.2, float(hero.pro_skel_scale))

	# Hide legacy flowing wind-scarf cleanly when prone or wearing tactical backpack (prevents floating ribbon above prone back!)
	if is_instance_valid(hero.scarf_mount):
		var pack_vis := false
		if hero.has_meta("_br_gear_mounts"):
			var gm: Dictionary = hero.get_meta("_br_gear_mounts")
			var bn_v: Node3D = gm.get("backpack", null) as Node3D
			pack_vis = is_instance_valid(bn_v) and bn_v.visible
		if p_b > 0.20 or pack_vis:
			hero.scarf_mount.visible = false

	# ── 1. Q/E Tactical Lean Peek (unmistakable 3P lateral shift + torso tilt + counter-level head) ──
	if absf(l_b) > 0.005 and p_b < 0.35 and v_b < 0.25:
		var lean_w := clampf(absf(l_b), 0.0, 1.0)
		var ls := signf(l_b)
		var l_hips_bi: int = pb.get("hips", -1)
		if l_hips_bi >= 0:
			var lh_rest: Vector3 = skel.get_bone_rest(l_hips_bi).origin
			var sk_lb: Basis = hero.pro_skel_basis
			var lat_w := Vector3(ls * 0.145 * lean_w, -0.03 * lean_w, 0.0) / sk_scale
			skel.set_bone_pose_position(l_hips_bi, skel.get_bone_pose_position(l_hips_bi).lerp(lh_rest + sk_lb.transposed() * lat_w, lean_w))
		for pair in [["hips", -0.14], ["spine", -0.22], ["mid_chest", -0.24], ["chest", -0.22], ["head", 0.56]]:
			if pb.has(pair[0]):
				var bi: int = pb[pair[0]]
				var dq := Quaternion.from_euler(Vector3(0.0, 0.0, ls * float(pair[1]) * lean_w))
				skel.set_bone_pose_rotation(bi, skel.get_bone_pose_rotation(bi) * dq)

	# ── 2. Obstacle Vaulting Hurdle Pose (tucked knees + vault hand plant) ──
	if v_b > 0.01:
		var hips_bi: int = pb.get("hips", -1)
		if hips_bi >= 0:
			var h_rest: Vector3 = skel.get_bone_rest(hips_bi).origin
			skel.set_bone_pose_position(hips_bi, skel.get_bone_pose_position(hips_bi).lerp(h_rest + Vector3(0.0, 0.14 / sk_scale, 0.0), v_b))
		_set_bone_rel(skel, pb.get("hips", -1), Vector3(-0.48, 0.16, 0.0), v_b)
		_set_bone_rel(skel, pb.get("chest", -1), Vector3(-0.22, -0.14, 0.0), v_b)
		_set_bone_rel(skel, pb.get("legL", -1), Vector3(1.18, 0.0, -0.16), v_b)
		_set_bone_rel(skel, pb.get("kneeL", -1), Vector3(-1.45, 0.0, 0.0), v_b)
		_set_bone_rel(skel, pb.get("legR", -1), Vector3(0.55, 0.0, 0.18), v_b)
		_set_bone_rel(skel, pb.get("kneeR", -1), Vector3(-0.92, 0.0, 0.0), v_b)
		_set_bone_rel(skel, pb.get("armL", -1), Vector3(0.92, 0.0, -0.25), v_b)
		_set_bone_rel(skel, pb.get("elbowL", -1), Vector3(0.35, 0.0, 0.0), v_b)

	# ── 3. PUBG Prone / 匍匐前进 (Full Horizontal Grounded Low-Crawl + Bipod Aiming!) ──
	if p_b > 0.005:
		var crawl_v := clampf(float(hero.pace) / 1.8, 0.0, 1.0)
		var ph: float = float(hero.prone_phase)
		var cyc := sin(ph) * crawl_v
		var cyc2 := cos(ph) * crawl_v
		var hips_bi: int = pb.get("hips", -1)
		if hips_bi >= 0:
			var h_rest: Vector3 = skel.get_bone_rest(hips_bi).origin
			# Drop pelvis flush to ground height (~0.165m world Y -> abdomen & thighs rest cleanly on grass/asphalt!)
			var hip_off_w := Vector3(0.045 * cyc, 0.165 - 0.978, 0.14) / sk_scale
			var sk_b: Basis = hero.pro_skel_basis
			var prone_hip_p: Vector3 = h_rest + sk_b.transposed() * hip_off_w
			skel.set_bone_pose_position(hips_bi, skel.get_bone_pose_position(hips_bi).lerp(prone_hip_p, p_b))
		var aim_arch := 0.10 if has_br_w else 0.0
		var p_pitch := -1.48 + float(hero.prone_pitch)
		var p_roll := float(hero.prone_roll) + 0.12 * cyc
		var b_hips := Basis.from_euler(Vector3(p_pitch, 0.16 * cyc, p_roll))
		var b_spine := b_hips * Basis.from_euler(Vector3(0.28 + aim_arch * 0.4, -0.10 * cyc, 0.0))
		var b_mid := b_spine * Basis.from_euler(Vector3(0.28 + aim_arch * 0.4, -0.10 * cyc, 0.0))
		var b_chest := b_mid * Basis.from_euler(Vector3(0.26 + aim_arch * 0.4, -0.12 * cyc, 0.0))
		var b_neck := b_chest * Basis.from_euler(Vector3(0.32, 0.0, 0.0))
		var b_head := b_neck * Basis.from_euler(Vector3(0.28 + float(hero.aim_pitch) * 0.30, 0.0, 0.0))
		var sk_hips: Basis = hero._to_skel_basis(b_hips)
		var sk_spine: Basis = hero._to_skel_basis(b_spine)
		var sk_mid: Basis = hero._to_skel_basis(b_mid)
		var sk_chest: Basis = hero._to_skel_basis(b_chest)
		var sk_neck: Basis = hero._to_skel_basis(b_neck)
		var sk_head: Basis = hero._to_skel_basis(b_head)
		hero._blend_bone("hips", sk_hips, Basis.IDENTITY, 1.0 - p_b)
		hero._blend_bone("spine", sk_spine, sk_hips, 1.0 - p_b)
		if pb.has("mid_chest"):
			hero._blend_bone("mid_chest", sk_mid, sk_spine, 1.0 - p_b)
			hero._blend_bone("chest", sk_chest, sk_mid, 1.0 - p_b)
		else:
			hero._blend_bone("chest", sk_chest, sk_spine, 1.0 - p_b)
		hero._blend_bone("neck", sk_neck, sk_chest, 1.0 - p_b)
		hero._blend_bone("head", sk_head, sk_neck, 1.0 - p_b)

		# Active alternating frog-leg military low-crawl push (unmistakable hip abduction + knee draw!)
		for si in 2:
			var side_tag := "L" if si == 0 else "R"
			var s_sign := -1.0 if si == 0 else 1.0
			var k_drive := clampf((-cyc if si == 0 else cyc) * 0.5 + 0.5, 0.0, 1.0) * crawl_v
			var b_leg := b_hips * Basis.from_euler(Vector3(0.10 + 0.78 * k_drive, s_sign * (0.16 + 0.34 * k_drive), s_sign * (0.14 + 0.52 * k_drive)))
			var b_knee := b_leg * Basis.from_euler(Vector3(-0.18 - 1.08 * k_drive, 0.0, 0.0))
			var b_foot := b_knee * Basis.from_euler(Vector3(-0.52, 0.0, 0.0))
			var sk_leg: Basis = hero._to_skel_basis(b_leg)
			var sk_knee: Basis = hero._to_skel_basis(b_knee)
			var sk_foot: Basis = hero._to_skel_basis(b_foot)
			hero._blend_bone("leg" + side_tag, sk_leg, sk_hips, 1.0 - p_b)
			hero._blend_bone("knee" + side_tag, sk_knee, sk_leg, 1.0 - p_b)
			hero._blend_bone("foot" + side_tag, sk_foot, sk_knee, 1.0 - p_b)

		# Prone military low-crawl arms: always grounded forearm support when not aiming (smooth crawl_v -> stationary brace, ZERO 1-frame snap!)
		if float(hero.ready_pose) < 0.25 and not has_br_w:
			skel.force_update_all_bone_transforms()
			for si in 2:
				var s_sign := -1.0 if si == 0 else 1.0
				var a_adv := (cyc if si == 0 else -cyc)
				var a_lift := maxf(0.0, (cyc2 if si == 0 else -cyc2)) * 0.055
				var tgt := Vector3(s_sign * (0.29 + 0.03 * a_adv), 0.125 + a_lift, -0.36 - 0.18 * a_adv)
				var pole := Vector3(s_sign * 0.98, 0.02, 0.12)
				hero._solve_pro_arm_ik(si, tgt, pole, p_b, 0.0)
				CoreSocketArmIK.curl_fingers(skel, si == 1, 0.08, hero.pro_fingers[si], false, false)

		# Fold skirt FLAT along thighs while prone (positive X folds back hem DOWN onto thighs, negative Z pulls flare inward -> ZERO hump/backpack clip!)
		for sb in hero.pro_skirt_bones:
			var bi: int = int(sb.idx)
			var rq: Quaternion = sb.rest
			var ztype: String = String(sb.zone)
			var s_s: float = float(sb.side)
			var is_rt: bool = bool(sb.get("is_root", true))
			var lift_e := Vector3.ZERO
			if ztype == "back":
				lift_e = Vector3(0.42 if is_rt else 0.22, 0.0, -s_s * (0.14 if is_rt else 0.06))
			elif ztype == "front":
				lift_e = Vector3(-0.34 if is_rt else -0.18, 0.0, -s_s * (0.10 if is_rt else 0.04))
			else:
				lift_e = Vector3(0.18 if is_rt else 0.08, 0.0, -s_s * (0.34 if is_rt else 0.16))
			skel.set_bone_pose_rotation(bi, skel.get_bone_pose_rotation(bi).slerp(rq * Quaternion.from_euler(lift_e), p_b))

	skel.force_update_all_bone_transforms()

	# ── 4b. Re-anchor Open-World hand/weapon after Q/E Lean or Vault so weapons stay 0mm locked to hands! ──
	if not has_br_w and (absf(l_b) > 0.005 or v_b > 0.01) and is_instance_valid(hero.hand) and hero.hand.visible:
		var w_mode_ow := String(opts.get("weapon_mode", "blade"))
		if w_mode_ow == "rifle" and opts.has("gun_anchor") and pb.has("chest"):
			var ga: Dictionary = opts["gun_anchor"]
			var ch_xf: Transform3D = hero.pro_bone_local_xf("chest")
			var g_pos := ch_xf.origin + Vector3(0.0, 0.12, 0.0) + Vector3(ga.offset) + Vector3(l_b * 0.06, 0.0, 0.0)
			var g_rot := Vector3(ga.rot) + Vector3(0.0, 0.0, -l_b * 0.28)
			var g_xf := Transform3D(Basis.from_euler(g_rot), g_pos)
			hero.hand.transform = g_xf
			var ik_w := float(ga.get("weight", 1.0))
			if ik_w > 0.05:
				if ga.has("grip_r_xf") and ga.has("grip_l_xf"):
					CoreSocketArmIK.solve_arm_to_socket(skel, sk_xf, true, g_xf * (ga.grip_r_xf as Transform3D), ga.pole_r, ik_w, 0.058, float(ga.roll_r), true, hero.pro_ik_bones[1])
					CoreSocketArmIK.solve_arm_to_socket(skel, sk_xf, false, g_xf * (ga.grip_l_xf as Transform3D), ga.pole_l, ik_w, 0.058, float(ga.roll_l), true, hero.pro_ik_bones[0])
				else:
					hero._solve_pro_arm_ik(1, g_xf * Vector3(ga.grip_r), ga.pole_r, ik_w, float(ga.roll_r))
					hero._solve_pro_arm_ik(0, g_xf * Vector3(ga.grip_l), ga.pole_l, ik_w, float(ga.roll_l))
				skel.force_update_all_bone_transforms()
		elif w_mode_ow == "bow" and pb.has("handL"):
			var hl_xf: Transform3D = hero.pro_bone_local_xf("handL")
			var b_off := Basis.from_euler(opts.get("weapon_local_rot", Vector3.ZERO))
			hero.hand.transform = Transform3D((hl_xf.basis * b_off).orthonormalized(), hl_xf.origin + hl_xf.basis * Vector3(-0.04, -0.02, -0.01))
		elif w_mode_ow == "bell" and pb.has("handR"):
			var hr_b: Transform3D = hero.pro_bone_local_xf("handR")
			hero.hand.transform = Transform3D(Basis.IDENTITY, hr_b.origin + hr_b.basis * Vector3(0.056, -0.014, 0.0) + Vector3(0.002, -0.088, -0.008))
		elif w_mode_ow == "orbit" and pb.has("handR"):
			var hr_o: Transform3D = hero.pro_bone_local_xf("handR")
			hero.hand.transform = Transform3D(Basis.IDENTITY, hr_o.origin + hr_o.basis * Vector3(0.065, -0.010, 0.0) + Vector3(0.14, 0.14, -0.34))
		elif pb.has("handR"):
			var hr_k: Transform3D = hero.pro_bone_local_xf("handR")
			var k_off := Basis.from_euler(opts.get("weapon_local_rot", Vector3.ZERO))
			hero.hand.transform = Transform3D((hr_k.basis * k_off).orthonormalized(), hr_k.origin + hr_k.basis * Vector3(0.055, -0.016, -0.008))
		for fi in 2:
			var fst := hero.elbows[fi].get_node_or_null("Fist") as Node3D
			if fst and fst.visible and pb.has("handL" if fi == 0 else "handR"):
				var hfx: Transform3D = hero.pro_bone_local_xf("handL" if fi == 0 else "handR")
				var f_b := hfx.basis * (Basis.from_euler(Vector3(0.0, 0.0, PI * 0.5)) if fi == 1 else Basis.from_euler(Vector3(0.0, 0.0, -PI * 0.5)))
				var fxf := Transform3D(f_b.orthonormalized(), hfx.origin + hfx.basis * Vector3((0.068 if fi == 1 else -0.068), 0.008, 0.006))
				if hero.is_inside_tree():
					fst.global_transform = hero.global_transform * fxf

	# ── 4. Real BR 6-DOF Firearm / Bomb Mounting & Arm IK (Works in Stand, Crouch, Lean AND Prone!) ──
	if has_br_w:
		var holder := _ensure_br_weapon_holder(hero)
		var is_lf: bool = (int(hero.runner) == 0)
		var is_pistol := wid in ["usp", "deagle"]
		var is_knife := wid == "knife"
		var is_bomb := wid in ["frag", "smoke", "flash", "molotov", "c4"]
		var palm_off := 0.056 if is_lf else 0.068
		var sh_l_bi: int = pb.get("armL", -1)
		var sh_r_bi: int = pb.get("armR", -1)
		var chest_bi: int = pb.get("chest", -1)
		var sh_mid := Vector3(0.0, 1.28, 0.0)
		if sh_l_bi >= 0 and sh_r_bi >= 0:
			sh_mid = ((sk_xf * skel.get_bone_global_pose(sh_l_bi)).origin + (sk_xf * skel.get_bone_global_pose(sh_r_bi)).origin) * 0.5
		elif chest_bi >= 0:
			sh_mid = (sk_xf * skel.get_bone_global_pose(chest_bi)).origin
		var sh_rest := Vector3(0.0, 1.275, -0.025)
		if sh_l_bi >= 0 and sh_r_bi >= 0:
			sh_rest = ((sk_xf * skel.get_bone_global_rest(sh_l_bi)).origin + (sk_xf * skel.get_bone_global_rest(sh_r_bi)).origin) * 0.5

		# Certified shoulder pocket relative to live shoulder midpoint (<= 20mm IK across Stand, Crouch, Lean, Prone!)
		var rel_p := Vector3(0.082, -0.042, -0.115) if is_lf else Vector3(0.092, -0.065, -0.125)
		if is_pistol:
			rel_p = Vector3(0.085, -0.045, -0.355)
		elif is_knife:
			rel_p = Vector3(0.185, -0.125, -0.265)
		elif is_bomb:
			# Raise grenade clearly out to right shoulder/overhead during cook so it is unmistakably readable from 3P rear & front!
			rel_p = Vector3(0.285, -0.02 + c_b * 0.18, -0.21 + c_b * 0.05)
		var aim_pitch_w := float(hero.aim_pitch) * lerpf(0.35, 0.85, float(hero.ready_pose))
		var rec_kick := float(hero.recoil)
		var prone_x_adj := (0.036 if not is_pistol and not is_knife and not is_bomb else 0.0) * p_b
		var prone_z_adj := (0.065 if is_pistol else -0.046) * p_b
		var prone_y_adj := (0.035 if is_pistol else -0.022) * p_b
		var w_pos := sh_mid + Vector3(rel_p.x + prone_x_adj + l_b * 0.12, rel_p.y + prone_y_adj, rel_p.z + rec_kick * 0.032 + prone_z_adj)
		var w_rot := Vector3(aim_pitch_w + rec_kick * 0.14, deg_to_rad(4.0 if not is_knife else -12.0), -l_b * 0.32)
		if is_bomb and c_b > 0.05:
			w_rot.x += 0.35 * c_b
		holder.position = w_pos
		holder.basis = Basis.from_euler(w_rot)
		# Deploy grounded tactical bipod under prone rifle/sniper forend so barrel rests cleanly on ground!
		var bp_node: Node3D = holder.get_node_or_null("BRProneBipod") as Node3D
		if is_instance_valid(bp_node):
			var show_bp := p_b > 0.55 and not is_pistol and not is_knife and not is_bomb
			bp_node.visible = show_bp
			if show_bp:
				var leg_h := clampf(w_pos.y + 0.016, 0.16, 0.44)
				bp_node.scale = Vector3(1.0, leg_h / 0.28, 1.0)

		var sock_r: Node3D = (holder.get_meta("sock_r") as Node3D) if holder.has_meta("sock_r") else null
		var sock_l: Node3D = (holder.get_meta("sock_l") as Node3D) if holder.has_meta("sock_l") else null
		var root_inv := hero.global_transform.affine_inverse()
		var pole_r := Vector3(0.65, -0.72, 0.35) if p_b < 0.4 else Vector3(0.85, -0.35, -0.15)
		var pole_l := Vector3(-0.42, -0.88, 0.42) if p_b < 0.4 else Vector3(-0.85, -0.35, -0.15)
		if is_instance_valid(sock_r):
			var sr_xf := root_inv * sock_r.global_transform
			CoreSocketArmIK.solve_arm_to_socket(skel, sk_xf, true, sr_xf, pole_r, 1.0, palm_off, 0.0, true, hero.pro_ik_bones[1])
			CoreSocketArmIK.curl_fingers(skel, true, 0.90, hero.pro_fingers[1], false, not is_knife and not is_bomb)
		if r_b > 0.05 and not is_knife and not is_bomb:
			# 3P Reload animation: left hand dips to mag pouch -> inserts mag -> racks charging handle!
			var mag_tgt: Vector3
			if r_b < 0.42:
				mag_tgt = sh_mid + Vector3(-0.14, -0.26, -0.14) # Reach belt pouch
			elif r_b < 0.78:
				mag_tgt = w_pos + Vector3(0.0, -0.09, -0.12) # Insert magazine into magwell
			else:
				mag_tgt = w_pos + Vector3(-0.04, 0.03, -0.08) # Rack bolt / slide
			hero._solve_pro_arm_ik(0, mag_tgt, pole_l, 1.0, 0.0)
			CoreSocketArmIK.curl_fingers(skel, false, 0.92, hero.pro_fingers[0], false, false, false, true)
		elif is_instance_valid(sock_l) and not is_knife and not is_bomb:
			var sl_xf := root_inv * sock_l.global_transform
			CoreSocketArmIK.solve_arm_to_socket(skel, sk_xf, false, sl_xf, pole_l, 1.0, palm_off, 0.0, true, hero.pro_ik_bones[0])
			CoreSocketArmIK.curl_fingers(skel, false, 0.92, hero.pro_fingers[0], true, false)
		elif is_bomb and c_b > 0.05:
			# Left hand points forward along throw trajectory while right hand cooks grenade!
			hero._solve_pro_arm_ik(0, sh_mid + Vector3(-0.18, 0.06, -0.44), Vector3(-0.65, -0.55, 0.25), c_b, 0.0)
		skel.force_update_all_bone_transforms()
