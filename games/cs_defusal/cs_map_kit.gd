class_name CSMapKit
extends RefCounted
## Layer 3 AAA Architectural, Photo-Scanned PBR & Cinematic Lighting Kit for Classic CS Maps.
## Wires real 1K PBR diffuse/normal/ARM textures, high-contrast Mediterranean sunlight + warm bounce,
## compact-arena SSAO + warm depth haze, deep recessed balcony facades, cedar vigas, street doors,
## AC units, sandbags, hanging rugs, wall lanterns, road curbs & dramatic cliff/mesa horizons!

const CLASSIC_SHADER = preload("res://shaders/cs_classic_arch.gdshader")
const CLASSIC_MOBILE_SHADER = preload("res://shaders/cs_classic_arch_mobile.gdshader")
const TEX_CONC_D = preload("res://assets/arch/concrete_diff.jpg")
const TEX_CONC_N = preload("res://assets/arch/concrete_nor.jpg")
const TEX_CONC_A = preload("res://assets/arch/concrete_arm.jpg")
const TEX_SAND_D = preload("res://assets/terrain/sand_diff.jpg")
const TEX_SAND_N = preload("res://assets/terrain/sand_nor.jpg")
const TEX_SAND_A = preload("res://assets/terrain/sand_arm.jpg")
const TEX_CLIFF_D = preload("res://assets/terrain/cliff_diff.jpg")
const TEX_CLIFF_N = preload("res://assets/terrain/cliff_nor.jpg")
const TEX_CLIFF_A = preload("res://assets/terrain/cliff_arm.jpg")
const TEX_ASPH_D = preload("res://assets/terrain/asphalt_diff.jpg")
const TEX_ASPH_N = preload("res://assets/terrain/asphalt_nor.jpg")
const TEX_ASPH_A = preload("res://assets/terrain/asphalt_arm.jpg")
const TEX_GRASS_D = preload("res://assets/terrain/grass_diff.jpg")
const TEX_GRASS_N = preload("res://assets/terrain/grass_nor.jpg")
const TEX_GRASS_A = preload("res://assets/terrain/grass_arm.jpg")
const TEX_TEAK_D = preload("res://assets/world/coastal_cafe_teak_diff.jpg")
const TEX_TEAK_N = preload("res://assets/world/coastal_cafe_teak_nor.jpg")

const CRATE_GLB = preload("res://assets/props/tactical_crate_pro.glb")
const WOOD_CRATE_GLB = preload("res://assets/props/wood_crate_pro.glb")
const SUPPLY_CRATE_GLB = preload("res://assets/props/supply_crate_pro.glb")
const CART_GLB = preload("res://assets/props/cs_wooden_cart.glb")
const SANDBAGS_GLB = preload("res://assets/props/cs_sandbags.glb")
const BARRIER_GLB = preload("res://assets/props/jersey_barrier_pro.glb")
const DOORS_GLB = preload("res://assets/props/tactical_doors_pro.glb")
const CASK_GLB = preload("res://assets/props/cedar_cask_pro.glb")
const BARREL_GLB = preload("res://assets/props/fuel_barrel_pro.glb")
const DRUM_GLB = preload("res://assets/props/harbor_drum_pro.glb")
const SEDAN_GLB = preload("res://assets/world/traffic_sedan.glb")
const SUV_GLB = preload("res://assets/world/coastal_suv.glb")
const FOUNTAIN_GLB = preload("res://assets/props/plaza_fountain_pro.glb")
const BISTRO_GLB = preload("res://assets/props/bistro_set_pro.glb")
const CAFE_PATIO_GLB = preload("res://assets/world/cafe_patio_set.glb")
const BENCH_GLB = preload("res://assets/props/plaza_bench_pro.glb")
const PLANTER_GLB = preload("res://assets/props/ceramic_planter_pro.glb")
const BOLLARD_GLB = preload("res://assets/props/plaza_bollard_pro.glb")
const STREETLAMP_GLB = preload("res://assets/scifi/streetlamp_pro.glb")
const PENDANT_GLB = preload("res://assets/props/pendant_lamp_pro.glb")
const PALM_GLB = preload("res://assets/nature/palm_tree.glb")
const CYPRESS_GLB = preload("res://assets/nature/pine_tree.glb")
const SHRUB_GLB = preload("res://assets/nature/shrub_a.glb")
const PLANT_GLB = preload("res://assets/nature/tropical_plant.glb")
const BOULDER_GLB = preload("res://assets/nature/boulder.glb")
const CLIFF_GLB = preload("res://assets/nature/coastal_cliff.glb")
const MESA_GLB = preload("res://assets/nature/mesa_arch.glb")

static var _mats := {}


static func clear_caches() -> void:
	_mats.clear()


static func apply_cs_environment(game: Node, map_id: String, saved: Dictionary) -> void:
	## Dramatic high-contrast Mediterranean sunlight, compact-arena SSAO & warm atmospheric depth haze!
	## Leaves de_skyport 100% untouched so Golden Baseline #20 stays 0.000% pixel-identical.
	if map_id == "de_skyport" or not game or not game.world or not game.world.env:
		return
	var env: Environment = game.world.env
	if saved.is_empty():
		saved["amb_src"] = env.ambient_light_source
		saved["amb_col"] = env.ambient_light_color
		saved["amb_e"] = env.ambient_light_energy
		saved["amb_sky"] = env.ambient_light_sky_contribution
		saved["ssao"] = env.ssao_enabled
		saved["ssao_r"] = env.ssao_radius
		saved["ssao_i"] = env.ssao_intensity
		saved["fog_on"] = env.fog_enabled
		saved["fog_mode"] = env.fog_mode
		saved["fog_col"] = env.fog_light_color
		saved["fog_e"] = env.fog_light_energy
		saved["fog_b"] = env.fog_depth_begin
		saved["fog_end"] = env.fog_depth_end
		saved["fog_ap"] = env.fog_aerial_perspective
		saved["exp"] = env.tonemap_exposure
		saved["con"] = env.adjustment_contrast
		saved["sat"] = env.adjustment_saturation
		saved["glow_on"] = env.glow_enabled
		saved["glow_i"] = env.glow_intensity
		saved["glow_t"] = env.glow_hdr_threshold
	# DISTINCT PER-MAP CINEMATIC MOOD: Dramatic warm key sunlight vs cool atmospheric shadow fill!
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	if map_id == "de_inferno":
		# Warm 26° Tuscan Golden-Hour Sunset vs Cool Lavender-Alpine Shadow Fill & Rosy-Gold Valley Haze!
		env.ambient_light_color = Color(0.48, 0.60, 0.88)
		env.fog_light_color = Color(0.93, 0.80, 0.71)
		env.ambient_light_energy = 0.50
		env.ambient_light_sky_contribution = 0.40
		env.fog_depth_begin = 66.0
		env.fog_depth_end = 320.0
		env.fog_aerial_perspective = 0.26
		env.tonemap_exposure = 0.97
		env.adjustment_contrast = 1.12
		env.adjustment_saturation = 1.22
	elif map_id == "de_mirage":
		# Crisp High-Noon Moroccan Medina: Sapphire-Cobalt Shadows vs Whitewashed Plaster & Coastal Azure Haze!
		env.ambient_light_color = Color(0.42, 0.60, 0.92)
		env.fog_light_color = Color(0.80, 0.89, 0.98)
		env.ambient_light_energy = 0.52
		env.ambient_light_sky_contribution = 0.44
		env.fog_depth_begin = 74.0
		env.fog_depth_end = 365.0
		env.fog_aerial_perspective = 0.20
		env.tonemap_exposure = 0.92
		env.adjustment_contrast = 1.10
		env.adjustment_saturation = 1.18
	else:
		# Low-Angle 32° Sahara Dust2: Dry Desert Amber Sun vs Steel-Blue Desert Sky Shadow & Golden Dust Haze!
		env.ambient_light_color = Color(0.46, 0.64, 0.86)
		env.fog_light_color = Color(0.93, 0.84, 0.68)
		env.ambient_light_energy = 0.48
		env.ambient_light_sky_contribution = 0.38
		env.fog_depth_begin = 68.0
		env.fog_depth_end = 330.0
		env.fog_aerial_perspective = 0.24
		env.tonemap_exposure = 0.95
		env.adjustment_contrast = 1.11
		env.adjustment_saturation = 1.14
	var is_fwd_plus := RenderingServer.get_current_rendering_method() == "forward_plus"
	var is_gles3 := RenderingServer.get_current_rendering_method() == "gl_compatibility"
	if is_gles3:
		env.ambient_light_energy += 0.10 # Fold bounce fill into ambient so GLES3 runs 1 DirectionalLight3D instead of 2!
	env.ssao_enabled = is_fwd_plus
	env.ssao_radius = 0.98
	env.ssao_intensity = 1.12
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_light_energy = 0.90
	env.glow_enabled = not is_gles3
	env.glow_intensity = 0.08
	env.glow_hdr_threshold = 1.40


static func restore_cs_environment(game: Node, saved: Dictionary) -> void:
	if saved.is_empty() or not game or not game.world or not game.world.env:
		return
	var env: Environment = game.world.env
	env.ambient_light_source = int(saved.get("amb_src", Environment.AMBIENT_SOURCE_SKY))
	env.ambient_light_color = saved.get("amb_col", Color.WHITE)
	env.ambient_light_energy = float(saved.get("amb_e", 1.0))
	env.ambient_light_sky_contribution = float(saved.get("amb_sky", 0.5))
	env.ssao_enabled = (RenderingServer.get_current_rendering_method() == "forward_plus") and bool(saved.get("ssao", false))
	env.ssao_radius = float(saved.get("ssao_r", 1.15))
	env.ssao_intensity = float(saved.get("ssao_i", 1.15))
	env.fog_enabled = bool(saved.get("fog_on", true))
	env.fog_mode = int(saved.get("fog_mode", Environment.FOG_MODE_DEPTH))
	env.fog_light_color = saved.get("fog_col", Color.WHITE)
	env.fog_light_energy = float(saved.get("fog_e", 0.82))
	env.fog_depth_begin = float(saved.get("fog_b", 540.0))
	env.fog_depth_end = float(saved.get("fog_end", 7200.0))
	env.fog_aerial_perspective = float(saved.get("fog_ap", 0.18))
	env.tonemap_exposure = float(saved.get("exp", 1.02))
	env.adjustment_contrast = float(saved.get("con", 1.04))
	env.adjustment_saturation = float(saved.get("sat", 1.12))
	env.glow_enabled = bool(saved.get("glow_on", RenderingServer.get_current_rendering_method() != "gl_compatibility"))
	env.glow_intensity = float(saved.get("glow_i", 0.12))
	env.glow_hdr_threshold = float(saved.get("glow_t", 1.38))
	saved.clear()


static func add_cs_lighting(root: Node3D, sun_rot: Vector3, sun_col: Color, sun_energy: float, bounce_col: Color) -> void:
	## High-contrast Mediterranean key sun with crisp 4-split PCF shadows (eliminates cobble stair-aliasing & crate shadow acne!)
	var sun := DirectionalLight3D.new()
	sun.light_color = sun_col
	sun.light_energy = sun_energy
	sun.rotation_degrees = sun_rot
	sun.shadow_enabled = true
	var is_gles3 := RenderingServer.get_current_rendering_method() == "gl_compatibility"
	if is_gles3:
		# Single-pass orthogonal shadow map on Android GLES3: halves shadow draws, removes cascade seam & boosts near texel density!
		sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
		sun.directional_shadow_max_distance = 52.0
		sun.directional_shadow_blend_splits = false
		sun.shadow_bias = 0.055
		sun.shadow_normal_bias = 1.65
		sun.shadow_blur = 0.90
	else:
		sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
		sun.directional_shadow_max_distance = 115.0
		sun.shadow_bias = 0.06
		sun.shadow_normal_bias = 2.0
		sun.shadow_blur = 1.15
	root.add_child(sun)
	if not is_gles3:
		var bounce := DirectionalLight3D.new()
		bounce.light_color = bounce_col
		bounce.light_energy = 0.34
		bounce.rotation_degrees = Vector3(-24.0, sun_rot.y + 165.0, 0.0)
		bounce.shadow_enabled = false
		root.add_child(bounce)


static func arch_mat(key: String, base: Color, accent: Color, mortar: Color, tile: float, mode: float, rough := 0.82, bump := 0.55, tex_kind := "auto", dado_col := Color.BLACK, dado_h := 0.0) -> ShaderMaterial:
	if _mats.has(key):
		return _mats[key]
	var m := ShaderMaterial.new()
	m.shader = CLASSIC_MOBILE_SHADER if RenderingServer.get_current_rendering_method() == "gl_compatibility" else CLASSIC_SHADER
	m.set_shader_parameter("base_col", base)
	m.set_shader_parameter("accent_col", accent)
	m.set_shader_parameter("mortar_col", mortar)
	m.set_shader_parameter("dado_col", dado_col)
	m.set_shader_parameter("dado_h", dado_h)
	m.set_shader_parameter("tile_scale", tile * 0.48)
	m.set_shader_parameter("mat_mode", mode)
	m.set_shader_parameter("rough_val", rough)
	m.set_shader_parameter("bump_strength", bump)
	var tk := tex_kind
	if tk == "auto":
		if mode > 5.5: tk = "asphalt"
		elif mode > 4.5: tk = "sand"
		elif mode > 3.5: tk = "teak"
		elif mode > 2.5: tk = "asphalt"
		elif mode > 1.5: tk = "cliff"
		elif mode > 0.5: tk = "concrete"
		else: tk = "concrete"
	match tk:
		"grass":
			m.set_shader_parameter("tex_diff", TEX_GRASS_D); m.set_shader_parameter("tex_nor", TEX_GRASS_N); m.set_shader_parameter("tex_arm", TEX_GRASS_A); m.set_shader_parameter("use_arm", 1.0)
		"sand":
			m.set_shader_parameter("tex_diff", TEX_SAND_D); m.set_shader_parameter("tex_nor", TEX_SAND_N); m.set_shader_parameter("tex_arm", TEX_SAND_A); m.set_shader_parameter("use_arm", 1.0)
		"asphalt":
			m.set_shader_parameter("tex_diff", TEX_ASPH_D); m.set_shader_parameter("tex_nor", TEX_ASPH_N); m.set_shader_parameter("tex_arm", TEX_ASPH_A); m.set_shader_parameter("use_arm", 1.0)
		"cliff":
			m.set_shader_parameter("tex_diff", TEX_CLIFF_D); m.set_shader_parameter("tex_nor", TEX_CLIFF_N); m.set_shader_parameter("tex_arm", TEX_CLIFF_A); m.set_shader_parameter("use_arm", 1.0)
		"teak":
			m.set_shader_parameter("tex_diff", TEX_TEAK_D); m.set_shader_parameter("tex_nor", TEX_TEAK_N); m.set_shader_parameter("tex_arm", TEX_CONC_A); m.set_shader_parameter("use_arm", 0.0)
		_:
			m.set_shader_parameter("tex_diff", TEX_CONC_D); m.set_shader_parameter("tex_nor", TEX_CONC_N); m.set_shader_parameter("tex_arm", TEX_CONC_A); m.set_shader_parameter("use_arm", 1.0)
	_mats[key] = m
	return m


static func std_mat(key: String, col: Color, rough := 0.65, metal := 0.08, emit := Color.BLACK, emit_e := 0.0) -> StandardMaterial3D:
	if _mats.has(key):
		return _mats[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	m.metallic = metal
	if emit_e > 0.0:
		m.emission_enabled = true
		m.emission = emit
		m.emission_energy_multiplier = emit_e
	_mats[key] = m
	return m


static func add_box(parent: Node3D, pos: Vector3, sz: Vector3, mat: Material, colliders: Variant = null, no_shadow := false) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = sz
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	if no_shadow:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	if colliders is Array:
		colliders.append(AABB(pos - sz * 0.5, sz))
	return mi


static func add_wall(parent: Node3D, base_pos: Vector3, sz: Vector3, mat: Material, trim_mat: Material, colliders: Array[AABB]) -> void:
	add_box(parent, Vector3(base_pos.x, base_pos.y + sz.y * 0.5, base_pos.z), sz, mat, colliders)
	if trim_mat != null:
		add_box(parent, Vector3(base_pos.x, base_pos.y + sz.y + 0.13, base_pos.z), Vector3(sz.x + 0.24, 0.26, sz.z + 0.24), trim_mat, null)
		add_box(parent, Vector3(base_pos.x, base_pos.y + 0.18, base_pos.z), Vector3(sz.x + 0.14, 0.36, sz.z + 0.14), trim_mat, null)
	# Periodic architectural masonry buttresses on long stretches (>14m) so no wall looks flat!
	if sz.y >= 3.8 and maxf(sz.x, sz.z) >= 14.0:
		var along_x := sz.x >= sz.z
		var span := sz.x if along_x else sz.z
		var count := clampi(int(span / 8.5), 1, 5)
		for i in count:
			var u := (float(i) - float(count - 1) * 0.5) * (span / float(count + 1))
			var bp := Vector3(base_pos.x + (u if along_x else 0.0), base_pos.y + sz.y * 0.5, base_pos.z + (0.0 if along_x else u))
			var bsz := Vector3(0.65, sz.y + 0.12, sz.z + 0.36) if along_x else Vector3(sz.x + 0.36, sz.y + 0.12, 0.65)
			add_box(parent, bp, bsz, trim_mat if trim_mat != null else mat, null)


static func add_platform(parent: Node3D, x0: float, x1: float, z0: float, z1: float, top_y: float, base_y: float, mat_top: Material, mat_wall: Material, mat_trim: Material, colliders: Array[AABB]) -> void:
	var cx := (x0 + x1) * 0.5; var cz := (z0 + z1) * 0.5
	var sx := absf(x1 - x0); var sz := absf(z1 - z0)
	var h := maxf(0.15, top_y - base_y)
	add_box(parent, Vector3(cx, base_y + h * 0.5 - 0.06, cz), Vector3(sx, maxf(0.08, h - 0.12), sz), mat_wall, null)
	add_box(parent, Vector3(cx, top_y - 0.06, cz), Vector3(sx + 0.08, 0.12, sz + 0.08), mat_top, null)
	if mat_trim != null:
		add_box(parent, Vector3(cx, top_y - 0.16, cz), Vector3(sx + 0.14, 0.08, sz + 0.14), mat_trim, null)
	colliders.append(AABB(Vector3(minf(x0, x1), base_y, minf(z0, z1)), Vector3(sx, h, sz)))


static func add_bridge(parent: Node3D, x0: float, x1: float, z0: float, z1: float, deck_y: float, thickness: float, mat_top: Material, mat_side: Material, mat_trim: Material, colliders: Array[AABB]) -> void:
	var cx := (x0 + x1) * 0.5; var cz := (z0 + z1) * 0.5
	var sx := absf(x1 - x0); var sz := absf(z1 - z0)
	var top_t := 0.12
	var body_t := maxf(0.14, thickness - top_t)
	add_box(parent, Vector3(cx, deck_y - top_t - body_t * 0.5, cz), Vector3(sx, body_t, sz), mat_side, null)
	add_box(parent, Vector3(cx, deck_y - top_t * 0.5, cz), Vector3(sx + 0.06, top_t, sz + 0.06), mat_top, null)
	if mat_trim != null:
		add_box(parent, Vector3(cx, deck_y - top_t - 0.07, cz - sz * 0.5 - 0.04), Vector3(sx + 0.10, 0.14, 0.08), mat_trim, null)
		add_box(parent, Vector3(cx, deck_y - top_t - 0.07, cz + sz * 0.5 + 0.04), Vector3(sx + 0.10, 0.14, 0.08), mat_trim, null)
	colliders.append(AABB(Vector3(minf(x0, x1), deck_y - thickness, minf(z0, z1)), Vector3(sx, thickness, sz)))


static func add_ramp(parent: Node3D, x0: float, x1: float, z0: float, z1: float, y_a: float, y_b: float, axis: String, base_y: float, mat_top: Material, mat_side: Material, ramps: Array, colliders: Array[AABB]) -> void:
	var min_x := minf(x0, x1); var max_x := maxf(x0, x1)
	var min_z := minf(z0, z1); var max_z := maxf(z0, z1)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var y_x0z0 := y_a
	var y_x1z0 := y_b if axis == "x" else y_a
	var y_x0z1 := y_a if axis == "x" else y_b
	var y_x1z1 := y_b
	var t00 := Vector3(min_x, y_x0z0, min_z); var t10 := Vector3(max_x, y_x1z0, min_z)
	var t01 := Vector3(min_x, y_x0z1, max_z); var t11 := Vector3(max_x, y_x1z1, max_z)
	var b00 := Vector3(min_x, base_y, min_z); var b10 := Vector3(max_x, base_y, min_z)
	var b01 := Vector3(min_x, base_y, max_z); var b11 := Vector3(max_x, base_y, max_z)
	_tri(st, t00, t10, t11); _tri(st, t00, t11, t01)
	st.generate_normals()
	var top_mi := MeshInstance3D.new()
	top_mi.mesh = st.commit(); top_mi.material_override = mat_top
	top_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(top_mi)
	var st_s := SurfaceTool.new()
	st_s.begin(Mesh.PRIMITIVE_TRIANGLES)
	_tri(st_s, b00, t00, t01); _tri(st_s, b00, t01, b01)
	_tri(st_s, b11, t11, t10); _tri(st_s, b11, t10, b10)
	_tri(st_s, b10, t10, t00); _tri(st_s, b10, t00, b00)
	_tri(st_s, b01, t01, t11); _tri(st_s, b01, t11, b11)
	st_s.generate_normals()
	var side_mi := MeshInstance3D.new()
	side_mi.mesh = st_s.commit(); side_mi.material_override = mat_side
	side_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(side_mi)
	ramps.append({"min_x": min_x, "max_x": max_x, "min_z": min_z, "max_z": max_z, "y_a": y_a, "y_b": y_b, "axis": axis})
	# Emit stepped solid underside AABBs strictly below ramp surface (blocks sideways/bullet tunneling while keeping climb silky smooth!)
	var slices := 6
	for si in slices:
		var t0 := float(si) / float(slices)
		var t1 := float(si + 1) / float(slices)
		var top_s := minf(lerpf(y_a, y_b, t0), lerpf(y_a, y_b, t1)) - 0.04
		if top_s <= base_y + 0.08:
			continue
		if axis == "x":
			var sx0 := lerpf(min_x, max_x, t0); var sx1 := lerpf(min_x, max_x, t1)
			colliders.append(AABB(Vector3(sx0, base_y, min_z), Vector3(maxf(0.05, sx1 - sx0), top_s - base_y, max_z - min_z)))
		else:
			var sz0 := lerpf(min_z, max_z, t0); var sz1 := lerpf(min_z, max_z, t1)
			colliders.append(AABB(Vector3(min_x, base_y, sz0), Vector3(max_x - min_x, top_s - base_y, maxf(0.05, sz1 - sz0))))


static func add_stairs(parent: Node3D, x0: float, x1: float, z0: float, z1: float, y_a: float, y_b: float, axis: String, steps: int, base_y: float, mat_step: Material, mat_nosing: Material, ramps: Array, colliders: Variant = null) -> void:
	var min_x := minf(x0, x1); var max_x := maxf(x0, x1)
	var min_z := minf(z0, z1); var max_z := maxf(z0, z1)
	var n := maxi(2, steps)
	var nose_h := 0.045
	for i in n:
		var t0 := float(i) / float(n); var t1 := float(i + 1) / float(n)
		var sy := lerpf(y_a, y_b, (t0 + t1) * 0.5)
		var body_h := maxf(0.10, sy - base_y - nose_h)
		var col_top := minf(lerpf(y_a, y_b, t0), lerpf(y_a, y_b, t1)) - 0.03
		if axis == "x":
			var sx0 := lerpf(min_x, max_x, t0); var sx1 := lerpf(min_x, max_x, t1); var w := absf(sx1 - sx0)
			add_box(parent, Vector3((sx0 + sx1) * 0.5, base_y + body_h * 0.5, (min_z + max_z) * 0.5), Vector3(w, body_h, max_z - min_z), mat_step, null)
			add_box(parent, Vector3((sx0 + sx1) * 0.5, sy - nose_h * 0.5, (min_z + max_z) * 0.5), Vector3(w + 0.03, nose_h, max_z - min_z + 0.04), mat_nosing if mat_nosing != null else mat_step, null)
			if colliders is Array and col_top > base_y + 0.08:
				colliders.append(AABB(Vector3(sx0, base_y, min_z), Vector3(w, col_top - base_y, max_z - min_z)))
		else:
			var sz0 := lerpf(min_z, max_z, t0); var sz1 := lerpf(min_z, max_z, t1); var d := absf(sz1 - sz0)
			add_box(parent, Vector3((min_x + max_x) * 0.5, base_y + body_h * 0.5, (sz0 + sz1) * 0.5), Vector3(max_x - min_x, body_h, d), mat_step, null)
			add_box(parent, Vector3((min_x + max_x) * 0.5, sy - nose_h * 0.5, (sz0 + sz1) * 0.5), Vector3(max_x - min_x + 0.04, nose_h, d + 0.03), mat_nosing if mat_nosing != null else mat_step, null)
			if colliders is Array and col_top > base_y + 0.08:
				colliders.append(AABB(Vector3(min_x, base_y, sz0), Vector3(max_x - min_x, col_top - base_y, d)))
	ramps.append({"min_x": min_x, "max_x": max_x, "min_z": min_z, "max_z": max_z, "y_a": y_a, "y_b": y_b, "axis": axis})


static func _tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3) -> void:
	st.add_vertex(a); st.add_vertex(b); st.add_vertex(c)


static func _add_window_unit(parent: Node3D, pos: Vector3, rot_y: float, mat_trim: Material, mat_shutter: Material, with_balcony: bool) -> void:
	## Deeply recessed 3D architectural window with timber cross-mullions, angled shutters, stone lintel & optional Juliet iron balcony!
	var g := Node3D.new()
	g.position = pos; g.rotation.y = rot_y
	parent.add_child(g)
	var win_dark := std_mat("win_dark_glass", Color(0.06, 0.09, 0.13), 0.16, 0.45)
	var iron := std_mat("wrought_iron", Color(0.11, 0.12, 0.14), 0.42, 0.72)
	add_box(g, Vector3(0.0, 0.0, 0.04), Vector3(1.22, 1.78, 0.08), win_dark, null, true)
	# Mullion frame crossbars + protruding stone sill + arched stone lintel hood (no shadow-pass bloat!)
	add_box(g, Vector3(0.0, 0.0, 0.10), Vector3(0.08, 1.76, 0.06), mat_trim, null, true)
	add_box(g, Vector3(0.0, 0.12, 0.10), Vector3(1.20, 0.08, 0.06), mat_trim, null, true)
	add_box(g, Vector3(0.0, -0.94, 0.16), Vector3(1.56, 0.16, 0.34), mat_trim, null, true)
	add_box(g, Vector3(0.0,  0.96, 0.14), Vector3(1.60, 0.22, 0.28), mat_trim, null, true)
	if mat_shutter != null:
		var sl := add_box(g, Vector3(-0.78, 0.0, 0.11), Vector3(0.42, 1.72, 0.07), mat_shutter, null, true); sl.rotation.y = 0.24
		var sr := add_box(g, Vector3( 0.78, 0.0, 0.11), Vector3(0.42, 1.72, 0.07), mat_shutter, null, true); sr.rotation.y = -0.24
	if with_balcony:
		add_box(g, Vector3(0.0, -1.04, 0.42), Vector3(1.88, 0.14, 0.68), mat_trim, null, true)
		add_box(g, Vector3(0.0, -0.22, 0.72), Vector3(1.88, 0.06, 0.06), iron, null, true)
		for bx in [-0.88, -0.44, 0.0, 0.44, 0.88]:
			add_box(g, Vector3(float(bx), -0.62, 0.72), Vector3(0.05, 0.82, 0.05), iron, null, true)
		add_box(g, Vector3(-0.88, -0.22, 0.38), Vector3(0.06, 0.06, 0.68), iron, null, true)
		add_box(g, Vector3( 0.88, -0.22, 0.38), Vector3(0.06, 0.06, 0.68), iron, null, true)
		# Crisp Mediterranean balcony flower box (shadowless trim for 95+ FPS!)
		add_box(g, Vector3(0.0, -0.82, 0.56), Vector3(1.24, 0.22, 0.24), std_mat("flower_box_terra", Color(0.64, 0.32, 0.20), 0.82, 0.02), null, true)
		add_box(g, Vector3(0.0, -0.64, 0.56), Vector3(1.18, 0.22, 0.28), std_mat("flower_foliage", Color(0.18, 0.48, 0.22), 0.86, 0.01), null, true)
		add_box(g, Vector3(0.0, -0.52, 0.60), Vector3(0.86, 0.14, 0.18), std_mat("flower_bloom_red", Color(0.88, 0.18, 0.22), 0.72, 0.02), null, true)


static func add_building(parent: Node3D, base_pos: Vector3, sz: Vector3, mat_wall: Material, mat_trim: Material, mat_roof: Material, mat_shutter: Material, colliders: Variant = null, pitched_roof := false, awning_mat: Material = null, awning_face := "none", skip_faces: Array = []) -> void:
	## Handcrafted Mediterranean/Moroccan/Tuscan multi-story facade: recessed shuttered balconies, street doors, cedar vigas, stepped rooftop wings & pilasters!
	var cx := base_pos.x; var by := base_pos.y; var cz := base_pos.z
	add_box(parent, Vector3(cx, by + sz.y * 0.5, cz), sz, mat_wall, colliders)
	var wood_door := std_mat("wood_door_dark", Color(0.28, 0.18, 0.12), 0.76, 0.08)
	var viga_wood := std_mat("viga_cedar", Color(0.32, 0.22, 0.14), 0.84, 0.04)
	# Molded stone base plinth + mid-story belt course + deep overhanging eaves cornice
	add_box(parent, Vector3(cx, by + 0.45, cz), Vector3(sz.x + 0.28, 0.90, sz.z + 0.28), mat_trim, null)
	if sz.y >= 6.8:
		add_box(parent, Vector3(cx, by + sz.y * 0.48, cz), Vector3(sz.x + 0.26, 0.24, sz.z + 0.26), mat_trim, null)
	add_box(parent, Vector3(cx, by + sz.y + 0.14, cz), Vector3(sz.x + 0.48, 0.28, sz.z + 0.48), mat_trim, null)

	# Upper-story deep 3D recessed windows with Juliet balconies (cleanly skipped on facades adjoining skybridges/connecting roofs!)
	var rows := [by + sz.y - 2.3] if sz.y < 8.8 else [by + 4.4, by + sz.y - 2.2]
	for ri in rows.size():
		var wy_f: float = float(rows[ri])
		var has_balc: bool = (ri == 0 and sz.y >= 7.0)
		if sz.x >= 5.2:
			var cols_x := clampi(int(sz.x / 5.2), 1, 3)
			for i in cols_x:
				var wx: float = cx + (float(i) - float(cols_x - 1) * 0.5) * minf(4.6, (sz.x - 2.8) / maxf(1.0, float(cols_x)))
				if not ("+z" in skip_faces):
					_add_window_unit(parent, Vector3(wx, wy_f, cz + sz.z * 0.5), 0.0, mat_trim, mat_shutter, has_balc)
				if not ("-z" in skip_faces):
					_add_window_unit(parent, Vector3(wx, wy_f, cz - sz.z * 0.5), PI, mat_trim, mat_shutter, has_balc)
		if sz.z >= 5.2:
			var cols_z := clampi(int(sz.z / 5.2), 1, 3)
			for i in cols_z:
				var wz: float = cz + (float(i) - float(cols_z - 1) * 0.5) * minf(4.6, (sz.z - 2.8) / maxf(1.0, float(cols_z)))
				if not ("+x" in skip_faces):
					_add_window_unit(parent, Vector3(cx + sz.x * 0.5, wy_f, wz), PI * 0.5, mat_trim, mat_shutter, has_balc)
				if not ("-x" in skip_faces):
					_add_window_unit(parent, Vector3(cx - sz.x * 0.5, wy_f, wz), -PI * 0.5, mat_trim, mat_shutter, has_balc)

	# Framed recessed paneled wooden street doorways with stone jambs & step threshold (ZERO flat grey rectangles!)
	var door_panel := std_mat("wood_door_panel", Color(0.22, 0.14, 0.09), 0.80, 0.06)
	var door_iron := std_mat("wrought_iron", Color(0.11, 0.12, 0.14), 0.42, 0.72)
	if sz.x >= 8.0:
		for fz in [-1.0, 1.0]:
			var dz := cz + float(fz) * (sz.z * 0.5 + 0.04)
			var f_s := float(fz)
			add_box(parent, Vector3(cx, by + 1.42, dz), Vector3(1.88, 2.74, 0.12), wood_door, null, true)
			add_box(parent, Vector3(cx - 0.44, by + 1.42, dz + f_s * 0.06), Vector3(0.68, 2.34, 0.06), door_panel, null, true)
			add_box(parent, Vector3(cx + 0.44, by + 1.42, dz + f_s * 0.06), Vector3(0.68, 2.34, 0.06), door_panel, null, true)
			add_box(parent, Vector3(cx, by + 1.42, dz + f_s * 0.07), Vector3(0.08, 2.66, 0.08), mat_trim, null, true)
			add_box(parent, Vector3(cx - 0.16, by + 1.24, dz + f_s * 0.11), Vector3(0.08, 0.18, 0.06), door_iron, null, true)
			add_box(parent, Vector3(cx + 0.16, by + 1.24, dz + f_s * 0.11), Vector3(0.08, 0.18, 0.06), door_iron, null, true)
			add_box(parent, Vector3(cx - 1.04, by + 1.42, dz + f_s * 0.08), Vector3(0.24, 2.86, 0.24), mat_trim, null, true)
			add_box(parent, Vector3(cx + 1.04, by + 1.42, dz + f_s * 0.08), Vector3(0.24, 2.86, 0.24), mat_trim, null, true)
			add_box(parent, Vector3(cx, by + 2.94, dz + f_s * 0.10), Vector3(2.42, 0.28, 0.32), mat_trim, null, true)
			add_box(parent, Vector3(cx, by + 0.10, dz + f_s * 0.18), Vector3(2.36, 0.20, 0.40), mat_trim, null, true)
	if sz.z >= 8.0:
		for fx in [-1.0, 1.0]:
			var dx := cx + float(fx) * (sz.x * 0.5 + 0.04)
			var f_s := float(fx)
			add_box(parent, Vector3(dx, by + 1.42, cz), Vector3(0.12, 2.74, 1.88), wood_door, null, true)
			add_box(parent, Vector3(dx + f_s * 0.06, by + 1.42, cz - 0.44), Vector3(0.06, 2.34, 0.68), door_panel, null, true)
			add_box(parent, Vector3(dx + f_s * 0.06, by + 1.42, cz + 0.44), Vector3(0.06, 2.34, 0.68), door_panel, null, true)
			add_box(parent, Vector3(dx + f_s * 0.07, by + 1.42, cz), Vector3(0.08, 2.66, 0.08), mat_trim, null, true)
			add_box(parent, Vector3(dx + f_s * 0.11, by + 1.24, cz - 0.16), Vector3(0.06, 0.18, 0.08), door_iron, null, true)
			add_box(parent, Vector3(dx + f_s * 0.11, by + 1.24, cz + 0.16), Vector3(0.06, 0.18, 0.08), door_iron, null, true)
			add_box(parent, Vector3(dx + f_s * 0.08, by + 1.42, cz - 1.04), Vector3(0.24, 2.86, 0.24), mat_trim, null, true)
			add_box(parent, Vector3(dx + f_s * 0.08, by + 1.42, cz + 1.04), Vector3(0.24, 2.86, 0.24), mat_trim, null, true)
			add_box(parent, Vector3(dx + f_s * 0.10, by + 2.94, cz), Vector3(0.32, 0.28, 2.42), mat_trim, null, true)
			add_box(parent, Vector3(dx + f_s * 0.18, by + 0.10, cz), Vector3(0.40, 0.20, 2.36), mat_trim, null, true)

	# Clean recessed masonry dentil cornice (replaces protruding sausage-like viga beams!)
	if not pitched_roof and sz.y >= 7.0:
		add_box(parent, Vector3(cx, by + sz.y - 0.42, cz), Vector3(sz.x + 0.34, 0.18, sz.z + 0.34), mat_trim, null, true)
		add_box(parent, Vector3(cx, by + sz.y - 0.68, cz), Vector3(sz.x + 0.22, 0.12, sz.z + 0.22), viga_wood, null, true)

	# Stepped rooftops: pitched terracotta clay gable + chimney OR Moroccan multi-tier terrace + water tank!
	if pitched_roof and mat_roof != null:
		var ridge_h := minf(2.8, minf(sz.x, sz.z) * 0.30)
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var hx := sz.x * 0.5 + 0.58; var hz := sz.z * 0.5 + 0.58; var ry := by + sz.y + 0.24
		var p00 := Vector3(cx - hx, ry, cz - hz); var p10 := Vector3(cx + hx, ry, cz - hz)
		var p01 := Vector3(cx - hx, ry, cz + hz); var p11 := Vector3(cx + hx, ry, cz + hz)
		if sz.x >= sz.z:
			var r0 := Vector3(cx - hx + 0.5, ry + ridge_h, cz); var r1 := Vector3(cx + hx - 0.5, ry + ridge_h, cz)
			_tri(st, p00, p10, r1); _tri(st, p00, r1, r0); _tri(st, p11, p01, r0); _tri(st, p11, r0, r1)
			_tri(st, p01, p00, r0); _tri(st, p10, p11, r1)
		else:
			var r0 := Vector3(cx, ry + ridge_h, cz - hz + 0.5); var r1 := Vector3(cx, ry + ridge_h, cz + hz - 0.5)
			_tri(st, p01, p00, r0); _tri(st, p01, r0, r1); _tri(st, p10, p11, r1); _tri(st, p10, r1, r0)
			_tri(st, p00, p10, r0); _tri(st, p11, p01, r1)
		st.generate_normals()
		var rmi := MeshInstance3D.new()
		rmi.mesh = st.commit(); rmi.material_override = mat_roof
		parent.add_child(rmi)
		if sz.y >= 7.5:
			add_box(parent, Vector3(cx + sz.x * 0.22, ry + ridge_h * 0.65 + 1.0, cz - sz.z * 0.14), Vector3(1.0, 2.4, 1.0), mat_wall, null)
			add_box(parent, Vector3(cx + sz.x * 0.22, ry + ridge_h * 0.65 + 2.25, cz - sz.z * 0.14), Vector3(1.24, 0.20, 1.24), mat_trim, null)
	elif mat_roof != null:
		add_box(parent, Vector3(cx, by + sz.y + 0.62, cz - sz.z * 0.5 + 0.35), Vector3(sz.x, 0.78, 0.65), mat_wall, null)
		add_box(parent, Vector3(cx, by + sz.y + 0.62, cz + sz.z * 0.5 - 0.35), Vector3(sz.x, 0.78, 0.65), mat_wall, null)
		add_box(parent, Vector3(cx - sz.x * 0.5 + 0.35, by + sz.y + 0.62, cz), Vector3(0.65, 0.78, sz.z - 1.2), mat_wall, null)
		add_box(parent, Vector3(cx + sz.x * 0.5 - 0.35, by + sz.y + 0.62, cz), Vector3(0.65, 0.78, sz.z - 1.2), mat_wall, null)
		if sz.y >= 9.0:
			add_box(parent, Vector3(cx - sz.x * 0.18, by + sz.y + 1.70, cz + sz.z * 0.12), Vector3(sz.x * 0.42, 2.6, sz.z * 0.40), mat_wall, null)
			add_box(parent, Vector3(cx - sz.x * 0.18, by + sz.y + 3.10, cz + sz.z * 0.12), Vector3(sz.x * 0.46, 0.24, sz.z * 0.44), mat_trim, null)
			add_box(parent, Vector3(cx + sz.x * 0.24, by + sz.y + 1.25, cz - sz.z * 0.18), Vector3(1.5, 1.5, 1.5), std_mat("roof_ac_metal", Color(0.54, 0.52, 0.48), 0.55, 0.45), null)
	# Corner stone pilasters
	for px_s in [-1.0, 1.0]:
		for pz_s in [-1.0, 1.0]:
			add_box(parent, Vector3(cx + float(px_s) * (sz.x * 0.5 - 0.12), by + sz.y * 0.5, cz + float(pz_s) * (sz.z * 0.5 - 0.12)), Vector3(0.58, sz.y, 0.58), mat_trim, null)
	# Street-facing sloped fabric awning WITH compact wrought-iron side gusset brackets (above doorway lintel, >1m below 2nd-floor balconies!)
	if awning_mat != null and awning_face != "none":
		var aw_y := by + 3.32
		var brk_mat := std_mat("wrought_iron", Color(0.11, 0.12, 0.14), 0.42, 0.72)
		if awning_face == "+z" or awning_face == "-z":
			var sgn := 1.0 if awning_face == "+z" else -1.0
			var span_w := minf(sz.x - 1.2, 7.6)
			var wall_z := cz + sgn * (sz.z * 0.5)
			var aw := add_box(parent, Vector3(cx, aw_y, wall_z + sgn * 0.94), Vector3(span_w, 0.09, 1.96), awning_mat, null)
			aw.rotation.x = sgn * 0.22
			add_box(parent, Vector3(cx, aw_y - 0.24, wall_z + sgn * 1.88), Vector3(span_w, 0.14, 0.07), awning_mat, null, true)
			for bx_f in [-0.44, 0.44]:
				var px := cx + float(bx_f) * span_w
				var p_in := Vector3(px, aw_y - 0.44, wall_z - sgn * 0.06)
				var p_out := Vector3(px, aw_y - 0.04, wall_z + sgn * 1.05)
				add_box(parent, Vector3(px, aw_y - 0.44, wall_z + sgn * 0.02), Vector3(0.14, 0.20, 0.08), brk_mat, null, true)
				var st_b := add_box(parent, p_in.lerp(p_out, 0.5), Vector3(0.055, 0.055, p_in.distance_to(p_out)), brk_mat, null, true)
				st_b.basis = Basis.looking_at((p_out - p_in).normalized(), Vector3.UP)
		elif awning_face == "+x" or awning_face == "-x":
			var sgn := 1.0 if awning_face == "+x" else -1.0
			var span_w := minf(sz.z - 1.2, 7.6)
			var wall_x := cx + sgn * (sz.x * 0.5)
			var aw := add_box(parent, Vector3(wall_x + sgn * 0.94, aw_y, cz), Vector3(1.96, 0.09, span_w), awning_mat, null)
			aw.rotation.z = -sgn * 0.22
			add_box(parent, Vector3(wall_x + sgn * 1.88, aw_y - 0.24, cz), Vector3(0.07, 0.14, span_w), awning_mat, null, true)
			for bz_f in [-0.44, 0.44]:
				var pz := cz + float(bz_f) * span_w
				var p_in := Vector3(wall_x - sgn * 0.06, aw_y - 0.44, pz)
				var p_out := Vector3(wall_x + sgn * 1.05, aw_y - 0.04, pz)
				add_box(parent, Vector3(wall_x + sgn * 0.02, aw_y - 0.44, pz), Vector3(0.08, 0.20, 0.14), brk_mat, null, true)
				var st_b := add_box(parent, p_in.lerp(p_out, 0.5), Vector3(0.055, 0.055, p_in.distance_to(p_out)), brk_mat, null, true)
				st_b.basis = Basis.looking_at((p_out - p_in).normalized(), Vector3.UP)


static func add_wall_ac(parent: Node3D, pos: Vector3, yaw: float) -> void:
	## Authentic weathered wall-mounted AC condenser unit + dark fan grille + brackets!
	var g := Node3D.new(); g.position = pos; g.rotation.y = yaw; parent.add_child(g)
	var casing := std_mat("ac_casing", Color(0.68, 0.66, 0.62), 0.58, 0.35)
	var grille := std_mat("ac_grille", Color(0.12, 0.13, 0.15), 0.45, 0.65)
	add_box(g, Vector3(0.0, 0.0, 0.28), Vector3(0.95, 0.68, 0.48), casing, null)
	add_box(g, Vector3(-0.14, 0.0, 0.53), Vector3(0.52, 0.52, 0.04), grille, null)
	add_box(g, Vector3(-0.34, -0.44, 0.26), Vector3(0.08, 0.22, 0.48), grille, null)
	add_box(g, Vector3( 0.34, -0.44, 0.26), Vector3(0.08, 0.22, 0.48), grille, null)


static func add_sandbags(parent: Node3D, pos: Vector3, yaw: float, colliders: Variant = null) -> void:
	## Sculpted Blender 5.2 pillowed burlap sandbag fortification GLB (warm jute burlap tint, zero sharp rectangular boxes!)
	var g := SANDBAGS_GLB.instantiate() as Node3D
	g.position = pos; g.rotation.y = yaw; parent.add_child(g)
	for mn in g.find_children("*", "MeshInstance3D", true, false):
		var mi := mn as MeshInstance3D
		if not mi or not mi.mesh: continue
		for s in mi.mesh.get_surface_count():
			var sm := mi.mesh.surface_get_material(s)
			if sm is StandardMaterial3D:
				var ck := "sandbag_jute_" + str(s)
				if not _mats.has(ck):
					var dm := (sm as StandardMaterial3D).duplicate() as StandardMaterial3D
					dm.albedo_color = Color(0.56, 0.45, 0.31) if s == 0 else Color(0.46, 0.36, 0.24)
					dm.roughness = 0.95
					_mats[ck] = dm
				mi.set_surface_override_material(s, _mats[ck])
	if colliders is Array:
		var ex := 2.65 * absf(cos(yaw)) + 0.54 * absf(sin(yaw))
		var ez := 2.65 * absf(sin(yaw)) + 0.54 * absf(cos(yaw))
		colliders.append(AABB(pos - Vector3(ex * 0.5, 0.0, ez * 0.5), Vector3(ex, 1.02, ez)))


static func add_street_curb(parent: Node3D, center: Vector3, length: float, rot_y: float, mat: Material) -> void:
	var m := add_box(parent, center, Vector3(0.38, 0.14, length), mat, null)
	m.rotation.y = rot_y


static func add_hanging_rug(parent: Node3D, pos: Vector3, yaw: float, w: float, h: float, mat_main: Material, mat_border: Material) -> void:
	## Draped Moroccan / Tuscan wall tapestry breaking up bare plaster spans!
	var g := Node3D.new(); g.position = pos; g.rotation.y = yaw; parent.add_child(g)
	add_box(g, Vector3(0.0, h * 0.5 + 0.06, 0.06), Vector3(w + 0.24, 0.08, 0.08), mat_border, null)
	add_box(g, Vector3(0.0, 0.0, 0.05), Vector3(w, h, 0.05), mat_border, null)
	add_box(g, Vector3(0.0, 0.0, 0.07), Vector3(w - 0.34, h - 0.34, 0.04), mat_main, null)


static func add_wall_lantern(parent: Node3D, pos: Vector3, col := Color(1.0, 0.78, 0.42)) -> void:
	var iron := std_mat("wrought_iron", Color(0.11, 0.12, 0.14), 0.42, 0.72)
	var bulb := std_mat("lantern_bulb", col, 0.25, 0.0, col, 2.2)
	add_box(parent, pos + Vector3(0.0, 0.20, 0.0), Vector3(0.32, 0.08, 0.32), iron, null, true)
	add_box(parent, pos, Vector3(0.20, 0.28, 0.20), bulb, null, true)
	add_box(parent, pos + Vector3(0.0, -0.18, 0.0), Vector3(0.24, 0.06, 0.24), iron, null, true)
	add_box(parent, pos + Vector3(0.0, -0.26, 0.0), Vector3(0.07, 0.14, 0.07), iron, null, true)


static func add_iron_lamppost(parent: Node3D, pos: Vector3, yaw := 0.0, col := Color(1.0, 0.80, 0.46)) -> void:
	## Period-accurate handcrafted Mediterranean/Tuscan wrought-iron lantern street post (replaces sci-fi LED streetlamp!)
	var g := Node3D.new(); g.position = pos; g.rotation.y = yaw; parent.add_child(g)
	var iron := std_mat("wrought_iron", Color(0.12, 0.13, 0.15), 0.46, 0.68)
	var stone := std_mat("lamp_plinth", Color(0.56, 0.53, 0.48), 0.84, 0.04)
	var bulb := std_mat("lantern_bulb", col, 0.25, 0.0, col, 2.2)
	add_box(g, Vector3(0.0, 0.26, 0.0), Vector3(0.54, 0.52, 0.54), stone, null)
	add_box(g, Vector3(0.0, 2.35, 0.0), Vector3(0.14, 3.70, 0.14), iron, null)
	add_box(g, Vector3(0.0, 4.18, 0.32), Vector3(0.09, 0.09, 0.72), iron, null, true)
	var brace := add_box(g, Vector3(0.0, 3.92, 0.22), Vector3(0.07, 0.07, 0.56), iron, null, true)
	brace.rotation.x = -0.78
	add_box(g, Vector3(0.0, 3.96, 0.62), Vector3(0.32, 0.10, 0.32), iron, null, true)
	add_box(g, Vector3(0.0, 3.76, 0.62), Vector3(0.22, 0.30, 0.22), bulb, null, true)
	add_box(g, Vector3(0.0, 3.58, 0.62), Vector3(0.26, 0.07, 0.26), iron, null, true)


static func add_supply_cart_cover(parent: Node3D, pos: Vector3, yaw: float, style: String, colliders: Array[AABB], cover_out: Array[Node3D], penetrable: Variant = null, pitch := 0.0) -> void:
	## Sculpted Blender 5.2 spoked-wheel hardwood merchant cart with draped canvas cargo & banded oak casks (Gate 1 certified PRODUCTION GLB!)
	var g := CART_GLB.instantiate() as Node3D
	g.position = pos
	g.rotation = Vector3(pitch, yaw, 0.0)
	parent.add_child(g)
	var tarp_col := Color(0.76, 0.69, 0.56) if style == "desert" else (Color(0.66, 0.52, 0.36) if style == "bazaar" else Color(0.56, 0.46, 0.34))
	var ck := "cart_tarp_" + style
	for mn in g.find_children("*", "MeshInstance3D", true, false):
		var mi := mn as MeshInstance3D
		if not mi or not mi.mesh: continue
		for s in mi.mesh.get_surface_count():
			var sm := mi.mesh.surface_get_material(s)
			if sm is StandardMaterial3D and "canvas" in sm.resource_name.to_lower():
				if not _mats.has(ck):
					var dm := (sm as StandardMaterial3D).duplicate() as StandardMaterial3D
					dm.albedo_color = tarp_col
					_mats[ck] = dm
				mi.set_surface_override_material(s, _mats[ck])
	cover_out.append(g)
	var ex := 2.20 * absf(cos(yaw)) + 4.15 * absf(sin(yaw))
	var ez := 2.20 * absf(sin(yaw)) + 4.15 * absf(cos(yaw))
	var ab := AABB(pos - Vector3(ex * 0.5, 0.0, ez * 0.5), Vector3(ex, 1.54, ez))
	colliders.append(ab)
	if penetrable is Array: penetrable.append(ab)


static func add_stone_tree_bed(parent: Node3D, pos: Vector3, tree_scene: PackedScene, tree_scale: float, mat_stone: Material, colliders: Array[AABB], cover_out: Array[Node3D]) -> void:
	## Grounded masonry courtyard tree bed with dark garden soil (replaces tiny wheeled white ceramic pot!)
	var soil := std_mat("garden_soil", Color(0.24, 0.18, 0.13), 0.96, 0.0)
	add_box(parent, pos + Vector3(0.0, 0.28, 0.0), Vector3(2.20, 0.56, 2.20), mat_stone, colliders)
	add_box(parent, pos + Vector3(0.0, 0.52, 0.0), Vector3(1.88, 0.14, 1.88), soil, null, true)
	add_prop(parent, tree_scene, pos + Vector3(0.0, 0.45, 0.0), 0.7, Vector3.ONE * tree_scale, null, Vector3.ZERO, cover_out)


static func add_arch_portal(parent: Node3D, base_pos: Vector3, opening_w: float, opening_h: float, depth: float, rot_y: float, mat_wall: Material, mat_trim: Material, colliders: Array[AABB]) -> void:
	var g := Node3D.new(); g.position = base_pos; g.rotation.y = rot_y; parent.add_child(g)
	var pw := 1.15; var half_span := opening_w * 0.5 + pw * 0.5
	add_box(g, Vector3(-half_span, opening_h * 0.5, 0.0), Vector3(pw, opening_h, depth), mat_wall, null)
	add_box(g, Vector3( half_span, opening_h * 0.5, 0.0), Vector3(pw, opening_h, depth), mat_wall, null)
	add_box(g, Vector3(0.0, opening_h + 0.58, 0.0), Vector3(opening_w + pw * 2.0 + 0.2, 1.16, depth + 0.18), mat_wall, null)
	add_box(g, Vector3(0.0, opening_h + 1.24, 0.0), Vector3(opening_w + pw * 2.0 + 0.45, 0.24, depth + 0.34), mat_trim, null)
	add_box(g, Vector3(0.0, opening_h + 0.24, 0.0), Vector3(0.68, 0.56, depth + 0.28), mat_trim, null)
	var b := Basis(Vector3.UP, rot_y)
	for side in [-1.0, 1.0]:
		var pc := base_pos + b * Vector3(float(side) * half_span, opening_h * 0.5, 0.0)
		var ex := pw * absf(cos(rot_y)) + depth * absf(sin(rot_y))
		var ez := pw * absf(sin(rot_y)) + depth * absf(cos(rot_y))
		colliders.append(AABB(pc - Vector3(ex * 0.5, opening_h * 0.5, ez * 0.5), Vector3(ex, opening_h, ez)))
	var span_all := opening_w + pw * 2.0
	var lx := span_all * absf(cos(rot_y)) + depth * absf(sin(rot_y))
	var lz := span_all * absf(sin(rot_y)) + depth * absf(cos(rot_y))
	colliders.append(AABB(Vector3(base_pos.x - lx * 0.5, base_pos.y + opening_h, base_pos.z - lz * 0.5), Vector3(lx, 1.2, lz)))


static func add_door_leaf(parent: Node3D, base_pos: Vector3, yaw: float, colliders: Array[AABB], penetrable: Variant = null) -> void:
	var inst := DOORS_GLB.instantiate() as Node3D
	inst.position = base_pos; inst.rotation.y = yaw; parent.add_child(inst)
	var ex := 0.56 * absf(cos(yaw)) + 2.36 * absf(sin(yaw))
	var ez := 0.56 * absf(sin(yaw)) + 2.36 * absf(cos(yaw))
	var ab := AABB(base_pos - Vector3(ex * 0.5, 0.0, ez * 0.5), Vector3(ex, 3.25, ez))
	colliders.append(ab)
	if penetrable is Array: penetrable.append(ab)


static func add_prop(parent: Node3D, scene: PackedScene, pos: Vector3, yaw: float, sc: Vector3, colliders: Variant = null, box_sz := Vector3.ZERO, cover_out: Variant = null) -> Node3D:
	var inst := scene.instantiate() as Node3D
	inst.position = pos; inst.rotation.y = yaw; inst.scale = sc; parent.add_child(inst)
	if cover_out is Array:
		cover_out.append(inst)
	if colliders is Array and box_sz.length_squared() > 0.001:
		var ex := box_sz.x * absf(cos(yaw)) + box_sz.z * absf(sin(yaw))
		var ez := box_sz.x * absf(sin(yaw)) + box_sz.z * absf(cos(yaw))
		colliders.append(AABB(pos - Vector3(ex * 0.5, 0.0, ez * 0.5), Vector3(ex, box_sz.y, ez)))
	return inst


static func add_crate_stack(parent: Node3D, base_pos: Vector3, yaw: float, sc: float, double_stack: bool, use_wood: bool, colliders: Array[AABB], cover_out: Array[Node3D], penetrable: Variant = null) -> void:
	var glb: PackedScene = WOOD_CRATE_GLB if use_wood else CRATE_GLB
	var h := (0.91 if use_wood else 1.62) * sc
	var w := (1.02 if use_wood else 1.68) * sc
	add_prop(parent, glb, base_pos, yaw, Vector3.ONE * sc, colliders, Vector3(w, h, w), cover_out)
	if use_wood and penetrable is Array and not colliders.is_empty():
		penetrable.append(colliders[colliders.size() - 1])
	if double_stack:
		add_prop(parent, glb, base_pos + Vector3(0.0, h - 0.02, 0.0), yaw + 0.14, Vector3.ONE * (sc * 0.90), colliders, Vector3(w * 0.90, h * 0.90, w * 0.90), cover_out)
		if use_wood and penetrable is Array and not colliders.is_empty():
			penetrable.append(colliders[colliders.size() - 1])


static func add_barrier(parent: Node3D, base_pos: Vector3, yaw: float, colliders: Array[AABB], cover_out: Array[Node3D]) -> void:
	add_prop(parent, BARRIER_GLB, base_pos, yaw, Vector3.ONE, colliders, Vector3(2.50, 1.15, 0.84), cover_out)


static func add_site_paint(parent: Node3D, site_xz: Vector2, floor_y: float, r: float, letter: String, paint_mat: Material, _trim_mat: Material, sign_pos: Vector3, sign_yaw := 0.0) -> void:
	## Matte stenciled chalk/spray-paint corner L-brackets + dashed boundary markers (ZERO glowing neon plastic floor bars!)
	var fy := floor_y + 0.016
	var chalk_mat: Material = paint_mat
	if paint_mat is StandardMaterial3D:
		var ck := "matte_chalk_" + letter + "_" + (paint_mat as StandardMaterial3D).albedo_color.to_html(false)
		if not _mats.has(ck):
			var cm := StandardMaterial3D.new()
			cm.albedo_color = (paint_mat as StandardMaterial3D).albedo_color.lerp(Color(0.76, 0.72, 0.66), 0.18)
			cm.roughness = 0.95
			cm.metallic = 0.0
			cm.emission_enabled = false
			_mats[ck] = cm
		chalk_mat = _mats[ck]
	var arm_l := minf(2.1, r * 0.42)
	var stripe_w := 0.24
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			var cx := site_xz.x + float(sx) * r
			var cz := site_xz.y + float(sz) * r
			add_box(parent, Vector3(cx - float(sx) * arm_l * 0.5, fy, cz), Vector3(arm_l, 0.012, stripe_w), chalk_mat, null, true)
			add_box(parent, Vector3(cx, fy, cz - float(sz) * arm_l * 0.5), Vector3(stripe_w, 0.012, arm_l), chalk_mat, null, true)
	# Subtle dashed weathered chalk ticks along mid-edges
	for side in [-1.0, 1.0]:
		for off in [-0.36, 0.0, 0.36]:
			var d_span := r * 0.24
			add_box(parent, Vector3(site_xz.x + float(off) * r, fy, site_xz.y + float(side) * r), Vector3(d_span, 0.010, 0.16), chalk_mat, null, true)
			add_box(parent, Vector3(site_xz.x + float(side) * r, fy, site_xz.y + float(off) * r), Vector3(0.16, 0.010, d_span), chalk_mat, null, true)
	# Weathered concrete/stone stenciled site wall plaque with matte sprayed A/B callout
	var g := Node3D.new(); g.position = sign_pos; g.rotation.y = sign_yaw; parent.add_child(g)
	var plaque_m := std_mat("site_plaque_stone", Color(0.30, 0.28, 0.26), 0.92, 0.02)
	var border_m := std_mat("site_plaque_border", Color(0.20, 0.19, 0.18), 0.88, 0.08)
	add_box(g, Vector3.ZERO, Vector3(2.38, 1.98, 0.06), border_m, null, true)
	add_box(g, Vector3(0.0, 0.0, 0.03), Vector3(2.22, 1.82, 0.04), plaque_m, null, true)
	var lg := Node3D.new(); lg.position = Vector3(0.0, 0.0, 0.065); g.add_child(lg)
	if letter == "A":
		var l1 := add_box(lg, Vector3(-0.32, 0.0, 0.0), Vector3(0.22, 1.35, 0.03), chalk_mat, null, true); l1.rotation.z = -0.26
		var l2 := add_box(lg, Vector3( 0.32, 0.0, 0.0), Vector3(0.22, 1.35, 0.03), chalk_mat, null, true); l2.rotation.z = 0.26
		add_box(lg, Vector3(0.0, -0.16, 0.0), Vector3(0.68, 0.20, 0.03), chalk_mat, null, true)
	else:
		add_box(lg, Vector3(-0.38, 0.0, 0.0), Vector3(0.22, 1.35, 0.03), chalk_mat, null, true)
		add_box(lg, Vector3( 0.04, 0.58, 0.0), Vector3(0.78, 0.20, 0.03), chalk_mat, null, true)
		add_box(lg, Vector3( 0.02, 0.02, 0.0), Vector3(0.74, 0.20, 0.03), chalk_mat, null, true)
		add_box(lg, Vector3( 0.04,-0.58, 0.0), Vector3(0.78, 0.20, 0.03), chalk_mat, null, true)
		add_box(lg, Vector3( 0.38, 0.30, 0.0), Vector3(0.20, 0.52, 0.03), chalk_mat, null, true)
		add_box(lg, Vector3( 0.40,-0.28, 0.0), Vector3(0.20, 0.54, 0.03), chalk_mat, null, true)


static func add_overhead_cable(parent: Node3D, a: Vector3, b: Vector3, mat: Material) -> void:
	var mid := a.lerp(b, 0.5) - Vector3.UP * 0.45
	for seg in [[a, mid], [mid, b]]:
		var p0: Vector3 = seg[0]; var p1: Vector3 = seg[1]
		var ln := p0.distance_to(p1)
		if ln < 0.2: continue
		var mi := add_box(parent, p0.lerp(p1, 0.5), Vector3(0.035, 0.035, ln), mat, null)
		mi.basis = Basis.looking_at((p1 - p0).normalized(), Vector3.UP)


static func add_shade_cloth(parent: Node3D, center: Vector3, size_xz: Vector2, rot_y: float, _mat: Material, mat_pole: Material = null, ground_y := 0.0) -> void:
	## Authentic weathered cedar-beam timber pergola with warm sun-bleached linen canopy (ZERO neon plastic debug planks!)
	var g := Node3D.new(); g.position = center; g.rotation.y = rot_y; parent.add_child(g)
	var pm := mat_pole if mat_pole != null else std_mat("canopy_timber", Color(0.36, 0.25, 0.16), 0.86, 0.03)
	var linen := std_mat("pergola_linen_muted", Color(0.76, 0.70, 0.60), 0.94, 0.01)
	var hx := size_xz.x * 0.5; var hz := size_xz.y * 0.5
	var post_h := maxf(2.0, center.y - ground_y)
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			add_box(g, Vector3(float(sx) * hx, -post_h * 0.5, float(sz) * hz), Vector3(0.24, post_h, 0.24), pm, null)
		add_box(g, Vector3(float(sx) * hx, 0.08, 0.0), Vector3(0.22, 0.24, size_xz.y + 0.35), pm, null)
	var n_rafters := clampi(int(size_xz.x / 1.8), 4, 12)
	for ri in n_rafters:
		var rx := (float(ri) / float(maxi(1, n_rafters - 1)) - 0.5) * (size_xz.x - 0.2)
		add_box(g, Vector3(rx, 0.12, 0.0), Vector3(0.12, 0.16, size_xz.y + 0.24), pm, null, true)
	for sz in [-1.0, 1.0]:
		add_box(g, Vector3(0.0, 0.08, float(sz) * hz), Vector3(size_xz.x + 0.30, 0.18, 0.18), pm, null)
	add_box(g, Vector3(0.0, 0.21, 0.0), Vector3(size_xz.x - 0.40, 0.04, size_xz.y * 0.76), linen, null, true)


static func add_landscape_surround(parent: Node3D, is_tuscan: bool, mat_ground: Material) -> void:
	## Dramatic outer horizon with sculpted hills, real Blender desert mesas / coastal cliffs & dense tree groves!
	# Hills sit outside the 60m playable arena (r >= 70m at ground height so they never poke through A Pit / plazas).
	# 6-point compass ring gives a continuous Tuscan hillside horizon; blue bounce lighting keeps them atmospheric.
	var hills := [
		[Vector3(-96.0, -3.5, -52.0), Vector3(54.0, 18.0, 48.0)],
		[Vector3( 98.0, -3.5, -48.0), Vector3(58.0, 22.0, 52.0)],
		[Vector3(-92.0, -3.5,  54.0), Vector3(50.0, 16.0, 46.0)],
		[Vector3( 94.0, -3.5,  56.0), Vector3(52.0, 17.0, 48.0)],
		[Vector3(  0.0, -3.5, -102.0), Vector3(110.0, 24.0, 44.0)],
		[Vector3(  0.0, -3.5,  102.0), Vector3(104.0, 18.0, 44.0)],
	]
	var is_gles3_sur := RenderingServer.get_current_rendering_method() == "gl_compatibility"
	var sur_props: Array[Node3D] = []
	for h in hills:
		var sm := SphereMesh.new(); sm.radius = 0.5; sm.height = 1.0; sm.radial_segments = 16; sm.rings = 8
		var mi := MeshInstance3D.new(); mi.mesh = sm; mi.material_override = mat_ground
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.position = h[0]; mi.scale = h[1]; parent.add_child(mi)
	if is_tuscan:
		for tp in [
			[Vector3(-72.0, -2.0, -18.0), 3.6, 8.6], [Vector3(-68.0, -2.0, -26.0), 3.2, 7.6],
			[Vector3(-74.0, -2.0,  22.0), 3.8, 8.8], [Vector3( 72.0, -2.0, -16.0), 3.6, 8.6],
			[Vector3( 74.0, -2.0,  24.0), 3.4, 7.8], [Vector3( 36.0, -2.0, -72.0), 3.6, 8.4],
			[Vector3(-34.0, -2.0, -74.0), 3.4, 7.8], [Vector3(-12.0, -2.0,  72.0), 3.6, 8.2],
			[Vector3( 24.0, -2.0,  74.0), 3.4, 7.6], [Vector3(-58.0, -2.0, -68.0), 3.8, 9.2],
			[Vector3( 58.0, -2.0, -68.0), 3.8, 9.0], [Vector3(-66.0, -2.0,  64.0), 3.6, 8.4],
		]:
			sur_props.append(add_prop(parent, CYPRESS_GLB, tp[0], float(tp[1]), Vector3(float(tp[1]), float(tp[2]), float(tp[1]))))
		sur_props.append(add_prop(parent, CLIFF_GLB, Vector3(-118.0, -4.0, -84.0), 0.4, Vector3.ONE * 1.4))
		sur_props.append(add_prop(parent, CLIFF_GLB, Vector3( 118.0, -4.0, -86.0), 2.3, Vector3.ONE * 1.5))
	else:
		# Iconic Dust2/Mirage sunlit sandstone canyon mesa arches & crags along distant skyline!
		sur_props.append(add_prop(parent, MESA_GLB, Vector3( 112.0, 2.0, -88.0), 0.65, Vector3.ONE * 1.45))
		sur_props.append(add_prop(parent, MESA_GLB, Vector3(-118.0, 1.0, -82.0), -0.55, Vector3.ONE * 1.35))
		for rp in [
			[Vector3(-72.0, -2.4, -44.0), 0.4, 7.8], [Vector3( 74.0, -2.4, -38.0), 1.8, 8.4],
			[Vector3(-70.0, -2.4,  46.0), 2.5, 7.2], [Vector3( 72.0, -2.4,  48.0), 1.1, 7.6],
		]:
			sur_props.append(add_prop(parent, BOULDER_GLB, rp[0], float(rp[1]), Vector3.ONE * float(rp[2])))
	if is_gles3_sur:
		for sp_n in sur_props:
			for c_mi in sp_n.find_children("*", "MeshInstance3D", true, false):
				(c_mi as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


static func add_interior_lamp(parent: Node3D, ceiling_pos: Vector3, light_col: Color, energy := 1.6, rng_m := 13.0) -> void:
	## Ceiling-anchored bronze lantern fixture WITH flush ceiling rose, solid vertical stem & wide conical shade (zero floating bulbs!)
	var bronze := std_mat("lamp_bronze", Color(0.20, 0.17, 0.14), 0.44, 0.70)
	var bulb_m := std_mat("interior_bulb_" + light_col.to_html(false), light_col, 0.20, 0.0, light_col, 2.4)
	add_box(parent, ceiling_pos + Vector3(0.0, 0.12, 0.0), Vector3(0.36, 0.12, 0.36), bronze, null, true)
	add_box(parent, ceiling_pos + Vector3(0.0, -0.06, 0.0), Vector3(0.10, 0.36, 0.10), bronze, null, true)
	add_box(parent, ceiling_pos + Vector3(0.0, -0.24, 0.0), Vector3(0.46, 0.10, 0.46), bronze, null, true)
	add_box(parent, ceiling_pos + Vector3(0.0, -0.34, 0.0), Vector3(0.24, 0.18, 0.24), bulb_m, null, true)
	var ol := OmniLight3D.new()
	ol.position = ceiling_pos + Vector3(0.0, -1.25, 0.0)
	ol.light_color = light_col; ol.light_energy = energy; ol.omni_range = rng_m
	ol.shadow_enabled = false; ol.distance_fade_enabled = true; ol.distance_fade_begin = 24.0; ol.distance_fade_length = 12.0
	parent.add_child(ol)


static func build_astar(named: Dictionary, edges: Array, wp_y: Dictionary = {}, one_way_edges: Array = [], no_bomb_snap: Array = []) -> Dictionary:
	## Builds BOTH AStar3D (true 3D elevation + one-way balcony drops!) and AStar2D (for test compatibility).
	var astar := AStar2D.new()
	var astar3d := AStar3D.new()
	var ids := {}
	var waypoints: Array[Vector2] = []
	var bomb_excluded: Array[int] = []
	var idx := 0
	for k in named.keys():
		var pt: Vector2 = named[k]
		var py: float = float(wp_y.get(k, 0.0))
		astar.add_point(idx, pt)
		astar3d.add_point(idx, Vector3(pt.x, py, pt.y))
		ids[k] = idx
		waypoints.append(pt)
		if k in no_bomb_snap:
			bomb_excluded.append(idx)
		idx += 1
	for e in edges:
		var a := int(ids[e[0]]); var b := int(ids[e[1]])
		astar.connect_points(a, b, true)
		astar3d.connect_points(a, b, true)
	for oe in one_way_edges:
		var a := int(ids[oe[0]]); var b := int(ids[oe[1]])
		astar3d.connect_points(a, b, false) # One-way drop-down (e.g. Palace/Apts balcony -> Bombsite)!
	return {"astar": astar, "astar3d": astar3d, "waypoints": waypoints, "named_wps": ids, "no_bomb_snap": bomb_excluded}


static func batch_static_boxes(root: Node3D) -> int:
	## Merges every static BoxMesh descendant into one ArrayMesh per (material, cast_shadow).
	## Classic maps build ~3,500 BoxMesh nodes; batching collapses them into ~40 draw calls with
	## identical world-space geometry/normals (de_skyport opts out via its builder so the golden baseline stays byte-identical).
	if root == null or root.is_queued_for_deletion():
		return 0
	var root_inv := Transform3D.IDENTITY
	if root.is_inside_tree():
		root_inv = root.global_transform.affine_inverse()
	elif not root.transform.is_equal_approx(Transform3D.IDENTITY):
		root_inv = root.transform.affine_inverse()
	var groups: Dictionary = {}
	var occluders: Array[Dictionary] = []
	var stack: Array[Node] = []
	for ch in root.get_children():
		if ch is Node3D:
			stack.append(ch)
	var merged := 0
	while not stack.is_empty():
		var node: Node = stack.pop_back()
		if node.is_queued_for_deletion():
			continue
		var mi := node as MeshInstance3D
		if mi != null and mi.mesh is BoxMesh and mi.material_override != null:
			var xf := Transform3D.IDENTITY
			if mi.is_inside_tree():
				xf = root_inv * mi.global_transform
			else:
				var chain := Transform3D.IDENTITY
				var p: Node = mi
				while p != null and p != root:
					if p is Node3D:
						chain = (p as Node3D).transform * chain
					p = p.get_parent()
				xf = chain
			var vis := mi.is_visible_in_tree() if mi.is_inside_tree() else mi.visible
			# Spatial 4-quadrant chunking so frustum culling skips off-screen map halves!
			var qx := 0 if xf.origin.x < 0.0 else 1
			var qz := 0 if xf.origin.z < 0.0 else 1
			var mat_id := mi.material_override.get_instance_id()
			var skey := "%d:%d:%d:%d:%d" % [1 if vis else 0, qx, qz, mat_id, int(mi.cast_shadow)]
			var grp: Dictionary = groups.get(skey, {})
			if grp.is_empty():
				var st := SurfaceTool.new()
				st.begin(Mesh.PRIMITIVE_TRIANGLES)
				grp = {"mat": mi.material_override, "shadow": mi.cast_shadow, "vis": vis, "st": st, "n": 0}
				groups[skey] = grp
			(grp.st as SurfaceTool).append_from(mi.mesh, 0, xf)
			grp.n = int(grp.n) + 1
			merged += 1
			# Register large opaque architectural walls as hardware BoxOccluder3D for true occlusion culling!
			var bsz: Vector3 = (mi.mesh as BoxMesh).size
			var eff_sz := Vector3(bsz.x * xf.basis.x.length(), bsz.y * xf.basis.y.length(), bsz.z * xf.basis.z.length())
			if vis and eff_sz.y >= 2.6 and (eff_sz.x >= 4.2 or eff_sz.z >= 4.2) and occluders.size() < 48:
				occluders.append({"xf": Transform3D(xf.basis.orthonormalized(), xf.origin), "size": eff_sz * 0.96})
			var par := mi.get_parent()
			if par != null:
				par.remove_child(mi)
			mi.queue_free()
			continue
		for ch in node.get_children():
			if ch is Node3D:
				stack.append(ch)
	if merged == 0:
		return 0
	var batched := Node3D.new()
	batched.name = "StaticBatched"
	root.add_child(batched)
	for k in groups:
		var grp: Dictionary = groups[k]
		var mesh: ArrayMesh = (grp.st as SurfaceTool).commit()
		if mesh == null or mesh.get_surface_count() == 0:
			continue
		var bmi := MeshInstance3D.new()
		bmi.name = "Batch_%s" % str(grp.mat.resource_name if grp.mat != null else "")
		bmi.mesh = mesh
		bmi.material_override = grp.mat
		bmi.cast_shadow = grp.shadow
		bmi.visible = grp.vis
		batched.add_child(bmi)
	for occ in occluders:
		var oi := OccluderInstance3D.new()
		var bocc := BoxOccluder3D.new()
		bocc.size = occ.size
		oi.occluder = bocc
		oi.transform = occ.xf
		batched.add_child(oi)
	if RenderingServer.get_current_rendering_method() == "gl_compatibility":
		optimize_mobile_gles3(root)
	return merged


static func optimize_mobile_gles3(root: Node3D) -> void:
	## Android GLES3 pass: disables shadow casting on minor decorative props, distance-culls
	## small clutter behind walls, and distance-fades indoor OmniLight3Ds to slash mobile GPU load.
	if root == null or root.is_queued_for_deletion():
		return
	for n in root.find_children("*", "", true, false):
		if n is OmniLight3D:
			var ol := n as OmniLight3D
			ol.distance_fade_enabled = true
			ol.distance_fade_begin = 14.0
			ol.distance_fade_length = 8.0
		elif n is MeshInstance3D:
			var mi := n as MeshInstance3D
			var par := mi.get_parent()
			if par != null and par.name == "StaticBatched":
				continue
			if mi.mesh == null:
				continue
			var sz_len := mi.get_aabb().size.length()
			var max_sc := maxf(absf(mi.scale.x), maxf(absf(mi.scale.y), absf(mi.scale.z)))
			var eff_len := sz_len * max_sc
			if eff_len < 3.8:
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			if eff_len < 2.8 and mi.visibility_range_end <= 0.0:
				mi.visibility_range_end = 56.0
