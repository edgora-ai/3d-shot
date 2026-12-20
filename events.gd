extends Node3D

const Art = preload("res://art.gd")
const Island = preload("res://island.gd")
const Foe = preload("res://sentinel.gd")
const CITIZEN_SCENE = preload("res://assets/chars/muyu_pro.glb")
const CAR_SCENE = preload("res://assets/vehicles/supercar.glb")
const ANIME_SHADER = preload("res://shaders/anime_char.gdshader")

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
	_build_outer_beacons()
	_build_outer_boss_arenas()
	_build_sky_rings()
	_build_mirror_city_playground()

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
	var beam_sh := Shader.new()
	beam_sh.code = """shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_add;
uniform vec3 col = vec3(1.0, 0.78, 0.30);
varying float vy;
void vertex() { vy = clamp(VERTEX.y + 0.5, 0.0, 1.0); }
void fragment() {
	float fres = pow(max(0.0, abs(dot(NORMAL, VIEW))), 1.4);
	ALBEDO = col * 1.45;
	ALPHA = smoothstep(0.0, 0.06, vy) * pow(1.0 - vy, 1.25) * fres * 0.44;
}"""
	for i in Island.OUTER_ISLES.size():
		var isle: Dictionary = Island.OUTER_ISLES[i]
		var ip: Vector2 = isle.pos
		var gh: float = world.height(ip)
		var pos3 := Vector3(ip.x, maxf(gh, Island.SEA + 4.0), ip.y)
		var root := art.node(prop_root, pos3)
		var unlocked := i in unlocked_outer
		var col_hex := "5ef8ff" if unlocked else "ffbe48"
		var base := art.piece(root, "box", Vector3(0., 0.35, 0.), Vector3(3.8, 0.7, 3.8), "243242")
		var pillar := art.piece(root, "tube", Vector3(0., 3.2, 0.), Vector3(0.65, 5.8, 0.65), "dce8f4")
		var ring := art.piece(root, "ring", Vector3(0., 6.4, 0.), Vector3(2.2, 0.28, 2.2), col_hex, 3.0)
		var gem := art.piece(root, "gem", Vector3(0., 6.8, 0.), Vector3(0.72, 1.45, 0.72), col_hex, 3.8)
		for m in [base, pillar, ring, gem]:
			m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			m.visibility_range_end = 1800.0
		var bmat := ShaderMaterial.new()
		bmat.shader = beam_sh
		bmat.set_shader_parameter("col", Vector3(0.32, 0.96, 1.0) if unlocked else Vector3(1.0, 0.74, 0.28))
		var beam := art.mesh_node(root, art.shapes.tube, bmat, Vector3.UP * 88.0)
		beam.scale = Vector3(1.35, 176.0, 1.35)
		beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		outer_beacons.append({
			"id": i, "name": String(isle.name), "xz": ip, "pos": pos3,
			"root": root, "gem": gem, "ring": ring, "beam_mat": bmat,
			"unlocked": unlocked,
		})

func unlock_outer_beacon(idx: int):
	if idx < 0 or idx >= outer_beacons.size(): return
	var b: Dictionary = outer_beacons[idx]
	if b.unlocked: return
	b.unlocked = true
	if idx not in unlocked_outer: unlocked_outer.append(idx)
	(b.beam_mat as ShaderMaterial).set_shader_parameter("col", Vector3(0.32, 0.96, 1.0))
	(b.gem as MeshInstance3D).material_override = art.paint("5ef8ff", 3.8)
	(b.ring as MeshInstance3D).material_override = art.paint("5ef8ff", 3.0)
	game.fx.pulse(Vector3(b.pos) + Vector3.UP * 1.2, "64fbff", 14.0)
	game.fx.burst(Vector3(b.pos) + Vector3.UP * 4.5, "84ffeb", 28, 1.8)
	game.sound.play("gong", -8., 1.15)
	game.award_credits(100, "外岛传送点解锁 · %s  (M 地图直达)" % String(b.name), true, Color("6ef8ff"))

func _build_outer_boss_arenas():
	var world: Island = game.world
	for i in Island.OUTER_ISLES.size():
		var isle: Dictionary = Island.OUTER_ISLES[i]
		var cfg: Dictionary = OUTER_BOSSES[i % OUTER_BOSSES.size()]
		var bp: Vector2 = Vector2(isle.pos) + Vector2(68.0, -52.0)
		var gh: float = maxf(world.height(bp), Island.SEA + 4.0)
		var arena_r := art.node(prop_root, Vector3(bp.x, gh, bp.y))
		var accent := String(cfg.accent)
		# Crisp 12-segment terrain-hugging energy perimeter rail + 6 carved sanctuary pylons (ZERO chunky scaled torus!)
		var seg_r := 25.0
		for si in 12:
			var a := float(si) * TAU / 12.0
			var sx := sin(a) * seg_r
			var sz := cos(a) * seg_r
			var sh := maxf(world.height(bp + Vector2(sx, sz)), Island.SEA + 1.0) - gh
			var rail := art.piece(arena_r, "box", Vector3(sx, sh + 0.14, sz), Vector3(12.2, 0.08, 0.22), accent, 2.2, Vector3(0., a, 0.))
			rail.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			rail.visibility_range_end = 780.0
			if si % 2 == 0:
				var px := sin(a) * (seg_r + 1.1)
				var pz := cos(a) * (seg_r + 1.1)
				var ph := maxf(world.height(bp + Vector2(px, pz)), Island.SEA + 1.0) - gh
				var pyl := art.piece(arena_r, "hex", Vector3(px, ph + 1.85, pz), Vector3(0.68, 3.7, 0.68), "243448")
				var cap := art.piece(arena_r, "gem", Vector3(px, ph + 4.35, pz), Vector3(0.45, 0.98, 0.45), accent, 3.2)
				pyl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				cap.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				pyl.visibility_range_end = 780.0
				cap.visibility_range_end = 780.0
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
	for cfg in cfgs:
		var p3: Vector3 = cfg.pos
		var root := art.node(prop_root, p3)
		root.rotation.y = float(cfg.yaw)
		# Massive 14m-diameter rotating golden-cyan aerial flight gate!
		var outer := art.piece(root, "ring", Vector3.ZERO, Vector3(13.8, 0.85, 13.8), "ffcf58", 3.2, Vector3(PI * 0.5, 0., 0.))
		var inner := art.piece(root, "ring", Vector3.ZERO, Vector3(11.6, 0.48, 11.6), "5ef8ff", 3.6, Vector3(PI * 0.5, 0., 0.))
		var spokes := art.node(root)
		for k in 4:
			var a := float(k) * PI * 0.5
			var fin := art.piece(spokes, "gem", Vector3(cos(a) * 7.2, sin(a) * 7.2, 0.), Vector3(0.65, 1.55, 0.65), "ffe282", 3.5)
			fin.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		sky_rings.append({
			"name": String(cfg.name), "pos": p3, "node": root, "spokes": spokes,
			"cleared": false, "cd": 0.0,
		})

# ----------------------------------------------------------------------
# 2b. Mirror City Playability: 6 Sky-Jump Launch Pads + 6 Golden Rooftop Chests + Neon Circuit!
# ----------------------------------------------------------------------
func _build_mirror_city_playground():
	var world: Island = game.world
	var c: Vector2 = Island.CITY
	if world.height(c) < Island.SEA + 1.0: return
	# 6 Glowing Street-Corner Sky-Jump Launch Pads blasting players straight onto Mirror City skyscrapers!
	var pad_offsets := [
		Vector2(-18.0,  12.0),
		Vector2( 18.0,  12.0),
		Vector2(  0.0, -24.0),
		Vector2(-56.0,   0.0),
		Vector2( 56.0,   0.0),
		Vector2(  0.0,  62.0),
	]
	for i in pad_offsets.size():
		var pxz: Vector2 = c + pad_offsets[i]
		var gh: float = world.height(pxz)
		if gh < Island.SEA + 1.0: continue
		var p3 := Vector3(pxz.x, gh + 0.08, pxz.y)
		var root := art.node(prop_root, p3)
		var base := art.piece(root, "hex", Vector3(0., 0.14, 0.), Vector3(4.2, 0.28, 4.2), "1e2d3e")
		var ring1 := art.piece(root, "ring", Vector3(0., 0.34, 0.), Vector3(3.6, 0.20, 3.6), "4ef6ff", 3.4)
		var ring2 := art.piece(root, "ring", Vector3(0., 1.15, 0.), Vector3(2.4, 0.14, 2.4), "ffdc6e", 3.2)
		var core := art.piece(root, "orb", Vector3(0., 0.32, 0.), Vector3(1.8, 0.18, 1.8), "74ffff", 3.8)
		for m in [base, ring1, ring2, core]:
			m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			m.visibility_range_end = 420.0
		city_pads.append({"xz": pxz, "pos": p3, "node": root, "ring2": ring2, "cd": 0.0})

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
	var beam_sh := Shader.new()
	beam_sh.code = """shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_add;
varying float vy;
void vertex() { vy = clamp(VERTEX.y + 0.5, 0.0, 1.0); }
void fragment() {
	float fres = pow(max(0.0, abs(dot(NORMAL, VIEW))), 1.5);
	ALBEDO = vec3(1.0, 0.84, 0.36) * 1.5;
	ALPHA = smoothstep(0.0, 0.08, vy) * pow(1.0 - vy, 1.35) * fres * 0.48;
}"""
	var beam_mat := ShaderMaterial.new()
	beam_mat.shader = beam_sh
	while picked < 6 and idx < candidates.size():
		var rt: Dictionary = candidates[idx]
		idx += step
		var rpos: Vector3 = rt.pos
		var root := art.node(prop_root, rpos + Vector3.UP * 0.12)
		var crate := art.piece(root, "box", Vector3(0., 0.65, 0.), Vector3(1.85, 1.15, 1.35), "d89624")
		var lid := art.piece(root, "box", Vector3(0., 1.28, 0.), Vector3(1.98, 0.24, 1.48), "ffde74", 1.8)
		var trim := art.piece(root, "box", Vector3(0., 0.68, 0.), Vector3(1.94, 0.22, 1.44), "5cf8ff", 2.8)
		var halo := art.piece(root, "ring", Vector3(0., 2.15, 0.), Vector3(2.4, 0.18, 2.4), "ffe278", 3.4)
		var spire := art.mesh_node(root, art.shapes.tube, beam_mat, Vector3.UP * 20.0)
		spire.scale = Vector3(0.85, 40.0, 0.85)
		for m in [crate, lid, trim, halo, spire]:
			m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			m.visibility_range_end = 900.0
		city_chests.append({
			"id": picked, "pos": rpos + Vector3.UP * 0.8, "node": root, "halo": halo, "found": false,
		})
		picked += 1

func start_city_circuit() -> bool:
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
	for sx: float in [-6.4, 6.4]:
		var post := art.piece(gnode, "box", Vector3(sx, 4.4, 0.), Vector3(0.55, 8.8, 0.55), "1d2c3c")
		var strip := art.piece(gnode, "box", Vector3(sx, 4.4, 0.), Vector3(0.68, 8.2, 0.16), "5cf8ff", 3.6)
		post.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		strip.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var top := art.piece(gnode, "box", Vector3(0., 8.8, 0.), Vector3(13.6, 0.95, 0.45), "ffcf48", 3.4)
	top.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	city_circuit = {"active": true, "gate": 0, "gates": gates, "gate_node": gnode, "time": 0.0}
	_place_city_circuit_gate()
	game.sound.play("gong", -9., 1.24)
	game.stunt_toast = "镜海霓虹巡回赛 START!! 穿越 7 道霓虹门 (开车或滑翔皆可!)"
	game.stunt_toast_time = 3.2
	game.stunt_toast_col = Color("6ef8ff")
	return true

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

	# Towering Crimson Distress Flare Pillar visible from 450m!
	var fmat := ShaderMaterial.new()
	fmat.shader = Shader.new()
	fmat.shader.code = """shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_add;
varying float vy;
void vertex() { vy = clamp(VERTEX.y + 0.5, 0.0, 1.0); }
void fragment() {
	float fres = pow(max(0.0, abs(dot(NORMAL, VIEW))), 1.4);
	float pulse = 0.78 + 0.22 * sin(TIME * 8.5 - vy * 12.0);
	ALBEDO = vec3(1.0, 0.24, 0.22) * 1.85;
	ALPHA = smoothstep(0.0, 0.05, vy) * pow(1.0 - vy, 1.15) * fres * pulse * 0.62;
}"""
	var flare_beam := art.mesh_node(root, art.shapes.tube, fmat, Vector3.UP * 56.0)
	flare_beam.scale = Vector3(1.4, 112.0, 1.4)
	flare_beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var flare_orb := art.piece(root, "orb", Vector3(0.4, 0.28, 0.6), Vector3(0.42, 0.42, 0.42), "ff362e", 5.5)
	flare_orb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	# Stranded high-poly anime citizen waving for help!
	var cit_shad := art.blob(root, Vector2(0.94, 0.94))
	cit_shad.position.y = 0.045
	var cit: Node3D = CITIZEN_SCENE.instantiate()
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
			var sm := ShaderMaterial.new()
			sm.shader = ANIME_SHADER
			sm.set_shader_parameter("has_tex", src_m.albedo_texture != null)
			if src_m.albedo_texture: sm.set_shader_parameter("albedo_tex", src_m.albedo_texture)
			var use_a := src_m.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED or "lash" in mlow or "brow" in mlow or "eyeline" in mlow or "highlight" in mlow or "extra" in mlow or "hair" in mlow
			sm.set_shader_parameter("use_alpha", use_a)
			var mtype := 3 if ("eye" in mlow or "highlight" in mlow) else (2 if "hair" in mlow else (1 if ("skin" in mlow or "face" in mlow or "body" in mlow) else 0))
			sm.set_shader_parameter("albedo_tint", src_m.albedo_color * (Color(1.12, 0.84, 0.56) if mtype == 0 else Color.WHITE))
			sm.set_shader_parameter("mat_type", mtype)
			sm.set_shader_parameter("rough_val", 0.56)
			sm.set_shader_parameter("rim_strength", 0.34)
			mi.set_surface_override_material(s, sm)
	var aps := cit.find_children("*", "AnimationPlayer", true, false)
	if not aps.is_empty():
		var ap := aps[0] as AnimationPlayer
		for aname in ap.get_animation_list():
			if "idle" in String(aname).to_lower():
				var anim := ap.get_animation(aname)
				if anim: anim.loop_mode = Animation.LOOP_LINEAR
				ap.play(aname)
				break
	root.add_child(cit)

	# Spawn 3 Rogue Ambush Mechs encircling the stranded islander!
	var ambush_foes: Array = []
	for k in 3:
		var ang := float(k) * TAU / 3.0 + 0.4
		var fp := p2 + Vector2(cos(ang), sin(ang)) * 6.8
		var f: Foe = game.duel.spawn(-4, k % 2, fp, false, false)
		f.hp = 68.0
		f.max_hp = 68.0
		f.set_meta("event_rescue", true)
		ambush_foes.append(f)

	rescue = {
		"active": true, "xz": p2, "pos": pos3, "root": root, "citizen": cit,
		"foes": ambush_foes, "total": 3, "timer": 110.0,
	}
	game.fx.pulse(pos3 + Vector3.UP * 0.5, "ff4a3e", 16.0, Vector3.UP)
	game.sound.play("orb", -10., 0.72)
	game.notify("红色信号弹升空!! 岛民遭遇机甲围困 · 前往赤红光柱救援 (+150 币)", 4.6)
	return true

func on_foe_eliminated(foe: Foe):
	if foe.has_meta("outer_boss_id"):
		var bid: int = int(foe.get_meta("outer_boss_id"))
		if bid >= 0 and bid < outer_bosses.size():
			var ob: Dictionary = outer_bosses[bid]
			ob.defeated = true
			ob.foe = null
			if bid not in defeated_bosses: defeated_bosses.append(bid)
			if String(ob.paint) not in unlocked_paints: unlocked_paints.append(String(ob.paint))
			if active_boss.get("id", -1) == bid: active_boss = {}
			game.car.apply_custom_paint(String(ob.paint))
			game.fx.pulse(foe.position + Vector3.UP * 1.5, String(ob.accent), 24.0)
			game.fx.burst(foe.position + Vector3.UP * 3.0, "ffdc86", 48, 2.4)
			game.sound.play("gong", -6., 1.22)
			game.sound.play("upgrade", -6.)
			game.award_credits(int(ob.credits), "讨伐 %s! 解锁并装备传奇漆面「%s」" % [String(ob.name), String(ob.paint_name)], true, Color("ffdc86"))
		return
	if not rescue.get("active", false): return
	var flist: Array = rescue.foes
	if foe in flist:
		flist.erase(foe)
		if flist.is_empty():
			var pos3: Vector3 = rescue.pos
			game.fx.pulse(pos3 + Vector3.UP * 0.8, "ffdc86", 14.0)
			game.fx.burst(pos3 + Vector3.UP * 2.0, "6ef8ff", 32, 1.9)
			game.hp = game.max_hp()
			game.stamina = 100.0
			game.sound.play("gong", -8., 1.18)
			game.sound.play("upgrade", -8.)
			game.award_credits(150, "岛民救援成功! 生命体力全满", true, Color("ffdc86"))
			if is_instance_valid(rescue.get("root")): (rescue.root as Node3D).queue_free()
			rescue = {}
			world_event_cd = 45.0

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
	# Electric magenta underglow & vivid twin headlights on Street-Race Rival!
	for sx: float in [-0.92, 0.92]:
		var ug := art.piece(r_node, "box", Vector3(sx, 0.16, 0.), Vector3(0.08, 0.06, 3.3), "ff32a8", 4.5)
		ug.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for sx: float in [-0.68, 0.68]:
		var hl := art.piece(r_node, "orb", Vector3(sx, 0.64, -2.06), Vector3(0.26, 0.16, 0.18), "fff8d6", 4.8)
		hl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var tail := art.piece(r_node, "box", Vector3(0., 0.72, 2.08), Vector3(1.66, 0.10, 0.08), "ff2440", 4.8)
	tail.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	var start_d := fposmod(base_d + 10.0, total_len)
	_place_on_track(r_node, start_d, -2.6)
	street = {
		"state": "challenge",
		"rival_node": r_node, "goal_node": null,
		"rival_dist": start_d, "player_prog": 0.0, "rival_prog": 0.0,
		"race_len": 600.0, "start_d": base_d, "goal_xz": Vector2.ZERO,
		"timer": 18.0, "rival_spd": 26.0,
	}
	game.sound.play("horn", -8., 1.18)
	game.notify("街头车神「夜影」发起挑衅!! 鸣笛(左键)或提速即刻开启 600m 环海对决 (+180 币)", 4.6)
	return true

func accept_street_race():
	if street.is_empty() or String(street.state) != "challenge": return
	var world: Island = game.world
	var total_len: float = world.track.get_baked_length()
	var base_d: float = world.track.get_closest_offset(game.car.flat())
	var goal_d := fposmod(base_d + float(street.race_len), total_len)
	var gp2: Vector2 = world.track.sample_baked(goal_d)
	var gp_next: Vector2 = world.track.sample_baked(fposmod(goal_d + 6.0, total_len))
	var g_fwd := (gp_next - gp2).normalized()
	var gh := maxf(world.height(gp2), world.deck_height(gp2, 260.))
	# Luminous Golden-Cyan Street Sprint Finish Arch Gate!
	var gnode := art.node(prop_root, Vector3(gp2.x, gh, gp2.y))
	gnode.rotation.y = atan2(-g_fwd.x, -g_fwd.y)
	for sx: float in [-7.2, 7.2]:
		var post := art.piece(gnode, "box", Vector3(sx, 4.8, 0.), Vector3(0.65, 9.6, 0.65), "222c38")
		var strip := art.piece(gnode, "box", Vector3(sx, 4.8, 0.), Vector3(0.75, 9.2, 0.18), "ffbe38", 3.6)
		post.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		strip.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var banner := art.piece(gnode, "box", Vector3(0., 9.4, 0.), Vector3(15.2, 1.35, 0.55), "ffcf48", 3.4)
	banner.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	street.state = "racing"
	street.start_d = base_d
	street.rival_dist = fposmod(base_d + 8.0, total_len)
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
	var gh := maxf(world.height(p2), world.deck_height(p2, 260.))
	node.position = Vector3(p2.x, gh + 0.06, p2.y)
	node.rotation.y = atan2(-fwd.x, -fwd.y)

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
		(b.gem as Node3D).rotation.y = time * 1.4
		(b.ring as Node3D).rotation.y = -time * 0.9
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
		(sr.spokes as Node3D).rotation.z = time * 1.35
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
				game.award_credits(120 + chain_bonus, "苍穹穿环 ×%d · %s · 极速风流!" % [ring_combo, String(sr.name)], true, Color("6ef8ff"))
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
		if not game.driving and not game.boating and eye.distance_to(Vector3(pad.pos)) < 2.9:
			pad.cd = 2.4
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
			(ch.node as Node3D).visible = false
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
	if city_circuit.get("active", false):
		city_circuit.time = float(city_circuit.time) + dt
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
			else:
				city_circuit.gate = g_idx
				_place_city_circuit_gate()
				game.stunt_toast = "镜海霓虹门  %d / %d  ·  +35%% 氮气" % [g_idx, gates.size()]
				game.stunt_toast_time = 1.6
				game.stunt_toast_col = Color("6ef8ff")

	# 3. Organic Open-World Event Spawner (never interrupts racing or story banners!)
	if not rescue.get("active", false) and street.is_empty() and not game.racing:
		world_event_cd -= dt
		if world_event_cd <= 0.0:
			world_event_cd = 52.0
			if game.driving and game.world.road_distance(eye_xz) < 12.0 and not game.car.aero_mode:
				trigger_street_race()
			elif not game.boating and not game.swimming:
				trigger_rescue()

	# 4. Tick Active Rescue Event
	if rescue.get("active", false):
		rescue.timer = float(rescue.timer) - dt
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
			var pos3: Vector3 = rescue.pos
			game.award_credits(150, "岛民救援成功!", true, Color("ffdc86"))
			if is_instance_valid(rescue.get("root")): (rescue.root as Node3D).queue_free()
			rescue = {}
		elif float(rescue.timer) <= 0.0:
			clear_active_events()

	# 5. Tick Impromptu Street-Race Rival!
	if not street.is_empty():
		var world: Island = game.world
		var total_len: float = world.track.get_baked_length()
		var rn: Node3D = street.rival_node
		street.timer = float(street.timer) - dt
		if String(street.state) == "challenge":
			var p_spd := maxf(18.0, absf(game.car.speed) + 2.5) if game.driving else 20.0
			street.rival_dist = fposmod(float(street.rival_dist) + p_spd * dt, total_len)
			_place_on_track(rn, float(street.rival_dist), -2.6)
			if game.driving and absf(game.car.speed) > 22.0 and rn.position.distance_to(game.car.position) < 42.0:
				accept_street_race()
			elif float(street.timer) <= 0.0:
				clear_active_events()
		else:
			# Rubber-banded thrilling 600m highway battle!
			var cur_d: float = world.track.get_closest_offset(game.car.flat() if game.driving else game.pos)
			var delta_p := fposmod(cur_d - float(street.start_d), total_len)
			if delta_p > total_len * 0.5: delta_p = 0.0
			street.player_prog = maxf(float(street.player_prog), delta_p)
			var gap := float(street.player_prog) - float(street.rival_prog)
			var target_spd := clampf(39.0 + gap * 0.16, 33.0, 50.0)
			street.rival_spd = lerpf(float(street.rival_spd), target_spd, minf(1.0, dt * 3.0))
			street.rival_prog = float(street.rival_prog) + float(street.rival_spd) * dt
			street.rival_dist = fposmod(float(street.start_d) + float(street.rival_prog), total_len)
			_place_on_track(rn, float(street.rival_dist), -2.5)
			if rng.randf() < dt * 10.0:
				game.fx.burst(rn.position + rn.basis.z * 2.0 + Vector3.UP * 0.25, "ff42b4", 2, 0.55)
			var race_len: float = float(street.race_len)
			if float(street.player_prog) >= race_len:
				game.fx.burst(game.car.position + Vector3.UP * 2.2, "ffdc86", 42, 2.2)
				game.fx.pulse(game.car.position + Vector3.UP * 0.6, "64fbff", 14.0)
				game.sound.play("gong", -7., 1.2)
				game.sound.play("upgrade", -7.)
				game.award_credits(180, "街头飙车完胜「夜影」!!", true, Color("ffdc86"))
				clear_active_events()
				world_event_cd = 55.0
			elif float(street.rival_prog) >= race_len or float(street.timer) <= 0.0:
				game.award_credits(50, "街头对决惜败 · 参与奖励", true, Color("9ce8ff"))
				clear_active_events()
				world_event_cd = 55.0
