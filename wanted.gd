extends Node3D

# ==============================================================================
# 《风屿行者》镜海治安星级通缉与执法追捕系统 (GTA 1-5 Star Wanted & Police AI)
#   - Crime escalation (1★..5★): citizen assault, car hijacking, explosions, officer KO
#   - Sculpted Black-White Mirror City Interceptor Police Cruisers w/ flashing red/blue sirens!
#   - Tactical Peacekeeper Enforcer deployment + Line-of-Sight Evasion Cooldown («甩脱追捕»)
#   - Instant Pay'n'Spray clearance via Mirror City Auto-Lounge!
# ==============================================================================

const Art = preload("res://platform/render/art.gd")
const Island = preload("res://island.gd")
const SUPERCAR_SCENE = preload("res://assets/world/traffic_sedan.glb")
const HELI_SCENE = preload("res://assets/props/police_heli_pro.glb")
const BARRICADE_SCENE = preload("res://assets/props/police_barricade_pro.glb")
const LIGHTBAR_SCENE = preload("res://assets/props/police_lightbar_pro.glb")
const ROAD_CONE_SCENE = preload("res://assets/props/road_cone_pro.glb")
const SEARCHLIGHT_SHADER = preload("res://shaders/searchlight.gdshader")

const LEVEL_NAMES = [
	"",
	"★ 治安警告 · 巡逻警车出动",
	"★★ 拦截指令 · 双车包抄执法",
	"★★★ 武装追捕 · 特勤机甲空降",
	"★★★★ 镜海封锁 · 高危特遣围剿",
	"★★★★★ 全城戒严 · 最高级别通缉",
]

var game: Node
var world: Island
var art := Art.new()
var rng := RandomNumberGenerator.new()
var time := 0.0

var stars := 0
var heat := 0.0
var evading := false
var evade_timer := 0.0
var evade_duration := 11.0
var seen_cd := 0.0
var dispatch_cd := 0.0
var siren_flash := 0.0
var arrest_progress := 0.0

# Active Pursuing Police Cruisers: {node, pos, yaw, speed, red_m, blue_m, light, deployed, stuck_t}
var cruisers: Array[Dictionary] = []
var roadblock := {} # {"root", "center", "cars", "cones", "breached", "red_m", "blue_m"}
var heli := {} # 4-5★ Tactical Police Gunship Helicopter w/ volumetric searchlight cone & aerial takedown!
var _roadblock_cd := 0.0
var _heli_respawn_cd := 0.0
var _cruiser_respawn_cd := 0.0
var _siren_audio_cd := 0.0
var _heli_audio_cd := 0.0
var _cruiser_parts: Array = []

func _exit_tree():
	clear_wanted()
	art.clear()
	_cruiser_parts.clear()

func setup(owner: Node):
	game = owner
	world = game.world
	name = "WantedSystem"
	rng.seed = 911042
	_prepare_cruiser_meshes()

func _prepare_cruiser_meshes():
	if not _cruiser_parts.is_empty(): return
	var tmp := SUPERCAR_SCENE.instantiate()
	var black_mat := StandardMaterial3D.new()
	black_mat.albedo_color = Color("121a24"); black_mat.metallic = 0.52; black_mat.roughness = 0.22
	var glass_mat := StandardMaterial3D.new()
	glass_mat.albedo_color = Color(0.04, 0.08, 0.14); glass_mat.metallic = 0.42; glass_mat.roughness = 0.06
	var head_mat := StandardMaterial3D.new()
	head_mat.albedo_color = Color(0.95, 0.98, 1.0); head_mat.roughness = 0.10; head_mat.emission_enabled = true; head_mat.emission = Color(0.95, 0.98, 1.0); head_mat.emission_energy_multiplier = 3.6
	var tail_mat := StandardMaterial3D.new()
	tail_mat.albedo_color = Color(0.92, 0.14, 0.08); tail_mat.roughness = 0.14; tail_mat.emission_enabled = true; tail_mat.emission = Color(1.0, 0.14, 0.06); tail_mat.emission_energy_multiplier = 3.0
	var rubber_mat := StandardMaterial3D.new()
	rubber_mat.albedo_color = Color(0.045, 0.05, 0.06); rubber_mat.metallic = 0.06; rubber_mat.roughness = 0.86
	var alloy_mat := StandardMaterial3D.new()
	alloy_mat.albedo_color = Color(0.24, 0.28, 0.34); alloy_mat.metallic = 0.78; alloy_mat.roughness = 0.26
	for mi_n in tmp.find_children("*", "MeshInstance3D", true, false):
		var mi := mi_n as MeshInstance3D
		if not mi or not mi.mesh: continue
		var mdup: Mesh = mi.mesh.duplicate() as Mesh
		for s in mdup.get_surface_count():
			var sm := mdup.surface_get_material(s)
			if sm is StandardMaterial3D:
				var sn := sm.resource_name.to_lower()
				if "bodypaint" in sn:
					mdup.surface_set_material(s, black_mat)
				elif "glass" in sn and "taillight" not in sn:
					mdup.surface_set_material(s, glass_mat)
				elif "taillight" in sn:
					mdup.surface_set_material(s, tail_mat)
				elif "headlight" in sn or "projector" in sn or "led" in sn:
					mdup.surface_set_material(s, head_mat)
				elif "tire" in sn or "rubber" in sn or "trim" in sn or "chassis" in sn or "dark" in sn or "black" in sn:
					mdup.surface_set_material(s, rubber_mat)
				else:
					mdup.surface_set_material(s, alloy_mat)
		_cruiser_parts.append([mi.name, mdup, mi.position])
	tmp.free()

func rebuild():
	clear_wanted()
	if is_instance_valid(game):
		world = game.world

func is_enabled() -> bool:
	if not is_instance_valid(game) or not is_instance_valid(world): return false
	if game.arena.visible or game.party.active or game.racing or game.duo.active: return false
	if game.royale and game.royale.active: return false
	return game.mode == game.Mode.PLAY

func report_crime(kind: String, _at: Vector3, severity := 1):
	if not is_enabled(): return
	var prev_stars := stars
	var add_heat := 0.55 * float(severity)
	if kind == "aim":
		if stars >= 1: return
		heat = minf(1.0, heat + 0.34)
		if heat < 0.99: return
	elif kind == "officer_ko":
		add_heat = 1.25
	elif kind == "hijack":
		add_heat = 1.05
	elif kind == "assault":
		add_heat = 1.05
	elif kind == "explosion":
		add_heat = 1.05
	heat = clampf(heat + add_heat, 1.0, 5.4)
	stars = clampi(int(floorf(heat)), 1, 5)
	evading = false
	seen_cd = 2.6
	_cruiser_respawn_cd = 0.0
	evade_duration = clampf(7.0 + float(stars) * 2.0, 8.0, 17.0)
	evade_timer = evade_duration
	if stars > prev_stars:
		if game.sound:
			game.sound.play("horn", -11.0, 1.42)
			game.sound.play("buzz", -12.0, 1.25)
			if stars == 1:
				game.sound.play_voice("vo_ow_wanted", -5.0, 12.0)
		game.stunt_toast = LEVEL_NAMES[stars]
		game.stunt_toast_time = 2.6
		game.stunt_toast_col = Color("ff5c5c") if stars >= 3 else Color("68c8ff")
		if world.story and stars == 1 and dispatch_cd <= 0.0:
			dispatch_cd = 40.0
			world.story.say("镜海治安总台", "紧急通缉频段", "ff685c", "各巡逻单元注意，发现行者引发街头骚动！巡逻截击车已锁定目标，立刻拦截！", 4.6)

func clear_wanted(reason := ""):
	var prev := stars
	stars = 0
	heat = 0.0
	evading = false
	evade_timer = 0.0
	seen_cd = 0.0
	arrest_progress = 0.0
	for c in cruisers:
		if is_instance_valid(c.get("node")): (c.node as Node3D).queue_free()
	cruisers.clear()
	_clear_roadblock()
	_clear_heli()
	_roadblock_cd = 0.0
	_heli_respawn_cd = 0.0
	_cruiser_respawn_cd = 0.0
	if is_instance_valid(world) and world.story and world.story.has_method("clear_police_lines"):
		world.story.clear_police_lines()
	if is_instance_valid(game) and game.duel:
		for foe in game.duel.foes.duplicate():
			if is_instance_valid(foe) and foe.has_meta("police_unit"):
				game.duel.foes.erase(foe)
				foe.queue_free()
	if prev > 0 and is_instance_valid(game):
		if not reason.is_empty():
			if game.sound: game.sound.play("upgrade", -9.5, 1.18)
			game.stunt_toast = reason
			game.stunt_toast_time = 2.8
			game.stunt_toast_col = Color("6ef8ff")
		elif game.stunt_toast.begins_with("★") or game.stunt_toast.begins_with("警告"):
			game.stunt_toast_time = 0.0
	elif is_instance_valid(game) and game.stunt_toast.begins_with("警告"):
		game.stunt_toast_time = 0.0

func on_police_defeated(foe: Node):
	if not is_enabled(): return
	if foe and foe.has_meta("police_unit"):
		report_crime("officer_ko", foe.global_position, 1)

func _count_police_officers() -> int:
	if not game or not game.duel: return 0
	var cnt := 0
	for foe in game.duel.foes:
		if is_instance_valid(foe) and foe.hp > 0.0 and foe.has_meta("police_unit"):
			cnt += 1
	return cnt

func nearest_cruiser(pos3: Vector3, max_dist := 5.8) -> int:
	if not is_enabled() or cruisers.is_empty(): return -1
	var p2 := Vector2(pos3.x, pos3.z)
	var best_i := -1
	var best_d := max_dist
	for i in cruisers.size():
		var c: Dictionary = cruisers[i]
		if not is_instance_valid(c.get("node")): continue
		var d: float = p2.distance_to(Vector2(c.pos))
		if d < best_d:
			best_d = d
			best_i = i
	return best_i

func hijack_cruiser(idx: int) -> Dictionary:
	if idx < 0 or idx >= cruisers.size(): return {}
	var c: Dictionary = cruisers[idx]
	var nd: Node3D = c.get("node")
	var cp: Vector3 = nd.position if is_instance_valid(nd) else Vector3(Vector2(c.pos).x, world.height(Vector2(c.pos)), Vector2(c.pos).y)
	var cyaw: float = float(c.yaw)
	if is_instance_valid(nd): nd.queue_free()
	cruisers.remove_at(idx)
	report_crime("hijack", cp, maxi(2, stars))
	return {"pos": cp, "yaw": cyaw}

func _clear_roadblock():
	if is_instance_valid(roadblock.get("root")):
		(roadblock.root as Node3D).queue_free()
	roadblock = {}

func _clear_heli():
	if is_instance_valid(heli.get("root")):
		(heli.root as Node3D).queue_free()
	heli = {}

func spawn_heli(player_pos: Vector3) -> bool:
	if not heli.is_empty() or not world: return false
	var start_xz := Vector2(player_pos.x, player_pos.z) + Vector2(24.0, -26.0)
	var start_y: float = maxf(player_pos.y + 20.0, float(world.height(start_xz)) + 18.0)
	var root := art.node(self, Vector3(start_xz.x, start_y, start_xz.y))
	var hull := HELI_SCENE.instantiate() as Node3D
	var hs := 1.18
	hull.scale = Vector3.ONE * hs
	for mi_n in hull.find_children("*", "MeshInstance3D", true, false):
		var mi := mi_n as MeshInstance3D
		if mi:
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mi.visibility_range_end = 640.0
	root.add_child(hull)

	# High-speed 4-blade main rotor + translucent motion-blur disc!
	var main_rotor := art.node(root, Vector3(0.0, 2.98 * hs, -0.10 * hs))
	var b1 := art.piece(main_rotor, "box", Vector3.ZERO, Vector3(10.6, 0.06, 0.24), "1e242c")
	var b2 := art.piece(main_rotor, "box", Vector3.ZERO, Vector3(0.24, 0.06, 10.6), "1e242c")
	var disc_mesh := CylinderMesh.new()
	disc_mesh.top_radius = 5.2; disc_mesh.bottom_radius = 5.2; disc_mesh.height = 0.02; disc_mesh.radial_segments = 24
	var disc_mat := StandardMaterial3D.new()
	disc_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	disc_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	disc_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	disc_mat.albedo_color = Color(0.75, 0.85, 0.94, 0.16)
	var disc := art.mesh_node(main_rotor, disc_mesh, disc_mat, Vector3.ZERO)
	for p in [b1, b2, disc]:
		p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		p.visibility_range_end = 640.0

	# Spinning 2-blade tail anti-torque rotor!
	var tail_rotor := art.node(root, Vector3(0.20 * hs, 1.98 * hs, 6.08 * hs))
	var tb := art.piece(tail_rotor, "box", Vector3.ZERO, Vector3(0.05, 1.75, 0.14), "eef4fa")
	tb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	tb.visibility_range_end = 520.0

	# Nose FLIR gimbal + Fresnel-softened additive Volumetric Searchlight Cone + real SpotLight3D!
	var gimbal := art.node(root, Vector3(0.0, 0.56 * hs, -2.52 * hs))
	var cone_mesh := CylinderMesh.new()
	cone_mesh.top_radius = 0.24
	cone_mesh.bottom_radius = 5.6
	cone_mesh.height = 1.0
	cone_mesh.cap_top = false
	cone_mesh.cap_bottom = false
	cone_mesh.radial_segments = 24
	var cone_mat := ShaderMaterial.new()
	cone_mat.shader = SEARCHLIGHT_SHADER
	cone_mat.set_shader_parameter("beam_color", Color(0.84, 0.95, 1.0, 0.34))
	cone_mat.set_shader_parameter("intensity", 1.0)
	var cone_mi := MeshInstance3D.new()
	cone_mi.mesh = cone_mesh
	cone_mi.material_override = cone_mat
	# +PI/2 maps Cylinder +Y (top_radius=0.24) to +Z (heli nose lens) and -Y (bottom_radius=5.6) to -Z (target ground)!
	cone_mi.rotation.x = PI * 0.5
	cone_mi.position = Vector3(0.0, 0.0, -14.0)
	cone_mi.scale = Vector3(1.0, 28.0, 1.0)
	cone_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	cone_mi.visibility_range_end = 520.0
	gimbal.add_child(cone_mi)

	var spot := SpotLight3D.new()
	spot.light_color = Color("e8f6ff")
	spot.light_energy = 7.2
	spot.spot_range = 58.0
	spot.spot_angle = 20.0
	spot.spot_attenuation = 0.85
	spot.shadow_enabled = false
	spot.distance_fade_enabled = true
	spot.distance_fade_begin = 95.0
	spot.distance_fade_length = 30.0
	gimbal.add_child(spot)

	var strobe := OmniLight3D.new()
	strobe.position = Vector3(0.0, 1.15 * hs, 0.0)
	strobe.light_color = Color("ff2838")
	strobe.light_energy = 4.6
	strobe.omni_range = 24.0
	strobe.distance_fade_enabled = true
	strobe.distance_fade_begin = 95.0
	strobe.distance_fade_length = 30.0
	strobe.shadow_enabled = false
	root.add_child(strobe)

	heli = {
		"root": root, "hull": hull, "main_rotor": main_rotor, "tail_rotor": tail_rotor,
		"gimbal": gimbal, "cone": cone_mi, "cone_mat": cone_mat, "spot": spot, "strobe": strobe,
		"pos": root.position, "hp": 220.0, "max_hp": 220.0, "orbit_a": 0.4,
		"fire_cd": 2.4, "crashing": false, "crash_vel": Vector3.ZERO, "crash_t": 0.0,
	}
	if game:
		if game.sound: game.sound.play("horn", -9.0, 0.72)
		game.stunt_toast = "警告 · 镜海武装警用直升机升空探照锁定! (射击可击落 / 进室内摆脱)"
		game.stunt_toast_time = 3.0
		game.stunt_toast_col = Color("ff5c5c")
	return true

func hit_cruiser_ray(origin: Vector3, dir: Vector3, max_dist: float, dmg: float) -> Dictionary:
	if cruisers.is_empty(): return {"hit": false}
	var best_d := max_dist
	var best_i := -1
	var best_p := Vector3.ZERO
	for ci in cruisers.size():
		var c: Dictionary = cruisers[ci]
		var nd: Node3D = c.get("node")
		if not is_instance_valid(nd): continue
		var center := nd.position + Vector3.UP * 0.78
		var ray := center - origin
		var depth := ray.dot(dir)
		if depth < 0.8 or depth > best_d: continue
		var perp := (ray - dir * depth).length()
		if perp <= 2.35:
			best_d = depth; best_i = ci; best_p = origin + dir * depth
	if best_i >= 0:
		damage_cruiser(best_i, dmg, best_p)
		return {"hit": true, "pos": best_p}
	return {"hit": false}

func damage_cruiser(ci: int, dmg: float, at: Vector3) -> bool:
	if ci < 0 or ci >= cruisers.size(): return false
	var c: Dictionary = cruisers[ci]
	var nd: Node3D = c.get("node")
	c.hp = maxf(0.0, float(c.get("hp", 120.0)) - dmg)
	if game:
		if game.duel: game.duel.hit_mark = 0.22
		if game.fx:
			game.fx.burst(at, "ffcf64", 14, 1.25)
			game.fx.number(at + Vector3.UP * 0.8, roundi(dmg), "ffe278", dmg >= 40.0, "警车 ")
		if game.sound:
			game.sound.play_3d("hit", at, -8.5, 1.18, 180.0)
	if float(c.hp) <= 75.0 and not bool(c.get("tire_blown", false)):
		c.tire_blown = true
		c.spin_t = 2.4
		if game:
			if game.fx:
				game.fx.burst(at, "ffffff", 18, 1.3)
				game.fx.smoke(at + Vector3.UP * 0.3, "c6cdd4", 1.15)
			if game.sound:
				game.sound.play_3d("break", at, -7.0, 1.35, 180.0)
			game.stunt_toast = "打爆警车后胎 · 截击车失控打转!!"
			game.stunt_toast_time = 2.4
			game.stunt_toast_col = Color("ffbe58")
	if float(c.hp) <= 0.0:
		var ep := nd.position + Vector3.UP * 0.85 if is_instance_valid(nd) else at
		if is_instance_valid(nd): nd.queue_free()
		cruisers.remove_at(ci)
		if game:
			if game.fx:
				game.fx.ko_shatter(ep, "ff6e28")
				game.fx.pulse(ep, "ff9e38", 13.5)
				game.fx.burst(ep, "ff7a2e", 34, 2.0)
				game.fx.smoke(ep + Vector3.UP * 0.9, "2c2624", 1.55)
			if game.sound:
				game.sound.play_3d("break", ep, -4.5, 0.60, 220.0)
				game.sound.play_3d("gong", ep, -6.5, 0.56, 200.0)
			game.shake = maxf(game.shake, 0.24)
			game.stunt_toast = "击毁镜海警用截击车!!  通缉热度飙升 (+45 币)"
			game.stunt_toast_time = 2.8
			game.stunt_toast_col = Color("ffe278")
			game.award_credits(45, "", false)
			report_crime("explosion", ep, 1)
			if world.life:
				world.life.disturb(ep, 45.0, "blast", game.fx, game.sound)
				world.life.knockdown_in_radius(ep, 8.5, game.fx, game.sound)
	return true

func hit_heli_ray(origin: Vector3, dir: Vector3, max_dist: float, dmg: float) -> Dictionary:
	if heli.is_empty() or bool(heli.get("crashing", false)): return {"hit": false}
	var center: Vector3 = Vector3(heli.pos) + Vector3.UP * 1.45
	var ray := center - origin
	var depth := ray.dot(dir)
	if depth < 1.0 or depth > max_dist: return {"hit": false}
	var perp := (ray - dir * depth).length()
	if perp <= 3.9:
		var hit_pt := origin + dir * depth
		damage_heli(dmg, hit_pt)
		return {"hit": true, "pos": hit_pt}
	return {"hit": false}

func damage_heli(dmg: float, at: Vector3) -> bool:
	if heli.is_empty() or bool(heli.get("crashing", false)): return false
	heli.hp = maxf(0.0, float(heli.hp) - dmg)
	if game:
		if game.duel: game.duel.hit_mark = 0.24
		if game.fx:
			game.fx.burst(at, "ffcf64", 16, 1.35)
			game.fx.number(at + Vector3.UP * 0.8, roundi(dmg), "ffe278", dmg >= 45.0, "直升机 ")
		if game.sound:
			game.sound.play_3d("hit", at, -7.5, 1.24, 240.0)
	if float(heli.hp) <= 0.0:
		heli.crashing = true
		heli.crash_t = 2.6
		heli.crash_vel = Vector3(rng.randf_range(-9.0, 9.0), -5.0, rng.randf_range(-9.0, 9.0))
		if is_instance_valid(heli.get("cone")): (heli.cone as Node3D).visible = false
		if is_instance_valid(heli.get("spot")): (heli.spot as Light3D).light_energy = 0.0
		if game:
			if game.fx:
				game.fx.ko_shatter(at, "ff7a2e")
				game.fx.pulse(at, "ff9e38", 16.0)
				game.fx.burst(at, "ff6e28", 38, 2.2)
				game.fx.smoke(at, "2c2624", 1.8)
			if game.sound:
				game.sound.play("break", -4.5, 0.56)
				game.sound.play("gong", -6.0, 0.52)
			game.shake = maxf(game.shake, 0.28)
			game.stunt_toast = "击落镜海武装警用直升机!!  (+150 币)"
			game.stunt_toast_time = 3.2
			game.stunt_toast_col = Color("ffe278")
			game.award_credits(150, "", false)
		return true
	return true

func _build_cruiser_body(parent: Node3D) -> Dictionary:
	for entry in _cruiser_parts:
		var part := MeshInstance3D.new()
		part.mesh = entry[1]
		part.position = entry[2]
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		part.visibility_range_end = 420.0
		parent.add_child(part)
	var red_mat := StandardMaterial3D.new()
	red_mat.albedo_color = Color("ff2c38"); red_mat.roughness = 0.14; red_mat.emission_enabled = true; red_mat.emission = Color("ff2838"); red_mat.emission_energy_multiplier = 4.6
	var blue_mat := StandardMaterial3D.new()
	blue_mat.albedo_color = Color("2c8eff"); blue_mat.roughness = 0.14; blue_mat.emission_enabled = true; blue_mat.emission = Color("2c8eff"); blue_mat.emission_energy_multiplier = 4.6
	var kit := LIGHTBAR_SCENE.instantiate() as Node3D
	kit.name = "PoliceLightbarPro"
	for mn in kit.find_children("*", "MeshInstance3D", true, false):
		var mi := mn as MeshInstance3D
		if not mi or not mi.mesh: continue
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.visibility_range_end = 360.0
		for s in mi.mesh.get_surface_count():
			var sm := mi.mesh.surface_get_material(s)
			if sm is StandardMaterial3D:
				var sn := sm.resource_name.to_lower()
				if "lightred" in sn:
					mi.set_surface_override_material(s, red_mat)
				elif "lightblue" in sn:
					mi.set_surface_override_material(s, blue_mat)
	parent.add_child(kit)
	var sh := art.blob(parent, Vector2(3.72, 6.48), true)
	sh.position.y = 0.05
	return {"red_m": red_mat, "blue_m": blue_mat}

func spawn_roadblock_ahead(player_pos: Vector3, fwd2: Vector2) -> bool:
	if not roadblock.is_empty(): return false
	var dir := fwd2.normalized() if fwd2.length_squared() > 0.01 else Vector2(0.0, -1.0)
	var right := Vector2(-dir.y, dir.x)
	var ctr2 := Vector2(player_pos.x, player_pos.z) + dir * 34.0
	var gh: float = world.height(ctr2)
	if gh <= Island.SEA + 0.8 or world.slope(ctr2).y < 0.85 or world.road_distance(ctr2) > 9.5 or world.blocked(ctr2, gh + 0.6, 2.2):
		return false
	var root := art.node(self, Vector3(ctr2.x, gh, ctr2.y))
	var yaw := atan2(-dir.x, -dir.y)
	root.rotation.y = yaw
	var mats_list: Array = []
	var car_nodes: Array = []
	for side: float in [-1.0, 1.0]:
		var cn := art.node(root, Vector3(side * 3.1, 0.04, 0.0))
		cn.rotation.y = side * 1.18  # Angled GTA police V-barricade across the boulevard!
		mats_list.append(_build_cruiser_body(cn))
		car_nodes.append(cn)
	# Sculpted GTA tubular-steel police saw-horse barricade + reflective traffic cones bridging the cruisers!
	var cones: Array = []
	var bar_inst := BARRICADE_SCENE.instantiate() as Node3D
	bar_inst.name = "PoliceBarricadePro"
	bar_inst.position = Vector3(0.0, 0.0, 1.45)
	for mn in bar_inst.find_children("*", "MeshInstance3D", true, false):
		var mi := mn as MeshInstance3D
		if mi:
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mi.visibility_range_end = 300.0
	root.add_child(bar_inst)
	cones.append(bar_inst)
	for cx: float in [-5.8, -1.65, 1.65, 5.8]:
		var co := ROAD_CONE_SCENE.instantiate() as Node3D
		co.name = "RoadConePro"
		co.position = Vector3(cx, 0.0, 1.45)
		for mn in co.find_children("*", "MeshInstance3D", true, false):
			var mi := mn as MeshInstance3D
			if mi:
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				mi.visibility_range_end = 240.0
		root.add_child(co)
		cones.append(co)
	var rlight := OmniLight3D.new()
	rlight.position = Vector3(0.0, 2.2, 0.5)
	rlight.light_color = Color("ff2838")
	rlight.light_energy = 4.6
	rlight.omni_range = 24.0
	rlight.distance_fade_enabled = true
	rlight.distance_fade_begin = 68.0
	rlight.distance_fade_length = 24.0
	rlight.shadow_enabled = false
	root.add_child(rlight)
	roadblock = {
		"root": root, "center": ctr2, "yaw": yaw, "cars": car_nodes,
		"mats": mats_list, "cones": cones, "light": rlight, "breached": false,
	}
	_deploy_officer(ctr2 + right * 2.2)
	if game and game.stunt_toast_time <= 0.2:
		game.stunt_toast = "警告 · 镜海警方已在前方布设拦截路障!!"
		game.stunt_toast_time = 2.6
		game.stunt_toast_col = Color("ff5c5c")
	return true

func _has_los(from_xz: Vector2, from_y: float, to_xz: Vector2, to_y: float) -> bool:
	var dist := from_xz.distance_to(to_xz)
	var a3 := Vector3(from_xz.x, from_y, from_xz.y)
	var b3 := Vector3(to_xz.x, to_y, to_xz.y)
	if game and game.interiors and game.interiors.ray_blocked(a3, b3):
		return false
	if game and game.duel and not game.duel.unobstructed(a3, b3):
		return false
	if dist < 2.2: return true
	var steps := clampi(int(dist / 2.2), 3, 28)
	for i in range(1, steps):
		var t := float(i) / float(steps)
		var p := from_xz.lerp(to_xz, t)
		var y := lerpf(from_y, to_y, t)
		if world.blocked(p, y, 0.35) or world.tree_blocked(p, y, 0.35):
			return false
	return true

func police_can_see(at: Vector3) -> bool:
	if stars <= 0: return false
	var p2 := Vector2(at.x, at.z)
	for c in cruisers:
		var nd: Node3D = c.get("node")
		if not is_instance_valid(nd): continue
		var cp: Vector2 = c.pos
		if cp.distance_to(p2) < 52.0 and _has_los(cp, nd.position.y + 1.4, p2, at.y + 1.2):
			return true
	if not heli.is_empty() and not bool(heli.get("crashing", false)):
		var hpos: Vector3 = heli.pos
		var indoor: bool = game != null and game.interiors != null and not game.interiors.current_interior.is_empty()
		if not indoor and not world.underwater_active and Vector2(hpos.x, hpos.z).distance_to(p2) < 74.0 and _has_los(Vector2(hpos.x, hpos.z), hpos.y - 0.8, p2, at.y + 1.2):
			return true
	if game and game.duel:
		for foe in game.duel.foes:
			if is_instance_valid(foe) and foe.hp > 0.0 and foe.has_meta("police_unit"):
				if foe.flat().distance_to(p2) < 44.0 and _has_los(foe.flat(), foe.position.y + 1.4, p2, at.y + 1.2):
					return true
	return false

func resolve_cruiser_collision(xz: Vector2, alt: float, radius: float, is_car: bool) -> Dictionary:
	var out := xz
	var hit_any := false
	var hit_car_pos := Vector3.ZERO
	for ci in cruisers.size():
		var c: Dictionary = cruisers[ci]
		var nd: Node3D = c.get("node")
		if not is_instance_valid(nd): continue
		var cp: Vector2 = c.pos
		if absf(alt - nd.position.y) > 2.6: continue
		var hit_r := radius + (1.75 if is_car else 1.45)
		var diff := out - cp
		var d2 := diff.length_squared()
		if d2 < hit_r * hit_r and d2 > 0.0001:
			var d := sqrt(d2)
			var n := diff / d
			out = cp + n * hit_r
			hit_any = true
			hit_car_pos = nd.position
			if is_car:
				# Real momentum transfer: knock cruiser slightly back & spin out!
				var push_c := world.slide(cp, -n * 0.65, nd.position.y + 0.35, 1.55)
				c.pos = push_c
				nd.position.x = push_c.x; nd.position.z = push_c.y
				c.speed = minf(float(c.speed), 3.0)
				c.spin_t = maxf(float(c.get("spin_t", 0.0)), 0.45)
	if not is_car and not roadblock.is_empty() and not bool(roadblock.get("breached", false)):
		var ctr2: Vector2 = roadblock.center
		if absf(alt - world.height(ctr2)) < 2.8:
			var rdiff := out - ctr2
			var rd := rdiff.length()
			var rmin := 4.4 + radius
			if rd < rmin and rd > 0.001:
				out = ctr2 + (rdiff / rd) * rmin
				hit_any = true
				hit_car_pos = Vector3(ctr2.x, alt, ctr2.y)
	return {"hit": hit_any, "pos": out, "car_pos": hit_car_pos}

func resolve_roadblock_breach(car_pos: Vector3, car_speed: float) -> float:
	if roadblock.is_empty() or bool(roadblock.breached): return 0.0
	var ctr2: Vector2 = roadblock.center
	var cp2 := Vector2(car_pos.x, car_pos.z)
	var dist_rb := cp2.distance_to(ctr2)
	if dist_rb < 5.6 and absf(car_pos.y - world.height(ctr2)) < 4.5:
		# Below 12 m/s (43 km/h) the barricade stops the car solidly instead of exploding at walking speed!
		if absf(car_speed) < 12.0:
			var push_n := (cp2 - ctr2).normalized() if dist_rb > 0.05 else Vector2(0.0, 1.0)
			var out_p := world.slide(ctr2 + push_n * 5.65, Vector2.ZERO, car_pos.y + 0.35, 1.25)
			if game and game.car:
				game.car.position.x = out_p.x; game.car.position.z = out_p.y
				game.car.speed *= -0.25
				game.pos = out_p
			return 4.5
		roadblock.breached = true
		if game.fx:
			game.fx.burst(car_pos + Vector3.UP * 0.9, "ffbe58", 28, 1.8)
			game.fx.pulse(car_pos + Vector3.UP * 0.5, "6ef8ff", 9.0)
		if game.sound:
			game.sound.play("break", -6.5, 0.72)
		# Launch both roadblock cruisers physically outward in root-local coordinates (ZERO rotated-axis sideways fly!)
		roadblock["breach_t"] = 0.85
		var vels: Array = []
		var yaw_v: Array = []
		var fwd := Vector2(-sin(float(game.car.yaw)), -cos(float(game.car.yaw))) if game.car else Vector2.UP
		var right := Vector2(-fwd.y, fwd.x)
		var rb_root: Node3D = roadblock.get("root", null)
		var inv_b := rb_root.global_basis.transposed() if is_instance_valid(rb_root) else Basis.IDENTITY
		for i in (roadblock.cars as Array).size():
			var side := -1.0 if i == 0 else 1.0
			var v2 := (right * side * 9.5 + fwd * 4.5)
			vels.append(inv_b * Vector3(v2.x, 0.0, v2.y))
			yaw_v.append(side * 2.2)
		roadblock["breach_vels"] = vels
		roadblock["breach_yaws"] = yaw_v
		game.stunt_toast = "冲破警方路障!!  +150 风币"
		game.stunt_toast_time = 2.6
		game.stunt_toast_col = Color("ffe278")
		game.award_credits(150, "", false)
		return maxf(14.0, absf(car_speed) * 0.65)
	return 0.0

func _cruiser_surface_y(xz: Vector2, ref_y: float) -> float:
	var gh: float = float(world.height(xz))
	if world.map_id == Island.MapId.PACIFIC and world.in_city(xz) and xz.distance_to(Island.CITY) < 68.0:
		gh += 0.19
	var dh: float = float(world.deck_height(xz, ref_y))
	return maxf(gh, dh)

func _spawn_cruiser(player_pos: Vector3):
	var max_cruisers := 1 if stars <= 2 else 2
	if cruisers.size() >= max_cruisers: return
	var p2 := Vector2(player_pos.x, player_pos.z)
	var sp_xz := Vector2.INF
	for try_i in 18:
		var ang := float(try_i) * (TAU / 18.0) + rng.randf_range(-0.12, 0.12)
		var dist := rng.randf_range(38.0, 58.0)
		var cand := p2 + Vector2(cos(ang), sin(ang)) * dist
		var gh: float = _cruiser_surface_y(cand, player_pos.y + 4.0)
		if gh <= Island.SEA + 0.8 or world.slope(cand).y < 0.84: continue
		if world.blocked(cand, gh + 0.5, 2.6): continue
		if game and game.interiors and game.interiors.visible and game.interiors.camera_blocked(Vector3(cand.x, gh + 1.0, cand.y)): continue
		if world.story and world.story.visible and bool(world.story.resolve_prop_collision(cand, gh + 0.5, 2.6).get("hit", false)): continue
		if game and game.metropolis and game.metropolis.visible and game.metropolis.slide_body(cand, gh + 0.5, 2.6).distance_squared_to(cand) > 0.01: continue
		var overlaps := false
		for oc in cruisers:
			if Vector2(oc.pos).distance_to(cand) < 12.0:
				overlaps = true; break
		if overlaps: continue
		sp_xz = cand
		break
	if not sp_xz.is_finite(): return
	var sy0: float = _cruiser_surface_y(sp_xz, player_pos.y + 4.0)
	var root := art.node(self, Vector3(sp_xz.x, sy0 + 0.04, sp_xz.y))
	var cmats := _build_cruiser_body(root)
	var red_mat: StandardMaterial3D = cmats.red_m
	var blue_mat: StandardMaterial3D = cmats.blue_m
	var sl := OmniLight3D.new()
	sl.position = Vector3(0., 1.85, 0.12)
	sl.light_color = Color("ff2c38")
	sl.light_energy = 3.8
	sl.omni_range = 18.0
	sl.omni_attenuation = 1.2
	sl.distance_fade_enabled = true
	sl.distance_fade_begin = 60.0
	sl.distance_fade_length = 24.0
	sl.shadow_enabled = false
	root.add_child(sl)
	var to_p := (p2 - sp_xz).normalized()
	var yaw := atan2(-to_p.x, -to_p.y)
	root.rotation.y = yaw
	cruisers.append({
		"node": root, "pos": sp_xz, "yaw": yaw, "speed": 14.0,
		"red_m": red_mat, "blue_m": blue_mat, "light": sl,
		"deployed": false, "deploy_cd": 1.2,
		"hp": 120.0, "max_hp": 120.0, "tire_blown": false, "spin_t": 0.0,
	})

func _deploy_officer(near_xz: Vector2):
	if not game or not game.duel: return
	var cap := clampi(stars, 1, 4)
	if _count_police_officers() >= cap: return
	var p2: Vector2 = game.pos
	var away_dir := (near_xz - p2)
	away_dir = away_dir.normalized() if away_dir.length_squared() > 0.01 else Vector2.UP
	var anchor := near_xz if near_xz.distance_to(p2) >= 18.0 else (p2 + away_dir * 20.0)
	for ti in 8:
		var ang := float(ti) * (TAU / 8.0)
		var cand := anchor + Vector2(cos(ang), sin(ang)) * 3.8
		if cand.distance_to(p2) < 15.0: continue
		var gh: float = world.height(cand)
		if gh <= Island.SEA + 0.5 or world.blocked(cand, gh, 0.7) or world.tree_blocked(cand, gh, 0.7): continue
		if game.interiors and game.interiors.visible and game.interiors.is_inside_any(Vector3(cand.x, gh + 0.5, cand.y)): continue
		var kind := 1 if (stars >= 3 and ti % 2 == 1) else 0
		var bot = game.duel.spawn(-1, kind, cand)
		bot.max_hp = 85.0 + float(stars) * 18.0
		bot.hp = bot.max_hp
		bot.alert = true
		bot.set_meta("police_unit", true)
		if game.fx:
			game.fx.pulse(bot.position + Vector3.UP * 0.6, "46a8ff", 5.8)
		break

func tick(dt: float, player_pos: Vector3):
	if not is_enabled():
		if stars > 0: clear_wanted()
		return
	time += dt
	dispatch_cd = maxf(0.0, dispatch_cd - dt)
	_roadblock_cd = maxf(0.0, _roadblock_cd - dt)
	_heli_respawn_cd = maxf(0.0, _heli_respawn_cd - dt)
	_cruiser_respawn_cd = maxf(0.0, _cruiser_respawn_cd - dt)
	_siren_audio_cd = maxf(0.0, _siren_audio_cd - dt)
	_heli_audio_cd = maxf(0.0, _heli_audio_cd - dt)
	if stars <= 0:
		heat = maxf(0.0, heat - dt * 0.18)
		return

	var indoor: bool = game.interiors != null and not game.interiors.current_interior.is_empty()
	# Dispatch pursuit units ONLY while actively spotted (NEVER teleport-spawn cops in front of an escaping player!)
	var max_cruisers := 1 if stars <= 2 else 2
	if cruisers.size() < max_cruisers and not evading and seen_cd > 0.0 and _cruiser_respawn_cd <= 0.0:
		_spawn_cruiser(player_pos)
	if stars >= 4 and heli.is_empty() and not evading and seen_cd > 0.0 and _heli_respawn_cd <= 0.0:
		spawn_heli(player_pos)
	var p2 := Vector2(player_pos.x, player_pos.z)
	if stars >= 3 and roadblock.is_empty() and not evading and seen_cd > 0.0 and _roadblock_cd <= 0.0 and game.driving and absf(game.car.speed) > 10.0:
		var fwd_c := Vector2(-sin(game.car.yaw), -cos(game.car.yaw))
		if spawn_roadblock_ahead(player_pos, fwd_c):
			_roadblock_cd = 26.0
	if not roadblock.is_empty():
		var rdist := p2.distance_to(Vector2(roadblock.center))
		if rdist > 140.0:
			_clear_roadblock()
		else:
			var rphase := int(floorf(time * 6.4)) % 2 == 0
			for bm in roadblock.mats:
				(bm.red_m as StandardMaterial3D).emission_energy_multiplier = 6.4 if rphase else 0.35
				(bm.blue_m as StandardMaterial3D).emission_energy_multiplier = 0.35 if rphase else 6.4
			var rl: OmniLight3D = roadblock.light
			if is_instance_valid(rl):
				rl.light_color = Color("ff2838") if rphase else Color("288cff")
			if float(roadblock.get("breach_t", 0.0)) > 0.0:
				roadblock.breach_t = maxf(0.0, float(roadblock.breach_t) - dt)
				var damp := clampf(float(roadblock.breach_t) / 0.85, 0.0, 1.0)
				var bvels: Array = roadblock.get("breach_vels", [])
				var byaws: Array = roadblock.get("breach_yaws", [])
				for i in (roadblock.cars as Array).size():
					var cn: Node3D = roadblock.cars[i]
					if is_instance_valid(cn) and i < bvels.size():
						cn.position += Vector3(bvels[i]) * damp * dt
						cn.rotation.y += float(byaws[i]) * damp * dt
			if rdist < 58.0 and not bool(roadblock.get("breached", false)) and not indoor and not world.underwater_active:
				var rb_c: Vector2 = roadblock.center
				if _has_los(rb_c, world.height(rb_c) + 1.5, p2, player_pos.y + 1.2):
					seen_cd = maxf(seen_cd, 1.5)

	var any_spotted := false
	var stealth_mult := 0.38 if (not game.driving and game.stealth_hidden) else (0.65 if (not game.driving and game.crouching) else 1.0)
	var phase := int(floorf(time * 5.8)) % 2 == 0
	siren_flash = 1.0 if phase else 0.0
	var p_vel: Vector2 = Vector2(-sin(float(game.car.yaw)), -cos(float(game.car.yaw))) * float(game.car.speed) if bool(game.driving) else Vector2(game.velocity)
	var p_right: Vector2 = Vector2(-p_vel.y, p_vel.x).normalized() if p_vel.length_squared() > 1.0 else Vector2.RIGHT

	# 1. Drive & Animate Pursuing Mirror City Police Cruisers (Coordinated Left/Right Pincer Interception!)
	for ci in range(cruisers.size() - 1, -1, -1):
		var c: Dictionary = cruisers[ci]
		var nd: Node3D = c.node
		if not is_instance_valid(nd):
			cruisers.remove_at(ci); continue
		var cpos: Vector2 = c.pos
		var dist := cpos.distance_to(p2)
		if dist > 135.0:
			nd.queue_free(); cruisers.remove_at(ci); _cruiser_respawn_cd = 14.0; continue
		# Flash alternating red/blue lightbar & siren OmniLight!
		(c.red_m as StandardMaterial3D).emission_energy_multiplier = 6.2 if phase else 0.35
		(c.blue_m as StandardMaterial3D).emission_energy_multiplier = 0.35 if phase else 6.2
		var sl: OmniLight3D = c.light
		sl.light_color = Color("ff2838") if phase else Color("288cff")
		sl.light_energy = 4.2 if dist < 95.0 else 0.0
		# Coordinated pincer target: lead player trajectory & flank opposite sides!
		var flank_side := -1.0 if ci % 2 == 0 else 1.0
		var lead_pt := p2 + p_vel * clampf(dist / 36.0, 0.15, 0.85) + p_right * (flank_side * (5.2 if dist > 16.0 else 2.6))
		var to_p := lead_pt - cpos
		var dir := to_p.normalized() if to_p.length_squared() > 0.25 else Vector2.UP
		var want_yaw := atan2(-dir.x, -dir.y)
		var yaw: float = lerp_angle(float(c.yaw), want_yaw, minf(1.0, dt * 3.8))
		var target_spd := (24.0 + float(stars) * 2.5) if dist > 15.0 else (0.0 if dist < 11.5 else 8.0)
		if float(c.get("spin_t", 0.0)) > 0.0:
			c.spin_t = maxf(0.0, float(c.spin_t) - dt)
			yaw += dt * 4.6 * (1.0 if ci % 2 == 0 else -1.0)
			target_spd = 7.5
			if game.fx and Engine.get_physics_frames() % 3 == 0:
				game.fx.smoke(nd.position + Vector3.UP * 0.45, "c0c8d0", 0.85)
				game.fx.burst(nd.position + Vector3.UP * 0.25, "ffbe58", 4, 0.9)
		elif bool(c.get("tire_blown", false)):
			target_spd *= 0.62
			yaw += sin(time * 7.5 + float(ci)) * dt * 1.4
		var spd: float = move_toward(float(c.speed), target_spd, dt * (26.0 if target_spd < 1.0 else 14.0))
		var fwd := Vector2(-sin(yaw), -cos(yaw))
		var next_p: Vector2 = world.slide(cpos, fwd * spd * dt, nd.position.y + 0.35, 1.55)
		if game and game.interiors and game.interiors.visible:
			next_p = game.interiors.slide_player(next_p, nd.position.y + 0.45, 1.55)
		if world.story and world.story.visible:
			var sc_r: Dictionary = world.story.resolve_prop_collision(next_p, nd.position.y + 0.45, 1.55)
			if bool(sc_r.get("hit", false)): next_p = Vector2(sc_r.pos)
		if game and game.metropolis and game.metropolis.visible:
			next_p = game.metropolis.slide_body(next_p, nd.position.y + 0.45, 1.55)
		# Keep pursuing cruisers physically separated, then re-project via world.slide() so cruisers NEVER get shoved inside buildings!
		for oj in cruisers.size():
			if oj == ci: continue
			var op2: Vector2 = cruisers[oj].pos
			var sep := next_p - op2
			var sd := sep.length()
			if sd < 5.4:
				var sn2 := sep / maxf(0.01, sd) if sd > 0.01 else Vector2(1.0 if ci % 2 == 0 else -1.0, 0.0)
				next_p = world.slide(op2 + sn2 * 5.4, Vector2.ZERO, nd.position.y + 0.35, 1.55)
		# Tightened deck ref_cy (+0.25m) prevents under-bridge upward snapping + enforces slope/gravity!
		var ref_cy := nd.position.y + 0.25
		var nh: float = _cruiser_surface_y(next_p, ref_cy)
		var cur_h: float = _cruiser_surface_y(cpos, ref_cy)
		var step_ok := nh <= nd.position.y + 0.95 or world.slope(next_p).y >= 0.62
		if nh > Island.SEA + 0.4 and step_ok:
			cpos = next_p
			cur_h = nh
		c.pos = cpos; c.yaw = yaw; c.speed = spd
		var targ_y := maxf(cur_h, Island.SEA + 0.4) + 0.04
		var final_y := targ_y if targ_y >= nd.position.y - 0.35 else maxf(targ_y, nd.position.y - 18.0 * dt)
		nd.position = Vector3(cpos.x, final_y, cpos.y)
		# Align cruiser smoothly to terrain/bridge slope so wheels never bury or float on hills!
		var sn_c: Vector3 = world.deck_normal(cpos, ref_cy) if world.deck_height(cpos, ref_cy) > world.height(cpos) - 0.5 else world.slope(cpos)
		var f3_c := Vector3(-sin(yaw), 0.0, -cos(yaw))
		var r3_c := f3_c.cross(sn_c).normalized()
		if r3_c.length_squared() < 0.01: r3_c = Vector3(cos(yaw), 0.0, -sin(yaw))
		var sf3_c: Vector3 = sn_c.cross(r3_c).normalized()
		nd.basis = nd.basis.slerp(Basis(r3_c, sn_c, -sf3_c), minf(1.0, dt * 10.0)).orthonormalized()
		# Deploy Peacekeeper Enforcers ONLY when cruiser has slowed down cleanly & is not spinning out!
		c.deploy_cd = maxf(0.0, float(c.deploy_cd) - dt)
		if dist < 22.0 and absf(spd) < 4.5 and float(c.get("spin_t", 0.0)) <= 0.0 and float(c.deploy_cd) <= 0.0:
			c.deploy_cd = 14.0
			_deploy_officer(cpos)
		if dist < (14.0 if indoor else 46.0) * stealth_mult and _has_los(cpos, nd.position.y + 1.4, p2, player_pos.y + 1.2):
			any_spotted = true
		if ci == 0 and _siren_audio_cd <= 0.0 and dist < 115.0 and game.sound:
			_siren_audio_cd = 1.45
			game.sound.play_3d("horn", nd.position + Vector3.UP * 1.8, -10.5, 1.58 if phase else 1.26, 130.0)

	# 1b. Animate & Track 4–5★ Tactical Police Gunship Helicopter (Volumetric Searchlight LOS + 5★ Tracer Fire + Crash Physics!)
	if not heli.is_empty():
		var hroot: Node3D = heli.root
		if not is_instance_valid(hroot):
			heli = {}
		else:
			if is_instance_valid(heli.main_rotor):
				(heli.main_rotor as Node3D).rotation.y += dt * (11.0 if bool(heli.crashing) else 26.0)
			if is_instance_valid(heli.tail_rotor):
				(heli.tail_rotor as Node3D).rotation.x += dt * 38.0
			var hstrobe: OmniLight3D = heli.strobe
			if is_instance_valid(hstrobe):
				hstrobe.light_color = Color("ff2838") if phase else Color("288cff")
			if bool(heli.crashing):
				heli.crash_t = float(heli.crash_t) - dt
				var cvel: Vector3 = Vector3(heli.crash_vel) + Vector3(0.0, -17.5 * dt, 0.0)
				var npos: Vector3 = Vector3(heli.pos) + cvel * dt
				heli.crash_vel = cvel; heli.pos = npos
				hroot.position = npos
				hroot.rotation.y += dt * 5.2
				hroot.rotation.z += dt * 2.1
				if game.fx and Engine.get_physics_frames() % 3 == 0:
					game.fx.smoke(npos + Vector3.UP * 1.4, "241f1d", 1.35)
					game.fx.burst(npos + Vector3.UP * 1.2, "ff7a2e", 6, 1.2)
				var ground_h: float = maxf(Island.SEA, maxf(float(world.height(Vector2(npos.x, npos.z))), float(world.deck_height(Vector2(npos.x, npos.z), npos.y + 2.0))))
				if game.interiors and game.interiors.visible:
					ground_h = maxf(ground_h, float(game.interiors.floor_height(Vector2(npos.x, npos.z), npos.y + 2.0)))
				var hit_bldg: bool = world.blocked(Vector2(npos.x, npos.z), npos.y, 2.2)
				if npos.y <= ground_h + 1.8 or hit_bldg or float(heli.crash_t) <= 0.0:
					if game.fx:
						game.fx.ko_shatter(npos, "ff6e28")
						game.fx.pulse(npos, "ff9e38", 18.0)
						game.fx.burst(npos, "ff7a2e", 42, 2.4)
					if game.sound:
						game.sound.play_3d("break", npos, -4.0, 0.50, 260.0)
					if world.life:
						world.life.disturb(npos, 52.0, "blast", game.fx, game.sound)
						world.life.knockdown_in_radius(npos, 10.0, game.fx, game.sound)
					_clear_heli()
					_heli_respawn_cd = 28.0
			else:
				# Track last-known position while player is evading / indoors / underwater (no omniscient wallhack lock!)
				if not evading and not indoor and not world.underwater_active:
					heli["last_known"] = player_pos
				var track_p: Vector3 = heli.get("last_known", player_pos)
				var track_xz := Vector2(track_p.x, track_p.z)
				heli.orbit_a = float(heli.orbit_a) + dt * 0.42
				var orbit_r := 25.0 if stars == 4 else 21.0
				var oa: float = float(heli.orbit_a)
				var goal_xz := track_xz + Vector2(cos(oa), sin(oa)) * orbit_r + (p_vel * 0.35 if (not evading and not indoor) else Vector2.ZERO)
				var cur_hp: Vector3 = heli.pos
				var floor_clear := maxf(Island.SEA, maxf(world.footing(goal_xz, 4.2), world.deck_height(goal_xz, cur_hp.y + 45.0)))
				for ho: Vector2 in [Vector2(9.0, 0.0), Vector2(-9.0, 0.0), Vector2(0.0, 9.0), Vector2(0.0, -9.0)]:
					floor_clear = maxf(floor_clear, world.footing(goal_xz + ho, 3.8))
				var goal_y := maxf(track_p.y + 18.5, floor_clear + 16.5)
				# Climb over Mirror City skyscrapers & Ferris Wheel so gunship NEVER slices straight through buildings!
				while goal_y < 145.0 and (world.blocked(goal_xz, goal_y, 3.6) or (game.metropolis and game.metropolis.visible and game.metropolis.slide_body(goal_xz, goal_y, 3.6).distance_squared_to(goal_xz) > 0.01)):
					goal_y += 10.0
				var raw_next := cur_hp.lerp(Vector3(goal_xz.x, goal_y, goal_xz.y), 1.0 - exp(-dt * 2.6))
				var delta_h := raw_next - cur_hp
				var max_step := 42.0 * dt
				if delta_h.length() > max_step:
					delta_h = delta_h.normalized() * max_step
				var next_hp := cur_hp + delta_h
				if world.blocked(Vector2(next_hp.x, next_hp.z), next_hp.y, 3.2):
					next_hp.y = maxf(next_hp.y, cur_hp.y + 14.0 * dt)
					next_hp.x = lerpf(cur_hp.x, next_hp.x, 0.25)
					next_hp.z = lerpf(cur_hp.z, next_hp.z, 0.25)
				var move_v := (next_hp - cur_hp) / maxf(0.001, dt)
				heli.pos = next_hp
				hroot.position = next_hp
				var to_pl := Vector2(player_pos.x - next_hp.x, player_pos.z - next_hp.z)
				var to_tr := Vector2(track_p.x - next_hp.x, track_p.z - next_hp.z)
				var want_hyaw := atan2(-to_tr.x, -to_tr.y) if to_tr.length_squared() > 1.0 else hroot.rotation.y
				hroot.rotation.y = lerp_angle(hroot.rotation.y, want_hyaw, minf(1.0, dt * 3.2))
				hroot.rotation.x = lerpf(hroot.rotation.x, clampf(-move_v.length() * 0.009, -0.22, 0.08), minf(1.0, dt * 4.0))
				hroot.rotation.z = lerpf(hroot.rotation.z, clampf(sin(oa) * 0.14, -0.18, 0.18), minf(1.0, dt * 4.0))
				# Aim FLIR volumetric searchlight cone directly onto player outdoors (or sweep last-known zone if hidden/evading!)
				var gimbal: Node3D = heli.gimbal
				var cone_mi: MeshInstance3D = heli.cone
				var cone_mat: ShaderMaterial = heli.cone_mat
				var aim_pt := (player_pos + Vector3.UP * 0.8) if (not indoor and not evading and not world.underwater_active) else (track_p + Vector3(cos(time * 1.4) * 18.0, 0.0, sin(time * 1.4) * 18.0))
				if is_instance_valid(gimbal):
					var gpos := gimbal.global_position
					if gpos.distance_squared_to(aim_pt) > 2.0:
						gimbal.look_at(aim_pt, Vector3.UP)
					var beam_len := clampf(gpos.distance_to(aim_pt), 8.0, 48.0)
					if is_instance_valid(cone_mi):
						cone_mi.scale = Vector3(1.0, beam_len, 1.0)
						cone_mi.position = Vector3(0.0, 0.0, -beam_len * 0.5)
					if cone_mat:
						cone_mat.set_shader_parameter("intensity", 1.15 if not indoor else 0.58)
				if float(heli.hp) < float(heli.max_hp) * 0.55 and game.fx and Engine.get_physics_frames() % 4 == 0:
					game.fx.smoke(next_hp + Vector3.UP * 2.1, "2a2422", 1.15)
				if _heli_audio_cd <= 0.0 and game.sound and to_pl.length() < 120.0:
					_heli_audio_cd = 0.28
					game.sound.play_3d("step", next_hp, -9.5, 0.42, 165.0)
				if not indoor and not world.underwater_active and to_pl.length() < 74.0 and _has_los(Vector2(next_hp.x, next_hp.z), next_hp.y - 0.8, p2, player_pos.y + 1.2):
					any_spotted = true
					if stars >= 5 and game.duel:
						heli.fire_cd = maxf(0.0, float(heli.fire_cd) - dt)
						if float(heli.fire_cd) <= 0.0:
							heli.fire_cd = 2.6
							var muzzle: Vector3 = gimbal.global_position if is_instance_valid(gimbal) else next_hp
							var sdir := (player_pos + Vector3.UP * 0.9 - muzzle).normalized()
							game.duel.shoot(muzzle, sdir * 34.0, false, 14.0, "ff4a31", true)
							if game.fx: game.fx.muzzle_flash(muzzle, sdir, "ff6842", 0.55)
							if game.sound: game.sound.play_3d("rapid", muzzle, -9.0, 0.85, 220.0)

	# 2. Check active Police Officers' Line of Sight, recycle stranded distant units (>125m) & Close-Range GTA «BUSTED» Arrest Loop!
	var officer_close := false
	if game.duel:
		for foe in game.duel.foes.duplicate():
			if is_instance_valid(foe) and foe.hp > 0.0 and foe.has_meta("police_unit"):
				var fd: float = foe.flat().distance_to(p2)
				if fd > 125.0:
					game.duel.foes.erase(foe)
					foe.queue_free()
					continue
				if fd < 42.0 * stealth_mult and _has_los(foe.flat(), foe.position.y + 1.4, p2, player_pos.y + 1.2):
					any_spotted = true
				if fd < 4.2 and absf(foe.position.y - player_pos.y) < 2.8 and not indoor and _has_los(foe.flat(), foe.position.y + 1.4, p2, player_pos.y + 1.2):
					officer_close = true
	var cur_spd: float = absf(float(game.car.speed)) if bool(game.driving) else (absf(float(game.boat.speed)) if bool(game.boating) else float(game.velocity.length()))
	var arrestable: bool = not indoor and not game.climbing and not game.gliding and not game.swimming and not (game.driving and (game.car.aero_mode or game.car.airborne)) and (game.grounded or game.driving or game.boating)
	if officer_close and arrestable and cur_spd < 2.8 and game.mode == game.Mode.PLAY:
		arrest_progress = minf(1.0, arrest_progress + dt / 2.2)
		if arrest_progress >= 1.0:
			arrest_progress = 0.0
			if game.has_method("trigger_busted"):
				game.trigger_busted()
			return
	else:
		arrest_progress = maxf(0.0, arrest_progress - dt * 0.85)

	# 3. Authentic GTA Line-of-Sight Cooldown & Escape Reward!
	if any_spotted:
		evading = false
		seen_cd = 2.5
		evade_timer = evade_duration
	else:
		seen_cd = maxf(0.0, seen_cd - dt)
		if seen_cd <= 0.0:
			evading = true
			evade_timer = maxf(0.0, evade_timer - dt)
			if evade_timer <= 0.0:
				var bonus := stars * 120
				clear_wanted("甩脱镜海追捕！通缉解除 +%d 币" % bonus)
				game.award_credits(bonus, "", false)
