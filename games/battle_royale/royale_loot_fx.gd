class_name RoyaleLootFX
extends RefCounted
## Layer 3 Battle Royale Grounded Loot Crates, Air-Drops, Volumetric Smoke & Grenade Physics.
## Uses Layer 1 CoreGroundingPlacer.grounded_y() (zero floating crates on slopes!)
## and Gate-1 parafoil_wing_pro.glb for air-drop canopies + opaque tactical smoke volumes.

const Art = preload("res://platform/render/art.gd")
const Island = preload("res://island.gd")
const SUPPLY_CRATE_SCENE = preload("res://assets/props/supply_crate_pro.glb")
const FRAG_GRENADE_SCENE = preload("res://assets/props/frag_grenade_pro.glb")
const SUPPLY_PLANE_SCENE = preload("res://assets/vehicles/supply_plane_pro.glb")
const PARAFOIL_GLB = preload("res://assets/props/parafoil_wing_pro.glb")
const BEAM_SHADER = preload("res://shaders/beam_pillar.gdshader")
const SMOKE_SHADER = preload("res://shaders/br_volumetric_smoke.gdshader")
const SIGNAL_PLUME_SHADER = preload("res://shaders/signal_plume.gdshader")
const EXPLOSION_SHADER = preload("res://shaders/tactical_explosion.gdshader")
const SCORCH_SHADER = preload("res://shaders/blast_scorch.gdshader")

static var _crate_hull_mats := {}
static var _crate_strip_mats := {}
static var _beam_mats := {}
static var _plume_mat: ShaderMaterial = null
static var _flare_smoke_mats: Array[ShaderMaterial] = []
static var _smoke_can_mat: StandardMaterial3D = null
static var _smoke_mats: Array[ShaderMaterial] = []
static var _soot_mats: Array[ShaderMaterial] = []
static var _fire_mats: Array[ShaderMaterial] = []
static var _spark_mat: StandardMaterial3D = null
static var _debris_mat: StandardMaterial3D = null
static var _scorch_mat: ShaderMaterial = null
static var _airdrop_chute_mat: StandardMaterial3D = null
static var _plume_mesh: ArrayMesh = null
static var _unit_sphere: SphereMesh = null
static var _spark_mesh: BoxMesh = null
static var _debris_mesh: BoxMesh = null
static var _scorch_mesh: PlaneMesh = null

static func clear_caches() -> void:
	_crate_hull_mats.clear()
	_crate_strip_mats.clear()
	_beam_mats.clear()
	_plume_mat = null
	_flare_smoke_mats.clear()
	_smoke_can_mat = null
	_smoke_mats.clear()
	_soot_mats.clear()
	_fire_mats.clear()
	_spark_mat = null
	_debris_mat = null
	_scorch_mat = null
	_airdrop_chute_mat = null
	_plume_mesh = null
	_unit_sphere = null
	_spark_mesh = null
	_debris_mesh = null
	_scorch_mesh = null


static func _build_signal_plume_mesh(r_bot: float, r_top: float, height: float, drift_x: float, drift_z: float) -> ArrayMesh:
	## Continuous wind-curved flaring tubular smoke plume (ZERO stacked spheres / horizontal stripes!)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rings := 26
	var segs := 20
	for ri in rings:
		var t0 := float(ri) / float(rings)
		var t1 := float(ri + 1) / float(rings)
		var y0 := t0 * height
		var y1 := t1 * height
		var c0 := Vector3(pow(t0, 1.35) * drift_x, y0, pow(t0, 1.35) * drift_z)
		var c1 := Vector3(pow(t1, 1.35) * drift_x, y1, pow(t1, 1.35) * drift_z)
		var rad0 := lerpf(r_bot, r_top, pow(t0, 0.78))
		var rad1 := lerpf(r_bot, r_top, pow(t1, 0.78))
		for si in segs:
			var a0 := (float(si) / float(segs)) * TAU
			var a1 := (float(si + 1) / float(segs)) * TAU
			var u0 := float(si) / float(segs)
			var u1 := float(si + 1) / float(segs)
			var d0 := Vector3(cos(a0), 0.0, sin(a0))
			var d1 := Vector3(cos(a1), 0.0, sin(a1))
			var p00 := c0 + d0 * rad0
			var p10 := c0 + d1 * rad0
			var p01 := c1 + d0 * rad1
			var p11 := c1 + d1 * rad1
			st.set_normal(d0); st.set_uv(Vector2(u0, t0)); st.add_vertex(p00)
			st.set_normal(d1); st.set_uv(Vector2(u1, t0)); st.add_vertex(p10)
			st.set_normal(d1); st.set_uv(Vector2(u1, t1)); st.add_vertex(p11)
			st.set_normal(d0); st.set_uv(Vector2(u0, t0)); st.add_vertex(p00)
			st.set_normal(d1); st.set_uv(Vector2(u1, t1)); st.add_vertex(p11)
			st.set_normal(d0); st.set_uv(Vector2(u0, t1)); st.add_vertex(p01)
	return st.commit()


static func grounded_loot_pos(world: Island, p2: Vector2, footprint_r := 0.85) -> Vector3:
	var h_fn := func(x: float, z: float) -> float:
		var v := Vector2(x, z)
		var th := world.height(v)
		var dh := world.deck_height(v, th + 48.0)
		return maxf(th, dh)
	var gy := CoreGroundingPlacer.grounded_y(h_fn, p2, footprint_r, 0.04, 8)
	return Vector3(p2.x, gy, p2.y)


static func spawn_initial_loot(br: Node, world: Island) -> void:
	br.loot_boxes.clear()
	br.airdrops.clear()
	var spots: Array[Vector3] = []
	for p2 in [
		Island.START + Vector2(-24., -65.),
		Island.START + Vector2(36., -82.),
		Island.START + Vector2(-58., -135.),
		Island.CITY + Vector2(-45., 25.),
		Island.CITY + Vector2(55., -35.),
		Island.CITY + Vector2(15., 85.),
	]:
		spots.append(grounded_loot_pos(world, p2))
	for s in Island.SITES:
		spots.append(grounded_loot_pos(world, s + Vector2(8., 6.)))
		spots.append(grounded_loot_pos(world, s + Vector2(-14., -8.)))
	for isle in Island.OUTER_ISLES:
		var ip: Vector2 = isle.pos
		for _k in 2:
			var lp: Vector2 = br._pick_land_point(ip, 280., world)
			spots.append(grounded_loot_pos(world, lp))
	for sk in Island.SKY_ISLANDS:
		var sp: Vector2 = sk.pos
		spots.append(Vector3(sp.x + 8., float(sk.y), sp.y + 6.))
	for _i in 16:
		var rp: Vector2 = br._pick_land_point(br.zone_center, 1550., world)
		spots.append(grounded_loot_pos(world, rp))
	for hi in 4:
		var hp2: Vector2 = br._pick_land_point(br.hot_zone_center, 95.0, world)
		create_crate(br, grounded_loot_pos(world, hp2), 2 if hi == 0 else 1, false)
	for idx in spots.size():
		var tier := 2 if idx % 6 == 0 else (1 if idx % 2 == 0 else 0)
		create_crate(br, spots[idx], tier, false)


static func create_crate(br: Node, pos3: Vector3, tier: int, is_airdrop: bool) -> Dictionary:
	var art: Art = br.art
	var col_hex := "4ef2ff" if tier == 0 else ("c86eff" if tier == 1 else "ffcf48")
	var label := "战术补给箱" if tier == 0 else ("精英军备箱" if tier == 1 else "苍穹空投箱")
	var node := art.node(br.root_props, pos3)
	# Align ground loot crate cleanly with local terrain slope (skip sky islands >120m!)
	if not is_airdrop and pos3.y < 120.0 and br.game and br.game.world:
		var nrm: Vector3 = br.game.world.slope(Vector2(pos3.x, pos3.z))
		if nrm.y > 0.72:
			node.basis = art.from_y(nrm)
	var sc := 1.42 if is_airdrop else 1.08
	var body_col := "962622" if (is_airdrop or tier == 2) else ("2b1f48" if tier == 1 else "1a2d3d")
	if not _crate_hull_mats.has(body_col):
		var hm := StandardMaterial3D.new()
		hm.albedo_color = Color(body_col); hm.metallic = 0.38; hm.roughness = 0.44
		_crate_hull_mats[body_col] = hm
	if not _crate_strip_mats.has(col_hex):
		var smat := StandardMaterial3D.new()
		smat.albedo_color = Color(col_hex); smat.metallic = 0.12; smat.roughness = 0.16
		smat.emission_enabled = true; smat.emission = Color(col_hex); smat.emission_energy_multiplier = 2.15
		_crate_strip_mats[col_hex] = smat
	var hull_mat: StandardMaterial3D = _crate_hull_mats[body_col]
	var strip_mat: StandardMaterial3D = _crate_strip_mats[col_hex]
	var cr := SUPPLY_CRATE_SCENE.instantiate() as Node3D
	cr.name = "SupplyCratePro"
	cr.scale = Vector3.ONE * sc
	for mn in cr.find_children("*", "MeshInstance3D", true, false):
		var mi := mn as MeshInstance3D
		if not mi or not mi.mesh: continue
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if is_airdrop else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.visibility_range_end = 520.0
		for s in mi.mesh.get_surface_count():
			var sm := mi.mesh.surface_get_material(s)
			if sm is StandardMaterial3D:
				var sn := sm.resource_name.to_lower()
				if "cratehull" in sn: mi.set_surface_override_material(s, hull_mat)
				elif "cratestrip" in sn: mi.set_surface_override_material(s, strip_mat)
	node.add_child(cr)
	var beam: MeshInstance3D = null
	if tier >= 1 or is_airdrop:
		var bkey := "gold" if is_airdrop else "violet"
		if not _beam_mats.has(bkey):
			var bm := ShaderMaterial.new()
			bm.shader = BEAM_SHADER
			bm.set_shader_parameter("col", Vector3(1.0, 0.86, 0.20) if is_airdrop else Vector3(0.76, 0.38, 1.0))
			bm.set_shader_parameter("gain", 2.45 if is_airdrop else 1.45)
			bm.set_shader_parameter("alpha_mul", 0.68 if is_airdrop else 0.48)
			_beam_mats[bkey] = bm
		var bmat: ShaderMaterial = _beam_mats[bkey]
		beam = art.mesh_node(node, art.shapes.tube, bmat, Vector3.UP * (120.0 if is_airdrop else 24.0))
		beam.scale = Vector3(0.50 if is_airdrop else 0.52, 240.0 if is_airdrop else 48.0, 0.50 if is_airdrop else 0.52)
		beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if is_airdrop:
			var core_b := art.mesh_node(node, art.shapes.tube, bmat, Vector3.UP * 14.5)
			core_b.scale = Vector3(0.42, 28.0, 0.42)
			core_b.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if is_airdrop:
		# Cohesive wispy billowing volumetric crimson signal smoke column (soft translucent rose-crimson smoke matching BR-04!)
		if _flare_smoke_mats.is_empty():
			var flare_specs := [
				[Color(0.96, 0.42, 0.38), Color(0.68, 0.20, 0.24), 0.56, 0.88, 1.3], # Wispy turbulent crimson base
				[Color(0.95, 0.52, 0.50), Color(0.66, 0.26, 0.32), 0.46, 0.94, 5.7], # Airy ragged mid-plume
				[Color(0.96, 0.70, 0.70), Color(0.70, 0.42, 0.48), 0.34, 1.02, 9.4], # Soft dispersing upper mist
			]
			for fs in flare_specs:
				var fm := ShaderMaterial.new()
				fm.shader = SMOKE_SHADER
				fm.set_shader_parameter("smoke_lit", fs[0])
				fm.set_shader_parameter("smoke_shadow", fs[1])
				fm.set_shader_parameter("density", fs[2])
				fm.set_shader_parameter("noise_scale", 2.75)
				fm.set_shader_parameter("puff_amp", fs[3])
				fm.set_shader_parameter("seed_offset", fs[4])
				_flare_smoke_mats.append(fm)
		var f_sm := _ensure_unit_sphere()
		var flare_root := Node3D.new()
		flare_root.name = "AirdropVolumetricFlareSmoke"
		flare_root.position = Vector3(0.64, 0.94, -0.04)
		node.add_child(flare_root)
		# 11 slender wind-torn billowing crimson wisps curling windward (+X/-Z)
		var puffs := [
			[Vector3(0.00, 0.26,  0.00), Vector3(0.42, 0.62, 0.40), 0],
			[Vector3(0.18, 0.85, -0.06), Vector3(0.56, 0.80, 0.52), 0],
			[Vector3(0.36, 1.52,  0.10), Vector3(0.70, 0.96, 0.66), 0],
			[Vector3(0.58, 2.28, -0.14), Vector3(0.84, 1.12, 0.78), 1],
			[Vector3(0.84, 3.08,  0.12), Vector3(0.98, 1.24, 0.92), 1],
			[Vector3(1.18, 3.94, -0.20), Vector3(1.10, 1.34, 1.02), 1],
			[Vector3(1.52, 4.82,  0.14), Vector3(1.22, 1.42, 1.14), 1],
			[Vector3(1.94, 5.75, -0.28), Vector3(1.36, 1.52, 1.26), 2],
			[Vector3(2.34, 6.68,  0.12), Vector3(1.48, 1.60, 1.38), 2],
			[Vector3(2.82, 7.62, -0.38), Vector3(1.62, 1.66, 1.52), 2],
			[Vector3(3.32, 8.65, -0.18), Vector3(1.74, 1.72, 1.62), 2],
		]
		var is_mob_gl := RenderingServer.get_current_rendering_method() == "gl_compatibility"
		var stride_f := 2 if is_mob_gl else 1
		for pi in range(0, puffs.size(), stride_f):
			var pf: Array = puffs[pi]
			var pmi := MeshInstance3D.new()
			pmi.mesh = f_sm
			pmi.material_override = _flare_smoke_mats[int(pf[2])]
			pmi.position = pf[0]
			pmi.scale = pf[1] * (1.22 if is_mob_gl else 1.0)
			pmi.rotation = Vector3(float(pi) * 0.45, float(pi) * 1.12, float(pi) * 0.32)
			pmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			flare_root.add_child(pmi)
	var entry := {
		"node": node, "pos": pos3, "tier": tier, "label": label,
		"opened": false, "airdrop": is_airdrop, "landed": not is_airdrop, "beam": beam
	}
	br.loot_boxes.append(entry)
	return entry


static func spawn_airdrop(br: Node) -> void:
	var world: Island = br.game.world
	if world.has_method("set_royale_world_hidden"):
		world.set_royale_world_hidden(true)
	var drop_xz: Vector2 = br._pick_land_point(br.next_center, maxf(65.0, br.next_radius * 0.65), world)
	var land_pos := grounded_loot_pos(world, drop_xz, 1.1)
	var start_y := land_pos.y + 185.0
	var entry := create_crate(br, Vector3(drop_xz.x, start_y, drop_xz.y), 2, true)
	# Gate-1 Sculpted 9-Cell Tactical Parafoil Canopy GLB (crimson supply chute!)
	if _airdrop_chute_mat == null:
		_airdrop_chute_mat = StandardMaterial3D.new()
		_airdrop_chute_mat.albedo_color = Color("d83a34")
		_airdrop_chute_mat.roughness = 0.50
		_airdrop_chute_mat.emission_enabled = true
		_airdrop_chute_mat.emission = Color("ff8c3a")
		_airdrop_chute_mat.emission_energy_multiplier = 0.32
	var chute := PARAFOIL_GLB.instantiate() as Node3D
	chute.name = "AirdropParafoilPro"
	chute.position = Vector3(0.0, 1.55, 0.0)
	chute.scale = Vector3.ONE * 1.90
	for mn in chute.find_children("*", "MeshInstance3D", true, false):
		var mi := mn as MeshInstance3D
		if not mi or not mi.mesh: continue
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		for s in mi.mesh.get_surface_count():
			var sm := mi.mesh.surface_get_material(s)
			if sm is StandardMaterial3D and "canopymain" in sm.resource_name.to_lower():
				mi.set_surface_override_material(s, _airdrop_chute_mat)
	entry.node.add_child(chute)
	br.airdrops.append({"entry": entry, "chute": chute, "land_y": land_pos.y, "landed": false, "smoke_t": 0.0})
	spawn_supply_plane(br, Vector3(drop_xz.x, start_y + 34.0, drop_xz.y))
	br.push_feed("苍穹运载机空投补给已投送 · 追踪金色光柱与红色信号烟!", Color("ffdc86"))
	br.game.sound.play("orb", -10., 0.85)
	br.game.sound.play("gong", -14., 0.62)


static func spawn_supply_plane(br: Node, drop_origin: Vector3) -> void:
	if is_instance_valid(br.supply_plane): br.supply_plane.queue_free()
	var ang: float = br.rng.randf() * TAU
	var fwd := Vector3(sin(ang), 0.0, cos(ang))
	br.supply_plane = br.art.node(br.root_props, drop_origin - fwd * 140.0)
	br.supply_plane.rotation.y = atan2(-fwd.x, -fwd.z)
	var pl_inst := SUPPLY_PLANE_SCENE.instantiate() as Node3D
	pl_inst.name = "SupplyPlanePro"
	pl_inst.scale = Vector3.ONE * 1.15
	for mi_n in pl_inst.find_children("*", "MeshInstance3D", true, false):
		var mi := mi_n as MeshInstance3D
		if mi:
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mi.visibility_range_end = 2600.0
	br.supply_plane.add_child(pl_inst)
	br.supply_plane_vel = fwd * 68.0


static func throw_grenade(br: Node, is_smoke := false) -> bool:
	var game = br.game
	if not br.active or game.driving or br.dropping: return false
	br.heal_cast = 0.0
	if is_smoke:
		if br.smokes <= 0:
			game.stunt_toast = "烟雾弹已耗尽"; game.stunt_toast_time = 1.6; game.stunt_toast_col = Color("ff8c6a")
			return false
		br.smokes -= 1
	else:
		if br.grenades <= 0:
			game.stunt_toast = "高爆手雷已耗尽"; game.stunt_toast_time = 1.6; game.stunt_toast_col = Color("ff8c6a")
			return false
		br.grenades -= 1
	var aim_dir: Vector3 = -game.camera.global_basis.z.normalized()
	var origin: Vector3 = game.hero.position + Vector3.UP * 1.45 + aim_dir * 0.65
	var vel: Vector3 = aim_dir * 23.5 + Vector3.UP * 6.8
	var node: Node3D = br.art.node(br.root_props, origin)
	var gn := FRAG_GRENADE_SCENE.instantiate() as Node3D
	gn.name = "FragGrenadePro"
	gn.scale = Vector3.ONE * 1.35
	if is_smoke and _smoke_can_mat == null:
		_smoke_can_mat = StandardMaterial3D.new()
		_smoke_can_mat.albedo_color = Color("36b8cc"); _smoke_can_mat.metallic = 0.36; _smoke_can_mat.roughness = 0.38
	for mn in gn.find_children("*", "MeshInstance3D", true, false):
		var mi := mn as MeshInstance3D
		if not mi or not mi.mesh: continue
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if is_smoke:
			for s in mi.mesh.get_surface_count():
				var sm := mi.mesh.surface_get_material(s)
				if sm is StandardMaterial3D and ("olive" in sm.resource_name.to_lower() or s == 0):
					mi.set_surface_override_material(s, _smoke_can_mat)
	node.add_child(gn)
	br.active_nades.append({
		"node": node, "pos": origin, "vel": vel,
		"fuse": 1.85 if is_smoke else 2.1, "smoke": is_smoke, "bounces": 0,
	})
	game.sound.play("dash", -12., 1.38)
	if game.hero and game.hero.has_method("trigger_throw"):
		game.hero.trigger_throw()
	game.stunt_toast = "已投掷战术烟雾弹 (可遮蔽敌方视线)!" if is_smoke else "已投掷高爆破片雷 · 2秒引爆!"
	game.stunt_toast_time = 1.8
	game.stunt_toast_col = Color("86f8ff") if is_smoke else Color("ff9e58")
	return true


static func _ensure_unit_sphere() -> SphereMesh:
	if _unit_sphere == null:
		_unit_sphere = SphereMesh.new()
		_unit_sphere.radius = 1.0
		_unit_sphere.height = 1.85
		_unit_sphere.radial_segments = 18
		_unit_sphere.rings = 10
	return _unit_sphere


static func spawn_smoke_cloud_visual(br: Node, pos: Vector3) -> Node3D:
	## Turbulent 11-puff irregular tactical smoke volume (high vertex displacement + deep crevices -> zero smooth marshmallow balls!).
	if _smoke_mats.is_empty():
		for si in 4:
			var smat := ShaderMaterial.new()
			smat.shader = SMOKE_SHADER
			smat.set_shader_parameter("smoke_lit", Color(0.84, 0.87, 0.91))
			smat.set_shader_parameter("smoke_shadow", Color(0.32, 0.38, 0.46))
			smat.set_shader_parameter("density", 0.84)
			smat.set_shader_parameter("noise_scale", 2.45)
			smat.set_shader_parameter("puff_amp", 0.78)
			smat.set_shader_parameter("seed_offset", float(si) * 5.3 + 1.1)
			_smoke_mats.append(smat)
	var sm := _ensure_unit_sphere()
	var root := Node3D.new()
	root.position = pos
	br.root_props.add_child(root)
	var puffs := [
		[Vector3(0.0, 1.25, 0.0), Vector3(1.65, 1.42, 1.55)],
		[Vector3(1.38, 0.96, 0.86), Vector3(1.42, 1.18, 1.32)],
		[Vector3(-1.42, 1.02, 0.78), Vector3(1.38, 1.22, 1.28)],
		[Vector3(1.24, 1.05, -0.96), Vector3(1.32, 1.16, 1.24)],
		[Vector3(-1.28, 0.98, -0.88), Vector3(1.36, 1.14, 1.30)],
		[Vector3(0.24, 2.28, -0.22), Vector3(1.44, 1.26, 1.36)],
		[Vector3(-0.78, 2.02, 0.42), Vector3(1.18, 1.08, 1.12)],
		[Vector3(0.88, 1.92, -0.35), Vector3(1.16, 1.04, 1.10)],
		[Vector3(0.12, 0.72, 1.62), Vector3(1.18, 0.94, 1.12)],
		[Vector3(-0.22, 0.74, -1.58), Vector3(1.15, 0.92, 1.08)],
		[Vector3(-0.18, 2.95, 0.14), Vector3(1.08, 0.96, 1.02)],
	]
	var is_mob_sm := RenderingServer.get_current_rendering_method() == "gl_compatibility"
	var step_sm := 2 if is_mob_sm else 1
	for idx in range(0, puffs.size(), step_sm):
		var mi := MeshInstance3D.new()
		mi.mesh = sm
		mi.material_override = _smoke_mats[idx % _smoke_mats.size()]
		mi.position = puffs[idx][0]
		mi.scale = puffs[idx][1] * (1.18 if is_mob_sm else 1.0)
		mi.rotation = Vector3(float(idx) * 0.55, float(idx) * 1.37, float(idx) * 0.41)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(mi)
	return root


static func spawn_explosion_plume(br: Node, pos: Vector3) -> Dictionary:
	## Live gameplay Frag Detonation: ridged-turbulence jagged flame tongues + ragged soot crown
	## + 20 glowing ballistic spark/shrapnel streaks + radial-feathered ground scorch + distance-faded bounce light!
	if _fire_mats.is_empty():
		for fi in 4:
			var fm := ShaderMaterial.new()
			fm.shader = EXPLOSION_SHADER
			fm.set_shader_parameter("soot_mode", 0.0)
			fm.set_shader_parameter("intensity", 2.65)
			fm.set_shader_parameter("seed_offset", float(fi) * 7.3 + 1.1)
			_fire_mats.append(fm)
	if _soot_mats.is_empty():
		for si in 4:
			var dm := ShaderMaterial.new()
			dm.shader = EXPLOSION_SHADER
			dm.set_shader_parameter("soot_mode", 1.0)
			dm.set_shader_parameter("seed_offset", float(si) * 6.7 + 4.2)
			_soot_mats.append(dm)
	if _spark_mat == null:
		_spark_mat = StandardMaterial3D.new()
		_spark_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_spark_mat.albedo_color = Color(1.0, 0.88, 0.34)
	if _debris_mat == null:
		_debris_mat = StandardMaterial3D.new()
		_debris_mat.albedo_color = Color(0.14, 0.12, 0.11); _debris_mat.roughness = 0.85
	if _scorch_mat == null:
		_scorch_mat = ShaderMaterial.new()
		_scorch_mat.shader = SCORCH_SHADER
	if _scorch_mesh == null:
		_scorch_mesh = PlaneMesh.new()
		_scorch_mesh.size = Vector2(5.2, 5.2)
	if _spark_mesh == null:
		_spark_mesh = BoxMesh.new()
		_spark_mesh.size = Vector3(0.032, 0.032, 0.48)
	if _debris_mesh == null:
		_debris_mesh = BoxMesh.new()
		_debris_mesh.size = Vector3(0.08, 0.05, 0.11)
	var sm := _ensure_unit_sphere()
	var root := Node3D.new()
	root.position = pos
	br.root_props.add_child(root)

	# 1. Radial-feathered ground blast scorch decal + distance-faded fiery bounce light
	var sc_mi := MeshInstance3D.new()
	sc_mi.mesh = _scorch_mesh
	sc_mi.material_override = _scorch_mat
	sc_mi.position = Vector3(0.0, 0.035, 0.0)
	sc_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(sc_mi)

	var blast_light: OmniLight3D = null
	if RenderingServer.get_current_rendering_method() != "gl_compatibility":
		blast_light = OmniLight3D.new()
		blast_light.light_color = Color(1.0, 0.56, 0.14)
		blast_light.light_energy = 7.5
		blast_light.omni_range = 9.5
		blast_light.distance_fade_enabled = true
		blast_light.distance_fade_begin = 42.0
		blast_light.distance_fade_length = 18.0
		blast_light.position = Vector3(0.0, 1.35, 0.0)
		root.add_child(blast_light)

	# 2. 7 Asymmetric jagged flame tongues (cached unit SphereMesh!)
	var fire_group := Node3D.new()
	root.add_child(fire_group)
	var fire_lobes := [
		[Vector3(0.0, 0.72, 0.0),    Vector3(0.86, 1.08, 0.82), Vector3(0.05, 0.2, -0.08)],
		[Vector3(0.72, 0.95, 0.28),  Vector3(0.66, 1.02, 0.62), Vector3(0.22, 0.5, -0.52)],
		[Vector3(-0.74, 0.88, -0.22), Vector3(0.64, 0.98, 0.60), Vector3(-0.18, 0.8, 0.54)],
		[Vector3(0.28, 1.48, -0.35), Vector3(0.58, 1.06, 0.54), Vector3(-0.28, 1.2, -0.24)],
		[Vector3(-0.34, 1.52, 0.34), Vector3(0.55, 1.02, 0.52), Vector3(0.26, 2.1, 0.26)],
		[Vector3(1.02, 0.60, -0.18), Vector3(0.52, 0.78, 0.48), Vector3(0.15, 0.3, -0.82)],
		[Vector3(0.06, 1.98, 0.08),  Vector3(0.48, 0.92, 0.44), Vector3(0.12, 0.9, -0.14)],
	]
	for idx in fire_lobes.size():
		var fl: Array = fire_lobes[idx]
		var mi := MeshInstance3D.new()
		mi.mesh = sm
		mi.material_override = _fire_mats[idx % _fire_mats.size()]
		mi.position = fl[0]; mi.scale = fl[1]; mi.rotation = fl[2]
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		fire_group.add_child(mi)

	# 3. 5 Ragged torn charcoal ash & soot crown wisps
	var soot_group := Node3D.new()
	root.add_child(soot_group)
	var soot_puffs := [
		[Vector3(0.0, 2.55, 0.0),    Vector3(1.36, 1.20, 1.30), Vector3(0.1, 0.4, 0.05)],
		[Vector3(1.18, 2.15, 0.48),  Vector3(1.10, 0.98, 1.04), Vector3(0.2, 1.2, -0.3)],
		[Vector3(-1.15, 2.22, -0.44), Vector3(1.08, 1.00, 1.02), Vector3(-0.2, 2.1, 0.3)],
		[Vector3(-0.62, 3.18, 0.42), Vector3(1.04, 1.08, 0.98), Vector3(0.15, 0.8, 0.22)],
		[Vector3(0.68, 3.08, -0.38), Vector3(1.02, 1.04, 0.96), Vector3(-0.18, 1.6, -0.25)],
	]
	for idx in soot_puffs.size():
		var sp: Array = soot_puffs[idx]
		var mi := MeshInstance3D.new()
		mi.mesh = sm
		mi.material_override = _soot_mats[idx % _soot_mats.size()]
		mi.position = sp[0]; mi.scale = sp[1]; mi.rotation = sp[2]
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		soot_group.add_child(mi)

	# 4. 20 Ballistic incandescent spark & shrapnel streaks erupting radially
	for si in 20:
		var ang := float(si) * 2.3999632
		var elev := lerpf(0.14, 1.18, fmod(float(si) * 0.37, 1.0))
		var dir := Vector3(cos(ang) * cos(elev), sin(elev), sin(ang) * cos(elev)).normalized()
		var dist := lerpf(1.35, 3.05, fmod(float(si) * 0.61, 1.0))
		var smi := MeshInstance3D.new()
		smi.mesh = _spark_mesh if si < 15 else _debris_mesh
		smi.material_override = _spark_mat if si < 15 else _debris_mat
		smi.position = Vector3(0.0, 0.85, 0.0) + dir * dist
		smi.look_at_from_position(smi.position, smi.position + dir, Vector3.UP)
		smi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		fire_group.add_child(smi)

	return {"node": root, "fire": fire_group, "soot": soot_group, "light": blast_light, "age": 0.0, "life": 2.2}


static func detonate_nade(br: Node, nd: Dictionary) -> void:
	var game = br.game
	var rng: RandomNumberGenerator = br.rng
	var pos: Vector3 = nd.pos
	var is_smoke: bool = nd.smoke
	if is_instance_valid(nd.node): (nd.node as Node3D).queue_free()
	if is_smoke:
		var vis := spawn_smoke_cloud_visual(br, pos)
		vis.scale = Vector3.ONE * 0.45
		br.smoke_clouds.append({"pos": pos, "radius": 4.8, "life": 15.0, "age": 0.0, "puff_t": 0.0, "node": vis})
		for _k in 4:
			game.fx.smoke(pos + Vector3(rng.randf_range(-2.6, 2.6), rng.randf_range(0.6, 2.4), rng.randf_range(-2.6, 2.6)), "d6f2ff")
		game.fx.pulse(pos + Vector3.UP * 0.25, "88f8ff", 9.5, Vector3.UP)
		game.sound.play("wind", -8., 0.72)
		br.push_feed("战术烟雾弹已展开 · 遮蔽 AI 视线 15 秒", Color("86f8ff"))
		return
	# Live gameplay volumetric explosion plume (auto-fades & frees via br.active_plumes!)
	var plume := spawn_explosion_plume(br, pos)
	br.active_plumes.append(plume)
	game.fx.burst(pos + Vector3.UP * 0.5, "ff7a2e", 32, 2.15)
	game.fx.burst(pos + Vector3.UP * 0.7, "ffe688", 18, 1.55)
	game.fx.pulse(pos + Vector3.UP * 0.2, "ff8438", 13.5, Vector3.UP)
	game.sound.play("break", -6., 0.62)
	game.sound.play("gong", -10., 0.55)
	if pos.distance_to(game.focus()) < 26.0:
		game.shake = maxf(game.shake, 0.26)
	if game.world.life and game.world.life.visible:
		game.world.life.disturb(pos, 48.0, "blast", game.fx, game.sound)
	br._pending_kill_weapon = "高爆破片雷"
	for foe in game.duel.foes.duplicate():
		if not is_instance_valid(foe) or foe.hp <= 0.0: continue
		var d: float = foe.center().distance_to(pos)
		if d < 12.5 and game.duel.unobstructed(pos + Vector3.UP * 0.55, foe.center()):
			var falloff := clampf(1.0 - d / 13.5, 0.35, 1.0)
			game.duel.damage(foe, 98.0 * falloff, "ff8c3a", Vector3.INF, -1)
	br._pending_kill_weapon = ""
	# Self / vehicle splash damage if player stands in own blast radius with unobstructed LOS!
	var p_tgt: Vector3 = (game.car.position + Vector3.UP * 1.0) if (game.driving and game.car) else (game.hero.position + Vector3.UP * 1.0)
	var dp := p_tgt.distance_to(pos)
	if dp < 10.5 and game.duel.unobstructed(pos + Vector3.UP * 0.55, p_tgt):
		var s_fall := clampf(1.0 - dp / 11.2, 0.25, 1.0)
		if game.driving:
			br.damage_vehicle(72.0 * s_fall)
		elif game.invulnerable <= 0.0:
			var rem: float = br.absorb_damage(58.0 * s_fall)
			game.hp = maxf(0.0, game.hp - rem)
			game.red_edge = maxf(game.red_edge, 0.45)
			if game.hp <= 0.0:
				br.on_player_down("高爆破片雷")


static func tick_nades_and_smokes(br: Node, dt: float, world: Island) -> void:
	var game = br.game
	var rng: RandomNumberGenerator = br.rng
	for i in range(br.active_nades.size() - 1, -1, -1):
		var nd: Dictionary = br.active_nades[i]
		var nd_kind := String(nd.get("kind", "smoke" if bool(nd.get("smoke", false)) else "frag"))
		if nd_kind not in ["frag", "smoke"]:
			continue
		nd.fuse = float(nd.fuse) - dt
		var pos: Vector3 = nd.pos
		var vel: Vector3 = nd.vel
		var n: Node3D = nd.node
		if not is_instance_valid(n):
			br.active_nades.remove_at(i)
			continue
		var in_water: bool = bool(nd.get("in_water", false))
		if in_water:
			vel.y -= 5.0 * dt
			vel *= exp(-dt * 4.5)
			pos += vel * dt
			var bed_y := world.height(Vector2(pos.x, pos.z))
			if pos.y < bed_y + 0.12:
				pos.y = bed_y + 0.12
				vel = Vector3.ZERO
		else:
			vel.y -= 20.5 * dt
			var step_dist := (vel * dt).length()
			var sub_n := clampi(int(ceilf(step_dist / 0.30)), 1, 8)
			var sub_dt := dt / float(sub_n)
			for _si in sub_n:
				var prev_p := pos
				pos += vel * sub_dt
				var p2n := Vector2(pos.x, pos.z)
				var wall_hit := world.blocked(p2n, pos.y, 0.16) or world.tree_blocked(p2n, pos.y, 0.16)
				if not wall_hit and world.story and world.story.visible:
					wall_hit = bool(world.story.resolve_prop_collision(p2n, pos.y, 0.16).hit)
				if wall_hit:
					pos.x = prev_p.x; pos.z = prev_p.z
					vel.x *= -0.45; vel.z *= -0.45
					p2n = Vector2(pos.x, pos.z)
				var ceil_n: float = world.deck_ceiling_y(p2n, prev_p.y)
				if ceil_n < INF and vel.y > 0.0 and pos.y + 0.14 > ceil_n:
					pos.y = ceil_n - 0.14; vel.y = -absf(vel.y) * 0.40
				var land_h := maxf(world.height(p2n), world.deck_height(p2n, maxf(prev_p.y, pos.y) + 0.5))
				if land_h < Island.SEA - 0.15 and pos.y <= Island.SEA + 0.06:
					nd["in_water"] = true; vel *= 0.28
					if game.fx: game.fx.surface_spray(Vector3(pos.x, Island.SEA + 0.08, pos.z), Vector3.UP * 3.8, 10)
					if game.sound: game.sound.play("splash", -12., 1.15)
					break
				if pos.y <= land_h + 0.12:
					pos.y = land_h + 0.12
					var slope_n: Vector3 = world.slope(p2n).normalized()
					if vel.length() > 1.6 and vel.dot(slope_n) < -0.4:
						vel = vel.bounce(slope_n) * 0.56
						nd.bounces = int(nd.bounces) + 1
						if int(nd.bounces) <= 2: game.sound.play("casing", -13., 0.68)
					else:
						vel = Vector3.ZERO
		nd.pos = pos; nd.vel = vel
		n.position = pos
		if not bool(nd.get("in_water", false)) and vel.length_squared() > 0.1:
			n.rotation += Vector3(6.5, 4.2, 5.1) * dt
		if float(nd.fuse) <= 0.0:
			br.active_nades.remove_at(i)
			detonate_nade(br, nd)

	for i in range(br.smoke_clouds.size() - 1, -1, -1):
		var sc: Dictionary = br.smoke_clouds[i]
		sc.life = float(sc.life) - dt
		sc["age"] = float(sc.get("age", 1.0)) + dt
		sc.puff_t = float(sc.puff_t) - dt
		if sc.has("node") and is_instance_valid(sc.node):
			var bloom := 0.45 + 0.55 * (1.0 - pow(1.0 - clampf(float(sc.age) / 0.36, 0.0, 1.0), 3.0))
			var fade_o := clampf(float(sc.life) / 1.2, 0.0, 1.0)
			(sc.node as Node3D).scale = Vector3.ONE * maxf(0.18, bloom * fade_o)
		if float(sc.puff_t) <= 0.0:
			sc.puff_t = 0.26
			var sp: Vector3 = sc.pos
			game.fx.smoke(sp + Vector3(rng.randf_range(-3.0, 3.0), rng.randf_range(0.5, 2.6), rng.randf_range(-3.0, 3.0)), "d8f4ff")
		if float(sc.life) <= 0.0:
			if sc.has("node") and is_instance_valid(sc.node):
				(sc.node as Node3D).queue_free()
			br.smoke_clouds.remove_at(i)

	# Animate & clean up timed live frag explosion plumes
	for i in range(br.active_plumes.size() - 1, -1, -1):
		var pl: Dictionary = br.active_plumes[i]
		pl.age = float(pl.age) + dt
		var age: float = float(pl.age)
		var life: float = float(pl.life)
		if is_instance_valid(pl.light):
			(pl.light as OmniLight3D).light_energy = 7.5 * clampf(1.0 - age / 0.45, 0.0, 1.0)
		if is_instance_valid(pl.fire):
			var f_node: Node3D = pl.fire
			if age >= 0.72:
				f_node.visible = false
			else:
				var f_s := 1.0 + age * 0.45
				f_node.scale = Vector3.ONE * f_s
		if is_instance_valid(pl.soot):
			var s_node: Node3D = pl.soot
			s_node.position.y = age * 0.85
			s_node.scale = Vector3.ONE * (1.0 + age * 0.28)
		if age >= life:
			if is_instance_valid(pl.node):
				(pl.node as Node3D).queue_free()
			br.active_plumes.remove_at(i)
