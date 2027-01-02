extends Node3D

const Art = preload("res://platform/render/art.gd")
const Island = preload("res://island.gd")
const SUPERCAR = preload("res://assets/vehicles/supercar.glb")
const SEDAN_SCENE = preload("res://assets/world/traffic_sedan.glb")
const SUV_SCENE = preload("res://assets/world/coastal_suv.glb")
const POLICE_LIGHTBAR_SCENE = preload("res://assets/props/police_lightbar_pro.glb")
const TAXI_SIGN_SCENE = preload("res://assets/props/taxi_sign_pro.glb")
const AERO_SPOILER_SCENE = preload("res://assets/vehicles/aero_spoiler_pro.glb")
static var _alt_paint_mats := {}
static var _merged_car_meshes := {}
const HERO_SCENES = [preload("res://assets/chars/lingfeng_pro.glb"), preload("res://assets/chars/muyu_pro.glb")]
const CORE_SOCKET = preload("res://core/contracts/socket_contract.gd")
const CORE_IK = preload("res://core/ik/socket_arm_ik.gd")
const ANIME_SHADER = preload("res://shaders/anime_char.gdshader")
const ANIME_OPAQUE_SHADER = preload("res://shaders/anime_char_opaque.gdshader")
const SCARF_SHADER = preload("res://shaders/scarf.gdshader")
const SEARCHLIGHT_SHADER = preload("res://shaders/searchlight.gdshader")
const VTOL_PLUME_SHADER = preload("res://shaders/vtol_plume.gdshader")
const RED = "d82230"
const BLACK = "192239"
const GLASS = "1d4464"
const PAINTS = [RED,"eef3f8","1a98a8","1e2c3e"]
const BOOST_GLOW = Color("64edff")
const BRAKE_GLOW = Color("ff3824")
const BOOST_RESUME = 18.
var art := Art.new()
var body: Node3D
var wheels: Array[Node3D] = []
var jets: Array[Node3D] = []
var aero_wings: Array[Node3D] = []
var hover_plumes: Array[Node3D] = []
var shadow: Node3D
var underbody_skirt: Node3D
var speed := 0.
var steering := 0.
var slip := 0.
var yaw := 0.
var boost_recovering := false
var juice := 100.:
	set(value):
		juice = clampf(value,0.,100.)
		if juice<=0.: boost_recovering = true
		elif juice>=BOOST_RESUME: boost_recovering = false
var boosting := false
var was_boosting := false
var drifting := false
var on_ice := false
var airborne := false
var stunt_air := false
var _debris_ticked := false
var jump_vel := 0.
var air_time := 0.
var drift_time := 0.
var braking := false
var aero_mode := false
var nitro_mod := 0
var drift_mod := 0
var aero_mod := 0
var wing_deploy := 0.
var flight_altitude := 0.
var vertical_speed := 0.
var pitch_tilt := 0.
var susp_heave := 0.
var susp_vel := 0.
var susp_pitch := 0.
var susp_roll := 0.
var prev_speed := 0.
var integrity := 100.
var damage_tilt := Vector2.ZERO
var _smoke_cd := 0.
var _last_gear := 0
var backfire_triggered := false
var headlight_cones: Array[MeshInstance3D] = []
var _hl_cone_mat: ShaderMaterial = null
# GTA Multi-Chassis Vehicle Architecture (supercar / police / suv / taxi / sedan)!
var chassis_kind := "supercar"
var chassis_label := "赤隼 GT"
var _trim_mesh: MeshInstance3D = null
var _alt_chassis: Node3D = null
var police_siren_on := false
var _pol_red_m: StandardMaterial3D = null
var _pol_blue_m: StandardMaterial3D = null
var _pol_light: OmniLight3D = null
# GTA Detachable Vehicle Panels & Shattering Windshield Glass Debris!
var glass_shattered := false
var detached_parts: Array[String] = []
var _debris_nodes: Array[Dictionary] = []
var brake_light: MeshInstance3D
var rear_wing: Node3D
var wing_lift := 0.
var brake_rotor_mat: StandardMaterial3D
var underglow := OmniLight3D.new()
var wake := 0.
var color_index := 0
var lights := SpotLight3D.new()
var flare := OmniLight3D.new()
var panels: Node3D
var driver_seat: Node3D
var driver_skel: Skeleton3D
var driver_head_idx := -1
var driver_scarves: Array[ShaderMaterial] = []
var driver_key := Vector2i(-1, -1)
var driver_clock := 0.
var _supercar_wheel_l := Vector3(-0.490, 0.775, -0.330)
var _supercar_wheel_r := Vector3(-0.174, 0.775, -0.330)

func _ready():
	art.outline = false
	body = art.node(self)
	panels = art.node(body)
	# Mount genuine artist-modeled Ferrari 458 supercar GLB (BodyPaint, ChassisTrim, 4 real 5-spoke wheels!)
	var car_scene := SUPERCAR.instantiate()
	var sock_wl := CORE_SOCKET.find_socket(car_scene, CORE_SOCKET.WHEEL_L)
	var sock_wr := CORE_SOCKET.find_socket(car_scene, CORE_SOCKET.WHEEL_R)
	if sock_wl != null and sock_wr != null:
		_supercar_wheel_l = CORE_SOCKET.node_transform_in(sock_wl, car_scene).origin
		_supercar_wheel_r = CORE_SOCKET.node_transform_in(sock_wr, car_scene).origin
	var body_mesh: MeshInstance3D = null
	var trim_mesh: MeshInstance3D = null
	var wheel_map := {}
	for n in car_scene.find_children("*","MeshInstance3D",true,false):
		var mi := n as MeshInstance3D
		if not mi or not mi.mesh: continue
		if mi.name == "BodyPaint":
			body_mesh = MeshInstance3D.new()
			body_mesh.name = "BodyPaint"
			body_mesh.mesh = mi.mesh.duplicate()
			if RenderingServer.get_current_rendering_method() == "gl_compatibility":
				body_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			panels.add_child(body_mesh)
		elif mi.name == "ChassisTrim":
			trim_mesh = MeshInstance3D.new()
			trim_mesh.name = "ChassisTrim"
			trim_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			if not _merged_car_meshes.has("ChassisTrim"):
				_merged_car_meshes["ChassisTrim"] = Art.merge_flat_mesh(mi.mesh, func(dup_m: StandardMaterial3D):
					var mname := dup_m.resource_name.to_lower()
					if "glass" in mname and "taillight" not in mname:
						dup_m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
						dup_m.albedo_color = Color(0.06, 0.12, 0.20, 0.48)
						dup_m.roughness = 0.04
						dup_m.metallic = 0.42
						dup_m.clearcoat_enabled = true
						dup_m.clearcoat = 0.98
						dup_m.clearcoat_roughness = 0.03
					elif "taillight" in mname:
						dup_m.emission_enabled = true
						dup_m.emission = Color(1.0, 0.12, 0.06)
						dup_m.emission_energy_multiplier = 2.4
					elif "projector" in mname or "led" in mname:
						dup_m.emission_enabled = true
						dup_m.emission = Color(0.88, 0.96, 1.0)
						dup_m.emission_energy_multiplier = 2.6
					elif "tire" in mname or "rubber" in mname or "chassis" in mname or "under" in mname or "vent" in mname or "grille" in mname or "dark" in mname or "black" in mname:
						dup_m.albedo_color = dup_m.albedo_color.darkened(0.45)
						dup_m.roughness = maxf(dup_m.roughness, 0.72)
						dup_m.metallic = minf(dup_m.metallic, 0.18)
					elif "rim" in mname or "alloy" in mname or "chrome" in mname or "steel" in mname or "silver" in mname:
						dup_m.albedo_color = Color(0.36, 0.40, 0.46)
						dup_m.metallic = 0.88
						dup_m.roughness = 0.22
					else:
						dup_m.albedo_color = dup_m.albedo_color.darkened(0.28)
				)
			trim_mesh.mesh = _merged_car_meshes["ChassisTrim"]
			body.add_child(trim_mesh)
			_trim_mesh = trim_mesh
		elif mi.name.begins_with("Wheel"):
			var wnode := art.node(body, mi.position)
			var wm := MeshInstance3D.new()
			wm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			var wkey := mi.name
			if not _merged_car_meshes.has(wkey):
				_merged_car_meshes[wkey] = Art.merge_flat_mesh(mi.mesh, func(wdup: StandardMaterial3D):
					var wname := wdup.resource_name.to_lower()
					if "tire" in wname or "rubber" in wname or wdup.albedo_color.get_luminance() < 0.25:
						wdup.albedo_color = Color(0.055, 0.06, 0.07)
						wdup.roughness = 0.86
						wdup.metallic = 0.04
					elif "brake" in wname or "caliper" in wname or "red" in wname:
						wdup.albedo_color = Color(0.72, 0.10, 0.08)
						wdup.metallic = 0.45
						wdup.roughness = 0.26
					else:
						wdup.albedo_color = Color(0.22, 0.25, 0.29)
						wdup.metallic = 0.72
						wdup.roughness = 0.28
				)
			wm.mesh = _merged_car_meshes[wkey]
			wnode.add_child(wm)
			wheel_map[mi.name] = wnode
	car_scene.free()
	# Exact wheel order [FL, RL, FR, RR] so wheels[0] & wheels[2] (i%2==0) steer cleanly!
	for wk in ["WheelFL","WheelRL","WheelFR","WheelRR"]:
		if wheel_map.has(wk): wheels.append(wheel_map[wk])
	# Twin glowing rear cyber-turbine exhaust rings tucked cleanly into the Ferrari diffuser (parented under _trim_mesh so hijacked alt-chassis hide them!)
	for side: float in [-1.,1.]:
		var ex_parent: Node3D = _trim_mesh if _trim_mesh else body
		art.piece(ex_parent,"ring",Vector3(.60*side,.33,2.04),Vector3(.20,.30,.20),"4eeeff",2.4,Vector3(PI*.5,0,0))
		art.piece(ex_parent,"orb",Vector3(.60*side,.33,2.02),Vector3(.12,.12,.05),"8efaff",3.0)
	apply_paint()
	# Retractable Aero-Wings for F-key Flight Mode (kept outside `panels`!)
	var plume_mat := ShaderMaterial.new()
	plume_mat.shader = VTOL_PLUME_SHADER
	var vtol_scenes := [preload("res://assets/vehicles/vtol_wing_l.glb"), preload("res://assets/vehicles/vtol_wing_r.glb")]
	for side_idx in 2:
		var side := -1. if side_idx == 0 else 1.
		# Seat sleek swept carbon VTOL wing root flush into Ferrari 458 mid-engine side intake & center hover plume under wingtip turbofan!
		var wing_pivot := art.node(body,Vector3(.78*side,.54,.32))
		var wing_model: Node = vtol_scenes[side_idx].instantiate()
		wing_pivot.add_child(wing_model)
		# Translucent plasma hover downwash plume centered cleanly under the sculpted ducted turbofan pod (x=±2.72, z=0.40)!
		var tip := Vector3(2.72*side,.05,.40)
		var plume := art.mesh_node(wing_pivot,art.shapes.tube,plume_mat,tip-Vector3.UP*1.12)
		plume.scale = Vector3(.48,2.10,.48)
		plume.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		plume.visible = false
		hover_plumes.append(plume)
		wing_pivot.visible = false
		aero_wings.append(wing_pivot)
	brake_light = art.piece(body,"box",Vector3(0,.74,2.16),Vector3(.76,.048,.038),"ff2511",4.8)
	brake_light.visible = false
	# Sculpted NACA-Airfoil Carbon-Fiber Swan-Neck Active Aero Rear Spoiler (rises at high speed & tilts forward as Airbrake!)
	rear_wing = art.node(body, Vector3(0., 0.90, 1.88))
	var sp_inst := AERO_SPOILER_SCENE.instantiate() as Node3D
	sp_inst.name = "AeroSpoilerPro"
	for mn in sp_inst.find_children("*", "MeshInstance3D", true, false):
		var mi := mn as MeshInstance3D
		if mi: mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	rear_wing.add_child(sp_inst)
	# Glowing hot carbon-ceramic brake rotors tucked inside all 4 forged alloy wheels (glows molten orange under heavy braking!)
	brake_rotor_mat = StandardMaterial3D.new()
	brake_rotor_mat.albedo_color = Color(0.22, 0.24, 0.28)
	brake_rotor_mat.metallic = 0.85
	brake_rotor_mat.roughness = 0.30
	brake_rotor_mat.emission_enabled = true
	brake_rotor_mat.emission = Color(1.0, 0.28, 0.06)
	brake_rotor_mat.emission_energy_multiplier = 0.0
	for wnode in wheels:
		var rmesh := CylinderMesh.new()
		rmesh.top_radius = 0.24
		rmesh.bottom_radius = 0.24
		rmesh.height = 0.05
		rmesh.radial_segments = 12
		var rmi := art.mesh_node(wnode, rmesh, brake_rotor_mat)
		rmi.rotation = Vector3(0., 0., PI * 0.5)
		rmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Subtle nighttime neon underglow pool beneath the Ferrari chassis (0.0 in daytime, luxurious street shimmer at night!)
	body.add_child(underglow)
	underglow.position = Vector3(0., 0.24, 0.08)
	underglow.omni_range = 6.2
	underglow.omni_attenuation = 1.35
	underglow.shadow_enabled = false
	underglow.distance_fade_enabled = true
	underglow.distance_fade_begin = 42.0
	underglow.distance_fade_length = 14.0
	underglow.light_color = BOOST_GLOW
	underglow.light_energy = 0.0
	for side: float in [-1.,1.]:
		var jet := art.mesh_node(body, art.shapes.cone, plume_mat, Vector3(.62*side,.34,2.04))
		jet.rotation = Vector3(PI * .5, 0., 0.)
		jet.scale = Vector3(.28, 1.25, .28)
		jet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		jets.append(jet)
	body.add_child(lights)
	lights.position = Vector3(0,.94,-1.98)
	lights.rotation.x = -.18
	lights.spot_angle = 34.
	lights.spot_range = 34.
	lights.spot_attenuation = .60
	lights.spot_angle_attenuation = .70
	lights.light_color = Color("e0f9ff")
	lights.light_energy = 0.
	# Twin Volumetric Night Low-Beam Headlight Cones (Fresnel-softened, 0 daytime GPU cost!)
	var hl_mesh := CylinderMesh.new()
	hl_mesh.top_radius = 0.14; hl_mesh.bottom_radius = 1.68; hl_mesh.height = 11.5
	hl_mesh.cap_top = false; hl_mesh.cap_bottom = false; hl_mesh.radial_segments = 18
	_hl_cone_mat = ShaderMaterial.new()
	_hl_cone_mat.shader = SEARCHLIGHT_SHADER
	_hl_cone_mat.set_shader_parameter("beam_color", Color(0.90, 0.96, 1.0, 0.22))
	_hl_cone_mat.set_shader_parameter("intensity", 0.0)
	for side_hl: float in [-0.66, 0.66]:
		var hc := MeshInstance3D.new()
		hc.mesh = hl_mesh
		hc.material_override = _hl_cone_mat
		hc.position = Vector3(side_hl, 0.56, -7.75)
		hc.rotation = Vector3(PI * 0.5 - 0.05, 0.0, 0.0)
		hc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		hc.visible = false
		body.add_child(hc)
		headlight_cones.append(hc)
	body.add_child(flare)
	flare.position = Vector3(0.,.38,2.62)
	flare.omni_range = 5.2
	flare.distance_fade_enabled = true
	flare.distance_fade_begin = 38.0
	flare.distance_fade_length = 12.0
	flare.light_color = BOOST_GLOW
	flare.light_energy = 0.
	shadow = art.blob(self,Vector2(4.5,7.4),true)
	shadow.position.y = .045
	# Secondary dark tight underbody AO skirt (disabled on GLES3 to avoid dual-alpha double-darkening!)
	underbody_skirt = art.blob(body, Vector2(2.15, 4.55), true)
	underbody_skirt.position = Vector3(0.0, 0.03, 0.05)
	if RenderingServer.get_current_rendering_method() == "gl_compatibility":
		underbody_skirt.visible = false
	for jet in jets: jet.visible = false
	driver_seat = art.node(body, Vector3(-0.34, -0.45, -0.05))
	driver_seat.visible = false

static func _skel_to_ancestor(skel: Skeleton3D, ancestor: Node) -> Transform3D:
	return CORE_SOCKET.node_transform_in(skel, ancestor as Node3D)

static func _solve_seated_arm_ik(skel: Skeleton3D, skel_in_root: Transform3D, is_right: bool, target_root: Vector3, pole_root: Vector3, wrist_roll := 0.0):
	CORE_IK.solve_arm_to_target(skel, skel_in_root, is_right, target_root, pole_root, 1.0, wrist_roll, true)

func _pose_driver_hands(driveby_aim := false):
	if not is_instance_valid(driver_skel) or not driver_seat: return
	var skel_xf := _skel_to_ancestor(driver_skel, body)
	# Drive Ferrari 458 wheel rim directly from Blender-authored Socket_WheelL/R inside supercar.glb!
	var wheel_c := (_supercar_wheel_l + _supercar_wheel_r) * 0.5
	var r_rim := maxf(0.10, _supercar_wheel_l.distance_to(_supercar_wheel_r) * 0.5)
	if chassis_kind == "suv":
		wheel_c = Vector3(-0.40, 1.04, -0.26)
		r_rim = 0.158
	elif chassis_kind != "supercar":
		wheel_c = Vector3(-0.36, 0.94, -0.28)
		r_rim = 0.158
	var ang := steering * 0.58
	var ca := cos(ang); var sa := sin(ang)
	var grip_l := wheel_c + Vector3(-r_rim * ca, r_rim * sa, 0.0)
	var grip_r := wheel_c + Vector3( r_rim * ca, -r_rim * sa, 0.0)
	if driveby_aim:
		_solve_seated_arm_ik(driver_skel, skel_xf, false, wheel_c + Vector3(-0.38, 0.10, -0.05), Vector3(-0.70, -0.65, 0.30), 0.15)
	else:
		_solve_seated_arm_ik(driver_skel, skel_xf, false, grip_l, Vector3(-0.68, -0.78, 0.24), -0.35)
	_solve_seated_arm_ik(driver_skel, skel_xf, true, grip_r, Vector3(0.68, -0.78, 0.24), -0.35)

func set_driver(occupied: bool, runner_id := 0, outfit_id := 0):
	if not driver_seat: return
	driver_seat.visible = occupied
	if not occupied: return
	var want := Vector2i(runner_id, outfit_id)
	if driver_key == want and driver_seat.get_child_count() > 0: return
	driver_key = want
	for c in driver_seat.get_children(): c.queue_free()
	driver_scarves.clear()
	driver_skel = null
	driver_head_idx = -1
	var inst := HERO_SCENES[clampi(runner_id, 0, HERO_SCENES.size() - 1)].instantiate() as Node3D
	var d_sc := 0.75
	inst.scale = Vector3.ONE * d_sc
	driver_seat.add_child(inst)
	var sk := SkywakeCosmetics.skin_cfg(outfit_id)
	var sk_rec := bool(sk.recolor)
	var sk_p := Color(String(sk.primary)); var sk_a := Color(String(sk.accent)); var sk_h := Color(String(sk.hair)); var sk_l := Color(String(sk.legs))
	for mi_n in inst.find_children("*", "MeshInstance3D", true, false):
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
			var mname := src_m.resource_name.to_lower()
			var sm := ShaderMaterial.new()
			var use_a := src_m.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED or "lash" in mname or "brow" in mname or "eyeline" in mname or "highlight" in mname or "extra" in mname or "hair" in mname
			sm.shader = ANIME_SHADER if use_a else ANIME_OPAQUE_SHADER
			sm.set_shader_parameter("has_tex", src_m.albedo_texture != null)
			if src_m.albedo_texture: sm.set_shader_parameter("albedo_tex", src_m.albedo_texture)
			if use_a: sm.set_shader_parameter("use_alpha", true)
			var tint := src_m.albedo_color
			var mtype := 0
			if "eye" in mname or "highlight" in mname: mtype = 3
			elif "hair" in mname:
				mtype = 2
				if sk_rec: tint = tint * sk_h
			elif "skin" in mname or "face" in mname or "body" in mname:
				mtype = 1
				if sk_rec and "body" in mname and "face" not in mname:
					sm.set_shader_parameter("skin_recolor", 1.0); sm.set_shader_parameter("skin_legs", sk_l)
			elif "heropack" in mname:
				mtype = 4
				if "glow" in mname:
					sm.set_shader_parameter("emissive_col", sk_a if sk_rec else (src_m.emission if src_m.emission_enabled else tint))
					sm.set_shader_parameter("emissive_strength", 2.2)
			elif sk_rec:
				sm.set_shader_parameter("skin_recolor", 1.0); sm.set_shader_parameter("skin_primary", sk_p); sm.set_shader_parameter("skin_accent", sk_a)
			sm.set_shader_parameter("albedo_tint", tint)
			sm.set_shader_parameter("mat_type", mtype)
			sm.set_shader_parameter("rim_strength", 0.36 if mtype == 2 else 0.24)
			mi.set_surface_override_material(s, sm)
	# Pose seated cleanly inside the Ferrari bucket seat (hips flush on +0.32m cushion, crown 25cm BELOW 1.15m windshield, analytical 2-bone IK on 9-and-3 steering wheel!)
	var skels := inst.find_children("*", "Skeleton3D", true, false)
	var scarf_neck_y := 1.02
	if not skels.is_empty():
		driver_skel = skels[0] as Skeleton3D
		driver_skel.reset_bone_poses()
		var h_idx := driver_skel.find_bone("J_Bip_C_Hips")
		if h_idx >= 0:
			# Seat both Lingfeng and Muyu at cushion height +0.54m so shoulders clear the Ferrari door sill, eyes see cleanly through the upper windshield, and head aligns naturally with the bucket headrest!
			var hips_rest_y := driver_skel.get_bone_global_rest(h_idx).origin.y
			inst.position.y = (0.54 - driver_seat.position.y) - hips_rest_y * d_sc
			scarf_neck_y = inst.position.y + (hips_rest_y + 0.36) * d_sc
		var pose_bone := func(bname: String, euler_deg: Vector3):
			var idx := driver_skel.find_bone(bname)
			if idx >= 0:
				var rest_q := driver_skel.get_bone_rest(idx).basis.get_rotation_quaternion()
				driver_skel.set_bone_pose_rotation(idx, rest_q * Quaternion.from_euler(Vector3(deg_to_rad(euler_deg.x), deg_to_rad(euler_deg.y), deg_to_rad(euler_deg.z))))
		# Seated bucket-seat legs (+Rx swings thighs forward into footwell, -Rx bends knees down onto pedals; +8deg spine recline clears windshield!)
		pose_bone.call("J_Bip_L_UpperLeg", Vector3(84., 0., -8.))
		pose_bone.call("J_Bip_R_UpperLeg", Vector3(84., 0., 8.))
		pose_bone.call("J_Bip_L_LowerLeg", Vector3(-76., 0., 0.))
		pose_bone.call("J_Bip_R_LowerLeg", Vector3(-76., 0., 0.))
		pose_bone.call("J_Bip_C_Spine", Vector3(8., 0., 0.))
		# Analytical 2-bone arm IK clamping BOTH palms directly onto 9-o'clock and 3-o'clock Ferrari wheel rim!
		_pose_driver_hands(false)
		# Curl all 30 fingers firmly around the steering wheel rim (ZERO flat starfish fingers!)
		const D_FINGERS := ["Index", "Middle", "Ring", "Little", "Thumb"]
		for bi in driver_skel.get_bone_count():
			var bname := driver_skel.get_bone_name(bi)
			if bname.ends_with("_end"): continue
			var s_f := -1.0 if "_L_" in bname else (1.0 if "_R_" in bname else 0.0)
			if s_f == 0.0: continue
			for fname in D_FINGERS:
				if fname in bname:
					var seg := 2 if bname.ends_with("3") else (1 if bname.ends_with("2") else 0)
					var rq_f := driver_skel.get_bone_rest(bi).basis.get_rotation_quaternion()
					var kf := float([0.78, 1.02, 0.72][seg]) * 0.94
					var dq_f := Quaternion.from_euler(Vector3(-0.36 * kf, s_f * 0.48 * kf, -s_f * 0.34 * kf)) if fname == "Thumb" else Quaternion.from_euler(Vector3(0.0, 0.0, -s_f * kf))
					driver_skel.set_bone_pose_rotation(bi, rq_f * dq_f)
					break
		# Counter-rotate parented Skirt root bones against +84deg seated thigh pitch so skirts drape cleanly over thighs (ZERO dashboard/seat piercing!)
		for bi in driver_skel.get_bone_count():
			var bname := driver_skel.get_bone_name(bi)
			if "skirt" not in bname.to_lower(): continue
			var p_idx := driver_skel.get_bone_parent(bi)
			if p_idx < 0 or "upperleg" not in driver_skel.get_bone_name(p_idx).to_lower(): continue
			var bn_l := bname.to_lower()
			var cx_deg := -58.0 if "front" in bn_l else (-78.0 if "back" in bn_l else -52.0)
			var rq_s := driver_skel.get_bone_rest(bi).basis.get_rotation_quaternion()
			driver_skel.set_bone_pose_rotation(bi, rq_s * Quaternion.from_euler(Vector3(deg_to_rad(cx_deg), 0.0, 0.0)))
		driver_head_idx = driver_skel.find_bone("J_Bip_C_Head")
	# Twin coastal wind-scarf ribbons streaming dynamically back over the Ferrari spider headrest at 120+ KM/H!
	var base_hex := String(sk.scarf_a) if sk_rec else ("189896" if runner_id == 0 else "b83a2c")
	var end_hex := String(sk.scarf_b) if sk_rec else ("4aece4" if runner_id == 0 else "ff8c44")
	var trim_hex := String(sk.scarf_t) if sk_rec else ("ffdf86" if runner_id == 0 else "80f8ee")
	for side_i in 2:
		var sx := -1.0 if side_i == 0 else 1.0
		var smat := ShaderMaterial.new()
		smat.shader = SCARF_SHADER
		smat.set_shader_parameter("silk_base", Color(base_hex))
		smat.set_shader_parameter("silk_end", Color(end_hex))
		smat.set_shader_parameter("embroidery", Color(trim_hex))
		smat.set_shader_parameter("side", sx)
		driver_scarves.append(smat)
		var verts := PackedVector3Array()
		var norms := PackedVector3Array()
		var uvs := PackedVector2Array()
		var idx_arr := PackedInt32Array()
		for k in 11:
			var t := float(k) / 10.0
			verts.append(Vector3(-0.055, -t * 0.55, t * 0.25))
			verts.append(Vector3(0.055, -t * 0.55, t * 0.25))
			norms.append(Vector3(0., 0.25, 1.).normalized())
			norms.append(Vector3(0., 0.25, 1.).normalized())
			uvs.append(Vector2(0.0, t))
			uvs.append(Vector2(1.0, t))
			if k > 0:
				var j := k * 2
				idx_arr.append_array([j - 2, j, j - 1, j - 1, j, j + 1])
		var rib := art.mesh_node(driver_seat, art.array_mesh(verts, idx_arr, norms, uvs), smat, Vector3(sx * 0.04, scarf_neck_y, 0.08))
		rib.name = "DriverScarf_%d" % side_i
		rib.scale = Vector3.ONE * (0.66 if side_i == 0 else 0.54)
		rib.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		rib.visible = (chassis_kind == "supercar")

func tick_driver(dt: float, driveby_aim := false):
	if not driver_seat or not driver_seat.visible: return
	driver_clock += dt
	var flow := clampf(absf(speed) / 22.0, 0.18, 1.35)
	for sm in driver_scarves:
		sm.set_shader_parameter("flow", flow)
		sm.set_shader_parameter("turn", -steering * 1.15)
		sm.set_shader_parameter("clock", driver_clock * (1.0 + flow * 0.85))
	if driver_skel and driver_head_idx >= 0:
		var rest_q := driver_skel.get_bone_rest(driver_head_idx).basis.get_rotation_quaternion()
		driver_skel.set_bone_pose_rotation(driver_head_idx, rest_q * Quaternion.from_euler(Vector3(0.0, -steering * 0.34, -steering * 0.10)))
		_pose_driver_hands(driveby_aim)

func illumination(day: float, occupied := true):
	var active_l := occupied or absf(speed) > 0.35 or aero_mode
	lights.light_energy = ((1.-day)*4.2) if active_l else 0.0
	flare.light_color = BRAKE_GLOW if braking else BOOST_GLOW
	flare.light_energy = ((1.-day)*1.95 if braking else (2.4 if boosting or aero_mode else 0.)) if active_l else 0.0
	var night_u := clampf(1.0 - day, 0.0, 1.0)
	underglow.light_color = BRAKE_GLOW if braking else BOOST_GLOW
	underglow.light_energy = (night_u * (2.2 if boosting else 1.25)) if active_l else 0.0
	underglow.visible = active_l and (night_u > 0.04 or boosting)
	var show_hl := active_l and night_u > 0.14
	if _hl_cone_mat:
		_hl_cone_mat.set_shader_parameter("intensity", clampf((night_u - 0.12) * 1.15, 0.0, 0.95) if active_l else 0.0)
	for hc in headlight_cones:
		hc.visible = show_hl

func _tint_alt_chassis(hex: String):
	if not is_instance_valid(_alt_chassis): return
	var p_mat := _get_alt_paint_mat(hex, 0.46, 0.22)
	for mi_n in _alt_chassis.find_children("*", "MeshInstance3D", true, false):
		var mi := mi_n as MeshInstance3D
		if not mi or not mi.mesh: continue
		for s in mi.mesh.get_surface_count():
			var bm := mi.mesh.surface_get_material(s)
			if bm is StandardMaterial3D and ("body" in bm.resource_name.to_lower() or "paint" in bm.resource_name.to_lower()):
				mi.set_surface_override_material(s, p_mat)

func apply_paint():
	for panel: MeshInstance3D in panels.get_children(): panel.material_override = art.paint(PAINTS[color_index], 0., "lacquer")
	if chassis_kind != "supercar": _tint_alt_chassis(PAINTS[color_index])

func apply_custom_paint(hex: String):
	for panel: MeshInstance3D in panels.get_children():
		panel.material_override = art.paint(hex, 0., "lacquer")
	if chassis_kind != "supercar": _tint_alt_chassis(hex)

func repaint():
	color_index = (color_index+1)%PAINTS.size()
	if chassis_kind == "supercar":
		apply_paint()
	else:
		set_chassis(chassis_kind, PAINTS[color_index])

func set_chassis(kind: String, paint_hex := ""):
	var k := kind if kind in ["supercar", "police", "suv", "taxi", "sedan"] else "supercar"
	chassis_kind = k
	# Non-supercar chassis (taxi/sedan/SUV/police) cannot stay in VTOL aero_mode -> exit flight cleanly to prevent airborne softlock!
	if k != "supercar" and aero_mode:
		aero_mode = false
		wing_deploy = 0.0
		vertical_speed = 0.0
		for i in aero_wings.size():
			aero_wings[i].visible = false
			hover_plumes[i].visible = false
	if is_instance_valid(_alt_chassis):
		_alt_chassis.queue_free()
	_alt_chassis = null
	_pol_red_m = null; _pol_blue_m = null; _pol_light = null
	police_siren_on = (k == "police")
	var show_ferrari := (k == "supercar")
	if panels: panels.visible = show_ferrari
	if _trim_mesh: _trim_mesh.visible = show_ferrari
	if rear_wing: rear_wing.visible = (k == "supercar")
	if brake_light and not show_ferrari: brake_light.visible = false
	for w in wheels: w.visible = show_ferrari
	if k == "supercar":
		chassis_label = "赤隼 GT"
		if paint_hex.is_empty(): apply_paint()
		else: apply_custom_paint(paint_hex)
	elif k == "police":
		chassis_label = "镜海警用截击车"
		_alt_chassis = art.node(body)
		var inst := SEDAN_SCENE.instantiate() as Node3D
		inst.scale = Vector3.ONE * 1.04
		var b_mat := _get_alt_paint_mat(paint_hex if not paint_hex.is_empty() else "121a24", 0.52, 0.22)
		var g_mat := _get_alt_paint_mat("0a1424", 0.42, 0.06)
		for mi_n in inst.find_children("*", "MeshInstance3D", true, false):
			var mi := mi_n as MeshInstance3D
			if not mi or not mi.mesh: continue
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			for s in mi.mesh.get_surface_count():
				var bm := mi.mesh.surface_get_material(s)
				if bm is StandardMaterial3D:
					var sn := bm.resource_name.to_lower()
					if "bodypaint" in sn:
						mi.set_surface_override_material(s, b_mat)
					elif "glass" in sn and "taillight" not in sn:
						mi.set_surface_override_material(s, g_mat)
		_alt_chassis.add_child(inst)
		_pol_red_m = StandardMaterial3D.new()
		_pol_red_m.albedo_color = Color("ff2c38"); _pol_red_m.roughness = 0.14; _pol_red_m.emission_enabled = true; _pol_red_m.emission = Color("ff2838"); _pol_red_m.emission_energy_multiplier = 5.2
		_pol_blue_m = StandardMaterial3D.new()
		_pol_blue_m.albedo_color = Color("2c8eff"); _pol_blue_m.roughness = 0.14; _pol_blue_m.emission_enabled = true; _pol_blue_m.emission = Color("2c8eff"); _pol_blue_m.emission_energy_multiplier = 5.2
		var kit := POLICE_LIGHTBAR_SCENE.instantiate() as Node3D
		kit.name = "PoliceLightbarPro"
		kit.scale = Vector3.ONE * 1.04
		for mn in kit.find_children("*", "MeshInstance3D", true, false):
			var mi := mn as MeshInstance3D
			if not mi or not mi.mesh: continue
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			for s in mi.mesh.get_surface_count():
				var sm := mi.mesh.surface_get_material(s)
				if sm is StandardMaterial3D:
					var sn := sm.resource_name.to_lower()
					if "lightred" in sn:
						mi.set_surface_override_material(s, _pol_red_m)
					elif "lightblue" in sn:
						mi.set_surface_override_material(s, _pol_blue_m)
		_alt_chassis.add_child(kit)
		_pol_light = OmniLight3D.new()
		_pol_light.position = Vector3(0.0, 2.05, 0.22)
		_pol_light.light_color = Color("ff2838")
		_pol_light.light_energy = 4.5
		_pol_light.omni_range = 20.0
		_pol_light.distance_fade_enabled = true
		_pol_light.distance_fade_begin = 58.0
		_pol_light.distance_fade_length = 22.0
		_pol_light.shadow_enabled = false
		_alt_chassis.add_child(_pol_light)
	elif k == "suv":
		chassis_label = "海滨越野 SUV"
		_alt_chassis = art.node(body)
		var inst := SUV_SCENE.instantiate() as Node3D
		inst.scale = Vector3.ONE * 1.04
		var p_hex := paint_hex if not paint_hex.is_empty() else "2e88a6"
		var p_mat := _get_alt_paint_mat(p_hex, 0.42, 0.22)
		for mi_n in inst.find_children("*", "MeshInstance3D", true, false):
			var mi := mi_n as MeshInstance3D
			if not mi or not mi.mesh: continue
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			for s in mi.mesh.get_surface_count():
				var bm := mi.mesh.surface_get_material(s)
				if bm is StandardMaterial3D and ("body" in bm.resource_name.to_lower() or "paint" in bm.resource_name.to_lower()):
					mi.set_surface_override_material(s, p_mat)
		_alt_chassis.add_child(inst)
	else:
		chassis_label = "镜海霓虹出租车" if k == "taxi" else "都市通勤轿车"
		_alt_chassis = art.node(body)
		var inst := SEDAN_SCENE.instantiate() as Node3D
		inst.scale = Vector3.ONE * 1.04
		var p_hex := paint_hex if not paint_hex.is_empty() else ("f2bc24" if k == "taxi" else "d8e2ec")
		var p_mat := _get_alt_paint_mat(p_hex, 0.42, 0.22)
		for mi_n in inst.find_children("*", "MeshInstance3D", true, false):
			var mi := mi_n as MeshInstance3D
			if not mi or not mi.mesh: continue
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			for s in mi.mesh.get_surface_count():
				var bm := mi.mesh.surface_get_material(s)
				if bm is StandardMaterial3D and ("body" in bm.resource_name.to_lower() or "paint" in bm.resource_name.to_lower()):
					mi.set_surface_override_material(s, p_mat)
		_alt_chassis.add_child(inst)
		if k == "taxi":
			var sign_inst := TAXI_SIGN_SCENE.instantiate() as Node3D
			sign_inst.name = "TaxiSignPro"
			sign_inst.position = Vector3(0.0, 1.44 * 1.04, 0.14 * 1.04)
			sign_inst.scale = Vector3.ONE * 1.04
			for mn in sign_inst.find_children("*", "MeshInstance3D", true, false):
				var mi := mn as MeshInstance3D
				if mi: mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			_alt_chassis.add_child(sign_inst)
	if driver_seat:
		if k == "supercar": driver_seat.position = Vector3(-0.34, -0.45, -0.05)
		elif k == "suv": driver_seat.position = Vector3(-0.40, -0.18, 0.04)
		else: driver_seat.position = Vector3(-0.36, -0.26, 0.02)
		_pose_driver_hands(false)
		for ch in driver_seat.get_children():
			if ch is MeshInstance3D and ch.name.begins_with("DriverScarf_"):
				ch.visible = (k == "supercar")

static func _get_alt_paint_mat(hex_col: String, metal: float, rough: float) -> StandardMaterial3D:
	var key := "%s_%.2f_%.2f" % [hex_col, metal, rough]
	if _alt_paint_mats.has(key):
		return _alt_paint_mats[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(hex_col)
	m.metallic = metal
	m.roughness = rough
	m.clearcoat_enabled = true
	m.clearcoat = 0.85
	_alt_paint_mats[key] = m
	return m

static func clear_caches():
	_alt_paint_mats.clear()
	_merged_car_meshes.clear()

func _clear_debris():
	for d in _debris_nodes:
		var dn: Node3D = d.get("node", null) as Node3D
		if is_instance_valid(dn): dn.queue_free()
	_debris_nodes.clear()

func _physics_process(dt: float):
	if not _debris_nodes.is_empty() and not _debris_ticked:
		tick_damage_fx(dt, null, null)
	_debris_ticked = false

func _exit_tree():
	_clear_debris()

func toggle_siren() -> bool:
	if chassis_kind != "police": return false
	police_siren_on = not police_siren_on
	if not police_siren_on and _pol_light:
		_pol_light.light_energy = 0.0
	return police_siren_on

func flat() -> Vector2:
	return Vector2(position.x,position.z)

func toggle_aero(world: Island) -> bool:
	if not aero_mode:
		var ceil_y: float = world.deck_ceiling_y(flat(), position.y)
		if ceil_y < INF and position.y + 3.2 > ceil_y:
			return false
	aero_mode = not aero_mode
	if aero_mode:
		flight_altitude = maxf(position.y+1.8,world.height(flat())+3.5)
		var ceil_t: float = world.deck_ceiling_y(flat(), position.y)
		if ceil_t < INF:
			flight_altitude = minf(flight_altitude, ceil_t - 1.65)
		vertical_speed = 4.5
		airborne = false
		jump_vel = 0.0
		braking = false
		drifting = false
		brake_light.visible = false
	else:
		var ground_y := maxf(world.footing(flat(), 1.2), world.deck_height(flat(), position.y))
		if position.y > ground_y + 1.2:
			airborne = true
			jump_vel = clampf(vertical_speed, -14.0, 12.0)
			air_time = 0.0
		vertical_speed = 0.
	return aero_mode

func update_wings(dt: float, clock: float):
	wing_deploy = lerpf(wing_deploy,1. if aero_mode else 0.,1.-exp(-dt*9.5))
	var open := wing_deploy>.02
	for i in aero_wings.size():
		var side := i*2.-1.
		aero_wings[i].visible = open
		aero_wings[i].scale = Vector3(maxf(.02,wing_deploy),1.,lerpf(.35,1.,wing_deploy))
		# Fold VTOL wings BACKWARD along rear deck (-side), NEVER sweeping forward into doors/fenders!
		aero_wings[i].rotation.y = -side*(1.-wing_deploy)*.75
		hover_plumes[i].visible = aero_mode and wing_deploy>.45
		hover_plumes[i].scale.y = 1.+.28*sin(clock*38.+i*2.)

func park(world: Island, p: Vector2, facing: float, ref_y := -INF):
	yaw = facing
	speed = 0.
	steering = 0.
	slip = 0.
	boosting = false
	was_boosting = false
	drifting = false
	on_ice = false
	airborne = false
	stunt_air = false
	jump_vel = 0.
	air_time = 0.
	_clear_debris()
	drift_time = 0.
	braking = false
	aero_mode = false
	wing_deploy = 0.
	vertical_speed = 0.
	pitch_tilt = 0.
	susp_heave = 0.
	susp_vel = 0.
	susp_pitch = 0.
	susp_roll = 0.
	prev_speed = 0.
	brake_light.visible = false
	wing_lift = 0.
	if rear_wing:
		rear_wing.position.y = 0.89
		rear_wing.rotation.x = 0.
	if brake_rotor_mat: brake_rotor_mat.emission_energy_multiplier = 0.
	body.position = Vector3.ZERO
	body.rotation = Vector3.ZERO
	for wheel in wheels: wheel.rotation.y = 0.
	for jet in jets: jet.visible = false
	for i in aero_wings.size():
		aero_wings[i].visible = false
		hover_plumes[i].visible = false
	var gy := maxf(world.footing(p, 1.15), world.deck_height(p, ref_y)) if ref_y > -1e5 else world.footing(p, 1.15)
	position = Vector3(p.x, _wheel_support_y(world, p, gy) + .005, p.y)
	submerged = false
	flight_altitude = position.y
	align_body(world,1.)
	reset_physics_interpolation()

func _wheel_support_y(world: Island, center_xz: Vector2, base_gy: float) -> float:
	# Exact 3D wheel-bottom clearance using live 4-wheel contact plane + suspension roll/pitch/heave: 0.00m lift on flat roads, ZERO buried tires on concave valleys!
	var n := _four_wheel_normal(world, center_xz, base_gy)
	var right_t := Vector3.FORWARD.rotated(Vector3.UP, yaw).cross(n).normalized()
	var slope_b := Basis(right_t, n, right_t.cross(n)).orthonormalized()
	var total_b := slope_b * (body.basis if body else Basis.IDENTITY)
	var body_heave := body.position.y if body else 0.0
	var max_pen := 0.0
	for w_loc: Vector3 in [Vector3(-0.84, 0.0, -1.35), Vector3(0.84, 0.0, -1.35), Vector3(-0.88, 0.0, 1.50), Vector3(0.88, 0.0, 1.50), Vector3(-0.82, 0.0, 2.02), Vector3(0.82, 0.0, 2.02)]:
		var w_off: Vector3 = total_b * w_loc
		var wp := center_xz + Vector2(w_off.x, w_off.z)
		var wy: float = maxf(world.height(wp), world.deck_height(wp, base_gy + 1.6))
		var tire_bottom_y := base_gy + body_heave + w_off.y
		max_pen = maxf(max_pen, wy - tire_bottom_y)
	return base_gy + clampf(max_pen, 0.0, 0.62)

func _four_wheel_normal(world: Island, center_xz: Vector2, ref_y: float) -> Vector3:
	if world.deck_height(center_xz, ref_y + 1.0) > world.height(center_xz) - 0.5:
		return world.deck_normal(center_xz, ref_y + 1.0)
	if world.has_meta("ecology_ref"):
		var eco_n = world.get_meta("ecology_ref")
		if eco_n and eco_n.has_method("stunt_ramp_normal"):
			var rn: Vector3 = eco_n.stunt_ramp_normal(center_xz, ref_y)
			if rn != Vector3.ZERO: return rn
	var f2 := Vector2(-sin(yaw), -cos(yaw))
	var r2 := Vector2(cos(yaw), -sin(yaw))
	var h_fl: float = world.height(center_xz + f2 * 1.35 - r2 * 0.86)
	var h_fr: float = world.height(center_xz + f2 * 1.35 + r2 * 0.86)
	var h_rl: float = world.height(center_xz - f2 * 1.50 - r2 * 0.88)
	var h_rr: float = world.height(center_xz - f2 * 1.50 + r2 * 0.88)
	var dx_v := Vector3(1.74, (h_fr + h_rr - h_fl - h_rl) * 0.5, 0.0)
	var dz_v := Vector3(0.0, (h_rl + h_rr - h_fl - h_fr) * 0.5, 2.85)
	var n_loc := dz_v.cross(dx_v).normalized()
	if n_loc.y < 0.35: return world.slope(center_xz)
	return (Basis(Vector3.UP, yaw) * n_loc).normalized()

func align_body(world: Island, weight: float):
	var normal := _four_wheel_normal(world, flat(), position.y)
	var right := Vector3.FORWARD.rotated(Vector3.UP,yaw).cross(normal).normalized()
	var desired := Basis(right,normal,right.cross(normal))
	basis = basis.slerp(desired,weight).orthonormalized()

func kick_suspension(impulse_y: float, pitch_jolt := 0.0, roll_jolt := 0.0):
	susp_vel = clampf(susp_vel + impulse_y, -5.5, 4.5)
	susp_pitch = clampf(susp_pitch + pitch_jolt, -0.14, 0.14)
	susp_roll = clampf(susp_roll + roll_jolt, -0.14, 0.14)

func needs_repair() -> bool:
	return integrity < 98.0

func repair_full() -> bool:
	var was_damaged := integrity < 99.5 or glass_shattered or not detached_parts.is_empty()
	integrity = 100.0
	damage_tilt = Vector2.ZERO
	glass_shattered = false
	detached_parts.clear()
	_clear_debris()
	if panels:
		panels.rotation = Vector3.ZERO
	if rear_wing:
		rear_wing.visible = (chassis_kind == "supercar")
	submerged = false
	return was_damaged

func _spawn_flying_part(part_size: Vector3, hex_col: String, local_off: Vector3, impulse: Vector3):
	var p_root := get_parent()
	if not p_root: return
	var piece := art.piece(p_root, "box", global_position + global_basis * local_off, part_size, hex_col)
	piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	piece.global_rotation = global_rotation
	_debris_nodes.append({
		"node": piece, "vel": impulse,
		"ang": Vector3(randf_range(-9.0, 9.0), randf_range(-8.0, 8.0), randf_range(-9.0, 9.0)),
		"age": 0.0, "floor_y": global_position.y + 0.12,
	})

func apply_crash_damage(impact: float, fx_ref = null, sound_ref = null):
	if impact < 8.5 or aero_mode: return
	var dmg := clampf((impact - 7.5) * 1.35, 3.0, 26.0)
	integrity = maxf(0.0, integrity - dmg)
	kick_suspension(-clampf(impact * 0.12, 1.4, 3.6), clampf(-impact * 0.004, -0.11, -0.03), randf_range(-0.06, 0.06))
	var deform := clampf((100.0 - integrity) / 100.0, 0.0, 1.0)
	damage_tilt = Vector2(-0.045 * deform, (0.04 if randf() > 0.5 else -0.04) * deform)
	if panels:
		panels.rotation = Vector3(damage_tilt.x, 0.0, damage_tilt.y)
	var hood_pos := global_position - global_basis.z * 1.9 + Vector3.UP * 0.72
	# Progressive GTA Physical Panel Detachment & Windshield Shattering!
	if integrity < 76.0 and not glass_shattered:
		glass_shattered = true
		if fx_ref:
			fx_ref.burst_dir(global_position - global_basis.z * 0.65 + Vector3.UP * 1.05, Vector3.UP - global_basis.z * 0.5, "c8f4ff", 24, 1.45, 0.95)
		if sound_ref:
			sound_ref.play("break", -8.0, 1.55)
	if integrity < 54.0 and "wing" not in detached_parts:
		detached_parts.append("wing")
		if rear_wing: rear_wing.visible = false
		_spawn_flying_part(Vector3(1.65, 0.12, 0.42), "222a34", Vector3(0.0, 1.05, 1.95), global_basis.z * 6.5 + Vector3.UP * 6.8 + global_basis.x * randf_range(-2.5, 2.5))
	if integrity < 30.0 and "bumper" not in detached_parts:
		detached_parts.append("bumper")
		_spawn_flying_part(Vector3(1.88, 0.32, 0.45), "c83a32" if chassis_kind == "supercar" else "2a3644", Vector3(0.0, 0.36, -2.18), -global_basis.z * 8.5 + Vector3.UP * 5.2 + global_basis.x * randf_range(-3.0, 3.0))
	if fx_ref:
		fx_ref.burst(hood_pos, "ffbe58", 16, 1.35)
		if integrity < 55.0:
			fx_ref.smoke(hood_pos, "96a0aa" if integrity >= 30.0 else "2e3238", 0.85)
	if sound_ref:
		sound_ref.play("break", -10.5, randf_range(0.76, 0.96))

func tick_damage_fx(dt: float, fx_ref, world_ref = null):
	_debris_ticked = true
	for di in range(_debris_nodes.size() - 1, -1, -1):
		var d: Dictionary = _debris_nodes[di]
		var dn: Node3D = d.node
		d.age = float(d.age) + dt
		if not is_instance_valid(dn) or float(d.age) > 3.2:
			if is_instance_valid(dn): dn.queue_free()
			_debris_nodes.remove_at(di)
			continue
		var dv: Vector3 = d.vel
		dv.y -= 21.0 * dt
		dn.position += dv * dt
		dn.rotation += (d.ang as Vector3) * dt
		var live_fy: float = maxf(world_ref.footing(Vector2(dn.position.x, dn.position.z), 0.25), world_ref.deck_height(Vector2(dn.position.x, dn.position.z), dn.position.y + 0.5)) + 0.12 if world_ref else float(d.floor_y)
		if dn.position.y <= live_fy:
			dn.position.y = live_fy
			dv.y = absf(dv.y) * 0.36
			dv.x *= 0.72; dv.z *= 0.72
			d.ang = (d.ang as Vector3) * 0.72
		d.vel = dv
	if not fx_ref or integrity >= 55.0: return
	_smoke_cd -= dt
	if _smoke_cd > 0.0: return
	_smoke_cd = 0.24 if integrity >= 30.0 else (0.14 if integrity >= 15.0 else 0.09)
	var hood := global_position - global_basis.z * 1.45 + Vector3.UP * 0.92
	var col := "b8c4ce" if integrity >= 30.0 else "2b2e34"
	fx_ref.smoke(hood, col, 0.55 if integrity >= 30.0 else 0.78)
	if integrity < 15.0:
		fx_ref.burst_dir(hood, Vector3.UP, "ff7a28", 4, 0.85, 0.65)

var submerged := false

func launch_stunt(up_speed: float, forward_boost := 10.0):
	if aero_mode or airborne: return
	airborne = true
	stunt_air = true
	jump_vel = up_speed
	air_time = 0.0
	speed = maxf(speed + forward_boost, 34.0)

func drive(dt: float, throttle: float, steer: float, brake: bool, boost: bool, world: Island, descend := false, extra_floor := -1e6, extra_floor_fn: Callable = Callable()) -> float:
	was_boosting = boosting
	update_wings(dt,world.time)
	if underbody_skirt:
		underbody_skirt.visible = (not aero_mode) and (not airborne) and RenderingServer.get_current_rendering_method() != "gl_compatibility"
	if aero_mode:
		stunt_air = false
		braking = false
		drifting = false
		drift_time = 0.
		brake_light.visible = false
		boosting = boost and throttle>0. and not boost_recovering
		var aero_scale := 1.30 if aero_mod > 0 else 1.0
		var nitro_scale := 1.16 if nitro_mod > 0 else 1.0
		var limit := (68. * nitro_scale if boosting else 46.) * aero_scale
		juice += dt*(-18. if (boosting and nitro_mod > 0) else (-22. if boosting else (15.5 if nitro_mod > 0 else 10.5)))
		if throttle!=0.: speed = move_toward(speed,throttle*(limit if throttle>0. else 14.),dt*((32. if nitro_mod > 0 else 28.) if boosting else 19. * aero_scale))
		else: speed = move_toward(speed,0.,dt*7.5)
		steering = move_toward(steering,steer,dt*10.)
		yaw -= steering*dt*1.65
		slip = lerpf(slip,0.,1.-exp(-dt*7.))
		var climb := ((18. if aero_mod > 0 else 14.) if brake else 0.) - ((18. if aero_mod > 0 else 14.) if descend else 0.)
		vertical_speed = lerpf(vertical_speed,climb,1.-exp(-dt*7.5))
		var dir := Vector2.UP.rotated(-yaw)
		var raw_next := (flat()+dir*speed*dt).clamp(Vector2.ONE*-Island.EDGE,Vector2.ONE*Island.EDGE)
		var next := world.slide(flat(), raw_next - flat(), flight_altitude, 2.2)
		if next.distance_to(flat()) < absf(speed) * dt * 0.45:
			speed *= 0.35
		var ef_aero := float(extra_floor_fn.call(next, flight_altitude)) if extra_floor_fn.is_valid() else extra_floor
		var floor_h := maxf(Island.SEA+1.8,maxf(maxf(world.footing(next, 1.3), world.deck_height(next,flight_altitude)), ef_aero)+2.2)
		var ceil_h: float = world.deck_ceiling_y(next, flight_altitude)
		var hi_cap_y := minf(380., ceil_h - 1.65) if ceil_h < INF else 380.
		# Prevent VTOL under-bridge crush or 1-frame cliff teleportation!
		if (ceil_h < INF and floor_h > hi_cap_y) or (floor_h > flight_altitude + 3.2):
			next = flat()
			speed *= -0.25
			ef_aero = float(extra_floor_fn.call(next, flight_altitude)) if extra_floor_fn.is_valid() else extra_floor
			floor_h = maxf(Island.SEA+1.8,maxf(maxf(world.footing(next, 1.3), world.deck_height(next,flight_altitude)), ef_aero)+2.2)
			ceil_h = world.deck_ceiling_y(next, flight_altitude)
			hi_cap_y = minf(380., ceil_h - 1.65) if ceil_h < INF else 380.
		if flight_altitude + vertical_speed * dt > hi_cap_y and vertical_speed > 0.0:
			vertical_speed = 0.0
		flight_altitude = clampf(flight_altitude+vertical_speed*dt, minf(floor_h, hi_cap_y), hi_cap_y)
		position = Vector3(next.x,flight_altitude,next.y)
		pitch_tilt = lerpf(pitch_tilt,clampf(vertical_speed*.025-throttle*.04,-.32,.32),1.-exp(-dt*8.))
		var desired := Basis.from_euler(Vector3(pitch_tilt,yaw,0.))
		basis = basis.slerp(desired,1.-exp(-dt*11.)).orthonormalized()
		body.position.y = lerpf(body.position.y, 0.0, 1.-exp(-dt*10.))
		body.rotation.x = lerpf(body.rotation.x, 0.0, 1.-exp(-dt*10.))
		body.rotation.z = lerpf(body.rotation.z,-steering*.34,1.-exp(-dt*7.))
		var shad_y := maxf(world.footing(next, 1.2), world.deck_height(next, flight_altitude))
		shadow.visible = flight_altitude-shad_y<24.
		shadow.position.y = shad_y-flight_altitude+.08
		for jet in jets:
			jet.visible = boosting or speed>8.
			var jlen := (.65 if not boosting else 1.25)+.38*sin(world.time*55.)
			jet.scale.y = jlen
			jet.position.z = 2.04 + jlen * 0.45
		return 0.
	submerged = position.y < Island.SEA - 0.55
	if submerged:
		boosting = false
		drifting = false
		braking = false
		airborne = false
		stunt_air = false
		jump_vel = 0.0
		speed = 0.0
		for jet in jets: jet.visible = false
		return 0.
	shadow.visible = true
	shadow.position.y = .072
	var crash := 0.
	var surf := world.surface_kind(flat(), position.y)
	on_ice = (surf == 3)
	var on_paved := world.road_distance(flat())<8. or world.deck_height(flat(),position.y)>-1e5 or extra_floor>-1e5
	var paved := (chassis_kind == "suv") or on_paved
	if chassis_kind == "police" and _pol_red_m and _pol_blue_m and _pol_light:
		if police_siren_on:
			var sphase := int(floorf(world.time * 6.5)) % 2 == 0
			_pol_red_m.emission_energy_multiplier = 6.5 if sphase else 0.35
			_pol_blue_m.emission_energy_multiplier = 0.35 if sphase else 6.5
			_pol_light.light_color = Color("ff2838") if sphase else Color("288cff")
			_pol_light.light_energy = 4.6
		else:
			_pol_red_m.emission_energy_multiplier = 0.4
			_pol_blue_m.emission_energy_multiplier = 0.4
			_pol_light.light_energy = 0.0
	var stalled := integrity <= 0.5
	braking = (not airborne) and (brake or speed*throttle<0.)
	brake_light.visible = braking and chassis_kind == "supercar"
	boosting = (not airborne) and (not stalled) and boost and throttle>0. and speed>=0. and not boost_recovering and not brake
	drifting = (not airborne) and ((brake and absf(speed)>10. and absf(steer)>.01) or (on_ice and absf(speed)>15. and absf(steer)>.32))
	var class_mult := 1.0 if chassis_kind == "supercar" else (0.94 if chassis_kind == "police" else (0.80 if chassis_kind == "suv" else 0.84))
	var limp_mult := 0.08 if stalled else (0.76 if integrity < 35.0 else 1.0)
	var limit := (55. if paved else (38. if on_ice else 32.)) * class_mult * limp_mult
	if boosting: limit *= (1.62 if nitro_mod > 0 else 1.42)
	var drift_gain := 28.5 if drift_mod > 0 else 19.
	var idle_gain := 12.6 if nitro_mod > 0 else 8.5
	var boost_drain := -22. if nitro_mod > 0 else -28.
	juice += dt*(boost_drain if boosting else (drift_gain if drifting else idle_gain))
	var acceleration := (19. if paved else 14.) * (0.25 if stalled else 1.0)
	if boosting: acceleration += (31. if nitro_mod > 0 else 24.)
	if speed*throttle<0.: acceleration = 26. if on_ice else 39.
	# Longitudinal slope gravity & steep-cliff grade enforcement (stops driving vertically up 70deg cliffs!)
	var sl_n := world.deck_normal(flat(), position.y) if world.deck_height(flat(), position.y) > world.height(flat()) - 0.5 else world.slope(flat())
	var fwd3_g := Vector3(-sin(yaw), 0.0, -cos(yaw))
	var slope_accel := fwd3_g.dot(sl_n) * 18.5
	if airborne:
		# No mid-air ground traction throttle/braking; tiny air drag preserves authentic jump trajectory!
		speed *= exp(-dt * 0.12)
	elif brake and drifting and throttle > 0.1:
		speed = move_toward(speed, limit * 0.72, dt * (3.6 if drift_mod > 0 else 5.2))
	elif brake: speed = move_toward(speed,0.,dt*(12. if (drifting and drift_mod > 0) else (14. if drifting else (24. if on_ice else 43.))))
	elif throttle==0. or stalled: speed = move_toward(speed,0.,dt*(3.4 if on_ice else (8.5 if stalled else 4.6))+absf(speed)*(.036 if on_ice else .056)*dt)
	else: speed = move_toward(speed,throttle*(limit if throttle>0. else 15.),dt*acceleration)
	if not airborne and not brake:
		var hi_cap := maxf(absf(speed), limit * 1.25)
		speed = clampf(speed + slope_accel * dt, -22.0, hi_cap)
	var grade_min := 0.50 if chassis_kind == "suv" else 0.58
	if not airborne and sl_n.y < grade_min and slope_accel < -4.5 and speed > 0.0 and not on_paved:
		speed = move_toward(speed, -3.5, dt * 36.0)
	var rate := lerpf(16.,7.8,smoothstep(12.,60.,absf(speed)))
	if drifting: rate = 24. if drift_mod > 0 else 21.
	if steer==0. or steer*steering<0.: rate = 26.
	steering = move_toward(steering,steer,rate*dt)
	var drift_turn := (2.72 if on_ice else 2.58) if drift_mod > 0 else (2.48 if on_ice else 2.26)
	var turn := 0.0 if airborne else (-steering*signf(speed)*minf(1.,absf(speed)*.18)*(drift_turn if drifting else lerpf(1.87,.88,absf(speed)/78.)))
	var prev_yaw := yaw
	yaw += turn*dt
	var slip_target := 0.0 if airborne else (-turn * ((0.46 if on_ice else 0.30) if drifting else (0.19 if on_ice else 0.073)))
	var slip_rate := (1.9 if on_ice else 3.4) if drifting else (3.1 if on_ice else 8.5)
	slip = lerpf(slip, slip_target, 1. - exp(-dt * slip_rate))
	var dir := Vector2.UP.rotated(-yaw-slip)
	var start := flat()
	var next := world.slide(start,dir*speed*dt,position.y+.24,1.15)
	# 3-point bumper obstacle check with smooth tangential wall-slide (eliminates harsh pinball bounce!)
	var heading2 := Vector2(-sin(yaw), -cos(yaw))
	var bumper_hit := false
	var wall_glanced := false
	for boff: float in [1.25, -1.25]:
		if world.blocked(next + heading2 * boff, position.y + 0.45, 0.85):
			var slide_try := world.slide(start, dir * speed * dt, position.y + 0.45, 1.38)
			var slide_disp := slide_try - start
			var want_step := maxf(0.001, absf(speed) * dt)
			if slide_disp.length() > want_step * 0.35 and not world.blocked(slide_try + heading2 * boff * 0.72, position.y + 0.45, 0.78):
				next = slide_try
				wall_glanced = true
				yaw = lerp_angle(prev_yaw, yaw, 0.35)
			else:
				next = start
				yaw = prev_yaw
				bumper_hit = true
			break
	var ef_next := float(extra_floor_fn.call(next, position.y)) if extra_floor_fn.is_valid() else extra_floor
	var deck_y := maxf(world.deck_height(next,position.y), ef_next)
	var ground_y := maxf(world.footing(next, 1.15), deck_y)
	if airborne:
		air_time += dt
		jump_vel = maxf(-58.0, jump_vel - 24.0 * dt)
		var new_y := position.y + jump_vel * dt
		var ceil_air: float = world.deck_ceiling_y(next, position.y)
		if ceil_air < INF and jump_vel > 0.0 and new_y + 1.45 > ceil_air:
			new_y = ceil_air - 1.45
			jump_vel = -2.0
		var land_crash := 0.0
		if new_y <= ground_y + 0.052 and jump_vel < 0.0:
			var impact_v := absf(jump_vel)
			if not stunt_air and impact_v > 26.0:
				land_crash = (impact_v - 14.0) * 1.45
			new_y = ground_y + 0.052
			airborne = false
			stunt_air = false
			jump_vel = 0.0
		position = Vector3(next.x, new_y, next.y)
		flight_altitude = position.y
		var air_pitch := clampf(jump_vel * 0.024, -0.34, 0.36)
		var desired_air := Basis.from_euler(Vector3(air_pitch, yaw, 0.0))
		basis = basis.slerp(desired_air, 1. - exp(-dt * 8.0)).orthonormalized()
		shadow.visible = (new_y - ground_y) < 32.0
		shadow.position.y = ground_y - new_y + 0.072
		for i in wheels.size():
			wheels[i].rotation.x -= dt * speed / .345
			if i % 2 == 0: wheels[i].rotation.y = -steering * .37
		for jet in jets:
			jet.visible = boosting
		return land_crash
	var grounded_y := _wheel_support_y(world, next, ground_y)
	if ground_y<Island.SEA-.3:
		if position.y - ground_y > 0.55:
			# Driving off a bridge/pier/cliff into deep water enters genuine airborne fall -> submersion!
			airborne = true
			air_time = 0.0
			jump_vel = clampf(-basis.z.y * speed * 0.45, -2.5, 9.0)
			position = Vector3(next.x, position.y + jump_vel * dt, next.y)
			flight_altitude = position.y
			return 0.
		# Smooth hydrodynamic wading drag into ocean surf until submerged (no concrete invisible-wall bounce on wet sand!)
		speed *= exp(-dt * 4.5)
	elif wall_glanced:
		crash = absf(speed) * 0.35
		speed *= 0.72
	elif bumper_hit or next.distance_to(start)<absf(speed)*dt*.58:
		crash = absf(speed)
		speed *= -.14
		var ef_s := float(extra_floor_fn.call(next, position.y)) if extra_floor_fn.is_valid() else extra_floor
		ground_y = maxf(world.footing(next, 1.15), maxf(world.deck_height(next,position.y), ef_s))
		grounded_y = _wheel_support_y(world, next, ground_y)
	elif position.y - grounded_y > 0.95:
		airborne = true
		air_time = 0.0
		jump_vel = clampf(-basis.z.y * speed * 0.45, -2.5, 11.0)
		position = Vector3(next.x, position.y + jump_vel * dt, next.y)
		flight_altitude = position.y
		return 0.
	position = Vector3(next.x, grounded_y + .005, next.y)
	flight_altitude = position.y
	align_body(world,1.-exp(-dt*22.))
	# True damped 4-wheel spring-damper suspension: body squat on launch, nose dive on braking, lateral drift roll & bump heave!
	var spd_a := absf(speed)
	var cur_gear := 5 if spd_a >= 52. else (4 if spd_a >= 38. else (3 if spd_a >= 26. else (2 if spd_a >= 14. else (1 if spd_a >= 1. else 0))))
	if (cur_gear > _last_gear and cur_gear >= 2 and throttle > 0.2) or (prev_speed > 26.0 and throttle <= 0.05 and not braking and spd_a < prev_speed - 0.12):
		backfire_triggered = true
	_last_gear = cur_gear
	var accel_g := clampf((speed - prev_speed) / maxf(0.001, dt), -42.0, 42.0)
	prev_speed = speed
	var road_bump := (sin(world.time * 18.0 + next.x * 0.8) * 0.16 if not paved and absf(speed) > 8.0 else 0.0)
	susp_vel += (-58.0 * susp_heave - 9.2 * susp_vel + road_bump) * dt
	susp_heave = clampf(susp_heave + susp_vel * dt, -0.04, 0.14)
	body.position.y = susp_heave
	var roll_target := clampf(-0.048 * turn * (1.25 if drifting else 1.0), -0.065, 0.065)
	susp_roll = lerpf(susp_roll, roll_target, 1.0 - exp(-dt * 9.5))
	body.rotation.z = susp_roll
	var pitch_target := clampf(accel_g * 0.0018 + (0.036 if boosting else (-0.042 if (braking and absf(speed) > 10.0) else 0.0)), -0.055, 0.055)
	susp_pitch = lerpf(susp_pitch, pitch_target, 1.0 - exp(-dt * 9.0))
	body.rotation.x = susp_pitch
	# Active Aero Rear Wing deployment (rises smoothly above 20m/s, pitches rear edge UP as true downforce Airbrake during braking!)
	if rear_wing:
		var want_lift := 1.0 if (absf(speed) > 20.0 or boosting or (braking and absf(speed) > 12.0)) else 0.0
		wing_lift = lerpf(wing_lift, want_lift, 1. - exp(-dt * 7.5))
		rear_wing.position.y = 0.89 + wing_lift * 0.17
		var want_ab := -0.42 if (braking and absf(speed) > 12.0) else (-0.06 * wing_lift)
		rear_wing.rotation.x = lerpf(rear_wing.rotation.x, want_ab, 1. - exp(-dt * 12.0))
	if brake_rotor_mat:
		var heat_target := 3.8 if (braking and absf(speed) > 12.0) else 0.0
		brake_rotor_mat.emission_energy_multiplier = lerpf(brake_rotor_mat.emission_energy_multiplier, heat_target, 1. - exp(-dt * (9.0 if heat_target > 0.1 else 2.6)))
	for i in wheels.size():
		wheels[i].rotation.x -= dt*speed/.345
		if i%2==0: wheels[i].rotation.y = -steering*.37
	for jet in jets:
		jet.visible = boosting
		var jlen := 1.+.47*sin(world.time*55.)
		jet.scale.y = jlen
		jet.position.z = 2.04 + jlen * 0.45
	return crash
