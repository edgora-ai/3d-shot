extends Node3D

# ==============================================================================
# 《风屿行者》统一元素化学与物理沙盒引擎 (BotW-Style Emergent Chemistry Engine)
# Unified material properties (FLAMMABLE / CONDUCTIVE / EXPLOSIVE / METAL) driving:
#   - Spreading coastal grass wildfires -> real rising Thermal Updrafts for gliding!
#   - Conductive metal/water chain-lightning graph + Storm lightning-rod strikes!
#   - Physically reactive Explosive Fuel Barrels, Metal Relic Cubes & Timber Crates!
#   - 2 Handcrafted Open-World Environmental Puzzles (Conductive Circuit & Brazier Ring)!
# ==============================================================================

const Art = preload("res://platform/render/art.gd")
const Island = preload("res://island.gd")
const ChemistryWorldBuilder = preload("res://games/skywake/chemistry_world_builder.gd")
const ChemistrySandboxTick = preload("res://games/skywake/chemistry_sandbox_tick.gd")
const BARREL_SCENE = preload("res://assets/props/fuel_barrel_pro.glb")
const CUBE_SCENE = preload("res://assets/props/relic_cube_pro.glb")
const BRAZIER_SCENE = preload("res://assets/props/brazier_pro.glb")
const CHEST_SCENE = preload("res://assets/props/camp_chest_pro.glb")
const WOOD_CRATE_SCENE = preload("res://assets/props/wood_crate_pro.glb")
const GRENADE_SCENE = preload("res://assets/props/frag_grenade_pro.glb")
const RUNE_PYLON_SCENE = preload("res://assets/props/rune_pylon_pro.glb")
const BOULDER_SCENE = preload("res://assets/nature/rock_moss.glb")
const WILDFIRE_SHADER = preload("res://shaders/wildfire.gdshader")
const EMBER_GROUND_SHADER = preload("res://shaders/ember_ground.gdshader")

const MAX_FIRES = 12
const MAX_FIRE_LIGHTS = 3

var _fire_quad: QuadMesh = null
var _ember_quad: QuadMesh = null

var game: Node
var world: Island
var art := Art.new()
var rng := RandomNumberGenerator.new()
var time := 0.0

# Interactive Chemistry Props: {node, kind, pos, home, vel, rvel, rot, hp, flammable, conductive, explosive, burning, lit, alive, respawn_t, fuse_t, radius}
var objects: Array[Dictionary] = []
# Active Wildfire Patches: {node, pos, age, life, radius, spread_cd, light}
var fires: Array[Dictionary] = []
# Magnetized Loot Orbs dropped by smashed wood crates! {node, kind, pos, vel, age}
var pickups: Array[Dictionary] = []
# Open-World Bouncing Frag Grenades (X key on foot!) & Sealed Red-Skull Enemy Camp Treasure Chests!
var grenades := 5
var active_grenades: Array[Dictionary] = []
var camp_chests: Array[Dictionary] = []
var _fire_lights: Array[OmniLight3D] = []

# 2 Handcrafted BotW Environmental Puzzles!
var circuit_puzzle := {} # {"solved", "pylon_a", "pylon_b", "cube_idx", "reward_pos", "vault_node", "beam_nodes"}
var brazier_puzzle := {} # {"solved", "brazier_indices", "center", "crystal_node", "reward_pos"}
var _storm_rod_cd := 4.5
var _last_reaction_toast := ""
var _last_reaction_cd := 0.0

# BotW Telekinesis / Ultrahand Grab & Stasis Time-Lock Kinetic Charging State!
var grabbed_idx := -1
var grab_dist := 4.6
var _grab_ring: MeshInstance3D = null
var _grab_ring_2: MeshInstance3D = null
var stasis_idx := -1
var stasis_t := 0.0
var stasis_hits := 0
var stasis_dir := Vector3.FORWARD
var _stasis_ring: MeshInstance3D = null
var _stasis_arrow_shaft: MeshInstance3D = null
var _stasis_arrow_head: MeshInstance3D = null

func setup(owner: Node):
	game = owner
	world = game.world
	name = "ChemistrySandbox"
	rng.seed = 404921
	_build_fire_lights()
	rebuild()

func _build_fire_lights():
	for l in _fire_lights:
		if is_instance_valid(l): l.queue_free()
	_fire_lights.clear()
	for _i in MAX_FIRE_LIGHTS:
		var fl := OmniLight3D.new()
		fl.light_color = Color("ff9238")
		fl.light_energy = 0.0
		fl.omni_range = 16.0
		fl.omni_attenuation = 1.25
		fl.distance_fade_enabled = true
		fl.distance_fade_begin = 60.0
		fl.distance_fade_length = 22.0
		fl.shadow_enabled = false
		fl.visible = false
		add_child(fl)
		_fire_lights.append(fl)

func rebuild():
	ChemistryWorldBuilder.rebuild(self)

func _attach_glb_prop(parent: Node3D, scene: PackedScene, vis_end := 280.0, scale_v := Vector3.ONE) -> Node3D:
	return ChemistryWorldBuilder.attach_glb_prop(parent, scene, vis_end, scale_v)

func _spawn_obj(kind: String, xz: Vector2) -> int:
	return ChemistryWorldBuilder.spawn_obj(self, kind, xz)

func _spawn_tactical_sandbox_props():
	ChemistryWorldBuilder.spawn_tactical_sandbox_props(self)

func _build_camp_chests():
	ChemistryWorldBuilder.build_camp_chests(self)

func chest_interact_hint(pos3: Vector3) -> String:
	for cc in camp_chests:
		if bool(cc.opened) or (cc.pos as Vector3).distance_to(pos3) > 3.6: continue
		if bool(cc.unlocked):
			return "E    开启营地秘宝金箱 (+180 币 / +2 手雷 / 稀有食材)"
		return "封印中 · 清除此处所有营地守卫即可解锁赤红宝箱!"
	return ""

func try_open_chest(pos3: Vector3) -> bool:
	for cc in camp_chests:
		if bool(cc.opened) or (cc.pos as Vector3).distance_to(pos3) > 3.6: continue
		if not bool(cc.unlocked):
			game.notify("宝箱被红锁封印 · 请先清除此地守卫！", 2.4)
			return true
		cc.opened = true
		if game.progress and not (int(cc.site) in game.progress.opened_chests):
			game.progress.opened_chests.append(int(cc.site))
		if is_instance_valid(cc.lid): (cc.lid as Node3D).rotation.x = -1.55
		grenades = mini(9, grenades + 2)
		if game.survival:
			game.survival.bag["shroom"] = int(game.survival.bag.get("shroom", 0)) + 1
			game.survival.bag["pepper"] = int(game.survival.bag.get("pepper", 0)) + 1
		game.hero.trigger_interact()
		if game.fx:
			game.fx.pulse(Vector3(cc.pos) + Vector3.UP * 0.8, "ffe278", 9.5, Vector3.UP)
			game.fx.burst_dir(Vector3(cc.pos) + Vector3.UP * 0.9, Vector3.UP, "ffe278", 28, 1.65, 1.05)
		if game.sound:
			game.sound.play("gong", -7.5, 1.28)
			game.sound.play("upgrade", -8.0, 1.16)
		# Atomically persist chest opened flag + bag items + credits together!
		game.award_credits(180, "营地封印宝箱开启 · +2 手雷 + 黄金菇", true, Color("ffe278"))
		game.save()
		return true
	return false

func throw_grenade(origin: Vector3, dir3: Vector3) -> bool:
	if not visible or not game or grenades <= 0:
		if game and grenades <= 0:
			game.notify("破片手雷已耗尽（去镜海 24H 便利店购买或开营地宝箱补充！）", 2.4)
		return false
	grenades -= 1
	var gnode := art.node(self, origin)
	_attach_glb_prop(gnode, GRENADE_SCENE, 120.0, Vector3.ONE)
	var led := art.piece(gnode, "orb", Vector3(0.0, 0.095, 0.0), Vector3(0.018, 0.018, 0.018), "ff3428", 4.5)
	led.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var launch_v := (dir3.normalized() * 19.0) + Vector3.UP * 6.2
	active_grenades.append({"node": gnode, "led": led, "pos": origin, "vel": launch_v, "fuse": 1.65})
	if game.hero and game.hero.has_method("trigger_throw"):
		game.hero.trigger_throw()
	if game.sound: game.sound.play("dash", -10.5, 1.38)
	return true

func _detonate_grenade(at: Vector3):
	if game.shrines: game.shrines.ignite_brazier_at(at, 6.2)
	if game.fx:
		game.fx.ko_shatter(at, "ff6e28")
		game.fx.pulse(at, "ff9e38", 12.0, Vector3.UP)
		game.fx.burst(at, "ff7a2e", 38, 2.15)
		game.fx.smoke(at + Vector3.UP * 0.8, "342e2a", 1.5)
	if game.sound:
		game.sound.play_3d("break", at, -3.5, 0.58, 210.0)
		game.sound.play_3d("gong", at, -6.0, 0.55, 180.0)
	game.shake = maxf(game.shake, 0.24)
	ignite(at, 4.2, true)
	var blast_eye := at + Vector3.UP * 0.55
	if game.duel:
		for foe in game.duel.foes.duplicate():
			if is_instance_valid(foe) and foe.hp > 0.0 and foe.center().distance_to(at) <= 10.5 and game.duel.unobstructed(blast_eye, foe.center()):
				foe.poise = 0.0
				game.duel.damage(foe, 110.0, "ff7a2e", Vector3.INF, 4)
	if game.wanted:
		for ci in range(game.wanted.cruisers.size() - 1, -1, -1):
			var cnd: Node3D = game.wanted.cruisers[ci].get("node")
			if is_instance_valid(cnd) and cnd.position.distance_to(at) <= 11.5:
				if not game.duel or game.duel.unobstructed(blast_eye, cnd.position + Vector3.UP * 0.85):
					game.wanted.damage_cruiser(ci, 90.0, cnd.position + Vector3.UP * 0.7)
		if world.in_city(Vector2(at.x, at.z)):
			game.wanted.report_crime("explosion", at, 1)
	if world.life:
		world.life.disturb(at, 42.0, "blast", game.fx, game.sound)
		var kd_g: int = world.life.knockdown_in_radius(at, 8.5, game.fx, game.sound)
		if kd_g > 0 and game.wanted:
			game.wanted.report_crime("assault", at, 1)
		world.life.hit_props_with_mover(at, Vector3(0.0, 5.0, 0.0), 9.0, game.fx, game.sound)
	for oi in objects.size():
		var obj: Dictionary = objects[oi]
		if not bool(obj.alive): continue
		var op_g := Vector3(obj.pos) + Vector3.UP * 0.55
		if op_g.distance_to(at) <= 9.0 and (not game.duel or game.duel.unobstructed(blast_eye, op_g)):
			if String(obj.kind) == "explosive": obj.fuse_t = 0.14
			elif String(obj.kind) == "wood_crate": smash_wood_crate(oi)
			elif String(obj.kind) == "boulder":
				obj.vel = ((obj.pos as Vector3) - at).normalized() * 14.0 + Vector3.UP * 3.0
				obj.pushed = true

func _build_circuit_puzzle():
	ChemistryWorldBuilder.build_circuit_puzzle(self)

func _build_brazier_puzzle():
	ChemistryWorldBuilder.build_brazier_puzzle(self)

# ----------------------------------------------------------------------
# Core Emergent Element Reactions (Fire, Updraft, Electricity, Explosions)
# ----------------------------------------------------------------------
func ignite(at: Vector3, radius := 3.0, allow_spread := true, trigger_props := true) -> bool:
	if not visible or not world: return false
	var xz := Vector2(at.x, at.z)
	# Use elevated deck/bridge/sky-island support height instead of raw seabed world.height()!
	var gy: float = _support_y(xz, at.y + 0.6)
	if gy <= Island.SEA + 0.35: return false
	# Storm rain suppresses wild grass fires (except sheltered braziers!)
	var in_storm := world.is_raining() if world.has_method("is_raining") else (world.weather == Island.Weather.STORM and world.map_id == Island.MapId.PACIFIC)
	# Ignite any nearby flammable objects (braziers, wood crates, fuel barrels!)
	var ignited_any := false
	if trigger_props:
		for obj in objects:
			if not bool(obj.alive) or not bool(obj.flammable): continue
			if (obj.pos as Vector3).distance_to(at) <= radius + float(obj.radius):
				if String(obj.kind) == "explosive":
					if float(obj.fuse_t) <= 0.0:
						obj.fuse_t = 0.28
						ignited_any = true
				elif String(obj.kind) == "brazier":
					if not bool(obj.lit):
						obj.lit = true
						obj.burning = true
						_spawn_fire_patch(Vector3(obj.pos) + Vector3.UP * 1.15, 3.8, 9999.0, false, true)
						ignited_any = true
						_check_brazier_puzzle()
				elif not bool(obj.burning):
					obj.burning = true
					ignited_any = true
	var in_int: bool = game != null and game.interiors != null and game.interiors.is_inside_any(at)
	var grass_spread: bool = allow_spread and int(world.surface_kind(xz, gy)) == 1
	if not in_storm and not in_int:
		# Avoid stacking duplicate fires on top of each other
		for f in fires:
			if (f.pos as Vector3).distance_to(Vector3(xz.x, gy, xz.y)) < 2.2:
				f.age = minf(float(f.age), float(f.life) * 0.25)
				return true
		_spawn_fire_patch(Vector3(xz.x, gy, xz.y), radius, 14.0, grass_spread)
		if world.life and not world.arena.visible:
			world.life.disturb(Vector3(xz.x, gy, xz.y), 20.0, "blast", game.fx, game.sound)
		ignited_any = true
	return ignited_any

func _spawn_fire_patch(pos3: Vector3, radius: float, life: float, allow_spread: bool, is_brazier := false):
	if fires.size() >= MAX_FIRES:
		var evict_i := -1
		for fi in fires.size():
			if not bool(fires[fi].get("brazier", false)) and float(fires[fi].life) < 500.0:
				evict_i = fi
				break
		if evict_i >= 0:
			var oldest: Dictionary = fires[evict_i]
			if is_instance_valid(oldest.node): (oldest.node as Node3D).queue_free()
			fires.remove_at(evict_i)
		elif not is_brazier:
			return
	if _fire_quad == null:
		_fire_quad = QuadMesh.new()
		_fire_quad.size = Vector2(2.8, 3.2)
		_fire_quad.subdivide_depth = 6
	var fn := art.node(self, pos3)
	var fmat := ShaderMaterial.new()
	fmat.shader = WILDFIRE_SHADER
	fmat.set_shader_parameter("intensity", 1.15)
	fmat.set_shader_parameter("seed_phase", rng.randf() * 10.0)
	# 3-plane crossed volumetric shader flame cluster + glowing ground ember bed (omit 4m ground ember pad on elevated braziers!)
	var cards := Node3D.new()
	if is_brazier:
		cards.scale = Vector3(0.38, 0.46, 0.38)
		cards.position = Vector3(0.0, 0.08, 0.0)
	fn.add_child(cards)
	for ai in 3:
		var mi := MeshInstance3D.new()
		mi.mesh = _fire_quad
		mi.material_override = fmat
		mi.position = Vector3(0.0, 1.38, 0.0)
		mi.rotation.y = float(ai) * PI / 3.0
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.visibility_range_end = 280.0
		cards.add_child(mi)
	var emat: ShaderMaterial = null
	if not is_brazier:
		if _ember_quad == null:
			_ember_quad = QuadMesh.new()
			_ember_quad.size = Vector2(3.6, 3.6)
		emat = ShaderMaterial.new()
		emat.shader = EMBER_GROUND_SHADER
		emat.set_shader_parameter("intensity", 1.0)
		emat.set_shader_parameter("seed_phase", rng.randf() * 10.0)
		var ember_pad := MeshInstance3D.new()
		ember_pad.mesh = _ember_quad
		ember_pad.material_override = emat
		ember_pad.position = Vector3(0.0, 0.09, 0.0)
		ember_pad.rotation.x = -PI * 0.5
		ember_pad.scale = Vector3.ONE * clampf(radius / 3.4, 0.65, 1.25)
		ember_pad.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		ember_pad.visibility_range_end = 260.0
		fn.add_child(ember_pad)
	var base_sc := Vector3(0.38, 0.46, 0.38) if is_brazier else Vector3.ONE
	fires.append({
		"node": fn, "cards": cards, "fmat": fmat, "emat": emat, "base_scale": base_sc,
		"pos": pos3, "age": 0.0, "life": life, "radius": radius,
		"spread_cd": 2.4 if allow_spread else 9999.0, "can_spread": allow_spread, "brazier": is_brazier,
	})

func thermal_updraft(pos3: Vector3) -> float:
	if not visible or fires.is_empty(): return 0.0
	var best := 0.0
	for f in fires:
		var fp: Vector3 = f.pos
		var hdist := Vector2(pos3.x - fp.x, pos3.z - fp.z).length()
		var vdist := pos3.y - fp.y
		var rad := maxf(5.5, float(f.radius) * 1.85)
		if hdist < rad and vdist >= -1.2 and vdist <= 26.0:
			var s := (1.0 - smoothstep(rad * 0.35, rad, hdist)) * (1.0 - smoothstep(18.0, 26.0, vdist))
			best = maxf(best, s)
	return best

func gust_wind(origin: Vector3, dir3: Vector3, radius := 13.0) -> int:
	# BotW Emergent Wind + Fire Synergy: Wind-Break (F) fans active wildfires into a roaring downwind Fire-Tornado!
	if not visible or not world: return 0
	var fwd := Vector3(dir3.x, 0.0, dir3.z)
	fwd = fwd.normalized() if fwd.length_squared() > 0.01 else Vector3.FORWARD
	var fanned := 0
	var fire_origins: Array[Vector3] = []
	for f in fires.duplicate():
		var fp: Vector3 = f.pos
		if fp.distance_to(origin) <= radius:
			fanned += 1
			fire_origins.append(fp)
			f.age = minf(float(f.age), float(f.life) * 0.15)
	# Blast loose physics objects downwind like a real Korok Leaf / Gale Gust!
	for obj in objects:
		if not bool(obj.alive) or String(obj.kind) == "brazier": continue
		var op: Vector3 = obj.pos
		if op.distance_to(origin) <= radius:
			obj.vel = fwd * 14.5 + Vector3.UP * 5.2
			obj.rvel = Vector3(rng.randf_range(-5., 5.), rng.randf_range(-6., 6.), rng.randf_range(-5., 5.))
			if fanned > 0 and bool(obj.explosive) and float(obj.fuse_t) <= 0.0:
				obj.fuse_t = 0.24
	if fanned <= 0:
		return 0
	# Spawn advancing downwind wildfire trail + towering ember tornado (blocked in rain & restricted to flammable turf!)
	var in_rain_g := world.is_raining() if world.has_method("is_raining") else (world.weather == Island.Weather.STORM and world.map_id == Island.MapId.PACIFIC)
	var spawned := 0
	if not in_rain_g:
		for fp in fire_origins:
			for step_m: float in [4.2, 8.4]:
				if spawned >= 4: break
				var cand := fp + fwd * step_m
				var cxz := Vector2(cand.x, cand.z)
				var gy: float = world.height(cxz)
				if gy > Island.SEA + 0.4 and world.surface_kind(cxz, gy) == 1:
					_spawn_fire_patch(Vector3(cxz.x, gy, cxz.y), 4.0, 15.0, false)
					spawned += 1
	var tornado_ctr := origin + fwd * 5.2
	if game.fx:
		for h_i in 5:
			var ring_p := tornado_ctr + Vector3(cos(float(h_i) * 1.4) * 0.8, 0.6 + float(h_i) * 1.85, sin(float(h_i) * 1.4) * 0.8)
			game.fx.pulse(ring_p, "ff7a24" if h_i % 2 == 0 else "ffe278", 5.8 + float(h_i) * 1.35, Vector3.UP)
			game.fx.burst_dir(ring_p, (fwd * 0.45 + Vector3.UP).normalized(), "ff8c32", 14, 1.65, 0.95)
	if game.sound:
		game.sound.play_3d("gong", tornado_ctr, -6.0, 0.86, 170.0)
		game.sound.play_3d("dash", tornado_ctr, -6.5, 0.72, 160.0)
	# Scorch & poise-break all Sentinels caught in the downwind fire-tornado corridor (LOS-guarded)!
	if game.duel:
		for foe in game.duel.foes.duplicate():
			if not is_instance_valid(foe) or foe.hp <= 0.0: continue
			var rel: Vector3 = foe.center() - origin
			var along := rel.dot(fwd)
			if along >= -1.5 and along <= 16.5 and (rel - fwd * along).length() <= 6.5 and game.duel.unobstructed(origin + Vector3.UP * 0.9, foe.center()):
				foe.poise = 0.0
				game.duel.damage(foe, 64.0, "ff6e24", Vector3.INF, -1)
	_toast_reaction("风火共振 · 烈焰龙卷席卷前方!!", Color("ff7a2e"))
	return fanned

func conduct_shock(origin: Vector3, power := 42.0, max_hops := 4) -> int:
	# Unified BotW Electrical Conduction Graph: arcs through conductive crates, fuel barrels, wet terrain & Sentinels!
	if not visible or not game: return 0
	var fx = game.fx
	var sound = game.sound
	var visited_obj := {}
	var visited_foe := {}
	var frontier: Array[Vector3] = [origin]
	var total_links := 0
	var hit_pylon_a := false
	var hit_pylon_b := false
	var in_water_c := origin.y <= Island.SEA + 1.25
	var in_rain_c := world.is_raining() if world.has_method("is_raining") else (world.weather == Island.Weather.STORM and world.map_id == Island.MapId.PACIFIC)
	var hop_r := 14.5 if in_water_c else (11.5 if in_rain_c else 8.2)
	for _hop in max_hops:
		var next_front: Array[Vector3] = []
		for src in frontier:
			# 1. Arc to conductive world objects (metal crates, fuel barrels!)
			for oi in objects.size():
				if visited_obj.has(oi): continue
				var obj: Dictionary = objects[oi]
				if not bool(obj.alive) or not bool(obj.conductive): continue
				var op: Vector3 = Vector3(obj.pos) + Vector3.UP * 0.65
				if src.distance_to(op) <= hop_r and (not game.duel or game.duel.unobstructed(src, op)):
					visited_obj[oi] = true
					obj.shock_t = 1.6
					total_links += 1
					next_front.append(op)
					if fx:
						fx.trace(src, op, "64f8ff", 0.092)
						fx.pulse(op, "64f8ff", 2.6)
					if bool(obj.explosive) and float(obj.fuse_t) <= 0.0:
						obj.fuse_t = 0.14
			# 2. Arc to Sentinels within conduction reach!
			if game.duel:
				for foe in game.duel.foes.duplicate():
					if not is_instance_valid(foe) or foe.hp <= 0.0 or visited_foe.has(foe): continue
					var fp: Vector3 = foe.center()
					if src.distance_to(fp) <= hop_r and game.duel.unobstructed(src, fp):
						visited_foe[foe] = true
						total_links += 1
						next_front.append(fp)
						if fx:
							fx.trace(src, fp, "64f8ff", 0.092)
							fx.pulse(fp, "64f8ff", 2.8)
						game.duel.damage(foe, power, "64f8ff", Vector3.INF, 2)
			# 3. Check Conductive Circuit Puzzle Pylons!
			if not circuit_puzzle.is_empty() and not bool(circuit_puzzle.solved):
				var pa: Vector3 = circuit_puzzle.pylon_a
				var pb: Vector3 = circuit_puzzle.pylon_b
				if src.distance_to(pa) <= 7.8:
					if not hit_pylon_a:
						hit_pylon_a = true
						next_front.append(pa)
						if fx: fx.trace(src, pa, "64f8ff", 0.10)
				if src.distance_to(pb) <= 7.8:
					if not hit_pylon_b:
						hit_pylon_b = true
						next_front.append(pb)
						if fx: fx.trace(src, pb, "64f8ff", 0.10)
		if next_front.is_empty(): break
		frontier = next_front
	if total_links > 0 and sound:
		sound.play_3d("orb", origin, -7.5, 1.58, 120.0)
		_toast_reaction("万物导电连锁  ·  雷弧传导 ×%d!" % total_links, Color("64f8ff"))
	if hit_pylon_a and hit_pylon_b and not circuit_puzzle.is_empty() and not bool(circuit_puzzle.solved):
		_solve_circuit_puzzle()
	return total_links

func _solve_circuit_puzzle():
	circuit_puzzle.solved = true
	if game and game.progress and 0 not in game.progress.chem_puzzles:
		game.progress.chem_puzzles.append(0)
	var rp: Vector3 = circuit_puzzle.reward_pos
	if is_instance_valid(circuit_puzzle.vault): (circuit_puzzle.vault as Node3D).visible = false
	if game.fx:
		game.fx.pulse(rp, "ffe278", 12.0)
		game.fx.burst(rp, "64f8ff", 32, 1.7)
	if game.sound:
		game.sound.play("gong", -6.5, 1.25)
		game.sound.play("upgrade", -7.5, 1.12)
	game.award_credits(250, "解开古迹导电谜题 · 风铃秘宝", true, Color("ffe278"))
	if game: game.save()

func _check_brazier_puzzle():
	if brazier_puzzle.is_empty() or bool(brazier_puzzle.solved): return
	var lit_cnt := 0
	for bi: int in brazier_puzzle.brazier_indices:
		if bi >= 0 and bi < objects.size() and bool(objects[bi].lit):
			lit_cnt += 1
	if lit_cnt >= (brazier_puzzle.brazier_indices as Array).size():
		brazier_puzzle.solved = true
		if game and game.progress and 1 not in game.progress.chem_puzzles:
			game.progress.chem_puzzles.append(1)
		var ctr: Vector3 = brazier_puzzle.center
		_spawn_fire_patch(ctr + Vector3.UP * 0.25, 5.5, 9999.0, false)
		if is_instance_valid(brazier_puzzle.crystal): (brazier_puzzle.crystal as Node3D).visible = false
		if is_instance_valid(brazier_puzzle.halo): (brazier_puzzle.halo as Node3D).visible = false
		if game.fx:
			game.fx.pulse(ctr + Vector3.UP * 1.2, "ffaa44", 15.0)
			game.fx.burst(ctr + Vector3.UP * 4.0, "ffe278", 36, 1.8)
		if game.sound:
			game.sound.play("gong", -6.0, 1.18)
			game.sound.play("upgrade", -7.0, 1.15)
		game.award_credits(250, "点亮海岬三圣火 · 热气流升腾", true, Color("ffbe62"))
		if game: game.save()

func smash_wood_crate(idx: int):
	if idx < 0 or idx >= objects.size(): return
	var obj: Dictionary = objects[idx]
	if not bool(obj.alive) or String(obj.kind) != "wood_crate": return
	if idx == grabbed_idx: release_grab(false)
	if idx == stasis_idx: cancel_stasis()
	obj.alive = false
	obj.respawn_t = 36.0
	var nd: Node3D = obj.node
	if is_instance_valid(nd): nd.visible = false
	var at: Vector3 = Vector3(obj.pos) + Vector3.UP * 0.55
	if game.fx:
		game.fx.burst(at, "c48b52", 22, 1.35)
		game.fx.pulse(at, "ffe278", 4.2, Vector3.UP)
	if game.sound:
		game.sound.play_3d("break", at, -8.5, 1.08, 120.0)
	# Spill 2 Golden Wind Coin Orbs + 1 Emerald Heart/Stamina Orb that magnetically fly into the hero!
	for pi in 3:
		var is_heal := pi == 2
		var pnode := art.node(self, at)
		var orb := art.piece(pnode, "gem" if not is_heal else "orb", Vector3.ZERO, Vector3(0.32, 0.42, 0.32) if not is_heal else Vector3(0.34, 0.34, 0.34), "ffe278" if not is_heal else "5ef2a8", 3.2)
		orb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		orb.visibility_range_end = 180.0
		var ang := float(pi) * TAU / 3.0 + rng.randf_range(-0.3, 0.3)
		pickups.append({
			"node": pnode, "kind": "heal" if is_heal else "coin", "pos": at,
			"vel": Vector3(cos(ang) * 3.4, 5.6 + rng.randf() * 1.4, sin(ang) * 3.4),
			"age": 0.0,
		})

func detonate_barrel(idx: int):
	if idx < 0 or idx >= objects.size(): return
	var obj: Dictionary = objects[idx]
	if not bool(obj.alive): return
	if idx == grabbed_idx: release_grab(false)
	if idx == stasis_idx: cancel_stasis()
	obj.alive = false
	obj.respawn_t = 32.0
	obj.fuse_t = 0.0
	var nd: Node3D = obj.node
	if is_instance_valid(nd): nd.visible = false
	var at: Vector3 = Vector3(obj.pos) + Vector3.UP * 0.65
	if game.fx:
		game.fx.ko_shatter(at, "ff6e28")
		game.fx.pulse(at, "ff9e38", 11.5, Vector3.UP)
		game.fx.smoke(at + Vector3.UP * 0.8, "3a322e", 1.35)
		game.fx.burst(at, "ff7a2e", 34, 1.95)
	if game.sound:
		game.sound.play_3d("break", at, -4.0, 0.62, 180.0)
		game.sound.play_3d("gong", at, -6.5, 0.58, 160.0)
	game.shake = maxf(game.shake, 0.24)
	game.fov_punch = minf(game.fov_punch, -3.8)
	_toast_reaction("燃料桶连锁引爆  ·  烈焰热气流升起!", Color("ff9442"))
	# 1. Ignite ground grass into real BotW thermal updraft wildfire!
	ignite(at, 4.4, true)
	# 2. Blast damage + poise break on all nearby Sentinels & Police Units (LOS-guarded)!
	if game.duel:
		for foe in game.duel.foes.duplicate():
			if not is_instance_valid(foe) or foe.hp <= 0.0: continue
			if foe.center().distance_to(at) <= 10.5 and game.duel.unobstructed(at, foe.center()):
				foe.poise = 0.0
				game.duel.damage(foe, 95.0, "ff7a2e", Vector3.INF, 4)
	if game.wanted:
		for ci in range(game.wanted.cruisers.size() - 1, -1, -1):
			var cnd: Node3D = game.wanted.cruisers[ci].get("node")
			if is_instance_valid(cnd) and cnd.position.distance_to(at) <= 11.5:
				if not game.duel or game.duel.unobstructed(at, cnd.position + Vector3.UP * 0.85):
					game.wanted.damage_cruiser(ci, 95.0, cnd.position + Vector3.UP * 0.7)
		if not game.wanted.heli.is_empty() and (Vector3(game.wanted.heli.pos) + Vector3.UP * 1.4).distance_to(at) <= 15.0:
			game.wanted.damage_heli(90.0, at)
	# 3. Chain-react to neighboring chemistry objects (staggered barrel chains + launch crates flying!)
	for oi in objects.size():
		if oi == idx: continue
		var other: Dictionary = objects[oi]
		if not bool(other.alive): continue
		var op_b := Vector3(other.pos) + Vector3.UP * 0.55
		var d := op_b.distance_to(at)
		if d <= 9.5 and (not game.duel or game.duel.unobstructed(at, op_b)):
			var push := (op_b - at).normalized()
			if String(other.kind) == "explosive":
				other.fuse_t = minf(float(other.fuse_t) if float(other.fuse_t) > 0.0 else 0.22, 0.22)
			elif String(other.kind) == "wood_crate":
				smash_wood_crate(oi)
			elif String(other.kind) != "brazier":
				other.vel = push * clampf(16.0 - d * 1.1, 5.0, 14.0) + Vector3.UP * 7.5
				other.rvel = Vector3(rng.randf_range(-5., 5.), rng.randf_range(-5., 5.), rng.randf_range(-5., 5.))
				if String(other.kind) == "boulder": other.pushed = true
			if bool(other.flammable) and String(other.kind) == "brazier" and not bool(other.lit):
				other.lit = true
				other.burning = true
				_spawn_fire_patch(Vector3(other.pos) + Vector3.UP * 1.35, 3.8, 9999.0, false, true)
				_check_brazier_puzzle()
	# 4. Knock down nearby living citizens, launch roadside props & shake trees!
	if world.life and not world.arena.visible:
		world.life.disturb(at, 38.0, "blast", game.fx, game.sound)
		var kd_b: int = world.life.knockdown_in_radius(at, 8.0, game.fx, game.sound)
		if kd_b > 0 and game.wanted:
			game.wanted.report_crime("assault", at, 1)
		world.life.hit_props_with_mover(at, Vector3(0.0, 4.5, 0.0), 8.5, game.fx, game.sound)
		world.life.shake_trees(at, 16.0, game.fx, game.sound)
	if game.wanted and world.in_city(Vector2(at.x, at.z)):
		game.wanted.report_crime("explosion", at, 1)

func hit_melee(origin: Vector3, dir3: Vector3, reach: float, weapon_id: int) -> bool:
	if not visible: return false
	var any := false
	var is_volt := weapon_id == 2
	for oi in objects.size():
		var obj: Dictionary = objects[oi]
		if not bool(obj.alive): continue
		var mid := Vector3(obj.pos) + Vector3.UP * 0.65
		if mid.distance_to(origin) > reach + float(obj.radius) + 0.55: continue
		var flat := Vector2(mid.x - origin.x, mid.z - origin.z)
		if flat.length_squared() > 0.04 and flat.normalized().dot(Vector2(dir3.x, dir3.z).normalized()) < -0.15: continue
		any = true
		if oi == stasis_idx:
			charge_stasis(oi, dir3)
			continue
		if String(obj.kind) == "wood_crate":
			smash_wood_crate(oi)
		elif String(obj.kind) != "brazier":
			obj.vel = Vector3(dir3.x, 0.0, dir3.z).normalized() * (11.5 if is_volt else 8.8) + Vector3.UP * (2.2 if String(obj.kind) == "boulder" else 3.8)
			obj.rvel = Vector3(rng.randf_range(-3.5, 3.5), rng.randf_range(-4.0, 4.0), rng.randf_range(-3.5, 3.5))
			if String(obj.kind) == "boulder": obj.pushed = true
		if game.fx:
			game.fx.burst_dir(mid, -dir3, "64f8ff" if is_volt else "ffcf64", 12, 1.15, 0.75)
		if game.sound:
			game.sound.play_3d("break", mid, -12.0, 1.12, 90.0)
		if bool(obj.explosive):
			obj.fuse_t = 0.16
		if is_volt and bool(obj.conductive):
			conduct_shock(mid, 46.0, 4)
	# Melee fire/volt near conductive puzzle cube or water also conducts!
	if is_volt and (origin.y <= Island.SEA + 1.4 or world.is_raining()):
		conduct_shock(origin, 42.0, 3)
	return any

func hit_radial(origin: Vector3, radius: float, weapon_id: int) -> bool:
	if not visible: return false
	var any := false
	for oi in objects.size():
		var obj: Dictionary = objects[oi]
		if not bool(obj.alive): continue
		var mid := Vector3(obj.pos) + Vector3.UP * 0.65
		if mid.distance_to(origin) > radius + float(obj.radius): continue
		if game and game.duel and not game.duel.unobstructed(origin + Vector3.UP * 0.6, mid): continue
		any = true
		var push_d := Vector3(mid.x - origin.x, 0.0, mid.z - origin.z)
		push_d = push_d.normalized() if push_d.length_squared() > 0.01 else Vector3.FORWARD
		if oi == stasis_idx:
			charge_stasis(oi, push_d); continue
		if String(obj.kind) == "wood_crate":
			smash_wood_crate(oi)
		elif String(obj.kind) != "brazier":
			obj.vel = push_d * 10.5 + Vector3.UP * 5.2
			obj.rvel = Vector3(rng.randf_range(-4.0, 4.0), rng.randf_range(-4.0, 4.0), rng.randf_range(-4.0, 4.0))
			if String(obj.kind) == "boulder": obj.pushed = true
		if bool(obj.explosive): obj.fuse_t = 0.14
		if weapon_id == 2 and bool(obj.conductive): conduct_shock(mid, 46.0, 4)
	return any

func hit_ray(origin: Vector3, dir: Vector3, max_dist: float, weapon_id: int) -> Dictionary:
	if not visible: return {"hit": false}
	var best_d := max_dist
	var best_idx := -1
	var best_p := Vector3.ZERO
	for oi in objects.size():
		var obj: Dictionary = objects[oi]
		if not bool(obj.alive): continue
		var mid := Vector3(obj.pos) + Vector3.UP * 0.65
		var ray := mid - origin
		var depth := ray.dot(dir)
		if depth < 0.4 or depth > best_d: continue
		var perp := (ray - dir * depth).length()
		if perp <= float(obj.radius) + 0.32:
			best_d = depth; best_idx = oi; best_p = origin + dir * depth
	if best_idx < 0:
		# Rail Lance (id==5) or Shotgun (id==4) hitting grassy ground ignites real coastal wildfire!
		if weapon_id == 5 and max_dist < 140.0:
			var hit_p := origin + dir * max_dist
			if world.surface_kind(Vector2(hit_p.x, hit_p.z), hit_p.y) == 1:
				ignite(hit_p, 3.4, true)
		return {"hit": false}
	var obj: Dictionary = objects[best_idx]
	if best_idx == stasis_idx:
		charge_stasis(best_idx, dir)
		return {"hit": true, "pos": best_p, "idx": best_idx}
	if String(obj.kind) == "wood_crate":
		smash_wood_crate(best_idx)
		if weapon_id in [4, 5]: ignite(best_p, 3.2, true)
		return {"hit": true, "pos": best_p, "idx": best_idx}
	if String(obj.kind) != "brazier":
		obj.vel = dir * (12.5 if String(obj.kind) == "boulder" else 9.5) + Vector3.UP * (1.8 if String(obj.kind) == "boulder" else 3.2)
		if String(obj.kind) == "boulder": obj.pushed = true
	if bool(obj.explosive):
		detonate_barrel(best_idx)
	elif bool(obj.flammable) and weapon_id in [4, 5]:
		ignite(best_p, 3.4, true)
	elif bool(obj.conductive) and weapon_id in [5, 6]:
		conduct_shock(best_p, 48.0, 4)
	elif game.fx:
		game.fx.burst_dir(best_p, -dir, "ffcf64", 12, 1.1, 0.72)
	return {"hit": true, "pos": best_p, "idx": best_idx}

func obj_label(kind: String) -> String:
	match kind:
		"explosive": return "高爆燃料桶"
		"metal_crate": return "古代导电圣砖"
		"wood_crate": return "木质补给箱"
		"boulder": return "山崖巨石"
		_: return "沙盒物体"

func find_grabbable(cam_pos: Vector3, cam_dir: Vector3, max_dist := 18.0) -> int:
	if not visible: return -1
	var best := -1
	var best_score := INF
	var hero_p: Vector3 = game.hero.position if (game and game.hero) else cam_pos
	for oi in objects.size():
		if oi == stasis_idx: continue
		var obj: Dictionary = objects[oi]
		if not bool(obj.alive) or String(obj.kind) == "brazier": continue
		var mid := Vector3(obj.pos) + Vector3.UP * 0.65
		var hd := hero_p.distance_to(mid)
		if hd > max_dist: continue
		var to_o := mid - cam_pos
		var depth := to_o.dot(cam_dir)
		if depth < 0.8 or depth > max_dist + 4.0: continue
		var perp := (to_o - cam_dir * depth).length()
		if perp <= maxf(2.2, float(obj.radius) * 2.6 + depth * 0.12):
			var score := perp + depth * 0.18
			if score < best_score:
				best_score = score; best = oi
	return best

func release_grab(gentle := true):
	if grabbed_idx < 0 or grabbed_idx >= objects.size():
		grabbed_idx = -1
		if is_instance_valid(_grab_ring): _grab_ring.visible = false
		if is_instance_valid(_grab_ring_2): _grab_ring_2.visible = false
		return
	var obj: Dictionary = objects[grabbed_idx]
	if gentle:
		obj.vel = Vector3(obj.vel) * 0.25
		obj.thrown = false
	grabbed_idx = -1
	if is_instance_valid(_grab_ring): _grab_ring.visible = false
	if is_instance_valid(_grab_ring_2): _grab_ring_2.visible = false

func toggle_grab(cam_pos: Vector3, cam_dir: Vector3) -> bool:
	if not visible or not game: return false
	if grabbed_idx >= 0:
		release_grab(true)
		if game.sound: game.sound.play("click", -12.0, 0.85)
		return true
	var idx := find_grabbable(cam_pos, cam_dir, 18.0)
	if idx < 0: return false
	grabbed_idx = idx
	var obj: Dictionary = objects[idx]
	obj.thrown = false
	obj.vel = Vector3.ZERO
	grab_dist = clampf((Vector3(obj.pos) + Vector3.UP * 0.65).distance_to(cam_pos), 3.8, 6.2)
	if game.fx:
		game.fx.pulse(Vector3(obj.pos) + Vector3.UP * 0.65, "5ef8ff", 4.6)
	if game.sound:
		game.sound.play("orb", -10.0, 1.32)
	_toast_reaction("念力抓取「%s」 · 左键投掷 / Y 轻放" % obj_label(String(obj.kind)), Color("64f8ff"))
	return true

func throw_grabbed(cam_dir: Vector3) -> bool:
	if grabbed_idx < 0 or grabbed_idx >= objects.size(): return false
	var idx := grabbed_idx
	var obj: Dictionary = objects[idx]
	grabbed_idx = -1
	if is_instance_valid(_grab_ring): _grab_ring.visible = false
	if is_instance_valid(_grab_ring_2): _grab_ring_2.visible = false
	var launch_dir := (cam_dir + Vector3.UP * 0.14).normalized()
	var mass_spd := 18.5 if String(obj.kind) == "boulder" else (23.5 if String(obj.kind) == "metal_crate" else 27.5)
	obj.vel = launch_dir * mass_spd
	obj.rvel = Vector3(rng.randf_range(-6.0, 6.0), rng.randf_range(-7.0, 7.0), rng.randf_range(-6.0, 6.0))
	obj.thrown = true
	if game.hero and game.hero.has_method("trigger_throw"):
		game.hero.trigger_throw()
	if game.fx:
		game.fx.pulse(Vector3(obj.pos) + Vector3.UP * 0.65, "ffe278", 5.4, launch_dir)
		game.fx.burst_dir(Vector3(obj.pos) + Vector3.UP * 0.65, launch_dir, "5ef8ff", 16, 1.35, 0.85)
	if game.sound:
		game.sound.play("dash", -7.5, 1.28)
		game.sound.play("orb", -10.5, 1.52)
	game.shake = maxf(game.shake, 0.08)
	return true

func toggle_stasis(cam_pos: Vector3, cam_dir: Vector3) -> bool:
	if not visible or not game: return false
	if stasis_idx >= 0:
		_release_stasis()
		return true
	var idx := find_grabbable(cam_pos, cam_dir, 24.0)
	if idx < 0: return false
	if idx == grabbed_idx: release_grab(true)
	stasis_idx = idx
	stasis_t = 5.5
	stasis_hits = 0
	stasis_dir = Vector3(cam_dir.x, 0.22, cam_dir.z).normalized()
	var obj: Dictionary = objects[idx]
	obj.vel = Vector3.ZERO
	obj.rvel = Vector3.ZERO
	obj.thrown = false
	if game.fx:
		game.fx.pulse(Vector3(obj.pos) + Vector3.UP * 0.65, "ffe048", 6.2)
	if game.sound:
		game.sound.play("gong", -8.5, 1.48)
	_toast_reaction("时间静止锁定「%s」(5.5s) · 攻击蓄力并按矢量炮弹弹射!!" % obj_label(String(obj.kind)), Color("ffe048"))
	return true

func charge_stasis(oi: int, hit_dir: Vector3):
	if oi != stasis_idx or oi < 0 or oi >= objects.size(): return
	stasis_hits = mini(5, stasis_hits + 1)
	var flat_d := Vector3(hit_dir.x, 0.0, hit_dir.z)
	if flat_d.length_squared() < 0.01: flat_d = Vector3.FORWARD
	stasis_dir = (flat_d.normalized() + Vector3.UP * 0.28).normalized()
	var col_h := "ff3b30" if stasis_hits >= 4 else ("ff9432" if stasis_hits >= 2 else "ffe048")
	var mid := Vector3(objects[oi].pos) + Vector3.UP * 0.72
	if is_instance_valid(_stasis_arrow_shaft): _stasis_arrow_shaft.material_override = art.paint(col_h, 4.4)
	if is_instance_valid(_stasis_arrow_head): _stasis_arrow_head.material_override = art.paint(col_h, 4.8)
	if game.fx:
		game.fx.burst_dir(mid, stasis_dir, col_h, 16, 1.25, 0.85)
		game.fx.pulse(mid, col_h, 4.2, stasis_dir)
	if game.sound:
		game.sound.play("gong", -9.0, 1.15 + float(stasis_hits) * 0.14)
	game.shake = maxf(game.shake, 0.06)
	_toast_reaction("时间静止动能蓄力 %d / 5 · 释放后将以 %.0f m/s 弹射!" % [stasis_hits, 14.0 + float(stasis_hits) * 6.5], Color(col_h))

func cancel_stasis():
	if is_instance_valid(_stasis_ring): _stasis_ring.visible = false
	if is_instance_valid(_stasis_arrow_shaft): _stasis_arrow_shaft.visible = false
	if is_instance_valid(_stasis_arrow_head): _stasis_arrow_head.visible = false
	stasis_idx = -1
	stasis_t = 0.0
	stasis_hits = 0

func _release_stasis():
	if is_instance_valid(_stasis_ring): _stasis_ring.visible = false
	if is_instance_valid(_stasis_arrow_shaft): _stasis_arrow_shaft.visible = false
	if is_instance_valid(_stasis_arrow_head): _stasis_arrow_head.visible = false
	if stasis_idx < 0 or stasis_idx >= objects.size():
		stasis_idx = -1
		stasis_t = 0.0
		stasis_hits = 0
		return
	var obj: Dictionary = objects[stasis_idx]
	var hits := stasis_hits
	var dir := stasis_dir
	stasis_idx = -1
	stasis_t = 0.0
	stasis_hits = 0
	if hits > 0 and bool(obj.alive):
		var spd := 14.0 + float(hits) * 6.5
		obj.vel = dir * spd
		obj.rvel = Vector3(rng.randf_range(-8.0, 8.0), rng.randf_range(-8.0, 8.0), rng.randf_range(-8.0, 8.0))
		obj.thrown = true
		obj.pushed = true
		var mid := Vector3(obj.pos) + Vector3.UP * 0.72
		if game.fx:
			game.fx.pulse(mid, "ff7a28", 8.5, dir)
			game.fx.burst_dir(mid, dir, "ffe258", 28, 1.85, 1.0)
		if game.sound:
			game.sound.play("blast", -7.0, 1.28)
			game.sound.play("dash", -6.5, 1.18)
		game.shake = maxf(game.shake, 0.18)
		_toast_reaction("时间静止动能释放!! 「%s」炮弹弹射 (%.0f m/s)!" % [obj_label(String(obj.kind)), spd], Color("ff9e38"))

func _toast_reaction(msg: String, col: Color):
	if _last_reaction_cd > 0.0 and _last_reaction_toast == msg: return
	_last_reaction_toast = msg
	_last_reaction_cd = 2.4
	if game:
		game.stunt_toast = msg
		game.stunt_toast_time = 2.1
		game.stunt_toast_col = col

func _support_y(xz: Vector2, alt: float) -> float:
	var fy: float = maxf(world.height(xz), world.deck_height(xz, alt + 0.6))
	if game and game.shrines:
		fy = maxf(fy, game.shrines.floor_height(xz, alt + 0.6))
	if game and game.interiors:
		fy = maxf(fy, game.interiors.floor_height(xz, alt + 0.6))
	if world.story and world.story.has_method("pier_floor_height"):
		fy = maxf(fy, world.story.pier_floor_height(xz, alt + 0.6))
	return fy

func _prop_blocked(xz: Vector2, alt: float, rad: float) -> bool:
	if world.blocked(xz, alt + 0.45, rad) or world.tree_blocked(xz, alt + 0.45, rad): return true
	if game and game.interiors and game.interiors.visible and game.interiors.camera_blocked(Vector3(xz.x, alt + 0.45, xz.y)): return true
	if world.story and world.story.visible:
		var pc: Dictionary = world.story.resolve_prop_collision(xz, alt + 0.35, rad)
		if bool(pc.hit): return true
	if game and game.metropolis and game.metropolis.visible:
		if game.metropolis.slide_body(xz, alt + 0.35, rad).distance_squared_to(xz) > 0.0025: return true
	if game and game.shrines and game.shrines.visible:
		var sp: Vector2 = game.shrines.slide_body(xz, alt + 0.35, rad)
		if sp.distance_squared_to(xz) > 0.0025: return true
		var sh: Dictionary = game.shrines.shrine
		if not sh.is_empty() and not bool(sh.get("unlocked", true)) and is_instance_valid(sh.get("root")):
			var loc: Vector3 = (sh.root as Node3D).to_local(Vector3(xz.x, alt, xz.y))
			if absf(loc.x) < 6.1 + rad and loc.z < -2.9 + rad and loc.z > -7.5 - rad and loc.y > -0.6 and loc.y < 6.2:
				return true
	return false

func _ceiling_y(xz: Vector2, alt: float) -> float:
	var cy: float = world.deck_ceiling_y(xz, alt)
	if game and game.interiors and game.interiors.visible and game.interiors.has_method("ceiling_height"):
		cy = minf(cy, float(game.interiors.ceiling_height(xz, alt)))
	return cy

func slide_body(xz: Vector2, alt: float, rad: float) -> Vector2:
	if not visible: return xz
	var out := xz
	for oi in objects.size():
		if oi == grabbed_idx: continue
		var obj: Dictionary = objects[oi]
		if not bool(obj.alive): continue
		var op: Vector3 = obj.pos
		if absf(alt - op.y) > 1.85: continue
		var o2 := Vector2(op.x, op.z)
		var min_d := float(obj.get("radius", 0.55)) + rad
		var diff := out - o2
		var d_sq := diff.length_squared()
		if d_sq < min_d * min_d:
			var nrm := diff / maxf(0.001, sqrt(d_sq)) if d_sq > 0.0001 else Vector2.RIGHT
			out = o2 + nrm * min_d
	return out

func _exit_tree():
	art.clear()

func tick(dt: float, eye: Vector3):
	ChemistrySandboxTick.tick(self, dt, eye)
