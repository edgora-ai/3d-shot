class_name EcologyBiomeBuilder
extends RefCounted
## Layer 3 Extracted Ecology Biome Landmarks, Waterfalls, God-Rays, Weather & Stunt Ramps Builder.
## Extracted from ecology.gd to keep every runtime script strictly <= 1,200 LOC.

const STUNT_RAMP_SCENE = preload("res://assets/props/stunt_ramp_pro.glb")
const GODRAY_SHADER = preload("res://shaders/godray.gdshader")
const SNOW_SHADER = preload("res://shaders/snow.gdshader")
const RIVER_SHADER = preload("res://shaders/river.gdshader")
const FALLS_SHADER = preload("res://shaders/falls.gdshader")
const CRITTERS_SHADER = preload("res://shaders/critters.gdshader")
const WATERFALL_MIST_SHADER = preload("res://shaders/waterfall_mist.gdshader")
const RAIN_STREAKS_SHADER = preload("res://shaders/rain_streaks.gdshader")
const SAND_WISPS_SHADER = preload("res://shaders/sand_wisps.gdshader")

static var _ramp_glow_mats := {}


static func clear_caches() -> void:
	_ramp_glow_mats.clear()


static func build_biome_landmarks(eco: Node3D) -> void:
	var world: Node3D = eco.world
	var art = eco.art
	var rng := RandomNumberGenerator.new()
	rng.seed = 70711
	eco.landmark_colliders.clear()
	if world.map_id != world.MapId.DESERT:
		var snow_spots := [
			Vector2(-1042., -1058.), Vector2(-934., -956.), Vector2(-1145., -920.),
			Vector2(-1078., -842.), Vector2(-958., -752.), Vector2(-1008., -1135.),
			Vector2(-872., -884.), Vector2(-1182., -1024.), Vector2(-912., -1068.),
			Vector2(-1096., -744.), Vector2(-888., -786.), Vector2(-996., -696.),
		]
		for p in snow_spots:
			if world.road_distance(p) < 22. or p.distance_to(Vector2(-820., -780.)) < 34.:
				continue
			var h: float = world.height(p)
			if h < 148.:
				continue
			var sc := rng.randf_range(1.6, 3.0)
			var sy_sc := sc * rng.randf_range(0.95, 1.40)
			art.stamp_glb("snow_crag", Vector3(p.x, h - 1.5, p.y), Vector3(sc, sy_sc, sc), Vector3(0., rng.randf() * TAU, 0.), 2600., false)
			eco.landmark_colliders.append({"xz": p, "r": 4.2 * sc, "base_y": h - 2.0, "top_y": h + 10.5 * sy_sc})

	if world.map_id != world.MapId.FROST:
		var arch_spots := [
			[Vector2(1235., 1068.), 1.55, 0.45],
			[Vector2(1176., 826.), 1.35, -0.72],
			[Vector2(968., 1148.), 1.50, 1.15],
			[Vector2(1318., 958.), 1.25, 0.18],
			[Vector2(1118., 1122.), 1.40, -1.05],
			[Vector2(1010., 848.), 1.20, 0.85],
			[Vector2(1284., 840.), 1.30, 1.50],
		]
		for cfg in arch_spots:
			var p: Vector2 = cfg[0]
			if world.road_distance(p) < 24.:
				continue
			var sc: float = cfg[1]
			var ayaw: float = float(cfg[2])
			var leg_dir := Vector2(cos(ayaw), -sin(ayaw))
			var p_left: Vector2 = p - leg_dir * (17.5 * sc)
			var p_right: Vector2 = p + leg_dir * (17.5 * sc)
			var h_mid: float = world.height(p)
			var h_left: float = world.height(p_left)
			var h_right: float = world.height(p_right)
			var arch_y: float = minf(h_mid, minf(h_left, h_right)) - 3.2
			art.stamp_glb("mesa_arch", Vector3(p.x, arch_y, p.y), Vector3.ONE * sc, Vector3(0., ayaw, 0.), 2400., false)
			for lpos in [p_left, p_right]:
				var lh: float = world.height(lpos)
				art.stamp_glb("rock_face", Vector3(lpos.x, lh - 1.4, lpos.y), Vector3(3.4, 3.6, 3.4) * sc, Vector3(0.0, ayaw + 0.7, 0.0), 1400., false)
				eco.landmark_colliders.append({"xz": lpos, "r": 4.2 * sc, "base_y": lh - 2.0, "top_y": lh + 12.0 * sc})

	if world.map_id != world.MapId.PACIFIC:
		return
	var blossom_spots := [
		[Vector2(-24., 590.), 11.2], [Vector2(-54., 538.), 11.6], [Vector2(30., 566.), 11.8],
		[Vector2(-56., 492.), 13.4], [Vector2(44., 456.), 12.2], [Vector2(-18., 440.), 11.5],
		[Vector2(-460., -414.), 16.5], [Vector2(-408., -418.), 15.8], [Vector2(-516., -390.), 15.2],
		[Vector2(-818., 300.), 13.5], [Vector2(-872., 284.), 12.8],
		[Vector2(664., -336.), 12.2], [Vector2(702., -368.), 11.6], [Vector2(742., -442.), 11.4],
		[Vector2(822., -526.), 11.2], [Vector2(652., -476.), 12.0],
	]
	for bcfg in blossom_spots:
		var p: Vector2 = bcfg[0]
		if world.road_distance(p) < 11.5:
			continue
		if p.distance_to(Vector2(-32.5, 560.5)) < 18.0:
			continue
		var tree_clash := false
		for ts in world.tree_spots:
			var tb: Vector3 = ts.base
			if Vector2(tb.x - p.x, tb.z - p.y).length() < 9.5:
				tree_clash = true
				break
		if tree_clash:
			continue
		var h: float = world.height(p)
		if h < world.SEA + 1.5:
			continue
		var sz: float = bcfg[1]
		var b_bury: float = (1.0 - float((world.slope(p) as Vector3).y)) * sz * 0.42 + 0.36
		art.stamp_glb("blossom", Vector3(p.x, h - b_bury, p.y), Vector3(sz * 1.15, sz, sz * 1.15), Vector3(0., rng.randf() * TAU, 0.), 1800., p.distance_to(world.START) < 140.)
		if world.has_method("_register_tree"):
			world._register_tree(Vector3(p.x, h, p.y), h + clampf(sz * 0.52, 4.8, 8.2), 0.52, 0)


static func build_waterfalls_and_rivers(eco: Node3D) -> void:
	var world: Node3D = eco.world
	var art = eco.art
	if world.map_id != world.MapId.PACIFIC:
		return
	eco.falls_mat = ShaderMaterial.new()
	eco.falls_mat.shader = FALLS_SHADER
	eco.falls_mat.set_shader_parameter("day", world.light_level)
	eco.falls_mat.set_shader_parameter("dusk", world.twilight)
	eco.mist_mat = ShaderMaterial.new()
	eco.mist_mat.shader = WATERFALL_MIST_SHADER

	var cascades := [
		[Vector2(-384., -392.), Vector2(-346., -306.), 26.0, 38.0, 68.0],
		[Vector2(-446., -388.), Vector2(-402., -302.), 30.0, 42.0, 74.0],
		[Vector2(-516., -362.), Vector2(-468., -282.), 18.0, 30.0, 52.0],
		[Vector2(-986., -786.), Vector2(-936., -724.), 16.0, 24.0, 52.0],
		[Vector2(-824., 392.), Vector2(-816., 320.), 14.0, 18.0, 44.0],
	]
	for cf in cascades:
		var top_p: Vector2 = cf[0]
		var bot_p: Vector2 = cf[1]
		var w: float = cf[2]
		var dist_wf: float = top_p.distance_to(bot_p)
		var curve: float = maxf(float(cf[3]), dist_wf / 1.38)
		var top_y: float = world.height(top_p) + 4.5
		var bot_y: float = maxf(world.SEA, world.height(bot_p)) - 1.2
		var drop: float = maxf(18.0, top_y - bot_y)
		var dir2 := (bot_p - top_p).normalized()
		var yaw := atan2(dir2.x, dir2.y)

		var wf_mesh: ArrayMesh = art.make_waterfall_mesh(w, drop, curve)
		var wf_node: MeshInstance3D = art.mesh_node(eco, wf_mesh, eco.falls_mat, Vector3(top_p.x, top_y, top_p.y))
		wf_node.rotation.y = yaw
		wf_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		wf_node.visibility_range_end = 1400.0
		var veil: MeshInstance3D = art.mesh_node(wf_node, art.make_waterfall_mesh(w * 0.62, drop * 0.98, curve * 1.16), eco.falls_mat, Vector3(0., -0.5, 0.8))
		veil.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		veil.visibility_range_end = 1400.0

		var right2 := Vector2(-dir2.y, dir2.x)
		var back_xz := top_p + dir2 * (curve * 0.14)
		var back_h := lerpf(bot_y, top_y, 0.44)
		art.stamp_glb("rock_face", Vector3(back_xz.x, back_h, back_xz.y), Vector3(w * 0.56, drop * 0.52, w * 0.42), Vector3(0.0, yaw, 0.0), 3600.0, false)
		eco.landmark_colliders.append({"xz": back_xz, "r": w * 0.34, "base_y": bot_y - 2.0, "top_y": top_y + 2.0})
		for fside: float in [-1.0, 1.0]:
			var bank_xz := top_p + right2 * (fside * w * 0.54) + dir2 * (curve * 0.44)
			var bank_y := lerpf(bot_y, top_y, 0.36)
			var bx_sc := w * 0.10 if fside < 0.0 else w * 0.36
			art.stamp_glb("coastal_cliff_b" if fside < 0.0 else "rock_face_b", Vector3(bank_xz.x, bank_y, bank_xz.y), Vector3(bx_sc, drop * 0.44, w * 0.34), Vector3(0.0, yaw + fside * 0.45, 0.0), 3600.0, false)
			eco.landmark_colliders.append({"xz": bank_xz, "r": w * 0.24, "base_y": bot_y - 2.0, "top_y": top_y})
			var foot_xz := bot_p + right2 * (fside * w * 0.52)
			var foot_h: float = world.height(foot_xz)
			if foot_h >= world.SEA - 1.5:
				art.stamp_glb("boulder", Vector3(foot_xz.x, foot_h - 0.55, foot_xz.y), Vector3.ONE * (w * 0.22), Vector3(0.0, yaw + fside, 0.0), 2600.0, false)
				eco.landmark_colliders.append({"xz": foot_xz, "r": w * 0.16, "base_y": foot_h - 1.0, "top_y": foot_h + w * 0.20})

		var plunge := Vector3(top_p.x + dir2.x * curve * 1.25, bot_y + 3.2, top_p.y + dir2.y * curve * 1.25)
		var mist: MeshInstance3D = art.mesh_node(eco, art.shapes.orb, eco.mist_mat, plunge)
		mist.scale = Vector3(w * 1.65, w * 0.72, w * 1.65)
		mist.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mist.visibility_range_end = 1400.0
		eco.mist_plumes.append(mist)
		eco.waterfall_spots.append({"base": plunge, "top_y": top_y, "radius": float(cf[4])})

	eco.river_mat = ShaderMaterial.new()
	eco.river_mat.shader = RIVER_SHADER
	eco.river_mat.render_priority = 1
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var uvs := PackedVector2Array()
	var indices := PackedInt32Array()
	var segs := 40
	var dist_acc := 0.0
	var prev_c := Vector2.ZERO
	for i in segs + 1:
		var t := float(i) / float(segs)
		var x := lerpf(-925.0, -720.0, t)
		var z := 160.0 + sin(x * 0.0075) * 76.0 - x * 0.07
		var c := Vector2(x, z)
		if i > 0:
			dist_acc += c.distance_to(prev_c)
		prev_c = c
		var xn := lerpf(-925.0, -720.0, minf(1.0, t + 0.02))
		var zn := 160.0 + sin(xn * 0.0075) * 76.0 - xn * 0.07
		var fwd := (Vector2(xn, zn) - c).normalized()
		if i == segs:
			fwd = Vector2(1.0, 0.2).normalized()
		var right := Vector2(-fwd.y, fwd.x)
		var half_w := lerpf(13.0, 19.0, t)
		var y_r: float = float(world.SEA) + 0.09
		var p_l := c - right * half_w
		var p_r := c + right * half_w
		verts.append(Vector3(p_l.x, y_r, p_l.y))
		verts.append(Vector3(p_r.x, y_r, p_r.y))
		normals.append(Vector3.UP)
		normals.append(Vector3.UP)
		uvs.append(Vector2(0.0, dist_acc))
		uvs.append(Vector2(1.0, dist_acc))
		if i > 0:
			var k := i * 2
			indices.append_array([k - 2, k, k - 1, k - 1, k, k + 1])
	var river_mesh: ArrayMesh = art.array_mesh(verts, indices, normals, uvs)
	var river_node: MeshInstance3D = art.mesh_node(eco, river_mesh, eco.river_mat)
	river_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	river_node.visibility_range_end = 1400.0


static func build_godrays(eco: Node3D) -> void:
	var art = eco.art
	eco.godray_mat = ShaderMaterial.new()
	eco.godray_mat.shader = GODRAY_SHADER
	var shafts := [
		[Vector3(-420., 84., -360.), Vector3(28., 155., 28.), Vector3(0.32, 0.25, -0.22)],
		[Vector3(-190., 76., 240.),  Vector3(24., 138., 24.), Vector3(0.30, 0.20, -0.24)],
		[Vector3(-64., 102., 480.),  Vector3(20., 120., 20.), Vector3(0.28, 0.22, -0.20)],
		[Vector3(-820., 74., 320.),  Vector3(24., 130., 24.), Vector3(0.32, 0.20, -0.24)],
		[Vector3(-960., 265., -820.),Vector3(34., 185., 34.), Vector3(0.34, 0.18, -0.26)],
		[Vector3(1140., 165., 960.), Vector3(32., 165., 32.), Vector3(0.30, 0.24, -0.22)],
	]
	var beam_mesh: ArrayMesh = art.make_sunbeam_mesh()
	for s in shafts:
		var ray: MeshInstance3D = art.mesh_node(eco, beam_mesh, eco.godray_mat, s[0])
		ray.scale = s[1]
		ray.rotation = s[2]
		ray.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		ray.visibility_range_end = 1100.0
		eco.godray_nodes.append(ray)


static func build_lightning_bolt(eco: Node3D) -> void:
	var art = eco.art
	eco.bolt_root = art.node(eco)
	eco.bolt_root.visible = false
	eco.bolt_mat = StandardMaterial3D.new()
	eco.bolt_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	eco.bolt_mat.albedo_color = Color(0.88, 0.96, 1.0)
	eco.bolt_mat.emission_enabled = true
	eco.bolt_mat.emission = Color(0.75, 0.92, 1.0)
	eco.bolt_mat.emission_energy_multiplier = 8.5
	eco.bolt_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	var pts := [
		Vector3(0, 420, 0), Vector3(16, 355, -10), Vector3(-12, 290, 14),
		Vector3(22, 225, -8), Vector3(-8, 160, 12), Vector3(14, 98, -6),
		Vector3(-6, 46, 5), Vector3(0, 0, 0),
	]
	var branches := [
		[pts[1], Vector3(58, 298, -28), Vector3(84, 245, -40)],
		[pts[3], Vector3(-48, 168, -26), Vector3(-76, 118, -32)],
		[pts[4], Vector3(44, 112, 34), Vector3(64, 68, 46)],
	]
	for i in pts.size() - 1:
		var a: Vector3 = pts[i]
		var b: Vector3 = pts[i + 1]
		var seg: MeshInstance3D = art.mesh_node(eco.bolt_root, art.shapes.tube, eco.bolt_mat, (a + b) * 0.5)
		seg.basis = art.from_y(b - a).scaled_local(Vector3(1.85, a.distance_to(b), 1.85))
		seg.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for br in branches:
		for i in br.size() - 1:
			var a: Vector3 = br[i]
			var b: Vector3 = br[i + 1]
			var seg: MeshInstance3D = art.mesh_node(eco.bolt_root, art.shapes.tube, eco.bolt_mat, (a + b) * 0.5)
			seg.basis = art.from_y(b - a).scaled_local(Vector3(0.95, a.distance_to(b), 0.95))
			seg.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


static func build_snow_and_critters(eco: Node3D) -> void:
	var world: Node3D = eco.world
	var art = eco.art
	var rng := RandomNumberGenerator.new()
	rng.seed = 42991
	eco.snow_node = MultiMeshInstance3D.new()
	eco.snow_mat = ShaderMaterial.new()
	eco.snow_mat.shader = SNOW_SHADER
	var sm := MultiMesh.new()
	sm.transform_format = MultiMesh.TRANSFORM_3D
	sm.mesh = art.shapes.gem
	sm.instance_count = 420
	for i in sm.instance_count:
		sm.set_instance_transform(i, Transform3D(Basis.IDENTITY, Vector3(rng.randf() * 32., rng.randf() * 18., rng.randf() * 32.)))
	eco.snow_node.multimesh = sm
	eco.snow_node.material_override = eco.snow_mat
	eco.snow_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	eco.snow_node.custom_aabb = AABB(Vector3(-world.HALF, -80., -world.HALF), Vector3(world.SPAN, 920., world.SPAN))
	eco.snow_node.visible = false
	eco.add_child(eco.snow_node)

	eco.rain_node = MultiMeshInstance3D.new()
	eco.rain_mat = ShaderMaterial.new()
	eco.rain_mat.shader = RAIN_STREAKS_SHADER
	var rm := MultiMesh.new()
	rm.transform_format = MultiMesh.TRANSFORM_3D
	var rqm := QuadMesh.new()
	rqm.size = Vector2(0.032, 1.45)
	rm.mesh = rqm
	rm.instance_count = 380
	var r_rng := RandomNumberGenerator.new()
	r_rng.seed = 81827
	for ri in rm.instance_count:
		var rbasis := Basis.from_euler(Vector3(0.0, r_rng.randf() * PI, 0.22))
		rm.set_instance_transform(ri, Transform3D(rbasis, Vector3(r_rng.randf() * 48., r_rng.randf() * 28., r_rng.randf() * 48.)))
	eco.rain_node.multimesh = rm
	eco.rain_node.material_override = eco.rain_mat
	eco.rain_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	eco.rain_node.custom_aabb = AABB(Vector3(-world.HALF, -80., -world.HALF), Vector3(world.SPAN, 920., world.SPAN))
	eco.rain_node.visible = false
	eco.add_child(eco.rain_node)

	eco.critters_node = MultiMeshInstance3D.new()
	eco.critters_mat = ShaderMaterial.new()
	eco.critters_mat.shader = CRITTERS_SHADER
	eco.critters_mat.set_shader_parameter("atlas", world.atlas)
	eco.critters_mat.set_shader_parameter("atlas_half", world.HALF + world.STEP * 0.5)
	eco.critters_mat.set_shader_parameter("atlas_span", world.SPAN + world.STEP)
	eco.critters_mat.set_shader_parameter("map_id", world.map_id)
	var cm := MultiMesh.new()
	cm.transform_format = MultiMesh.TRANSFORM_3D
	cm.mesh = art.make_butterfly_mesh()
	cm.instance_count = 260
	for i in cm.instance_count:
		cm.set_instance_transform(i, Transform3D(Basis.IDENTITY, Vector3(rng.randf() * 44., rng.randf() * 10., rng.randf() * 44.)))
	eco.critters_node.multimesh = cm
	eco.critters_node.material_override = eco.critters_mat
	eco.critters_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	eco.critters_node.custom_aabb = AABB(Vector3(-world.HALF, -80., -world.HALF), Vector3(world.SPAN, 920., world.SPAN))
	eco.add_child(eco.critters_node)


static func build_sandstorm_and_ramps(eco: Node3D) -> void:
	var world: Node3D = eco.world
	var art = eco.art
	eco.stunt_ramps.clear()
	eco.sand_node = MultiMeshInstance3D.new()
	eco.sand_mat = ShaderMaterial.new()
	eco.sand_mat.shader = SAND_WISPS_SHADER
	var sm := MultiMesh.new()
	sm.transform_format = MultiMesh.TRANSFORM_3D
	var qm := QuadMesh.new()
	qm.size = Vector2(3.6, 0.24)
	sm.mesh = qm
	sm.instance_count = 260
	var s_rng := RandomNumberGenerator.new()
	s_rng.seed = 77312
	var wind_basis := Basis.from_euler(Vector3(0.0, atan2(eco.sand_wind_dir.y, eco.sand_wind_dir.x), 0.0))
	for i in sm.instance_count:
		sm.set_instance_transform(i, Transform3D(wind_basis, Vector3(s_rng.randf() * 48., s_rng.randf() * 18., s_rng.randf() * 48.)))
	eco.sand_node.multimesh = sm
	eco.sand_node.material_override = eco.sand_mat
	eco.sand_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	eco.sand_node.custom_aabb = AABB(Vector3(-world.HALF, -80., -world.HALF), Vector3(world.SPAN, 920., world.SPAN))
	eco.sand_node.visible = false
	eco.add_child(eco.sand_node)

	var ramp_cfgs := [
		{"name": "赤阳峡谷飞跃台", "pos": world.START + Vector2(21.5, -52.0), "yaw": 0.22, "up": 17.5},
		{"name": "炽沙断崖跳台", "pos": Vector2(1045.0, 912.0), "yaw": 0.65, "up": 19.0},
		{"name": "绿洲飞沙跳台", "pos": Vector2(-815.0, 315.0), "yaw": -0.45, "up": 17.0},
		{"name": "天际跨海飞跃台", "pos": Vector2(1728.0, 160.0), "yaw": -1.63, "up": 18.0},
	]
	if world.map_id != world.MapId.DESERT:
		ramp_cfgs = [ramp_cfgs[0], ramp_cfgs[3]]
		ramp_cfgs[0].name = "风铃弯道特技跳台"
	for cfg in ramp_cfgs:
		var p2: Vector2 = cfg.pos
		var gh: float = world.height(p2)
		if gh < world.SEA + 1.0:
			continue
		var yaw_v: float = float(cfg.yaw)
		var r_node: Node3D = art.node(eco, Vector3(p2.x, gh, p2.y))
		var sn: Vector3 = world.slope(p2)
		var fwd3 := Vector3(-sin(yaw_v), 0.0, -cos(yaw_v))
		var right3: Vector3 = fwd3.cross(sn).normalized()
		if right3.length_squared() < 0.01:
			right3 = Vector3(cos(yaw_v), 0.0, -sin(yaw_v))
		var aligned_fwd: Vector3 = sn.cross(right3).normalized()
		r_node.basis = Basis(right3, sn, -aligned_fwd).orthonormalized()
		var chev_col := "ffae38" if world.map_id == world.MapId.DESERT else "54f6ff"
		if not _ramp_glow_mats.has(chev_col):
			var gm := StandardMaterial3D.new()
			gm.albedo_color = Color(chev_col)
			gm.roughness = 0.14
			gm.metallic = 0.10
			gm.emission_enabled = true
			gm.emission = Color(chev_col)
			gm.emission_energy_multiplier = 2.4
			_ramp_glow_mats[chev_col] = gm
		var g_mat: StandardMaterial3D = _ramp_glow_mats[chev_col]
		var ramp_inst := STUNT_RAMP_SCENE.instantiate() as Node3D
		ramp_inst.name = "StuntRampPro"
		for mn in ramp_inst.find_children("*", "MeshInstance3D", true, false):
			var mi := mn as MeshInstance3D
			if not mi or not mi.mesh:
				continue
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mi.visibility_range_end = 480.0
			for s in mi.mesh.get_surface_count():
				var surf_m := mi.mesh.surface_get_material(s)
				if surf_m is StandardMaterial3D and "rampglow" in surf_m.resource_name.to_lower():
					mi.set_surface_override_material(s, g_mat)
		r_node.add_child(ramp_inst)
		art.piece(r_node, "box", Vector3(0.0, -1.65, 0.0), Vector3(5.85, 2.8, 11.8), "3a4654")
		for sx: float in [-1.0, 1.0]:
			var rk_xz := Vector2(p2.x + cos(yaw_v) * sx * 4.9, p2.y - sin(yaw_v) * sx * 4.9)
			art.stamp_glb("boulder", Vector3(rk_xz.x, world.height(rk_xz) - 0.42, rk_xz.y), Vector3.ONE * 1.45, Vector3(0., yaw_v + sx, 0.), 420., false)
			if world.map_id == world.MapId.PACIFIC:
				var fn_xz := Vector2(p2.x + cos(yaw_v) * sx * 5.8, p2.y - sin(yaw_v) * sx * 5.8)
				art.stamp_glb("fern", Vector3(fn_xz.x, world.height(fn_xz) - 0.08, fn_xz.y), Vector3(0.42, 0.55, 0.42), Vector3(0., yaw_v, 0.), 320., false)
		var rm_xf := Transform3D(r_node.basis, r_node.position)
		eco.stunt_ramps.append({
			"name": String(cfg.name),
			"pos": Vector3(p2.x, gh, p2.y),
			"xz": p2,
			"yaw": yaw_v,
			"fwd": Vector2.UP.rotated(-yaw_v),
			"xform": rm_xf,
			"xform_inv": rm_xf.affine_inverse(),
			"hw": 3.15,
			"up": float(cfg.up),
			"cd": 0.0,
		})
