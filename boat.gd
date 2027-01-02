extends Node3D

const Art = preload("res://platform/render/art.gd")
const Island = preload("res://island.gd")
const BOAT_GLB = preload("res://assets/world/yacht_cruiser.glb")
const HYDROFOIL_SCENE = preload("res://assets/vehicles/yacht_hydrofoil_pro.glb")
const HERO_SCENES = [preload("res://assets/chars/lingfeng_pro.glb"), preload("res://assets/chars/muyu_pro.glb")]
const CORE_SOCKET = preload("res://core/contracts/socket_contract.gd")
const CORE_IK = preload("res://core/ik/socket_arm_ik.gd")
const ANIME_SHADER = preload("res://shaders/anime_char.gdshader")
const ANIME_OPAQUE_SHADER = preload("res://shaders/anime_char_opaque.gdshader")
static var _yacht_glass_mat: StandardMaterial3D = null
static var _yacht_hull_mats := {}

static func clear_caches():
	_yacht_glass_mat = null
	_yacht_hull_mats.clear()

var art := Art.new()
var hull: Node3D
var collar_node: Node3D
var jets: Array[Node3D] = []
var pilot_seat: Node3D
var pilot_key := Vector2i(-1, -1)

var yaw := 0.0
var speed := 0.0
var steering := 0.0
var boat_slip := 0.0
var juice := 100.0
var boosting := false
var wake_acc := 0.0
var spray_acc := 0.0
var clock := 0.0

func _ready():
	art.outline = false
	hull = art.node(self)
	var inst: Node3D = BOAT_GLB.instantiate()
	# Full-scale cabin proportion (0.86m deck-to-roof clearance: deck floor=0.917m, roof underside=1.777m -> full seated pedestal legs + boots visible above deck & crown 6cm below roof!)
	inst.scale = Vector3(0.74, 0.86, 0.74)
	inst.position = Vector3(0.0, -0.82, 0.0)
	for mi_n in inst.find_children("*", "MeshInstance3D", true, false):
		var mi := mi_n as MeshInstance3D
		if not mi or not mi.mesh: continue
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.visibility_range_end = 1100.0
		for s in mi.mesh.get_surface_count():
			var bm := mi.mesh.surface_get_material(s)
			if bm is StandardMaterial3D:
				var mlow := bm.resource_name.to_lower()
				if "glass" in mlow or "window" in mlow:
					if _yacht_glass_mat == null:
						_yacht_glass_mat = StandardMaterial3D.new()
						_yacht_glass_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
						_yacht_glass_mat.albedo_color = Color(0.08, 0.22, 0.34, 0.30)
						_yacht_glass_mat.roughness = 0.06
						_yacht_glass_mat.metallic = 0.25
						_yacht_glass_mat.clearcoat_enabled = true
						_yacht_glass_mat.clearcoat = 0.92
						_yacht_glass_mat.clearcoat_roughness = 0.04
					mi.set_surface_override_material(s, _yacht_glass_mat)
				else:
					var mkey := bm.resource_name if not bm.resource_name.is_empty() else (bm as StandardMaterial3D).albedo_color.to_html(false)
					if not _yacht_hull_mats.has(mkey):
						# Preserve yacht_cruiser.glb PBR wood-grain teak, leather, navy gelcoat; replace shiny diamond-plate helm dash with clean matte marine console!
						var hm := (bm as StandardMaterial3D).duplicate() as StandardMaterial3D
						if "helmdash" in mlow or "dash" in mlow:
							hm.albedo_texture = null
							hm.normal_enabled = false
							hm.albedo_color = Color(0.11, 0.14, 0.18)
							hm.roughness = 0.64
							hm.metallic = 0.14
						elif "leather" in mlow or "seat" in mlow or "cushion" in mlow:
							# Rich dark marine-navy stitched leather seats so captain's chair reads crisply against white gelcoat deck!
							hm.albedo_color = Color(0.16, 0.22, 0.30)
							hm.roughness = 0.56
							hm.metallic = 0.04
						elif "gelcoat" in mlow or "navy" in mlow:
							hm.roughness = 0.18
							hm.clearcoat_enabled = true
							hm.clearcoat = 0.92
							hm.clearcoat_roughness = 0.05
						elif "warmglow" in mlow:
							hm.emission_enabled = false
							hm.albedo_color = Color(0.86, 0.88, 0.90)
						elif "portred" in mlow or "stbdgreen" in mlow:
							hm.emission_enabled = false
							hm.albedo_color = Color(0.18, 0.24, 0.30)
							hm.roughness = 0.28
							hm.metallic = 0.65
						_yacht_hull_mats[mkey] = hm
					mi.set_surface_override_material(s, _yacht_hull_mats[mkey])
	hull.add_child(inst)
	# Sculpted Pacific Hydrofoil Carbon-Titanium Wings, Chrome-Bezel Marine Nav Pods & Machined Stern Hydro-Jet Nozzles!
	var hf_inst := HYDROFOIL_SCENE.instantiate() as Node3D
	hf_inst.name = "YachtHydrofoilPro"
	for mn in hf_inst.find_children("*", "MeshInstance3D", true, false):
		var mi := mn as MeshInstance3D
		if mi and mi.mesh:
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mi.visibility_range_end = 900.0
			# Keep submerged hydrofoil wings sleek matte dark carbon-navy so no bright white silhouette flashes under the stern!
			for s in mi.mesh.get_surface_count():
				var fm := mi.mesh.surface_get_material(s)
				if fm is StandardMaterial3D:
					var fn := fm.resource_name.to_lower()
					if "foilcarbon" in fn or "foilcyan" in fn:
						var df := (fm as StandardMaterial3D).duplicate() as StandardMaterial3D
						df.albedo_color = Color(0.08, 0.14, 0.20) if "carbon" in fn else Color(0.14, 0.42, 0.56)
						df.roughness = 0.42
						df.metallic = 0.35
						df.emission_enabled = false
						mi.set_surface_override_material(s, df)
	hull.add_child(hf_inst)
	# Organic animated foaming waterline contact collar locked strictly onto ocean surface (NEVER floats 0.65m aloft when planing!)
	var collar_mat := ShaderMaterial.new()
	collar_mat.shader = preload("res://shaders/boat_collar.gdshader")
	collar_node = art.mesh_node(self, art.shapes.flat, collar_mat, Vector3(0.0, 0.04, 0.15))
	collar_node.scale = Vector3(3.45, 1.0, 9.6)
	collar_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var plume_mat := ShaderMaterial.new()
	plume_mat.shader = preload("res://shaders/boat_plume.gdshader")
	for side: float in [-0.62, 0.62]:
		var jpiv := art.node(hull, Vector3(side, 0.32, 4.46))
		var plume := art.mesh_node(jpiv, art.shapes.cone, plume_mat, Vector3(0.0, 0.0, 0.50))
		plume.rotation = Vector3(PI * 0.5, 0., 0.)
		plume.scale = Vector3(0.40, 1.0, 0.40)
		plume.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		jpiv.visible = false
		jets.append(jpiv)
	# Centered cleanly on Blender-authored Socket_SeatHips of YachtHelmPro (ZERO crude double-chair BoxMeshes!)
	var sock_seat := CORE_SOCKET.find_socket(hull, CORE_SOCKET.SEAT_HIPS)
	var seat_origin := CORE_SOCKET.node_transform_in(sock_seat, hull).origin if sock_seat != null else Vector3(0.40, 1.28, -0.61)
	pilot_seat = art.node(hull, Vector3(seat_origin.x, 0.40, seat_origin.z))
	pilot_seat.set_meta("seat_hips_y", seat_origin.y)
	pilot_seat.visible = false

static func _skel_to_ancestor(skel: Skeleton3D, ancestor: Node) -> Transform3D:
	return CORE_SOCKET.node_transform_in(skel, ancestor as Node3D)

static func _solve_pilot_arm_ik(skel: Skeleton3D, skel_in_hull: Transform3D, is_right: bool, target_hull: Vector3, pole_hull: Vector3, wrist_roll := 0.0):
	CORE_IK.solve_arm_to_target(skel, skel_in_hull, is_right, target_hull, pole_hull, 1.0, wrist_roll, true)

func _pose_pilot_hands(pskel: Skeleton3D):
	if not is_instance_valid(pskel): return
	var skel_xf := _skel_to_ancestor(pskel, hull)
	# Drive yacht helm wheel directly from Blender-authored Socket_WheelL/R inside yacht_cruiser.glb!
	var wheel_c := Vector3(0.320, 1.414, -0.730)
	var r_rim := 0.135
	var sock_wl := CORE_SOCKET.find_socket(hull, CORE_SOCKET.WHEEL_L)
	var sock_wr := CORE_SOCKET.find_socket(hull, CORE_SOCKET.WHEEL_R)
	if sock_wl != null and sock_wr != null:
		var wl := CORE_SOCKET.node_transform_in(sock_wl, hull).origin
		var wr := CORE_SOCKET.node_transform_in(sock_wr, hull).origin
		wheel_c = (wl + wr) * 0.5
		r_rim = maxf(0.10, wl.distance_to(wr) * 0.5)
	var ang := steering * 0.55
	var ca := cos(ang); var sa := sin(ang)
	# Place wrists 3.8cm aft of wheel rim so scaled closed gloved fists wrap DEAD-CENTER around 9 & 3 o'clock dark leather grips!
	var grip_l := wheel_c + Vector3(-r_rim * ca, r_rim * sa, 0.038)
	var grip_r := wheel_c + Vector3( r_rim * ca, -r_rim * sa, 0.038)
	_solve_pilot_arm_ik(pskel, skel_xf, false, grip_l, Vector3(-0.62, -0.82, 0.25), -0.35)
	_solve_pilot_arm_ik(pskel, skel_xf, true, grip_r, Vector3(0.62, -0.82, 0.25), -0.35)

func set_pilot(active: bool, runner_id := 0, outfit_id := 0):
	if not pilot_seat: return
	pilot_seat.visible = active
	if not active: return
	var key := Vector2i(runner_id, outfit_id)
	if pilot_key == key and pilot_seat.get_child_count() > 0: return
	pilot_key = key
	for ch in pilot_seat.get_children(): ch.queue_free()
	var sc: Node3D = HERO_SCENES[clampi(runner_id, 0, HERO_SCENES.size() - 1)].instantiate()
	var p_sc := 0.64
	sc.scale = Vector3.ONE * p_sc
	pilot_seat.add_child(sc)
	# Pose pilot seated cleanly ON the pedestal Captain's Chair (hips Y=1.22m, full thighs/knees/shins/boots resting cleanly ON y=0.917m deck, crown 6cm BELOW 1.777m hardtop roof!)
	var skels := sc.find_children("*", "Skeleton3D", true, false)
	if not skels.is_empty():
		var pskel := skels[0] as Skeleton3D
		pskel.reset_bone_poses()
		var h_idx := pskel.find_bone("J_Bip_C_Hips")
		if h_idx >= 0:
			var hips_rest_y := pskel.get_bone_global_rest(h_idx).origin.y
			var seat_hy: float = float(pilot_seat.get_meta("seat_hips_y", 1.28))
			# Seat hips cleanly ON TOP of sculpted YachtHelmPro pedestal cushion (boots flush on y=0.917m deck, crown cleanly below 1.777m hardtop roof!)
			sc.position = Vector3(0.0, (seat_hy - pilot_seat.position.y) - hips_rest_y * p_sc, 0.0)
		var pose_b := func(bname: String, euler_deg: Vector3):
			var idx := pskel.find_bone(bname)
			if idx >= 0:
				var rest_q := pskel.get_bone_rest(idx).basis.get_rotation_quaternion()
				pskel.set_bone_pose_rotation(idx, rest_q * Quaternion.from_euler(Vector3(deg_to_rad(euler_deg.x), deg_to_rad(euler_deg.y), deg_to_rad(euler_deg.z))))
		pose_b.call("J_Bip_L_UpperLeg", Vector3(84., 0., -8.))
		pose_b.call("J_Bip_R_UpperLeg", Vector3(84., 0., 8.))
		pose_b.call("J_Bip_L_LowerLeg", Vector3(-76., 0., 0.))
		pose_b.call("J_Bip_R_LowerLeg", Vector3(-76., 0., 0.))
		pose_b.call("J_Bip_L_Foot", Vector3(-8., 0., 0.))
		pose_b.call("J_Bip_R_Foot", Vector3(-8., 0., 0.))
		pose_b.call("J_Bip_C_Spine", Vector3(-4., 0., 0.))
		_pose_pilot_hands(pskel)
		# Curl all 30 fingers firmly around the stainless helm wheel (ZERO flat starfish hands!)
		const P_FINGERS := ["Index", "Middle", "Ring", "Little", "Thumb"]
		for bi in pskel.get_bone_count():
			var bname := pskel.get_bone_name(bi)
			if bname.ends_with("_end"): continue
			var s_f := -1.0 if "_L_" in bname else (1.0 if "_R_" in bname else 0.0)
			if s_f == 0.0: continue
			for fname in P_FINGERS:
				if fname in bname:
					var seg := 2 if bname.ends_with("3") else (1 if bname.ends_with("2") else 0)
					var rq_f := pskel.get_bone_rest(bi).basis.get_rotation_quaternion()
					var kf := float([0.78, 1.02, 0.72][seg]) * 0.94
					var dq_f := Quaternion.from_euler(Vector3(-0.36 * kf, s_f * 0.48 * kf, -s_f * 0.34 * kf)) if fname == "Thumb" else Quaternion.from_euler(Vector3(0.0, 0.0, -s_f * kf))
					pskel.set_bone_pose_rotation(bi, rq_f * dq_f)
					break
		# Fold ALL seated skirt panels cleanly UP onto lap/backrest via exact orthonormalized rest-pose geometry (ZERO skirt poking underneath chair cushion!)
		for bi in pskel.get_bone_count():
			var bname := pskel.get_bone_name(bi).to_lower()
			if "skirt" not in bname or bname.ends_with("_end"): continue
			var g_rs := pskel.get_bone_global_rest(bi)
			var g_bs := g_rs.basis.orthonormalized()
			var d0_s := (g_bs.y if g_bs.y.y < 0.0 else -g_bs.y).normalized()
			var d_tgt_s := Vector3(g_rs.origin.x * 1.4, 0.22, -0.95 if g_rs.origin.z < 0.02 else 0.72).normalized()
			var q_arm_s := Quaternion(d0_s, d_tgt_s).normalized()
			var br_s := g_bs.get_rotation_quaternion().normalized()
			var ql_s := (br_s.inverse() * q_arm_s * br_s).normalized()
			var rq_s := pskel.get_bone_rest(bi).basis.orthonormalized().get_rotation_quaternion().normalized()
			var qf_s := (rq_s * ql_s).normalized()
			if qf_s.is_finite():
				pskel.set_bone_pose_rotation(bi, qf_s)
		pilot_seat.set_meta("skel", pskel)
		pilot_seat.set_meta("head", pskel.find_bone("J_Bip_C_Head"))
		pilot_seat.set_meta("spine", pskel.find_bone("J_Bip_C_Spine"))
	var sk := SkywakeCosmetics.skin_cfg(outfit_id)
	var sk_rec := bool(sk.recolor)
	var sk_p := Color(String(sk.primary)); var sk_a := Color(String(sk.accent)); var sk_h := Color(String(sk.hair)); var sk_l := Color(String(sk.legs))
	for mi_n in sc.find_children("*", "MeshInstance3D", true, false):
		var mi := mi_n as MeshInstance3D
		if not mi or not mi.mesh: continue
		if "skywake" in mi.name.to_lower() or "aero" in mi.name.to_lower():
			mi.visible = false
			continue
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		for s in mi.mesh.get_surface_count():
			var m := mi.mesh.surface_get_material(s)
			if not m is StandardMaterial3D: continue
			var src_m := m as StandardMaterial3D
			var mlow := src_m.resource_name.to_lower()
			var use_a := src_m.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED or "lash" in mlow or "brow" in mlow or "eyeline" in mlow or "highlight" in mlow or "extra" in mlow or "hair" in mlow
			var sm := ShaderMaterial.new()
			sm.shader = ANIME_SHADER if use_a else ANIME_OPAQUE_SHADER
			sm.set_shader_parameter("has_tex", src_m.albedo_texture != null)
			if src_m.albedo_texture: sm.set_shader_parameter("albedo_tex", src_m.albedo_texture)
			if use_a: sm.set_shader_parameter("use_alpha", true)
			var mtype := 3 if ("eye" in mlow or "highlight" in mlow) else (2 if "hair" in mlow else (1 if ("skin" in mlow or "face" in mlow or "body" in mlow) else 0))
			var tint := src_m.albedo_color
			if mtype == 0 and sk_rec:
				sm.set_shader_parameter("skin_recolor", 1.0); sm.set_shader_parameter("skin_primary", sk_p); sm.set_shader_parameter("skin_accent", sk_a)
			elif mtype == 1 and sk_rec and "body" in mlow and "face" not in mlow:
				sm.set_shader_parameter("skin_recolor", 1.0); sm.set_shader_parameter("skin_legs", sk_l)
			elif mtype == 2 and sk_rec:
				tint = tint * sk_h
			sm.set_shader_parameter("albedo_tint", tint)
			sm.set_shader_parameter("mat_type", mtype)
			sm.set_shader_parameter("rough_val", 0.14 if mtype == 3 else (0.44 if mtype == 2 else 0.58))
			sm.set_shader_parameter("rim_strength", 0.34)
			mi.set_surface_override_material(s, sm)

func flat() -> Vector2:
	return Vector2(position.x, position.z)

func dock(world: Island, p: Vector2, facing := 0.0):
	yaw = facing
	speed = 0.0
	steering = 0.0
	boosting = false
	juice = 100.0
	var water_p := find_water_spot(world, p)
	position = Vector3(water_p.x, Island.SEA + 0.04, water_p.y)
	rotation = Vector3(0.0, yaw, 0.0)
	hull.rotation = Vector3.ZERO
	for j in jets: j.visible = false
	reset_physics_interpolation()

func _hull_blocked(world: Island, c_xz: Vector2, test_yaw: float, car_ref = null) -> bool:
	var hf := Vector2(-sin(test_yaw), -cos(test_yaw))
	for h_off: float in [4.2, 0.0, -4.0]:
		var pt := c_xz + hf * h_off
		if world.height(pt) > Island.SEA - 0.18 or world.blocked(pt, Island.SEA + 0.65, 1.55):
			return true
		if world.story and world.story.visible:
			if world.story.pier_floor_height(pt, Island.SEA + 2.5) > -1000.0:
				return true
			if bool(world.story.resolve_prop_collision(pt, Island.SEA + 0.55, 1.45).get("hit", false)):
				return true
		if world.has_meta("metropolis_ref"):
			var met_b = world.get_meta("metropolis_ref")
			if met_b != null and met_b.visible and met_b.slide_body(pt, Island.SEA + 0.55, 1.45).distance_squared_to(pt) > 0.002:
				return true
		if world.has_meta("shrines_ref"):
			var shr_b = world.get_meta("shrines_ref")
			if shr_b != null and shr_b.visible and shr_b.slide_body(pt, Island.SEA + 0.55, 1.45).distance_squared_to(pt) > 0.002:
				return true
		if car_ref != null and is_instance_valid(car_ref) and car_ref.visible and absf(car_ref.position.y - Island.SEA) < 2.6:
			if pt.distance_to(Vector2(car_ref.position.x, car_ref.position.z)) < 2.65:
				return true
	return false

func find_water_spot(world: Island, p: Vector2) -> Vector2:
	var deep_enough := func(c: Vector2) -> bool:
		return world.height(c) < Island.SEA - 0.85 and world.height(c + Vector2(0, 4.2)) < Island.SEA - 0.45 and world.height(c + Vector2(0, -4.2)) < Island.SEA - 0.45 and not _hull_blocked(world, c, yaw)
	if deep_enough.call(p):
		return p
	for r_step in range(1, 60):
		var rad := float(r_step) * 8.0
		for k in 16:
			var a := float(k) * TAU / 16.0
			var cand := p + Vector2(cos(a), sin(a)) * rad
			if deep_enough.call(cand):
				return cand
	# Guaranteed offshore deep-bay fallback (NEVER spawn buried inside mountain terrain!)
	var dir_reef := (Island.REEF_CENTER - p).normalized()
	if dir_reef.length_squared() < 0.01: dir_reef = Vector2(-1.0, 0.0)
	for step_i in range(1, 90):
		var cand2 := p + dir_reef * (float(step_i) * 14.0)
		if deep_enough.call(cand2):
			return cand2
	return Island.REEF_CENTER

func idle_bob(dt: float):
	clock += dt
	var swell := sin(clock * 2.1 + position.x * 0.05) * 0.10 + cos(clock * 1.7 + position.z * 0.04) * 0.08
	position.y = Island.SEA + 0.14 + swell
	if is_instance_valid(collar_node):
		collar_node.position = Vector3(0.0, (Island.SEA + 0.04) - position.y, 0.15)
	hull.rotation.x = lerpf(hull.rotation.x, cos(clock * 2.1 + position.x * 0.05) * 0.032, minf(1.0, dt * 4.0))
	hull.rotation.z = lerpf(hull.rotation.z, -sin(clock * 1.7 + position.z * 0.04) * 0.038, minf(1.0, dt * 4.0))

func sail(dt: float, throttle: float, steer: float, boost: bool, world: Island, fx = null, car_ref = null):
	clock += dt
	boosting = boost and throttle > 0.0 and juice > 4.0
	juice = clampf(juice + dt * (-22.0 if boosting else 14.5), 0.0, 100.0)
	var top_spd := 45.0 if boosting else 34.0
	if throttle > 0.0:
		speed = move_toward(speed, top_spd * throttle, dt * (28.0 if boosting else 18.5))
	elif throttle < 0.0:
		speed = move_toward(speed, -11.0, dt * 16.0)
	else:
		speed = move_toward(speed, 0.0, dt * (6.2 + absf(speed) * 0.14))
	steering = move_toward(steering, steer, dt * 8.5)
	var turn_auth := clampf(absf(speed) * 0.14 + 0.08, 0.08, 1.0)
	var yaw_rate := -steering * (1.72 if not boosting else 1.48) * turn_auth * (1.0 if speed >= -0.2 else -1.0)
	var prev_yaw := yaw
	yaw += yaw_rate * dt
	# Hydrodynamic lateral carving slip when turning at planing speed!
	boat_slip = lerpf(boat_slip, -yaw_rate * clampf(absf(speed) / 28.0, 0.0, 1.0) * 0.16, 1.0 - exp(-dt * 4.5))
	var dir := Vector2.UP.rotated(-yaw - boat_slip)
	var next := (flat() + dir * speed * dt).clamp(Vector2.ONE * (-Island.EDGE + 60.0), Vector2.ONE * (Island.EDGE - 60.0))
	# 3-point hull clearance against seabed, islands, piers, moored boats, bridge caissons, metropolis & parked cars!
	if _hull_blocked(world, next, yaw, car_ref):
		var cand_x := Vector2(next.x, position.z)
		var cand_z := Vector2(position.x, next.y)
		if not _hull_blocked(world, cand_x, yaw, car_ref):
			next = cand_x
			speed *= exp(-dt * 10.0)
		elif not _hull_blocked(world, cand_z, yaw, car_ref):
			next = cand_z
			speed *= exp(-dt * 10.0)
		else:
			next = flat()
			if _hull_blocked(world, next, yaw, car_ref):
				yaw = prev_yaw
			speed = move_toward(speed, -signf(speed) * minf(absf(speed) * 0.15, 2.5), dt * 28.0)
	var swell := sin(clock * 2.1 + next.x * 0.05) * 0.08 + cos(clock * 1.7 + next.y * 0.04) * 0.06
	var plane_lift := clampf(absf(speed) * 0.004, 0.0, 0.10)
	position = Vector3(next.x, Island.SEA + 0.02 + swell + plane_lift, next.y)
	rotation = Vector3(0.0, yaw, 0.0)
	if is_instance_valid(collar_node):
		collar_node.position = Vector3(0.0, (Island.SEA + 0.04) - position.y, 0.15)
	var pitch_planing := clampf(speed * 0.0058 + (0.04 if boosting else 0.0), -0.06, 0.22)
	var roll_bank := -steering * clampf(speed / 28.0, -0.55, 1.0) * 0.32
	hull.rotation.x = lerpf(hull.rotation.x, pitch_planing + cos(clock * 2.1 + next.x * 0.05) * 0.024, 1.0 - exp(-dt * 8.0))
	hull.rotation.z = lerpf(hull.rotation.z, roll_bank - sin(clock * 1.7 + next.y * 0.04) * 0.025, 1.0 - exp(-dt * 7.5))
	tick_pilot(dt)
	for j in jets:
		j.visible = boosting or speed > 14.0
		j.scale.z = (1.65 if boosting else 0.92) + 0.32 * sin(clock * 48.0)

	# Continuous V-shaped foaming turquoise-white ocean wake trail & twin stern spray plumes!
	if fx and absf(speed) > 4.2:
		var abs_s := absf(speed)
		wake_acc += abs_s * dt
		if wake_acc >= 3.2:
			wake_acc = 0.0
			var fwd3 := Vector3(dir.x, 0.0, dir.y)
			var stern := Vector3(position.x - fwd3.x * 4.65, Island.SEA + 0.04, position.z - fwd3.z * 4.65)
			var w_scale := clampf(0.55 + abs_s * 0.018, 0.58, 1.15)
			fx.water_wake(stern, fwd3, w_scale, clampf(0.18 + abs_s * 0.008, 0.20, 0.42))
		spray_acc += dt
		if spray_acc >= (0.045 if boosting else 0.085):
			spray_acc = 0.0
			var fwd3 := Vector3(dir.x, 0.0, dir.y)
			var right3 := fwd3.cross(Vector3.UP).normalized()
			var stern_base := Vector3(position.x - fwd3.x * 4.45, Island.SEA + 0.34, position.z - fwd3.z * 4.45)
			for side: float in [-0.98, 0.98]:
				var sp_pos := stern_base + right3 * side
				var sp_vel := -fwd3 * (abs_s * 0.16) + right3 * (side * 2.8) + Vector3.UP * clampf(abs_s * 0.09, 1.2, 3.6)
				fx.surface_spray(sp_pos, sp_vel, 4)
			# Twin V-shaped foaming bow-wave spray plumes cutting off the pointed bow at planing speed!
			if abs_s > 11.0:
				var bow_base := Vector3(position.x + fwd3.x * 3.85, Island.SEA + 0.28, position.z + fwd3.z * 3.85)
				for side: float in [-0.88, 0.88]:
					var b_pos := bow_base + right3 * side
					var b_vel := fwd3 * (abs_s * 0.18) + right3 * (side * 5.2) + Vector3.UP * clampf(abs_s * 0.08, 1.1, 2.8)
					fx.surface_spray(b_pos, b_vel, 4)
			if boosting:
				fx.burst_dir(stern_base, -fwd3 + Vector3.UP * 0.35, "88fbff", 4, 0.95, 0.55)

func tick_pilot(_dt: float):
	if not pilot_seat or not pilot_seat.visible: return
	var pskel: Skeleton3D = pilot_seat.get_meta("skel", null) as Skeleton3D
	if not is_instance_valid(pskel): return
	var hb: int = int(pilot_seat.get_meta("head", -1))
	var sp: int = int(pilot_seat.get_meta("spine", -1))
	var breathe := sin(clock * 2.4) * 0.025
	var lean := clampf(speed / 36.0, 0.0, 1.0) * 0.05
	if hb >= 0:
		var rqh := pskel.get_bone_rest(hb).basis.get_rotation_quaternion()
		pskel.set_bone_pose_rotation(hb, rqh * Quaternion.from_euler(Vector3(breathe * 0.6, -steering * 0.32, -steering * 0.12)))
	if sp >= 0:
		var rqs := pskel.get_bone_rest(sp).basis.get_rotation_quaternion()
		pskel.set_bone_pose_rotation(sp, rqs * Quaternion.from_euler(Vector3(deg_to_rad(-4.0) - lean + breathe, 0.0, -steering * 0.10)))
	# Analytical 2-bone arm IK keeping BOTH palms locked onto the turning stainless yacht wheel rim!
	_pose_pilot_hands(pskel)
