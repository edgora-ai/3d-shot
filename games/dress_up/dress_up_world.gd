class_name DressUpWorld
extends Node3D

## Layer 3 Starlight Pastel Meadow & Jump Playground
## Uses Layer 1 CoreGroundingPlacer (8-point slope grounding + exclusion zones)
## and shared Layer 2/assets nature & wildlife models.

const PODIUM_SCENE := preload("res://assets/dress_up/world/stage_podium.glb")
const TRAMPOLINE_SCENE := preload("res://assets/dress_up/world/flower_trampoline.glb")
const ARCH_SCENE := preload("res://assets/dress_up/world/garden_arch.glb")
const STAR_SCENE := preload("res://assets/dress_up/world/star_collectible.glb")
const BLOSSOM_SCENE := preload("res://assets/nature/blossom_tree.glb")
const MAPLE_SCENE := preload("res://assets/nature/maple_tree.glb")
const CLOVER_SCENE := preload("res://assets/dress_up/world/meadow_clover.glb")
const BUTTERFLY_SCENE := preload("res://assets/dress_up/world/meadow_butterfly.glb")
const PASTEL_BIRD_SCENE := preload("res://assets/dress_up/world/pastel_bird.glb")
const BUNNY_SCENE := preload("res://assets/dress_up/world/meadow_bunny.glb")
const CLOUD_SCENE := preload("res://assets/dress_up/world/sky_cloud.glb")

const PLAY_BOUNDS_R := 56.0
const STAGE_RADIUS := 1.75
const STAGE_TOP_Y := 0.24

static var _shared_mats := {}
static var _tex_cache := {}

var sky_mood := 0 # 0=sunny_meadow, 1=peach_sunset, 2=starry_pastel
var _env: Environment = null
var _sky_mat: ProceduralSkyMaterial = null
var _sun: DirectionalLight3D = null
var _fill: DirectionalLight3D = null
var _head_light: OmniLight3D = null

var podium_node: Node3D = null
var trampolines: Array[Dictionary] = []
var platforms: Array[Dictionary] = [] # {"center": Vector3, "radius": float, "top_y": float}
var stars: Array[Dictionary] = []     # {"node": Node3D, "pos": Vector3, "collected": bool}
var deers: Array[Dictionary] = []     # Fluttering pastel meadow butterflies orbiting flowers
var bunnies: Array[Dictionary] = []   # Friendly hopping meadow bunny companions
var birds: Array[Dictionary] = []
var obstacles: Array[Dictionary] = [] # {"xz": Vector2, "r": float, "top_y": float}
var _fx_particles: Array[Dictionary] = []
var _fx_root: Node3D = null
var _sparkle_mesh: SphereMesh = null
var _sparkle_pool: Array[MeshInstance3D] = []
var _petals: Array[Dictionary] = []
var _petal_mm: MultiMesh = null
var _clouds: Array[Dictionary] = []
var _balloons: Array[Dictionary] = []
var _pinwheels: Array[Dictionary] = []
var _stage_halo: MeshInstance3D = null
var _spotlights: Array[MeshInstance3D] = []
var _spotlight_mats: Array[StandardMaterial3D] = []
var _concert_fx := false
var _concert_showtime := false
var _concert_center := Vector3.ZERO
var _clock := 0.0
var _exclusion_zones: Array[Dictionary] = []


static func clear_caches() -> void:
	_shared_mats.clear()
	_tex_cache.clear()


static func build_soft_shadow_material() -> StandardMaterial3D:
	var is_compat := RenderingServer.get_current_rendering_method() == "gl_compatibility"
	var key := "soft_shadow_mat_gl" if is_compat else "soft_shadow_mat"
	if _shared_mats.has(key):
		return _shared_mats[key] as StandardMaterial3D
	var img_key := "soft_shadow_tex"
	var tex: ImageTexture = _tex_cache.get(img_key, null)
	if tex == null:
		var sz := 64
		var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
		var half := (sz - 1) * 0.5
		for y in sz:
			for x in sz:
				var dx := (float(x) - half) / half
				var dy := (float(y) - half) / half
				var r := sqrt(dx * dx + dy * dy)
				var edge := clampf(1.0 - smoothstep(0.55, 0.98, r), 0.0, 1.0)
				var a := exp(-r * r * 4.4) * edge * 0.48
				img.set_pixel(x, y, Color(0.24, 0.14, 0.34, a))
		tex = ImageTexture.create_from_image(img)
		_tex_cache[img_key] = tex
	var sh_mat := StandardMaterial3D.new()
	sh_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sh_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sh_mat.albedo_texture = tex
	sh_mat.albedo_color = Color(1.0, 1.0, 1.0, 1.0)
	sh_mat.render_priority = 2
	_shared_mats[key] = sh_mat
	return sh_mat


func _exit_tree() -> void:
	clear_caches()


static func _get_mat(key: String, col: Color, rough := 0.65, emit_e := 0.0) -> StandardMaterial3D:
	var is_compat := RenderingServer.get_current_rendering_method() == "gl_compatibility"
	var mkey := key + ("_gl" if is_compat else "")
	if _shared_mats.has(mkey):
		return _shared_mats[mkey] as StandardMaterial3D
	var m := StandardMaterial3D.new()
	m.albedo_color = col.darkened(0.08) if (is_compat and col.get_luminance() > 0.72) else col
	m.roughness = maxf(rough, 0.50) if is_compat else rough
	if emit_e > 0.0:
		m.emission_enabled = true
		m.emission = m.albedo_color
		m.emission_energy_multiplier = emit_e * (0.45 if is_compat else 1.0)
	_shared_mats[mkey] = m
	return m


func height_at(x: float, z: float) -> float:
	var r := sqrt(x * x + z * z)
	if r <= 8.5:
		return 0.0
	var blend := smoothstep(8.5, 22.0, r)
	var wave := sin(x * 0.085) * cos(z * 0.085) * 1.45 + sin((x + z) * 0.05) * 0.65
	var rim := smoothstep(42.0, 64.0, r) * 3.8
	return (wave + rim) * blend


func slope_at(x: float, z: float) -> Vector3:
	var eps := 0.35
	var hx0 := height_at(x - eps, z)
	var hx1 := height_at(x + eps, z)
	var hz0 := height_at(x, z - eps)
	var hz1 := height_at(x, z + eps)
	return Vector3(hx0 - hx1, 2.0 * eps, hz0 - hz1).normalized()


func floor_height_at(xz: Vector2, cur_y: float) -> float:
	var y := height_at(xz.x, xz.y)
	var r := xz.length()
	if r <= 1.44 and cur_y >= STAGE_TOP_Y - 0.35:
		y = maxf(y, STAGE_TOP_Y)
	elif r <= 1.78 and cur_y >= 0.02:
		y = maxf(y, 0.12)
	for tr in trampolines:
		var tc: Vector3 = tr["center"]
		if xz.distance_to(Vector2(tc.x, tc.z)) <= 1.25 and cur_y >= tc.y - 0.35:
			y = maxf(y, tc.y)
	for pl in platforms:
		var pc: Vector3 = pl["center"]
		var pr: float = float(pl["radius"])
		var pt: float = float(pl["top_y"])
		if xz.distance_to(Vector2(pc.x, pc.z)) <= pr and cur_y >= pt - 0.35:
			y = maxf(y, pt)
	return y


func build() -> void:
	_build_sky_and_lights()
	_build_meadow_terrain()
	_build_plaza_and_platforms()
	_build_nature_and_wildlife()
	_build_collectible_stars()


func _build_concert_spotlights() -> void:
	_spotlights.clear()
	_spotlight_mats.clear()
	var cone := CylinderMesh.new()
	cone.top_radius = 0.04
	cone.bottom_radius = 0.42
	cone.height = 2.6
	cone.radial_segments = 16
	for i in 2:
		var mi := MeshInstance3D.new()
		mi.mesh = cone
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.visible = false
		var sm := StandardMaterial3D.new()
		sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		sm.cull_mode = BaseMaterial3D.CULL_DISABLED
		sm.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
		sm.albedo_color = Color(1.0, 0.68, 0.88, 0.07)
		sm.emission_enabled = true
		sm.emission = Color("ff9ed6")
		sm.emission_energy_multiplier = 0.42
		mi.material_override = sm
		add_child(mi)
		_spotlights.append(mi)
		_spotlight_mats.append(sm)


func set_concert_fx(on: bool, showtime := false, center := Vector3.ZERO) -> void:
	_concert_fx = on
	_concert_showtime = on and showtime
	_concert_center = center
	for sp in _spotlights:
		if is_instance_valid(sp):
			sp.visible = on
	_fx_root = Node3D.new()
	_fx_root.name = "DressUpSparkles"
	add_child(_fx_root)
	apply_sky_mood(sky_mood)


func _build_sky_and_lights() -> void:
	_sky_mat = ProceduralSkyMaterial.new()
	var sky := Sky.new()
	sky.sky_material = _sky_mat

	var is_compat := RenderingServer.get_current_rendering_method() == "gl_compatibility"
	_sky_mat.sky_energy_multiplier = 0.94 if is_compat else 1.0
	_sky_mat.ground_energy_multiplier = 0.88 if is_compat else 1.0
	_env = Environment.new()
	_env.background_mode = Environment.BG_SKY
	_env.sky = sky
	_env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	_env.ambient_light_energy = 0.28 if is_compat else 0.26
	_env.tonemap_mode = Environment.TONE_MAPPER_ACES
	_env.tonemap_exposure = 0.80 if is_compat else 0.88
	_env.tonemap_white = 5.6 if is_compat else 4.8
	_env.glow_enabled = false
	_env.fog_enabled = not is_compat
	_env.fog_mode = Environment.FOG_MODE_DEPTH
	_env.fog_light_color = Color("ffeaf5")
	_env.fog_light_energy = 0.90
	_env.fog_depth_begin = 22.0
	_env.fog_depth_end = 82.0
	_env.fog_density = 0.011
	_env.fog_sky_affect = 0.0

	var we := WorldEnvironment.new()
	we.environment = _env
	add_child(we)

	_sun = DirectionalLight3D.new()
	_sun.shadow_enabled = true
	_sun.directional_shadow_max_distance = 28.0 if is_compat else 75.0
	_sun.shadow_bias = 0.04
	_sun.shadow_opacity = 0.28 if is_compat else 0.38
	_sun.rotation_degrees = Vector3(-46.0, -32.0, 0.0)
	add_child(_sun)

	if not is_compat:
		_fill = DirectionalLight3D.new()
		_fill.light_energy = 0.28
		_fill.rotation_degrees = Vector3(14.0, 145.0, 0.0)
		add_child(_fill)

		var rim := OmniLight3D.new()
		rim.name = "BoutiqueStageRim"
		rim.light_color = Color("ffd8f2")
		rim.light_energy = 0.24
		rim.omni_range = 7.5
		rim.distance_fade_enabled = true
		rim.distance_fade_begin = 16.0
		rim.position = Vector3(0.0, 2.35, -1.8)
		add_child(rim)

		_head_light = OmniLight3D.new()
		_head_light.name = "HeroEyeCatchlight"
		_head_light.light_color = Color("fff7fa")
		_head_light.light_energy = 0.12
		_head_light.omni_range = 3.8
		_head_light.distance_fade_enabled = true
		_head_light.distance_fade_begin = 14.0
		_head_light.position = Vector3(0.0, 1.48, 1.15)
		add_child(_head_light)

	# Soft dreamy pastel rainbow arch high in the far north horizon + fluffy sky clouds!
	var rainbow_cols := [Color("ff9ec4"), Color("ffd480"), Color("fff29c"), Color("9ef0cc"), Color("9ed8ff")]
	for ri in rainbow_cols.size():
		var rb := MeshInstance3D.new()
		var tm := TorusMesh.new()
		tm.outer_radius = 28.0 + float(ri) * 0.72
		tm.inner_radius = 27.3 + float(ri) * 0.72
		tm.rings = 32
		tm.ring_segments = 8
		rb.mesh = tm
		var rm := StandardMaterial3D.new()
		rm.albedo_color = Color(rainbow_cols[ri].r, rainbow_cols[ri].g, rainbow_cols[ri].b, 0.36)
		rm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		rm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		rm.emission_enabled = true
		rm.emission = rainbow_cols[ri]
		rm.emission_energy_multiplier = 0.25
		rb.material_override = rm
		rb.rotation.x = PI * 0.5
		rb.position = Vector3(0.0, -4.0, -50.0)
		add_child(rb)

	_clouds.clear()
	for ci in 8:
		var cl := CLOUD_SCENE.instantiate() as Node3D
		var ca := -2.6 + float(ci) * 0.74
		var cd := 42.0 + float(ci % 3) * 8.0
		var cpos := Vector3(cos(ca) * cd, 12.5 + float(ci % 3) * 2.5, sin(ca) * cd - 10.0)
		cl.position = cpos
		cl.scale = Vector3.ONE * (2.6 + float(ci % 3) * 0.75)
		cl.rotation.y = float(ci) * 0.6
		add_child(cl)
		_clouds.append({"node": cl, "base": cpos, "phase": float(ci) * 0.9})


func apply_sky_mood(mood_idx: int) -> void:
	sky_mood = posmod(mood_idx, 3)
	if _sky_mat == null or _sun == null or _fill == null:
		return
	var compat_l := 0.44 if RenderingServer.get_current_rendering_method() == "gl_compatibility" else 1.0
	match sky_mood:
		0: # Sunny Pastel Meadow
			_sky_mat.sky_top_color = Color("5db8f5")
			_sky_mat.sky_horizon_color = Color("ffe6f0")
			_sky_mat.ground_bottom_color = Color("8cd8a8")
			_sky_mat.ground_horizon_color = Color("bfeccf")
			_sun.light_color = Color("fff4e4")
			_sun.light_energy = 0.68 * compat_l
			_sun.rotation_degrees = Vector3(-48.0, -30.0, 0.0)
			_fill.light_color = Color("ffd8ee")
			_fill.light_energy = 0.22 * compat_l
			_env.ambient_light_energy = 0.24 * compat_l
			_env.fog_light_color = Color("ffeaf5")
		1: # Peach Candy Sunset
			_sky_mat.sky_top_color = Color("8a72dc")
			_sky_mat.sky_horizon_color = Color("ff9eb8")
			_sky_mat.ground_bottom_color = Color("588266")
			_sky_mat.ground_horizon_color = Color("e8b2ac")
			_sun.light_color = Color("ffc89e")
			_sun.light_energy = 0.78 * compat_l
			_sun.rotation_degrees = Vector3(-26.0, -52.0, 0.0)
			_fill.light_color = Color("c4b2f8")
			_fill.light_energy = 0.28 * compat_l
			_env.ambient_light_energy = 0.30 * compat_l
			_env.fog_light_color = Color("ffc6dc")
		2: # Starry Pastel Twilight
			_sky_mat.sky_top_color = Color("3c3f84")
			_sky_mat.sky_horizon_color = Color("b58adc")
			_sky_mat.ground_bottom_color = Color("345662")
			_sky_mat.ground_horizon_color = Color("7c72b4")
			_sun.light_color = Color("f8e2ff")
			_sun.light_energy = 0.68 * compat_l
			_sun.rotation_degrees = Vector3(-42.0, 28.0, 0.0)
			_fill.light_color = Color("7edaff")
			_fill.light_energy = 0.30 * compat_l
			_env.ambient_light_energy = 0.34 * compat_l
			_env.fog_light_color = Color("a68ce0")


func _build_meadow_terrain() -> void:
	# Smooth vertex-colored rolling pastel meadow mesh (fast 1-draw-call!)
	var grid_n := 40
	var half := 72.0
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for iz in grid_n:
		for ix in grid_n:
			var pts := [Vector2(ix, iz), Vector2(ix + 1, iz), Vector2(ix + 1, iz + 1), Vector2(ix, iz + 1)]
			var vtx: Array[Vector3] = []
			var cols: Array[Color] = []
			for p: Vector2 in pts:
				var wx: float = (p.x / float(grid_n) * 2.0 - 1.0) * half
				var wz: float = (p.y / float(grid_n) * 2.0 - 1.0) * half
				var wy := height_at(wx, wz)
				vtx.append(Vector3(wx, wy, wz))
				var r := Vector2(wx, wz).length()
				var c := Color("43ac63")
				if r < 6.8:
					c = Color("efb4d2").lerp(Color("52bc71"), smoothstep(4.5, 6.8, r))
				elif absf(wx) < 2.3 and wz < 0.0 and wz > -36.0:
					c = Color("f2bed9") # Cute pastel petal walkway leading north!
				else:
					var patch := 0.5 + 0.5 * sin(wx * 0.16) * cos(wz * 0.14)
					c = Color("3b9f5b").lerp(Color("5ec47a"), patch)
				cols.append(c)
			for idx in [0, 1, 2, 0, 2, 3]:
				st.set_color(cols[idx])
				st.set_uv(Vector2(vtx[idx].x * 0.08, vtx[idx].z * 0.08))
				st.add_vertex(vtx[idx])
	st.generate_normals()
	st.index()
	var terrain_mi := MeshInstance3D.new()
	terrain_mi.name = "PastelMeadow"
	terrain_mi.mesh = st.commit()
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	mat.albedo_texture = _build_grass_texture()
	mat.uv1_scale = Vector3(1.8, 1.8, 1.8)
	mat.roughness = 0.85
	terrain_mi.material_override = mat
	add_child(terrain_mi)


func _build_grass_texture() -> ImageTexture:
	if _tex_cache.has("grass"):
		return _tex_cache["grass"] as ImageTexture
	# Seamless multi-tone painterly watercolor meadow with clover tufts & micro blossoms
	var sz := 128
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var rng := RandomNumberGenerator.new()
	rng.seed = 20270505
	for y in sz:
		var v := (float(y) / float(sz)) * TAU
		for x in sz:
			var u := (float(x) / float(sz)) * TAU
			var mottling := sin(u * 2.0 + sin(v * 2.0)) * 0.5 + cos(v * 3.0 - u) * 0.5
			var grain := rng.randf_range(-0.025, 0.025)
			var tone := clampf(0.94 + mottling * 0.045 + grain, 0.86, 1.02)
			img.set_pixel(x, y, Color(tone * 0.96, tone, tone * 0.95, 1.0))
	for _i in 650:
		var bx := rng.randi_range(0, sz - 1)
		var by := rng.randi_range(0, sz - 1)
		var blade_c := Color(0.84, 0.94, 0.84, 1.0) if (_i % 3 != 0) else Color(1.0, 0.99, 0.93, 1.0)
		var dx := rng.randi_range(-1, 1)
		for dy in 3:
			var px := (bx + (dx if dy >= 1 else 0) + sz) % sz
			var py := (by + dy) % sz
			img.set_pixel(px, py, img.get_pixel(px, py).lerp(blade_c, 0.58))
	var blossom_cols := [Color("ffd9ea"), Color("fff3c4"), Color("e2ecff")]
	for fi in 36:
		var fx := rng.randi_range(2, sz - 3)
		var fy := rng.randi_range(2, sz - 3)
		var bc: Color = blossom_cols[fi % blossom_cols.size()]
		for ox in [-1, 0, 1]:
			for oy in [-1, 0, 1]:
				if abs(ox) + abs(oy) <= 1:
					img.set_pixel((fx + ox) % sz, (fy + oy) % sz, bc)
	var tex := ImageTexture.create_from_image(img)
	_tex_cache["grass"] = tex
	return tex


func _build_stage_medallion_texture() -> ImageTexture:
	if _tex_cache.has("stage_medallion"):
		return _tex_cache["stage_medallion"] as ImageTexture
	var sz := 160
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var half := (sz - 1) * 0.5
	var c_satin := Color("fff8fc")
	var c_blush := Color("ffdcec")
	var c_lavender := Color("ede0ff")
	var c_gold := Color("f0c264")
	var c_rose_gold := Color("e89cb8")
	for y in sz:
		for x in sz:
			var dx := (float(x) - half) / half
			var dy := (float(y) - half) / half
			var r := sqrt(dx * dx + dy * dy)
			if r > 0.99:
				img.set_pixel(x, y, Color(1.0, 1.0, 1.0, 0.0))
				continue
			var ang := atan2(dy, dx)
			var sun_rays := 0.5 + 0.5 * cos(ang * 16.0)
			var doily := 0.5 + 0.5 * cos(ang * 24.0)
			var col := c_satin.lerp(c_blush, 0.28 + 0.22 * sun_rays * smoothstep(0.18, 0.72, r))
			if r > 0.68 and r < 0.88:
				var lace_r := 0.82 + 0.035 * doily
				var band := exp(-pow((r - lace_r) * 32.0, 2.0))
				col = col.lerp(c_lavender, 0.42).lerp(Color.WHITE, band * 0.65)
			# Concentric rose-gold & champagne filigree rings
			for ring_r in [0.28, 0.56, 0.70, 0.90]:
				var d_ring := absf(r - float(ring_r))
				if d_ring < 0.013:
					var w := 1.0 - d_ring / 0.013
					col = col.lerp(c_gold if ring_r > 0.5 else c_rose_gold, w * 0.88)
			# 8-pointed celestial compass star in center
			var star_r := 0.23 - 0.11 * absf(sin(ang * 4.0))
			if r < star_r:
				col = col.lerp(c_gold.lightened(0.25), clampf(1.0 - r / maxf(star_r, 0.02), 0.18, 0.65))
			# Scalloped pearl ring gems around edge
			var pearl_a := fmod(ang + PI, TAU / 12.0) - (PI / 12.0)
			var pd := Vector2(r - 0.79, pearl_a * 0.79).length()
			if pd < 0.022:
				col = col.lerp(Color("ffe6a8"), 1.0 - pd / 0.022)
			var edge_a := clampf(1.0 - smoothstep(0.95, 0.99, r), 0.0, 1.0)
			img.set_pixel(x, y, Color(col.r, col.g, col.b, edge_a))
	var tex := ImageTexture.create_from_image(img)
	_tex_cache["stage_medallion"] = tex
	return tex


func _build_plaza_and_platforms() -> void:
	obstacles.clear()
	_exclusion_zones.clear()
	_exclusion_zones.append({"type": "circle", "center": Vector2.ZERO, "radius": 9.5})
	_exclusion_zones.append({"type": "segment", "a": Vector2(0.0, 0.0), "b": Vector2(0.0, -34.0), "half_width": 3.4})
	_exclusion_zones.append({"type": "circle", "center": Vector2(18.0, -14.0), "radius": 5.5})
	_exclusion_zones.append({"type": "circle", "center": Vector2(-18.0, -14.0), "radius": 5.5})

	# Central Carousel Wardrobe Stage + Starlight Filigree Medallion + Spinning Golden Halo!
	podium_node = PODIUM_SCENE.instantiate() as Node3D
	podium_node.position = Vector3.ZERO
	add_child(podium_node)
	var medallion := MeshInstance3D.new()
	medallion.name = "StageFiligreeMedallion"
	var med_mesh := PlaneMesh.new()
	med_mesh.size = Vector2(3.36, 3.36)
	medallion.mesh = med_mesh
	var med_mat := StandardMaterial3D.new()
	med_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	med_mat.albedo_texture = _build_stage_medallion_texture()
	med_mat.roughness = 0.30
	med_mat.metallic = 0.22
	med_mat.metallic_specular = 0.65
	med_mat.clearcoat_enabled = RenderingServer.get_current_rendering_method() != "gl_compatibility"
	med_mat.clearcoat = 0.42
	medallion.material_override = med_mat
	medallion.position = Vector3(0.0, STAGE_TOP_Y + 0.005, 0.0)
	add_child(medallion)
	_stage_halo = MeshInstance3D.new()
	var sh_m := TorusMesh.new()
	sh_m.outer_radius = 2.08
	sh_m.inner_radius = 1.98
	sh_m.rings = 36
	sh_m.ring_segments = 8
	_stage_halo.mesh = sh_m
	_stage_halo.material_override = _get_mat("stage_halo", Color("ffe082"), 0.25, 0.55)
	_stage_halo.position = Vector3(0.0, STAGE_TOP_Y + 0.02, 0.0)
	_stage_halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	medallion.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_stage_halo)
	_build_concert_spotlights()

	# 2 Floral Ribbon Arches framing the north garden walkway (register pillar collision!)
	for spec in [
		{"pos": Vector2(0.0, -7.8), "yaw": 0.0},
		{"pos": Vector2(0.0, -24.5), "yaw": 0.0},
	]:
		var xz: Vector2 = spec["pos"]
		var gy := CoreGroundingPlacer.grounded_y(func(x: float, z: float) -> float: return height_at(x, z), xz, 2.0, 0.05)
		var arch := ARCH_SCENE.instantiate() as Node3D
		arch.position = Vector3(xz.x, gy, xz.y)
		arch.rotation.y = float(spec["yaw"])
		add_child(arch)
		obstacles.append({"xz": xz + Vector2(-1.95, 0.0), "r": 0.62, "top_y": 99.0})
		obstacles.append({"xz": xz + Vector2(1.95, 0.0), "r": 0.62, "top_y": 99.0})

	# 4 Giant Flower Trampolines (with luminous golden bounce ring highlight!)
	trampolines.clear()
	for t_xz in [Vector2(-10.5, -11.0), Vector2(10.5, -11.0), Vector2(0.0, -32.0), Vector2(16.0, 8.0)]:
		var gy := height_at(t_xz.x, t_xz.y)
		for a_i in 4:
			var a := float(a_i) * (PI * 0.5)
			gy = maxf(gy, height_at(t_xz.x + cos(a) * 1.25, t_xz.y + sin(a) * 1.25))
		var tr := TRAMPOLINE_SCENE.instantiate() as Node3D
		tr.position = Vector3(t_xz.x, gy + 0.04, t_xz.y)
		var glow_ring := MeshInstance3D.new()
		var gr_m := TorusMesh.new()
		gr_m.outer_radius = 1.05
		gr_m.inner_radius = 0.92
		gr_m.rings = 24
		gr_m.ring_segments = 8
		glow_ring.mesh = gr_m
		var grm := StandardMaterial3D.new()
		grm.albedo_color = Color("ffe67a")
		grm.emission_enabled = true
		grm.emission = Color("ffd852")
		grm.emission_energy_multiplier = 0.75
		glow_ring.material_override = grm
		glow_ring.position = Vector3(0.0, 0.34, 0.0)
		tr.add_child(glow_ring)
		add_child(tr)
		_exclusion_zones.append({"type": "circle", "center": t_xz, "radius": 3.4})
		var sock := CoreSocketContract.find_socket(tr, "Socket_BounceCenter")
		var b_y := gy + (sock.position.y if sock != null else 0.42)
		trampolines.append({"node": tr, "center": Vector3(t_xz.x, b_y, t_xz.y), "base_y": gy, "squish": 0.0})

	# Kid-friendly Cream Cake Stepping Platforms arranged CLEAR of central pink avenue!
	platforms.clear()
	var step_specs := [
		{"pos": Vector3(-6.8, 1.10, -14.5), "r": 1.68, "col": Color("ffd4ea")},
		{"pos": Vector3(-9.2, 1.95, -18.0), "r": 1.62, "col": Color("d6eeff")},
		{"pos": Vector3(-6.8, 2.85, -21.8), "r": 1.80, "col": Color("fff0ba")},
		{"pos": Vector3(6.8, 1.10, -14.5), "r": 1.68, "col": Color("d8ffeb")},
		{"pos": Vector3(9.2, 1.95, -18.0), "r": 1.62, "col": Color("e6d8ff")},
		{"pos": Vector3(6.8, 2.85, -21.8), "r": 1.80, "col": Color("ffd8c4")},
		{"pos": Vector3(13.2, 1.35, 3.2), "r": 1.82, "col": Color("ffe4f2")},
	]
	for i in step_specs.size():
		var sp: Dictionary = step_specs[i]
		var cp: Vector3 = sp["pos"]
		var rad: float = float(sp["r"])
		var g_y := height_at(cp.x, cp.z) - 0.25
		var mi := MeshInstance3D.new()
		var cyl := CylinderMesh.new()
		cyl.top_radius = rad
		cyl.bottom_radius = rad * 0.86
		cyl.height = 0.36
		cyl.radial_segments = 24
		mi.mesh = cyl
		mi.position = cp - Vector3(0.0, 0.18, 0.0)
		mi.material_override = _get_mat("plat_%d" % i, sp["col"] as Color, 0.35)
		add_child(mi)
		# Whipped-cream top frosting pad + scalloped candy bounce rim
		var frost := MeshInstance3D.new()
		var fcyl := CylinderMesh.new()
		fcyl.top_radius = rad * 0.86
		fcyl.bottom_radius = rad * 0.90
		fcyl.height = 0.10
		fcyl.radial_segments = 24
		frost.mesh = fcyl
		frost.position = cp - Vector3(0.0, 0.02, 0.0)
		frost.material_override = _get_mat("plat_col", Color("fff8fc"), 0.32)
		add_child(frost)
		# Candy-striped strawberry cream pillar + golden frosting collar so cake stands look delicious!
		var col_h := maxf(0.5, (cp.y - 0.28) - g_y)
		var pillar := MeshInstance3D.new()
		var p_cyl := CylinderMesh.new()
		p_cyl.top_radius = 0.38
		p_cyl.bottom_radius = 0.48
		p_cyl.height = col_h
		p_cyl.radial_segments = 16
		pillar.mesh = p_cyl
		pillar.position = Vector3(cp.x, g_y + col_h * 0.5, cp.z)
		pillar.material_override = _get_mat("candy_pillar_%d" % (i % 2), Color("ffd8ea") if i % 2 == 0 else Color("fff2c4"), 0.42)
		add_child(pillar)
		var collar := MeshInstance3D.new()
		var c_tor := TorusMesh.new()
		c_tor.outer_radius = rad * 0.92
		c_tor.inner_radius = rad * 0.85
		c_tor.rings = 20
		c_tor.ring_segments = 8
		collar.mesh = c_tor
		collar.material_override = _get_mat("cake_rim", Color("ff94c2"), 0.36)
		collar.position = cp - Vector3(0.0, 0.06, 0.0)
		add_child(collar)
		_exclusion_zones.append({"type": "circle", "center": Vector2(cp.x, cp.z), "radius": rad + 6.4})
		obstacles.append({"xz": Vector2(cp.x, cp.z), "r": 0.65, "top_y": cp.y - 0.12})
		platforms.append({"center": cp, "radius": rad + 0.15, "top_y": cp.y})


func _build_nature_and_wildlife() -> void:
	var h_fn := func(x: float, z: float) -> float: return height_at(x, z)
	var rng := RandomNumberGenerator.new()
	rng.seed = 90210

	# Grounded Cherry Blossom & Autumn Pastel Trees using CoreGroundingPlacer! (Capped to 18 for mobile GPU budget!)
	var is_gles3 := RenderingServer.get_current_rendering_method() == "gl_compatibility"
	var tree_cap := 16 if is_gles3 else 20
	var placed := 0
	for _try in 95:
		if placed >= tree_cap:
			break
		var ang := rng.randf_range(0.0, TAU)
		var dist := rng.randf_range(11.5, 48.0)
		var xz := Vector2(cos(ang) * dist, sin(ang) * dist)
		if not CoreGroundingPlacer.is_footprint_clear(xz, 5.2, _exclusion_zones):
			continue
		var gy := CoreGroundingPlacer.grounded_y(h_fn, xz, 1.3, 0.10)
		var is_blossom := (placed % 4 != 3)
		var tree := (BLOSSOM_SCENE if is_blossom else MAPLE_SCENE).instantiate() as Node3D
		var sc := rng.randf_range(4.4, 5.8)
		tree.position = Vector3(xz.x, gy, xz.y)
		tree.rotation.y = rng.randf_range(0.0, TAU)
		tree.scale = Vector3.ONE * sc
		for mi_n in tree.find_children("*", "MeshInstance3D", true, false):
			var tmi := mi_n as MeshInstance3D
			if tmi != null and tmi.mesh != null:
				if is_gles3 or dist > 22.0:
					tmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				for si in tmi.mesh.get_surface_count():
					var sm := tmi.mesh.surface_get_material(si)
					var mn := String(sm.resource_name).to_lower() if sm != null else ""
					var is_bark := ("trunk" in mn or "bark" in mn or "wood" in mn)
					if not is_bark and sm is BaseMaterial3D:
						var ac := (sm as BaseMaterial3D).albedo_color
						is_bark = (ac.r * 0.3 + ac.g * 0.59 + ac.b * 0.11) < 0.32
					if is_bark:
						tmi.set_surface_override_material(si, _get_mat("warm_trunk", Color("8e5a42"), 0.80))
		add_child(tree)
		_exclusion_zones.append({"type": "circle", "center": xz, "radius": 3.4})
		obstacles.append({"xz": xz, "r": 0.65, "top_y": 99.0})
		placed += 1

	# Cheerful Clover & Daisy Patches (Daisy spheres batched into 1 MultiMeshInstance3D -> 22 draws -> 1 draw!)
	var foliage_placed := 0
	var flower_xfs: Array[Transform3D] = []
	var flower_cols: Array[Color] = []
	var fcols := [Color("ff9ac2"), Color("ffe485"), Color("c4a8ff"), Color("ffffff")]
	for i in 120:
		if foliage_placed >= 38:
			break
		var ang := rng.randf_range(0.0, TAU)
		var dist := rng.randf_range(7.2, 42.0)
		var xz := Vector2(cos(ang) * dist, sin(ang) * dist)
		if not CoreGroundingPlacer.is_footprint_clear(xz, 1.35, _exclusion_zones):
			continue
		var gy := CoreGroundingPlacer.grounded_y(h_fn, xz, 0.4, 0.05)
		if foliage_placed % 2 == 0:
			var f := CLOVER_SCENE.instantiate() as Node3D
			f.position = Vector3(xz.x, gy, xz.y)
			f.rotation.y = rng.randf_range(0.0, TAU)
			f.scale = Vector3.ONE * rng.randf_range(0.95, 1.40)
			for cmi in f.find_children("*", "MeshInstance3D", true, false):
				(cmi as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(f)
		else:
			flower_xfs.append(Transform3D(Basis.IDENTITY, Vector3(xz.x, gy + 0.08, xz.y)))
			flower_cols.append(fcols[foliage_placed % 4])
		foliage_placed += 1
	if not flower_xfs.is_empty():
		var fmmi := MultiMeshInstance3D.new()
		fmmi.name = "FlowerTuftsBatch"
		fmmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var fmm := MultiMesh.new()
		fmm.transform_format = MultiMesh.TRANSFORM_3D
		fmm.use_colors = true
		var fsph := SphereMesh.new()
		fsph.radius = 0.24; fsph.height = 0.16; fsph.radial_segments = 10; fsph.rings = 6
		fmm.mesh = fsph
		fmm.instance_count = flower_xfs.size()
		for fi in flower_xfs.size():
			fmm.set_instance_transform(fi, flower_xfs[fi])
			fmm.set_instance_color(fi, flower_cols[fi])
		var fmat := StandardMaterial3D.new()
		fmat.vertex_color_use_as_albedo = true
		fmat.roughness = 0.50
		fmmi.multimesh = fmm
		fmmi.material_override = fmat
		add_child(fmmi)

	# 2 Friendly Interactive Meadow Bunnies greeting kids near the floral arches!
	bunnies.clear()
	for b_idx in 2:
		var bx := -3.05 if b_idx == 0 else 3.05
		var bz := -9.6 if b_idx == 0 else -22.4
		var b_xz := Vector2(bx, bz)
		var b_gy := CoreGroundingPlacer.grounded_y(h_fn, b_xz, 0.4, 0.03)
		var bn := BUNNY_SCENE.instantiate() as Node3D
		bn.position = Vector3(bx, b_gy, bz)
		bn.rotation.y = 0.65 if b_idx == 0 else -0.65
		bn.scale = Vector3.ONE * 1.15
		for mi_n in bn.find_children("*", "MeshInstance3D", true, false):
			(mi_n as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(bn)
		bunnies.append({"node": bn, "base_y": b_gy, "xz": b_xz, "hop_t": 0.0, "greeted": false, "phase": float(b_idx) * 1.8})

	# 5 Fluttering Pastel Meadow Butterflies hovering in clear open flower spots (never near platforms!)
	deers.clear()
	var bfly_spots := [Vector2(-13.8, -11.8), Vector2(13.8, -11.8), Vector2(-3.8, -5.8), Vector2(3.8, -5.8), Vector2(0.0, -15.5)]
	for idx in bfly_spots.size():
		var b_xz: Vector2 = bfly_spots[idx]
		var gy := CoreGroundingPlacer.grounded_y(h_fn, b_xz, 0.4, 0.04) + 1.15
		var bfly := BUTTERFLY_SCENE.instantiate() as Node3D
		bfly.position = Vector3(b_xz.x, gy, b_xz.y)
		bfly.rotation.y = -0.5 if idx % 2 == 0 else 0.55
		bfly.scale = Vector3.ONE * 1.1
		for mi_n in bfly.find_children("*", "MeshInstance3D", true, false):
			(mi_n as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(bfly)
		deers.append({"node": bfly, "base_y": gy, "base_xz": b_xz, "phase": float(idx) * 1.3, "nod": 0.0})

	# 4 Cute Candy Pastel Sky Birds gliding overhead
	for i in 4:
		var bird := PASTEL_BIRD_SCENE.instantiate() as Node3D
		bird.scale = Vector3.ONE * 1.35
		for mi_n in bird.find_children("*", "MeshInstance3D", true, false):
			(mi_n as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(bird)
		birds.append({"node": bird, "phase": float(i) * (TAU / 4.0), "r": 14.0 + float(i) * 4.5, "h": 9.5 + float(i % 2) * 2.5})

	# 2 Dreamy Pastel Hot-Air Balloons drifting gracefully over the theme-park horizon
	_balloons.clear()
	var bal_specs := [
		{"pos": Vector3(-20.5, 15.2, -38.0), "col": Color("ff98ca"), "stripe": Color("ffe485")},
		{"pos": Vector3(20.5, 16.0, -36.0), "col": Color("8ce6ff"), "stripe": Color("ffd4ea")},
	]
	for bi in bal_specs.size():
		var bs: Dictionary = bal_specs[bi]
		var broot := Node3D.new()
		broot.position = Vector3(bs["pos"])
		add_child(broot)
		var dome := MeshInstance3D.new()
		var dm := SphereMesh.new()
		dm.radius = 2.2
		dm.height = 4.9
		dome.mesh = dm
		dome.material_override = _get_mat("bal_dome_%d" % bi, bs["col"] as Color, 0.45, 0.12)
		broot.add_child(dome)
		var band := MeshInstance3D.new()
		var bm := TorusMesh.new()
		bm.outer_radius = 2.26
		bm.inner_radius = 2.02
		band.mesh = bm
		band.material_override = _get_mat("bal_band_%d" % bi, bs["stripe"] as Color, 0.35, 0.18)
		band.position = Vector3(0.0, -0.25, 0.0)
		broot.add_child(band)
		var basket := MeshInstance3D.new()
		var bkm := BoxMesh.new()
		bkm.size = Vector3(0.95, 0.72, 0.95)
		basket.mesh = bkm
		basket.material_override = _get_mat("bal_basket", Color("d8a06a"), 0.70)
		basket.position = Vector3(0.0, -3.45, 0.0)
		broot.add_child(basket)
		_balloons.append({"node": broot, "base": Vector3(bs["pos"]), "phase": float(bi) * 2.1})

	# 4 Spinning Candy Theme-Park Pinwheels lining the central promenade
	_pinwheels.clear()
	var pw_cols := [Color("ff84be"), Color("7ee3ff"), Color("ffe06b"), Color("b99cff")]
	for pi in [Vector2(-4.4, -4.6), Vector2(4.4, -4.6), Vector2(-4.2, -16.8), Vector2(4.2, -16.8)].size():
		var pxz: Vector2 = [Vector2(-4.4, -4.6), Vector2(4.4, -4.6), Vector2(-4.2, -16.8), Vector2(4.2, -16.8)][pi]
		var gy := height_at(pxz.x, pxz.y)
		var post := MeshInstance3D.new()
		var pm := CylinderMesh.new()
		pm.top_radius = 0.06; pm.bottom_radius = 0.08; pm.height = 2.4
		post.mesh = pm
		post.material_override = _get_mat("pw_post", Color("fff4fa"), 0.50)
		post.position = Vector3(pxz.x, gy + 1.2, pxz.y)
		add_child(post)
		var hub := Node3D.new()
		hub.position = Vector3(pxz.x, gy + 2.35, pxz.y + 0.08)
		add_child(hub)
		for bi in 4:
			var blade := MeshInstance3D.new()
			var bm := BoxMesh.new()
			bm.size = Vector3(0.46, 0.16, 0.04)
			blade.mesh = bm
			blade.material_override = _get_mat("pw_b_%d" % ((pi + bi) % 4), pw_cols[(pi + bi) % 4], 0.35, 0.15)
			var ang := float(bi) * (PI * 0.5)
			blade.position = Vector3(cos(ang) * 0.25, sin(ang) * 0.25, 0.0)
			blade.rotation.z = ang + 0.35
			hub.add_child(blade)
		_pinwheels.append({"node": hub, "phase": float(pi) * 0.9})

	# 18 Soft Floating Sakura Blossom Petals batched into ONE MultiMeshInstance3D (18 draws -> 1 draw!)
	_petals.clear()
	var petal_mat := StandardMaterial3D.new()
	petal_mat.albedo_color = Color("ffc4e0")
	petal_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var pmmi := MultiMeshInstance3D.new()
	pmmi.name = "SakuraPetalsBatch"
	pmmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_petal_mm = MultiMesh.new()
	_petal_mm.transform_format = MultiMesh.TRANSFORM_3D
	var pquad := SphereMesh.new()
	pquad.radius = 0.055; pquad.height = 0.015; pquad.radial_segments = 8; pquad.rings = 4
	_petal_mm.mesh = pquad
	_petal_mm.instance_count = 18
	pmmi.multimesh = _petal_mm
	pmmi.material_override = petal_mat
	add_child(pmmi)
	for pi in 18:
		var p0 := Vector3(rng.randf_range(-16.0, 16.0), rng.randf_range(0.6, 5.8), rng.randf_range(-28.0, 8.0))
		_petal_mm.set_instance_transform(pi, Transform3D(Basis.IDENTITY, p0))
		_petals.append({"pos": p0, "phase": float(pi) * 0.85, "spd": rng.randf_range(0.42, 0.72)})


func _build_collectible_stars() -> void:
	stars.clear()
	var spots: Array[Vector3] = []
	# Ring around central plaza + path north + platform course + above trampolines!
	for i in 8:
		var a := float(i) * (TAU / 8.0)
		var xz := Vector2(cos(a) * 6.4, sin(a) * 6.4)
		spots.append(Vector3(xz.x, height_at(xz.x, xz.y) + 0.75, xz.y))
	for z_off in [-11.5, -16.0, -21.0, -27.5]:
		spots.append(Vector3(0.0, height_at(0.0, z_off) + 0.85, z_off))
	for pl in platforms:
		var pc: Vector3 = pl["center"]
		spots.append(Vector3(pc.x, pc.y + 0.90, pc.z))
	for tr in trampolines:
		var tc: Vector3 = tr["center"]
		spots.append(Vector3(tc.x, tc.y + 3.4, tc.z))
	# Extra meadow stars
	spots.append(Vector3(-13.0, height_at(-13.0, 6.0) + 0.85, 6.0))

	for i in mini(24, spots.size()):
		var st := STAR_SCENE.instantiate() as Node3D
		st.position = spots[i]
		for mi_n in st.find_children("*", "MeshInstance3D", true, false):
			(mi_n as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(st)
		stars.append({"node": st, "base_y": spots[i].y, "pos": spots[i], "collected": false})


func reset_stars() -> void:
	for s in stars:
		s["collected"] = false
		var n := s["node"] as Node3D
		if is_instance_valid(n):
			n.visible = true


func collected_star_count() -> int:
	var c := 0
	for s in stars:
		if bool(s["collected"]):
			c += 1
	return c


func spawn_sparkles(at_pos: Vector3, col_hex := "ff9ec8", count := 10, ring_radius := 0.55) -> void:
	if _fx_root == null:
		return
	if _sparkle_mesh == null:
		_sparkle_mesh = SphereMesh.new()
		_sparkle_mesh.radius = 0.018; _sparkle_mesh.height = 0.036; _sparkle_mesh.radial_segments = 8; _sparkle_mesh.rings = 4
	var cap := 44 if RenderingServer.get_current_rendering_method() == "gl_compatibility" else 80
	var col := Color(col_hex)
	var mat := _get_mat("fx_" + col_hex, col, 0.25, 0.75)
	for i in count:
		if _fx_particles.size() >= cap:
			var old: Dictionary = _fx_particles.pop_front()
			var old_n := old["node"] as MeshInstance3D
			if is_instance_valid(old_n):
				old_n.visible = false
				_sparkle_pool.append(old_n)
		var mi: MeshInstance3D
		if not _sparkle_pool.is_empty():
			mi = _sparkle_pool.pop_back()
			mi.visible = true
		else:
			mi = MeshInstance3D.new()
			mi.mesh = _sparkle_mesh
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			_fx_root.add_child(mi)
		mi.material_override = mat
		mi.scale = Vector3.ONE
		var r_a := float(i) * (TAU / maxf(1.0, float(count))) + randf_range(-0.3, 0.3)
		var r_d := randf_range(ring_radius * 0.55, ring_radius * 1.15)
		mi.position = at_pos + Vector3(cos(r_a) * r_d, randf_range(0.0, 0.35), sin(r_a) * r_d)
		var spd := randf_range(0.7, 1.8)
		_fx_particles.append({
			"node": mi,
			"vel": Vector3(cos(r_a) * spd, randf_range(1.2, 2.6), sin(r_a) * spd),
			"life": 0.0,
			"max_life": randf_range(0.38, 0.65),
		})


func spawn_magic_transform(at_pos: Vector3) -> void:
	spawn_sparkles(at_pos + Vector3.UP * 0.35, "ff8ec6", 14, 0.72)
	spawn_sparkles(at_pos + Vector3.UP * 0.90, "ffd85e", 14, 0.85)
	spawn_sparkles(at_pos + Vector3.UP * 1.35, "8ceeff", 12, 0.68)


func trigger_deer_reaction() -> void:
	for d in deers:
		d["nod"] = 1.0


func tick(dt: float, player_pos: Vector3) -> void:
	_clock += dt
	for i in stars.size():
		var s: Dictionary = stars[i]
		if bool(s["collected"]):
			continue
		var n := s["node"] as Node3D
		if is_instance_valid(n):
			n.rotation.y += dt * 2.2
			n.position.y = float(s["base_y"]) + sin(_clock * 3.0 + float(i)) * 0.14

	for tr in trampolines:
		var sq := float(tr["squish"])
		if sq > 0.001:
			sq = maxf(0.0, sq - dt * 3.5)
			tr["squish"] = sq
			var tn := tr["node"] as Node3D
			if is_instance_valid(tn):
				tn.scale = Vector3(1.0 + sq * 0.14, 1.0 - sq * 0.25, 1.0 + sq * 0.14)

	for d in deers:
		var dn := d["node"] as Node3D
		if not is_instance_valid(dn):
			continue
		var ph := _clock * 2.2 + float(d.get("phase", 0.0))
		var b_xz: Vector2 = d.get("base_xz", Vector2.ZERO)
		var nod := float(d["nod"])
		if nod > 0.0:
			nod = maxf(0.0, nod - dt * 1.4)
			d["nod"] = nod
		dn.position = Vector3(b_xz.x + cos(ph * 0.6) * 0.65, float(d["base_y"]) + sin(ph * 1.7) * 0.22 + nod * 0.35, b_xz.y + sin(ph * 0.6) * 0.65)
		dn.rotation.y = -ph * 0.6
		var flap := sin(_clock * 9.5 + float(d.get("phase", 0.0)))
		dn.scale = Vector3(1.1 * (0.72 + 0.28 * absf(flap)), 1.1, 1.1)

	for b in birds:
		var bn := b["node"] as Node3D
		if not is_instance_valid(bn):
			continue
		var ph := float(b["phase"]) + _clock * 0.42
		var rad := float(b["r"])
		var px := cos(ph) * rad
		var pz := sin(ph) * rad - 12.0
		bn.position = Vector3(px, float(b["h"]) + sin(_clock * 1.8 + ph) * 0.65, pz)
		bn.rotation.y = -ph

	if is_instance_valid(_head_light):
		_head_light.position = player_pos + Vector3(0.18, 1.48, 1.15)

	for bu in bunnies:
		var bnode := bu["node"] as Node3D
		if not is_instance_valid(bnode):
			continue
		var bxz: Vector2 = bu["xz"]
		var d2 := Vector2(player_pos.x, player_pos.z).distance_to(bxz)
		if d2 < 3.4 and not bool(bu["greeted"]):
			bu["greeted"] = true
			bu["hop_t"] = 0.85
			spawn_sparkles(bnode.position + Vector3(0.0, 0.75, 0.0), "ff85b8", 8, 0.45)
		elif d2 > 5.0:
			bu["greeted"] = false
		var ht := maxf(0.0, float(bu["hop_t"]) - dt)
		bu["hop_t"] = ht
		var idle_bob := absf(sin(_clock * 2.2 + float(bu["phase"]))) * 0.06
		var hop_y := sin((ht / 0.85) * PI) * 0.34 if ht > 0.0 else idle_bob
		bnode.position.y = float(bu["base_y"]) + hop_y

	for cl in _clouds:
		var cn := cl["node"] as Node3D
		if is_instance_valid(cn):
			var cbase: Vector3 = cl["base"]
			cn.position = cbase + Vector3(sin(_clock * 0.14 + float(cl["phase"])) * 1.6, cos(_clock * 0.3 + float(cl["phase"])) * 0.25, 0.0)
	if is_instance_valid(_stage_halo):
		_stage_halo.rotation.y = _clock * (2.2 if _concert_showtime else 0.45)
		var sh_m := _stage_halo.material_override as StandardMaterial3D
		if sh_m != null:
			var halo_c := Color.from_hsv(fmod(_clock * 0.25, 1.0), 0.55, 1.0) if _concert_fx else Color("ffe082")
			sh_m.albedo_color = halo_c
			sh_m.emission = halo_c
			sh_m.emission_energy_multiplier = (1.15 if _concert_showtime else 0.72) if _concert_fx else 0.55
	if _concert_fx:
		for si in _spotlights.size():
			var sp := _spotlights[si]
			if is_instance_valid(sp):
				var side := -1.45 if si == 0 else 1.45
				sp.position = _concert_center + Vector3(side * 0.92, 2.55, 0.18)
				sp.rotation = Vector3(-0.18, sin(_clock * (2.2 if _concert_showtime else 1.1) + float(si) * 2.1) * 0.25, side * 0.34)
			var sm := _spotlight_mats[si]
			var beam_c := Color("ffd66b") if _concert_showtime else (Color("ff9ed6") if si == 0 else Color("8ce8ff"))
			sm.albedo_color = Color(beam_c.r, beam_c.g, beam_c.b, 0.12 if _concert_showtime else 0.065)
			sm.emission = beam_c
			sm.emission_energy_multiplier = 0.65 if _concert_showtime else 0.36
	for bl in _balloons:
		var bn := bl["node"] as Node3D
		if is_instance_valid(bn):
			var bb: Vector3 = bl["base"]
			bn.position = bb + Vector3(sin(_clock * 0.22 + float(bl["phase"])) * 1.8, sin(_clock * 0.55 + float(bl["phase"])) * 0.65, 0.0)
			bn.rotation.y = sin(_clock * 0.28 + float(bl["phase"])) * 0.22
	for pw in _pinwheels:
		var hn := pw["node"] as Node3D
		if is_instance_valid(hn):
			hn.rotation.z = _clock * 2.1 + float(pw["phase"])

	if _petal_mm != null:
		for pi in _petals.size():
			var pt: Dictionary = _petals[pi]
			var pos: Vector3 = pt["pos"]
			pos.y -= float(pt["spd"]) * dt
			pos.x += sin(_clock * 1.4 + float(pt["phase"])) * 0.45 * dt
			if pos.y < 0.05:
				pos.y = 5.8
			pt["pos"] = pos
			var b_rot := Basis.from_euler(Vector3(_clock * 1.5, float(pt["phase"]), cos(_clock * 1.8) * 0.6))
			_petal_mm.set_instance_transform(pi, Transform3D(b_rot, pos))

	for pi in range(_fx_particles.size() - 1, -1, -1):
		var fp: Dictionary = _fx_particles[pi]
		var life := float(fp["life"]) + dt
		var mlife := float(fp["max_life"])
		var pnode := fp["node"] as MeshInstance3D
		if life >= mlife or not is_instance_valid(pnode):
			if is_instance_valid(pnode):
				pnode.visible = false
				_sparkle_pool.append(pnode)
			_fx_particles.remove_at(pi)
			continue
		fp["life"] = life
		var vel: Vector3 = fp["vel"]
		vel.y -= 5.2 * dt
		fp["vel"] = vel
		pnode.position += vel * dt
		var s := clampf(1.0 - life / mlife, 0.01, 1.0)
		pnode.scale = Vector3.ONE * s
