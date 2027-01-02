extends RefCounted
## Layer 3 Skywake Island Environment, Sky, Underwater, Weather & Horizon Builder.
## Extracted from island.gd to enforce the <= 1,200 LOC module ceiling with zero API change.

const Terrain = preload("res://games/skywake/terrain.gd")


static func build_sky(w) -> void:
	w.sun = DirectionalLight3D.new()
	var world_env := WorldEnvironment.new()
	world_env.environment = w.env
	w.env.background_mode = Environment.BG_SKY
	w.env.sky = Sky.new()
	w.sky_mat.shader = preload("res://shaders/sky.gdshader")
	w.sky_mat.set_shader_parameter("day_hdri", preload("res://assets/hdri/day_puresky_2k.hdr"))
	w.sky_mat.set_shader_parameter("sunset_hdri", preload("res://assets/hdri/sunset_puresky_2k.hdr"))
	w.sky_mat.set_shader_parameter("map_id", w.map_id)
	w.env.sky.sky_material = w.sky_mat
	var is_fwd_plus := RenderingServer.get_current_rendering_method() == "forward_plus"
	var is_gles3 := RenderingServer.get_current_rendering_method() == "gl_compatibility"
	w.sky_mat.set_shader_parameter("mobile_fast", is_gles3)
	w.env.sky.radiance_size = Sky.RADIANCE_SIZE_128 if is_fwd_plus else (Sky.RADIANCE_SIZE_32 if is_gles3 else Sky.RADIANCE_SIZE_64)
	w.env.sky.process_mode = Sky.PROCESS_MODE_INCREMENTAL
	w.env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	w.env.ambient_light_sky_contribution = .50
	w.env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	w.env.tonemap_mode = Environment.TONE_MAPPER_AGX
	w.env.tonemap_exposure = 1.02
	w.env.tonemap_white = 6.5
	w.env.ssao_enabled = is_fwd_plus
	w.env.ssao_radius = 1.15
	w.env.ssao_intensity = 1.15
	w.env.ssao_power = 1.30
	w.env.ssao_horizon = .06
	w.env.ssao_light_affect = .10
	w.env.ssr_enabled = is_fwd_plus
	w.env.ssr_max_steps = 8
	w.env.ssr_fade_in = 0.15
	w.env.ssr_fade_out = 1.60
	w.env.ssr_depth_tolerance = 0.25
	w.env.ssil_enabled = false
	w.env.fog_enabled = true
	w.env.fog_mode = Environment.FOG_MODE_DEPTH
	w.env.fog_depth_begin = 540.
	w.env.fog_depth_end = 7200.
	w.env.fog_depth_curve = .88
	w.env.fog_aerial_perspective = .18
	w.env.fog_sky_affect = .0
	w.env.fog_light_energy = .82
	w.env.fog_sun_scatter = .08
	w.env.fog_height = 18.
	w.env.fog_height_density = 0.
	w.env.volumetric_fog_enabled = false
	w.env.volumetric_fog_density = .00025
	w.env.volumetric_fog_albedo = Color(.82, .94, 1.)
	w.env.volumetric_fog_anisotropy = .68
	w.env.volumetric_fog_length = 180.
	w.env.volumetric_fog_sky_affect = .02
	w.env.glow_enabled = not is_gles3
	w.env.glow_normalized = true
	w.env.glow_intensity = .12
	w.env.glow_strength = .52
	w.env.glow_bloom = .0
	w.env.glow_hdr_threshold = 1.38
	w.env.glow_blend_mode = Environment.GLOW_BLEND_MODE_ADDITIVE
	w.env.set_glow_level(1, .0)
	w.env.set_glow_level(2, .38)
	w.env.set_glow_level(3, .14)
	w.env.set_glow_level(4, .06)
	w.env.adjustment_enabled = true
	w.env.adjustment_brightness = 1.00
	w.env.adjustment_saturation = 1.12
	w.env.adjustment_contrast = 1.04
	w.add_child(world_env)
	w.add_child(w.sun)
	w.sun.shadow_enabled = true
	w.sun.directional_shadow_split_1 = .05
	w.sun.directional_shadow_split_2 = .16
	w.sun.directional_shadow_split_3 = .42
	w.sun.directional_shadow_blend_splits = false
	w.sun.directional_shadow_fade_start = .88
	w.sun.shadow_bias = .045 if is_gles3 else .035
	w.sun.shadow_normal_bias = 1.35 if is_gles3 else 1.25
	w.sun.shadow_blur = 0.85
	w.sea_mat.shader = preload("res://shaders/sea_mobile.gdshader") if is_gles3 else preload("res://shaders/sea.gdshader")
	w.sea_mat.set_shader_parameter("atlas", w.atlas)
	w.sea_mat.set_shader_parameter("atlas_half", Terrain.HALF + Terrain.STEP * .5)
	w.sea_mat.set_shader_parameter("atlas_span", Terrain.SPAN + Terrain.STEP)
	w.sea_mat.set_shader_parameter("map_id", w.map_id)
	if not is_gles3:
		w.sea_mat.set_shader_parameter("day_hdri", preload("res://assets/hdri/day_puresky_2k.hdr"))
		w.sea_mat.set_shader_parameter("sunset_hdri", preload("res://assets/hdri/sunset_puresky_2k.hdr"))
	var ocean: MeshInstance3D = w.art.mesh_node(w, w.art.shapes.flat, w.sea_mat, Vector3.UP * Terrain.SEA)
	ocean.scale = Vector3(28000., 1., 28000.)
	ocean.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


static func set_hour(w, value: float) -> void:
	w.hour = fposmod(value, 24.)
	var theta: float = (w.hour - 6.) * TAU / 24.
	var up := sin(theta) * .86
	var dir := Vector3(.61 * cos(theta), up, -.77 * cos(theta) + .18).normalized()
	var day := smoothstep(-.23, .24, up)
	var dusk := 1. - smoothstep(.02, .34, absf(up))
	var dawn: float = dusk * (1. - smoothstep(10., 14., w.hour))
	var lit := dir if up >= 0. else -dir
	lit.y = maxf(.11, lit.y)
	var is_gles3 := RenderingServer.get_current_rendering_method() == "gl_compatibility"
	var sun_step: float = absf(w.hour - w._last_sun_hour)
	# Quantize directional sun rotation on mobile/GLES3 so shadows stay rock-steady instead of swimming every frame!
	if not is_gles3 or w._last_sun_hour < -100.0 or sun_step >= 0.04 or sun_step > 12.0:
		w._last_sun_hour = w.hour
		w.sun.position = lit * 200.
		w.sun.look_at(Vector3.ZERO)
	w._sun_cross = smoothstep(0.0, 0.06, absf(up))
	w.sea_mat.set_shader_parameter("sun_dir", dir)
	var sky_step: float = absf(w.hour - w._last_sky_hour)
	var sky_thresh := 0.16 if is_gles3 else 0.015
	if sky_step >= sky_thresh or sky_step > 12.0 or w.light_level != day or w.twilight != dusk:
		w._last_sky_hour = w.hour
		w.sky_mat.set_shader_parameter("sun_dir", dir)
	if w.light_level == day and w.twilight == dusk and absf(w.dawn_level - dawn) < .01:
		if not w.underwater_active:
			var storm_a := 1. if w.weather == w.Weather.STORM else 0.
			w.sun.light_energy = (lerpf(.46, 3.15, w.light_level) * (1. - .10 * w.twilight) * (1. - .58 * storm_a) * w._sun_cross) + w.lightning * 2.6
		return
	w.light_level = day
	w.twilight = dusk
	w.dawn_level = dawn
	w.sky_mat.set_shader_parameter("day", day)
	w.sky_mat.set_shader_parameter("dusk", dusk)
	w.sky_mat.set_shader_parameter("dawn", dawn)
	w.sea_mat.set_shader_parameter("day", day)
	w.sea_mat.set_shader_parameter("dusk", dusk)
	w.motes.material_override.set_shader_parameter("day", day)
	w.art.glass.set_shader_parameter("night", 1. - day)
	for gm in w.art.arco_glass_mats:
		gm.set_shader_parameter("night", 1. - day)
	w.ground_material.set_shader_parameter("night", 1. - day)
	w.ground_material.set_shader_parameter("dusk", dusk)
	w.ground_material.set_shader_parameter("dawn", dawn)
	apply_atmosphere(w)


static func apply_atmosphere(w) -> void:
	if not w.sun:
		return
	var storm_amt := 1. if w.weather == w.Weather.STORM else 0.
	var aurora_amt := 1. if w.weather == w.Weather.AURORA else 0.
	var rainbow_amt := 1. if w.weather == w.Weather.RAINBOW else 0.
	var mist_amt := 1. if w.weather == w.Weather.MIST else 0.
	w.sky_mat.set_shader_parameter("storm", storm_amt)
	w.sky_mat.set_shader_parameter("aurora", aurora_amt)
	w.sky_mat.set_shader_parameter("mist", mist_amt)
	w.sky_mat.set_shader_parameter("lightning", w.lightning)
	w.sea_mat.set_shader_parameter("storm", storm_amt)
	w.sea_mat.set_shader_parameter("aurora", aurora_amt)
	for gm in w.art.arco_glass_mats:
		gm.set_shader_parameter("dusk", w.twilight)
		gm.set_shader_parameter("storm", storm_amt)
	if w.sky_falls_mat:
		w.sky_falls_mat.set_shader_parameter("day", w.light_level)
		w.sky_falls_mat.set_shader_parameter("dusk", w.twilight)
	if w.sky_updraft_mat:
		w.sky_updraft_mat.set_shader_parameter("day", w.light_level)
	if w.ecology:
		if w.ecology.falls_mat:
			w.ecology.falls_mat.set_shader_parameter("day", w.light_level)
			w.ecology.falls_mat.set_shader_parameter("dusk", w.twilight)
		if w.ecology.mist_mat:
			w.ecology.mist_mat.set_shader_parameter("day", w.light_level)
			w.ecology.mist_mat.set_shader_parameter("dusk", w.twilight)
	var raining: bool = w.is_raining()
	var wet := .88 if raining else (.26 if (w.weather in [w.Weather.MIST, w.Weather.RAINBOW] and w.map_id == Terrain.MapId.PACIFIC) else 0.)
	var gust := 2.15 if w.weather == w.Weather.STORM else (1.15 if w.weather == w.Weather.RAINBOW else 1.0)
	w.ground_material.set_shader_parameter("wetness", wet)
	w.ground_material.set_shader_parameter("aurora", aurora_amt)
	for gm in w.grass_materials:
		gm.set_shader_parameter("wind_strength", gust)
		gm.set_shader_parameter("wetness", wet)
	if is_instance_valid(w.motes):
		w.motes.visible = not w.arena.visible and not w.underwater_active and not bool(w.get_meta("in_interior", false))
	if w.rain_node:
		w.rain_node.visible = false
		w.rain_mat.set_shader_parameter("intensity", 0.)
	if w.rainbow_node:
		w.rainbow_node.visible = w.weather == w.Weather.RAINBOW and not w.arena.visible and not w.underwater_active
		w.rainbow_mat.set_shader_parameter("strength", rainbow_amt * clampf(w.light_level * 1.2, 0., 1.))
	if w.underwater_active:
		var deep: float = clampf(w.underwater_depth / 14., 0., 1.)
		w.env.fog_enabled = true
		w.env.fog_mode = Environment.FOG_MODE_EXPONENTIAL
		w.env.fog_density = lerpf(.013, .024, deep)
		w.env.fog_aerial_perspective = 0.
		w.env.fog_sky_affect = .88
		w.env.fog_light_color = Color("126888").lerp(Color("052640"), deep)
		w.env.fog_sun_scatter = .32
		w.env.fog_height_density = 0.
		w.env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		w.env.ambient_light_color = Color("2482a2").lerp(Color("0b3c5c"), deep)
		w.env.ambient_light_energy = .82
		w.env.volumetric_fog_enabled = false
		w.sun.light_energy = lerpf(1.05, .45, deep) * (0.38 + 0.62 * w.light_level)
		w.sun.light_color = Color("76e6ff")
		return
	w.env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	w.env.ambient_light_color = Color("224082").lerp(Color("4e94d8"), w.light_level).lerp(Color("784d82"), w.twilight * .55)
	w.env.ambient_light_sky_contribution = lerpf(.18, .34, w.light_level)
	w.env.ambient_light_energy = lerpf(.34, .28, w.light_level) + storm_amt * 0.06
	var is_gles3_fog: bool = RenderingServer.get_current_rendering_method() == "gl_compatibility" and bool(w.realtime_budget) and bool(w.fast_shadows)
	w.env.fog_sky_affect = 0.22 if (not w.arena.visible and is_gles3_fog) else 0.0
	if w.arena.visible:
		w.env.fog_mode = Environment.FOG_MODE_EXPONENTIAL
		w.env.fog_density = .0010
		w.env.fog_aerial_perspective = .16
		w.env.fog_height_density = 0.
	else:
		# Keep clean depth-based fog across ALL weather states so 0..260m foreground stays crystal clear (ZERO sudden soupy veil!)
		w.env.fog_mode = Environment.FOG_MODE_DEPTH
		w.env.fog_depth_begin = 260. if w.weather == w.Weather.STORM else (320. if (w.weather == w.Weather.MIST or is_gles3_fog) else (480. if w.weather == w.Weather.RAINBOW else 540.))
		w.env.fog_depth_end = 2150. if is_gles3_fog else (3600. if w.weather == w.Weather.STORM else (4200. if w.weather == w.Weather.MIST else (6400. if w.weather == w.Weather.RAINBOW else 7200.)))
		w.env.fog_depth_curve = .88
		w.env.fog_aerial_perspective = .16 if w.weather in [w.Weather.STORM, w.Weather.MIST] else .18
		w.env.fog_height_density = 0.
	w.env.fog_sun_scatter = .26 if w.weather == w.Weather.MIST else (.18 if w.twilight > 0.35 else (.14 if w.weather == w.Weather.RAINBOW else (.06 if w.weather == w.Weather.STORM else .08)))
	var twi_fog2 := Color("f08c68").lerp(Color("f5a8a0"), w.dawn_level)
	var day_fog := Color("e2b278") if w.map_id == Terrain.MapId.DESERT else (Color("8ec8f0") if w.map_id == Terrain.MapId.FROST else Color("5cbcf8"))
	w.env.fog_light_color = Color("1e3972").lerp(day_fog, w.light_level).lerp(twi_fog2, w.twilight * .78)
	if w.weather == w.Weather.STORM:
		w.env.fog_light_color = w.env.fog_light_color.lerp(Color("2c4058"), .62)
	elif w.weather == w.Weather.MIST:
		w.env.fog_light_color = w.env.fog_light_color.lerp(Color("f4d4be").lerp(Color("d6e6f2"), w.light_level * .45), .58)
	elif w.weather == w.Weather.AURORA:
		w.env.fog_light_color = w.env.fog_light_color.lerp(Color("124454"), .35 * (1. - w.light_level))
	var is_fwd_plus_atm := RenderingServer.get_current_rendering_method() == "forward_plus"
	w.env.volumetric_fog_enabled = is_fwd_plus_atm and (w.weather in [w.Weather.STORM, w.Weather.MIST]) and not w.fast_shadows and not w.realtime_budget and not w.arena.visible
	w.env.volumetric_fog_density = .00075 if w.weather == w.Weather.STORM else (.00042 if w.weather == w.Weather.MIST else 0.)
	w.env.volumetric_fog_albedo = Color(.72, .84, .96) if w.weather == w.Weather.STORM else Color(.96, .92, .88)
	w.env.volumetric_fog_length = 180. if w.weather == w.Weather.STORM else 220.
	w.env.volumetric_fog_emission = Color("0e2048").lerp(Color("1c4060"), w.light_level).lerp(Color("603024"), w.twilight * .65) * .08
	if w.weather == w.Weather.MIST:
		w.env.volumetric_fog_emission += Color(.08, .06, .05) * (0.3 + 0.7 * w.light_level)
	w.sun.light_energy = lerpf(.46, 3.15, w.light_level) * (1. - .10 * w.twilight) * (1. - .58 * storm_amt) * w._sun_cross + w.lightning * 2.6
	var twi_sun2 := Color("ff803e").lerp(Color("ffb68c"), w.dawn_level)
	w.sun.light_color = Color("8cb8ff").lerp(Color("fff0d4"), w.light_level).lerp(twi_sun2, w.twilight * .86)
	if w.weather == w.Weather.STORM:
		w.sun.light_color = w.sun.light_color.lerp(Color("a4c2e0"), .75)
	var night_glow: float = clampf(1.0 - w.light_level + w.twilight * 0.35, 0.0, 1.0)
	for entry in w.city_night_lights:
		var nl: OmniLight3D = entry.light
		if is_instance_valid(nl):
			nl.visible = not w.arena.visible and not w.underwater_active and night_glow > 0.04
			nl.light_energy = float(entry.energy) * night_glow
	if w._city_head_mat:
		w._city_head_mat.emission_energy_multiplier = lerpf(0.65, 4.6, night_glow)
	if w._city_tail_cruise_mat:
		w._city_tail_cruise_mat.emission_energy_multiplier = lerpf(1.2, 3.3, night_glow)
	if w.horizon_peak_mat:
		w.horizon_peak_mat.set_shader_parameter("day", w.light_level)
		w.horizon_peak_mat.set_shader_parameter("dusk", w.twilight)
	if w.cloud_sea_mat:
		w.cloud_sea_mat.set_shader_parameter("day", w.light_level)
		w.cloud_sea_mat.set_shader_parameter("dusk", w.twilight)


static func build_underwater(w) -> void:
	w.underwater_root = w.art.node(w)
	w.underwater_root.name = "MoonJellyBay"
	var u_rng := RandomNumberGenerator.new()
	u_rng.seed = 90210
	var jelly_mesh: Mesh = w.art.make_jellyfish_mesh()
	var jelly_shader := preload("res://shaders/jellyfish.gdshader")
	var palettes := [
		[Color("62e8ff"), Color("f75cc4")],
		[Color("7cf4e0"), Color("c468ff")],
		[Color("4dc8ff"), Color("ff74b8")]
	]
	var jelly_mats: Array[ShaderMaterial] = []
	for pal in palettes:
		var jm := ShaderMaterial.new()
		jm.shader = jelly_shader
		jm.set_shader_parameter("bell_color", pal[0])
		jm.set_shader_parameter("core_color", pal[1])
		jm.set_shader_parameter("pulse_speed", 1.55 + jelly_mats.size() * .22)
		jelly_mats.append(jm)
	var reef: Vector2 = w.REEF_CENTER
	var spots := [
		Vector3(reef.x, -4.2, reef.y),
		Vector3(reef.x - 14., -5.8, reef.y - 12.),
		Vector3(reef.x + 16., -5.2, reef.y + 11.)
	]
	for idx in 24:
		var pos3: Vector3
		var sc: float
		if idx < spots.size():
			pos3 = spots[idx]
			sc = 2.65 if idx == 0 else 1.85
		else:
			var ang := u_rng.randf() * TAU
			var rad := u_rng.randf_range(8., 108.)
			var px := reef.x + cos(ang) * rad
			var pz := reef.y + sin(ang) * rad
			var floor_h: float = w.height(Vector2(px, pz))
			if floor_h > Terrain.SEA - 4.2:
				continue
			pos3 = Vector3(px, lerpf(floor_h + 3.2, Terrain.SEA - 2.2, u_rng.randf()), pz)
			sc = u_rng.randf_range(.72, 1.55)
		var jn: MeshInstance3D = w.art.mesh_node(w.underwater_root, jelly_mesh, jelly_mats[idx % jelly_mats.size()], pos3)
		jn.scale = Vector3.ONE * sc
		jn.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		w.jellies.append({"node": jn, "base_y": pos3.y, "phase": u_rng.randf() * TAU, "amp": u_rng.randf_range(.35, .95)})
	var grotto_light := OmniLight3D.new()
	grotto_light.position = Vector3(reef.x, -3.6, reef.y)
	grotto_light.light_color = Color("5ef0ff")
	grotto_light.light_energy = 5.5
	grotto_light.omni_range = 48.
	grotto_light.omni_attenuation = 1.15
	grotto_light.distance_fade_enabled = true
	grotto_light.distance_fade_begin = 85.0
	grotto_light.distance_fade_length = 30.0
	w.underwater_root.add_child(grotto_light)
	for i in 6:
		var a := TAU * i / 6.
		var rp := reef + Vector2(cos(a) * 26., sin(a) * 26.)
		var rb: Vector3 = w.point(rp)
		if rb.y > Terrain.SEA - 3.2:
			continue
		var tang_a := Vector2(-sin(a), cos(a)) * 2.8
		var rb_min: float = minf(rb.y, minf(w.height(rp + tang_a), w.height(rp - tang_a)))
		w.art.stamp_glb("submerged_arch", Vector3(rp.x, rb_min - 0.55, rp.y), Vector3.ONE * 1.15, Vector3(0., a + PI * 0.5, 0.), 260., false)
	for i in 12:
		var a := TAU * i / 12. + 0.25
		var rp := reef + Vector2(cos(a) * u_rng.randf_range(14., 42.), sin(a) * u_rng.randf_range(14., 42.))
		var rb: Vector3 = w.point(rp)
		if rb.y > Terrain.SEA - 3.2:
			continue
		var rs := u_rng.randf_range(2.4, 4.4)
		w.art.stamp_glb("coast_rocks", rb - Vector3.UP * 0.8, Vector3(rs * 0.26, rs * 1.15, rs * 0.32), Vector3(0., a, 0.), 220., false)
	if w.map_id == Terrain.MapId.PACIFIC:
		for i in 68:
			var ang := u_rng.randf() * TAU
			var rad := u_rng.randf_range(5., 98.)
			var cp := reef + Vector2(cos(ang) * rad, sin(ang) * rad)
			var cb: Vector3 = w.point(cp)
			if cb.y > Terrain.SEA - 4.4:
				continue
			var max_sc := clampf((Terrain.SEA - 0.65 - cb.y) / 4.10, 0.55, 1.85)
			var sc := minf(u_rng.randf_range(0.85, 1.85), max_sc)
			w.art.stamp_glb("coral_kelp", cb - Vector3.UP * 0.22, Vector3.ONE * sc, Vector3(0., ang, 0.), 165., false)
		var shelf_rng := RandomNumberGenerator.new()
		shelf_rng.seed = 64219
		var dive_hubs := [Vector2(-110., 160.), Vector2(-280., 340.), Vector2(180., 110.), Vector2(360., -140.), Vector2(-620., -120.)]
		for hub: Vector2 in dive_hubs:
			for k in 28:
				var a := shelf_rng.randf() * TAU
				var r := shelf_rng.randf_range(12., 185.)
				var sp := hub + Vector2(cos(a) * r, sin(a) * r)
				var sb: Vector3 = w.point(sp)
				if sb.y > Terrain.SEA - 4.6 or sb.y < Terrain.SEA - 24.0:
					continue
				var max_sc := clampf((Terrain.SEA - 0.65 - sb.y) / 4.10, 0.60, 2.05)
				var sc := minf(shelf_rng.randf_range(0.95, 2.05), max_sc)
				w.art.stamp_glb("coral_kelp", sb - Vector3.UP * 0.22, Vector3.ONE * sc, Vector3(0., a, 0.), 155., false)


static func build_weather(w) -> void:
	w.rain_node = MultiMeshInstance3D.new()
	w.rain_mat = ShaderMaterial.new()
	w.rain_mat.shader = preload("res://shaders/rain.gdshader")
	var drops := MultiMesh.new()
	drops.transform_format = MultiMesh.TRANSFORM_3D
	drops.mesh = w.art.shapes.box
	drops.instance_count = 1500
	var w_rng := RandomNumberGenerator.new()
	w_rng.seed = 31415
	for i in drops.instance_count:
		var at := Vector3(w_rng.randf() * 34., w_rng.randf() * 22., w_rng.randf() * 34.)
		drops.set_instance_transform(i, Transform3D(Basis.IDENTITY, at))
	w.rain_node.multimesh = drops
	w.rain_node.material_override = w.rain_mat
	w.rain_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	w.rain_node.custom_aabb = AABB(Vector3(-Terrain.HALF, -80, -Terrain.HALF), Vector3(Terrain.SPAN, 920, Terrain.SPAN))
	w.rain_node.visible = false
	w.add_child(w.rain_node)
	w.rainbow_mat = ShaderMaterial.new()
	w.rainbow_mat.shader = preload("res://shaders/rainbow.gdshader")
	w.rainbow_node = w.art.mesh_node(w, w.art.make_rainbow_mesh(), w.rainbow_mat, Vector3(-260., Terrain.SEA - 12., -180.))
	w.rainbow_node.scale = Vector3.ONE * 1.85
	w.rainbow_node.rotation.y = -.24
	w.rainbow_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	w.rainbow_node.visible = false


static func build_horizon(w) -> void:
	# Distant 4.5..8.6km mountain ring & cloud sea lie beyond mobile GLES3's 2.2km far clip: skip building & shader compiles on GLES3.
	if RenderingServer.get_current_rendering_method() == "gl_compatibility":
		return
	var noise := FastNoiseLite.new()
	noise.frequency = .00068
	noise.fractal_octaves = 4
	noise.fractal_type = FastNoiseLite.FRACTAL_FBM
	var ridge_n := FastNoiseLite.new()
	ridge_n.seed = 42
	ridge_n.frequency = .00095
	ridge_n.fractal_octaves = 3
	ridge_n.fractal_type = FastNoiseLite.FRACTAL_RIDGED
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var indices := PackedInt32Array()
	var steps := 512
	var rings := 26
	for ring in rings:
		var t := float(ring) / (rings - 1)
		var r := lerpf(4500., 8600., t)
		for i in steps:
			var ang := TAU * i / steps
			var dir := Vector2.from_angle(ang)
			var massifs := smoothstep(.05, .68, sin(ang * 3. + .45) * .62 + cos(ang * 2. - 1.1) * .52 + sin(ang * 5. + 2.2) * .24)
			var profile := smoothstep(0., .32, t) * (1. - smoothstep(.62, 1., t))
			var broad := (noise.get_noise_2dv(dir * r) * .5 + .5)
			var spine := absf(ridge_n.get_noise_2dv(dir * r * .85))
			var h := (40. + 380. * broad + 320. * spine * spine) * massifs * profile - 58.
			var k := verts.size()
			verts.append(Vector3(dir.x * r, h, dir.y * r))
			normals.append(Vector3.UP)
			if ring == 0:
				continue
			var a := k - steps
			var b := k - i + (i + 1) % steps
			indices.append_array([a, k, b, a, b, b - steps])
	for i in range(0, indices.size(), 3):
		var a := indices[i]
		var b := indices[i + 1]
		var c := indices[i + 2]
		var n := (verts[c] - verts[a]).cross(verts[b] - verts[a]).normalized()
		normals[a] += n
		normals[b] += n
		normals[c] += n
	for i in normals.size():
		normals[i] = normals[i].normalized()
	var peak := ShaderMaterial.new()
	peak.shader = preload("res://shaders/horizon_peak.gdshader")
	peak.set_shader_parameter("map_id", w.map_id)
	w.horizon_peak_mat = peak
	var ridge: MeshInstance3D = w.art.mesh_node(w, w.art.array_mesh(verts, indices, normals), peak)
	ridge.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var c_verts := PackedVector3Array()
	var c_uv := PackedVector2Array()
	var c_idx := PackedInt32Array()
	var c_segs := 96
	for i in c_segs + 1:
		var a := TAU * i / c_segs
		var u := float(i) / c_segs
		for j in 2:
			var rr := 4100. if j == 0 else 7800.
			c_verts.append(Vector3(cos(a) * rr, 78. + j * 22., sin(a) * rr))
			c_uv.append(Vector2(u * 8., float(j)))
		if i < c_segs:
			var k := i * 2
			c_idx.append_array([k, k + 1, k + 2, k + 1, k + 3, k + 2])
	w.cloud_sea_mat = ShaderMaterial.new()
	w.cloud_sea_mat.shader = preload("res://shaders/cloud_sea.gdshader")
	var cloud_sea: MeshInstance3D = w.art.mesh_node(w, w.art.array_mesh(c_verts, c_idx, PackedVector3Array(), c_uv), w.cloud_sea_mat)
	cloud_sea.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
