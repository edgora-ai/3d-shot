class_name SkywakeClimbController
extends RefCounted
const Island = preload("res://island.gd")
## Skywake custom free-climbing & plunge controller extracted from game.gd (Strangler Decomposition).
## Owns cliff/building/tree wall probing, cylindrical tree-trunk climbing, animated climb leaps,
## smooth treetop/ledge mantling + canopy harvesting, and aerial plunge strikes.

static func start_plunge(g: Node, allow_air := false):
	if (not g.gliding and not allow_air) or g.plunging or g.driving or g.boating or g.swimming: return
	g.gliding = false
	g.plunging = true
	g.plunge_height = g.altitude
	g.vertical = -34.0
	g.velocity *= 0.45
	g.duel.reset_action()
	g.fx.pulse(g.focus(), "ffe278", 5.8, Vector3.UP)
	g.fx.burst_dir(g.focus(), Vector3.UP, "6ef8ff", 14, 1.15, 0.9)
	g.sound.play("dash", -7.5, 1.38)

static func probe_climb_wall(g: Node, from_xz: Vector2, alt: float, dir2: Vector2) -> Dictionary:
	if dir2.length_squared() < 0.01: return {"hit": false}
	var d := dir2.normalized()
	# 0. Climbable Tree Trunks (BotW full-island tree climbing via O(1) spatial hash!)
	var tr: Dictionary = g.world.find_tree_trunk(from_xz + d * 0.45, alt + 0.55, 0.78)
	if bool(tr.get("hit", false)):
		return {"hit": true, "kind": "tree", "normal": tr.normal, "top_y": float(tr.top_y), "tree": tr}
	var probe := from_xz + d * 0.78
	var h1: float = g.world.height(probe)
	var sl: Vector3 = g.world.slope(probe)
	# 1. Steep natural cliff / canyon wall
	if sl.y < 0.72 and h1 > alt + 0.30:
		var n2 := Vector2(sl.x, sl.z)
		n2 = n2.normalized() if n2.length_squared() > 0.01 else -d
		return {"hit": true, "kind": "cliff", "normal": n2, "top_y": h1}
	# 2. Solid skyscraper / tower / ruin bastion vertical face (probe both 0.48m and 0.78m so narrow columns latch!)
	for step_d: float in [0.48, 0.78]:
		var wp := from_xz + d * step_d
		if g.world.blocked(wp, alt + 0.85, g.BODY_RADIUS + 0.14):
			var gx := (1.0 if g.world.blocked(wp + Vector2(0.45, 0.0), alt + 0.85, 0.12) else 0.0) - (1.0 if g.world.blocked(wp - Vector2(0.45, 0.0), alt + 0.85, 0.12) else 0.0)
			var gz := (1.0 if g.world.blocked(wp + Vector2(0.0, 0.45), alt + 0.85, 0.12) else 0.0) - (1.0 if g.world.blocked(wp - Vector2(0.0, 0.45), alt + 0.85, 0.12) else 0.0)
			var n2 := Vector2(-gx, -gz)
			n2 = n2.normalized() if n2.length_squared() > 0.01 else -d
			return {"hit": true, "kind": "wall", "normal": n2, "top_y": alt + 10.0}
	return {"hit": false}

static func start_tree_climb(g: Node, tr: Dictionary):
	var tr_xz: Vector2 = tr.xz
	var tr_r: float = float(tr.radius)
	var ang := atan2(g.pos.y - tr_xz.y, g.pos.x - tr_xz.x)
	g.climb_tree = tr
	g.climb_tree_angle = ang
	g.climb_normal = Vector2(cos(ang), sin(ang))
	g.pos = tr_xz + g.climb_normal * (tr_r + 0.36)
	g.altitude = maxf(g.altitude + (0.38 if g.grounded else 0.0), float(tr.base_y) + 0.35)
	g.dispatch_mode_event("grab_wall")
	g.aim = false
	g.climbing = true
	g.swimming = false
	g.climb_push_t = 0.0
	g.crouching = false
	g.stealth_hidden = false
	g.shield_surfing = false
	g.gliding = false
	g.grounded = false
	g.vertical = 0.0
	g.velocity = Vector2.ZERO
	if g.chemistry and g.chemistry.grabbed_idx >= 0: g.chemistry.release_grab(true)
	g.hero.climbing = true
	g.hero.swimming = false
	g.hero.swim = 0.0
	g.hero.swim_move = 0.0
	g.hero.rotation.y = atan2(g.climb_normal.x, g.climb_normal.y)
	g.fx.burst(Vector3(g.pos.x, g.altitude + 1.0, g.pos.y), "d8b88a", 8, 0.72)
	g.sound.play("step", -13.0, 0.96)

static func detach_climb(g: Node, push_back := true):
	if not g.climbing: return
	g.climbing = false
	g.climb_tree = {}
	g.climb_cooldown = 0.52
	g.climb_push_t = 0.0
	g.climb_leap_t = 0.0
	g.grounded = false
	if push_back:
		g.velocity = g.climb_normal * 4.5
		g.vertical = 2.8
	g.hero.climbing = false
	g.dispatch_mode_event("jump")

static func climb_leap(g: Node):
	if not g.climbing or g.stamina < 18.0 or g.climb_leap_t > 0.02: return
	g.stamina = maxf(0.0, g.stamina - 18.0)
	if not g.climb_tree.is_empty():
		var top_y: float = float(g.climb_tree.top_y)
		g.climb_leap_t = 0.22
		g.climb_leap_rate = 9.4
		g.fx.burst(g.hero.position + Vector3.UP * 1.1, "d8b88a", 12, 0.85)
		g.sound.play("leap", -11.0, 1.24)
		if g.altitude + 0.75 >= top_y:
			g.climb_leap_t = 0.0
			g._mantle_ledge()
		return
	var up_clear: Dictionary = g._probe_climb_wall(g.pos, g.altitude + 2.2, -g.climb_normal)
	g.climb_leap_t = 0.22 if bool(up_clear.hit) else 0.12
	g.climb_leap_rate = 9.4 if bool(up_clear.hit) else 5.2
	g.fx.burst(g.hero.position + Vector3.UP * 1.1, "6ef8ff", 12, 0.85)
	g.sound.play("leap", -11.0, 1.24)
	if not bool(up_clear.hit):
		g.climb_leap_t = 0.0
		g._mantle_ledge()

static func mantle_ledge(g: Node):
	var was_tree: bool = not g.climb_tree.is_empty()
	var tr_top: float = float(g.climb_tree.get("top_y", g.altitude + 0.65))
	var tr_xz: Vector2 = g.climb_tree.get("xz", g.pos - g.climb_normal * 1.15)
	var tr_kind: int = int(g.climb_tree.get("kind", 0))
	g.climbing = false
	g.climb_tree = {}
	g.climb_cooldown = 0.45
	g.hero.climbing = false
	g.dispatch_mode_event("jump")
	if was_tree:
		g.pos = g.pos.lerp(tr_xz + g.climb_normal * 0.45, 0.45)
		g.altitude = maxf(g.altitude + 0.25, tr_top + 0.05)
		g.vertical = 6.8
		g.velocity = -g.climb_normal * 2.8
		g.grounded = false
		g.fx.pulse(Vector3(g.pos.x, g.altitude + 0.15, g.pos.y), "8effb8", 3.4, Vector3.UP)
		g.fx.burst(Vector3(g.pos.x, g.altitude, g.pos.y), "86d872", 12, 0.95)
		g.sound.play("leap", -11.0, 1.18)
		var tree_key := "%d_%d" % [roundi(tr_xz.x), roundi(tr_xz.y)]
		var last_th := float(g._tree_harvest_cd.get(tree_key, -999.0))
		if g.survival and (tr_kind == 4 or tr_kind == 0) and g.clock - last_th >= 60.0:
			g._tree_harvest_cd[tree_key] = g.clock
			var drop_k := "coconut" if tr_kind == 4 else "berry"
			g.survival.bag[drop_k] = int(g.survival.bag.get(drop_k, 0)) + 1
			if g.progress:
				g.progress.survival_bag = g.survival.bag.duplicate()
				g.save()
			g.stunt_toast = "登顶树冠！摘获「%s」+1 · 按住空格展翼滑翔!" % String(g.survival.INGREDIENTS[drop_k].name)
			g.stunt_toast_time = 2.6
			g.stunt_toast_col = Color("8effb8")
		return
	var step_in: Vector2 = g.pos - g.climb_normal * 0.48
	var ny := maxf(g.world.footing(step_in, g.BODY_RADIUS), g.world.deck_height(step_in, g.altitude + 1.4))
	if not g.world.blocked(step_in, maxf(g.altitude + 0.25, ny) + 0.45, g.BODY_RADIUS):
		g.pos = step_in
	g.altitude = maxf(g.altitude + 0.22, minf(ny, g.altitude + 0.45))
	g.vertical = 5.4
	g.velocity = -g.climb_normal * 4.2
	g.grounded = false
	g.fx.pulse(Vector3(g.pos.x, g.altitude + 0.12, g.pos.y), "7effef", 2.8, Vector3.UP)
	g.sound.play("leap", -12.0, 1.12)

static func tick_climbing(g: Node, dt: float):
	if g.arena.visible or g.party.active or (g.royale and g.royale.active) or g.swimming or (g.stamina <= 0.5 and g.climb_leap_t <= 0.0):
		g._detach_climb(true)
		return
	var c_up: float = clampf(g.axis(KEY_S, KEY_W), -1.0, 1.0)
	var c_lat: float = clampf(g.axis(KEY_A, KEY_D), -1.0, 1.0)
	var tang := Vector2(g.climb_normal.y, -g.climb_normal.x)
	var spd_v := c_up * 3.8
	var spd_h := c_lat * 2.9
	var moving_c: bool = absf(c_up) > 0.05 or absf(c_lat) > 0.05 or float(g.climb_leap_t) > 0.0
	var storm_wet: bool = g.world.is_raining() if g.world.has_method("is_raining") else (g.world.weather == Island.Weather.STORM and g.world.map_id == Island.MapId.PACIFIC)
	g.hero.climb_lateral = lerpf(g.hero.climb_lateral, c_lat, 1.0 - exp(-dt * 14.0))
	if g.climb_leap_t > 0.0:
		g.climb_leap_t = maxf(0.0, g.climb_leap_t - dt)
		g.altitude += g.climb_leap_rate * dt
		g.hero.climb_phase += dt * 16.0
	if not g.climb_tree.is_empty():
		var tr_xz: Vector2 = g.climb_tree.xz
		var tr_r: float = float(g.climb_tree.radius)
		var tr_top: float = float(g.climb_tree.top_y)
		if moving_c:
			g.stamina = maxf(0.0, g.stamina - dt * (13.8 if storm_wet else 11.0))
			g.climb_tree_angle = wrapf(g.climb_tree_angle - c_lat * 2.15 * dt, -PI, PI)
			g.altitude += c_up * ((3.5 if storm_wet else 4.4) if c_up > 0.0 else 3.8) * dt
			g.hero.climb_phase += dt * 7.6 * (1.0 if c_up >= -0.05 else -0.85)
			if Engine.get_physics_frames() % 13 == 0:
				g.fx.burst(g.hero.position + Vector3.UP * 1.0 - Vector3(g.climb_normal.x, 0.0, g.climb_normal.y) * 0.30, "a4dcff" if storm_wet else "c8a472", 4, 0.55)
				g.sound.play("step", -20.0, randf_range(0.88, 1.16))
		else:
			g.stamina = maxf(0.0, g.stamina - dt * 1.4)
		g.climb_normal = Vector2(cos(g.climb_tree_angle), sin(g.climb_tree_angle))
		g.pos = tr_xz + g.climb_normal * (tr_r + 0.36)
		if g.interiors and g.interiors.visible:
			var tr_ceil: float = g.interiors.ceiling_height(g.pos, g.altitude)
			if tr_ceil < 1e4 and g.altitude + 1.85 > tr_ceil:
				g.altitude = tr_ceil - 1.85
		if (c_up > 0.1 or g.climb_leap_t > 0.0) and g.altitude >= tr_top - 0.50:
			g.climb_leap_t = 0.0
			g._mantle_ledge()
			return
		var ground_ty := maxf(g.world.footing(g.pos, g.BODY_RADIUS), g.world.deck_height(g.pos, g.altitude))
		if c_up < -0.1 and g.altitude <= ground_ty + 0.28:
			g.altitude = ground_ty
			g.climbing = false
			g.climb_tree = {}
			g.grounded = true
			g.hero.climbing = false
			g.dispatch_mode_event("stop")
			return
		g.grounded = false
		g.gliding = false
		g.vertical = 0.0
		g.velocity = Vector2.ZERO
		g.hero.climbing = true
		g.hero.swimming = false
		g.hero.swim = 0.0
		g.hero.swim_move = 0.0
		g.hero.rotation.y = lerp_angle(g.hero.rotation.y, atan2(g.climb_normal.x, g.climb_normal.y), 1.0 - exp(-dt * 20.0))
		g.place_hero(ground_ty)
		return
	if moving_c:
		g.stamina = maxf(0.0, g.stamina - dt * (15.5 if storm_wet else 12.5))
		var next_xz: Vector2 = g.pos + tang * spd_h * dt
		if not g.world.blocked(next_xz, g.altitude + 0.85, g.BODY_RADIUS) and not (g.world.has_method("tree_blocked") and g.world.tree_blocked(next_xz, g.altitude + 0.85, g.BODY_RADIUS)):
			if g.interiors and g.interiors.visible: next_xz = g.interiors.slide_player(next_xz, g.altitude + 0.85, g.BODY_RADIUS)
			if g.shrines and g.shrines.visible: next_xz = g.shrines.slide_body(next_xz, g.altitude + 0.85, g.BODY_RADIUS)
			if g.metropolis and g.metropolis.visible: next_xz = g.metropolis.slide_body(next_xz, g.altitude + 0.85, g.BODY_RADIUS)
			if g.world.ecology and g.world.ecology.visible:
				next_xz = Vector2(g.world.ecology.camp_deck_slide(next_xz, g.altitude + 0.85, g.BODY_RADIUS).pos)
			if g.world.story and g.world.story.visible:
				var wc_s: Dictionary = g.world.story.resolve_prop_collision(next_xz, g.altitude + 0.85, g.BODY_RADIUS)
				if bool(wc_s.hit): next_xz = Vector2(wc_s.pos)
			g.pos = next_xz
		g.altitude += spd_v * (0.78 if (storm_wet and spd_v > 0.0) else 1.0) * dt
		if g.interiors and g.interiors.visible:
			var cl_ceil: float = g.interiors.ceiling_height(g.pos, g.altitude)
			if cl_ceil < 1e4 and g.altitude + 1.85 > cl_ceil:
				g.altitude = cl_ceil - 1.85
				g.climb_leap_t = 0.0
		g.hero.climb_phase += dt * 7.2 * (1.0 if c_up >= -0.05 else -0.85)
		if Engine.get_physics_frames() % 14 == 0:
			g.fx.burst(g.hero.position + Vector3.UP * 1.1 - Vector3(g.climb_normal.x, 0.0, g.climb_normal.y) * 0.35, "a4dcff" if storm_wet else "e6dac0", 4, 0.55)
			g.sound.play("step", -20.0, randf_range(0.85, 1.18))
	else:
		g.stamina = maxf(0.0, g.stamina - dt * 1.6)
	var wall_head: Dictionary = g._probe_climb_wall(g.pos, g.altitude + 0.72, -g.climb_normal)
	if (c_up > 0.1 or g.climb_leap_t > 0.0) and not bool(wall_head.hit):
		g.climb_leap_t = 0.0
		g._mantle_ledge()
		return
	var wall_mid: Dictionary = g._probe_climb_wall(g.pos, g.altitude, -g.climb_normal)
	if bool(wall_mid.hit):
		g.climb_normal = g.climb_normal.lerp(Vector2(wall_mid.normal), minf(1.0, dt * 10.0)).normalized()
	elif not bool(wall_head.hit):
		g._detach_climb(false)
		return
	var ground_y := maxf(g.world.footing(g.pos, g.BODY_RADIUS), g.world.deck_height(g.pos, g.altitude))
	if c_up < -0.1 and g.altitude <= ground_y + 0.28:
		g.altitude = ground_y
		g.climbing = false
		g.grounded = true
		g.hero.climbing = false
		g.dispatch_mode_event("stop")
		return
	g.grounded = false
	g.gliding = false
	g.vertical = 0.0
	g.velocity = Vector2.ZERO
	g.hero.climbing = true
	g.hero.swimming = false
	g.hero.swim = 0.0
	g.hero.swim_move = 0.0
	if g.world.blocked(g.pos, g.altitude + 0.85, g.BODY_RADIUS + 0.04):
		g.pos = g.world.slide(g.pos, g.climb_normal * 0.25, g.altitude + 0.85, g.BODY_RADIUS + 0.06)
	g.hero.rotation.y = lerp_angle(g.hero.rotation.y, atan2(g.climb_normal.x, g.climb_normal.y), 1.0 - exp(-dt * 18.0))
	g.place_hero(ground_y)
