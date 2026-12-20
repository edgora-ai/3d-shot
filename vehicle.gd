extends Node3D

const Art = preload("res://art.gd")
const Island = preload("res://island.gd")
const SUPERCAR = preload("res://assets/vehicles/supercar.glb")
const HERO_SCENES = [preload("res://assets/chars/lingfeng_pro.glb"), preload("res://assets/chars/muyu_pro.glb")]
const ANIME_SHADER = preload("res://shaders/anime_char.gdshader")
const SCARF_SHADER = preload("res://shaders/scarf.gdshader")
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
var brake_light: MeshInstance3D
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

func _ready():
	art.outline = false
	body = art.node(self)
	panels = art.node(body)
	# Mount genuine artist-modeled Ferrari 458 supercar GLB (BodyPaint, ChassisTrim, 4 real 5-spoke wheels!)
	var car_scene := SUPERCAR.instantiate()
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
			panels.add_child(body_mesh)
		elif mi.name == "ChassisTrim":
			trim_mesh = MeshInstance3D.new()
			trim_mesh.name = "ChassisTrim"
			trim_mesh.mesh = mi.mesh.duplicate()
			for s in trim_mesh.mesh.get_surface_count():
				var sm := trim_mesh.mesh.surface_get_material(s)
				if sm is StandardMaterial3D:
					var dup_m: StandardMaterial3D = sm.duplicate()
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
					trim_mesh.mesh.surface_set_material(s, dup_m)
			body.add_child(trim_mesh)
		elif mi.name.begins_with("Wheel"):
			var wnode := art.node(body, mi.position)
			var wm := MeshInstance3D.new()
			wm.mesh = mi.mesh.duplicate()
			# Ground Ferrari tires (deep matte rubber) & brushed gunmetal 5-spoke alloys (ZERO chalk-white washout!)
			for ws in wm.mesh.get_surface_count():
				var wsm := wm.mesh.surface_get_material(ws)
				if wsm is StandardMaterial3D:
					var wdup: StandardMaterial3D = wsm.duplicate()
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
					wm.mesh.surface_set_material(ws, wdup)
			wnode.add_child(wm)
			wheel_map[mi.name] = wnode
	car_scene.free()
	# Exact wheel order [FL, RL, FR, RR] so wheels[0] & wheels[2] (i%2==0) steer cleanly!
	for wk in ["WheelFL","WheelRL","WheelFR","WheelRR"]:
		if wheel_map.has(wk): wheels.append(wheel_map[wk])
	# Twin glowing rear cyber-turbine exhaust rings tucked cleanly into the Ferrari diffuser
	for side: float in [-1.,1.]:
		art.piece(body,"ring",Vector3(.60*side,.33,2.04),Vector3(.20,.30,.20),"4eeeff",2.4,Vector3(PI*.5,0,0))
		art.piece(body,"orb",Vector3(.60*side,.33,2.02),Vector3(.12,.12,.05),"8efaff",3.0)
	apply_paint()
	# Retractable Aero-Wings for F-key Flight Mode (kept outside `panels`!)
	var plume_mat := ShaderMaterial.new()
	plume_mat.shader = Shader.new()
	plume_mat.shader.code = """shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_add;
varying float h;
void vertex() {
	h = clamp(VERTEX.y+.5,0.,1.);
}
void fragment() {
	float fres = pow(max(0.,dot(NORMAL,VIEW)),1.2);
	float pulse = .78+.22*sin(h*18.-TIME*26.);
	vec3 col = mix(vec3(.24,.88,1.),vec3(.88,1.,1.),h);
	ALBEDO = col*1.65;
	ALPHA = smoothstep(0.,.55,h)*smoothstep(1.,.82,h)*(.35+.65*fres)*pulse*.85;
}"""
	var vtol_scenes := [preload("res://assets/vehicles/vtol_wing_l.glb"), preload("res://assets/vehicles/vtol_wing_r.glb")]
	for side_idx in 2:
		var side := -1. if side_idx == 0 else 1.
		var wing_pivot := art.node(body,Vector3(.95*side,.82,.42))
		var wing_model: Node = vtol_scenes[side_idx].instantiate()
		wing_pivot.add_child(wing_model)
		# Translucent plasma hover downwash plume centered cleanly under the sculpted ducted turbofan pod!
		var tip := Vector3(2.76*side,.08,.18)
		var plume := art.mesh_node(wing_pivot,art.shapes.tube,plume_mat,tip-Vector3.UP*1.12)
		plume.scale = Vector3(.56,2.15,.56)
		plume.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		plume.visible = false
		hover_plumes.append(plume)
		wing_pivot.visible = false
		aero_wings.append(wing_pivot)
	brake_light = art.piece(body,"box",Vector3(0,.74,2.16),Vector3(.76,.048,.038),"ff2511",4.8)
	brake_light.visible = false
	for side: float in [-1.,1.]:
		var jet := art.mesh_node(body, art.shapes.cone, plume_mat, Vector3(.62*side,.34,2.82))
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
	body.add_child(flare)
	flare.position = Vector3(0.,.38,2.62)
	flare.omni_range = 5.2
	flare.light_color = BOOST_GLOW
	flare.light_energy = 0.
	shadow = art.blob(self,Vector2(4.5,7.4),true)
	shadow.position.y = .045
	# Secondary dark tight underbody AO skirt so car feels heavy & planted even on angled grass slopes!
	var skirt := art.blob(body, Vector2(2.35, 4.95), true)
	skirt.position = Vector3(0.0, 0.03, 0.05)
	for jet in jets: jet.visible = false
	driver_seat = art.node(body, Vector3(-0.36, -0.22, 0.28))
	driver_seat.visible = false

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
	inst.scale = Vector3.ONE * 0.84
	driver_seat.add_child(inst)
	var suit_tint := Color.WHITE
	if outfit_id == 1: suit_tint = Color(0.54, 0.80, 1.04)
	elif outfit_id == 2: suit_tint = Color(1.08, 0.68, 0.50)
	for mi_n in inst.find_children("*", "MeshInstance3D", true, false):
		var mi := mi_n as MeshInstance3D
		if not mi or not mi.mesh: continue
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.mesh = mi.mesh.duplicate()
		for s in mi.mesh.get_surface_count():
			var m := mi.mesh.surface_get_material(s)
			if not m is StandardMaterial3D: continue
			var src_m := m as StandardMaterial3D
			var mname := src_m.resource_name.to_lower()
			var sm := ShaderMaterial.new()
			sm.shader = ANIME_SHADER
			sm.set_shader_parameter("has_tex", src_m.albedo_texture != null)
			if src_m.albedo_texture: sm.set_shader_parameter("albedo_tex", src_m.albedo_texture)
			var use_a := src_m.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED or "lash" in mname or "brow" in mname or "eyeline" in mname or "highlight" in mname or "extra" in mname or "hair" in mname
			sm.set_shader_parameter("use_alpha", use_a)
			var tint := src_m.albedo_color
			var mtype := 0
			if "eye" in mname or "highlight" in mname: mtype = 3
			elif "hair" in mname: mtype = 2
			elif "skin" in mname or "face" in mname: mtype = 1
			elif "heropack" in mname:
				mtype = 4
				if "glow" in mname:
					sm.set_shader_parameter("emissive_col", src_m.emission if src_m.emission_enabled else tint)
					sm.set_shader_parameter("emissive_strength", 2.2)
			elif outfit_id > 0 and ("cloth" in mname or "tops" in mname or "bottoms" in mname):
				tint = tint * suit_tint
			sm.set_shader_parameter("albedo_tint", tint)
			sm.set_shader_parameter("mat_type", mtype)
			sm.set_shader_parameter("rim_strength", 0.36 if mtype == 2 else 0.24)
			mi.mesh.surface_set_material(s, sm)
	# Pose seated cleanly in the open-top Ferrari bucket seat (legs tucked forward, hands gripping steering wheel!)
	var skels := inst.find_children("*", "Skeleton3D", true, false)
	if not skels.is_empty():
		driver_skel = skels[0] as Skeleton3D
		driver_skel.reset_bone_poses()
		var pose_bone := func(bname: String, euler_deg: Vector3):
			var idx := driver_skel.find_bone(bname)
			if idx >= 0:
				var rest_q := driver_skel.get_bone_rest(idx).basis.get_rotation_quaternion()
				driver_skel.set_bone_pose_rotation(idx, rest_q * Quaternion.from_euler(Vector3(deg_to_rad(euler_deg.x), deg_to_rad(euler_deg.y), deg_to_rad(euler_deg.z))))
		pose_bone.call("J_Bip_L_UpperLeg", Vector3(-86., 0., 6.))
		pose_bone.call("J_Bip_R_UpperLeg", Vector3(-86., 0., -6.))
		pose_bone.call("J_Bip_L_LowerLeg", Vector3(84., 0., 0.))
		pose_bone.call("J_Bip_R_LowerLeg", Vector3(84., 0., 0.))
		pose_bone.call("J_Bip_L_UpperArm", Vector3(-44., 18., -52.))
		pose_bone.call("J_Bip_R_UpperArm", Vector3(-44., -18., 52.))
		pose_bone.call("J_Bip_L_LowerArm", Vector3(-28., 22., 0.))
		pose_bone.call("J_Bip_R_LowerArm", Vector3(-28., -22., 0.))
		pose_bone.call("J_Bip_C_Spine", Vector3(8., 0., 0.))
		driver_head_idx = driver_skel.find_bone("J_Bip_C_Head")
	# Twin coastal wind-scarf ribbons streaming dynamically back over the Ferrari spider headrest at 120+ KM/H!
	var base_hex := "189896" if runner_id == 0 else "b83a2c"
	var end_hex := "4aece4" if runner_id == 0 else "ff8c44"
	var trim_hex := "ffdf86" if runner_id == 0 else "80f8ee"
	if outfit_id == 1: base_hex = "1e56a8"; end_hex = "54d0ff"; trim_hex = "e8fbff"
	elif outfit_id == 2: base_hex = "b8362a"; end_hex = "ff9e4a"; trim_hex = "ffe898"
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
		var rib := art.mesh_node(driver_seat, art.array_mesh(verts, idx_arr, norms, uvs), smat, Vector3(sx * 0.04, 1.15, 0.14))
		rib.scale = Vector3.ONE * (0.72 if side_i == 0 else 0.58)
		rib.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func tick_driver(dt: float):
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

func illumination(day: float):
	lights.light_energy = (1.-day)*4.2
	flare.light_color = BRAKE_GLOW if braking else BOOST_GLOW
	flare.light_energy = (1.-day)*1.95 if braking else (2.4 if boosting or aero_mode else 0.)

func apply_paint():
	for panel: MeshInstance3D in panels.get_children(): panel.material_override = art.paint(PAINTS[color_index], 0., "lacquer")

func apply_custom_paint(hex: String):
	for panel: MeshInstance3D in panels.get_children():
		panel.material_override = art.paint(hex, 0., "lacquer")

func repaint():
	color_index = (color_index+1)%PAINTS.size()
	apply_paint()

func flat() -> Vector2:
	return Vector2(position.x,position.z)

func toggle_aero(world: Island) -> bool:
	aero_mode = not aero_mode
	if aero_mode:
		flight_altitude = maxf(position.y+1.8,world.height(flat())+3.5)
		vertical_speed = 4.5
		braking = false
		drifting = false
		brake_light.visible = false
	else:
		vertical_speed = 0.
	return aero_mode

func update_wings(dt: float, clock: float):
	wing_deploy = lerpf(wing_deploy,1. if aero_mode else 0.,1.-exp(-dt*9.5))
	var open := wing_deploy>.02
	for i in aero_wings.size():
		var side := i*2.-1.
		aero_wings[i].visible = open
		aero_wings[i].scale = Vector3(maxf(.02,wing_deploy),1.,lerpf(.35,1.,wing_deploy))
		aero_wings[i].rotation.y = side*(1.-wing_deploy)*.75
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
	jump_vel = 0.
	air_time = 0.
	drift_time = 0.
	braking = false
	aero_mode = false
	wing_deploy = 0.
	vertical_speed = 0.
	pitch_tilt = 0.
	brake_light.visible = false
	body.rotation = Vector3.ZERO
	for wheel in wheels: wheel.rotation.y = 0.
	for jet in jets: jet.visible = false
	for i in aero_wings.size():
		aero_wings[i].visible = false
		hover_plumes[i].visible = false
	var gy := maxf(world.height(p), world.deck_height(p, ref_y)) if ref_y > -1e5 else world.height(p)
	position = Vector3(p.x, gy - .015, p.y)
	flight_altitude = position.y
	align_body(world,1.)
	reset_physics_interpolation()

func align_body(world: Island, weight: float):
	var on_d := world.deck_height(flat(), position.y) > world.height(flat()) - 0.5
	var normal := world.deck_normal(flat(), position.y) if on_d else world.slope(flat())
	var right := Vector3.FORWARD.rotated(Vector3.UP,yaw).cross(normal).normalized()
	var desired := Basis(right,normal,right.cross(normal))
	basis = basis.slerp(desired,weight).orthonormalized()

func launch_stunt(up_speed: float, forward_boost := 10.0):
	if aero_mode or airborne: return
	airborne = true
	jump_vel = up_speed
	air_time = 0.0
	speed = maxf(speed + forward_boost, 34.0)

func drive(dt: float, throttle: float, steer: float, brake: bool, boost: bool, world: Island, descend := false) -> float:
	was_boosting = boosting
	update_wings(dt,world.time)
	tick_driver(dt)
	if aero_mode:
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
		var next := (flat()+dir*speed*dt).clamp(Vector2.ONE*-Island.EDGE,Vector2.ONE*Island.EDGE)
		var floor_h := maxf(Island.SEA+1.8,maxf(world.height(next),world.deck_height(next,flight_altitude))+2.2)
		flight_altitude = clampf(flight_altitude+vertical_speed*dt,floor_h,380.)
		position = Vector3(next.x,flight_altitude,next.y)
		pitch_tilt = lerpf(pitch_tilt,clampf(vertical_speed*.025-throttle*.04,-.32,.32),1.-exp(-dt*8.))
		var desired := Basis.from_euler(Vector3(pitch_tilt,yaw,0.))
		basis = basis.slerp(desired,1.-exp(-dt*11.)).orthonormalized()
		body.rotation.z = lerpf(body.rotation.z,-steering*.34,1.-exp(-dt*7.))
		shadow.visible = flight_altitude-world.height(next)<24.
		shadow.position.y = world.height(next)-flight_altitude+.08
		for jet in jets:
			jet.visible = boosting or speed>8.
			jet.scale.y = (.65 if not boosting else 1.25)+.38*sin(world.time*55.)
		return 0.
	shadow.visible = true
	shadow.position.y = .072
	var crash := 0.
	var surf := world.surface_kind(flat(), position.y)
	on_ice = (surf == 3)
	var paved := world.road_distance(flat())<8. or world.deck_height(flat(),position.y)>-1e5
	braking = brake or speed*throttle<0.
	brake_light.visible = braking
	boosting = boost and throttle>0. and speed>=0. and not boost_recovering and not brake
	drifting = (brake and absf(speed)>10. and absf(steer)>.01) or (on_ice and absf(speed)>15. and absf(steer)>.32)
	var limit := 55. if paved else (38. if on_ice else 32.)
	if boosting: limit *= (1.62 if nitro_mod > 0 else 1.42)
	var drift_gain := 28.5 if drift_mod > 0 else 19.
	var idle_gain := 12.6 if nitro_mod > 0 else 8.5
	var boost_drain := -22. if nitro_mod > 0 else -28.
	juice += dt*(boost_drain if boosting else (drift_gain if drifting else idle_gain))
	var acceleration := 19. if paved else 14.
	if boosting: acceleration += (31. if nitro_mod > 0 else 24.)
	if speed*throttle<0.: acceleration = 26. if on_ice else 39.
	if brake: speed = move_toward(speed,0.,dt*(12. if (drifting and drift_mod > 0) else (14. if drifting else (24. if on_ice else 43.))))
	elif throttle==0.: speed = move_toward(speed,0.,dt*(3.4 if on_ice else 4.6)+absf(speed)*(.036 if on_ice else .056)*dt)
	else: speed = move_toward(speed,throttle*(limit if throttle>0. else 15.),dt*acceleration)
	var rate := lerpf(16.,7.8,smoothstep(12.,60.,absf(speed)))
	if drifting: rate = 24. if drift_mod > 0 else 21.
	if steer==0. or steer*steering<0.: rate = 26.
	steering = move_toward(steering,steer,rate*dt)
	var drift_turn := (2.72 if on_ice else 2.58) if drift_mod > 0 else (2.48 if on_ice else 2.26)
	var turn := -steering*signf(speed)*minf(1.,absf(speed)*.18)*(drift_turn if drifting else lerpf(1.87,.88,absf(speed)/78.))
	yaw += turn*dt
	var slip_target := -turn * ((0.46 if on_ice else 0.29) if drifting else (0.19 if on_ice else 0.073))
	var slip_rate := (2.3 if on_ice else 5.2) if drifting else (3.1 if on_ice else 8.5)
	slip = lerpf(slip, slip_target, 1. - exp(-dt * slip_rate))
	var dir := Vector2.UP.rotated(-yaw-slip)
	var start := flat()
	var next := world.slide(start,dir*speed*dt,position.y+.24,1.15)
	var deck_y := world.deck_height(next,position.y)
	var ground_y := maxf(world.height(next),deck_y)
	if airborne:
		air_time += dt
		jump_vel -= 24.0 * dt
		var new_y := position.y + jump_vel * dt
		if new_y <= ground_y + 0.052 and jump_vel < 0.0:
			new_y = ground_y + 0.052
			airborne = false
			jump_vel = 0.0
		position = Vector3(next.x, new_y, next.y)
		flight_altitude = position.y
		var air_pitch := clampf(jump_vel * 0.024, -0.34, 0.36)
		var desired_air := Basis.from_euler(Vector3(air_pitch, yaw, 0.0))
		basis = basis.slerp(desired_air, 1. - exp(-dt * 8.0)).orthonormalized()
		shadow.visible = (new_y - ground_y) < 32.0
		shadow.position.y = ground_y - new_y + 0.072
		for jet in jets:
			jet.visible = true
			jet.scale.y = 1.15 + 0.35 * sin(world.time * 55.)
		return 0.
	if ground_y<Island.SEA-.3:
		next = start
		crash = absf(speed)
		speed = -signf(speed)*4.
		ground_y = maxf(world.height(next),world.deck_height(next,position.y))
	elif next.distance_to(start)<absf(speed)*dt*.58:
		crash = absf(speed)
		speed *= -.19
		ground_y = maxf(world.height(next),world.deck_height(next,position.y))
	position = Vector3(next.x,ground_y+.005,next.y)
	flight_altitude = position.y
	align_body(world,1.-exp(-dt*22.))
	body.rotation.z = lerpf(body.rotation.z,-.045*turn,1.-exp(-dt*9.))
	for i in wheels.size():
		wheels[i].rotation.x -= dt*speed/.419
		if i%2==0: wheels[i].rotation.y = -steering*.37
	for jet in jets:
		jet.visible = boosting
		jet.scale.y = 1.+.47*sin(world.time*55.)
	return crash
