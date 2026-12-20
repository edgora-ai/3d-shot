extends Node3D

const Art = preload("res://art.gd")
const Island = preload("res://island.gd")
const BOAT_GLB = preload("res://assets/world/yacht_cruiser.glb")
const HERO_SCENES = [preload("res://assets/chars/lingfeng_pro.glb"), preload("res://assets/chars/muyu_pro.glb")]
const ANIME_SHADER = preload("res://shaders/anime_char.gdshader")

var art := Art.new()
var hull: Node3D
var jets: Array[Node3D] = []
var pilot_seat: Node3D
var pilot_key := Vector2i(-1, -1)

var yaw := 0.0
var speed := 0.0
var steering := 0.0
var juice := 100.0
var boosting := false
var wake_acc := 0.0
var spray_acc := 0.0
var clock := 0.0

func _ready():
	art.outline = false
	hull = art.node(self)
	var inst: Node3D = BOAT_GLB.instantiate()
	inst.scale = Vector3(0.58, 0.56, 0.62)
	inst.position = Vector3(0.0, 0.14, 0.0)
	for mi_n in inst.find_children("*", "MeshInstance3D", true, false):
		var mi := mi_n as MeshInstance3D
		if not mi or not mi.mesh: continue
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.visibility_range_end = 1100.0
		for s in mi.mesh.get_surface_count():
			var bm := mi.mesh.surface_get_material(s)
			if bm is StandardMaterial3D:
				var sm: StandardMaterial3D = bm.duplicate()
				var mlow := sm.resource_name.to_lower()
				sm.vertex_color_use_as_albedo = true
				if "glass" in mlow or "window" in mlow:
					sm.albedo_color = Color(0.05, 0.12, 0.20, 0.72)
					sm.roughness = 0.05
					sm.metallic = 0.62
				else:
					sm.albedo_color = sm.albedo_color.darkened(0.08)
					sm.roughness = 0.18
					sm.metallic = 0.24
				sm.clearcoat_enabled = true
				sm.clearcoat = 0.98
				sm.clearcoat_roughness = 0.035
				mi.set_surface_override_material(s, sm)
	hull.add_child(inst)
	# Sleek Pacific Hydrofoil Sport Yacht Cruiser trim: navigation beacons, glowing underwater hydrofoils, waterline foam collar & twin turbojets!
	var nav_l := art.piece(hull, "orb", Vector3(-1.18, 1.05, -2.65), Vector3(0.14, 0.10, 0.22), "ff3a48", 3.2)
	var nav_r := art.piece(hull, "orb", Vector3( 1.18, 1.05, -2.65), Vector3(0.14, 0.10, 0.22), "42ff9a", 3.2)
	var bow_l := art.piece(hull, "orb", Vector3(0.0, 1.08, -4.42), Vector3(0.26, 0.14, 0.28), "dff8ff", 4.2)
	# Twin glowing underwater cyan hydrofoil stabilizer wings flanking the stern hull
	var foil_l := art.piece(hull, "box", Vector3(-1.35, -0.18, 1.65), Vector3(1.15, 0.07, 0.42), "28e6ff", 1.8, Vector3(0., 0.12, -0.14))
	var foil_r := art.piece(hull, "box", Vector3( 1.35, -0.18, 1.65), Vector3(1.15, 0.07, 0.42), "28e6ff", 1.8, Vector3(0., -0.12, 0.14))
	for g in [nav_l, nav_r, bow_l, foil_l, foil_r]:
		g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Organic animated foaming waterline contact collar hugging the yacht hull where hull cuts the ocean!
	var collar_mat := ShaderMaterial.new()
	collar_mat.shader = Shader.new()
	collar_mat.shader.code = """shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float ring = smoothstep(0.55, 0.80, r) * (1.0 - smoothstep(0.84, 1.0, r));
	float ripples = 0.65 + 0.35 * sin(atan(p.y, p.x) * 14.0 - TIME * 7.5 + r * 12.0);
	ALBEDO = mix(vec3(0.52, 0.94, 1.0), vec3(0.96, 1.0, 1.0), ripples);
	ALPHA = ring * ripples * 0.58;
}"""
	var collar := art.mesh_node(hull, art.shapes.flat, collar_mat, Vector3(0.0, 0.04, 0.15))
	collar.scale = Vector3(3.45, 1.0, 9.6)
	collar.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var plume_mat := ShaderMaterial.new()
	plume_mat.shader = Shader.new()
	plume_mat.shader.code = """shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_add;
varying float vy;
void vertex() { vy = clamp(VERTEX.y + 0.5, 0.0, 1.0); }
void fragment() {
	float fres = pow(max(0.0, abs(dot(NORMAL, VIEW))), 1.5);
	float pulse = 0.82 + 0.18 * sin(vy * 22.0 - TIME * 32.0);
	ALBEDO = mix(vec3(0.32, 0.90, 1.0), vec3(0.95, 1.0, 1.0), vy);
	ALPHA = smoothstep(0.0, 0.25, vy) * smoothstep(1.0, 0.72, vy) * fres * pulse * 0.62;
}"""
	for side: float in [-0.62, 0.62]:
		var noz := art.piece(hull, "ring", Vector3(side, 0.34, 4.38), Vector3(0.28, 0.32, 0.28), "4ef4ff", 2.8, Vector3(PI * 0.5, 0., 0.))
		noz.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var plume := art.mesh_node(hull, art.shapes.cone, plume_mat, Vector3(side, 0.32, 5.18))
		plume.rotation = Vector3(PI * 0.5, 0., 0.)
		plume.scale = Vector3(0.40, 1.75, 0.40)
		plume.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		plume.visible = false
		jets.append(plume)
	pilot_seat = art.node(hull, Vector3(0.0, 1.18, 0.65))
	pilot_seat.visible = false

func set_pilot(active: bool, runner_id := 0, outfit_id := 0):
	if not pilot_seat: return
	pilot_seat.visible = active
	if not active: return
	var key := Vector2i(runner_id, outfit_id)
	if pilot_key == key and pilot_seat.get_child_count() > 0: return
	pilot_key = key
	for ch in pilot_seat.get_children(): ch.queue_free()
	var sc: Node3D = HERO_SCENES[clampi(runner_id, 0, HERO_SCENES.size() - 1)].instantiate()
	sc.scale = Vector3.ONE * 0.88
	sc.position = Vector3(0.0, -0.45, 0.0)
	# Pose pilot seated comfortably at the open flybridge helm gripping the yacht steering wheel!
	var skels := sc.find_children("*", "Skeleton3D", true, false)
	if not skels.is_empty():
		var pskel := skels[0] as Skeleton3D
		pskel.reset_bone_poses()
		var pose_b := func(bname: String, euler_deg: Vector3):
			var idx := pskel.find_bone(bname)
			if idx >= 0:
				var rest_q := pskel.get_bone_rest(idx).basis.get_rotation_quaternion()
				pskel.set_bone_pose_rotation(idx, rest_q * Quaternion.from_euler(Vector3(deg_to_rad(euler_deg.x), deg_to_rad(euler_deg.y), deg_to_rad(euler_deg.z))))
		pose_b.call("J_Bip_L_UpperLeg", Vector3(-78., 0., 5.))
		pose_b.call("J_Bip_R_UpperLeg", Vector3(-78., 0., -5.))
		pose_b.call("J_Bip_L_LowerLeg", Vector3(76., 0., 0.))
		pose_b.call("J_Bip_R_LowerLeg", Vector3(76., 0., 0.))
		pose_b.call("J_Bip_L_UpperArm", Vector3(-36., 14., 62.))
		pose_b.call("J_Bip_R_UpperArm", Vector3(-36., -14., -62.))
		pose_b.call("J_Bip_L_LowerArm", Vector3(-28., -20., 0.))
		pose_b.call("J_Bip_R_LowerArm", Vector3(-28., 20., 0.))
		pose_b.call("J_Bip_C_Spine", Vector3(6., 0., 0.))
	var suit_tint := Color.WHITE
	if outfit_id == 1: suit_tint = Color(0.54, 0.80, 1.04)
	elif outfit_id == 2: suit_tint = Color(1.08, 0.68, 0.50)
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
			var sm := ShaderMaterial.new()
			sm.shader = ANIME_SHADER
			sm.set_shader_parameter("has_tex", src_m.albedo_texture != null)
			if src_m.albedo_texture: sm.set_shader_parameter("albedo_tex", src_m.albedo_texture)
			var use_a := src_m.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED or "lash" in mlow or "brow" in mlow or "eyeline" in mlow or "highlight" in mlow or "extra" in mlow or "hair" in mlow
			sm.set_shader_parameter("use_alpha", use_a)
			var mtype := 3 if ("eye" in mlow or "highlight" in mlow) else (2 if "hair" in mlow else (1 if ("skin" in mlow or "face" in mlow or "body" in mlow) else 0))
			var tint := src_m.albedo_color
			if mtype == 0 and outfit_id > 0: tint = tint * suit_tint
			sm.set_shader_parameter("albedo_tint", tint)
			sm.set_shader_parameter("mat_type", mtype)
			sm.set_shader_parameter("rough_val", 0.14 if mtype == 3 else (0.44 if mtype == 2 else 0.58))
			sm.set_shader_parameter("rim_strength", 0.34)
			mi.set_surface_override_material(s, sm)
	pilot_seat.add_child(sc)

func flat() -> Vector2:
	return Vector2(position.x, position.z)

func dock(world: Island, p: Vector2, facing := 0.0):
	yaw = facing
	speed = 0.0
	steering = 0.0
	boosting = false
	juice = 100.0
	var water_p := find_water_spot(world, p)
	position = Vector3(water_p.x, Island.SEA + 0.14, water_p.y)
	rotation = Vector3(0.0, yaw, 0.0)
	hull.rotation = Vector3.ZERO
	for j in jets: j.visible = false
	reset_physics_interpolation()

func find_water_spot(world: Island, p: Vector2) -> Vector2:
	if world.height(p) < Island.SEA - 0.45:
		return p
	for r_step in range(1, 24):
		var rad := float(r_step) * 4.5
		for k in 12:
			var a := float(k) * TAU / 12.0
			var cand := p + Vector2(cos(a), sin(a)) * rad
			if world.height(cand) < Island.SEA - 0.55:
				return cand
	return p

func idle_bob(dt: float):
	clock += dt
	position.y = Island.SEA + 0.14 + sin(clock * 2.1 + position.x * 0.03) * 0.10
	hull.rotation.x = lerpf(hull.rotation.x, sin(clock * 1.7) * 0.035, minf(1.0, dt * 4.0))
	hull.rotation.z = lerpf(hull.rotation.z, cos(clock * 1.4) * 0.045, minf(1.0, dt * 4.0))

func sail(dt: float, throttle: float, steer: float, boost: bool, world: Island, fx = null):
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
	var turn_auth := clampf(absf(speed) * 0.14 + 0.35, 0.35, 1.0)
	yaw -= steering * dt * (1.72 if not boosting else 1.48) * turn_auth * (1.0 if speed >= -0.2 else -1.0)
	var dir := Vector2.UP.rotated(-yaw)
	var next := (flat() + dir * speed * dt).clamp(Vector2.ONE * (-Island.EDGE + 60.0), Vector2.ONE * (Island.EDGE - 60.0))
	# Keep speedboat gliding over open water, smoothly deflecting off shallow beaches & rocky coasts!
	if world.height(next) > Island.SEA - 0.18:
		var cand_x := Vector2(next.x, position.z)
		var cand_z := Vector2(position.x, next.y)
		if world.height(cand_x) < Island.SEA - 0.18:
			next = cand_x
			speed *= 0.85
		elif world.height(cand_z) < Island.SEA - 0.18:
			next = cand_z
			speed *= 0.85
		else:
			next = flat()
			speed *= -0.22
	var swell := sin(clock * 2.8 + next.x * 0.05) * 0.10 + cos(clock * 2.1 + next.y * 0.04) * 0.08
	var plane_lift := clampf(absf(speed) * 0.008, 0.0, 0.24)
	position = Vector3(next.x, Island.SEA + 0.12 + swell + plane_lift, next.y)
	rotation = Vector3(0.0, yaw, 0.0)
	var pitch_planing := clampf(speed * 0.0058 + (0.04 if boosting else 0.0), -0.06, 0.22)
	var roll_bank := -steering * clampf(absf(speed) / 28.0, 0.15, 1.0) * 0.32
	hull.rotation.x = lerpf(hull.rotation.x, pitch_planing + sin(clock * 3.4) * 0.025, 1.0 - exp(-dt * 8.0))
	hull.rotation.z = lerpf(hull.rotation.z, roll_bank, 1.0 - exp(-dt * 7.5))
	for j in jets:
		j.visible = boosting or speed > 14.0
		j.scale.y = (1.35 if boosting else 0.65) + 0.28 * sin(clock * 48.0)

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
