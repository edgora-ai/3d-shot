extends Node3D

const Art = preload("res://art.gd")
const Island = preload("res://island.gd")
const Avatar = preload("res://avatar.gd")
const Encounters = preload("res://encounters.gd")
const Foe = preload("res://sentinel.gd")
const RIVAL_SCENES = [
	preload("res://assets/chars/lingfeng_pro.glb"),
	preload("res://assets/chars/muyu_pro.glb"),
]
const VTOL_WING_L = preload("res://assets/vehicles/vtol_wing_l.glb")
const VTOL_WING_R = preload("res://assets/vehicles/vtol_wing_r.glb")
const ANIME_SHADER = preload("res://shaders/anime_char.gdshader")

const TOTAL = 30
const MAX_ACTIVE_BOTS = 10
const SPAWN_RADIUS = 215.0
const DESPAWN_RADIUS = 255.0

const PHASES = [
	{"wait": 26.0, "shrink": 34.0, "target_r": 1020.0, "dps": 3.0},
	{"wait": 20.0, "shrink": 28.0, "target_r": 500.0, "dps": 6.0},
	{"wait": 16.0, "shrink": 24.0, "target_r": 210.0, "dps": 10.0},
	{"wait": 12.0, "shrink": 20.0, "target_r": 72.0, "dps": 15.0},
	{"wait": 8.0,  "shrink": 18.0, "target_r": 0.0,   "dps": 22.0},
]

const CALLSIGNS = [
	"沧风-02", "赤隼-03", "霜刃-04", "星弦-05", "流岚-06", "青霄-07", "破浪-08", "云隼-09", "炽羽-10", "惊蛰-11",
	"寒汐-12", "浮光-13", "千帆-14", "玄影-15", "白鹭-16", "孤鸿-17", "星陨-18", "青岚-19", "霁月-20", "逐风-21",
	"赤霄-22", "凌波-23", "霜华-24", "苍羽-25", "听涛-26", "极昼-27", "夜枭-28", "天穹-29", "鸣蝉-30"
]
const KILL_WEAPONS = ["流岚刀", "星弦弓", "惊雷拳", "脉冲连铳", "苍穹光矛", "高爆破片雷", "赤隼冲撞"]
const RIVAL_SUITS = [
	Color(1.16, 0.42, 0.36), # Crimson Vanguard
	Color(0.38, 0.78, 1.18), # Cyber Cobalt
	Color(1.15, 0.84, 0.34), # Solar SpecOps
	Color(0.42, 1.06, 0.76), # Emerald Recon
	Color(0.92, 0.50, 1.16), # Amethyst Phantom
	Color(0.92, 0.96, 1.04), # Ivory Frost
]
const TRAIL_COLS = ["5ef6ff", "ff7058", "ffd652", "d07aff", "62ff9e", "ff8cc8"]

var game: Node
var art := Art.new()
var rng := RandomNumberGenerator.new()
var active := false
var dropping := false
var elapsed := 0.0
var shield := 25.0
var max_shield := 100.0
var kills := 0
var damage_dealt := 0.0
var placement := TOTAL
var crates_opened := 0
var first_blood_taken := false
var kill_banner_title := ""
var kill_banner_sub := ""
var kill_banner_col := Color("ffdc86")
var kill_banner_timer := 0.0
var kill_banner_total := 2.8
var supply_plane: Node3D
var supply_plane_vel := Vector3.ZERO
var tier2_slots: Array[int] = []

# Tactical Backpack Consumables, Grenades & Vehicle Durability!
var medkits := 2
var grenades := 2
var smokes := 1
var heal_cast := 0.0
var heal_total := 2.0
var car_hp := 200.0
var car_max_hp := 200.0
var car_wrecked := false
var _car_smoke_acc := 0.0
var _heal_fx_acc := 0.0

# Dropship + 14 Simultaneous Rival Parachutists + Physical Grenades + Smoke Clouds
var dropship_node: Node3D
var dropship_vel := Vector3.ZERO
var parachutists: Array[Dictionary] = []
var active_nades: Array[Dictionary] = []
var smoke_clouds: Array[Dictionary] = []

# Storm zone state
var phase := 0
var shrinking := false
var phase_timer := 0.0
var zone_center := Vector2.ZERO
var zone_radius := 2150.0
var start_center := Vector2.ZERO
var start_radius := 2150.0
var next_center := Vector2.ZERO
var next_radius := 1020.0
var storm_edge := 0.0
var storm_tick_acc := 0.0
var storm_wall: MeshInstance3D
var hot_zone_center := Vector2.ZERO
var hot_zone_radius := 165.0
var final_slowmo := 0.0

# Contenders, Loot Crates, Air-Drops & Kill Feed
var contenders: Array[Dictionary] = []
var loot_boxes: Array[Dictionary] = []
var airdrops: Array[Dictionary] = []
var feed: Array[Dictionary] = []
var skirmish_timer := 4.5
var airdrop_timer := 14.0
var root_props: Node3D

func _build_storm_wall():
	if is_instance_valid(storm_wall): storm_wall.queue_free()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 1.0
	cyl.bottom_radius = 1.0
	cyl.height = 760.0
	cyl.radial_segments = 96
	cyl.rings = 8
	cyl.cap_top = false
	cyl.cap_bottom = false
	var mat := ShaderMaterial.new()
	mat.shader = Shader.new()
	mat.shader.code = """shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;
varying vec3 wp;
varying float vy;
void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vy = clamp(VERTEX.y / 760.0 + 0.5, 0.0, 1.0);
}
void fragment() {
	float ang = atan(wp.z, wp.x);
	float scan = pow(0.5 + 0.5 * sin(wp.y * 0.42 - TIME * 4.5), 2.4);
	float grid = pow(0.5 + 0.5 * sin(ang * 56.0 + wp.y * 0.12 + TIME * 1.4), 3.0);
	float rim = 1.0 - abs(dot(normalize(NORMAL), normalize(VIEW)));
	float ground_band = exp(-max(0.0, wp.y - 4.0) * 0.035);
	float edge_fade = smoothstep(0.0, 0.04, vy) * smoothstep(1.0, 0.74, vy);
	vec3 col = mix(vec3(0.54, 0.18, 1.0), vec3(0.32, 0.90, 1.0), scan * 0.48 + rim * 0.52);
	col += vec3(0.95, 0.48, 1.0) * (grid * 0.60 + ground_band * 0.85);
	ALBEDO = col * 1.45;
	ALPHA = clamp((0.28 + 0.30 * rim + 0.18 * scan + 0.14 * grid + 0.25 * ground_band) * edge_fade, 0.0, 0.76);
}"""
	storm_wall = MeshInstance3D.new()
	storm_wall.mesh = cyl
	storm_wall.material_override = mat
	storm_wall.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	storm_wall.extra_cull_margin = 4500.0
	add_child(storm_wall)
	_sync_storm_wall()

func _sync_storm_wall():
	if not is_instance_valid(storm_wall): return
	var r := maxf(0.8, zone_radius)
	storm_wall.position = Vector3(zone_center.x, 300.0, zone_center.y)
	storm_wall.scale = Vector3(r, 1.0, r)

func alive_count() -> int:
	var n := 1 if (game and game.hp > 0.0) else 0
	for c in contenders:
		if c.alive: n += 1
	return n

func push_feed(text: String, col: Color):
	feed.push_front({"text": text, "col": col, "time": 6.2})
	while feed.size() > 4: feed.pop_back()

func has_tier2(slot: int) -> bool:
	return slot in tier2_slots

func start(owner: Node):
	game = owner
	if active: cleanup_match()
	else:
		if game.mode == game.Mode.TITLE:
			game.mode = game.Mode.PLAY
		game.park_solo()
		game.car.visible = true
	active = true
	rng.randomize()
	elapsed = 0.0
	shield = 25.0
	kills = 0
	damage_dealt = 0.0
	placement = TOTAL
	crates_opened = 0
	first_blood_taken = false
	kill_banner_title = ""
	kill_banner_sub = ""
	kill_banner_timer = 0.0
	tier2_slots.clear()
	feed.clear()
	medkits = 2
	grenades = 2
	smokes = 1
	heal_cast = 0.0
	car_hp = car_max_hp
	car_wrecked = false
	_car_smoke_acc = 0.0
	_heal_fx_acc = 0.0
	skirmish_timer = 4.2
	airdrop_timer = 14.0
	storm_edge = 0.0
	storm_tick_acc = 0.0
	final_slowmo = 0.0
	hot_zone_center = Island.CITY if rng.randf() < 0.55 else (Island.START + Vector2(-42.0, -96.0))
	hot_zone_radius = 165.0

	root_props = Node3D.new()
	root_props.name = "RoyaleProps"
	add_child(root_props)

	game.duel = Encounters.new()
	game.duel.prepare(game)

	var world: Island = game.world
	phase = 0
	shrinking = false
	phase_timer = float(PHASES[0].wait)
	zone_center = _pick_land_point(Island.START + Vector2(120.0, -340.0), 680.0, world)
	zone_radius = 2250.0
	start_center = zone_center
	start_radius = zone_radius
	next_radius = float(PHASES[0].target_r)
	next_center = _pick_land_point(zone_center, 650.0, world)
	_build_storm_wall()

	_spawn_initial_loot(world)

	contenders.clear()
	for i in TOTAL - 1:
		var spot := _pick_land_point(zone_center, 1850.0, world)
		if i < 4:
			spot = _pick_land_point(Island.START + Vector2(rng.randf_range(-160., 160.), rng.randf_range(-240., -60.)), 100.0, world)
		contenders.append({
			"id": i,
			"name": CALLSIGNS[i % CALLSIGNS.size()],
			"pos": spot,
			"hp": 96.0 if i % 2 == 0 else 82.0,
			"kind": i % 2,
			"alive": true,
			"kills": 0,
			"foe": null,
			"ap": null,
			"clips": {},
			"cur_clip": "",
			"prev_pos": spot,
		})

	var car_spot := _pick_land_point(Island.START + Vector2(22., -125.), 45.0, world)
	game.car.park(world, car_spot, 0.25)

	# High-Altitude Sky-Drop Opening + Transport Dropship + 14 Simultaneous Rival Parachutists!
	var drop_origin := Island.START + Vector2(rng.randf_range(-35., 35.), -35.)
	_spawn_dropship_and_rivals(world, drop_origin)
	game.relocate(drop_origin)
	game.altitude = 232.0
	game.grounded = false
	game.gliding = true
	game.vertical = -2.2
	game.stamina = 100.0
	game.hp = 100.0
	game.hero.equip(3)
	game.hero.set_tier2(false)
	game.hero.position = Vector3(game.pos.x, game.altitude, game.pos.y)
	game.pitch = -0.30
	game.invulnerable = 2.0
	game.hide_ui = false
	game.notice_time = 0.0
	game.region_time = 0.0
	dropping = true
	game.camera_step(0.0, true)
	game.switch(game.Mode.PLAY)
	game.sound.play("gong", -10., 1.18)
	push_feed("苍穹运载舰已过境 · 30 名行者全员空降 %s!" % Island.MAP_SHORT[world.map_id], Color("84ffeb"))
	game.notify("苍穹吃鸡 · 30人空降决战  |  X 打药充能 · C 高爆手雷 · Shift+C 烟雾弹", 5.2)

func _make_parafoil_mesh() -> ArrayMesh:
	# Sleek arched 7-cell commercial Ram-Air Parafoil Wing (ZERO ellipsoid mushroom!)
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var idx := PackedInt32Array()
	var cols := 10
	var rows := 3
	for r in rows + 1:
		var v := float(r) / float(rows) # 0 = leading edge, 1 = trailing edge
		var z := lerpf(-1.25, 1.25, v)
		var chord_camber := sin(v * PI) * 0.28
		for c in cols + 1:
			var u := (float(c) / float(cols)) * 2.0 - 1.0 # -1 .. +1 span
			var x := u * 3.15
			var arch := (1.0 - u * u * 0.85) * 0.88
			var rib := absf(sin(float(c) * PI)) * 0.06
			var y := arch + chord_camber + rib
			verts.append(Vector3(x, y, z))
			norms.append(Vector3(u * 0.45, 1.0, (v - 0.5) * 0.25).normalized())
	for r in rows:
		for c in cols:
			var a := r * (cols + 1) + c
			var b := a + 1
			var d := (r + 1) * (cols + 1) + c
			var e := d + 1
			idx.append_array([a, b, d, b, e, d])
	return art.array_mesh(verts, idx, norms)

func _spawn_dropship_and_rivals(world: Island, drop_origin: Vector2):
	parachutists.clear()
	# 1. Sculpted Aerodynamic Skywake VTOL Heavy Transport Dropship soaring overhead at Y=268m!
	dropship_node = art.node(root_props, Vector3(drop_origin.x, 268.0, drop_origin.y - 36.0))
	# Tapered aerodynamic fuselage + pointed stealth nose cone + panoramic cyan flight deck + angled V-tail!
	art.piece(dropship_node, "tube", Vector3(0., 0., 0.5), Vector3(5.6, 22.0, 3.8), "263648", 0., Vector3(PI * 0.5, 0., 0.))
	art.piece(dropship_node, "cone", Vector3(0., -0.15, -14.2), Vector3(5.4, 8.8, 3.6), "dbe6f0", 0., Vector3(-PI * 0.5, 0., 0.))
	art.piece(dropship_node, "cone", Vector3(0., 0.35, 14.0), Vector3(4.6, 7.6, 3.0), "1c2836", 0., Vector3(PI * 0.5, 0., 0.))
	art.piece(dropship_node, "orb", Vector3(0., 1.35, -8.8), Vector3(4.2, 1.85, 7.8), "4ef4ff", 2.8)
	art.piece(dropship_node, "box", Vector3(0., 2.15, 0.2), Vector3(2.2, 0.85, 16.5), "e4edf6")
	art.piece(dropship_node, "box", Vector3(0., -1.4, -1.5), Vector3(4.4, 0.65, 14.0), "16222e")
	for sx: float in [-1.0, 1.0]:
		var fin := art.piece(dropship_node, "box", Vector3(sx * 2.4, 2.8, 10.6), Vector3(0.45, 4.6, 5.2), "e63946", 0., Vector3(0.22, 0., -sx * 0.42))
		fin.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		art.piece(dropship_node, "orb", Vector3(sx * 12.2, 0.5, -1.2), Vector3(0.55, 0.55, 0.55), "ff3a44" if sx < 0 else "48ff9c", 5.0)
	var wl: Node3D = VTOL_WING_L.instantiate()
	var wr: Node3D = VTOL_WING_R.instantiate()
	wl.position = Vector3(-2.8, 0.45, -1.5); wl.scale = Vector3.ONE * 5.2
	wr.position = Vector3( 2.8, 0.45, -1.5); wr.scale = Vector3.ONE * 5.2
	dropship_node.add_child(wl)
	dropship_node.add_child(wr)
	for sx: float in [-3.8, 3.8]:
		art.piece(dropship_node, "tube", Vector3(sx, -0.35, 9.8), Vector3(2.1, 4.4, 2.1), "1c2834", 0., Vector3(PI * 0.5, 0., 0.))
		art.piece(dropship_node, "ring", Vector3(sx, -0.35, 12.0), Vector3(2.0, 0.45, 2.0), "5ef8ff", 4.6, Vector3(PI * 0.5, 0., 0.))
		art.piece(dropship_node, "cone", Vector3(sx, -0.35, 14.5), Vector3(1.5, 4.8, 1.5), "7cf8ff", 5.2, Vector3(PI * 0.5, 0., 0.))
	for mi_n in dropship_node.find_children("*", "MeshInstance3D", true, false):
		var mi := mi_n as MeshInstance3D
		if mi:
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mi.visibility_range_end = 2400.0
	dropship_vel = Vector3(0.0, 0.0, -52.0)

	# 2. 14 Simultaneous Rival Parachutists with Arched Cellular Ram-Air Parafoil Wings + Colored Smoke!
	var parafoil_mesh := _make_parafoil_mesh()
	for i in 14:
		var ang := (float(i) / 14.0) * TAU + rng.randf_range(-0.18, 0.18)
		var ring_r := rng.randf_range(16.0, 68.0)
		var start_p := Vector3(drop_origin.x + cos(ang) * ring_r, rng.randf_range(212.0, 254.0), drop_origin.y + sin(ang) * ring_r - rng.randf_range(12.0, 58.0))
		var target_xz: Vector2 = Vector2(contenders[i].pos) if i < contenders.size() else _pick_land_point(drop_origin, 280.0, world)
		var land_y: float = world.height(target_xz)
		var col_hex: String = TRAIL_COLS[i % TRAIL_COLS.size()]
		var p_node := art.node(root_props, start_p)
		art.piece(p_node, "box", Vector3(0., 0., 0.), Vector3(0.42, 1.35, 0.34), "edf4fa")
		var wing_m := StandardMaterial3D.new()
		wing_m.albedo_color = Color(col_hex)
		wing_m.roughness = 0.58
		wing_m.cull_mode = BaseMaterial3D.CULL_DISABLED
		wing_m.emission_enabled = true
		wing_m.emission = Color(col_hex)
		wing_m.emission_energy_multiplier = 0.45
		var canopy := art.mesh_node(p_node, parafoil_mesh, wing_m, Vector3(0., 2.25, 0.))
		canopy.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		art.piece(p_node, "orb", Vector3(0., -0.45, 0.35), Vector3(0.34, 0.34, 0.34), col_hex, 4.2)
		for sx: float in [-2.2, 2.2]:
			var ln := art.piece(p_node, "tube", Vector3(sx * 0.48, 1.35, 0.), Vector3(0.035, 2.6, 0.035), "e2ecf5")
			ln.rotation.z = -sx * 0.36
		for mi_n in p_node.find_children("*", "MeshInstance3D", true, false):
			var mi := mi_n as MeshInstance3D
			if mi: mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parachutists.append({
			"node": p_node, "pos": start_p, "target": Vector3(target_xz.x, land_y + 0.5, target_xz.y),
			"col": col_hex, "smoke_t": rng.randf_range(0.0, 0.14), "landed": false,
		})

func _dress_rival_humanoid(foe: Foe, contender: Dictionary):
	# Replace robot sentinel shell with genuine high-poly skeletal anime Windrunner rival!
	if is_instance_valid(foe.shell):
		foe.shell.visible = false
	var cid: int = int(contender.id)
	var inst: Node3D = RIVAL_SCENES[cid % RIVAL_SCENES.size()].instantiate()
	inst.name = "RoyaleRivalRig"
	var suit_tint: Color = RIVAL_SUITS[cid % RIVAL_SUITS.size()]
	var accent_hex: String = TRAIL_COLS[cid % TRAIL_COLS.size()]
	for mi_n in inst.find_children("*", "MeshInstance3D", true, false):
		var mi := mi_n as MeshInstance3D
		if not mi or not mi.mesh: continue
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.visibility_range_end = 185.0
		for s in mi.mesh.get_surface_count():
			var m := mi.mesh.surface_get_material(s)
			if not m is StandardMaterial3D: continue
			var src_m := m as StandardMaterial3D
			var mlow := src_m.resource_name.to_lower()
			var sm := ShaderMaterial.new()
			sm.resource_name = src_m.resource_name
			sm.shader = ANIME_SHADER
			sm.set_shader_parameter("has_tex", src_m.albedo_texture != null)
			if src_m.albedo_texture: sm.set_shader_parameter("albedo_tex", src_m.albedo_texture)
			var use_a := src_m.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED or "lash" in mlow or "brow" in mlow or "eyeline" in mlow or "highlight" in mlow or "extra" in mlow or "hair" in mlow
			sm.set_shader_parameter("use_alpha", use_a)
			var tint := src_m.albedo_color
			var mtype := 0
			if "eye" in mlow or "highlight" in mlow: mtype = 3
			elif "hair" in mlow: mtype = 2
			elif "skin" in mlow or "face" in mlow or "body" in mlow: mtype = 1
			elif "heropack" in mlow and "glow" in mlow:
				mtype = 4
				sm.set_shader_parameter("emissive_col", Color(accent_hex))
				sm.set_shader_parameter("emissive_strength", 2.8)
			else:
				tint = tint * suit_tint
			sm.set_shader_parameter("albedo_tint", tint)
			sm.set_shader_parameter("mat_type", mtype)
			sm.set_shader_parameter("rough_val", 0.14 if mtype == 3 else (0.44 if mtype == 2 else 0.56))
			sm.set_shader_parameter("rim_strength", 0.42)
			mi.set_surface_override_material(s, sm)
	foe.add_child(inst)
	var r_shad := art.blob(inst, Vector2(0.95, 0.95))
	r_shad.position.y = 0.045
	# Equip tactical rifle silhouette at rival's side for instant silhouette readability
	var gun := art.piece(inst, "box", Vector3(0.34, 1.08, -0.32), Vector3(0.08, 0.11, 0.72), "222c38")
	var barrel := art.piece(inst, "box", Vector3(0.34, 1.09, -0.72), Vector3(0.05, 0.05, 0.24), accent_hex, 2.4)
	gun.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	barrel.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var ap: AnimationPlayer = null
	var clips := {"idle": "", "walk": "", "run": ""}
	var aps := inst.find_children("*", "AnimationPlayer", true, false)
	if not aps.is_empty():
		ap = aps[0] as AnimationPlayer
		for aname in ap.get_animation_list():
			var ln := String(aname).to_lower()
			var anim := ap.get_animation(aname)
			if anim: anim.loop_mode = Animation.LOOP_LINEAR
			if "idle" in ln: clips["idle"] = String(aname)
			elif "walk" in ln: clips["walk"] = String(aname)
			elif "run" in ln: clips["run"] = String(aname)
		if not clips["run"].is_empty(): ap.play(clips["run"])
	contender.ap = ap
	contender.clips = clips
	contender.cur_clip = "run"
	contender.prev_pos = foe.flat()

# ----------------------------------------------------------------------
# Tactical Consumables (X = Medkit/Shield Cell) & Grenades (C = Frag / Shift+C = Smoke)
# ----------------------------------------------------------------------
func use_medkit() -> bool:
	if not active or game.driving or dropping: return false
	if heal_cast > 0.0: return false
	if medkits <= 0:
		game.stunt_toast = "战术医疗护盾包已耗尽 · 搜寻补给箱补充"
		game.stunt_toast_time = 2.0
		game.stunt_toast_col = Color("ff8c6a")
		return false
	if game.hp >= 99.5 and shield >= max_shield - 0.5:
		game.stunt_toast = "生命与护盾已满，无需打药"
		game.stunt_toast_time = 1.6
		game.stunt_toast_col = Color("84ffeb")
		return false
	heal_cast = heal_total
	game.sound.play("orb", -12., 1.15)
	return true

func throw_grenade(is_smoke := false) -> bool:
	if not active or game.driving or dropping: return false
	if is_smoke:
		if smokes <= 0:
			game.stunt_toast = "烟雾弹已耗尽"
			game.stunt_toast_time = 1.6
			game.stunt_toast_col = Color("ff8c6a")
			return false
		smokes -= 1
	else:
		if grenades <= 0:
			game.stunt_toast = "高爆手雷已耗尽"
			game.stunt_toast_time = 1.6
			game.stunt_toast_col = Color("ff8c6a")
			return false
		grenades -= 1
	var aim_dir: Vector3 = -game.camera.global_basis.z.normalized()
	var origin: Vector3 = game.hero.position + Vector3.UP * 1.45 + aim_dir * 0.65
	var vel: Vector3 = aim_dir * 23.5 + Vector3.UP * 6.8
	var node := art.node(root_props, origin)
	var body_c := "5ef4ff" if is_smoke else "344638"
	var led_c := "88fbff" if is_smoke else "ff3a2c"
	var bm := art.piece(node, "tube", Vector3.ZERO, Vector3(0.18, 0.34, 0.18), body_c)
	var lm := art.piece(node, "orb", Vector3(0., 0.18, 0.), Vector3(0.14, 0.10, 0.14), led_c, 4.2)
	bm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	lm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	active_nades.append({
		"node": node, "led": lm, "pos": origin, "vel": vel,
		"fuse": 1.85 if is_smoke else 2.1, "smoke": is_smoke, "bounces": 0,
	})
	game.sound.play("dash", -12., 1.38)
	game.stunt_toast = "已投掷战术烟雾弹!" if is_smoke else "已投掷高爆破片雷 · 2秒引爆!"
	game.stunt_toast_time = 1.8
	game.stunt_toast_col = Color("86f8ff") if is_smoke else Color("ff9e58")
	return true

func _detonate_nade(nd: Dictionary):
	var pos: Vector3 = nd.pos
	var is_smoke: bool = nd.smoke
	if is_instance_valid(nd.node): (nd.node as Node3D).queue_free()
	if is_smoke:
		# Deploying concealing tactical smoke cloud!
		smoke_clouds.append({"pos": pos, "life": 14.0, "puff_t": 0.0})
		for _k in 6:
			game.fx.smoke(pos + Vector3(rng.randf_range(-2.6, 2.6), rng.randf_range(0.6, 2.4), rng.randf_range(-2.6, 2.6)), "d6f2ff")
		game.fx.pulse(pos + Vector3.UP * 0.25, "88f8ff", 9.5, Vector3.UP)
		game.sound.play("wind", -8., 0.72)
		push_feed("战术烟雾弹已展开 · 掩护区域持续 14 秒", Color("86f8ff"))
		return
	# High-Explosive Frag Blast!
	game.fx.burst(pos + Vector3.UP * 0.5, "ff7a2e", 38, 2.15)
	game.fx.burst(pos + Vector3.UP * 0.7, "ffe688", 22, 1.55)
	game.fx.pulse(pos + Vector3.UP * 0.2, "ff8438", 13.5, Vector3.UP)
	game.fx.smoke(pos + Vector3.UP * 1.1, "2c2e34")
	game.sound.play("break", -6., 0.62)
	game.sound.play("gong", -10., 0.55)
	if pos.distance_to(game.focus()) < 26.0:
		game.shake = maxf(game.shake, 0.26)
	if game.world.life:
		game.world.life.disturb(pos, 48.0, "blast", game.fx, game.sound)
	for foe in game.duel.foes.duplicate():
		var d: float = foe.center().distance_to(pos)
		if d < 12.5:
			var falloff := clampf(1.0 - d / 13.5, 0.35, 1.0)
			game.duel.damage(foe, 98.0 * falloff, "ff8c3a", Vector3.INF, -1)

# ----------------------------------------------------------------------
# Vehicle Durability, Smoke, Flames & Fiery Explosion in BR!
# ----------------------------------------------------------------------
func damage_vehicle(amount: float) -> bool:
	if not active or not game.driving: return false
	car_hp = maxf(0.0, car_hp - amount)
	game.fx.burst(game.car.position + Vector3.UP * 1.0, "ff9e42", 10, 0.95)
	game.shake = maxf(game.shake, 0.16)
	game.sound.play("hit", -10., 0.78)
	if car_hp <= 0.0:
		_explode_vehicle()
	return true

func _explode_vehicle():
	if car_wrecked: return
	car_wrecked = true
	var cpos: Vector3 = game.car.position
	game.fx.burst(cpos + Vector3.UP * 1.2, "ff6a28", 48, 2.4)
	game.fx.burst(cpos + Vector3.UP * 1.6, "ffe478", 28, 1.8)
	game.fx.pulse(cpos + Vector3.UP * 0.4, "ff7a32", 16.0, Vector3.UP)
	game.fx.smoke(cpos + Vector3.UP * 1.4, "24262c")
	game.sound.play("break", -5., 0.55)
	game.sound.play("gong", -8., 0.52)
	game.shake = 0.38
	if game.driving:
		game.driving = false
		game.car.set_driver(false)
		game.car.speed = 0.0
		game.car.aero_mode = false
		game.hero.visible = true
		var eject := Vector2(cpos.x, cpos.z) + Vector2(3.6, 0.0).rotated(game.car.yaw)
		game.pos = eject
		game.altitude = maxf(game.world.height(eject), cpos.y) + 1.2
		game.vertical = 7.5
		game.grounded = false
		game.hero.position = Vector3(game.pos.x, game.altitude, game.pos.y)
		game.invulnerable = 1.2
	push_feed("赤隼超跑引擎爆炸! 按 V 呼叫新载具", Color("ff6e54"))
	game.notify("⚠ 载具已引爆 · 已紧急弹射! 按 V 可重新呼叫赤隼", 3.4)

func reset_vehicle_hp():
	car_hp = car_max_hp
	car_wrecked = false

func _pick_land_point(origin: Vector2, spread: float, world: Island) -> Vector2:
	for _attempt in 42:
		var ang := rng.randf() * TAU
		var rad := sqrt(rng.randf()) * spread
		var p := (origin + Vector2(cos(ang), sin(ang)) * rad).clamp(Vector2.ONE * (-Island.EDGE + 160.), Vector2.ONE * (Island.EDGE - 160.))
		var h := world.height(p)
		if h > Island.SEA + 2.5 and world.slope(p).y > 0.72 and not world.blocked(p, h, 1.4):
			return p
	return Island.START + Vector2(rng.randf_range(-60., 60.), rng.randf_range(-90., -20.))

func _spawn_initial_loot(world: Island):
	loot_boxes.clear()
	airdrops.clear()
	var spots: Array[Vector3] = []
	for p2 in [
		Island.START + Vector2(-24., -65.),
		Island.START + Vector2(36., -82.),
		Island.START + Vector2(-58., -135.),
		Island.CITY + Vector2(-45., 25.),
		Island.CITY + Vector2(55., -35.),
		Island.CITY + Vector2(15., 85.),
	]:
		spots.append(Vector3(p2.x, world.height(p2), p2.y))
	for s in Island.SITES:
		spots.append(Vector3(s.x + 8., world.height(s + Vector2(8., 6.)), s.y + 6.))
		spots.append(Vector3(s.x - 14., world.height(s + Vector2(-14., -8.)), s.y - 8.))
	for isle in Island.OUTER_ISLES:
		var ip: Vector2 = isle.pos
		for k in 2:
			var lp := _pick_land_point(ip, 280., world)
			spots.append(Vector3(lp.x, world.height(lp), lp.y))
	for sk in Island.SKY_ISLANDS:
		var sp: Vector2 = sk.pos
		spots.append(Vector3(sp.x + 8., float(sk.y), sp.y + 6.))
	for _i in 16:
		var rp := _pick_land_point(zone_center, 1550., world)
		spots.append(Vector3(rp.x, world.height(rp), rp.y))
	# High-tier Hot-Drop Zone guaranteed Purple/Gold elite loot crates!
	for hi in 4:
		var hp2 := _pick_land_point(hot_zone_center, 95.0, world)
		_create_crate(Vector3(hp2.x, world.height(hp2), hp2.y), 2 if hi == 0 else 1, false)
	for idx in spots.size():
		var tier := 2 if idx % 6 == 0 else (1 if idx % 2 == 0 else 0)
		_create_crate(spots[idx], tier, false)

func _create_crate(pos3: Vector3, tier: int, is_airdrop: bool) -> Dictionary:
	var col_hex := "4ef2ff" if tier == 0 else ("c86eff" if tier == 1 else "ffcf48")
	var label := "战术补给箱" if tier == 0 else ("精英军备箱" if tier == 1 else "苍穹空投箱")
	var node := art.node(root_props, pos3)
	var sc := 1.45 if is_airdrop else 1.05
	var body_col := "8f2824" if is_airdrop else ("26213d" if tier == 1 else "1a2a38")
	art.piece(node, "box", Vector3(0., 0.52 * sc, 0.), Vector3(1.48, 0.96, 1.18) * sc, body_col)
	art.piece(node, "box", Vector3(0., 1.04 * sc, 0.), Vector3(1.24, 0.18, 0.96) * sc, "2d3a46")
	art.piece(node, "box", Vector3(0., 0.54 * sc, 0.), Vector3(1.54, 0.14, 1.24) * sc, col_hex, 2.8)
	for sx: float in [-0.68, 0.68]:
		for sz: float in [-0.52, 0.52]:
			art.piece(node, "box", Vector3(sx * sc, 0.52 * sc, sz * sc), Vector3(0.20, 1.04, 0.20) * sc, "cfd8e0")
	art.piece(node, "ring", Vector3(0., 1.34 * sc, 0.), Vector3(0.95, 0.22, 0.95) * sc, col_hex, 2.6)
	art.piece(node, "gem", Vector3(0., 1.68 * sc, 0.), Vector3(0.30, 0.58, 0.30) * sc, col_hex, 3.4)
	var beam: MeshInstance3D = null
	if tier >= 1 or is_airdrop:
		var bmat := ShaderMaterial.new()
		bmat.shader = Shader.new()
		bmat.shader.code = """shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_add;
uniform vec3 col = vec3(1.0, 0.82, 0.28);
varying float vy;
void vertex() { vy = clamp(VERTEX.y + 0.5, 0.0, 1.0); }
void fragment() {
	float fres = pow(max(0.0, abs(dot(NORMAL, VIEW))), 1.5);
	ALBEDO = col * 1.4;
	ALPHA = smoothstep(0.0, 0.06, vy) * pow(1.0 - vy, 1.3) * fres * 0.48;
}"""
		bmat.set_shader_parameter("col", Vector3(1.0, 0.42, 0.18) if is_airdrop else Vector3(0.76, 0.38, 1.0))
		beam = art.mesh_node(node, art.shapes.tube, bmat, Vector3.UP * (120.0 if is_airdrop else 24.0))
		beam.scale = Vector3(1.6 if is_airdrop else 0.55, 240.0 if is_airdrop else 48.0, 1.6 if is_airdrop else 0.55)
		beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var entry := {
		"node": node, "pos": pos3, "tier": tier, "label": label,
		"opened": false, "airdrop": is_airdrop, "beam": beam
	}
	loot_boxes.append(entry)
	return entry

func _spawn_airdrop():
	var world: Island = game.world
	var drop_xz := _pick_land_point(next_center, maxf(65.0, next_radius * 0.65), world)
	var land_y := world.height(drop_xz)
	var start_y := land_y + 185.0
	var entry := _create_crate(Vector3(drop_xz.x, start_y, drop_xz.y), 2, true)
	# Sculpted 2.0x 7-Cell Commercial Tactical Parafoil Canopy (ZERO ellipsoid mushroom!)
	var chute := art.node(entry.node, Vector3.UP * 5.2)
	var pf_mesh := _make_parafoil_mesh()
	var wing_m := StandardMaterial3D.new()
	wing_m.albedo_color = Color("d83a34")
	wing_m.roughness = 0.52
	wing_m.cull_mode = BaseMaterial3D.CULL_DISABLED
	wing_m.emission_enabled = true
	wing_m.emission = Color("ff8c3a")
	wing_m.emission_energy_multiplier = 0.38
	var canopy := art.mesh_node(chute, pf_mesh, wing_m, Vector3(0., 1.8, 0.))
	canopy.scale = Vector3(1.95, 1.85, 1.85)
	canopy.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var trim := art.piece(chute, "box", Vector3(0., 3.15, 0.), Vector3(10.8, 0.14, 0.55), "ffcf48", 1.8)
	trim.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for side_i in 4:
		var sx: float = -4.2 if side_i < 2 else 4.2
		var sz: float = -1.2 if side_i % 2 == 0 else 1.2
		var p_rope := art.piece(chute, "tube", Vector3(sx * 0.45, 0.25, sz * 0.45), Vector3(0.055, 5.4, 0.055), "e8eff5")
		p_rope.rotation = Vector3(-sz * 0.22, 0.0, sx * 0.14)
		p_rope.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	airdrops.append({"entry": entry, "chute": chute, "land_y": land_y, "landed": false, "smoke_t": 0.0})
	# Roaring High-Altitude Supply Transport Plane sweeping directly overhead along the drop axis!
	_spawn_supply_plane(Vector3(drop_xz.x, start_y + 34.0, drop_xz.y))
	push_feed("苍穹运载机空投补给已投送 · 追踪金色光柱与红色信号烟!", Color("ffdc86"))
	game.sound.play("orb", -10., 0.85)
	game.sound.play("gong", -14., 0.62)

func _spawn_supply_plane(drop_origin: Vector3):
	if is_instance_valid(supply_plane): supply_plane.queue_free()
	var ang := rng.randf() * TAU
	var fwd := Vector3(sin(ang), 0.0, cos(ang))
	supply_plane = art.node(root_props, drop_origin - fwd * 140.0)
	supply_plane.rotation.y = atan2(-fwd.x, -fwd.z)
	art.piece(supply_plane, "tube", Vector3(0., 0., 0.), Vector3(3.8, 16.5, 2.8), "243446", 0., Vector3(PI * 0.5, 0., 0.))
	art.piece(supply_plane, "cone", Vector3(0., -0.1, -10.5), Vector3(3.6, 6.2, 2.6), "e2ecf5", 0., Vector3(-PI * 0.5, 0., 0.))
	art.piece(supply_plane, "cone", Vector3(0., 0.25, 10.2), Vector3(3.2, 5.4, 2.2), "1a2634", 0., Vector3(PI * 0.5, 0., 0.))
	art.piece(supply_plane, "orb", Vector3(0., 0.9, -6.2), Vector3(2.8, 1.25, 5.2), "5ef4ff", 2.8)
	var swl: Node3D = VTOL_WING_L.instantiate()
	var swr: Node3D = VTOL_WING_R.instantiate()
	swl.position = Vector3(-2.1, 0.3, -1.0); swl.scale = Vector3.ONE * 3.8
	swr.position = Vector3( 2.1, 0.3, -1.0); swr.scale = Vector3.ONE * 3.8
	supply_plane.add_child(swl)
	supply_plane.add_child(swr)
	for sx: float in [-1.0, 1.0]:
		art.piece(supply_plane, "box", Vector3(sx * 1.75, 2.1, 7.6), Vector3(0.35, 3.4, 3.8), "e63946", 0., Vector3(0.22, 0., -sx * 0.42))
	for sx: float in [-2.8, 2.8]:
		art.piece(supply_plane, "ring", Vector3(sx, -0.3, 8.2), Vector3(1.4, 0.35, 1.4), "5ef8ff", 4.5, Vector3(PI * 0.5, 0., 0.))
		art.piece(supply_plane, "cone", Vector3(sx, -0.3, 10.4), Vector3(1.0, 3.6, 1.0), "7cf8ff", 5.2, Vector3(PI * 0.5, 0., 0.))
	for mi_n in supply_plane.find_children("*", "MeshInstance3D", true, false):
		var mi := mi_n as MeshInstance3D
		if mi:
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mi.visibility_range_end = 2600.0
	supply_plane_vel = fwd * 68.0

func nearest_airdrop_xz() -> Vector2:
	if not active or not game: return Vector2.INF
	var best_p := Vector2.INF
	var best_d := INF
	for ad in airdrops:
		var entry: Dictionary = ad.entry
		if entry.opened: continue
		var p2 := Vector2(float(entry.pos.x), float(entry.pos.z))
		var d: float = p2.distance_to(game.pos)
		if d < best_d:
			best_d = d
			best_p = p2
	return best_p

func match_grade() -> Dictionary:
	var score := kills * 24 + int(damage_dealt / 18.0) + crates_opened * 8 + (65 if placement == 1 else (38 if placement <= 3 else (22 if placement <= 8 else 8)))
	if placement == 1 and score >= 115:
		return {"grade": "SSS", "title": "苍穹之王 · 传奇吃鸡", "col": Color("ffcf48")}
	elif placement == 1 or score >= 88:
		return {"grade": "S", "title": "王牌猎手 · 绝境称雄", "col": Color("5ef6ff")}
	elif score >= 62:
		return {"grade": "A", "title": "锋芒毕露 · 精英行者", "col": Color("5ef2a8")}
	elif score >= 36:
		return {"grade": "B", "title": "风暴突围 · 渐入佳境", "col": Color("9ce4ff")}
	return {"grade": "C", "title": "初入苍穹 · 再接再厉", "col": Color("d8e6f2")}

func absorb_damage(amount: float) -> float:
	if not active or shield <= 0.0: return amount
	var blocked := minf(shield, amount)
	shield -= blocked
	if blocked > 0.0:
		game.fx.burst(game.focus(), "5ef6ff", 8, 0.72)
		if shield <= 0.0:
			game.sound.play("break", -10., 1.25)
			game.stunt_toast = "护甲已碎裂  ·  按 X 使用医疗护盾包!"
			game.stunt_toast_time = 2.2
			game.stunt_toast_col = Color("ff7868")
	return maxf(0.0, amount - blocked)

func on_foe_eliminated(foe: Foe, killer_tag := ""):
	if not active: return
	for c in contenders:
		if c.foe == foe:
			c.alive = false
			c.foe = null
			c.ap = null
			if killer_tag.is_empty():
				kills += 1
				var wname: String = Avatar.NAMES[game.hero.selected] if not game.driving else "赤隼超跑"
				push_feed("你  [%s]  淘汰  %s" % [wname, String(c.name)], Color("ffdc86"))
				game.award_credits(35, "淘汰 %s · 剩余 %d 人" % [String(c.name), alive_count()], true, Color("ffdc86"))
				# Commercial Kill-Streak Banner Callout + Escalating Harmonic Chime!
				if not first_blood_taken:
					first_blood_taken = true
					kill_banner_title = "FIRST BLOOD · 先声夺人"
					kill_banner_col = Color("ff5e48")
				elif kills == 2:
					kill_banner_title = "DOUBLE KILL · 双星连破"
					kill_banner_col = Color("ffbe48")
				elif kills == 3:
					kill_banner_title = "TRIPLE KILL · 三杀绝尘"
					kill_banner_col = Color("ff8c38")
				elif kills == 4:
					kill_banner_title = "QUADRA KILL · 四杀震穹"
					kill_banner_col = Color("ff4ca8")
				elif kills >= 5:
					kill_banner_title = "DOMINATING · 苍穹主宰 (%d杀)" % kills
					kill_banner_col = Color("5ef6ff")
				else:
					kill_banner_title = "ELIMINATED · 淘汰对手"
					kill_banner_col = Color("ffdc86")
				kill_banner_sub = "以 %s 终结 %s   ·   当前剩余 %d 人" % [wname, String(c.name), alive_count()]
				kill_banner_timer = kill_banner_total
				game.sound.play("upgrade", -11., 1.10 + minf(0.35, float(kills) * 0.05))
			else:
				first_blood_taken = true
				push_feed("%s  [现场火拼]  淘汰  %s" % [killer_tag, String(c.name)], Color("ff9e76"))
			_create_crate(foe.position, 1, false)
			_check_victory()
			return

func interact_loot() -> bool:
	if not active: return false
	var p: Vector3 = game.car.position if game.driving else game.hero.position
	for box in loot_boxes:
		if box.opened: continue
		if p.distance_to(box.pos) < 5.2:
			_collect_crate(box)
			return true
	return false

func _collect_crate(box: Dictionary):
	box.opened = true
	crates_opened += 1
	var n: Node3D = box.node
	n.visible = false
	var tier: int = box.tier
	var sh_gain: float = [35.0, 65.0, 100.0][tier]
	var hp_gain: float = [25.0, 45.0, 100.0][tier]
	shield = minf(max_shield, shield + sh_gain)
	game.hp = minf(100.0, game.hp + hp_gain)
	medkits = mini(6, medkits + (2 if tier == 2 else 1))
	grenades = mini(6, grenades + (2 if tier == 2 else 1))
	smokes = mini(4, smokes + (1 if tier >= 1 else 0))
	game.duel.wind = minf(100.0, game.duel.wind + [25.0, 55.0, 100.0][tier])
	var msg := "%s  ·  甲+%d 医疗+1 手雷+1" % [String(box.label), roundi(sh_gain)]
	if tier >= 1:
		var slot: int = game.hero.selected if game.hero.selected < 4 else 3
		if slot in tier2_slots:
			for s in 4:
				if s not in tier2_slots:
					slot = s
					break
		if slot not in tier2_slots:
			tier2_slots.append(slot)
			game.hero.set_tier2(has_tier2(game.hero.selected))
			msg += "  ·  %s II" % Avatar.NAMES[slot]
	if tier == 2:
		for s in 4:
			if s not in tier2_slots: tier2_slots.append(s)
		game.hero.set_tier2(true)
		game.award_credits(80, "夺取苍穹空投 · 全兵器 II 阶 + 满甲", true, Color("ffdc86"))
	else:
		game.stunt_toast = msg
		game.stunt_toast_time = 2.4
		game.stunt_toast_col = Color("84ffeb") if tier == 0 else Color("d896ff")
	game.fx.pulse(box.pos + Vector3.UP * 0.8, "ffcf48" if tier == 2 else "64fbff", 6.5)
	game.sound.play("upgrade" if tier >= 1 else "orb", -9.5)

func tick(dt: float):
	if not active or game.mode != game.Mode.PLAY: return
	if final_slowmo > 0.0:
		final_slowmo -= dt
		game.yaw += dt * 1.15
		if final_slowmo <= 0.0:
			game.switch(game.Mode.WIN)
		return
	var world: Island = game.world
	elapsed += dt
	kill_banner_timer = maxf(0.0, kill_banner_timer - dt)
	if is_instance_valid(supply_plane):
		supply_plane.position += supply_plane_vel * dt
		if supply_plane.position.distance_squared_to(game.focus()) > 3200.0 * 3200.0:
			supply_plane.queue_free()
			supply_plane = null

	# 1. Sky-Drop Gliding Opening + Transport Dropship Flyover + 14 Colored-Smoke Rival Parachutists!
	if dropping:
		game.stamina = 100.0
		game.exhausted = false
		if game.grounded or game.swimming:
			dropping = false
			game.notify("已着陆  ·  搜寻补给箱武装自己，X 打药 · C 投雷!", 3.4)
	if is_instance_valid(dropship_node):
		dropship_node.position += dropship_vel * dt
		if elapsed > 55.0:
			dropship_node.queue_free()
			dropship_node = null
	for pc in parachutists:
		if pc.landed: continue
		var pn: Node3D = pc.node
		var pos: Vector3 = pc.pos
		var tgt: Vector3 = pc.target
		var to_t := tgt - pos
		var horiz := Vector2(to_t.x, to_t.z)
		var step_h := horiz.normalized() * minf(horiz.length(), 18.5 * dt) if horiz.length_squared() > 0.1 else Vector2.ZERO
		pos.x += step_h.x
		pos.z += step_h.y
		pos.y = maxf(tgt.y, pos.y - 12.2 * dt)
		pc.pos = pos
		pn.position = pos
		if step_h.length_squared() > 0.001:
			pn.rotation.y = atan2(-step_h.x, -step_h.y)
		pc.smoke_t = float(pc.smoke_t) - dt
		if float(pc.smoke_t) <= 0.0:
			pc.smoke_t = 0.14
			game.fx.burst(pos + Vector3(0., -0.3, 0.), String(pc.col), 2, 0.72)
		if pos.y <= tgt.y + 0.4:
			pc.landed = true
			pn.visible = false

	# 2. Active Medkit / Shield Cell Cast Channeling (X Key!)
	if heal_cast > 0.0:
		if game.driving:
			heal_cast = 0.0
		else:
			heal_cast = maxf(0.0, heal_cast - dt)
			_heal_fx_acc += dt
			if _heal_fx_acc >= 0.18:
				_heal_fx_acc = 0.0
				game.fx.burst(game.focus(), "6cf8d8", 3, 0.55)
			if heal_cast <= 0.0:
				medkits = maxi(0, medkits - 1)
				game.hp = minf(100.0, game.hp + 55.0)
				shield = minf(max_shield, shield + 60.0)
				game.fx.pulse(game.hero.position + Vector3.UP * 0.4, "68ffce", 5.5, Vector3.UP)
				game.sound.play("upgrade", -9., 1.15)
				game.stunt_toast = "战术充能完成 · 生命 +55 / 护甲 +60"
				game.stunt_toast_time = 2.2
				game.stunt_toast_col = Color("6effcc")

	# 3. Physical Bouncing Grenades (Frag & Tactical Smoke) + Concealing Smoke Clouds!
	for i in range(active_nades.size() - 1, -1, -1):
		var nd: Dictionary = active_nades[i]
		nd.fuse = float(nd.fuse) - dt
		var pos: Vector3 = nd.pos
		var vel: Vector3 = nd.vel
		var n: Node3D = nd.node
		vel.y -= 20.5 * dt
		pos += vel * dt
		var gh := maxf(world.height(Vector2(pos.x, pos.z)), Island.SEA)
		if pos.y <= gh + 0.12:
			pos.y = gh + 0.12
			if absf(vel.y) > 1.6:
				vel.y = absf(vel.y) * 0.44
				vel.x *= 0.64
				vel.z *= 0.64
				nd.bounces = int(nd.bounces) + 1
				if int(nd.bounces) <= 2:
					game.sound.play("casing", -13., 0.68)
			else:
				vel = Vector3.ZERO
		nd.pos = pos; nd.vel = vel
		n.position = pos
		n.rotation += Vector3(6.5, 4.2, 5.1) * dt
		if is_instance_valid(nd.led):
			(nd.led as Node3D).visible = sin(elapsed * 26.0) > 0.0
		if float(nd.fuse) <= 0.0:
			active_nades.remove_at(i)
			_detonate_nade(nd)

	for i in range(smoke_clouds.size() - 1, -1, -1):
		var sc: Dictionary = smoke_clouds[i]
		sc.life = float(sc.life) - dt
		sc.puff_t = float(sc.puff_t) - dt
		if float(sc.puff_t) <= 0.0:
			sc.puff_t = 0.22
			var sp: Vector3 = sc.pos
			game.fx.smoke(sp + Vector3(rng.randf_range(-3.2, 3.2), rng.randf_range(0.5, 2.8), rng.randf_range(-3.2, 3.2)), "d8f4ff")
		if float(sc.life) <= 0.0:
			smoke_clouds.remove_at(i)

	# 4. Vehicle Engine Smoke & Roaring Flames when Damaged in BR!
	if game.driving and not car_wrecked:
		if car_hp < car_max_hp * 0.5:
			_car_smoke_acc += dt
			var rate := 0.10 if car_hp < car_max_hp * 0.25 else 0.22
			if _car_smoke_acc >= rate:
				_car_smoke_acc = 0.0
				var hood: Vector3 = game.car.position - game.car.basis.z * 1.45 + Vector3.UP * 0.85
				game.fx.smoke(hood, "242830" if car_hp >= car_max_hp * 0.25 else "38221c")
				if car_hp < car_max_hp * 0.25:
					game.fx.burst_dir(hood, Vector3.UP, "ff6a28", 5, 0.95, 0.65)
					game.fx.burst(hood, "ffe066", 3, 0.6)

	# 5. Shrinking 5-Phase Electromagnetic Storm Wall
	if phase < PHASES.size():
		phase_timer -= dt
		var cfg: Dictionary = PHASES[phase]
		if not shrinking:
			if phase_timer <= 0.0:
				shrinking = true
				phase_timer = float(cfg.shrink)
				start_center = zone_center
				start_radius = zone_radius
				push_feed("第 %d 阶段电磁风暴开始收缩!" % (phase + 1), Color("d67aff"))
				game.sound.play("gong", -14., 0.78)
		else:
			var t := clampf(1.0 - phase_timer / maxf(0.1, float(cfg.shrink)), 0.0, 1.0)
			zone_center = start_center.lerp(next_center, t)
			zone_radius = lerpf(start_radius, next_radius, t)
			_sync_storm_wall()
			if phase_timer <= 0.0:
				phase += 1
				shrinking = false
				if phase < PHASES.size():
					phase_timer = float(PHASES[phase].wait)
					next_radius = float(PHASES[phase].target_r)
					next_center = _pick_land_point(zone_center, maxf(18.0, zone_radius - next_radius) * 0.65, world)

	var dist_center: float = Vector2(game.pos).distance_to(zone_center)
	var outside: bool = dist_center > zone_radius
	storm_edge = lerpf(storm_edge, 1.0 if outside else 0.0, minf(1.0, dt * 6.0))
	if outside:
		var dps: float = float(PHASES[mini(phase, PHASES.size() - 1)].dps)
		storm_tick_acc += dt
		if storm_tick_acc >= 1.0:
			storm_tick_acc -= 1.0
			game.hp = maxf(0.0, game.hp - dps)
			game.red_edge = maxf(game.red_edge, 0.32)
			game.sound.play("buzz", -18., 0.65)
			if game.hp <= 0.0:
				on_player_down("电磁风暴")
				return

	# 6. Parachute Air-Drops
	airdrop_timer -= dt
	if airdrop_timer <= 0.0 and airdrops.size() < 4 and phase < 4:
		airdrop_timer = 38.0
		_spawn_airdrop()
	for ad in airdrops:
		var entry: Dictionary = ad.entry
		var node: Node3D = entry.node
		if not ad.landed:
			node.position.y = maxf(float(ad.land_y), node.position.y - dt * 16.5)
			entry.pos = node.position
			if node.position.y <= float(ad.land_y) + 0.05:
				ad.landed = true
				var ch: Node3D = ad.chute
				if is_instance_valid(ch): ch.visible = false
				game.fx.pulse(node.position + Vector3.UP * 0.5, "ffcf48", 14.0)
				game.fx.burst(node.position + Vector3.UP * 1.2, "ff5c42", 16, 1.35)
		elif not entry.opened:
			# Pulsing red/gold tactical smoke flare above landed unopened Air-Drop!
			ad.smoke_t = float(ad.smoke_t) - dt
			if float(ad.smoke_t) <= 0.0:
				ad.smoke_t = 0.28
				var sp: Vector3 = entry.pos
				if sp.distance_squared_to(game.focus()) < 480.0 * 480.0:
					game.fx.smoke(sp + Vector3(rng.randf_range(-0.3, 0.3), 1.6, rng.randf_range(-0.3, 0.3)), "ff5e48")
					game.fx.burst(sp + Vector3(0., 2.2, 0.), "ffcf48", 2, 0.65)

	# 7. Auto-collect nearby Loot Crates
	var hero_p: Vector3 = game.car.position if game.driving else game.hero.position
	for box in loot_boxes:
		if box.opened: continue
		var n: Node3D = box.node
		n.rotation.y += dt * 0.75
		if hero_p.distance_to(box.pos) < (4.2 if game.driving else 3.2):
			_collect_crate(box)

	# 8. Simulate 29 Humanoid Rival Contenders + Dynamic Nearby 3D Actor Pool!
	var active_bots := 0
	for c in contenders:
		if c.alive and is_instance_valid(c.foe): active_bots += 1
	for c in contenders:
		if not c.alive: continue
		var foe: Foe = c.foe if is_instance_valid(c.foe) else null
		if foe:
			var now_p := foe.flat()
			var moved := now_p.distance_to(Vector2(c.prev_pos)) / maxf(0.005, dt)
			c.prev_pos = now_p
			c.pos = now_p
			c.hp = foe.hp
			# Drive authentic anime skeletal Run/Idle animation on humanoid rivals!
			var ap: AnimationPlayer = c.ap
			if is_instance_valid(ap):
				var clips: Dictionary = c.clips
				var want := "run" if moved > 0.6 else "idle"
				var cname: String = String(clips.get(want, ""))
				if not cname.is_empty() and String(c.cur_clip) != want:
					c.cur_clip = want
					ap.play(cname, 0.2)
			var d_player: float = c.pos.distance_to(game.pos)
			if d_player > DESPAWN_RADIUS:
				game.duel.foes.erase(foe)
				foe.queue_free()
				c.foe = null
				c.ap = null
				active_bots -= 1
		else:
			var to_safe: Vector2 = next_center - Vector2(c.pos)
			var dist_s := to_safe.length()
			if dist_s > maxf(25.0, next_radius * 0.82):
				var step_dir := to_safe.normalized()
				var cand: Vector2 = Vector2(c.pos) + step_dir * dt * 13.5
				if world.height(cand) > Island.SEA + 0.6: c.pos = cand
				else: c.pos = Vector2(c.pos) + step_dir * dt * 7.5
			var d_player := Vector2(c.pos).distance_to(game.pos)
			if not dropping and d_player < SPAWN_RADIUS and active_bots < MAX_ACTIVE_BOTS and world.height(c.pos) > Island.SEA + 1.0:
				var f: Foe = game.duel.spawn(-3, int(c.kind), c.pos, false, false)
				f.hp = minf(f.max_hp, float(c.hp))
				f.set_meta("royale_name", String(c.name))
				f.visible = true
				_dress_rival_humanoid(f, c)
				c.foe = f
				active_bots += 1

	skirmish_timer -= dt
	if skirmish_timer <= 0.0:
		skirmish_timer = rng.randf_range(3.8, 7.2)
		_simulate_distant_skirmish()

	for i in range(feed.size() - 1, -1, -1):
		feed[i].time = float(feed[i].time) - dt
		if float(feed[i].time) <= 0.0: feed.remove_at(i)

	_check_victory()

func _simulate_distant_skirmish():
	var offscreen: Array[Dictionary] = []
	for c in contenders:
		if c.alive and not is_instance_valid(c.foe):
			offscreen.append(c)
	if offscreen.size() < 2: return
	var victim: Dictionary = offscreen[rng.randi() % offscreen.size()]
	for c in offscreen:
		if Vector2(c.pos).distance_to(zone_center) > zone_radius + 45.0:
			victim = c
			break
	victim.alive = false
	first_blood_taken = true
	if Vector2(victim.pos).distance_to(zone_center) > zone_radius + 25.0:
		push_feed("电磁风暴  淘汰  %s" % String(victim.name), Color("c87aff"))
	else:
		var killer: Dictionary = offscreen[rng.randi() % offscreen.size()]
		if killer == victim: killer = offscreen[0]
		killer.kills = int(killer.kills) + 1
		var w: String = KILL_WEAPONS[rng.randi() % KILL_WEAPONS.size()]
		push_feed("%s  [%s]  淘汰  %s" % [String(killer.name), w, String(victim.name)], Color("e4ecf4"))

func _check_victory():
	if not active or game.mode != game.Mode.PLAY or final_slowmo > 0.0: return
	if alive_count() <= 1 and game.hp > 0.0:
		placement = 1
		game.sound.play("gong", -6., 1.15)
		game.sound.play("upgrade", -7.)
		game.fx.burst(game.focus() + Vector3.UP * 2.0, "ffdc86", 48, 2.2)
		game.fx.pulse(game.focus(), "64fbff", 18.0)
		if game.return_state.has("progress"):
			game.return_state.progress.credits += 300
			if not (9 in game.return_state.progress.achievements):
				game.return_state.progress.achievements.append(9)
				game.return_state.progress.credits += 200
			game.return_state.progress.save()
		if game.headless_test:
			game.switch(game.Mode.WIN)
		else:
			final_slowmo = 1.15
			game.bullet_time = 1.15
			game.stunt_toast = "终结最后一敌 · 苍穹吃鸡!!"
			game.stunt_toast_time = 1.6
			game.stunt_toast_col = Color("ffdc86")

func on_player_down(cause := "对手"):
	if not active: return
	placement = alive_count() + 1
	push_feed("%s  淘汰了  你" % cause, Color("ff5c5c"))
	game.switch(game.Mode.DOWN)

func cleanup_match():
	if is_instance_valid(storm_wall): storm_wall.queue_free()
	storm_wall = null
	if is_instance_valid(root_props): root_props.queue_free()
	root_props = null
	dropship_node = null
	supply_plane = null
	kill_banner_timer = 0.0
	parachutists.clear()
	active_nades.clear()
	smoke_clouds.clear()
	contenders.clear()
	loot_boxes.clear()
	airdrops.clear()
	feed.clear()
	tier2_slots.clear()
	heal_cast = 0.0
	game.clear_battle()

func leave():
	if not active: return
	cleanup_match()
	active = false
	dropping = false
	storm_edge = 0.0
	game.leave_battle()
	game.notify("已离开苍穹吃鸡 · 返回自由探索", 2.4)
