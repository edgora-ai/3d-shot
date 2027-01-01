class_name CSViewmodel
extends Node3D
## Layer 3 True First-Person Skeletal 6-DOF Weapon Viewmodel Rig for CS 5v5 Defusal.
## Uses symmetric athletic production arms & sculpted 5-finger gloved hands (fp_arms_rig_pro.glb)
## with real intermediate Forearm-Twist bones (J_Bip_R/L_LowerArmTwist) that split wrist roll 65/35
## to eliminate linear-blend skinning candy-wrapper wrist pinching completely!

const FP_ARMS_SHADER = preload("res://shaders/fp_tactical_arm.gdshader")
const FP_ARMS_RIG_GLB = preload("res://assets/weapons/fp_arms_rig_pro.glb")
const TEX_WALNUT_DIFF = preload("res://assets/world/coastal_cafe_teak_diff.jpg")
const TEX_WALNUT_NOR = preload("res://assets/world/coastal_cafe_teak_nor.jpg")
const TEX_FABRIC_DIFF = preload("res://assets/arch/concrete_diff.jpg")
const TEX_FABRIC_NOR = preload("res://assets/arch/concrete_nor.jpg")
const WEAPON_GLBS := {
	"knife": preload("res://assets/weapons/tactical_knife_pro.glb"),
	"usp": preload("res://assets/weapons/pistol_sidearm_pro.glb"),
	"glock": preload("res://assets/weapons/pistol_sidearm_pro.glb"),
	"deagle": preload("res://assets/weapons/deagle_pro.glb"),
	"mp9": preload("res://assets/weapons/mp9_smg_pro.glb"),
	"famas": preload("res://assets/weapons/rifle_pulse.glb"),
	"galil": preload("res://assets/weapons/ak47_tactical_pro.glb"),
	"m4a1": preload("res://assets/weapons/rifle_pulse.glb"),
	"ak47": preload("res://assets/weapons/ak47_tactical_pro.glb"),
	"awp": preload("res://assets/weapons/lance_rail.glb"),
	"c4": preload("res://assets/props/c4_charge_pro.glb"),
	"he": preload("res://assets/props/frag_grenade_pro.glb"),
	"flash": preload("res://assets/props/frag_grenade_pro.glb"),
	"smoke": preload("res://assets/props/frag_grenade_pro.glb"),
	"molo": preload("res://assets/props/frag_grenade_pro.glb"),
}

const FP_OFFSETS := {
	"knife":  {"pos": Vector3(0.165, -0.152, -0.325), "rot": Vector3(16.0, 32.0, 16.0),  "w_scale": 1.08, "two_hand": false, "pistol": false, "melee": true,  "arms_pos": Vector3(0.04, -1.72, 0.08), "arms_yaw": 0.0},
	"usp":    {"pos": Vector3(0.130, -0.118, -0.340), "rot": Vector3(3.0, -10.5, -2.0),  "w_scale": 1.04, "two_hand": true,  "pistol": true,  "melee": false, "arms_pos": Vector3(0.04, -1.72, 0.05), "arms_yaw": -16.0},
	"glock":  {"pos": Vector3(0.130, -0.118, -0.340), "rot": Vector3(3.0, -10.5, -2.0),  "w_scale": 1.04, "two_hand": true,  "pistol": true,  "melee": false, "arms_pos": Vector3(0.04, -1.72, 0.05), "arms_yaw": -16.0},
	"deagle": {"pos": Vector3(0.128, -0.120, -0.344), "rot": Vector3(3.0, -10.5, -2.0),  "w_scale": 1.02, "two_hand": true,  "pistol": true,  "melee": false, "arms_pos": Vector3(0.04, -1.72, 0.05), "arms_yaw": -16.0},
	"mp9":    {"pos": Vector3(0.156, -0.118, -0.305), "rot": Vector3(1.5, -5.0, 0.0),    "w_scale": 0.88, "two_hand": true,  "pistol": false, "melee": false, "arms_pos": Vector3(0.04, -1.73, 0.04), "arms_yaw": -18.0},
	"famas":  {"pos": Vector3(0.168, -0.104, -0.258), "rot": Vector3(1.5, -4.5, -1.5),   "w_scale": 0.82, "two_hand": true,  "pistol": false, "melee": false, "arms_pos": Vector3(0.05, -1.74, 0.05), "arms_yaw": -18.0},
	"galil":  {"pos": Vector3(0.172, -0.100, -0.264), "rot": Vector3(2.0, -4.5, -1.5),   "w_scale": 0.82, "two_hand": true,  "pistol": false, "melee": false, "arms_pos": Vector3(0.05, -1.74, 0.05), "arms_yaw": -18.0},
	"m4a1":   {"pos": Vector3(0.168, -0.104, -0.258), "rot": Vector3(1.5, -4.5, -1.5),   "w_scale": 0.82, "two_hand": true,  "pistol": false, "melee": false, "arms_pos": Vector3(0.05, -1.74, 0.05), "arms_yaw": -18.0},
	"ak47":   {"pos": Vector3(0.172, -0.100, -0.264), "rot": Vector3(2.0, -4.5, -1.5),   "w_scale": 0.82, "two_hand": true,  "pistol": false, "melee": false, "arms_pos": Vector3(0.05, -1.74, 0.05), "arms_yaw": -18.0},
	"awp":    {"pos": Vector3(0.148, -0.100, -0.276), "rot": Vector3(0.5, -5.5, 0.0),    "w_scale": 0.72, "two_hand": true,  "pistol": false, "melee": false, "arms_pos": Vector3(0.04, -1.72, 0.00), "arms_yaw": -16.0},
	"c4":     {"pos": Vector3(0.000, -0.178, -0.345), "rot": Vector3(42.0, 0.0, 0.0),    "w_scale": 0.80, "two_hand": true,  "pistol": false, "melee": false, "arms_pos": Vector3(0.00, -1.70, 0.06), "arms_yaw": 0.0},
	"he":     {"pos": Vector3(0.150, -0.155, -0.305), "rot": Vector3(6.0, -10.0, 0.0),   "w_scale": 1.12, "two_hand": false, "pistol": false, "melee": false, "arms_pos": Vector3(0.04, -1.70, 0.07), "arms_yaw": 0.0},
	"flash":  {"pos": Vector3(0.150, -0.155, -0.305), "rot": Vector3(6.0, -10.0, 0.0),   "w_scale": 1.12, "two_hand": false, "pistol": false, "melee": false, "arms_pos": Vector3(0.04, -1.70, 0.07), "arms_yaw": 0.0},
	"smoke":  {"pos": Vector3(0.150, -0.155, -0.305), "rot": Vector3(6.0, -10.0, 0.0),   "w_scale": 1.12, "two_hand": false, "pistol": false, "melee": false, "arms_pos": Vector3(0.04, -1.70, 0.07), "arms_yaw": 0.0},
	"molo":   {"pos": Vector3(0.150, -0.155, -0.305), "rot": Vector3(6.0, -10.0, 0.0),   "w_scale": 1.12, "two_hand": false, "pistol": false, "melee": false, "arms_pos": Vector3(0.04, -1.70, 0.07), "arms_yaw": 0.0},
}

var _pivot := Node3D.new()
var _arms_holder := Node3D.new()
var _weapon_holder := Node3D.new()
var _arms_inst: Node3D
var _skel: Skeleton3D
var _bones_r := {}
var _bones_l := {}
var _twist_r := -1
var _twist_l := -1
var _sock_r: Node3D
var _sock_l: Node3D
var _muzzle_flash: Node3D
var _muzzle_light: OmniLight3D
var _vm_fill_light: OmniLight3D
var _cur_id := ""
var _cur_cfg := {}
var _recoil_z := 0.0
var _recoil_pitch := 0.0
var _recoil_roll := 0.0
var _equip_t := 0.0
var _equip_dur := 0.14
var _bob_phase := 0.0
var _flash_t := 0.0
var _slash_t := 0.0
var _slash_heavy := false
var _throw_t := 0.0
var _nade_primed := false
var _inspect_t := 0.0
const INSPECT_DUR := 2.35
var _land_dip := 0.0
var _strafe_roll := 0.0
var _sprint_cant := 0.0
var _sway := Vector2.ZERO
var _is_ct := true
var _classic_pbr := false
var weapon_finish := 0
var finish_applier: Callable = Callable()
var last_err_r := 0.0
var last_err_l := 0.0

static var _arm_mat_ct: ShaderMaterial
static var _arm_mat_t: ShaderMaterial
static var _arm_mat_t_pbr: ShaderMaterial
static var _arm_mat_ct_pbr: ShaderMaterial
static var _flash_core_mat: StandardMaterial3D
static var _flash_spike_mat: StandardMaterial3D
static var _nade_tints: Dictionary = {}
static var _pbr_wep_mats: Dictionary = {}

static func clear_caches() -> void:
	_arm_mat_ct = null
	_arm_mat_t = null
	_arm_mat_t_pbr = null
	_arm_mat_ct_pbr = null
	_flash_core_mat = null
	_flash_spike_mat = null
	_nade_tints.clear()
	_pbr_wep_mats.clear()


func _ready() -> void:
	add_child(_pivot)
	_arms_holder.position = Vector3(0.05, -1.74, 0.05)
	_arms_holder.scale = Vector3.ONE * 1.12
	_pivot.add_child(_arms_holder)
	_pivot.add_child(_weapon_holder)
	_ensure_mats()
	_build_arms_rig()
	_build_muzzle_flash()


func _ensure_mats() -> void:
	if _arm_mat_ct == null:
		# Unified high-craft PBR CT slate-navy ripstop jacket + subtle steel-cyan cuff (consistent across ALL 4 maps!)
		_arm_mat_ct = ShaderMaterial.new()
		_arm_mat_ct.shader = FP_ARMS_SHADER
		_arm_mat_ct.set_shader_parameter("tex_fabric_diff", TEX_FABRIC_DIFF)
		_arm_mat_ct.set_shader_parameter("tex_fabric_nor", TEX_FABRIC_NOR)
		_arm_mat_ct.set_shader_parameter("sleeve_col", Color(0.14, 0.21, 0.30))
		_arm_mat_ct.set_shader_parameter("cuff_col", Color(0.20, 0.44, 0.58))
		_arm_mat_ct.set_shader_parameter("glove_col", Color(0.135, 0.142, 0.156))
		_arm_mat_ct.set_shader_parameter("cuff_emit", 0.04)
	if _arm_mat_t == null:
		# Unified high-craft PBR T charcoal-slate ripstop jacket + crimson ribbed cuff (rich woven fabric grain!)
		_arm_mat_t = ShaderMaterial.new()
		_arm_mat_t.shader = FP_ARMS_SHADER
		_arm_mat_t.set_shader_parameter("tex_fabric_diff", TEX_FABRIC_DIFF)
		_arm_mat_t.set_shader_parameter("tex_fabric_nor", TEX_FABRIC_NOR)
		_arm_mat_t.set_shader_parameter("sleeve_col", Color(0.115, 0.118, 0.130))
		_arm_mat_t.set_shader_parameter("cuff_col", Color(0.68, 0.10, 0.11))
		_arm_mat_t.set_shader_parameter("glove_col", Color(0.118, 0.124, 0.136))
		_arm_mat_t.set_shader_parameter("cuff_emit", 0.02)
	_arm_mat_t_pbr = _arm_mat_t
	_arm_mat_ct_pbr = _arm_mat_ct
	if _flash_core_mat == null:
		_flash_core_mat = StandardMaterial3D.new()
		_flash_core_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_flash_core_mat.albedo_color = Color(1.0, 0.96, 0.78)
	if _flash_spike_mat == null:
		_flash_spike_mat = StandardMaterial3D.new()
		_flash_spike_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_flash_spike_mat.albedo_color = Color(1.0, 0.68, 0.22, 0.90)
		_flash_spike_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	if _nade_tints.is_empty():
		for pair in [["flash", Color("dbe7f2")], ["smoke", Color("466b7a")], ["molo", Color("d85a1c")]]:
			var nm := StandardMaterial3D.new()
			nm.albedo_color = pair[1]; nm.metallic = 0.28; nm.roughness = 0.42
			_nade_tints[pair[0]] = nm


func _build_arms_rig() -> void:
	_arms_inst = FP_ARMS_RIG_GLB.instantiate() as Node3D
	_arms_inst.name = "FPTacticalArmsRig"
	_arms_holder.add_child(_arms_inst)
	var skels := _arms_inst.find_children("*", "Skeleton3D", true, false)
	if not skels.is_empty():
		_skel = skels[0] as Skeleton3D
		_bones_r = CoreSocketArmIK.resolve_arm_bones(_skel, true)
		_bones_l = CoreSocketArmIK.resolve_arm_bones(_skel, false)
		_twist_r = _skel.find_bone("J_Bip_R_LowerArmTwist")
		_twist_l = _skel.find_bone("J_Bip_L_LowerArmTwist")
	_apply_arm_team_tint()


func set_classic_pbr(enabled: bool) -> void:
	if _classic_pbr == enabled:
		return
	_classic_pbr = enabled
	_apply_arm_team_tint()


func _apply_arm_team_tint() -> void:
	if not is_instance_valid(_arms_inst):
		return
	var sm: ShaderMaterial
	if _classic_pbr:
		sm = _arm_mat_ct_pbr if _is_ct else _arm_mat_t_pbr
	else:
		sm = _arm_mat_ct if _is_ct else _arm_mat_t
	for mn in _arms_inst.find_children("*", "MeshInstance3D", true, false):
		var mi := mn as MeshInstance3D
		if not mi or not mi.mesh: continue
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.extra_cull_margin = 4.0
		mi.material_override = sm


func _build_muzzle_flash() -> void:
	## Anisotropic 4-spike + forward-jet FP muzzle flash (replaces primitive yellow sphere!)
	_muzzle_flash = Node3D.new()
	_muzzle_flash.name = "FPMuzzleFlashStar"
	var bm := BoxMesh.new()
	bm.size = Vector3(0.014, 0.014, 0.14)
	var core := MeshInstance3D.new()
	core.mesh = bm
	core.material_override = _flash_core_mat
	core.position = Vector3(0.0, 0.0, -0.07)
	core.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_muzzle_flash.add_child(core)
	var sp_bm := BoxMesh.new()
	sp_bm.size = Vector3(0.085, 0.014, 0.025)
	for ang_deg in [20.0, 110.0, 200.0, 290.0]:
		var sp := MeshInstance3D.new()
		sp.mesh = sp_bm
		sp.material_override = _flash_spike_mat
		sp.rotation_degrees = Vector3(0.0, 0.0, ang_deg)
		sp.position = Vector3(cos(deg_to_rad(ang_deg)) * 0.032, sin(deg_to_rad(ang_deg)) * 0.032, -0.025)
		sp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_muzzle_flash.add_child(sp)
	_muzzle_flash.visible = false
	_pivot.add_child(_muzzle_flash)
	_muzzle_light = OmniLight3D.new()
	_muzzle_light.light_color = Color(1.0, 0.84, 0.48)
	_muzzle_light.light_energy = 2.6
	_muzzle_light.omni_range = 4.5
	_muzzle_light.distance_fade_enabled = true
	_muzzle_light.distance_fade_begin = 6.0
	_muzzle_light.distance_fade_length = 4.0
	_muzzle_light.visible = false
	_pivot.add_child(_muzzle_light)
	# Gentle warm-neutral rim-fill near forward receiver (never blasts blue light onto hands or left handguard rail!)
	_vm_fill_light = OmniLight3D.new()
	_vm_fill_light.position = Vector3(0.08, 0.18, -0.52)
	_vm_fill_light.light_color = Color(1.0, 0.97, 0.92)
	_vm_fill_light.light_energy = 0.08
	_vm_fill_light.omni_range = 1.4
	_vm_fill_light.shadow_enabled = false
	_vm_fill_light.distance_fade_enabled = true
	_vm_fill_light.distance_fade_begin = 2.0
	_vm_fill_light.distance_fade_length = 1.5
	_pivot.add_child(_vm_fill_light)


func set_team_ct(is_ct: bool) -> void:
	_is_ct = is_ct
	_apply_arm_team_tint()


func equip(weapon_id: String, draw_dur := 0.14) -> void:
	if weapon_id == _cur_id and _weapon_holder.get_child_count() > 0:
		return
	_inspect_t = 0.0
	_cur_id = weapon_id
	_sock_r = null
	_sock_l = null
	for c in _weapon_holder.get_children():
		c.queue_free()

	var cfg: Dictionary = FP_OFFSETS.get(weapon_id, FP_OFFSETS["usp"])
	_cur_cfg = cfg
	_arms_holder.position = cfg.get("arms_pos", Vector3(0.06, -1.51, 0.08))
	_arms_holder.rotation = Vector3(0.0, deg_to_rad(float(cfg.get("arms_yaw", 0.0))), 0.0)
	_weapon_holder.position = cfg.pos
	var rd: Vector3 = cfg.rot
	_weapon_holder.rotation = Vector3(deg_to_rad(rd.x), deg_to_rad(rd.y), deg_to_rad(rd.z))

	var scene: PackedScene = WEAPON_GLBS.get(weapon_id, WEAPON_GLBS["usp"])
	var inst := scene.instantiate() as Node3D
	inst.scale = Vector3.ONE * float(cfg.w_scale)
	for mn in inst.find_children("*", "MeshInstance3D", true, false):
		var mi := mn as MeshInstance3D
		if not mi or not mi.mesh: continue
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if _nade_tints.has(weapon_id):
			for s in mi.mesh.get_surface_count():
				var sm := mi.mesh.surface_get_material(s)
				if sm is StandardMaterial3D and ("olive" in sm.resource_name.to_lower() or s == 0):
					mi.set_surface_override_material(s, _nade_tints[weapon_id])
		elif weapon_finish == 0 and weapon_id not in ["c4", "he", "flash", "smoke", "molo"]:
			# Unified parkerized blued gunmetal + satin oiled walnut PBR across ALL 4 maps (including de_skyport!)
			for s in mi.mesh.get_surface_count():
				var sm := mi.mesh.surface_get_material(s)
				if not (sm is StandardMaterial3D): continue
				var src := sm as StandardMaterial3D
				var mlow := src.resource_name.to_lower()
				if "optic" in mlow or "reticle" in mlow or "sight" in mlow or "lens" in mlow:
					continue
				var ck := weapon_id + "_" + mlow + "_" + str(s)
				var pm: StandardMaterial3D
				if _pbr_wep_mats.has(ck):
					pm = _pbr_wep_mats[ck]
				else:
					pm = src.duplicate() as StandardMaterial3D
					pm.disable_receive_shadows = true # Eliminate world PCF shadow screen-door dither on FP viewmodel!
					if "glow" in mlow or "plasma" in mlow:
						# Tone down handguard side LED strip on rifle_pulse into stealth brushed titanium (zero aliased cyan rail glare!)
						pm.albedo_texture = null
						pm.albedo_color = Color(0.18, 0.21, 0.24)
						pm.emission_enabled = false
						pm.roughness = 0.50
						pm.metallic = 0.52
					elif "trim" in mlow:
						pm.albedo_texture = null
						pm.albedo_color = Color(0.20, 0.21, 0.23)
						pm.normal_enabled = false
						pm.roughness = 0.40
						pm.metallic = 0.74
					elif "walnut" in mlow or "wood" in mlow:
						pm.albedo_texture = TEX_WALNUT_DIFF
						pm.albedo_color = Color(0.45, 0.27, 0.15)
						pm.normal_enabled = true
						pm.normal_texture = TEX_WALNUT_NOR
						pm.normal_scale = 0.36
						pm.roughness = 0.54
						pm.metallic = 0.02
						pm.uv1_scale = Vector3(2.8, 2.8, 2.8)
					elif "bolt" in mlow or "chrome" in mlow:
						pm.albedo_texture = null
						pm.albedo_color = Color(0.38, 0.39, 0.41)
						pm.normal_enabled = false
						pm.roughness = 0.34
						pm.metallic = 0.80
					elif "steel" in mlow or "metal" in mlow or "slide" in mlow or "receiver" in mlow or "body" in mlow or "suppressor" in mlow or "barrel" in mlow:
						pm.albedo_texture = null
						pm.albedo_color = Color(0.11, 0.12, 0.14) if "blued" in mlow else Color(0.16, 0.17, 0.19)
						pm.normal_enabled = false
						pm.roughness = 0.42
						pm.metallic = 0.72
					elif "ceramic" in mlow:
						pm.albedo_texture = null
						pm.albedo_color = Color(0.18, 0.20, 0.23)
						pm.normal_enabled = false
						pm.roughness = 0.56
						pm.metallic = 0.28
					elif "grip" in mlow or "polymer" in mlow:
						pm.albedo_texture = null
						pm.albedo_color = Color(0.24, 0.23, 0.22) if weapon_id in ["m4a1", "famas"] else Color(0.15, 0.15, 0.16)
						pm.normal_enabled = false
						pm.roughness = 0.86
						pm.metallic = 0.04
					_pbr_wep_mats[ck] = pm
				mi.set_surface_override_material(s, pm)
		else:
			# Also disable world shadow-map PCF noise on Skyport / non-classic FP weapons!
			for s in mi.mesh.get_surface_count():
				var sm := mi.mesh.surface_get_material(s)
				if sm is StandardMaterial3D:
					var ck_n := "noshad_" + weapon_id + "_" + str(s)
					if not _pbr_wep_mats.has(ck_n):
						var dm := (sm as StandardMaterial3D).duplicate() as StandardMaterial3D
						dm.disable_receive_shadows = true
						_pbr_wep_mats[ck_n] = dm
					mi.set_surface_override_material(s, _pbr_wep_mats[ck_n])
	if weapon_finish > 0 and weapon_id not in ["c4", "he", "flash", "smoke", "molo"] and finish_applier.is_valid():
		finish_applier.call(inst, weapon_finish)
	_weapon_holder.add_child(inst)

	_sock_r = CoreSocketContract.find_socket(inst, CoreSocketContract.GRIP_R)
	_sock_l = CoreSocketContract.find_socket(inst, CoreSocketContract.GRIP_L)
	var sock_m := CoreSocketContract.find_socket(inst, CoreSocketContract.MUZZLE)
	if is_instance_valid(sock_m):
		_muzzle_flash.position = (_weapon_holder.transform * _local_xf_to(sock_m, _weapon_holder)).origin
	else:
		_muzzle_flash.position = cfg.pos + Vector3(0.0, 0.06, -0.42)
	_muzzle_light.position = _muzzle_flash.position

	_equip_dur = maxf(0.10, draw_dur)
	_equip_t = _equip_dur
	solve_fp_6dof_ik()


func _orient_hand_and_twist(is_right: bool, twist_idx: int, bones: Dictionary, want_fwd: Vector3, want_dorsal: Vector3, skel_in_pivot: Transform3D) -> void:
	## Exact 100% 6-DOF Hand Orientation + 55% Sibling Forearm Twist Distribution!
	## Because J_Bip_R/L_Hand and J_Bip_R/L_LowerArmTwist are SIBLINGS under J_Bip_R/L_LowerArm,
	## Hand MUST receive 100% of the exact target grip basis while LowerArmTwist blends 55% of roll smoothly!
	if not bool(bones.get("ok", false)):
		return
	var s := 1.0 if is_right else -1.0
	var lower_idx: int = bones["lower"]
	var hand_idx: int = bones["hand"]
	_skel.force_update_all_bone_transforms()
	var lower_b := (skel_in_pivot * _skel.get_bone_global_pose(lower_idx)).basis.orthonormalized()

	# Build exact right-handed orthonormal target basis for the hand in pivot space:
	# Right hand: +X = wrist->fingers (want_fwd), +Y = back of hand (want_dorsal), +Z = X x Y (pinky down / -Z thumb up!)
	# Left  hand: -X = wrist->fingers (so +X = -want_fwd), +Y = back of hand (want_dorsal), +Z = X x Y (-Z thumb up-left!)
	var x_ax := (want_fwd * s).normalized()
	var y_proj := want_dorsal - x_ax * want_dorsal.dot(x_ax)
	if y_proj.length_squared() < 0.001:
		y_proj = Vector3.UP - x_ax * Vector3.UP.dot(x_ax)
	var y_ax := y_proj.normalized()
	var z_ax := x_ax.cross(y_ax).normalized()
	y_ax = z_ax.cross(x_ax).normalized()
	var hand_b_want := Basis(x_ax, y_ax, z_ax).orthonormalized()

	# Solve exact local bone rotation for J_Bip_R/L_Hand directly under J_Bip_R/L_LowerArm!
	var q_hand_local := (lower_b.inverse() * hand_b_want).orthonormalized().get_rotation_quaternion()
	_skel.set_bone_pose_rotation(hand_idx, q_hand_local)

	# Distribute 55% of forearm roll onto sibling LowerArmTwist using exact LowerArm-local twist basis!
	if twist_idx >= 0:
		var f_axis: Vector3 = (lower_b.x * s).normalized()
		var cur_up := lower_b.y.normalized()
		var target_up := y_ax - f_axis * y_ax.dot(f_axis)
		if target_up.length_squared() > 0.02:
			target_up = target_up.normalized()
			var total_roll := clampf(atan2(f_axis.dot(cur_up.cross(target_up)), cur_up.dot(target_up)), -1.95, 1.95)
			var q_tw_rest := _skel.get_bone_rest(twist_idx).basis.get_rotation_quaternion()
			# Rotate LowerArmTwist's rest orientation by 55% roll around LowerArm's +f_axis (bone local +Y)!
			_skel.set_bone_pose_rotation(twist_idx, Quaternion(Vector3.RIGHT * s, total_roll * 0.55) * q_tw_rest)
	_skel.force_update_all_bone_transforms()


func solve_fp_6dof_ik() -> void:
	if not is_instance_valid(_skel):
		return
	_skel.reset_bone_poses()
	var is_pistol := bool(_cur_cfg.get("pistol", false))
	var is_melee := bool(_cur_cfg.get("melee", false))
	var is_util := _cur_id in ["c4", "he", "flash", "smoke", "molo"]
	var two_hand := bool(_cur_cfg.get("two_hand", true))
	var is_rifle := two_hand and (not is_pistol) and (not is_melee) and (not is_util)
	var trigger_index := (not is_melee) and (not is_util)
	var palm_off := 0.062 * 1.12

	var skel_in_pivot := _arms_holder.transform * _local_xf_to(_skel, _arms_holder)
	var wb := _weapon_holder.basis.orthonormalized()
	var w_fwd := (-wb.z).normalized()
	var w_right := wb.x.normalized()
	var w_up := wb.y.normalized()

	if is_instance_valid(_sock_r):
		var sr_xf := _weapon_holder.transform * _local_xf_to(_sock_r, _weapon_holder)
		var want_fwd_r: Vector3
		var want_dorsal_r: Vector3
		if is_pistol:
			# True CS2 dominant right-hand mid-grip backstrap wrap driven natively by Blender Socket_GripR (zero offset hacks!)
			want_fwd_r = (w_fwd * 0.96 - w_right * 0.22 + w_up * 0.02).normalized()
			want_dorsal_r = (w_right * 0.60 - w_fwd * 0.79 + w_up * 0.10).normalized()
		elif is_rifle:
			# Ergonomic rifle pistol-grip alignment driven natively by Blender Socket_GripR (zero forward air gaps!)
			want_fwd_r = (w_fwd * 0.90 - w_right * 0.42 - w_up * 0.05).normalized()
			want_dorsal_r = (w_right * 0.94 - w_up * 0.24).normalized()
		else:
			want_fwd_r = (-sr_xf.basis.z).normalized()
			want_dorsal_r = sr_xf.basis.y.normalized()
		var grip_clear := (-w_up * 0.008 + w_right * 0.003) if (is_rifle and _cur_id not in ["m4a1", "famas"]) else Vector3.ZERO
		var target_wrist_r := sr_xf.origin + grip_clear - want_fwd_r * palm_off
		var wrist_xf_r := Transform3D(sr_xf.basis, target_wrist_r)
		var pole_r := Vector3(1.05, -0.95, 0.22) if is_pistol else Vector3(1.38, -1.05, 0.12)
		CoreSocketArmIK.solve_arm_to_socket(_skel, skel_in_pivot, true, wrist_xf_r, pole_r, 1.0, 0.0, 0.0, false, _bones_r)
		var hand_r_p1 := (skel_in_pivot * _skel.get_bone_global_pose(_bones_r["hand"])).origin
		var corr_r := target_wrist_r - hand_r_p1
		if corr_r.length() > 0.001 and corr_r.length() < 0.08:
			CoreSocketArmIK.solve_arm_to_socket(_skel, skel_in_pivot, true, Transform3D(sr_xf.basis, target_wrist_r + corr_r), pole_r, 1.0, 0.0, 0.0, false, _bones_r)
		_orient_hand_and_twist(true, _twist_r, _bones_r, want_fwd_r, want_dorsal_r, skel_in_pivot)
		var hand_r_pos := (skel_in_pivot * _skel.get_bone_global_pose(_bones_r["hand"])).origin
		last_err_r = (hand_r_pos + want_fwd_r * palm_off).distance_to(sr_xf.origin)
		_apply_tight_tactical_fingers(_skel, true, _bones_r.get("fingers", []), trigger_index, false, is_rifle, is_melee or is_util)

	if two_hand and is_instance_valid(_sock_l):
		var sl_xf := _weapon_holder.transform * _local_xf_to(_sock_l, _weapon_holder)
		var want_fwd_l: Vector3
		var want_dorsal_l: Vector3
		if is_pistol:
			# Staggered CS2 thumbs-forward support wrap driven natively by lowered Blender Socket_GripL (well below slide!)
			want_fwd_l = (w_fwd * 0.64 + w_right * 0.76 + w_up * 0.02).normalized()
			want_dorsal_l = (-w_right * 0.56 - w_fwd * 0.74 - w_up * 0.36).normalized()
		elif is_rifle:
			want_fwd_l = (w_fwd + w_right * 0.36 + w_up * 0.14).normalized()
			want_dorsal_l = (-w_right * 0.76 - w_up * 0.65).normalized()
		else:
			want_fwd_l = (-sl_xf.basis.z).normalized()
			want_dorsal_l = sl_xf.basis.y.normalized()
		var target_wrist_l := sl_xf.origin - want_fwd_l * palm_off
		var wrist_xf_l := Transform3D(sl_xf.basis, target_wrist_l)
		var pole_l := Vector3(-0.88, -0.92, 0.24) if is_pistol else Vector3(-0.92, -0.98, 0.22)
		CoreSocketArmIK.solve_arm_to_socket(_skel, skel_in_pivot, false, wrist_xf_l, pole_l, 1.0, 0.0, 0.0, false, _bones_l)
		var hand_l_p1 := (skel_in_pivot * _skel.get_bone_global_pose(_bones_l["hand"])).origin
		var corr_l := target_wrist_l - hand_l_p1
		if corr_l.length() > 0.001 and corr_l.length() < 0.08:
			CoreSocketArmIK.solve_arm_to_socket(_skel, skel_in_pivot, false, Transform3D(sl_xf.basis, target_wrist_l + corr_l), pole_l, 1.0, 0.0, 0.0, false, _bones_l)
		_orient_hand_and_twist(false, _twist_l, _bones_l, want_fwd_l, want_dorsal_l, skel_in_pivot)
		var hand_l_pos := (skel_in_pivot * _skel.get_bone_global_pose(_bones_l["hand"])).origin
		last_err_l = (hand_l_pos + want_fwd_l * palm_off).distance_to(sl_xf.origin)
		_apply_tight_tactical_fingers(_skel, false, _bones_l.get("fingers", []), false, is_pistol, is_rifle, is_util)
	else:
		var rest_l := Transform3D(Basis.IDENTITY, Vector3(-0.22, -0.44, -0.10))
		CoreSocketArmIK.solve_arm_to_socket(_skel, skel_in_pivot, false, rest_l, Vector3(-0.6, -0.8, 0.2), 1.0, palm_off, 0.0, false, _bones_l)
		last_err_l = 0.0


static func _apply_tight_tactical_fingers(skel: Skeleton3D, is_right: bool, fingers: Array, trigger_index: bool, pistol_support_l: bool, is_rifle := false, closed_fist := false) -> void:
	## Exact anatomical grip curls aligned to our true 100% 6-DOF hand basis!
	var s := 1.0 if is_right else -1.0
	for f in fingers:
		var bi: int = f["idx"]
		var rest_q: Quaternion = f["rest"]
		var seg: int = f["seg"]
		var dq: Quaternion
		if bool(f["thumb"]):
			if closed_fist:
				dq = Quaternion.from_euler(Vector3(-0.10 if seg == 0 else 0.0, -s * (0.62 if seg == 0 else 0.10), -s * (0.28 if seg == 0 else 0.18)))
			elif pistol_support_l:
				# True CS2 thumbs-forward support thumb tucked LOW & HORIZONTALLY FORWARD along left frame below slide (NEVER jutting up!)
				var rx_pl := 0.32 if seg == 0 else (0.18 if seg == 1 else 0.10)
				var ry_pl := -s * (0.86 if seg == 0 else (0.30 if seg == 1 else 0.16))
				var rz_pl := -s * (0.16 if seg == 0 else (0.18 if seg == 1 else 0.14))
				dq = Quaternion.from_euler(Vector3(rx_pl, ry_pl, rz_pl))
			elif is_right:
				# Snug tactical thumb wrapping cleanly behind pistol-grip backstrap tang (ZERO grip-to-magazine penetration!)
				var rx := (0.14 if is_rifle else 0.36) if seg == 0 else ((0.10 if is_rifle else 0.26) if seg == 1 else (0.08 if is_rifle else 0.16))
				var ry := -s * ((0.42 if is_rifle else 0.76) if seg == 0 else ((0.22 if is_rifle else 0.38) if seg == 1 else (0.14 if is_rifle else 0.24)))
				var rz := -s * ((0.08 if is_rifle else 0.14) if seg == 0 else ((0.12 if is_rifle else 0.22) if seg == 1 else (0.12 if is_rifle else 0.20)))
				dq = Quaternion.from_euler(Vector3(rx, ry, rz))
			else:
				var rx := 0.22 if seg == 0 else (0.14 if seg == 1 else 0.08)
				var ry := -s * (0.58 if seg == 0 else (0.26 if seg == 1 else 0.16))
				var rz := -s * (0.10 if seg == 0 else (0.14 if seg == 1 else 0.12))
				dq = Quaternion.from_euler(Vector3(rx, ry, rz))
		elif trigger_index and bool(f.get("index", false)):
			# Tactical index finger resting along right receiver/frame and curling cleanly inside trigger guard (ZERO left protrusion!)
			var ry_i := -s * ((0.10 if is_rifle else 0.32) if seg == 0 else ((0.02 if is_rifle else 0.08) if seg == 1 else 0.0))
			var rz_i := s * (0.28 if is_rifle else 0.44) if seg == 0 else (-s * (0.08 if seg == 1 else 0.28))
			dq = Quaternion.from_euler(Vector3(0.0, ry_i, rz_i))
		else:
			# Tightly adducted, zero-gap cylindrical grip wrap (eliminates splayed claws / empty air gaps!)
			var grp: String = String(f.get("group", "Middle"))
			var add_y := 0.0
			if seg == 0:
				if grp == "Index": add_y = -s * 0.12
				elif grp == "Middle": add_y = s * 0.05
				elif grp == "Ring": add_y = s * 0.18
				elif grp == "Little": add_y = s * 0.32
			var boost := 1.04 if pistol_support_l else (0.82 if (not is_right and is_rifle) else 1.12)
			var k: float = float([1.32, 1.48, 1.10][clampi(seg, 0, 2)]) * boost
			dq = Quaternion.from_euler(Vector3(0.0, add_y, -s * k))
		skel.set_bone_pose_rotation(bi, rest_q * dq)
	skel.force_update_all_bone_transforms()


static func _local_xf_to(node: Node3D, ancestor: Node3D) -> Transform3D:
	var xf := Transform3D.IDENTITY
	var cur: Node = node
	while cur != null and cur != ancestor:
		if cur is Node3D:
			xf = (cur as Node3D).transform * xf
		cur = cur.get_parent()
	return xf


func kick(strength := 1.0, show_flash := true) -> void:
	_inspect_t = 0.0
	_recoil_z = minf(0.068, _recoil_z + 0.044 * strength)
	_recoil_pitch = minf(0.24, _recoil_pitch + 0.095 * strength)
	_recoil_roll = clampf(_recoil_roll + randf_range(-0.028, 0.028) * strength, -0.055, 0.055)
	if show_flash:
		_flash_t = 0.048


func trigger_inspect() -> void:
	if _cur_id.is_empty():
		return
	_inspect_t = INSPECT_DUR


func is_inspecting() -> bool:
	return _inspect_t > 0.0


func trigger_slash(heavy := false) -> void:
	_inspect_t = 0.0
	_slash_t = 0.36 if heavy else 0.28
	_slash_heavy = heavy


func trigger_throw() -> void:
	_inspect_t = 0.0
	_throw_t = 0.22
	_nade_primed = false


func set_nade_primed(primed: bool) -> void:
	_nade_primed = primed
	if primed:
		_inspect_t = 0.0


func add_land_dip(strength := 0.8) -> void:
	_land_dip = clampf(_land_dip - 0.042 * strength, -0.065, 0.0)


func add_sway(mouse_delta: Vector2) -> void:
	_sway.x = clampf(_sway.x - mouse_delta.x * 0.00018, -0.025, 0.025)
	_sway.y = clampf(_sway.y + mouse_delta.y * 0.00018, -0.020, 0.020)


func step(dt: float, move_speed: float, grounded: bool, reload_frac: float, scoped_level: int, planting_frac := 0.0, strafe_inp := 0.0, ads_blend := 0.0) -> void:
	visible = scoped_level <= 0
	_equip_t = maxf(0.0, _equip_t - dt)
	_slash_t = maxf(0.0, _slash_t - dt)
	_throw_t = maxf(0.0, _throw_t - dt)
	if reload_frac > 0.001 or scoped_level > 0 or ads_blend > 0.05 or planting_frac > 0.001:
		_inspect_t = 0.0
	elif _inspect_t > 0.0:
		_inspect_t = maxf(0.0, _inspect_t - dt)
	_recoil_z = lerpf(_recoil_z, 0.0, 1.0 - exp(-dt * 22.0))
	_recoil_pitch = lerpf(_recoil_pitch, 0.0, 1.0 - exp(-dt * 19.0))
	_recoil_roll = lerpf(_recoil_roll, 0.0, 1.0 - exp(-dt * 18.0))
	_land_dip = lerpf(_land_dip, 0.0, 1.0 - exp(-dt * 16.0))
	_strafe_roll = lerpf(_strafe_roll, -strafe_inp * 0.034, 1.0 - exp(-dt * 12.0))
	_sprint_cant = lerpf(_sprint_cant, 1.0 if (move_speed > 4.6 and grounded and _recoil_z < 0.005) else 0.0, 1.0 - exp(-dt * 10.0))
	_sway = _sway.lerp(Vector2.ZERO, 1.0 - exp(-dt * 14.0))
	if _flash_t > 0.0:
		_flash_t = maxf(0.0, _flash_t - dt)
		_muzzle_flash.visible = true
		_muzzle_flash.rotation.z = randf_range(0.0, TAU)
		_muzzle_flash.scale = Vector3.ONE * randf_range(0.85, 1.25)
		_muzzle_light.visible = true
	else:
		_muzzle_flash.visible = false
		_muzzle_light.visible = false

	var bob_amp := clampf(move_speed / 5.5, 0.0, 1.0) * (1.0 if grounded else 0.15)
	_bob_phase += dt * (8.5 if move_speed > 1.35 else 1.8)
	var bob_x := sin(_bob_phase) * 0.011 * bob_amp
	var bob_y := absf(cos(_bob_phase)) * -0.012 * bob_amp + (sin(_bob_phase * 0.6) * 0.0018 if move_speed > 0.05 else 0.0)
	var equip_drop := (_equip_t / maxf(0.08, _equip_dur)) * -0.15
	# 3-stage tactile reload curve: mag-drop dip (0..0.38) -> mag-seat upward thump (0.55..0.70) -> bolt-rack kick (0.76..0.95)!
	var reload_drop := 0.0
	var reload_roll := 0.0
	var reload_z := 0.0
	if reload_frac > 0.001:
		var rf := clampf(reload_frac, 0.0, 1.0)
		reload_drop = -0.14 * sin(rf * PI) + 0.028 * exp(-pow((rf - 0.62) / 0.06, 2.0))
		reload_roll = 0.44 * sin(rf * PI)
		reload_z = 0.025 * exp(-pow((rf - 0.86) / 0.06, 2.0))
	var plant_jig := sin(planting_frac * TAU * 8.0) * 0.012 if planting_frac > 0.0 else 0.0
	# Diagonal 3-phase knife slash arc + grenade pin-pull / wrist-flick!
	var act_pos := Vector3.ZERO
	var act_rot := Vector3.ZERO
	if _slash_t > 0.0:
		var dur := 0.36 if _slash_heavy else 0.28
		var u := 1.0 - (_slash_t / dur)
		if u < 0.24:
			var w := u / 0.24
			act_pos = Vector3(0.06 * w, 0.04 * w, 0.05 * w)
			act_rot = Vector3(0.24 * w, -0.35 * w, -0.38 * w)
		elif u < 0.62:
			var sw := (u - 0.24) / 0.38
			var s_e := 1.0 - pow(1.0 - sw, 3.0)
			act_pos = Vector3(lerpf(0.06, -0.16, s_e), lerpf(0.04, -0.06, s_e), lerpf(0.05, -0.14 if _slash_heavy else -0.09, s_e))
			act_rot = Vector3(lerpf(0.24, -0.42, s_e), lerpf(-0.35, 0.78, s_e), lerpf(-0.38, 0.62, s_e))
		else:
			var rec := (u - 0.62) / 0.38
			act_pos = Vector3(-0.16, -0.06, -0.14 if _slash_heavy else -0.09) * (1.0 - rec)
			act_rot = Vector3(-0.42, 0.78, 0.62) * (1.0 - rec)
	elif _throw_t > 0.0:
		var u := 1.0 - (_throw_t / 0.22)
		var f := sin(u * PI)
		act_pos = Vector3(-0.02 * f, 0.04 * f, -0.12 * f)
		act_rot = Vector3(-0.52 * f, 0.12 * f, 0.0)
	elif _nade_primed:
		act_pos = Vector3(0.03, -0.04, 0.05)
		act_rot = Vector3(0.22, -0.12, -0.10)
	elif _inspect_t > 0.0:
		var ui := clampf(1.0 - (_inspect_t / INSPECT_DUR), 0.0, 1.0)
		var env_i := smoothstep(0.0, 0.22, ui) * (1.0 - smoothstep(0.76, 1.0, ui))
		var flip_i := smoothstep(0.36, 0.62, ui)
		if _cur_id == "knife":
			act_pos = Vector3(-0.072, 0.046, 0.055) * env_i
			act_rot = Vector3(0.18 + 0.16 * sin(ui * PI * 2.0), 0.72 * env_i, (-0.52 + 0.96 * flip_i) * env_i)
		else:
			act_pos = Vector3(-0.062, 0.034 + 0.008 * sin(ui * TAU), 0.048) * env_i
			act_rot = Vector3(0.14 * env_i, lerpf(0.64, 0.30, flip_i) * env_i, lerpf(-0.34, 0.42, flip_i) * env_i)

	var sc_y := -0.016 * _sprint_cant * (1.0 - ads_blend)
	var sc_rot := Vector3(-0.06 * _sprint_cant, 0.08 * _sprint_cant, 0.09 * _sprint_cant) * (1.0 - ads_blend)
	# Smooth tactical steady-focus ADS tuck toward sightline on RMB hold!
	var ads_pos := Vector3(-0.072, 0.022, 0.032) * ads_blend
	var ads_rot := Vector3(0.0, 0.065, -0.015) * ads_blend
	var sway_mul := lerpf(1.0, 0.35, ads_blend)
	_pivot.position = Vector3((bob_x + _sway.x) * sway_mul, (bob_y + _sway.y) * sway_mul + equip_drop + reload_drop + plant_jig + _land_dip + sc_y, _recoil_z + reload_z) + act_pos + ads_pos
	_pivot.rotation = Vector3(_recoil_pitch, _sway.x * 0.8 * sway_mul, reload_roll + _recoil_roll + _strafe_roll * sway_mul) + sc_rot + act_rot + ads_rot
