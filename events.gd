extends Node3D

const Art = preload("res://platform/render/art.gd")
const Island = preload("res://island.gd")
const Foe = preload("res://games/skywake/sentinel.gd")
const CITIZEN_SCENE = preload("res://assets/chars/muyu_pro.glb")
const CAR_SCENE = preload("res://assets/vehicles/supercar.glb")
const CHEST_SCENE = preload("res://assets/props/camp_chest_pro.glb")
const SKY_PAD_SCENE = preload("res://assets/props/sky_launch_pad_pro.glb")
const BEACON_SCENE = preload("res://assets/props/waypoint_beacon_pro.glb")
const SKY_RING_SCENE = preload("res://assets/props/sky_ring_gate_pro.glb")
const RUNE_PYLON_SCENE = preload("res://assets/props/rune_pylon_pro.glb")
const CITY_RACE_GATE_SCENE = preload("res://assets/props/city_race_gate_pro.glb")
const ANIME_SHADER = preload("res://shaders/anime_char.gdshader")
static var _pylon_accent_mats := {}

const OUTER_BOSSES = [
	{"name": "翡翠潮汐巨像", "paint": "0ee8b8", "paint_name": "翡翠幻彩漆", "credits": 260, "accent": "4ef8c8"},
	{"name": "镜海天穹机神", "paint": "cfe8ff", "paint_name": "星际液态银", "credits": 260, "accent": "7cf4ff"},
	{"name": "极光冰焰巨像", "paint": "42e8ff", "paint_name": "极光冰焰涂装", "credits": 300, "accent": "68f8ff"},
	{"name": "赤龙焚天机皇", "paint": "ff641c", "paint_name": "赤龙烈焰金", "credits": 300, "accent": "ff9238"},
	{"name": "樱海垂星守望", "paint": "ff88c6", "paint_name": "樱霞流光粉", "credits": 260, "accent": "ffaad6"},
]

var game: Node
var art := Art.new()
var rng := RandomNumberGenerator.new()
var time := 0.0

# 1. 5 Unlockable Outer-Continent Fast-Travel Waypoint Beacons + World Bosses!
var outer_beacons: Array[Dictionary] = []
var unlocked_outer: Array[int] = []
var outer_bosses: Array[Dictionary] = []
var defeated_bosses: Array[int] = []
var unlocked_paints: Array[String] = []
var active_boss := {}

# 2. 6 Glowing Aerial Wind-Ring Glider Boost Gates!
var sky_rings: Array[Dictionary] = []
var ring_combo := 0
var ring_combo_timer := 0.0

# 3. Dynamic Open-World Random Event A: Crimson Distress Flare Rescue!
var rescue := {} # {"active", "pos", "root", "citizen", "foes", "total", "timer"}

# 4. Dynamic Open-World Random Event B: Impromptu Highway Street-Race Rival!
var street := {} # {"state": "challenge"|"racing", "rival_node", "rival_dist", "goal_dist", "goal_node", "player_start_dist", "timer"}
var _rival_meshes: Array = []

# 5. Mirror City Playability: 6 Rooftop Sky-Jump Pads, 6 Golden Rooftop Stash Chests & Neon Boulevard Circuit!
var city_pads: Array[Dictionary] = []
var city_chests: Array[Dictionary] = []
var city_chests_found := 0
var city_circuit := {} # {"active", "gate", "gates", "gate_node", "time"}
var city_best_time := 0.0

var world_event_cd := 32.0
var _flare_acc := 0.0
var prop_root: Node3D
var _beam_shader: Shader = null

func _get_beam_shader() -> Shader:
	if _beam_shader == null:
		_beam_shader = preload("res://shaders/beam_pillar.gdshader")
	return _beam_shader

func setup(owner: Node):
	game = owner
	name = "OpenWorldEvents"
	rng.seed = 314159
	rebuild()

func rebuild():
	if is_instance_valid(prop_root): prop_root.queue_free()
	prop_root = Node3D.new()
	prop_root.name = "EventProps"
	add_child(prop_root)
	outer_beacons.clear()
	outer_bosses.clear()
	active_boss = {}
	sky_rings.clear()
	city_pads.clear()
	city_chests.clear()
	city_chests_found = 0
	clear_active_events()
	if game and game.progress:
		unlocked_outer = game.progress.outer_beacons.duplicate()
		defeated_bosses = game.progress.defeated_bosses.duplicate()
		unlocked_paints = game.progress.unlocked_paints.duplicate()
	_build_outer_beacons()
	_build_outer_boss_arenas()
	_build_sky_rings()
	_build_mirror_city_playground()
	# Distance-cull & disable shadow casting across all static EventProps (slashes off-horizon & shadow draws!)
	for mi_n in prop_root.find_children("*", "MeshInstance3D", true, false):
		var mi := mi_n as MeshInstance3D
		if not mi: continue
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if mi.visibility_range_end <= 0.0:
			var aabb_sz := mi.get_aabb().size.length()
			mi.visibility_range_end = 480.0 if aabb_sz < 16.0 else 2400.0

func clear_active_events():
	if rescue.get("active", false):
		if is_instance_valid(rescue.get("root")): (rescue.root as Node3D).queue_free()
		for f in rescue.get("foes", []):
			if is_instance_valid(f):
				if game and game.duel: game.duel.foes.erase(f)
				(f as Node3D).queue_free()
	rescue = {}
	if not street.is_empty():
		if is_instance_valid(street.get("rival_node")): (street.rival_node as Node3D).queue_free()
		if is_instance_valid(street.get("goal_node")): (street.goal_node as Node3D).queue_free()
	street = {}
	if not city_circuit.is_empty():
		if is_instance_valid(city_circuit.get("gate_node")): (city_circuit.gate_node as Node3D).queue_free()
	city_circuit = {}

# ----------------------------------------------------------------------
# 1. 5 Outer-Continent Fast-Travel Waypoint Beacons
# ----------------------------------------------------------------------
func _build_outer_beacons():
	var world: Island = game.world
	var beam_sh := _get_beam_shader()
	for i in Island.OUTER_ISLES.size():
		var isle: Dictionary = Island.OUTER_ISLES[i]
		var ip: Vector2 = isle.pos
		var gh: float = world.height(ip)
		var pos3 := Vector3(ip.x, maxf(gh, Island.SEA + 4.0), ip.y)
		var root := art.node(prop_root, pos3)
		var unlocked := i in unlocked_outer
		var b_inst := BEACON_SCENE.instantiate() as Node3D
		b_inst.name = "WaypointBeaconPro"
		for mn in b_inst.find_children("*", "MeshInstance3D", true, false):
			var mi := mn as MeshInstance3D
			if mi:
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				mi.visibility_range_end = 1200.0
		root.add_child(b_inst)
		var core := b_inst.find_child("CrystalCore", true, false) as Node3D
		if unlocked and core:
			for cn in core.find_children("*", "MeshInstance3D", true, false):
				(cn as MeshInstance3D).material_override = art.paint("5ef8ff", 3.6)
			if core is MeshInstance3D: (core as MeshInstance3D).material_override = art.paint("5ef8ff", 3.6)
		var bmat := ShaderMaterial.new()
		bmat.shader = beam_sh
		bmat.set_shader_parameter("col", Vector3(0.32, 0.96, 1.0) if unlocked else Vector3(1.0, 0.74, 0.28))
		var beam := art.mesh_node(root, art.shapes.tube, bmat, Vector3.UP * 88.0)
		beam.scale = Vector3(1.35, 176.0, 1.35)
		beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		beam.visibility_range_end = 1600.0
		outer_beacons.append({
			"id": i, "name": String(isle.name), "xz": ip, "pos": pos3,
			"root": root, "beacon": b_inst, "gem": core, "ring": core, "beam_mat": bmat,
			"unlocked": unlocked,
		})

func unlock_outer_beacon(idx: int):
	if idx < 0 or idx >= outer_beacons.size(): return
	var b: Dictionary = outer_beacons[idx]
	if b.unlocked: return
	b.unlocked = true
	if idx not in unlocked_outer: unlocked_outer.append(idx)
	if game and game.progress and idx not in game.progress.outer_beacons:
		game.progress.outer_beacons.append(idx)
	(b.beam_mat as ShaderMaterial).set_shader_parameter("col", Vector3(0.32, 0.96, 1.0))
	var gn: Node3D = b.gem as Node3D
	if is_instance_valid(gn):
		if gn is MeshInstance3D:
			(gn as MeshInstance3D).material_override = art.paint("5ef8ff", 3.6)
		else:
			for cn in gn.find_children("*", "MeshInstance3D", true, false):
				(cn as MeshInstance3D).material_override = art.paint("5ef8ff", 3.6)
	game.fx.pulse(Vector3(b.pos) + Vector3.UP * 1.2, "64fbff", 14.0)
	game.fx.burst(Vector3(b.pos) + Vector3.UP * 4.5, "84ffeb", 28, 1.8)
	game.sound.play("gong", -8., 1.15)
	game.award_credits(100, "外岛传送点解锁 · %s  (M 地图直达)" % String(b.name), true, Color("6ef8ff"))
	if game: game.save()

func _build_outer_boss_arenas():
	var world: Island = game.world
	for i in Island.OUTER_ISLES.size():
		var isle: Dictionary = Island.OUTER_ISLES[i]
		var cfg: Dictionary = OUTER_BOSSES[i % OUTER_BOSSES.size()]
		var bp: Vector2 = Vector2(isle.pos) + Vector2(68.0, -52.0)
		var gh: float = maxf(world.height(bp), Island.SEA + 4.0)
		var arena_r := art.node(prop_root, Vector3(bp.x, gh, bp.y))
		var accent := String(cfg.accent)
		# Crisp 12-segment slope-hugging energy perimeter rail (pitched point-to-point!) + grounded sanctuary pylons!
		var seg_r := 25.0
		var ring_pts: Array[Vector3] = []
		for si in 12:
			var a := float(si) * TAU / 12.0
			var sx := sin(a) * seg_r
			var sz := cos(a) * seg_r
			var sh := maxf(world.height(bp + Vector2(sx, sz)), Island.SEA + 1.0) - gh
			ring_pts.append(Vector3(sx, sh + 0.22, sz))
		for si in 12:
			var a := float(si) * TAU / 12.0
			var pa: Vector3 = ring_pts[si]
			var pb: Vector3 = ring_pts[(si + 1) % 12]
			var mid := (pa + pb) * 0.5
			var diff := pb - pa
			var seg_len := diff.length()
			if seg_len > 0.1:
				var rail := art.piece(arena_r, "box", mid, Vector3(0.22, 0.10, seg_len), accent, 2.2)
				# Local-space basis alignment (NEVER call global look_at_from_position() with local mid/pb!)
				var dir_l := diff / seg_len
				var right_l := dir_l.cross(Vector3.UP).normalized()
				if right_l.length_squared() < 0.01: right_l = Vector3.RIGHT
				var up_l := right_l.cross(dir_l).normalized()
				rail.basis = Basis(right_l * 0.22, up_l * 0.10, -dir_l * seg_len)
				rail.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				rail.visibility_range_end = 780.0
			if si % 2 == 0:
				var px := sin(a) * (seg_r + 1.1)
				var pz := cos(a) * (seg_r + 1.1)
				var p_world := bp + Vector2(px, pz)
				var ph_min := world.height(p_world)
				for ox_p: float in [-0.9, 0.9]:
					for oz_p: float in [-0.9, 0.9]:
						ph_min = minf(ph_min, world.height(p_world + Vector2(ox_p, oz_p)))
				var ph := maxf(ph_min, Island.SEA + 1.0) - gh - 0.12
				if not _pylon_accent_mats.has(accent):
					var am := StandardMaterial3D.new()
					am.albedo_color = Color(accent)
					am.metallic = 0.12
					am.roughness = 0.14
					am.emission_enabled = true
					am.emission = Color(accent)
					am.emission_energy_multiplier = 2.4
					_pylon_accent_mats[accent] = am
				var am_mat: StandardMaterial3D = _pylon_accent_mats[accent]
				var pyl := RUNE_PYLON_SCENE.instantiate() as Node3D
				pyl.name = "RunePylonPro"
				pyl.position = Vector3(px, ph, pz)
				pyl.rotation.y = a
				pyl.scale = Vector3.ONE * 1.15
				for mn in pyl.find_children("*", "MeshInstance3D", true, false):
					var mi := mn as MeshInstance3D
					if not mi or not mi.mesh: continue
					mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
					mi.visibility_range_end = 780.0
					for s in mi.mesh.get_surface_count():
						var sm := mi.mesh.surface_get_material(s)
						if sm is StandardMaterial3D and "pylonglow" in sm.resource_name.to_lower():
							mi.set_surface_override_material(s, am_mat)
				arena_r.add_child(pyl)
				art.piece(arena_r, "box", Vector3(px, ph - 1.1, pz), Vector3(1.65, 2.3, 1.65), "34404e")
		outer_bosses.append({
			"id": i, "isle_name": String(isle.name), "name": String(cfg.name),
			"paint": String(cfg.paint), "paint_name": String(cfg.paint_name),
			"credits": int(cfg.credits), "accent": accent,
			"xz": bp, "pos": Vector3(bp.x, gh, bp.y), "ring": arena_r,
			"foe": null, "defeated": i in defeated_bosses,
		})

func spawn_outer_boss(idx: int) -> bool:
	if idx < 0 or idx >= outer_bosses.size(): return false
	var ob: Dictionary = outer_bosses[idx]
	if ob.defeated or is_instance_valid(ob.foe): return false
	var f: Foe = game.duel.spawn(-5, 2, Vector2(ob.xz), false, false)
	f.max_hp = 420.0
	f.hp = 420.0
	f.scale = Vector3.ONE * 2.35
	f.set_meta("outer_boss_id", idx)
	f.set_meta("outer_boss_name", String(ob.name))
	var aura := art.piece(f, "ring", Vector3(0., 1.8, 0.), Vector3(2.4, 0.25, 2.4), String(ob.accent), 3.6)
	aura.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ob.foe = f
	active_boss = ob
	game.fx.pulse(f.position + Vector3.UP * 1.5, String(ob.accent), 18.0)
	game.sound.play_3d("gong", f.position, -3., 0.72, 220.0)
	game.trigger_boss_intro(String(ob.name), "外岛镇岛领主苏醒 · 击败解锁传奇漆面「%s」" % String(ob.paint_name), Color(String(ob.accent)))
	if game.headless_test:
		game.notify("外岛镇岛领主现身 · %s  (击败解锁传奇漆面: %s)" % [String(ob.name), String(ob.paint_name)], 4.5)
	return true

# ----------------------------------------------------------------------
# 2. 6 Glowing Aerial Sky-Ring Glider Boost Gates!
# ----------------------------------------------------------------------
func _build_sky_rings():
	var cfgs := [
		{"name": "风铃湾晴空环", "pos": Vector3(-55.0, 118.0, 465.0), "yaw": 0.22},
		{"name": "浮岛瀑流风环", "pos": Vector3(-165.0, 166.0, 290.0), "yaw": 0.45},
		{"name": "镜海天际云环", "pos": Vector3(440.0, 142.0, 110.0), "yaw": -0.65},
		{"name": "丹枫峡谷滑翔环", "pos": Vector3(-760.0, 128.0, 260.0), "yaw": 0.88},
		{"name": "翡翠大桥冲霄环", "pos": Vector3(1980.0, 134.0, 195.0), "yaw": 1.52},
		{"name": "垂星云海极速环", "pos": Vector3(12.0, 212.0, -980.0), "yaw": 0.05},
	]
	for ri in cfgs.size():
		var cfg: Dictionary = cfgs[ri]
		var p3: Vector3 = cfg.pos
		if game and game.world:
			p3.y = maxf(game.world.height(Vector2(p3.x, p3.z)) + 42.0, p3.y)
		var root := art.node(prop_root, p3)
		root.rotation.y = float(cfg.yaw)
		# Monumental 2-node 14m sculpted aerodynamic slipstream flight portal!
		var gate_inst := SKY_RING_SCENE.instantiate() as Node3D
		gate_inst.name = "SkyRingGatePro"
		for mn in gate_inst.find_children("*", "MeshInstance3D", true, false):
			var mi := mn as MeshInstance3D
			if mi:
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				mi.visibility_range_end = 1100.0
		root.add_child(gate_inst)
		var spokes := gate_inst.find_child("RingRotor", true, false) as Node3D
		var was_cleared: bool = game != null and game.progress != null and (ri in game.progress.sky_rings)
		sky_rings.append({
			"id": ri, "name": String(cfg.name), "pos": p3, "node": root, "gate": gate_inst, "spokes": spokes,
			"cleared": was_cleared, "cd": 0.0,
		})

# ----------------------------------------------------------------------
# 2b. Mirror City Playability: 6 Sky-Jump Launch Pads + 6 Golden Rooftop Chests + Neon Circuit!
# ----------------------------------------------------------------------
func _build_mirror_city_playground():
	var world: Island = game.world
	if world.map_id != Island.MapId.PACIFIC: return
	var c: Vector2 = Island.CITY
	if world.height(c) < Island.SEA + 1.0: return
	# 6 Glowing Sidewalk/Plaza-Corner Sky-Jump Launch Pads flush atop Mirror Plaza slab (+0.19m) & clear of planters/bollards/traffic!
	var pad_offsets := [
		Vector2(-19.5,  38.0),
		Vector2( 19.5,  38.0),
		Vector2(-19.5, -38.0),
		Vector2(-39.0,  19.5),
		Vector2( 39.0,  19.5),
		Vector2( 19.5, -39.0),
	]
	for i in pad_offsets.size():
		var pxz: Vector2 = c + pad_offsets[i]
		var gh: float = world.height(pxz)
		if gh < Island.SEA + 1.0: continue
		var p3 := Vector3(pxz.x, gh + 0.19, pxz.y)
		var root := art.node(prop_root, p3)
		var pad_inst := SKY_PAD_SCENE.instantiate() as Node3D
		pad_inst.name = "SkyLaunchPadPro"
		for mn in pad_inst.find_children("*", "MeshInstance3D", true, false):
			var mi := mn as MeshInstance3D
			if mi:
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				mi.visibility_range_end = 240.0
		root.add_child(pad_inst)
		var ring2 := pad_inst.find_child("PadTurbine", true, false) as Node3D
		city_pads.append({"xz": pxz, "pos": p3, "node": root, "pad": pad_inst, "ring2": ring2, "cd": 0.0})

	# 6 Gleaming Golden Rooftop Stash Chests placed cleanly on real solid skyscraper rooftops!
	if world.city_rooftops.is_empty(): return
	var candidates: Array[Dictionary] = []
	for rt in world.city_rooftops:
		var rp: Vector3 = rt.pos
		var d := Vector2(rp.x, rp.z).distance_to(c)
		if d >= 62.0 and d <= 210.0 and float(rt.h) <= 78.0:
			candidates.append(rt)
	if candidates.is_empty(): candidates = world.city_rooftops.duplicate()
	var step := maxi(1, candidates.size() / 6)
	var picked := 0
	var idx := 0
	var beam_mat := ShaderMaterial.new()
	beam_mat.shader = _get_beam_shader()
	beam_mat.set_shader_parameter("col", Vector3(1.0, 0.84, 0.36))
	while picked < 6 and idx < candidates.size():
		var rt: Dictionary = candidates[idx]
		idx += step
		# Offset rooftop chest 3.4m diagonally off center so arcology_c comm spire NEVER impales the chest!
		var rpos: Vector3 = Vector3(rt.pos) + Vector3(3.4, 0.0, 3.4)
		var root := art.node(prop_root, rpos + Vector3.UP * 0.12)
		var ch_inst := CHEST_SCENE.instantiate() as Node3D
		ch_inst.name = "RooftopChestPro"
		ch_inst.scale = Vector3.ONE * 1.24
		for mn in ch_inst.find_children("*", "MeshInstance3D", true, false):
			var mi := mn as MeshInstance3D
			if mi:
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				mi.visibility_range_end = 380.0
		root.add_child(ch_inst)
		var ch_lid := ch_inst.find_child("Lid", true, false) as Node3D
		var halo := art.piece(root, "ring", Vector3(0., 2.15, 0.), Vector3(2.4, 0.18, 2.4), "ffe278", 3.4)
		var spire := art.mesh_node(root, art.shapes.tube, beam_mat, Vector3.UP * 20.0)
		spire.scale = Vector3(0.85, 40.0, 0.85)
		for m in [halo, spire]:
			m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			m.visibility_range_end = 380.0
		var already_found: bool = game != null and game.progress != null and (picked in game.progress.city_chests)
		if already_found:
			if ch_lid: ch_lid.rotation.x = -1.55
			halo.visible = false
			spire.visible = false
			city_chests_found += 1
		city_chests.append({
			"id": picked, "pos": rpos + Vector3.UP * 0.8, "node": root, "chest": ch_inst, "lid": ch_lid, "halo": halo, "spire": spire, "found": already_found,
		})
		picked += 1

func start_city_circuit() -> bool:
	if not game or not game.world or game.world.map_id != Island.MapId.PACIFIC:
		if game: game.notify("镜海霓虹巡回赛仅在苍穹风屿（镜海都会）开放", 2.4)
		return false
	if game.racing or not street.is_empty():
		game.notify("请先完成或取消当前竞速后再开启霓虹巡回赛", 2.4)
		return false
	if game.wanted and game.wanted.stars > 0:
		game.notify("通缉状态无法开启霓虹巡回赛，请先甩脱追捕！", 2.4)
		return false
	if game.missions and not String(game.missions.active_job).is_empty():
		game.notify("请先完成当前派单任务后再开启霓虹巡回赛", 2.4)
		return false
	var c: Vector2 = Island.CITY
	var gates: Array[Vector2] = [
		c + Vector2(  0.0,  96.0),
		c + Vector2(108.0,  96.0),
		c + Vector2(108.0, -108.0),
		c + Vector2(  0.0, -108.0),
		c + Vector2(-108.0, -108.0),
		c + Vector2(-108.0,  96.0),
		c + Vector2(  0.0,  26.0),
	]
	if not city_circuit.is_empty() and is_instance_valid(city_circuit.get("gate_node")):
		(city_circuit.gate_node as Node3D).queue_free()
	var gnode := art.node(prop_root)
	var gate_inst := CITY_RACE_GATE_SCENE.instantiate() as Node3D
	gate_inst.name = "CityRaceGatePro"
	for mn in gate_inst.find_children("*", "MeshInstance3D", true, false):
		var mi := mn as MeshInstance3D
		if mi:
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mi.visibility_range_end = 900.0
	gnode.add_child(gate_inst)
	city_circuit = {"active": true, "gate": 0, "gates": gates, "gate_node": gnode, "time": 0.0}
	_place_city_circuit_gate()
	game.sound.play("gong", -9., 1.24)
	game.stunt_toast = "镜海霓虹巡回赛 START!! 穿越 7 道霓虹门 (开车或滑翔皆可!)"
	game.stunt_toast_time = 3.2
	game.stunt_toast_col = Color("6ef8ff")
	return true

func cancel_city_circuit(reason := ""):
	if not city_circuit.get("active", false): return
	if is_instance_valid(city_circuit.get("gate_node")):
		(city_circuit.gate_node as Node3D).queue_free()
	city_circuit = {}
	if not reason.is_empty() and game:
		game.notify(reason, 2.4)

func current_waypoint() -> Vector2:
	if city_circuit.get("active", false):
		var gates: Array = city_circuit.get("gates", [])
		var gi: int = int(city_circuit.get("gate", 0))
		if gi >= 0 and gi < gates.size():
			return Vector2(gates[gi])
	if not street.is_empty() and String(street.get("state", "")) == "racing":
		return Vector2(street.goal_xz)
	if rescue.get("active", false):
		return Vector2(rescue.xz)
	return Vector2.INF

func _place_city_circuit_gate():
	if not city_circuit.get("active", false): return
	var idx: int = int(city_circuit.gate)
	var gates: Array = city_circuit.gates
	var gp: Vector2 = gates[idx]
	var nxt: Vector2 = gates[mini(idx + 1, gates.size() - 1)]
	var dir := (nxt - gp).normalized() if nxt.distance_to(gp) > 1.0 else Vector2.UP
	var gn: Node3D = city_circuit.gate_node
	gn.position = Vector3(gp.x, game.world.height(gp), gp.y)
	gn.rotation.y = atan2(-dir.x, -dir.y)

# ----------------------------------------------------------------------
# 3. Random Event A: 「红色信号弹 · 岛民遇险救援」
# ----------------------------------------------------------------------
func trigger_rescue(spot_xz := Vector2.INF) -> bool:
	if rescue.get("active", false): return false
	var world: Island = game.world
	var p2 := spot_xz
	if not p2.is_finite():
		var fwd := Vector2.UP.rotated(-game.yaw)
		for attempt in 20:
			var cand: Vector2 = game.pos + fwd.rotated(rng.randf_range(-0.65, 0.65)) * rng.randf_range(75.0, 140.0)
			var h := world.height(cand)
			if h > Island.SEA + 2.2 and world.slope(cand).y > 0.78 and not world.blocked(cand, h, 2.0):
				p2 = cand
				break
	if not p2.is_finite():
		p2 = Island.START + Vector2(-42.0, -76.0)
	var gh := world.height(p2)
	var pos3 := Vector3(p2.x, gh, p2.y)
	var root := art.node(prop_root, pos3)

	# Towering Crimson Distress Flare Pillar visible from 450m (preloaded shader — ZERO PSO hitch!)
	var fmat := ShaderMaterial.new()
	fmat.shader = preload("res://shaders/beam_pillar.gdshader")
	fmat.set_shader_parameter("col", Vector3(1.0, 0.24, 0.22))
	fmat.set_shader_parameter("gain", 1.85)
	fmat.set_shader_parameter("alpha_mul", 0.62)
	fmat.set_shader_parameter("pulse_speed", 8.5)
	var flare_beam := art.mesh_node(root, art.shapes.tube, fmat, Vector3.UP * 56.0)
	flare_beam.scale = Vector3(1.4, 112.0, 1.4)
	flare_beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var flare_orb := art.piece(root, "orb", Vector3(0.4, 0.28, 0.6), Vector3(0.42, 0.42, 0.42), "ff362e", 5.5)
	flare_orb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	# Stranded high-poly anime citizen waving for help!
	var cit_shad := art.blob(root, Vector2(0.94, 0.94))
	cit_shad.position.y = 0.045
	var cit: Node3D = CITIZEN_SCENE.instantiate()
	cit.scale = Vector3.ONE * 0.965
	for mi_n in cit.find_children("*", "MeshInstance3D", true, false):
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
			sm.shader = ANIME_SHADER if use_a else preload("res://shaders/anime_char_opaque.gdshader")
			sm.set_shader_parameter("has_tex", src_m.albedo_texture != null)
			if src_m.albedo_texture: sm.set_shader_parameter("albedo_tex", src_m.albedo_texture)
			if use_a: sm.set_shader_parameter("use_alpha", true)
			var mtype := 3 if ("eye" in mlow or "highlight" in mlow) else (2 if "hair" in mlow else (1 if ("skin" in mlow or "face" in mlow or "body" in mlow) else 0))
			sm.set_shader_parameter("albedo_tint", src_m.albedo_color * (Color(1.12, 0.84, 0.56) if mtype == 0 else Color.WHITE))
			sm.set_shader_parameter("mat_type", mtype)
			sm.set_shader_parameter("rough_val", 0.56)
			sm.set_shader_parameter("rim_strength", 0.34)
			mi.set_surface_override_material(s, sm)
	var cit_ap: AnimationPlayer = null
	var aps := cit.find_children("*", "AnimationPlayer", true, false)
	if not aps.is_empty():
		cit_ap = aps[0] as AnimationPlayer
		cit_ap.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
		for aname in cit_ap.get_animation_list():
			if "idle" in String(aname).to_lower():
				var anim := cit_ap.get_animation(aname)
				if anim: anim.loop_mode = Animation.LOOP_LINEAR
				cit_ap.play(aname)
				cit_ap.advance(0.0)
				break
	var cit_skel: Skeleton3D = null
	var cskels := cit.find_children("*", "Skeleton3D", true, false)
	if not cskels.is_empty(): cit_skel = cskels[0] as Skeleton3D
	root.add_child(cit)

	# Spawn 3 Rogue Ambush Mechs encircling the stranded islander (terrain/obstacle-validated)!
	var ambush_foes: Array = []
	for k in 3:
		var ang := float(k) * TAU / 3.0 + 0.4
		var raw_fp := p2 + Vector2(cos(ang), sin(ang)) * 6.8
		var fp: Vector2 = game.safe_spot(raw_fp, 1.4, 2.4)
		if not fp.is_finite(): fp = p2 + Vector2(cos(ang), sin(ang)) * 4.8
		var f: Foe = game.duel.spawn(-4, k % 2, fp, false, false)
		f.hp = 68.0
		f.max_hp = 68.0
		f.set_meta("event_rescue", true)
		ambush_foes.append(f)

	rescue = {
		"active": true, "xz": p2, "pos": pos3, "root": root, "citizen": cit,
		"ap": cit_ap, "skel": cit_skel,
		"arm_r": cit_skel.find_bone("J_Bip_R_UpperArm") if cit_skel else -1,
		"elb_r": cit_skel.find_bone("J_Bip_R_LowerArm") if cit_skel else -1,
		"arm_l": cit_skel.find_bone("J_Bip_L_UpperArm") if cit_skel else -1,
		"elb_l": cit_skel.find_bone("J_Bip_L_LowerArm") if cit_skel else -1,
		"foes": ambush_foes, "total": 3, "timer": 110.0,
	}
	game.fx.pulse(pos3 + Vector3.UP * 0.5, "ff4a3e", 16.0, Vector3.UP)
	game.sound.play("orb", -10., 0.72)
	game.notify("红色信号弹升空!! 岛民遭遇机甲围困 · 前往赤红光柱救援 (+150 币)", 4.6)
	return true

func _complete_rescue():
	if not rescue.get("active", false): return
	var pos3: Vector3 = rescue.pos
	game.fx.pulse(pos3 + Vector3.UP * 0.8, "ffdc86", 14.0)
	game.fx.burst(pos3 + Vector3.UP * 2.0, "6ef8ff", 32, 1.9)
	game.hp = game.max_hp()
	game.stamina = 100.0
	game.sound.play("gong", -8., 1.18)
	game.sound.play("upgrade", -8.)
	game.award_credits(150, "岛民救援成功! 生命体力全满", true, Color("ffdc86"))
	if game.has_method("save"): game.save()
	if is_instance_valid(rescue.get("root")): (rescue.root as Node3D).queue_free()
	rescue = {}
	world_event_cd = 45.0

func on_foe_eliminated(foe: Foe):
	if foe.has_meta("outer_boss_id"):
		var bid: int = int(foe.get_meta("outer_boss_id"))
		if bid >= 0 and bid < outer_bosses.size():
			var ob: Dictionary = outer_bosses[bid]
			ob.defeated = true
			ob.foe = null
			if bid not in defeated_bosses: defeated_bosses.append(bid)
			if String(ob.paint) not in unlocked_paints: unlocked_paints.append(String(ob.paint))
			if game and game.progress:
				if bid not in game.progress.defeated_bosses: game.progress.defeated_bosses.append(bid)
				if String(ob.paint) not in game.progress.unlocked_paints: game.progress.unlocked_paints.append(String(ob.paint))
				game.progress.car_custom_paint = String(ob.paint)
			if active_boss.get("id", -1) == bid: active_boss = {}
			game.car.apply_custom_paint(String(ob.paint))
			game.fx.pulse(foe.position + Vector3.UP * 1.5, String(ob.accent), 24.0)
			game.fx.burst(foe.position + Vector3.UP * 3.0, "ffdc86", 48, 2.4)
			game.sound.play("gong", -6., 1.22)
			game.sound.play("upgrade", -6.)
			game.award_credits(int(ob.credits), "讨伐 %s! 解锁并装备传奇漆面「%s」" % [String(ob.name), String(ob.paint_name)], true, Color("ffdc86"))
			if game: game.save()
		return
	if not rescue.get("active", false): return
	var flist: Array = rescue.foes
	if foe in flist:
		flist.erase(foe)
		if flist.is_empty():
			_complete_rescue()

# ----------------------------------------------------------------------
# 4. Random Event B: 「即兴街头飙车挑衅」 (600m Highway Street Sprint!)
# ----------------------------------------------------------------------
func _ensure_rival_meshes():
	if not _rival_meshes.is_empty(): return
	var tmp: Node3D = CAR_SCENE.instantiate()
	for mi_n in tmp.find_children("*", "MeshInstance3D", true, false):
		var mi := mi_n as MeshInstance3D
		if mi and mi.mesh:
			_rival_meshes.append([mi.name, mi.mesh, mi.position])
	tmp.free()

func trigger_street_race() -> bool:
	if not street.is_empty(): return false
	var world: Island = game.world
	var total_len: float = world.track.get_baked_length()
	var base_d: float = world.track.get_closest_offset(game.car.flat() if game.driving else game.pos)
	var p_a: Vector2 = world.track.sample_baked(base_d)
	var p_b: Vector2 = world.track.sample_baked(fposmod(base_d + 6.0, total_len))
	var t_fwd := (p_b - p_a).normalized()
	var car_fwd := Vector2(-sin(game.car.yaw), -cos(game.car.yaw)) if game.driving else t_fwd
	var dir_sign := 1.0 if car_fwd.dot(t_fwd) >= 0.0 else -1.0
	_ensure_rival_meshes()
	var r_node := art.node(prop_root)
	var paint_mat := art.paint("ffbe28", 0., "lacquer")
	for entry in _rival_meshes:
		var part := MeshInstance3D.new()
		part.mesh = entry[1]
		part.position = entry[2]
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		part.visibility_range_end = 560.0
		var pname := String(entry[0]).to_lower()
		if "body" in pname or "paint" in pname or "hood" in pname or "door" in pname or "fender" in pname:
			part.material_override = paint_mat
		r_node.add_child(part)
	# Sleek wheelbase-tucked electric magenta underglow (ZERO tire impaling!) + real projector/taillight emissives!
	for sx: float in [-0.74, 0.74]:
		var ug := art.piece(r_node, "box", Vector3(sx, 0.14, 0.15), Vector3(0.06, 0.04, 1.72), "ff32a8", 4.5)
		ug.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var hl_m := StandardMaterial3D.new()
	hl_m.albedo_color = Color("fff8d6"); hl_m.emission_enabled = true; hl_m.emission = Color("fff8d6"); hl_m.emission_energy_multiplier = 4.6
	var tl_m := StandardMaterial3D.new()
	tl_m.albedo_color = Color("ff2440"); tl_m.emission_enabled = true; tl_m.emission = Color("ff2440"); tl_m.emission_energy_multiplier = 4.4
	for ch_m in r_node.find_children("*", "MeshInstance3D", true, false):
		var cmi := ch_m as MeshInstance3D
		if not cmi or not cmi.mesh: continue
		for s in cmi.mesh.get_surface_count():
			var sm := cmi.mesh.surface_get_material(s)
			if sm is StandardMaterial3D:
				var sn := sm.resource_name.to_lower()
				if "projector" in sn or "headlight" in sn: cmi.set_surface_override_material(s, hl_m)
				elif "taillight" in sn or "brake" in sn: cmi.set_surface_override_material(s, tl_m)

	var start_d := fposmod(base_d + 10.0 * dir_sign, total_len)
	_place_on_track(r_node, start_d, -2.6 * dir_sign)
	if dir_sign < 0.0: r_node.rotation.y = wrapf(r_node.rotation.y + PI, -PI, PI)
	street = {
		"state": "challenge",
		"rival_node": r_node, "goal_node": null,
		"rival_dist": start_d, "player_prog": 0.0, "rival_prog": 0.0,
		"race_len": 600.0, "start_d": base_d, "goal_xz": Vector2.ZERO,
		"timer": 18.0, "rival_spd": 26.0, "dir_sign": dir_sign,
	}
	game.sound.play("horn", -8., 1.18)
	game.notify("街头车神「夜影」发起挑衅!! 鸣笛(左键)或提速即刻开启 600m 环海对决 (+180 币)", 4.6)
	return true

static func clear_caches():
	_pylon_accent_mats.clear()

func _exit_tree():
	art.clear()
	_rival_meshes.clear()

func accept_street_race():
	if street.is_empty() or String(street.state) != "challenge": return
	var world: Island = game.world
	var total_len: float = world.track.get_baked_length()
	var base_d: float = world.track.get_closest_offset(game.car.flat())
	var dir_sign: float = float(street.get("dir_sign", 1.0))
	var goal_d := fposmod(base_d + float(street.race_len) * dir_sign, total_len)
	var gp2: Vector2 = world.track.sample_baked(goal_d)
	var gp_next: Vector2 = world.track.sample_baked(fposmod(goal_d + 6.0 * dir_sign, total_len))
	var g_fwd := (gp_next - gp2).normalized()
	var gh := maxf(world.height(gp2), world.deck_height(gp2, world.height(gp2) + 18.0))
	# Luminous Sculpted Golden-Cyan Street Sprint Finish Arch Gate (city_race_gate_pro.glb)!
	var gnode := art.node(prop_root, Vector3(gp2.x, gh, gp2.y))
	gnode.rotation.y = atan2(-g_fwd.x, -g_fwd.y)
	var gate_inst := CITY_RACE_GATE_SCENE.instantiate() as Node3D
	gate_inst.scale = Vector3(1.08, 1.06, 1.08)
	for gn in gate_inst.find_children("*", "MeshInstance3D", true, false):
		var gmi := gn as MeshInstance3D
		if gmi: gmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	gnode.add_child(gate_inst)
	street.state = "racing"
	street.start_d = base_d
	street.rival_dist = fposmod(base_d + 8.0 * dir_sign, total_len)
	street.rival_prog = 8.0
	street.player_prog = 0.0
	street.goal_node = gnode
	street.goal_xz = gp2
	street.timer = 48.0
	game.sound.play("gong", -9., 1.25)
	game.stunt_toast = "街头即兴飙车 START!! 率先冲过 600m 终点拱门!"
	game.stunt_toast_time = 2.6
	game.stunt_toast_col = Color("ffdc86")

func _place_on_track(node: Node3D, dist_val: float, lane_off: float):
	var world: Island = game.world
	var total_len: float = world.track.get_baked_length()
	var d0 := fposmod(dist_val, total_len)
	var p0: Vector2 = world.track.sample_baked(d0)
	var p1: Vector2 = world.track.sample_baked(fposmod(d0 + 5.0, total_len))
	var fwd := (p1 - p0).normalized()
	var right := Vector2(fwd.y, -fwd.x)
	var p2 := p0 + right * lane_off
	var cur_y := node.position.y if node.position.length_squared() > 1.0 else world.height(p2)
	var gh := maxf(world.height(p2), world.deck_height(p2, cur_y + 2.5))
	node.position = Vector3(p2.x, gh + 0.02, p2.y)
	var up_n := world.deck_normal(p2, cur_y + 2.5) if world.deck_height(p2, cur_y + 2.5) > world.height(p2) - 0.5 else world.slope(p2)
	var fwd3 := Vector3(fwd.x, 0.0, fwd.y).normalized()
	var right3 := fwd3.cross(up_n).normalized()
	if right3.length_squared() < 0.01: right3 = Vector3(right.x, 0.0, right.y).normalized()
	var aligned_fwd := up_n.cross(right3).normalized()
	node.basis = Basis(right3, up_n, -aligned_fwd).orthonormalized()

# ----------------------------------------------------------------------
# Per-Frame Simulation Loop (Only Active in Open-World Exploration!)
# ----------------------------------------------------------------------
func tick(dt: float):
	if not game or game.arena.visible or game.party.active or (game.royale and game.royale.active):
		visible = false
		return
	visible = true
	time += dt
	var eye: Vector3 = game.car.position if game.driving else (game.boat.position if game.boating else game.hero.position)
	var eye_xz := Vector2(eye.x, eye.z)

	# 1. Tick 5 Outer-Continent Fast-Travel Waypoint Beacons & World Bosses!
	for b in outer_beacons:
		var bn: Node3D = b.gem as Node3D
		if is_instance_valid(bn):
			bn.rotation.y = time * 1.25
			bn.position.y = 6.9 + sin(time * 2.1 + float(b.id)) * 0.24
		if not b.unlocked and eye_xz.distance_to(Vector2(b.xz)) < 22.0:
			unlock_outer_beacon(int(b.id))
	active_boss = {}
	for ob in outer_bosses:
		if ob.defeated: continue
		var d_boss := eye_xz.distance_to(Vector2(ob.xz))
		if d_boss < 165.0 and not is_instance_valid(ob.foe):
			spawn_outer_boss(int(ob.id))
		if is_instance_valid(ob.foe) and (ob.foe as Foe).hp > 0.0 and d_boss < 210.0:
			active_boss = ob

	# 2. Tick 6 Aerial Sky-Ring Glider Boost Gates!
	if ring_combo_timer > 0.0:
		ring_combo_timer = maxf(0.0, ring_combo_timer - dt)
		if ring_combo_timer <= 0.0: ring_combo = 0
	for sr in sky_rings:
		var sp_nd: Node3D = sr.spokes as Node3D
		if is_instance_valid(sp_nd): sp_nd.rotation.z = time * 1.35
		if float(sr.cd) > 0.0:
			sr.cd = maxf(0.0, float(sr.cd) - dt)
			continue
		if (game.gliding or (game.driving and game.car.aero_mode)) and eye.distance_to(Vector3(sr.pos)) < 11.2:
			sr.cd = 6.0
			ring_combo = mini(6, ring_combo + 1)
			ring_combo_timer = 15.0
			if game.gliding:
				var f2 := Vector2.UP.rotated(-game.yaw)
				game.velocity = (game.velocity + f2 * (14.0 + float(ring_combo) * 1.8)).limit_length(32.0)
				game.vertical = maxf(game.vertical, 13.0)
				game.stamina = 100.0
			else:
				game.car.speed = maxf(game.car.speed + 18.0, 58.0)
				game.car.juice = 100.0
			game.fx.pulse(Vector3(sr.pos), "64fbff", 14.0)
			game.fx.burst(eye, "ffdf76", 24, 1.65)
			game.sound.play("upgrade", -8., 1.12 + float(ring_combo) * 0.08)
			var chain_bonus := mini(300, 60 * ring_combo)
			if not sr.cleared:
				sr.cleared = true
				var sr_id: int = int(sr.get("id", -1))
				if sr_id >= 0 and game and game.progress and sr_id not in game.progress.sky_rings:
					game.progress.sky_rings.append(sr_id)
				game.award_credits(120 + chain_bonus, "苍穹穿环 ×%d · %s · 极速风流!" % [ring_combo, String(sr.name)], true, Color("6ef8ff"))
				if game: game.save()
			else:
				game.award_credits(chain_bonus, "苍穹穿环连击 ×%d · %s!" % [ring_combo, String(sr.name)], true, Color("ffdc86"))

	# 2b. Tick Mirror City Sky-Jump Launch Pads, 6 Golden Rooftop Stash Chests & Neon Circuit!
	for pad in city_pads:
		var r2: Node3D = pad.ring2
		if is_instance_valid(r2):
			r2.position.y = 1.12 + sin(time * 3.4) * 0.24
			r2.rotation.y = time * 1.6
		if float(pad.cd) > 0.0:
			pad.cd = maxf(0.0, float(pad.cd) - dt)
			continue
		if not game.driving and not game.boating and not game.riding and not game.climbing and eye.distance_to(Vector3(pad.pos)) < 2.9:
			pad.cd = 2.4
			game.shield_surfing = false
			if game.hero: game.hero.surfing = false
			game.plunging = false
			game.grounded = false
			game.swimming = false
			game.vertical = 38.5
			game.stamina = 100.0
			game.exhausted = false
			game.fx.pulse(Vector3(pad.pos) + Vector3.UP * 0.4, "5ef8ff", 9.0, Vector3.UP)
			game.fx.burst(Vector3(pad.pos) + Vector3.UP * 0.6, "ffdc72", 20, 1.45)
			game.sound.play("dash", -8., 1.25)
			game.stunt_toast = "天际弹射台 · 空格展开滑翔翼飞向楼顶宝箱!"
			game.stunt_toast_time = 2.4
			game.stunt_toast_col = Color("6ef8ff")
	for ch in city_chests:
		if ch.found: continue
		var hn: Node3D = ch.halo
		if is_instance_valid(hn):
			hn.rotation.y = time * 1.9
			hn.position.y = 2.15 + sin(time * 2.8 + float(ch.id)) * 0.22
		if eye.distance_to(Vector3(ch.pos)) < 3.4:
			ch.found = true
			city_chests_found += 1
			var ch_id: int = int(ch.get("id", -1))
			if ch_id >= 0 and game and game.progress and ch_id not in game.progress.city_chests:
				game.progress.city_chests.append(ch_id)
			if is_instance_valid(ch.get("lid")): (ch.lid as Node3D).rotation.x = -1.55
			if is_instance_valid(ch.get("halo")): (ch.halo as Node3D).visible = false
			if is_instance_valid(ch.get("spire")): (ch.spire as Node3D).visible = false
			game.hp = game.max_hp()
			game.stamina = 100.0
			game.car.juice = 100.0
			game.duel.wind = minf(100.0, game.duel.wind + 40.0)
			game.fx.burst(Vector3(ch.pos) + Vector3.UP * 0.6, "ffdc74", 34, 1.8)
			game.fx.pulse(Vector3(ch.pos), "6ef8ff", 11.0)
			game.sound.play("upgrade", -7., 1.15)
			if city_chests_found >= city_chests.size():
				game.award_credits(400, "镜海屋顶宝箱全收集 (%d/%d) · 天际跑酷大师!" % [city_chests_found, city_chests.size()], true, Color("ffdc86"))
			else:
				game.award_credits(100, "镜海屋顶宝箱 (%d/%d)" % [city_chests_found, city_chests.size()], true, Color("ffdc86"))
			if game: game.save()
	if city_circuit.get("active", false):
		city_circuit.time = float(city_circuit.time) + dt
		if eye_xz.distance_to(Island.CITY) > 360.0 or float(city_circuit.time) > 180.0:
			cancel_city_circuit("离开镜海赛区或超时，霓虹巡回赛已取消")
		else:
			var g_idx: int = int(city_circuit.gate)
			var gates: Array = city_circuit.gates
			var gp: Vector2 = gates[g_idx]
			if eye_xz.distance_to(gp) < 9.2:
				game.fx.pulse(Vector3(gp.x, game.world.height(gp) + 2.0, gp.y), "6ef8ff", 11.0)
				game.sound.play("orb", -10., 1.05 + float(g_idx) * 0.06)
				game.car.juice = minf(100.0, game.car.juice + 35.0)
				game.stamina = 100.0
				g_idx += 1
				if g_idx >= gates.size():
					var lap: float = float(city_circuit.time)
					var rec := city_best_time <= 0.0 or lap < city_best_time
					if rec: city_best_time = lap
					if is_instance_valid(city_circuit.get("gate_node")):
						(city_circuit.gate_node as Node3D).queue_free()
					city_circuit = {}
					game.fx.burst(eye + Vector3.UP * 2.0, "ffdc86", 40, 2.0)
					game.sound.play("gong", -7., 1.2)
					var tag := " · 刷新纪录!" if rec else ""
					game.award_credits(220, "镜海霓虹巡回赛完赛 %s%s" % [game.clock_text(lap), tag], true, Color("ffdc86"))
					if game.has_method("save"): game.save()
				else:
					city_circuit.gate = g_idx
					_place_city_circuit_gate()
					game.stunt_toast = "镜海霓虹门  %d / %d  ·  +35%% 氮气" % [g_idx, gates.size()]
					game.stunt_toast_time = 1.6
					game.stunt_toast_col = Color("6ef8ff")

	# 3. Organic Open-World Event Spawner (never interrupts racing, missions, wanted chases, city circuit, or safe interiors!)
	var busy_world: bool = game.racing or city_circuit.get("active", false) or (game.wanted != null and int(game.wanted.stars) > 0) or (game.missions != null and not String(game.missions.active_job).is_empty()) or (game.has_method("in_safe_interior") and game.in_safe_interior())
	if not rescue.get("active", false) and street.is_empty() and not busy_world:
		world_event_cd -= dt
		if world_event_cd <= 0.0:
			world_event_cd = 52.0
			if game.driving and game.world.road_distance(eye_xz) < 12.0 and not game.car.aero_mode:
				trigger_street_race()
			elif not game.boating and not game.swimming:
				trigger_rescue()

	# 4. Tick Active Rescue Event (live stranded citizen distress wave + Idle animation!)
	if rescue.get("active", false):
		rescue.timer = float(rescue.timer) - dt
		var r_ap: AnimationPlayer = rescue.get("ap", null) as AnimationPlayer
		var r_sk: Skeleton3D = rescue.get("skel", null) as Skeleton3D
		var r_cit: Node3D = rescue.get("citizen", null) as Node3D
		if is_instance_valid(r_cit):
			var rp3: Vector3 = rescue.pos
			r_cit.rotation.y = lerp_angle(r_cit.rotation.y, atan2(rp3.x - eye.x, rp3.z - eye.z), minf(1.0, dt * 4.5))
		if is_instance_valid(r_ap):
			r_ap.advance(dt)
		if is_instance_valid(r_sk):
			var w_osc := sin(time * 9.5) * 0.24
			var rar: int = int(rescue.get("arm_r", -1)); var rer: int = int(rescue.get("elb_r", -1))
			var ral: int = int(rescue.get("arm_l", -1)); var rel: int = int(rescue.get("elb_l", -1))
			if rar >= 0: r_sk.set_bone_pose_rotation(rar, r_sk.get_bone_pose_rotation(rar).slerp(Quaternion.from_euler(Vector3(0.32, 0.36, 0.92 + w_osc)), 0.86))
			if rer >= 0: r_sk.set_bone_pose_rotation(rer, r_sk.get_bone_pose_rotation(rer).slerp(Quaternion.from_euler(Vector3(0.0, 1.25 + w_osc * 0.4, 0.0)), 0.86))
			if ral >= 0: r_sk.set_bone_pose_rotation(ral, r_sk.get_bone_pose_rotation(ral).slerp(Quaternion.from_euler(Vector3(0.32, -0.36, -0.92 - w_osc)), 0.86))
			if rel >= 0: r_sk.set_bone_pose_rotation(rel, r_sk.get_bone_pose_rotation(rel).slerp(Quaternion.from_euler(Vector3(0.0, -1.25 - w_osc * 0.4, 0.0)), 0.86))
		_flare_acc += dt
		if _flare_acc >= 0.24:
			_flare_acc = 0.0
			game.fx.burst_dir(Vector3(rescue.pos) + Vector3(0.4, 0.5, 0.6), Vector3.UP, "ff4a3a", 4, 1.15, 0.4)
		# Verify if any ambush foes were freed externally
		var flist: Array = rescue.foes
		for i in range(flist.size() - 1, -1, -1):
			if not is_instance_valid(flist[i]) or (flist[i] as Foe).hp <= 0.0:
				flist.remove_at(i)
		if flist.is_empty():
			_complete_rescue()
		elif float(rescue.timer) <= 0.0:
			clear_active_events()

	# 5. Tick Impromptu Street-Race Rival!
	if not street.is_empty():
		var world: Island = game.world
		var total_len: float = world.track.get_baked_length()
		var rn: Node3D = street.rival_node
		if not is_instance_valid(rn):
			clear_active_events()
			return
		street.timer = float(street.timer) - dt
		var d_sign: float = float(street.get("dir_sign", 1.0))
		if String(street.state) == "challenge":
			var p_spd := maxf(18.0, absf(game.car.speed) + 2.5) if game.driving else 20.0
			street.rival_dist = fposmod(float(street.rival_dist) + p_spd * dt * d_sign, total_len)
			_place_on_track(rn, float(street.rival_dist), -2.6 * d_sign)
			if d_sign < 0.0: rn.rotation.y = wrapf(rn.rotation.y + PI, -PI, PI)
			if game.driving and not game.car.aero_mode and absf(game.car.speed) > 22.0 and rn.position.distance_to(game.car.position) < 42.0:
				accept_street_race()
			elif float(street.timer) <= 0.0:
				clear_active_events()
		else:
			if not game.driving or game.car.aero_mode:
				game.notify("离开赛车或切换浮空，街头飙车对决已取消", 2.6)
				clear_active_events()
				return
			# Rubber-banded thrilling 600m highway battle!
			var cur_d: float = world.track.get_closest_offset(game.car.flat())
			var delta_p := fposmod((cur_d - float(street.start_d)) * d_sign, total_len)
			if delta_p > total_len * 0.5: delta_p = 0.0
			street.player_prog = maxf(float(street.player_prog), delta_p)
			var gap := float(street.player_prog) - float(street.rival_prog)
			var target_spd := clampf(39.0 + gap * 0.16, 33.0, 50.0)
			street.rival_spd = lerpf(float(street.rival_spd), target_spd, minf(1.0, dt * 3.0))
			street.rival_prog = float(street.rival_prog) + float(street.rival_spd) * dt
			street.rival_dist = fposmod(float(street.start_d) + float(street.rival_prog) * d_sign, total_len)
			_place_on_track(rn, float(street.rival_dist), -2.5 * d_sign)
			if d_sign < 0.0: rn.rotation.y = wrapf(rn.rotation.y + PI, -PI, PI)
			if rng.randf() < dt * 10.0:
				game.fx.burst(rn.position + rn.basis.z * 2.0 + Vector3.UP * 0.25, "ff42b4", 2, 0.55)
			var race_len: float = float(street.race_len)
			if float(street.player_prog) >= race_len:
				game.fx.burst(game.car.position + Vector3.UP * 2.2, "ffdc86", 42, 2.2)
				game.fx.pulse(game.car.position + Vector3.UP * 0.6, "64fbff", 14.0)
				game.sound.play("gong", -7., 1.2)
				game.sound.play("upgrade", -7.)
				game.award_credits(180, "街头飙车完胜「夜影」!!", true, Color("ffdc86"))
				if game.has_method("save"): game.save()
				clear_active_events()
				world_event_cd = 55.0
			elif float(street.rival_prog) >= race_len or float(street.timer) <= 0.0:
				game.award_credits(50, "街头对决惜败 · 参与奖励", true, Color("9ce8ff"))
				if game.has_method("save"): game.save()
				clear_active_events()
				world_event_cd = 55.0
