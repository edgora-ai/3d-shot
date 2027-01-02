extends "res://platform/avatar/windrunner.gd"

const ORBIT = 6
const BELL = 7
const SURF_GLB = preload("res://assets/props/wind_shield_surf.glb")
const FINISHES = ["原铸经典","月白陶瓷","龙纹流金","赛博霓虹","二西莫夫","翡翠渐变","绯红之网","曜石暗金","冰川极光","樱花浮世","荒漠迷彩","深渊紫焰"]
const INLAYS = ["67fff1","81caff","ffbd50","ff3ec8","ff6e1c","3cff9e","ff383c","ffd468","5cf8ff","ff8ec8","f0b84c","c45cff"]
var finish := 0
const NAMES = ["流岚刀", "星弦弓", "惊雷拳", "脉冲连铳", "霞光散射器", "极昼光矛", "引星轮", "潮生铃"]
const TYPES = ["长刃", "蓄力", "格斗", "连发", "扩散", "聚能", "星链 · 最多三体", "结界 · 圈内免伤"]
const COLORS = ["57fcff","ffda62","79fff0","45deff","ff8141","c79aff","ffadcf","73ffbd"]
var gear: Array[Node3D] = []
var selected := 0
var terrain: Node
var motion := Vector2.ZERO
var rise := 0.
var swimming := false
var landing := 0.
var phase := 0.
var clock := 0.
var pace := 0.
var flight := 0.
var wingspan := 0.
var hide_glider_wings := false
var tuck := 0.
var turn := 0.
var previous_yaw := 0.
var settle := 0.
var swim := 0.
var swim_move := 0.
var swim_phase := 0.
var ready_pose := 0.
var aim_pitch := 0.
var recoil := 0.
var hurt_react := 0.
var interact_pose := 0.
var parry_pose := 0.
var throw_pose := 0.
var consume_pose := 0.
var wave_pose := 0.
var equip_anim := 0.
var combat_stance := 0.
var action_time := 0.
var action_dur := 0.42
var action_combo := 0
var action_active := false
var prev_attack := 0.
var prev_combo := -1
var air_time := 0.
var dodge_prog := 0.
var accel_lean := 0.
var look_target := Vector3.INF
var head_look_smooth := Vector3.ZERO
var slope_tilt := Vector2.ZERO
var climbing := false
var climb_phase := 0.0
var climb_blend := 0.0
var climb_lateral := 0.0
var plunging := false
var surf_slope_pitch := 0.0
var surf_slope_roll := 0.0
var telekinesis_active := false
var tele_blend := 0.0
var crouching := false
var crouch_blend := 0.0
var prone := false
var prone_blend := 0.0
var prone_phase := 0.0
var prone_pitch := 0.0
var prone_roll := 0.0
var lean_dir := 0.0
var vault_blend := 0.0
var reload_blend := 0.0
var cook_blend := 0.0
var br_tactical_weapon := ""
var surfing := false
var surf_blend := 0.0
var riding_mount := false
var mount_bit_l := Vector3(-0.072, 1.18, -0.84)
var mount_bit_r := Vector3( 0.072, 1.18, -0.84)
var safe_interior := false
var underwater_dive := false
var surf_board: Node3D = null
var stance_feet: Array[Vector2] = [Vector2(-0.14, 0.05), Vector2(0.14, -0.05)]
var stance_hip_drop := 0.
var blade_trail_mi: MeshInstance3D
var blade_trail_mesh: ArrayMesh
var blade_trail_pts: Array[Dictionary] = []
var bow_glow: MeshInstance3D
var bow_arrow: MeshInstance3D
var bow_str_top: MeshInstance3D
var bow_str_bot: MeshInstance3D
var tier2_aura: MeshInstance3D
var tier2_active := false
var anchors := [Vector2.INF,Vector2.INF]
var ankles := [Vector3.ZERO,Vector3.ZERO]
var stride_dir := Vector2.UP
var fresh := true

func _ready():
	build_runner()
	make_gear()
	equip(0)

const CORE_SOCKET = preload("res://core/contracts/socket_contract.gd")
const WEAPON_SCENES = [
	preload("res://assets/weapons/blade_plasma.glb"),
	preload("res://assets/weapons/bow_composite.glb"),
	preload("res://assets/weapons/gauntlet_volt.glb"),
	preload("res://assets/weapons/rifle_pulse.glb"),
	preload("res://assets/weapons/scatter_cannon.glb"),
	preload("res://assets/weapons/lance_rail.glb"),
	preload("res://assets/weapons/orbit_disc.glb"),
	preload("res://assets/weapons/resonance_bell.glb"),
]

func _apply_weapon_finish(root_node: Node):
	SkywakeCosmetics.apply_weapon_finish(root_node, finish)

func set_weapon_finish_live(new_finish: int):
	finish = clampi(new_finish, 0, FINISHES.size() - 1)
	for g_item in gear:
		if is_instance_valid(g_item): _apply_weapon_finish(g_item)
	for eb in elbows:
		if is_instance_valid(eb): _apply_weapon_finish(eb)
	var br_h: Node3D = get_node_or_null("BRTacticalWeaponHolder") as Node3D
	if is_instance_valid(br_h):
		var cur_wid := String(br_h.get_meta("wid", ""))
		if cur_wid not in ["", "frag", "smoke", "flash", "molotov", "c4"]:
			SkywakeCosmetics.apply_weapon_finish(br_h, finish)
			br_h.set_meta("finish", finish)

func _strip_static_bow_extras(bow_root: Node):
	AvatarCombatPoses.strip_static_bow_extras(bow_root)

func make_gear():
	AvatarCombatPoses.make_gear(self)

func _align_tier2_aura(pulse := 1.0, spin := 0.0):
	AvatarCombatPoses.align_tier2_aura(self, pulse, spin)

func muzzle_global() -> Vector3:
	if not hand or not is_inside_tree():
		return global_position + Vector3.UP * 1.24
	if selected == ORBIT and gear.size() > ORBIT and is_instance_valid(gear[ORBIT]):
		return gear[ORBIT].global_position
	# Prefer Blender-authored 6-DOF Socket_Muzzle inside the weapon GLB (zero magic coordinates!)
	if selected >= 0 and selected < gear.size() and is_instance_valid(gear[selected]):
		var sock := CORE_SOCKET.find_socket(gear[selected], CORE_SOCKET.MUZZLE)
		if sock != null:
			return sock.global_position
	const LOCAL_MUZZLES := [
		Vector3(0.0, 0.96, 0.0),    # 0 Katana tip
		Vector3(0.0, 0.0, -0.58),   # 1 Bow arrow tip
		Vector3(0.0, 0.0, -0.20),   # 2 Gauntlet
		Vector3(0.0, 0.066, -0.57), # 3 Pulse Rifle scaled 0.66x true barrel tip
		Vector3(0.0, 0.080, -0.49), # 4 Scatter Cannon scaled 0.70x true barrel tip
		Vector3(0.0, 0.070, -0.65), # 5 Rail Lance scaled 0.64x true barrel tip
		Vector3(0.02, 0.02, -0.18), # 6 Orbit Disc
		Vector3(0.0, -0.25, 0.0),   # 7 Resonance Bell
	]
	return hand.to_global(LOCAL_MUZZLES[clampi(selected, 0, LOCAL_MUZZLES.size() - 1)])

func breech_global() -> Vector3:
	if not hand or not is_inside_tree():
		return global_position + Vector3.UP * 1.24
	return hand.to_global(Vector3(0.045, 0.055, -0.05))

func set_tier2(active: bool):
	tier2_active = active
	if tier2_aura:
		tier2_aura.visible = active and selected != 2
		_align_tier2_aura()

func kick_recoil(amount := 0.45):
	recoil = clampf(recoil + amount, 0., 1.2)

func flinch():
	hurt_react = 1.0

func trigger_interact():
	interact_pose = 1.0

func trigger_throw():
	throw_pose = 1.0

func trigger_consume():
	consume_pose = 1.0

func trigger_parry():
	parry_pose = 1.0
	action_active = false

func trigger_wave():
	wave_pose = 1.0

func _update_blade_trail(dt: float, emitting: bool, is_finisher: bool):
	if not blade_trail_mesh or not is_inside_tree(): return
	if wingspan > 0.12 or swimming:
		blade_trail_pts.clear()
		blade_trail_mesh.clear_surfaces()
		return
	for idx in range(blade_trail_pts.size() - 1, -1, -1):
		blade_trail_pts[idx].age = float(blade_trail_pts[idx].age) + dt
		if float(blade_trail_pts[idx].age) >= 0.115:
			blade_trail_pts.remove_at(idx)
	if emitting and hand and hand.visible:
		var xf := hand.global_transform
		var p_base := xf * Vector3(0.0, 0.20, 0.0)
		var p_tip := xf * Vector3(0.0, 1.03, 0.0)
		if not blade_trail_pts.is_empty():
			var prev_b: Vector3 = blade_trail_pts[-1].b
			if prev_b.distance_to(p_base) > 1.6:
				blade_trail_pts.clear()
		blade_trail_pts.append({"b": p_base, "t": p_tip, "age": 0.0, "fin": is_finisher})
		if blade_trail_pts.size() > 10:
			blade_trail_pts.pop_front()
	blade_trail_mesh.clear_surfaces()
	if blade_trail_pts.size() < 2: return
	var verts := PackedVector3Array()
	var cols := PackedColorArray()
	var idxs := PackedInt32Array()
	var n := blade_trail_pts.size()
	for i in n:
		var s: Dictionary = blade_trail_pts[i]
		var life := 1.0 - clampf(float(s.age) / 0.115, 0.0, 1.0)
		var edge := smoothstep(0.0, 0.30, float(i) / float(n - 1)) * life
		var c_tip := Color(1.0, 0.88, 0.44, 0.56 * edge) if bool(s.fin) else Color(0.45, 0.96, 1.0, 0.50 * edge)
		var c_base := Color(c_tip.r, c_tip.g, c_tip.b, 0.04 * edge)
		verts.append(s.b)
		verts.append(s.t)
		cols.append(c_base)
		cols.append(c_tip)
		if i > 0:
			var prev_s: Dictionary = blade_trail_pts[i - 1]
			if Vector3(prev_s.t).distance_to(Vector3(s.t)) <= 1.85:
				var k := i * 2
				idxs.append_array([k - 2, k - 1, k, k - 1, k + 1, k])
	if idxs.is_empty(): return
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_COLOR] = cols
	arr[Mesh.ARRAY_INDEX] = idxs
	blade_trail_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)

func _strike_curve(att: float) -> float:
	# Asymmetric martial-arts kinesthetics: fast windup coil (-0.34) -> explosive strike snap (+1.18) -> weighted follow-through!
	if att <= 0.001: return 0.0
	var p := clampf(1.0 - att, 0.0, 1.0)
	if p < 0.16:
		return -0.34 * sin((p / 0.16) * PI * 0.5)
	elif p < 0.46:
		var t := (p - 0.16) / 0.30
		return lerpf(-0.34, 1.18, 1.0 - pow(1.0 - t, 3.0))
	else:
		var t := (p - 0.46) / 0.54
		return 1.18 * pow(1.0 - t, 1.75)

func equip(id: int):
	id = clampi(id, 0, NAMES.size() - 1)
	var changed := id != selected
	selected = id
	for i in gear.size(): gear[i].visible = i==id
	for arm in elbows: arm.get_node("Fist").visible = id==2
	back.visible = id!=0
	_align_tier2_aura()
	if tier2_aura: tier2_aura.visible = tier2_active and id != 2
	if changed and not fresh:
		equip_anim = 1.0
		action_active = false
		blade_trail_pts.clear()
		if blade_trail_mesh: blade_trail_mesh.clear_surfaces()

func reset_pose():
	charm.visible = false
	back.visible = selected!=0
	hand.visible = true
	for wing_node in wings: wing_node.visible = false
	anchors.fill(Vector2.INF)
	motion = Vector2.ZERO
	stride_dir = Vector2.UP
	rise = 0.
	landing = 0.
	phase = 0.
	pace = 0.
	flight = 0.
	wingspan = 0.
	tuck = 0.
	turn = 0.
	settle = 0.
	swimming = false
	swim = 0.
	swim_move = 0.
	swim_phase = 0.
	climbing = false
	climb_phase = 0.
	climb_blend = 0.
	climb_lateral = 0.
	plunging = false
	surf_slope_pitch = 0.
	surf_slope_roll = 0.
	telekinesis_active = false
	tele_blend = 0.
	crouching = false
	crouch_blend = 0.
	prone = false
	prone_blend = 0.0
	prone_phase = 0.0
	prone_pitch = 0.0
	prone_roll = 0.0
	lean_dir = 0.0
	vault_blend = 0.0
	reload_blend = 0.0
	cook_blend = 0.0
	surfing = false
	surf_blend = 0.
	riding_mount = false
	safe_interior = false
	underwater_dive = false
	if surf_board: surf_board.visible = false
	ready_pose = 0.
	aim_pitch = 0.
	recoil = 0.
	hurt_react = 0.
	interact_pose = 0.
	parry_pose = 0.
	throw_pose = 0.
	consume_pose = 0.
	wave_pose = 0.
	equip_anim = 0.
	combat_stance = 0.
	action_time = 0.
	action_dur = 0.42
	action_combo = 0
	action_active = false
	prev_attack = 0.
	prev_combo = -1
	air_time = 0.
	dodge_prog = 0.
	accel_lean = 0.
	look_target = Vector3.INF
	head_look_smooth = Vector3.ZERO
	slope_tilt = Vector2.ZERO
	blade_trail_pts.clear()
	if blade_trail_mesh: blade_trail_mesh.clear_surfaces()
	stance_feet = [Vector2(-0.14, 0.05), Vector2(0.14, -0.05)]
	stance_hip_drop = 0.
	pro_mocap_blend = 0.
	pro_upper_blend = 0.
	if bow_glow: bow_glow.visible = false
	if bow_arrow: bow_arrow.visible = false
	if tier2_aura: tier2_aura.visible = tier2_active and selected != 2
	fresh = true

func pose(joint: Node3D, angles: Vector3, weight: float):
	var target := Quaternion.from_euler(angles)
	joint.quaternion = target if fresh else joint.quaternion.slerp(target,weight)

func solve_leg(i: int, to_ankle: Vector3, foot_angles: Vector3, knee_out := 0.0):
	var side := i * 2. - 1.
	var delta := hips.transform.affine_inverse()*to_ankle-legs[i].position
	var length := clampf(delta.length(),.16,THIGH+SHIN-.001)
	var down := delta.normalized()
	var fwd_pole := (Vector3.FORWARD + Vector3.RIGHT * (side * knee_out)).normalized()
	var across := down.cross(fwd_pole).normalized()
	if across.length_squared() < 0.001: across = down.cross(Vector3.FORWARD).normalized()
	var bend := across.cross(down)
	var reach := (THIGH*THIGH+length*length-SHIN*SHIN)/(2.*length)
	var knee := down*reach+bend*sqrt(maxf(0.,THIGH*THIGH-reach*reach))
	var up := -knee.normalized()
	legs[i].basis = Basis(across,up,across.cross(up)).orthonormalized()
	knees[i].rotation.x = -acos(clampf((length*length-THIGH*THIGH-SHIN*SHIN)/(2.*THIGH*SHIN),-1.,1.))
	var lower := hips.basis*legs[i].basis*knees[i].basis
	feet[i].basis = lower.transposed()*Basis.from_euler(foot_angles)

func step_leg(i: int, dt: float, run: float, sprint: float, cycle: float):
	var side := i*2.-1.
	var t := fposmod(phase+i*.5,1.)
	var sweep := .58+.17*run+.16*sprint
	var duty := minf(.48,sweep/cycle)
	var swing := clampf((t-duty)/(1.-duty),0.,1.)
	var reach := .5-t/duty if t<duty else smoothstep(0.,1.,swing)-.5
	# Match the ground-relative foot speed at toe-off and touchdown.
	reach += ((1.-swing)*pow(swing,9.)-swing*pow(1.-swing,9.))*(1.-duty)/duty
	var lift := sin(PI*swing)*(.24+.18*sprint)*(1.32-.66*swing)*run
	lift *= smoothstep(0.,.13,minf(swing,1.-swing))
	var step := stance_feet[i].lerp(Vector2(side*(.133-.028*run),side*.074*(1.-run)), run) + stride_dir*(reach*sweep*run)
	var here := Vector2(position.x,position.z)
	var plant := here+step.rotated(-rotation.y)
	if t<duty and run>.65 and flight<.05 and tuck<.1:
		if not anchors[i].is_finite() or anchors[i].distance_to(plant)>.16: anchors[i] = plant
		plant = anchors[i]
		step = (plant-here).rotated(rotation.y)
	else: anchors[i] = Vector2.INF
	var terrain_offset := 0.
	var tilt := Vector3.ZERO
	if terrain!=null and flight<.97:
		var floor_y: float = terrain.footing(plant,.072)
		var diff := floor_y-position.y
		if absf(diff)<.41:
			terrain_offset = clampf(diff,-.155,.25)
			if absf(floor_y-terrain.height(plant))<.05:
				var normal: Vector3 = terrain.slope(plant).rotated(Vector3.UP,-rotation.y)
				tilt = Vector3(clampf(normal.z,-.45,.45),0,clampf(-normal.x,-.38,.38))
	var goal := Vector3(step.x,SOLE+terrain_offset+lift,step.y)
	# Multi-phase athletic jump (knee-drive ascent -> apex poise -> impact-ready descent) & aerodynamic prone glide!
	var rise_n := clampf(rise / 7.5, -1.0, 1.0)
	var ascend := clampf(rise_n, 0.0, 1.0)
	var descend := clampf(-rise_n, 0.0, 1.0)
	var jump_rise_foot := Vector3(0.16, 0.48, -0.28) if i == 1 else Vector3(-0.15, 0.16, 0.34)
	var jump_apex_foot := Vector3(0.16 * side, 0.34 + 0.06 * side, 0.04 + 0.14 * side)
	var jump_fall_foot := Vector3(0.17 * side, 0.18 + 0.05 * side, -0.12 if i == 0 else 0.16)
	var flying := jump_apex_foot.lerp(jump_rise_foot, ascend).lerp(jump_fall_foot, descend)
	# Aerodynamic hang-glider trailing legs OR upright seated parafoil harness legs when hide_glider_wings is active!
	var glide_sway := sin(clock * 2.8 + float(i) * 1.4) * 0.04
	var glide_foot := Vector3(0.14 * side + turn * 0.04, 0.24 + 0.04 * float(i) + glide_sway, -0.18 + 0.06 * float(i)) if hide_glider_wings else Vector3(0.14 * side + turn * 0.08, 0.50 - 0.06 * float(i) + glide_sway, 0.70 + 0.08 * float(i))
	flying = flying.lerp(glide_foot, wingspan)
	goal = goal.lerp(flying, flight)
	# Athletic directional dodge lunge legs (lead leg driving along dash vector, rear leg pushing off)
	var d_local := stride_dir if stride_dir.length_squared() > 0.01 else Vector2.UP
	var dash_lead := Vector3(d_local.x * 0.36 + 0.14 * side, 0.14, d_local.y * 0.38)
	var dash_trail := Vector3(-d_local.x * 0.34 + 0.16 * side, 0.24, -d_local.y * 0.42)
	var dash_foot := dash_lead if i == 0 else dash_trail
	goal = goal.lerp(dash_foot, tuck)
	# Realistic swimming legs: synchronized Pull -> Horizontal Frog-Kick -> Streamlined Glide
	# (high horizontal line + outward knee flare k_out -> ZERO 75-deg kneeling thigh droop!)
	var swim_draw := 0.0
	if swim > 0.01:
		var sw_posture := maxf(swim_move, 0.88 if underwater_dive else 0.0)
		var tread := sin(clock * 2.8 + float(i) * PI)
		var idle_foot := Vector3(0.14 * side, 0.22 + 0.12 * tread, 0.10 - 0.14 * tread)
		var sph := fposmod(swim_phase, 1.0)
		# Staggered Olympic breaststroke kick (coordinated AFTER arm catch, whipping DURING forward arm shoot!):
		# 0.42..0.64 Frog Draw (heels pull up while knees abduct cleanly horizontally & ankles evert outward!)
		# 0.64..0.84 Wide Lateral Whip-Kick Sweep (ankles sweep WIDE outward-and-back pushing water, snapping together into streamline!)
		# 0.84..0.42 Streamline Glide (legs arrow-straight together, full plantarflexed toes!)
		swim_draw = smoothstep(0.40, 0.62, sph) * (1.0 - smoothstep(0.66, 0.84, sph)) * sw_posture
		var whip_wide := sin(clampf((sph - 0.50) / 0.38, 0.0, 1.0) * PI) * sw_posture if (sph >= 0.50 and sph <= 0.88) else 0.0
		var flutter := sin((swim_phase * 2.0 + clock * 0.55) * TAU + float(i) * PI) * (1.0 - maxf(swim_draw, whip_wide) * 0.88)
		var dive_ang := clampf(rise * 0.09, -0.22, 0.22)
		var trail_dist := lerpf(0.96, 0.75, swim_draw)
		var leg_y := lerpf(0.95, 0.94, swim_draw) - sin(dive_ang) * trail_dist + 0.025 * flutter
		var stroke_foot := Vector3((0.09 + 0.36 * whip_wide) * side, leg_y, cos(dive_ang) * trail_dist)
		var swim_foot := idle_foot.lerp(stroke_foot, sw_posture)
		goal = goal.lerp(swim_foot, swim)
	# BotW 4-Limb Contralateral Climbing Footwork: BOTH boots hug tapered tree bark (x=±0.085m, z=-0.28m) with ZERO floating foot!
	if climb_blend > 0.01:
		var cl_leg := -sin(climb_phase) * side
		var climb_foot := Vector3(0.085 * side, 0.34 + 0.10 * cl_leg, -0.28 + 0.02 * absf(cl_leg))
		goal = goal.lerp(climb_foot, climb_blend)
	# Athletic snowboard stance planted cleanly ON TOP of Wind-Shield Surfboard crystal (ZERO toe/sole clipping!)
	if surf_blend > 0.01:
		var local_sf := Vector3(-0.06, SOLE + 0.148, -0.18) if i == 0 else Vector3(0.12, SOLE + 0.132, 0.20)
		var surf_foot := (surf_board.position + surf_board.basis.orthonormalized() * local_sf) if is_instance_valid(surf_board) else local_sf
		goal = goal.lerp(surf_foot, surf_blend)
	# Seated equestrian straddle legs cleanly OUTSIDE Forest Stag torso & saddle (x=±0.44m, y=0.44m, knees splayed 1.02 -> ZERO thigh-into-saddle clip!)
	if riding_mount:
		goal = Vector3(0.44 * side, 0.44, -0.04)
	var contact := 1. if t<duty else smoothstep(.61,.98,swing)
	var lock := contact*smoothstep(.66,.97,run)*(1.-flight)*(1.-tuck)*(1.-swim)*(1.-climb_blend)*(1.-surf_blend)*(0. if riding_mount else 1.)
	var blend := 1. if fresh else 1.-exp(-dt*40.)*(1.-lock)
	ankles[i] = ankles[i].lerp(goal,blend)
	# Full swimmer plantarflexion (-3.05 rad flat inline toes in glide; dorsiflex + outward frog-flipper eversion during kick catch!)
	var swim_toe := lerpf(-3.05, -1.72, swim_draw) * maxf(swim_move, 0.88 if underwater_dive else 0.0) - 0.35 * (1.0 - swim_move)
	var toe_pitch := -lift * 1.55 - (0.55 + 0.35 * wingspan) * flight + swim_toe * swim + 0.36 * climb_blend
	var toes := Vector3(toe_pitch, -side * (0.09 + 0.12 * combat_stance * (1. - run) + (0.22 if riding_mount else 0.0) + 0.34 * surf_blend + 0.68 * swim_draw), side * 0.42 * swim_draw * swim)
	# Balanced lateral knee_out (1.65) in prone hips-local space flares knees cleanly outward for authentic frog/whip kick with zero skirt clip!
	var k_out := maxf(0.94 if riding_mount else 0.0, maxf(0.78 * climb_blend, maxf(0.36 * surf_blend, 1.38 * swim_draw * swim)))
	solve_leg(i,ankles[i],tilt*(1.-flight)*(1.-swim)*(1.-climb_blend)+toes, k_out)

func _smooth3(t: float) -> float:
	return AvatarCombatPoses.smooth3(t)

func _ease_out_cubic(t: float) -> float:
	return AvatarCombatPoses.ease_out_cubic(t)

func _sample_blade_combo(c: int, p: float) -> Dictionary:
	return AvatarCombatPoses.sample_blade_combo(c, p)

func _sample_gauntlet_combo(c: int, p: float) -> Dictionary:
	return AvatarCombatPoses.sample_gauntlet_combo(c, p)

func animate(dt: float, speed: float, air: bool, glide: bool, aim: bool, attack: float, combo: int, dodge: float, charge: float):
	clock += dt
	var ease := 1. if fresh else 1.-exp(-dt*14.)
	var quick := 1. if fresh else 1.-exp(-dt*24.)
	var delta_yaw := 0. if fresh else wrapf(rotation.y-previous_yaw,-PI,PI)
	previous_yaw = rotation.y
	turn = lerpf(turn,clampf(delta_yaw/(maxf(dt, 0.001)*6.),-1.,1.),ease)
	flight = lerpf(flight,float(air and not swimming and not climbing),quick)
	air_time = air_time + dt if (air and not swimming and not climbing) else 0.0
	wingspan = lerpf(wingspan,float(glide),ease)
	tuck = lerpf(tuck,dodge,quick)
	dodge_prog = clampf(dodge_prog + dt * 4.2, 0.0, 1.0) if dodge > 0.05 else 0.0
	swim = lerpf(swim,float(swimming),quick)
	var want_smove := clampf(maxf(speed, absf(rise) * 1.45) / 3.0, 0.0, 1.0) if swimming else 0.0
	swim_move = lerpf(swim_move, want_smove, 1.0 if fresh else 1.0 - exp(-dt * 6.5))
	if swim > 0.02:
		swim_phase += dt * lerpf(0.58, 1.32 + 0.45 * clampf((maxf(speed, absf(rise)) - 4.8) / 4.0, 0.0, 1.0), swim_move)
	climb_blend = lerpf(climb_blend, float(climbing), quick)
	tele_blend = lerpf(tele_blend, float(telekinesis_active), quick)
	crouch_blend = lerpf(crouch_blend, float(crouching and not air and not swimming and not climbing and not surfing and not prone), quick)
	prone_blend = lerpf(prone_blend, float(prone and not air and not swimming and not climbing and not surfing), quick)
	surf_blend = lerpf(surf_blend, float(surfing), quick)
	if surf_board:
		surf_board.visible = surf_blend > 0.12
		if surf_board.visible:
			surf_board.rotation = Vector3(-0.08 + surf_slope_pitch, 0.0, surf_slope_roll - turn * 0.24)
	settle = lerpf(settle,maxf(landing,clampf((pace-speed)*.07,0.,.5)),quick)
	landing = maxf(0.,landing-dt*4.6)
	var prev_p := pace
	pace = lerpf(pace,minf(speed,12.),ease)
	# Acceleration forward drive lean & sudden sprint-stop braking lean-back!
	var target_accel := clampf((speed - prev_p) * 0.065, -0.24, 0.20) * (1.0 - flight) * (1.0 - swim)
	accel_lean = lerpf(accel_lean, target_accel, 1.0 - exp(-dt * 11.0))
	var run := smoothstep(.05,5.8,pace)
	var sprint := smoothstep(6.5,11.8,pace)
	var cycle := 1.52+minf(pace,6.76)*.296+sprint*1.33
	if speed>.05:
		stride_dir = stride_dir.lerp(motion.normalized().rotated(rotation.y),quick)
		phase = fposmod(phase+minf(speed,12.)*dt/cycle*(1.-flight)*(1.-tuck),1.)
	var moving := run*(1.-flight)*(1.-swim)
	var wave := cos(TAU*phase+.47)*moving
	var bounce := -cos(TAU*phase*2.-1.43)*moving
	var breath := sin(clock*2.64)
	recoil = maxf(0., recoil - dt * 5.8)
	hurt_react = maxf(0., hurt_react - dt * 4.8)
	interact_pose = maxf(0., interact_pose - dt * 1.9)
	parry_pose = maxf(0., parry_pose - dt * 2.8)
	throw_pose = maxf(0., throw_pose - dt * 2.6)
	consume_pose = maxf(0., consume_pose - dt * 1.4)
	wave_pose = maxf(0., wave_pose - dt * 0.85)
	equip_anim = maxf(0., equip_anim - dt * 3.4)
	var i_arc := sin(PI * interact_pose)
	var p_arc := sin(PI * clampf(parry_pose, 0.0, 1.0))
	var th_arc := sin(PI * clampf(throw_pose, 0.0, 1.0))
	var cn_arc := sin(PI * clampf(consume_pose, 0.0, 1.0))
	var h_flinch := sin(PI * hurt_react)
	var w_arc := sin(PI * clampf(wave_pose, 0.0, 1.0))
	var eq_arc := sin(PI * clampf(equip_anim, 0.0, 1.0))
	if tier2_aura and tier2_aura.visible:
		var tp := 0.94 + 0.08 * sin(clock * 6.5)
		_align_tier2_aura(tp, clock * 3.8)

	var ranged := selected == 1 or selected >= 3
	var is_firearm := selected in [3, 4, 5]
	var is_bow := selected == 1
	var is_blade := selected == 0
	var is_fist := selected == 2

	# Edge-detect melee/cast strikes (works BOTH grounded AND mid-air — zero frozen aerial swings!)
	if not ranged and attack > 0.01 and wingspan < 0.25 and swim < 0.35:
		var new_hit := (not action_active) or (attack > prev_attack + 0.22) or (combo != prev_combo)
		if new_hit:
			action_active = true
			action_combo = combo
			action_time = 0.0
			action_dur = (0.56 if combo == 2 else 0.42) if is_blade else (0.46 if combo == 2 else 0.35)
		elif fresh:
			action_active = true
			action_combo = combo
			action_dur = (0.56 if combo == 2 else 0.42) if is_blade else (0.46 if combo == 2 else 0.35)
			action_time = clampf(1.0 - attack, 0.0, 0.95) * action_dur
	if action_active:
		if not fresh: action_time += dt
		if action_time >= action_dur or wingspan > 0.35 or swim > 0.5 or tuck > 0.5 or ranged:
			action_active = false
	prev_attack = attack
	prev_combo = combo

	var ready := ranged and (aim or attack>0. or charge>0. or recoil>.05) and not glide and not swimming
	ready_pose = lerpf(ready_pose, float(ready), quick)
	var in_combat := action_active or attack > 0.01 or ready or recoil > 0.05
	if in_combat:
		combat_stance = lerpf(combat_stance, 1.0, quick)
	else:
		combat_stance = maxf(0.0, combat_stance - dt * (1.8 if sprint > 0.4 else 0.48))

	var portrait := float(charm.visible)
	var swing := _strike_curve(attack)
	var swing_pos := maxf(0., swing)
	var land_squash := pow(clampf(landing, 0.0, 1.0), 1.35) * (1.0 - flight) * (1.0 - swim)

	# Determine athletic footwork stance & body pose per active combat/locomotion state
	var run_bank := turn * run * 0.14
	var hips_target := Vector3(-.06*moving - accel_lean * 0.45, -.124*wave, .045*wave + run_bank)
	var chest_target := Vector3(-.12*moving-.17*sprint - accel_lean * 0.85, .301*wave, -.14*turn+.05*wave - run_bank * 0.35)
	var head_target := Vector3(0.025*breath, .31*turn+.076*sin(clock*1.21), -.053*turn)
	var arm_targets := [
		Vector3(-wave*.79-.166, 0., -(.135+.034*breath)),
		Vector3(wave*.79-.166, 0., (.135+.034*breath)),
	]
	var elbow_targets := [.31+.81*moving-.086*breath, .31+.81*moving-.086*breath]
	var blade_rot := Vector3(-1.32, 0.0, -0.18)
	var hand_r_rot := Vector3.ZERO
	var blade_2h := 0.0
	stance_hip_drop = 0.0
	stance_feet = [Vector2(-0.14, 0.05), Vector2(0.14, -0.05)]

	# Default weapon-ready & active combat choreography (now supports BOTH grounded AND mid-air attacks!)
	if not charm.visible and swim < 0.2 and tuck < 0.2 and wingspan < 0.25:
		if is_blade:
			if action_active:
				var p_act := clampf(action_time / maxf(action_dur, 0.1), 0.0, 1.0)
				var st := _sample_blade_combo(action_combo, p_act)
				hips_target = st.hips_rot
				chest_target = st.chest_rot
				arm_targets[0] = st.arm_l
				arm_targets[1] = st.arm_r
				elbow_targets[0] = float(st.elb_l)
				elbow_targets[1] = float(st.elb_r)
				hand_r_rot = st.get("hand_r", Vector3.ZERO)
				blade_rot = st.blade_rot
				stance_hip_drop = float(st.hip_drop) * (1.0 - flight)
				blade_2h = float(st.two_hand)
				stance_feet = [st.foot_l, st.foot_r]
			else:
				# Sword carry overlay: poised outward-diagonal low-guard clear of pleated skirt at idle, trailing right-hip carry while running!
				var run_carry_arm := Vector3(-0.56 - 0.12 * sprint, 0.16, 0.46 + 0.10 * sprint)
				var idle_carry_arm := Vector3(-0.04 + 0.03 * breath, 0.16, 0.58 + 0.02 * breath)
				var ready_carry_arm := Vector3(0.24 + 0.04 * breath, -0.18, 0.42)
				arm_targets[1] = idle_carry_arm.lerp(ready_carry_arm, combat_stance).lerp(run_carry_arm, run)
				elbow_targets[1] = lerpf(lerpf(0.22, 0.64, combat_stance), 0.32, run)
				blade_rot = Vector3(-0.66, -0.34, -0.58).lerp(Vector3(-0.68, 0.12, -0.24), run)
				if combat_stance > 0.05 and run < 0.4:
					var w_st := combat_stance * (1.0 - run * 2.5)
					hips_target = hips_target.lerp(Vector3(-0.08, -0.22, 0.0), w_st)
					chest_target = chest_target.lerp(Vector3(-0.10, -0.16, 0.0), w_st)
					stance_hip_drop = 0.08 * w_st
					stance_feet = [Vector2(-0.14, 0.05).lerp(Vector2(-0.20, -0.26), w_st), Vector2(0.14, -0.05).lerp(Vector2(0.22, 0.24), w_st)]
		elif is_fist:
			if action_active:
				var p_act := clampf(action_time / maxf(action_dur, 0.1), 0.0, 1.0)
				var st := _sample_gauntlet_combo(action_combo, p_act)
				hips_target = st.hips_rot
				chest_target = st.chest_rot
				arm_targets[0] = st.arm_l
				arm_targets[1] = st.arm_r
				elbow_targets[0] = float(st.elb_l)
				elbow_targets[1] = float(st.elb_r)
				stance_hip_drop = float(st.hip_drop)
				stance_feet = [st.foot_l, st.foot_r]
			else:
				var w_box := maxf(combat_stance, 0.45 * (1.0 - run))
				hips_target = hips_target.lerp(Vector3(-0.10, -0.32, 0.0), w_box * (1.0 - run))
				chest_target = chest_target.lerp(Vector3(-0.12, -0.20, 0.0), w_box * (1.0 - run))
				arm_targets[0] = arm_targets[0].lerp(Vector3(0.92 + 0.04 * breath, 0.36, 0.22), w_box)
				arm_targets[1] = arm_targets[1].lerp(Vector3(0.92 - 0.04 * breath, -0.36, -0.22), w_box)
				elbow_targets[0] = lerpf(elbow_targets[0], 2.04, w_box)
				elbow_targets[1] = lerpf(elbow_targets[1], 2.04, w_box)
				stance_hip_drop = 0.10 * w_box * (1.0 - run)
				stance_feet = [Vector2(-0.18, -0.28), Vector2(0.22, 0.24)]
		elif is_bow:
			# Athletic side-bladed archery stance (hips -30 deg, chest -10 deg -> left arm extends cleanly, right elbow pulls straight back!)
			var w_bow := ready_pose
			hips_target = hips_target.lerp(Vector3(-0.04, -0.52, 0.02), w_bow * (1.0 - run * 0.7))
			chest_target = chest_target.lerp(Vector3(-0.02 + aim_pitch * 0.22 + recoil * 0.08, -0.18, -0.02), w_bow)
			stance_hip_drop = 0.07 * w_bow * (1.0 - run)
			stance_feet = [Vector2(-0.14, 0.05).lerp(Vector2(-0.20, -0.28), w_bow), Vector2(0.14, -0.05).lerp(Vector2(0.28, 0.24), w_bow)]
		elif is_firearm:
			# Athletic bladed tactical shooting stance (knees loaded, hips -20 deg, torso leaned into recoil)
			var w_aim := ready_pose
			hips_target = hips_target.lerp(Vector3(-0.08, -0.34, 0.0), w_aim * (1.0 - run * 0.7))
			chest_target = chest_target.lerp(Vector3(-0.12 + aim_pitch * 0.26 + recoil * 0.18, -0.20, -0.04), w_aim)
			stance_hip_drop = 0.09 * w_aim * (1.0 - run)
			stance_feet = [Vector2(-0.14, 0.05).lerp(Vector2(-0.18, -0.28), w_aim), Vector2(0.14, -0.05).lerp(Vector2(0.24, 0.24), w_aim)]
		elif selected >= ORBIT:
			var w_cast := maxf(ready_pose, swing_pos)
			# Resonance Bell: arm lifted forward-outward carrying bell by golden top ring; Orbit Disc: open-palm telekinetic hover clear in front!
			var idle_mystic_r := Vector3(0.58 + 0.04 * breath, -0.08, 0.34) if selected == BELL else Vector3(0.88 + 0.04 * breath, -0.14, 0.42)
			var cast_mystic_r := Vector3(1.18 + 0.42 * swing_pos + aim_pitch * 0.52, -0.14, 0.34)
			arm_targets[1] = idle_mystic_r.lerp(cast_mystic_r, w_cast)
			elbow_targets[1] = lerpf(0.68 if selected == BELL else 0.62, 0.42 + 0.18 * swing_pos, w_cast)
			arm_targets[0] = arm_targets[0].lerp(Vector3(0.46, 0.24, -0.34), w_cast)
			elbow_targets[0] = lerpf(elbow_targets[0], 1.15, w_cast)
			chest_target = chest_target.lerp(Vector3(-0.10, -0.24 + 0.36 * swing_pos, 0.0), w_cast)

	# Airborne (multi-phase jump & aerodynamic prone hang-gliding; preserves upper-body aerial attacks!)
	var bank := turn * (0.14 + 0.34 * wingspan)
	if flight > 0.01:
		var rise_n := clampf(rise / 7.5, -1.0, 1.0)
		var ascend := clampf(rise_n, 0.0, 1.0)
		var descend := clampf(-rise_n, 0.0, 1.0)
		var j_hips := Vector3(-0.10 + 0.06 * ascend - 0.08 * descend, 0.08 * ascend, bank)
		var j_chest := Vector3(-0.06 + 0.12 * ascend - 0.14 * descend, -0.14 * ascend, -0.12 * turn)
		var g_hips := Vector3(-0.08, 0.0, bank * 0.42) if hide_glider_wings else Vector3(-0.82, 0.0, bank * 1.35)
		var g_chest := Vector3(0.06, 0.0, -turn * 0.14) if hide_glider_wings else Vector3(-0.22, 0.0, -turn * 0.18)
		var air_upper_mask := flight * (1.0 - clampf(maxf(ready_pose, 0.85 if action_active and wingspan < 0.2 else 0.0), 0.0, 1.0))
		hips_target = hips_target.lerp(j_hips.lerp(g_hips, wingspan), flight * (0.55 if action_active and wingspan < 0.2 else 1.0))
		chest_target = chest_target.lerp(j_chest.lerp(g_chest, wingspan), air_upper_mask)
		var j_arm_l := Vector3(0.38 + 0.72 * ascend + 0.12 * descend, 0.12, -0.38 - 0.46 * descend)
		var j_arm_r := Vector3(-0.46 + 0.56 * descend, 0.14, 0.56 + 0.30 * descend)
		if hide_glider_wings and wingspan > 0.05:
			# Upright seated parafoil sky-drop pose: both arms raised naturally gripping left/right parafoil toggle risers!
			arm_targets[0] = arm_targets[0].lerp(Vector3(1.52, 0.24, -0.48), flight * wingspan)
			arm_targets[1] = arm_targets[1].lerp(Vector3(1.52, -0.24, 0.48), flight * wingspan)
			elbow_targets[0] = lerpf(elbow_targets[0], 0.72, flight * wingspan)
			elbow_targets[1] = lerpf(elbow_targets[1], 0.72, flight * wingspan)
		arm_targets[0] = arm_targets[0].lerp(j_arm_l, air_upper_mask * (1.0 - wingspan))
		arm_targets[1] = arm_targets[1].lerp(j_arm_r, air_upper_mask * (1.0 - wingspan))
		elbow_targets[0] = lerpf(elbow_targets[0], 1.15 * ascend + 0.52 * (1.0 - ascend), air_upper_mask * (1.0 - wingspan))
		elbow_targets[1] = lerpf(elbow_targets[1], 0.44, air_upper_mask * (1.0 - wingspan))
		if is_blade and not action_active:
			blade_rot = blade_rot.lerp(Vector3(-0.76, 0.12, -0.26), flight * (1.0 - wingspan))
		# Dedicated Meteor Plunge Attack downward-thrust silhouette (centered 2H grip well within left-arm IK reach + vertical downward blade!)
		if plunging:
			hips_target = Vector3(-0.56, 0.12, 0.0)
			chest_target = Vector3(-0.42, -0.14, 0.0)
			arm_targets[1] = Vector3(0.68, -0.32, -0.36)
			arm_targets[0] = Vector3(0.62, 0.32, 0.28)
			elbow_targets[1] = 0.36
			elbow_targets[0] = 0.42
			blade_rot = Vector3(0.0, 0.0, -1.55)
			blade_2h = 0.95 if is_blade else 0.0

	# Athletic directional dodge lunge
	if tuck > 0.01:
		var d_local := stride_dir if stride_dir.length_squared() > 0.01 else Vector2.UP
		var d_fwd := clampf(-d_local.y, -0.5, 1.0)
		var d_side := clampf(d_local.x, -1.0, 1.0)
		var d_twist := 0.42 if d_side >= 0.0 else -0.42
		hips_target = hips_target.lerp(Vector3(-0.42 * maxf(0.35, d_fwd), d_twist * 0.55, -0.32 * d_side), tuck)
		chest_target = chest_target.lerp(Vector3(-0.34, d_twist * 0.75, -0.18 * d_side), tuck)
		arm_targets[0] = arm_targets[0].lerp(Vector3(0.82, 0.24, -0.34), tuck)
		arm_targets[1] = arm_targets[1].lerp(Vector3(-0.68, 0.18, 0.62), tuck)
		elbow_targets[0] = lerpf(elbow_targets[0], 1.18, tuck)
		elbow_targets[1] = lerpf(elbow_targets[1], 0.42, tuck)
		blade_rot = blade_rot.lerp(Vector3(-0.92, 0.14, -0.22), tuck)

	# Natural BotW / Genshin Swimming: Upright Gentle Water-Treading (idle) <-> Streamlined Horizontal Breaststroke (moving)!
	if swim > 0.01:
		var sph := fposmod(swim_phase, 1.0)
		var scull := sin(clock * 2.4)
		# Idle upright treading arms (soft underwater chest-depth sculling)
		var idle_l := Vector3(0.48 + 0.10 * scull, 0.18, -0.56 - 0.22 * scull)
		var idle_r := Vector3(0.48 + 0.10 * scull, -0.18, 0.56 + 0.22 * scull)
		var idle_elb := 0.96 - 0.10 * scull
		# True heart-shaped 4-phase hydrodynamic breaststroke in prone (-78 deg) body space:
		# 1) 0.00..0.24 Streamline Glide (arms arrow-straight ahead underwater, rz=3.00, rx=-0.34)
		# 2) 0.24..0.52 Wide Shoulder-Line Catch & Outsweep (rz: 3.00 -> 1.76 — stops at shoulder line, NEVER touches skirt/thighs!)
		# 3) 0.52..0.76 Compact Under-Chest Insweep & Tuck (hands gather neatly beneath sternum, rz: 1.76 -> 2.48, elb peaks 1.48!)
		# 4) 0.76..1.00 Forward Shoot into Streamline (elbows extend straight ahead underwater, rx stays <= -0.22 so arms NEVER lift above head!)
		var s_rx := -0.34
		var s_ry := 0.0
		var s_rz := 2.98
		var s_elb := 0.08
		if sph < 0.18:
			var k := _smooth3(sph / 0.18)
			s_rx = lerpf(-0.32, -0.36, k)
			s_ry = 0.0
			s_rz = lerpf(2.94, 3.00, k)
			s_elb = lerpf(0.14, 0.06, k)
		elif sph < 0.44:
			var k := _smooth3((sph - 0.18) / 0.26)
			var mid := sin(k * PI)
			s_rx = lerpf(-0.36, -0.52, mid)
			s_ry = 0.28 * mid
			s_rz = lerpf(3.00, 1.78, k)
			s_elb = lerpf(0.06, 0.96, k)
		elif sph < 0.70:
			var k := _smooth3((sph - 0.44) / 0.26)
			var mid := sin(k * PI)
			# Crisp under-chest insweep & gather: elbows fold tightly beneath sternum before forward shoot!
			s_rx = lerpf(-0.42, -0.18, mid)
			s_ry = lerpf(0.14, -0.44, mid)
			s_rz = lerpf(1.78, 2.54, k)
			s_elb = lerpf(0.96, 1.62, mid) if k < 0.55 else lerpf(1.62, 0.84, (k - 0.55) / 0.45)
		else:
			var k := _smooth3((sph - 0.70) / 0.30)
			# Compact underwater forward shoot straight into streamline glide
			s_rx = lerpf(-0.24, -0.32, k)
			s_ry = lerpf(-0.22, 0.0, k)
			s_rz = lerpf(2.54, 2.94, k)
			s_elb = lerpf(0.84, 0.14, k)
		var sw_posture := maxf(swim_move, 0.88 if underwater_dive else 0.0)
		var pull_surge := sin(clampf((sph - 0.24) / 0.36, 0.0, 1.0) * PI) if (sph >= 0.24 and sph <= 0.60) else 0.0
		var dive_pitch := clampf(rise * 0.08, -0.22, 0.28) * sw_posture
		var stroke_l := Vector3(s_rx, -s_ry, -s_rz)
		var stroke_r := Vector3(s_rx,  s_ry,  s_rz)
		var sw_hips := Vector3(clampf(lerpf(-0.14, -1.38 + 0.06 * pull_surge + dive_pitch, sw_posture), -1.44, 0.10), sin(clock * 1.4) * 0.05 * (1.0 - sw_posture), -turn * 0.18 * sw_posture)
		var sw_chest := Vector3(lerpf(0.08, 0.14 + 0.10 * pull_surge + dive_pitch * 0.20, sw_posture), 0.0, -turn * 0.10 * sw_posture)
		var sw_head := Vector3(lerpf(0.05, 0.72 + 0.14 * pull_surge, sw_posture), 0.0, 0.0)
		hips_target = hips_target.lerp(sw_hips, swim)
		chest_target = chest_target.lerp(sw_chest, swim)
		head_target = head_target.lerp(sw_head, swim)
		arm_targets[0] = arm_targets[0].lerp(idle_l.lerp(stroke_l, sw_posture), swim)
		arm_targets[1] = arm_targets[1].lerp(idle_r.lerp(stroke_r, sw_posture), swim)
		elbow_targets[0] = lerpf(elbow_targets[0], lerpf(idle_elb, s_elb, sw_posture), swim)
		elbow_targets[1] = lerpf(elbow_targets[1], lerpf(idle_elb, s_elb, sw_posture), swim)

	# BotW Full-Surface Free-Climbing 4-limb alternating hand-and-foot rock-wall & lateral shimmy climb!
	if climb_blend > 0.01:
		var cl := sin(climb_phase)
		var lat := clampf(climb_lateral, -1.0, 1.0)
		hips_target = hips_target.lerp(Vector3(-0.12, 0.14 * cl, 0.08 * cl - 0.14 * lat), climb_blend)
		chest_target = chest_target.lerp(Vector3(0.16, -0.18 * cl + 0.16 * lat, -0.06 * cl - 0.10 * lat), climb_blend)
		arm_targets[0] = arm_targets[0].lerp(Vector3(2.15 + 0.56 * cl, 0.18, -0.34 - 0.34 * maxf(0.0, -lat)), climb_blend)
		arm_targets[1] = arm_targets[1].lerp(Vector3(2.15 - 0.56 * cl, -0.18,  0.34 + 0.34 * maxf(0.0, lat)), climb_blend)
		elbow_targets[0] = lerpf(elbow_targets[0], 0.72 - 0.44 * cl, climb_blend)
		elbow_targets[1] = lerpf(elbow_targets[1], 0.72 + 0.44 * cl, climb_blend)

	# BotW Telekinesis / Ultrahand outstretched glowing left-hand manipulation stance!
	if tele_blend > 0.01 and climb_blend < 0.2:
		arm_targets[0] = arm_targets[0].lerp(Vector3(1.48 + aim_pitch * 0.65, 0.14, -0.18), tele_blend)
		elbow_targets[0] = lerpf(elbow_targets[0], 0.22, tele_blend)
		chest_target = chest_target.lerp(Vector3(-0.06 + aim_pitch * 0.15, 0.24, 0.0), tele_blend * 0.72)

	# Landing squash & hit flinch / interact overlay
	hips_target.x -= 0.18 * land_squash
	chest_target.x += -0.22 * land_squash + h_flinch * 0.28
	chest_target.y += i_arc * 0.14
	chest_target.z -= h_flinch * 0.14
	if portrait > 0.01:
		hips_target = hips_target.lerp(Vector3(0.0, 0.0, 0.042), portrait)
		chest_target = chest_target.lerp(Vector3(0.0, 0.11, -0.09), portrait)
		arm_targets[1] = Vector3(0.32 + 0.056 * breath, 0.14, 0.24)
		arm_targets[0] = Vector3(-0.38, -0.32, -0.31)
		elbow_targets[1] = 1.78 + 0.04 * breath
		elbow_targets[0] = 0.99
	if th_arc > 0.02 and flight < 0.35:
		# Athletic overhand grenade / stasis throw arc!
		arm_targets[1] = arm_targets[1].lerp(Vector3(lerpf(2.15, 0.55, 1.0 - throw_pose), -0.18, 0.32), th_arc * 0.92)
		elbow_targets[1] = lerpf(elbow_targets[1], lerpf(1.35, 0.22, 1.0 - throw_pose), th_arc * 0.92)
		chest_target.y = lerpf(chest_target.y, lerpf(-0.34, 0.38, 1.0 - throw_pose), th_arc * 0.72)
	elif cn_arc > 0.02 and flight < 0.25:
		# Bring-to-chest / mouth consume / medkit / coffee gesture!
		arm_targets[1] = arm_targets[1].lerp(Vector3(1.18, -0.52, -0.28), cn_arc * 0.90)
		elbow_targets[1] = lerpf(elbow_targets[1], 1.72, cn_arc * 0.90)
	elif p_arc > 0.02 and not ranged and flight < 0.25:
		# Crisp cross-chest defensive blade deflection guard for BotW/Sekiro perfect parry!
		arm_targets[1] = arm_targets[1].lerp(Vector3(1.12, -0.48, -0.32), p_arc * 0.94)
		elbow_targets[1] = lerpf(elbow_targets[1], 1.48, p_arc * 0.94)
		chest_target.y = lerpf(chest_target.y, -0.38, p_arc * 0.85)
		blade_rot = blade_rot.lerp(Vector3(0.15, 0.25, -0.65), p_arc * 0.92)
	elif i_arc > 0.02 and not action_active and flight < 0.2:
		arm_targets[1] = arm_targets[1].lerp(Vector3(1.08, 0.16, 0.22), i_arc * 0.85)
		elbow_targets[1] = lerpf(elbow_targets[1], 0.62, i_arc * 0.85)
	# Friendly greeting wave gesture (left hand raised beside cheek waving naturally!)
	if w_arc > 0.02 and not action_active and flight < 0.2 and swim < 0.2:
		var w_osc := sin(clock * 11.5) * 0.28
		arm_targets[0] = arm_targets[0].lerp(Vector3(1.88, 0.18, -0.62 + w_osc), w_arc * 0.92)
		elbow_targets[0] = lerpf(elbow_targets[0], 1.32 + w_osc * 0.45, w_arc * 0.92)
		chest_target.z += 0.06 * w_arc
	# Crisp weapon-draw equip flourish on weapon switch (1..8)
	if eq_arc > 0.02 and not action_active and flight < 0.2 and swim < 0.2:
		arm_targets[1] = arm_targets[1].lerp(Vector3(0.72, -0.45, -0.28), eq_arc * 0.65)
		elbow_targets[1] = lerpf(elbow_targets[1], 1.18, eq_arc * 0.65)
		chest_target.y -= 0.18 * eq_arc

	# Athletic forward Stealth Crouch (-X is forward lean in Godot -Z facing rig!)
	if crouch_blend > 0.01:
		hips_target.x -= 0.16 * crouch_blend
		chest_target.x -= 0.32 * crouch_blend
		arm_targets[0] = arm_targets[0].lerp(Vector3(0.42, 0.18, -0.30), crouch_blend * 0.58)
		arm_targets[1] = arm_targets[1].lerp(Vector3(0.42, -0.18, 0.30), crouch_blend * 0.58)
		elbow_targets[0] = lerpf(elbow_targets[0], 1.18, crouch_blend * 0.58)
		elbow_targets[1] = lerpf(elbow_targets[1], 1.18, crouch_blend * 0.58)
	# Dynamic forward-carving Snowboard Shield-Surfing stance (balanced counter-twist so rear knee NEVER crosses front thigh!)
	if surf_blend > 0.01:
		hips_target.x += (-0.14 + surf_slope_pitch * 0.55) * surf_blend
		hips_target.y += 0.36 * surf_blend
		hips_target.z += (surf_slope_roll * 0.45 - turn * 0.24) * surf_blend
		chest_target.x -= 0.18 * surf_blend
		chest_target.y -= 0.20 * surf_blend
		arm_targets[0] = arm_targets[0].lerp(Vector3(0.28, 0.12, -1.05), surf_blend * 0.85)
		arm_targets[1] = arm_targets[1].lerp(Vector3(0.28, -0.12, 1.05), surf_blend * 0.85)
		elbow_targets[0] = lerpf(elbow_targets[0], 0.35, surf_blend * 0.85)
		elbow_targets[1] = lerpf(elbow_targets[1], 0.35, surf_blend * 0.85)
	# Forward Equestrian Stag-Riding Posture (hands holding stag neck/reins with gallop bob & turn lean!)
	if riding_mount:
		var gallop_lean := clampf(pace * 0.016, 0.0, 0.20)
		var g_bob := sin(clock * 9.5) * clampf(pace * 0.01, 0.0, 0.07)
		hips_target = Vector3(-0.08 - gallop_lean * 0.35, 0.0, -turn * 0.14)
		chest_target = Vector3(-0.26 - gallop_lean + g_bob, 0.0, -turn * 0.10)
		arm_targets[0] = Vector3(0.56 + g_bob, 0.22, -0.10)
		arm_targets[1] = Vector3(0.56 + g_bob, -0.22, 0.10)
		elbow_targets[0] = 0.68
		elbow_targets[1] = 0.68
	# Compute live hip height (calibrated swimming waterline + clean surfboard deck clearance!)
	var swim_bob := (0.028 * sin(clock * 2.4) * (1.0 - swim_move) + 0.08 * swim_move) * swim
	var hip_y := 0.978 - 0.067 * moving + 0.036 * bounce + 0.005 * breath - 0.18 * tuck - 0.14 * settle - 0.20 * land_squash - 0.052 * sprint - stance_hip_drop - 0.24 * crouch_blend - 0.085 * surf_blend - (0.14 if riding_mount else 0.0) + 0.06 * wingspan + swim_bob
	hips.position = Vector3(0.031 * wave, hip_y, 0.0)
	pose(hips, hips_target, ease if not action_active else quick)
	pose(chest, chest_target, quick)
	# Counter-rotate head so eyes stay locked straight ahead onto target across bladed stances, glide, swim, and swings!
	var total_torso_y := hips.rotation.y + chest.rotation.y
	var total_torso_x := hips.rotation.x + chest.rotation.x
	var look_lock := maxf(ready_pose, maxf(combat_stance, maxf(wingspan, swim)))
	var h_x := -total_torso_x * (0.94 if swim > 0.2 else (0.78 if wingspan > 0.2 else 0.68)) + 0.025 * breath + 0.046 * portrait - h_flinch * 0.18 + (aim_pitch * 0.36 * ready_pose)
	var h_y := -total_torso_y * (0.90 if look_lock > 0.1 else 0.65) + 0.26 * turn * (1.0 - ready_pose) + 0.06 * sin(clock * 1.21) * (1.0 - ready_pose) + 0.41 * portrait
	var h_z := -(hips.rotation.z + chest.rotation.z) * 0.45 - 0.05 * turn + 0.093 * portrait
	head_target = Vector3(clampf(h_x, -0.55, 0.95), clampf(h_y, -1.20, 1.20), clampf(h_z, -0.35, 0.35))
	pose(head, head_target, quick if look_lock > 0.2 else ease)

	var blink := smoothstep(0.,.086,absf(fposmod(clock+.2,3.74)-3.48))
	for eye in eyes: eye.scale.y = maxf(.067,blink)
	sync_pro_face(blink, h_flinch)
	var scarf_lift := clampf(-rise / 16.0, -0.55, 1.45)
	move_costume(dt,clock,run,flight,turn,bounce,wave,portrait,scarf_lift,swim)

	for i in 2:
		var s := i*2.-1.
		step_leg(i,dt,moving,sprint,cycle)
		pose(arms[i], arm_targets[i], quick)
		pose(elbows[i], Vector3(elbow_targets[i], 0., 0.), quick)
		var closed := (i==1 or is_fist or is_bow or is_firearm or ready or wingspan > 0.2) and not charm.visible and not swimming
		pose(fingers[i], Vector3(0, 0, -s * (1.07 if closed else .16 + .22 * moving)), quick)
		for digit in fingers[i].get_children():
			var spread := digit.get_index()-1.5
			digit.rotation.x = spread*(.023 if closed else .108)
			digit.rotation.z = -s*(.18+.061*spread if closed else .067*sin(clock*2.+spread))
		pose(hems[i],Vector3(-.15-.46*run-.18*flight-.14*sin(clock*5.+i)+wave*.17*s,turn*.37,.084*s),ease)
		wings[i].visible = (not hide_glider_wings) and (glide or wingspan>.14)
		wings[i].scale = Vector3.ONE*maxf(.01,smoothstep(.08,.91,wingspan))
		if not glide and wingspan <= 0.055:
			wings[i].rotation = Vector3(.05*sin(clock*2.2),0.,-turn*.22)

	if bow_glow:
		var bow_aim_eff := ready_pose * (1.0 - tuck * 0.75)
		var show_bow := is_bow and (charge > 0.04 or bow_aim_eff > 0.35) and not charm.visible
		var draw_pull := clampf(charge, 0.0, 1.0) * bow_aim_eff if is_bow else 0.0
		# Straight taut bowstring at idle (z=0.050 between exact scaled bow_composite.glb tips y=±0.504, z=0.050) -> bends cleanly to right hand during draw!
		var draw_blend := smoothstep(0.08, 0.45, bow_aim_eff)
		var nock_z := lerpf(0.050, lerpf(0.18, 0.36, draw_pull), draw_blend)
		if bow_str_top and bow_str_bot:
			var nock_p := Vector3(0.026 * draw_blend, 0.034 * draw_blend, nock_z)
			for seg_pair in [[bow_str_top, Vector3(0.0, 0.504, 0.050)], [bow_str_bot, Vector3(0.0, -0.504, 0.050)]]:
				var smesh: MeshInstance3D = seg_pair[0]
				var tip_p: Vector3 = seg_pair[1]
				var seg_v := nock_p - tip_p
				var seg_len := maxf(0.05, seg_v.length())
				smesh.position = (tip_p + nock_p) * 0.5
				smesh.basis = art.from_y(seg_v).scaled_local(Vector3(0.0085, seg_len, 0.0085))
		bow_glow.visible = show_bow and charge > 0.04
		var arrow_len := 0.80
		var tip_z := nock_z - arrow_len
		if bow_glow.visible:
			var spark_sc := lerpf(0.68, 1.38, charge) * (1.0 + 0.16 * sin(clock * 24.0) * float(charge >= 0.90))
			bow_glow.scale = Vector3(0.026 * spark_sc, 0.026 * spark_sc, 0.095 * spark_sc)
			bow_glow.position = Vector3(0.026, 0.034, tip_z)
			bow_glow.rotation.z = clock * (5.0 + charge * 14.0)
		if bow_arrow:
			bow_arrow.visible = show_bow
			if show_bow:
				# Arrow sits cleanly ABOVE left hand on outer arrow-shelf (+0.026 X, +0.034 Y -> ZERO arrow-through-knuckles!)
				bow_arrow.position = Vector3(0.026, 0.034, nock_z - arrow_len * 0.5)
				bow_arrow.scale = Vector3(0.013, arrow_len, 0.013)
	if selected==ORBIT:
		gear[ORBIT].position = Vector3(0.0, 0.0, -0.12 * swing_pos)
		gear[ORBIT].rotation.z += dt * (1.76 + attack * 16.)
		if tier2_aura and tier2_aura.visible:
			tier2_aura.position = gear[ORBIT].position
	elif selected==BELL:
		gear[BELL].rotation.z = .18 * sin(clock * 3.6) + .74 * sin(attack * TAU)
	hand.visible = not charm.visible and not safe_interior and wingspan < .28 and swim < .31 and climb_blend < .25 and surf_blend < .25 and not riding_mount and br_tactical_weapon.is_empty() and prone_blend < 0.25
	for arm_n in elbows:
		var fst := arm_n.get_node_or_null("Fist") as Node3D
		if fst: fst.visible = (selected == 2) and hand.visible
	if charm.visible:
		charm.position = to_local(hand.global_position)+Vector3.UP*(.225+.019*sin(clock*3.2))
		charm.rotation = Vector3(.14*sin(clock*2.),clock*1.82,.21)
	rig.sync()

	# Compute live world-space eye-contact / target head look-at (smooth additive even over Mixamo Idle/Walk!)
	var target_look_add := Vector3.ZERO
	if look_target.is_finite() and not charm.visible and is_inside_tree() and wingspan < 0.2:
		var head_w := global_position + Vector3.UP * 1.48
		var to_lk := look_target - head_w
		if to_lk.length_squared() > 0.16 and to_lk.length_squared() < 260.0:
			var loc_lk := global_basis.transposed() * to_lk.normalized()
			if loc_lk.z < 0.35:
				var lk_yaw := clampf(atan2(-loc_lk.x, -loc_lk.z), -0.68, 0.68)
				var lk_pitch := clampf(asin(clampf(loc_lk.y, -0.5, 0.5)), -0.30, 0.34)
				target_look_add = Vector3(lk_pitch, lk_yaw, 0.0)
	head_look_smooth = head_look_smooth.lerp(target_look_add, 1.0 if fresh else 1.0 - exp(-dt * 9.5))

	# Detect strafing/backpedaling while aiming so lower body steps accurately instead of forward-walk moonwalking!
	var strafe_or_back := ready_pose > 0.22 and run > 0.15 and (-stride_dir.y < 0.45)
	var running_light_strike := action_active and action_combo < 2 and run > 0.45 and flight < 0.08
	# Build Layered Upper/Lower Body + Analytical IK options for live ProSciFiHero skeleton!
	var lower_mocap := (flight < 0.08 and swim < 0.08 and tuck < 0.08 and climb_blend < 0.08
		and crouch_blend < 0.08 and prone_blend < 0.08 and vault_blend < 0.08 and surf_blend < 0.08 and not riding_mount
		and (not action_active or running_light_strike)
		and not strafe_or_back and land_squash < 0.12 and hurt_react < 0.05 and not charm.visible
		and (run > 0.25 or (ready_pose < 0.15 and combat_stance < 0.25 and not is_fist)))
	var upper_mocap := 1.0 if (lower_mocap and ready_pose < 0.08 and tele_blend < 0.05 and not is_firearm and not is_fist and not is_bow and not action_active and combat_stance < 0.2 and w_arc < 0.05 and eq_arc < 0.05 and interact_pose < 0.05 and parry_pose < 0.05 and throw_pose < 0.05 and consume_pose < 0.05) else 0.0
	var w_mode := "blade"
	if is_bow: w_mode = "bow"
	elif is_firearm: w_mode = "rifle"
	elif is_fist: w_mode = "gauntlet"
	elif selected == ORBIT: w_mode = "orbit"
	elif selected == BELL: w_mode = "bell"
	var grip_l := 0.22
	var grip_r := 0.22
	if swimming:
		grip_l = 0.46; grip_r = 0.46
	elif not charm.visible:
		if wingspan > 0.2 or climb_blend > 0.2:
			grip_l = 0.92; grip_r = 0.92
		elif riding_mount:
			grip_l = 0.85; grip_r = 0.85
		elif surf_blend > 0.2:
			grip_l = 0.35; grip_r = 0.35
		elif w_arc > 0.2:
			grip_l = 0.10; grip_r = 0.86 if is_blade else 0.24
		elif is_blade:
			grip_r = 0.92; grip_l = 0.88 if blade_2h > 0.25 else 0.28
		elif is_fist:
			grip_l = 1.0; grip_r = 1.0
		elif is_bow:
			grip_l = 0.96; grip_r = 0.88 if ready_pose > 0.15 else 0.26
		elif is_firearm:
			grip_l = 0.94; grip_r = 0.96
		elif selected == BELL:
			grip_r = 0.98; grip_l = 0.24
		elif selected == ORBIT:
			grip_r = 0.22; grip_l = 0.24
		else:
			grip_r = 0.84; grip_l = 0.26

	# Terrain slope-foot grounding: project world surface normal into hero local frame for natural uphill/downhill ankle & pelvis compensation!
	var want_slope := Vector2.ZERO
	if terrain and not charm.visible and flight < 0.08 and swim < 0.08 and is_inside_tree():
		var n3: Vector3 = terrain.slope(Vector2(global_position.x, global_position.z))
		var loc_n := global_basis.transposed() * n3
		want_slope = Vector2(clampf(atan2(loc_n.z, maxf(0.25, loc_n.y)), -0.24, 0.24), clampf(atan2(-loc_n.x, maxf(0.25, loc_n.y)), -0.22, 0.22))
	slope_tilt = slope_tilt.lerp(want_slope, 1.0 if fresh else 1.0 - exp(-dt * 11.0))

	var opts := {
		"upper_mocap": upper_mocap,
		"arm_override_l": maxf(smoothstep(0.0, 0.25, w_arc), smoothstep(0.0, 0.25, tele_blend)),
		"arm_override_r": clampf(1.0 if ((is_blade or selected >= ORBIT) and not safe_interior and not charm.visible and swim < 0.2 and wingspan < 0.2) else maxf(maxf(smoothstep(0.0, 0.25, eq_arc), smoothstep(0.0, 0.25, i_arc)), maxf(smoothstep(0.0, 0.25, th_arc), smoothstep(0.0, 0.25, cn_arc))), 0.0, 1.0),
		"hand_rot_r": Vector3(0.0, 0.0, -0.32) if (selected == BELL and not action_active) else hand_r_rot,
		"head_look_add": head_look_smooth,
		"slope_tilt": slope_tilt,
		"grip_l": grip_l,
		"grip_r": grip_r,
		"weapon_mode": w_mode,
		"weapon_local_rot": blade_rot if is_blade else (Vector3.ZERO if selected == BELL else Vector3(-1.38, 0.0, 0.0)),
		"blade_2h_weight": blade_2h,
		"glider_active": (not hide_glider_wings) and (glide or wingspan > 0.055),
		"glider_ik": smoothstep(0.12, 0.82, wingspan) if ((not hide_glider_wings) and (glide or wingspan > 0.055)) else 0.0,
		"glider_bank": turn * 0.26,
		"glider_pitch": 0.06 + 0.04 * sin(clock * 2.2),
		"rise": rise,
		"turn": turn,
		"swim": swim,
		"swim_move": maxf(swim_move, 0.88 if underwater_dive else 0.0),
		"climb_w": climb_blend,
		"climb_phase": climb_phase,
		"riding_mount": riding_mount,
		"mount_bit_l": mount_bit_l,
		"mount_bit_r": mount_bit_r,
		"slash_active": is_blade and action_active and not charm.visible and wingspan < 0.25 and swim < 0.25 and flight < 0.12 and crouch_blend < 0.12 and prone_blend < 0.12 and vault_blend < 0.12 and not running_light_strike,
		"slash_norm": clampf((float(action_combo) + clampf(action_time / maxf(action_dur, 0.1), 0.0, 1.0)) / 3.0, 0.0, 0.999) if (is_blade and action_active) else 0.0,
		"stride_phase": phase,
	}

	# Post-spine Dual-Hand Analytical IK for Climbing (reads live shoulder height AFTER spine pose, 0-frame lag & inside 90% arm reach!)
	if climb_blend > 0.05 and not charm.visible:
		opts["climb_ik"] = {"phase": climb_phase, "lat": clampf(climb_lateral, -1.0, 1.0), "weight": climb_blend}
		opts["upper_mocap"] = 0.0
	# Post-spine Layer 1 Analytical IK for Olympic Heart-Shaped Breaststroke Swimming (zero Euler vertical arm droop!)
	elif swim > 0.15 and not charm.visible:
		var sw_w := swim * maxf(swim_move, 0.88 if underwater_dive else 0.0)
		if sw_w > 0.12:
			opts["swim_ik"] = {"phase": fposmod(swim_phase, 1.0), "weight": sw_w}
			opts["upper_mocap"] = 0.0
	# Dual-Hand Analytical IK for Firearms (both Lingfeng & Muyu reach foregrip < 0.03m with ZERO left-arm over-extension!)
	elif is_firearm and hand.visible:
		var kick_z := recoil * (0.045 if selected in [4, 5] else 0.024)
		var kick_p := recoil * (0.18 if selected in [4, 5] else 0.09)
		var gest_att := 1.0 - clampf(maxf(maxf(i_arc, th_arc), cn_arc), 0.0, 0.92)
		var fg_z := -0.23 if selected == 3 else (-0.21 if selected == 4 else -0.24)
		var aim_z := -0.175 if selected == 3 else (-0.215 if selected == 4 else -0.235)
		var aim_off := Vector3(0.132, 0.012, aim_z + kick_z)
		var carry_off := Vector3(0.112, -0.118, -0.185)
		var aim_rot := Vector3(aim_pitch + kick_p, 0.0, 0.0)
		var carry_rot := Vector3(-0.24, 0.48, 0.12)
		var tuck_off := Vector3(0.13, -0.17, -0.15)
		var base_off := carry_off.lerp(aim_off, ready_pose).lerp(tuck_off, tuck * 0.75)
		var gun_anchor := {
			"offset": base_off,
			"rot": carry_rot.lerp(aim_rot, ready_pose),
			"aim_w": ready_pose * (1.0 - tuck * 0.65),
			# Fallback wrist targets for legacy un-socketed firearms
			"grip_r": Vector3(0.042, -0.068, 0.068),
			"grip_l": Vector3(-0.045, -0.036, fg_z + 0.025),
			"roll_r": -0.25,
			"roll_l": -1.25,
			"pole_r": Vector3(0.58, -0.82, 0.34),
			"pole_l": Vector3(-0.22, -0.96, 0.22),
			"weight": gest_att * (1.0 - tuck * 0.65) * lerpf(1.0 - flight * 0.65, 1.0, ready_pose),
		}
		# Live 6-DOF Paired-Socket upgrade: if weapon GLB carries Blender-authored Socket_GripR/L, drive directly!
		if selected >= 0 and selected < gear.size() and is_instance_valid(gear[selected]):
			var sock_r := CORE_SOCKET.find_socket(gear[selected], CORE_SOCKET.GRIP_R)
			var sock_l := CORE_SOCKET.find_socket(gear[selected], CORE_SOCKET.GRIP_L)
			if sock_r != null and sock_l != null:
				gun_anchor["grip_r_xf"] = CORE_SOCKET.node_transform_in(sock_r, hand)
				gun_anchor["grip_l_xf"] = CORE_SOCKET.node_transform_in(sock_l, hand)
		opts["gun_anchor"] = gun_anchor
		opts["upper_mocap"] = 0.0 if ready_pose > 0.1 else (0.35 if lower_mocap else 0.0)
	# Dual-Hand Analytical IK for Composite Bow (matches hand.visible cutoffs -> ZERO 1-frame dodge/glide/swim pop!)
	elif is_bow and hand.visible:
		var gest_att_b := 1.0 - clampf(maxf(maxf(i_arc, th_arc), cn_arc), 0.0, 0.92)
		opts["bow_anchor"] = {
			"aim_w": ready_pose * (1.0 - tuck * 0.75),
			"charge": charge,
			"pitch": aim_pitch,
			"weight": gest_att_b * (1.0 - tuck * 0.65) * lerpf(1.0 - flight * 0.65, 1.0, ready_pose),
		}
		opts["upper_mocap"] = 0.0 if ready_pose > 0.1 else (0.65 if lower_mocap else 0.0)

	sync_pro_rig(pace, lower_mocap, 0.0 if fresh else dt, not charm.visible, opts)
	AvatarTacticalRig.apply_post_rig(self, 0.0 if fresh else dt, opts)
	var trail_on := is_blade and (plunging or (action_active and action_time >= action_dur * 0.16 and action_time <= action_dur * 0.60)) and not charm.visible
	_update_blade_trail(dt, trail_on, plunging or action_combo == 2)
	fresh = false
