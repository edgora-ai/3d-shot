extends Node3D
## Layer 3 Battle Royale Master Controller (苍穹吃鸡 V2 · 30人空降决战)
## Delegates skeletal parafoil fleet & 6-DOF armed rivals to RoyaleActors,
## and 8-point grounded loot/air-drops/volumetric smoke/grenades to RoyaleLootFX.

const Art = preload("res://platform/render/art.gd")
const Island = preload("res://island.gd")
const Avatar = preload("res://avatar.gd")
const Encounters = preload("res://encounters.gd")
const Foe = preload("res://games/skywake/sentinel.gd")
const RoyaleActors = preload("res://games/battle_royale/royale_actors.gd")
const RoyaleLootFX = preload("res://games/battle_royale/royale_loot_fx.gd")
const RoyaleCombat = preload("res://games/battle_royale/royale_combat.gd")
const SkywakeTacticalPosture = preload("res://platform/avatar/tactical_posture_controller.gd")

const TOTAL = 30
const MAX_ACTIVE_BOTS = 10
const MIN_SPAWN_RADIUS = 62.0
const SPAWN_RADIUS = 265.0
const DESPAWN_RADIUS = 300.0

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
const KILL_WEAPONS = ["M416 突击步枪", "AKM 突击步枪", "AWM 狙击枪", "MP5 冲锋枪", "S1897 霰弹枪", "高爆破片雷", "燃烧瓶", "C4 遥控炸药"]
const RIVAL_SUITS = [
	Color(1.16, 0.42, 0.36),
	Color(0.38, 0.78, 1.18),
	Color(1.15, 0.84, 0.34),
	Color(0.42, 1.06, 0.76),
	Color(0.92, 0.50, 1.16),
	Color(0.92, 0.96, 1.04),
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
var armor_tier := 1 # 1=Lv1(75), 2=Lv2(100), 3=Lv3(125)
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
var _heal_tick_acc := 0.0
var shield_break_flash := 0.0
var shield_crack_mark := 0.0
var opening_crates: Array[Dictionary] = []

var dropship_node: Node3D
var dropship_vel := Vector3.ZERO
var player_parafoil: Node3D
var parachutists: Array[Dictionary] = []
var active_nades: Array[Dictionary] = []
var smoke_clouds: Array[Dictionary] = []
var active_plumes: Array[Dictionary] = []
var _pending_kill_weapon := ""
var ach9_unlocked := false
var inv := CoreBRInventory.new()
var br_catalog := {}
var inventory_open := false
var fire_held := false
var fire_cd := 0.0
var reload_t := 0.0
var reload_total := 0.0
var reload_sfx_stage := 0
var cook_active := false
var cook_t := 0.0
var cook_max := 0.0
var flash_blind := 0.0
var active_heal_kind := ""
var throw_arc_root: Node3D
var molotov_fires: Array[Dictionary] = []
var planted_c4s: Array[Dictionary] = []
var sound_pings: Array[Dictionary] = []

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
var storm_ring: MeshInstance3D
var _storm_ring_acc := 0.0
var hot_zone_center := Vector2.ZERO
var hot_zone_radius := 165.0
var final_slowmo := 0.0

static var _storm_ring_mat: StandardMaterial3D

var contenders: Array[Dictionary] = []
var loot_boxes: Array[Dictionary] = []
var airdrops: Array[Dictionary] = []
var feed: Array[Dictionary] = []
var skirmish_timer := 4.5
var airdrop_timer := 14.0
var _bot_spawn_cd := 0.0
var root_props: Node3D


static func clear_caches():
	_storm_ring_mat = null
	RoyaleActors.clear_caches()
	RoyaleLootFX.clear_caches()
	RoyaleCombat.clear_caches()


func _exit_tree() -> void:
	clear_caches()


func armor_tier_label() -> String:
	return ["一级甲", "二级甲", "三级甲"][clampi(armor_tier - 1, 0, 2)]


func is_sight_blocked_by_smoke(seg_a: Vector3, seg_b: Vector3) -> bool:
	if not active or smoke_clouds.is_empty():
		return false
	return CoreTacticalBallistics.ray_blocked_by_smoke(seg_a, seg_b, smoke_clouds, 4.8)


func _build_storm_wall():
	if is_instance_valid(storm_wall): storm_wall.queue_free()
	if is_instance_valid(storm_ring): storm_ring.queue_free()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 1.0; cyl.bottom_radius = 1.0; cyl.height = 760.0
	cyl.radial_segments = 96; cyl.rings = 8
	cyl.cap_top = false; cyl.cap_bottom = false
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shaders/storm_wall.gdshader")
	storm_wall = MeshInstance3D.new()
	storm_wall.mesh = cyl
	storm_wall.material_override = mat
	storm_wall.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	storm_wall.extra_cull_margin = 4500.0
	add_child(storm_wall)
	if _storm_ring_mat == null:
		_storm_ring_mat = StandardMaterial3D.new()
		_storm_ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_storm_ring_mat.albedo_color = Color(0.76, 0.42, 1.0, 0.82)
		_storm_ring_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_storm_ring_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	storm_ring = MeshInstance3D.new()
	storm_ring.name = "StormGroundRing"
	storm_ring.material_override = _storm_ring_mat
	storm_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	storm_ring.extra_cull_margin = 4500.0
	add_child(storm_ring)
	_sync_storm_wall(true)


func _sync_storm_wall(rebuild_ring := false):
	if not is_instance_valid(storm_wall): return
	var visible_zone := zone_radius >= 0.8
	storm_wall.visible = visible_zone
	if is_instance_valid(storm_ring):
		storm_ring.visible = visible_zone
	if not visible_zone:
		return
	storm_wall.position = Vector3(zone_center.x, 300.0, zone_center.y)
	storm_wall.scale = Vector3(zone_radius, 1.0, zone_radius)
	var sm := storm_wall.material_override as ShaderMaterial
	if sm:
		sm.set_shader_parameter("zone_center", zone_center)
	if rebuild_ring and is_instance_valid(storm_ring) and game and game.world:
		_rebuild_storm_ring(game.world)


func _rebuild_storm_ring(world: Island) -> void:
	## Terrain-hugging glowing boundary band marking the exact safe-zone perimeter on ground & water!
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var segs := 96
	var half_w := clampf(zone_radius * 0.0045, 0.9, 3.8)
	var r_in := maxf(0.4, zone_radius - half_w)
	var r_out := zone_radius + half_w
	for i in segs:
		var a0 := (float(i) / float(segs)) * TAU
		var a1 := (float(i + 1) / float(segs)) * TAU
		var d0 := Vector2(cos(a0), sin(a0))
		var d1 := Vector2(cos(a1), sin(a1))
		var p0i := zone_center + d0 * r_in
		var p0o := zone_center + d0 * r_out
		var p1i := zone_center + d1 * r_in
		var p1o := zone_center + d1 * r_out
		var y0 := maxf(Island.SEA, world.height(zone_center + d0 * zone_radius)) + 0.32
		var y1 := maxf(Island.SEA, world.height(zone_center + d1 * zone_radius)) + 0.32
		var v00 := Vector3(p0i.x, y0, p0i.y)
		var v01 := Vector3(p0o.x, y0, p0o.y)
		var v10 := Vector3(p1i.x, y1, p1i.y)
		var v11 := Vector3(p1o.x, y1, p1o.y)
		st.set_normal(Vector3.UP); st.add_vertex(v00)
		st.set_normal(Vector3.UP); st.add_vertex(v01)
		st.set_normal(Vector3.UP); st.add_vertex(v11)
		st.set_normal(Vector3.UP); st.add_vertex(v00)
		st.set_normal(Vector3.UP); st.add_vertex(v11)
		st.set_normal(Vector3.UP); st.add_vertex(v10)
	storm_ring.mesh = st.commit()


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


func start(owner: Node, fixed_seed := -1):
	game = owner
	if game.cs_mode and game.cs_mode.active:
		game.cs_mode.leave()
	if active: cleanup_match()
	else:
		if game.mode == game.Mode.TITLE:
			game.mode = game.Mode.PLAY
		game.park_solo()
		if game.car:
			game.return_state["car_pos"] = game.car.flat()
			game.return_state["car_yaw"] = game.car.yaw
			game.return_state["car_chassis"] = game.car.chassis_kind
			game.return_state["car_integrity"] = game.car.integrity
	if game.car:
		game.car.visible = true
		game.car.repair_full()
	if game.has_method("on_enter_instanced_mode"):
		game.on_enter_instanced_mode()
	if game.sound:
		game.sound.ensure_bank("br")
		game.sound.ensure_bank("hit")
		game.sound.ensure_bank("cs")
		game.sound.ensure_bank("ext")
	active = true
	if fixed_seed >= 0: rng.seed = fixed_seed
	else: rng.randomize()
	elapsed = 0.0
	br_catalog = RoyaleCombat.load_catalog()
	inv.reset_for_match(br_catalog)
	inventory_open = false; fire_held = false; fire_cd = 0.0
	reload_t = 0.0; reload_total = 0.0; reload_sfx_stage = 0
	cook_active = false; cook_t = 0.0; cook_max = 0.0
	flash_blind = 0.0; active_heal_kind = ""
	molotov_fires.clear(); planted_c4s.clear(); sound_pings.clear()
	armor_tier = 1
	max_shield = CoreBRInventory.VEST_MAX[1]
	shield = inv.vest_hp
	kills = 0; damage_dealt = 0.0; placement = TOTAL; crates_opened = 0; first_blood_taken = false
	kill_banner_title = ""; kill_banner_sub = ""; kill_banner_timer = 0.0; _pending_kill_weapon = ""; ach9_unlocked = false
	_storm_ring_acc = 0.0; tier2_slots.clear(); feed.clear(); active_plumes.clear(); opening_crates.clear()
	medkits = 2; grenades = 2; smokes = 2; heal_cast = 0.0
	car_hp = car_max_hp; car_wrecked = false
	_car_smoke_acc = 0.0; _heal_fx_acc = 0.0; _heal_tick_acc = 0.0; shield_break_flash = 0.0; shield_crack_mark = 0.0
	skirmish_timer = 4.2; airdrop_timer = 14.0; _bot_spawn_cd = 0.0
	storm_edge = 0.0; storm_tick_acc = 0.0; final_slowmo = 0.0
	hot_zone_center = Island.CITY if rng.randf() < 0.55 else (Island.START + Vector2(-42.0, -96.0))
	hot_zone_radius = 165.0
	root_props = Node3D.new(); root_props.name = "RoyaleProps"; add_child(root_props)
	game.duel = Encounters.new(); game.duel.prepare(game)

	var world: Island = game.world
	if world.has_method("set_royale_world_hidden"):
		world.set_royale_world_hidden(true)
	phase = 0; shrinking = false
	phase_timer = float(PHASES[0].wait)
	zone_center = _pick_land_point(Island.START + Vector2(120.0, -340.0), 680.0, world)
	zone_radius = 2250.0
	start_center = zone_center; start_radius = zone_radius
	next_radius = float(PHASES[0].target_r)
	next_center = _pick_land_point(zone_center, 650.0, world)
	_build_storm_wall()

	RoyaleLootFX.spawn_initial_loot(self, world)

	contenders.clear()
	for i in TOTAL - 1:
		var spot := _pick_land_point(zone_center, 1850.0, world)
		if i < 4:
			spot = _pick_land_point(Island.START + Vector2(rng.randf_range(-160., 160.), rng.randf_range(-240., -60.)), 100.0, world)
		contenders.append({
			"id": i, "name": CALLSIGNS[i % CALLSIGNS.size()], "pos": spot,
			"hp": 85.0 if i % 2 == 0 else 72.0, "shield": 25.0, "max_shield": 50.0,
			"kind": i % 2, "alive": true,
			"kills": 0, "foe": null, "ap": null, "clips": {}, "cur_clip": "", "prev_pos": spot,
		})

	var car_spot := _pick_land_point(Island.START + Vector2(22., -125.), 45.0, world)
	game.car.park(world, car_spot, 0.25)

	var drop_origin := Island.START + Vector2(rng.randf_range(-35., 35.), -35.)
	RoyaleActors.spawn_dropship_and_rivals(self, world, drop_origin)
	# Enforce 85m safe landing ring AFTER deterministic dropship RNG sequence so ZERO bots ever ambush touchdown!
	var safe_rng := RandomNumberGenerator.new()
	safe_rng.seed = (fixed_seed + 7919) if fixed_seed >= 0 else randi()
	for c in contenders:
		if Vector2(c.pos).distance_to(drop_origin) < 85.0:
			var away_d := (Vector2(c.pos) - drop_origin)
			away_d = away_d.normalized() if away_d.length_squared() > 0.01 else Vector2.from_angle(safe_rng.randf() * TAU)
			for _t in 16:
				var cand_s := (drop_origin + away_d.rotated(safe_rng.randf_range(-0.9, 0.9)) * safe_rng.randf_range(92.0, 175.0)).clamp(Vector2.ONE * (-Island.EDGE + 160.), Vector2.ONE * (Island.EDGE - 160.))
				var ch := world.height(cand_s)
				if ch > Island.SEA + 2.5 and world.slope(cand_s).y > 0.72 and not world.blocked(cand_s, ch, 1.4):
					c.pos = cand_s; c.prev_pos = cand_s; break
	game.relocate(drop_origin)
	game.altitude = 232.0
	game.grounded = false; game.gliding = true; game.vertical = -2.2
	game.stamina = 100.0; game.hp = 100.0
	game.hero.equip(3); game.hero.set_tier2(false)
	game.hero.position = Vector3(game.pos.x, game.altitude, game.pos.y)
	game.pitch = -0.30; game.invulnerable = 2.0
	game.hide_ui = false; game.notice_time = 0.0; game.region_time = 0.0
	dropping = true
	RoyaleActors.attach_player_parafoil(self)
	RoyaleCombat.sync_hero_loadout(self)
	game.camera_step(0.0, true)
	game.switch(game.Mode.PLAY)
	if not game.headless_test and game.is_mobile_ui() and is_instance_valid(game.mobile_hud):
		game.mobile_hud.trigger_warmup("正在部署苍穹吃鸡航线...")
	game.sound.play("gong", -10., 1.18)
	game.sound.play_voice("vo_br_drop", -4.5, 4.0, true)
	push_feed("苍穹运载舰过境 · 30 名行者全员空降 %s" % Island.MAP_SHORT[world.map_id], Color("84ffeb"))
	var br_tip := "苍穹吃鸡 · 滑动右屏环视 · 左侧摇杆滑翔选点!" if game.is_mobile_ui() else "苍穹吃鸡 V3 · Z匍匐 · Q/E探头 · R换弹 · G捏雷/C4 · B背包 · 1-5切装!"
	game.notify(br_tip, 5.2)


func ads_fov() -> float: return RoyaleCombat.ads_fov(self)
func active_optic() -> String: return RoyaleCombat.active_optic(self)
func equip_br_slot(slot_i: int) -> bool: return RoyaleCombat.equip_slot(self, slot_i)
func start_reload() -> bool: return RoyaleCombat.start_reload(self)
func on_fire_input(pressed: bool) -> void: RoyaleCombat.on_fire_input(self, pressed)
func begin_cook() -> bool: return RoyaleCombat.begin_cook(self)
func release_cook_throw() -> bool: return RoyaleCombat.release_cook_throw(self)
func throw_bomb(kind: String) -> bool: return RoyaleCombat.throw_bomb_kind(self, kind, 0.0)
func detonate_c4() -> int: return RoyaleCombat.detonate_all_c4(self)

func push_sound_ping(xz: Vector2, kind := "gun") -> void:
	sound_pings.append({"pos": xz, "kind": kind, "t": 2.2 if kind == "gun" else 1.2, "dur": 2.2 if kind == "gun" else 1.2})
	if sound_pings.size() > 16: sound_pings.pop_front()

func cycle_bomb_kind() -> String:
	var order: Array = CoreBRInventory.BOMB_ORDER
	var cur_i := order.find(inv.active_bomb)
	for step in range(1, order.size() + 1):
		var bk := String(order[(cur_i + step) % order.size()])
		if int(inv.bombs.get(bk, 0)) > 0 or step == order.size():
			inv.active_bomb = bk
			var bnm := String(br_catalog.get("throwables", {}).get(bk, {}).get("name", bk))
			game.stunt_toast = "切换投掷物 · %s ×%d" % [bnm, int(inv.bombs.get(bk, 0))]
			game.stunt_toast_time = 1.5; game.stunt_toast_col = Color("ffcf78")
			if game.sound: game.sound.play("click", -14.0, 1.18)
			return bk
	return inv.active_bomb

func hurt_player_headshot(amount: float, incoming := Vector2.ZERO) -> void:
	if not active or game == null or game.invulnerable > 0.0: return
	var rem := absorb_damage(amount, true)
	game.hp = maxf(0.0, game.hp - rem)
	game.red_edge = maxf(game.red_edge, 0.55)
	game.hit_from = incoming.normalized() if incoming.length_squared() > 0.01 else Vector2.ZERO
	game.shake = maxf(game.shake, 0.14)
	if game.sound: game.sound.play("cs_dink_helmet" if inv.helmet_tier > 0 else "cs_hs_flesh", -6.5, 0.96)
	if game.hp <= 0.0: on_player_down("敌方精准爆头")

func cycle_optic() -> String:
	var prev_e := inv.active_weapon_entry()
	var prev_op := String(prev_e.get("optic", "none"))
	var op := inv.cycle_optic(br_catalog)
	if prev_e.is_empty() or inv.active_slot not in [1, 2]:
		game.stunt_toast = "仅主武器支持更换光学瞄具"
		game.stunt_toast_time = 1.4; game.stunt_toast_col = Color("ff9e68")
		if game.sound: game.sound.play("click", -14.0, 0.72)
		return prev_op
	if op == prev_op:
		game.stunt_toast = "暂无其他可用光学瞄具"
		game.stunt_toast_time = 1.4; game.stunt_toast_col = Color("ffcf78")
		if game.sound: game.sound.play("click", -14.0, 0.80)
		return op
	var onm: String = String(br_catalog.get("optics", {}).get(op, {}).get("name", op))
	game.stunt_toast = "切换光学瞄具 · " + onm
	game.stunt_toast_time = 1.6; game.stunt_toast_col = Color("84ffeb")
	if game.sound: game.sound.play("click", -14.0, 1.25)
	return op

func cycle_muzzle() -> String:
	var prev_e := inv.active_weapon_entry()
	var prev_mz := String(prev_e.get("muzzle", "none"))
	var mz := inv.cycle_muzzle()
	if prev_e.is_empty() or mz == prev_mz:
		game.stunt_toast = "暂无其他可用枪口配件"
		game.stunt_toast_time = 1.4; game.stunt_toast_col = Color("ffcf78")
		if game.sound: game.sound.play("click", -14.0, 0.80)
		return mz
	var m_lbl := "消音器" if mz == "suppressor" else ("补偿器" if mz == "comp" else "无枪口")
	game.stunt_toast = "切换枪口配件 · " + m_lbl
	game.stunt_toast_time = 1.6; game.stunt_toast_col = Color("84ffeb")
	if game.sound: game.sound.play("click", -14.0, 1.18)
	return mz

func toggle_ext_mag() -> bool:
	var prev_e := inv.active_weapon_entry()
	var prev_on := bool(prev_e.get("ext_mag", false))
	var on := inv.toggle_ext_mag(br_catalog)
	if on == prev_on:
		game.stunt_toast = "暂无可用扩容弹匣 · 搜寻军备箱获取"
		game.stunt_toast_time = 1.5; game.stunt_toast_col = Color("ff9e68")
		if game.sound: game.sound.play("click", -14.0, 0.72)
		return on
	game.stunt_toast = "扩容弹匣已装上" if on else "已卸下扩容弹匣"
	game.stunt_toast_time = 1.5; game.stunt_toast_col = Color("84ffeb")
	if game.sound: game.sound.play("click", -14.0, 1.12)
	return on

func toggle_inventory() -> void:
	if not active or dropping: return
	inventory_open = not inventory_open
	if inventory_open:
		fire_held = false; game.aim = false
		if not game.headless_test: Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	else:
		if not game.headless_test and game.mode == game.Mode.PLAY:
			Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE if game.is_mobile_ui() else Input.MOUSE_MODE_CAPTURED)
	if game.sound: game.sound.play("click", -14.0, 1.15 if inventory_open else 0.90)
	if game.hud: game.hud.queue_redraw()

func use_heal_item(kind := "auto") -> bool:
	return RoyaleCombat.use_heal_item(self, kind)

func use_medkit() -> bool:
	return RoyaleCombat.use_heal_item(self, "auto")

func throw_grenade(is_smoke := false) -> bool:
	return RoyaleCombat.throw_bomb_kind(self, "smoke" if is_smoke else "frag", 0.0)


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
	game.sound.play("break", -5., 0.55); game.sound.play("gong", -8., 0.52)
	game.shake = 0.38
	if game.driving:
		game.driving = false; game.car.set_driver(false); game.car.speed = 0.0
		game.car.aero_mode = false; game.shield_surfing = false; game.hero.surfing = false
		game.hero.visible = true
		var eject := Vector2(cpos.x, cpos.z)
		for ea_i in 8:
			var ea: float = float(game.car.yaw) + float(ea_i) * PI * 0.25
			var cand_e := Vector2(cpos.x, cpos.z) + Vector2(3.6, 0.0).rotated(ea)
			var ey: float = maxf(game.world.height(cand_e), game.world.deck_height(cand_e, cpos.y + 1.5))
			if not game.world.blocked(cand_e, ey + 0.6, 0.55) and not game.world.tree_blocked(cand_e, ey + 0.6, 0.55):
				eject = cand_e; break
		eject = game.world.slide(Vector2(cpos.x, cpos.z), eject - Vector2(cpos.x, cpos.z), cpos.y + 0.8, 0.5)
		game.pos = eject
		game.altitude = maxf(maxf(game.world.footing(eject, 0.45), game.world.deck_height(eject, cpos.y + 1.5)), cpos.y) + 1.1
		game.vertical = 7.5; game.grounded = false
		game.hero.position = Vector3(game.pos.x, game.altitude, game.pos.y)
		game.invulnerable = 1.2
	if game.car: game.car.visible = false
	push_feed("赤隼超跑引擎爆炸! 请徒步或滑翔转移", Color("ff6e54"))
	game.notify("⚠ 载具已彻底损毁 · 已紧急弹射，请徒步或滑翔转移！", 3.4)


func reset_vehicle_hp():
	car_hp = car_max_hp
	car_wrecked = false


func _create_crate(pos3: Vector3, tier: int, is_airdrop: bool) -> Dictionary:
	return RoyaleLootFX.create_crate(self, pos3, tier, is_airdrop)


func _pick_land_point(origin: Vector2, spread: float, world: Island) -> Vector2:
	for _attempt in 42:
		var ang := rng.randf() * TAU
		var rad := sqrt(rng.randf()) * spread
		var p := (origin + Vector2(cos(ang), sin(ang)) * rad).clamp(Vector2.ONE * (-Island.EDGE + 160.), Vector2.ONE * (Island.EDGE - 160.))
		var h := world.height(p)
		if h > Island.SEA + 2.5 and world.slope(p).y > 0.72 and not world.blocked(p, h, 1.4):
			return p
	return Island.START + Vector2(rng.randf_range(-60., 60.), rng.randf_range(-90., -20.))


func nearest_airdrop_xz() -> Vector2:
	if not active or not game: return Vector2.INF
	var best_p := Vector2.INF
	var best_d := INF
	for ad in airdrops:
		var entry: Dictionary = ad.entry
		if entry.opened: continue
		var p2 := Vector2(float(entry.pos.x), float(entry.pos.z))
		var d: float = p2.distance_to(game.pos)
		if d < best_d: best_d = d; best_p = p2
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


func absorb_damage(amount: float, is_headshot := false) -> float:
	if not active: return amount
	var res := inv.absorb_hit(amount, is_headshot)
	var absorbed := float(res.absorbed)
	RoyaleCombat.sync_hero_loadout(self)
	if absorbed > 0.0:
		game.fx.burst(game.focus(), "5ef6ff", 8, 0.72)
		if bool(res.broke_helmet) or bool(res.broke_vest):
			shield_break_flash = 0.50
			game.shake = maxf(game.shake, 0.14)
			game.fx.burst(game.focus(), "5ef6ff", 24, 1.35)
			game.fx.pulse(game.focus(), "5ef6ff", 4.8)
			game.sound.play("br_shield_crack", -6.5, 1.0)
			game.stunt_toast = ("战术头盔已击碎!" if bool(res.broke_helmet) else "防弹插板已碎裂 · 按 X 急救!")
			game.stunt_toast_time = 2.2; game.stunt_toast_col = Color("ff7868")
	return float(res.hp_dmg)


func on_foe_eliminated(foe: Foe, killer_tag := ""):
	if not active: return
	for c in contenders:
		if c.foe == foe:
			c.alive = false; c.foe = null; c.ap = null
			if killer_tag.is_empty():
				kills += 1
				var wname: String = _pending_kill_weapon if not _pending_kill_weapon.is_empty() else (Avatar.NAMES[game.hero.selected] if not game.driving else "赤隼超跑")
				push_feed("你  [%s]  淘汰  %s" % [wname, String(c.name)], Color("ffdc86"))
				game.award_credits(35, "淘汰 %s · 剩余 %d 人" % [String(c.name), alive_count()], true, Color("ffdc86"))
				if not first_blood_taken:
					first_blood_taken = true; kill_banner_title = "FIRST BLOOD · 先声夺人"; kill_banner_col = Color("ff5e48")
				elif kills == 2:
					kill_banner_title = "DOUBLE KILL · 双星连破"; kill_banner_col = Color("ffbe48")
				elif kills == 3:
					kill_banner_title = "TRIPLE KILL · 三杀绝尘"; kill_banner_col = Color("ff8c38")
				elif kills == 4:
					kill_banner_title = "QUADRA KILL · 四杀震穹"; kill_banner_col = Color("ff4ca8")
				elif kills >= 5:
					kill_banner_title = "DOMINATING · 苍穹主宰 (%d杀)" % kills; kill_banner_col = Color("5ef6ff")
				else:
					kill_banner_title = "ELIMINATED · 淘汰对手"; kill_banner_col = Color("ffdc86")
				kill_banner_sub = "以 %s 终结 %s   ·   当前剩余 %d 人" % [wname, String(c.name), alive_count()]
				kill_banner_timer = kill_banner_total
				game.sound.play("br_kill_confirm", -7.5, 1.0 + minf(0.25, float(kills) * 0.04))
				game.sound.play("upgrade", -12., 1.10 + minf(0.35, float(kills) * 0.05))
				game.sound.play_voice("vo_br_kill", -4.8, 2.2)
			else:
				first_blood_taken = true
				push_feed("%s  [现场火拼]  淘汰  %s" % [killer_tag, String(c.name)], Color("ff9e76"))
			var drop_p := RoyaleLootFX.grounded_loot_pos(game.world, Vector2(foe.position.x, foe.position.z))
			RoyaleLootFX.create_crate(self, drop_p, 1, false)
			_check_victory()
			return


func _player_loot_pos() -> Vector3:
	if game.driving and game.car: return game.car.position
	if game.boating and game.boat: return game.boat.position
	return game.hero.position


func nearest_unopened_crate_prompt() -> String:
	if not active or dropping or not game: return ""
	var p := _player_loot_pos()
	var best_d := 6.0
	var best_lbl := ""
	for box in loot_boxes:
		if box.opened or not bool(box.get("landed", true)): continue
		var d := p.distance_to(box.pos)
		if d < best_d:
			best_d = d
			best_lbl = String(box.label)
	return ("E  开启%s" % best_lbl) if not best_lbl.is_empty() else ""


func interact_loot() -> bool:
	if not active or dropping: return false
	var p := _player_loot_pos()
	for box in loot_boxes:
		if box.opened or not bool(box.get("landed", true)): continue
		if p.distance_to(box.pos) < 5.6:
			_collect_crate(box)
			return true
	return false


static func _weapon_rank(entry: Dictionary) -> int:
	if entry.is_empty():
		return 0
	var wid := String(entry.get("id", ""))
	var base := 40 if wid == "awp" else (30 if wid in ["ak47", "m4a1"] else (20 if wid in ["shotgun", "mp9", "deagle"] else 10))
	var att := (4 if String(entry.get("optic", "none")) != "none" else 0) + (3 if String(entry.get("muzzle", "none")) != "none" else 0) + (2 if bool(entry.get("ext_mag", false)) else 0)
	return base + att


func _collect_crate(box: Dictionary):
	box.opened = true
	crates_opened += 1
	var n: Node3D = box.node
	var tier: int = box.tier
	if is_instance_valid(n):
		opening_crates.append({"node": n, "t": 0.0, "base_scale": n.scale})
		var b_node: Node3D = box.get("beam", null) as Node3D
		if is_instance_valid(b_node): b_node.visible = false
	var spark_col := "ffcf48" if tier == 2 else ("d482ff" if tier == 1 else "5ef4ff")
	game.fx.burst_dir(box.pos + Vector3.UP * 0.7, Vector3.UP, spark_col, 16 if tier == 2 else 10, 1.25, 0.95)
	game.fov_punch = minf(game.fov_punch, -2.0)
	var prev_p1 := inv.primary_1.duplicate(true)
	var prev_p2 := inv.primary_2.duplicate(true)
	var prev_slot := inv.active_slot
	var gained := inv.grant_crate_loot(tier, rng, br_catalog)
	# Never silently downgrade a higher-tier kitted weapon (e.g. Airdrop AWM+8x) when auto-looting a lower-tier crate!
	var kept_better := false
	if not prev_p1.is_empty() and _weapon_rank(inv.primary_1) < _weapon_rank(prev_p1):
		inv.primary_1 = prev_p1
		kept_better = true
	if not prev_p2.is_empty() and _weapon_rank(inv.primary_2) < _weapon_rank(prev_p2):
		inv.primary_2 = prev_p2
		kept_better = true
	if kept_better:
		inv.active_slot = prev_slot
	RoyaleCombat.sync_hero_loadout(self)
	game.duel.wind = minf(100.0, game.duel.wind + [25.0, 55.0, 100.0][tier])
	var gain_txt := " · ".join(gained) if not gained.is_empty() else ("%s 补给已补充" % armor_tier_label())
	var msg := "%s  ·  %s" % [String(box.label), gain_txt]
	if tier == 2:
		for s in 8:
			if s not in tier2_slots: tier2_slots.append(s)
		game.award_credits(80, "夺取苍穹空投 · 三级套 + AWM 8倍消音 + C4", true, Color("ffdc86"))
	else:
		game.stunt_toast = msg
		game.stunt_toast_time = 2.6
		game.stunt_toast_col = Color("84ffeb") if tier == 0 else Color("d896ff")
	game.fx.pulse(box.pos + Vector3.UP * 0.8, "ffcf48" if tier == 2 else "64fbff", 6.5)
	game.sound.play("upgrade" if tier >= 1 else "orb", -9.5)


func tick(dt: float):
	if not active or game.mode != game.Mode.PLAY: return
	if final_slowmo > 0.0:
		final_slowmo -= dt
		game.yaw += dt * 1.15
		if final_slowmo <= 0.0: game.switch(game.Mode.WIN)
		return
	var world: Island = game.world
	elapsed += dt
	kill_banner_timer = maxf(0.0, kill_banner_timer - dt)
	shield_break_flash = maxf(0.0, shield_break_flash - dt)
	shield_crack_mark = maxf(0.0, shield_crack_mark - dt)
	for oi in range(opening_crates.size() - 1, -1, -1):
		var oc: Dictionary = opening_crates[oi]
		oc.t = float(oc.t) + dt
		var on: Node3D = oc.node
		if not is_instance_valid(on):
			opening_crates.remove_at(oi)
			continue
		var frac := clampf(float(oc.t) / 0.26, 0.0, 1.0)
		var bs: Vector3 = oc.base_scale
		var s_mul := lerpf(1.0, 1.24, frac * 2.5) if frac < 0.4 else lerpf(1.24, 0.05, (frac - 0.4) / 0.6)
		on.scale = bs * maxf(0.04, s_mul)
		on.position.y += dt * (1.2 if frac < 0.4 else -0.4)
		if frac >= 1.0:
			on.queue_free()
			opening_crates.remove_at(oi)
	if is_instance_valid(supply_plane):
		supply_plane.position += supply_plane_vel * dt
		if supply_plane.position.distance_squared_to(game.focus()) > 3200.0 * 3200.0:
			supply_plane.queue_free(); supply_plane = null

	_tick_skydrop(dt)
	_tick_heal(dt)
	RoyaleCombat.tick_combat(self, dt, world)
	RoyaleLootFX.tick_nades_and_smokes(self, dt, world)
	_tick_vehicle_damage_fx(dt)
	if _tick_storm_zone(dt, world): return
	_tick_airdrops_and_loot(dt)
	_tick_contenders(dt, world)

	skirmish_timer -= dt
	if skirmish_timer <= 0.0:
		skirmish_timer = rng.randf_range(3.8, 7.2)
		_simulate_distant_skirmish()
	for spi in range(sound_pings.size() - 1, -1, -1):
		sound_pings[spi].t = float(sound_pings[spi].t) - dt
		if float(sound_pings[spi].t) <= 0.0: sound_pings.remove_at(spi)
	for i in range(feed.size() - 1, -1, -1):
		feed[i].time = float(feed[i].time) - dt
		if float(feed[i].time) <= 0.0: feed.remove_at(i)
	_check_victory()


func _tick_skydrop(dt: float) -> void:
	if dropping:
		game.stamina = 100.0; game.exhausted = false
		if is_instance_valid(player_parafoil):
			var diving: bool = game.keys.has(KEY_SHIFT) or game.touch_sprint
			var bank_inp: float = -float(game.axis(KEY_A, KEY_D))
			player_parafoil.rotation.x = lerpf(player_parafoil.rotation.x, -0.28 if diving else 0.04, minf(1.0, dt * 8.0))
			player_parafoil.rotation.z = lerpf(player_parafoil.rotation.z, bank_inp * 0.24, minf(1.0, dt * 8.0))
		if game.grounded or game.swimming or game.driving or game.boating:
			dropping = false
			RoyaleActors.detach_player_parafoil(self)
			if game.hero:
				game.hero.landing = maxf(game.hero.landing, 0.88)
			game.shake = maxf(game.shake, 0.14)
			game.fov_punch = minf(game.fov_punch, -3.2)
			game.fx.burst_dir(game.hero.position + Vector3.UP * 0.15, Vector3.UP, "e6dfc8", 18, 1.35, 1.0)
			game.fx.pulse(game.hero.position + Vector3.UP * 0.12, "84ffeb", 4.6, Vector3.UP)
			game.sound.play("step", -7.0, 0.68)
			game.sound.play("dash", -11.0, 1.22)
			var land_tip := "已着陆  ·  搜寻补给箱武装自己，右侧「医疗 / 投掷」随时备战!" if game.is_mobile_ui() else "已着陆  ·  搜寻补给箱武装自己，X 打药 · C 投雷 · Shift+C 烟雾!"
			game.notify(land_tip, 3.4)
	if is_instance_valid(dropship_node):
		dropship_node.position += dropship_vel * dt
		if elapsed > 55.0:
			dropship_node.queue_free(); dropship_node = null
	for pc in parachutists:
		if pc.landed: continue
		var pn: Node3D = pc.node
		if not is_instance_valid(pn): pc.landed = true; continue
		var pos: Vector3 = pc.pos
		var tgt: Vector3 = pc.target
		var to_t := tgt - pos
		var horiz := Vector2(to_t.x, to_t.z)
		var step_h := horiz.normalized() * minf(horiz.length(), 18.5 * dt) if horiz.length_squared() > 0.1 else Vector2.ZERO
		pos.x += step_h.x; pos.z += step_h.y
		pos.y = maxf(tgt.y, pos.y - 12.2 * dt)
		pc.pos = pos; pn.position = pos
		if step_h.length_squared() > 0.001: pn.rotation.y = atan2(-step_h.x, -step_h.y)
		pc.smoke_t = float(pc.smoke_t) - dt
		if float(pc.smoke_t) <= 0.0:
			pc.smoke_t = 0.14
			game.fx.burst(pos + Vector3(0., -1.1, 0.), String(pc.col), 2, 0.72)
		if pos.y <= tgt.y + 0.4:
			pc.landed = true
			pn.queue_free()
			pc.node = null


func _tick_heal(dt: float) -> void:
	if heal_cast <= 0.0: return
	if game.driving or game.boating or game.swimming or game.gliding or fire_held or game.fire or (game.duel and game.duel.attack > 0.05):
		heal_cast = 0.0
		_heal_tick_acc = 0.0
		game.sound.play("click", -10.0, 0.62)
		game.stunt_toast = "打药已中断"
		game.stunt_toast_time = 1.2; game.stunt_toast_col = Color("ff9e68")
		return
	heal_cast = maxf(0.0, heal_cast - dt)
	_heal_fx_acc += dt
	_heal_tick_acc += dt
	if _heal_tick_acc >= 0.40:
		_heal_tick_acc = 0.0
		var prog := clampf(1.0 - heal_cast / maxf(0.1, heal_total), 0.0, 1.0)
		game.sound.play("orb", -15.0, 0.95 + prog * 0.65)
	if _heal_fx_acc >= 0.18:
		_heal_fx_acc = 0.0
		game.fx.burst(game.focus(), "6cf8d8", 3, 0.55)
	if heal_cast <= 0.0:
		_heal_tick_acc = 0.0
		RoyaleCombat.complete_heal_item(self)


func _tick_vehicle_damage_fx(dt: float) -> void:
	if not (game.driving and not car_wrecked and car_hp < car_max_hp * 0.5): return
	_car_smoke_acc += dt
	var rate := 0.10 if car_hp < car_max_hp * 0.25 else 0.22
	if _car_smoke_acc >= rate:
		_car_smoke_acc = 0.0
		var hood: Vector3 = game.car.position - game.car.basis.z * 1.45 + Vector3.UP * 0.85
		game.fx.smoke(hood, "242830" if car_hp >= car_max_hp * 0.25 else "38221c")
		if car_hp < car_max_hp * 0.25:
			game.fx.burst_dir(hood, Vector3.UP, "ff6a28", 5, 0.95, 0.65)
			game.fx.burst(hood, "ffe066", 3, 0.6)


func _tick_storm_zone(dt: float, world: Island) -> bool:
	if phase < PHASES.size():
		phase_timer -= dt
		var cfg: Dictionary = PHASES[phase]
		if not shrinking:
			if phase_timer <= 0.0:
				shrinking = true; phase_timer = float(cfg.shrink)
				start_center = zone_center; start_radius = zone_radius
				push_feed("第 %d 阶段电磁风暴开始收缩!" % (phase + 1), Color("d67aff"))
				game.sound.play("gong", -14., 0.78)
				game.sound.play_voice("vo_br_zone", -4.5, 6.0)
		else:
			var t := clampf(1.0 - phase_timer / maxf(0.1, float(cfg.shrink)), 0.0, 1.0)
			zone_center = start_center.lerp(next_center, t)
			zone_radius = lerpf(start_radius, next_radius, t)
			_storm_ring_acc += dt
			var do_ring := _storm_ring_acc >= 0.25
			if do_ring: _storm_ring_acc = 0.0
			_sync_storm_wall(do_ring)
			if phase_timer <= 0.0:
				phase += 1; shrinking = false
				_sync_storm_wall(true)
				if phase < PHASES.size():
					phase_timer = float(PHASES[phase].wait)
					next_radius = float(PHASES[phase].target_r)
					next_center = _pick_land_point(zone_center, maxf(18.0, zone_radius - next_radius) * 0.65, world)
	var dist_center: float = Vector2(game.pos).distance_to(zone_center)
	var outside: bool = dist_center > zone_radius
	storm_edge = lerpf(storm_edge, 1.0 if outside else 0.0, minf(1.0, dt * 6.0))
	if not outside:
		storm_tick_acc = 0.0
	else:
		var dps: float = float(PHASES[mini(phase, PHASES.size() - 1)].dps)
		storm_tick_acc += dt
		if storm_tick_acc >= 1.0:
			storm_tick_acc -= 1.0
			game.hp = maxf(0.0, game.hp - dps)
			game.red_edge = maxf(game.red_edge, 0.32 + float(phase) * 0.04)
			game.shake = maxf(game.shake, 0.045 + float(phase) * 0.016)
			game.fx.burst(game.focus(), "c87aff", 8, 0.85)
			game.sound.play("buzz", -14.0 + minf(6.0, float(phase) * 1.4), 0.68 + float(phase) * 0.08)
			if game.hp <= 0.0:
				on_player_down("电磁风暴")
				return true
	return false


func _tick_airdrops_and_loot(dt: float) -> void:
	airdrop_timer -= dt
	if airdrop_timer <= 0.0 and airdrops.size() < 4 and phase < 4:
		airdrop_timer = 38.0
		RoyaleLootFX.spawn_airdrop(self)
		game.sound.play_voice("vo_br_airdrop", -5.0, 6.0)
	for ad in airdrops:
		var entry: Dictionary = ad.entry
		var node: Node3D = entry.node
		if not is_instance_valid(node): continue
		if not ad.landed:
			node.position.y = maxf(float(ad.land_y), node.position.y - dt * 16.5)
			entry.pos = node.position
			if node.position.y <= float(ad.land_y) + 0.05:
				ad.landed = true
				entry["landed"] = true
				var ch: Node3D = ad.chute
				if is_instance_valid(ch): ch.queue_free()
				ad.chute = null
				game.fx.pulse(node.position + Vector3.UP * 0.5, "ffcf48", 14.0)
				game.fx.burst(node.position + Vector3.UP * 1.2, "ff5c42", 16, 1.35)
		elif not entry.opened:
			ad.smoke_t = float(ad.smoke_t) - dt
			if float(ad.smoke_t) <= 0.0:
				ad.smoke_t = 0.28
				var sp: Vector3 = entry.pos
				if sp.distance_squared_to(game.focus()) < 480.0 * 480.0:
					game.fx.smoke(sp + Vector3(rng.randf_range(-0.3, 0.3), 1.6, rng.randf_range(-0.3, 0.3)), "ff5e48")
					game.fx.burst(sp + Vector3(0., 2.2, 0.), "ffcf48", 2, 0.65)
	var hero_p := _player_loot_pos()
	var can_auto: bool = (not dropping) and (not game.driving or absf(float(game.car.speed)) < 8.5)
	for box in loot_boxes:
		if box.opened or not bool(box.get("landed", true)): continue
		var n: Node3D = box.node
		if not is_instance_valid(n): continue
		if can_auto and hero_p.distance_to(box.pos) < (4.2 if (game.driving or game.boating) else 3.2):
			_collect_crate(box)


func _tick_contenders(dt: float, world: Island) -> void:
	_bot_spawn_cd = maxf(0.0, _bot_spawn_cd - dt)
	var active_bots := 0
	for c in contenders:
		if c.alive and is_instance_valid(c.foe): active_bots += 1
	for c in contenders:
		if not c.alive: continue
		var foe: Foe = c.foe if is_instance_valid(c.foe) else null
		if foe:
			var now_p := foe.flat()
			var moved := now_p.distance_to(Vector2(c.prev_pos)) / maxf(0.005, dt)
			foe.set_meta("br_moving", moved > 0.45)
			c.prev_pos = now_p; c.pos = now_p; c.hp = foe.hp
			if foe.has_meta("br_shield"):
				c["shield"] = float(foe.get_meta("br_shield"))
			var ap: AnimationPlayer = c.ap
			if is_instance_valid(ap):
				ap.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
				var clips: Dictionary = c.clips
				var want := "run" if moved >= 2.5 else ("walk" if moved > 0.35 else "idle")
				var cname: String = String(clips.get(want, clips.get("run" if want == "walk" else "idle", "")))
				if not cname.is_empty() and String(c.cur_clip) != want:
					c.cur_clip = want
					ap.play(cname, 0.2)
				ap.speed_scale = clampf(moved / (3.90 if want == "run" else 1.46), 0.65, 1.9) if want != "idle" else 1.0
				var d_sq := Vector2(c.pos).distance_squared_to(game.pos)
				if d_sq < 280.0 * 280.0:
					ap.advance(dt)
					# Distance-LOD 6-DOF arm IK: full 60Hz <=38m, 20Hz 38..90m, skip >90m!
					var pfr := Engine.get_physics_frames()
					if d_sq <= 38.0 * 38.0 or (d_sq <= 90.0 * 90.0 and (pfr + int(c.id)) % 3 == 0):
						RoyaleActors.solve_rival_6dof_arms(foe, c)
			if moved > 2.2 and Vector2(c.pos).distance_squared_to(game.pos) < 34.0 * 34.0:
				c["step_acc"] = float(c.get("step_acc", 0.0)) + moved * dt
				if float(c.step_acc) >= 1.95:
					c["step_acc"] = 0.0
					if game.sound: game.sound.play_surface_step_3d(foe.position, world.surface_kind(c.pos, foe.position.y), true, 34.0)
					push_sound_ping(c.pos, "step")
			for mf in molotov_fires:
				var mpos := Vector2(Vector3(mf.pos).x, Vector3(mf.pos).z)
				if Vector2(c.pos).distance_to(mpos) < 4.6:
					var flee_d := (Vector2(c.pos) - mpos).normalized()
					foe.position.x += flee_d.x * 5.2 * dt; foe.position.z += flee_d.y * 5.2 * dt
			foe.set_meta("br_zone_radius", zone_radius)
			foe.set_meta("br_zone_center", zone_center)
			var d_player: float = c.pos.distance_to(game.pos)
			var d_zone: float = c.pos.distance_to(zone_center)
			if d_zone > zone_radius:
				var bot_dps: float = float(PHASES[mini(phase, PHASES.size() - 1)].dps)
				foe.hp = maxf(0.0, foe.hp - bot_dps * dt); c.hp = foe.hp; foe.home = next_center
				if foe.hp <= 0.0:
					c.alive = false; c.foe = null; c.ap = null
					if game.duel.marked == foe: game.duel.marked = null
					game.duel.foes.erase(foe); foe.queue_free(); active_bots -= 1
					push_feed("电磁风暴  淘汰  %s" % String(c.name), Color("c87aff"))
					_check_victory()
					continue
			elif Vector2(c.pos).distance_to(next_center) > maxf(25.0, next_radius * 0.85):
				foe.home = next_center
			if d_player > DESPAWN_RADIUS:
				if game.duel.marked == foe: game.duel.marked = null
				game.duel.foes.erase(foe); foe.queue_free(); c.foe = null; c.ap = null; active_bots -= 1
		else:
			var d_zone_off: float = Vector2(c.pos).distance_to(zone_center)
			if d_zone_off > zone_radius:
				var off_dps: float = float(PHASES[mini(phase, PHASES.size() - 1)].dps)
				c.hp = maxf(0.0, float(c.hp) - off_dps * dt)
				if float(c.hp) <= 0.0:
					c.alive = false; push_feed("电磁风暴  淘汰  %s" % String(c.name), Color("c87aff"))
					_check_victory(); continue
			var to_safe: Vector2 = next_center - Vector2(c.pos)
			var dist_s := to_safe.length()
			if dist_s > maxf(18.0, next_radius * 0.78) or world.height(Vector2(c.pos)) <= Island.SEA + 1.0:
				var step_dir := to_safe.normalized() if dist_s > 0.5 else Vector2.UP
				var cand: Vector2 = Vector2(c.pos) + step_dir * dt * 7.5
				if world.height(cand) > Island.SEA + 0.6: c.pos = cand
				else: c.pos = Vector2(c.pos) + step_dir * dt * 5.0
			var d_player := Vector2(c.pos).distance_to(game.pos)
			if not dropping and _bot_spawn_cd <= 0.0 and d_player < SPAWN_RADIUS and active_bots < MAX_ACTIVE_BOTS:
				# Anti-face-pop invariant: >=62m in open circles; scales smoothly inside late-game tight circles (<120m) so bots aren't flung into lethal storm!
				var eff_min_r := MIN_SPAWN_RADIUS if zone_radius >= 120.0 else clampf(zone_radius * 0.55, 18.0, MIN_SPAWN_RADIUS)
				if d_player < eff_min_r:
					var away: Vector2 = Vector2(c.pos) - Vector2(game.pos)
					away = away.normalized() if away.length_squared() > 0.01 else Vector2.from_angle(rng.randf() * TAU)
					var pushed := Vector2.INF
					var push_lo := maxf(eff_min_r + 6.0, 24.0)
					var push_hi := maxf(push_lo + 14.0, minf(110.0, zone_radius * 0.85))
					for _ti in 10:
						var test_dir: Vector2 = away.rotated(rng.randf_range(-0.9, 0.9))
						var cand_p: Vector2 = (Vector2(game.pos) + test_dir * rng.randf_range(push_lo, push_hi)).clamp(Vector2.ONE * (-Island.EDGE + 160.), Vector2.ONE * (Island.EDGE - 160.))
						if zone_radius < 150.0 and cand_p.distance_to(zone_center) > zone_radius * 0.94:
							continue
						var ch := world.height(cand_p)
						if ch > Island.SEA + 1.5 and world.slope(cand_p).y > 0.68 and not world.blocked(cand_p, ch, 1.2):
							pushed = cand_p; break
					if not pushed.is_finite():
						continue
					c.pos = pushed; c.prev_pos = pushed; d_player = pushed.distance_to(game.pos)
				if world.height(c.pos) > Island.SEA + 1.0:
					var f: Foe = game.duel.spawn(-3, int(c.kind), c.pos, false, false)
					f.hp = minf(f.max_hp, float(c.hp))
					var r_max_sh := 50.0 if phase >= 2 else float(c.get("max_shield", 50.0))
					var r_sh := minf(r_max_sh, float(c.get("shield", 25.0)))
					c["max_shield"] = r_max_sh; c["shield"] = r_sh
					f.set_meta("br_shield", r_sh)
					f.set_meta("br_max_shield", r_max_sh)
					f.set_meta("royale_name", String(c.name))
					f.visible = true
					RoyaleActors.dress_rival_humanoid(self, f, c)
					c.foe = f; active_bots += 1
					_bot_spawn_cd = 0.25


func _simulate_distant_skirmish():
	var offscreen: Array[Dictionary] = []
	for c in contenders:
		if c.alive and not is_instance_valid(c.foe): offscreen.append(c)
	if offscreen.size() < 2: return
	var victim: Dictionary = offscreen[rng.randi() % offscreen.size()]
	for c in offscreen:
		if Vector2(c.pos).distance_to(zone_center) > zone_radius + 45.0:
			victim = c; break
	victim.alive = false; first_blood_taken = true
	if Vector2(victim.pos).distance_to(zone_center) > zone_radius + 25.0:
		push_feed("电磁风暴  淘汰  %s" % String(victim.name), Color("c87aff"))
	else:
		var v_idx := offscreen.find(victim)
		var k_idx := rng.randi() % offscreen.size()
		if k_idx == v_idx: k_idx = (v_idx + 1) % offscreen.size()
		var killer: Dictionary = offscreen[k_idx]
		killer.kills = int(killer.kills) + 1
		var w: String = KILL_WEAPONS[rng.randi() % KILL_WEAPONS.size()]
		push_feed("%s  [%s]  淘汰  %s" % [String(killer.name), w, String(victim.name)], Color("e4ecf4"))


static func calc_reward(won: bool, place: int, k: int) -> int:
	if won or place == 1: return 300 + k * 25
	var bonus := 180 if place <= 3 else (100 if place <= 6 else (50 if place <= 10 else 15))
	return bonus + k * 20


func _check_victory():
	if not active or game.mode != game.Mode.PLAY or final_slowmo > 0.0: return
	if alive_count() <= 1 and game.hp > 0.0:
		placement = 1
		game.invulnerable = maxf(game.invulnerable, 2.2)
		game.sound.play("gong", -6., 1.15); game.sound.play("upgrade", -7.)
		game.sound.play_voice("vo_br_win", -3.0, 4.0, true)
		game.fx.burst(game.focus() + Vector3.UP * 2.0, "ffdc86", 48, 2.2)
		game.fx.pulse(game.focus(), "64fbff", 18.0)
		if game.return_state.has("progress"):
			var pr = game.return_state.progress
			pr.credits += calc_reward(true, 1, kills)
			pr.br_wins += 1; pr.br_matches += 1; pr.br_top10 += 1; pr.br_kills += kills
			pr.br_elo = clampi(int(pr.br_elo) + 32 + kills * 3, 600, 3000)
			pr.br_best_kills = maxi(pr.br_best_kills, kills)
			if not (9 in game.return_state.progress.achievements):
				game.return_state.progress.achievements.append(9)
				game.return_state.progress.credits += 200
				ach9_unlocked = true
				game.ach_toast_title = "苍穹之王"
				game.ach_toast_sub = "苍穹大逃杀夺冠吃鸡"
				game.ach_toast_reward = 200
				game.ach_toast_timer = 3.4
			if game.return_state.progress.read_error == OK:
				game.return_state.progress.save()
		if game.headless_test:
			game.switch(game.Mode.WIN)
		else:
			final_slowmo = 1.15; game.bullet_time = 1.15
			game.stunt_toast = "终结最后一敌 · 苍穹吃鸡!!"; game.stunt_toast_time = 1.6; game.stunt_toast_col = Color("ffdc86")


func on_player_down(cause := "对手"):
	if not active or final_slowmo > 0.0 or placement == 1: return
	placement = maxi(2, alive_count() + 1)
	if game.return_state.has("progress"):
		var pr = game.return_state.progress
		pr.credits += calc_reward(false, placement, kills)
		pr.br_matches += 1; pr.br_kills += kills
		if placement <= 10: pr.br_top10 += 1
		pr.br_elo = clampi(int(pr.br_elo) + (14 if placement <= 5 else (6 if placement <= 10 else -8)) + kills * 2, 600, 3000)
		pr.br_best_kills = maxi(pr.br_best_kills, kills)
		if pr.read_error == OK:
			pr.save()
	push_feed("%s  淘汰了  你" % cause, Color("ff5c5c"))
	game.switch(game.Mode.DOWN)


func cleanup_match():
	active = false
	RoyaleCombat.cleanup_visuals(self)
	if game:
		SkywakeTacticalPosture.clear_posture(game, true)
	RoyaleActors.detach_player_parafoil(self)
	if is_instance_valid(storm_wall): storm_wall.queue_free()
	storm_wall = null
	if is_instance_valid(storm_ring): storm_ring.queue_free()
	storm_ring = null
	if is_instance_valid(root_props): root_props.queue_free()
	root_props = null
	dropship_node = null; supply_plane = null; kill_banner_timer = 0.0
	_pending_kill_weapon = ""
	ach9_unlocked = false
	parachutists.clear(); active_nades.clear(); smoke_clouds.clear(); active_plumes.clear()
	contenders.clear(); loot_boxes.clear(); airdrops.clear(); feed.clear(); tier2_slots.clear()
	opening_crates.clear()
	heal_cast = 0.0; _heal_tick_acc = 0.0; shield_break_flash = 0.0; shield_crack_mark = 0.0
	game.clear_battle()


func leave():
	if not active: return
	cleanup_match()
	clear_caches()
	active = false; dropping = false; storm_edge = 0.0
	if game.driving:
		game.driving = false
		if game.car: game.car.set_driver(false)
	var saved_cp: Variant = game.return_state.get("car_pos", null)
	var saved_cy: float = float(game.return_state.get("car_yaw", 0.0))
	var saved_ck: String = String(game.return_state.get("car_chassis", "supercar"))
	var saved_ci: float = float(game.return_state.get("car_integrity", 100.0))
	game.leave_battle()
	if game.world and game.world.has_method("set_royale_world_hidden"):
		game.world.set_royale_world_hidden(false)
	if game.car and saved_cp is Vector2:
		game.car.visible = true
		if game.car.chassis_kind != saved_ck and game.car.has_method("set_chassis"):
			game.car.set_chassis(saved_ck)
		game.car.repair_full()
		game.car.integrity = saved_ci
		game.car.park(game.world, saved_cp, saved_cy)
	elif game.car:
		game.car.visible = true
		game.car.repair_full()
		game.car.integrity = saved_ci
	game.notify("已离开苍穹吃鸡 · 返回自由探索", 2.4)
