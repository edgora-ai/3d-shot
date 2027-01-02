class_name SkywakeLocomotionController
extends RefCounted
## Layer 3 Game Content Module (games/skywake/locomotion_controller.gd)
## Extracted from game.gd (Strangler Decomposition): owns on-foot walking,
## shield surfing, gliding/updrafts, dashing & perfect dodge, safe-spot probing,
## relocation, fast travel, and unstuck recovery.

const Island = preload("res://island.gd")
const Motor = preload("res://locomotion.gd")
const ClimbController = preload("res://games/skywake/climb_controller.gd")


static func reset_locomotion_state(g: Node) -> void:
	g.exit_boat_force()
	if g.driving:
		g.driving = false
		if g.car: g.car.set_driver(false)
	if g.climbing: g._detach_climb(false)
	g.climbing = false
	if g.riding and g.world and g.world.ecology and g.mounted_stag_idx >= 0 and g.mounted_stag_idx < g.world.ecology.stags.size():
		var stg: Dictionary = g.world.ecology.stags[g.mounted_stag_idx]
		stg.mounted = false
		if is_instance_valid(stg.node): (stg.node as Node3D).rotation.x = 0.0
	g.riding = false
	g.mounted_stag_idx = -1
	g.shield_surfing = false
	g.gliding = false
	g.swimming = false
	g.plunging = false
	g.crouching = false
	g.stealth_hidden = false
	SkywakeTacticalPosture.clear_posture(g, false)
	g.aerial_focus = false
	if g.chemistry and g.chemistry.grabbed_idx >= 0:
		g.chemistry.release_grab(true)
	if g.photo_mode:
		g.toggle_photo_mode()
	g.wheel_open = false
	g.wheel_open_t = 0.0
	g.dodge = 0.0
	g.dodge_cooldown = 0.0
	g.queued_dash = Vector2.ZERO
	if is_instance_valid(g.hero):
		g.hero.visible = true
		g.hero.climbing = false
		g.hero.surfing = false
		g.hero.riding_mount = false
	g.dispatch_mode_event("stop")


static func begin_dash(g: Node, direction: Vector2) -> void:
	g.dash_dir = direction
	g.dodge = 0.242
	g.dodge_cooldown = g.DASH_COOLDOWN
	g.invulnerable = maxf(g.invulnerable, 0.342)
	g.stamina -= g.DASH_COST
	g.duel.reset_action()
	g.duel.dodge_attack_t = 0.52
	g.fx.pulse(g.focus(), "59f8ff", 2.8, Vector3(g.dash_dir.x, 0.0, g.dash_dir.y))
	g.sound.play("dash", -12.0)
	if g.evade_cooldown <= 0.0 and not g.duo.active and not g.party.active:
		var threat := false
		for foe in g.duel.foes:
			if foe.hp <= 0.0 or not foe.visible: continue
			if foe.windup > 0.0 and foe.windup <= 0.36:
				var d: float = g.pos.distance_to(foe.flat())
				if (foe.kind == 0 and d < 5.6) or (foe.kind == 2 and d < 8.5) or (foe.kind == 1 and d < 26.0):
					threat = true
					break
		if not threat:
			var me: Vector3 = g.focus()
			for p in g.duel.projectiles:
				if not p.friendly and p.node.position.distance_to(me) < 4.6:
					threat = true
					break
		if threat:
			trigger_perfect_dodge(g)


static func trigger_perfect_dodge(g: Node) -> void:
	if g.evade_cooldown > 0.0: return
	g.evade_cooldown = 1.05
	g.stamina = minf(100.0, g.stamina + 35.0)
	g.exhausted = false
	g.duel.wind = minf(100.0, g.duel.wind + 20.0)
	if not g.duo.active and not g.party.active:
		g.bullet_time = 0.75
		g.counter_ready = 2.6
	g.freeze = maxf(g.freeze, 0.038)
	g.shake = maxf(g.shake, 0.09)
	g.fx.perfect_evade(g.hero.position, Vector3(g.dash_dir.x, 0.0, g.dash_dir.y))
	g.sound.play("evade", -7.5)
	if not g.arena.visible and not g.party.active:
		g.award_credits(15, "极限闪避 · 时空裂隙  /  下次攻击 ×2.2", true, Color("6cf8ff"))
	else:
		g.stunt_toast = "极限闪避 · 时空裂隙  /  下次攻击 ×2.2"
		g.stunt_toast_time = 2.1
		g.stunt_toast_col = Color("6cf8ff")


static func is_spot_clear(g: Node, p: Vector2, alt: float, radius: float) -> bool:
	if g.world.blocked(p, alt, radius): return false
	if g.world.has_method("tree_blocked") and g.world.tree_blocked(p, alt, radius): return false
	if g.interiors and g.interiors.visible and g.interiors.slide_player(p, alt, radius).distance_squared_to(p) > 0.0025: return false
	if g.shrines and g.shrines.visible and g.shrines.slide_body(p, alt, radius).distance_squared_to(p) > 0.0025: return false
	if g.metropolis and g.metropolis.visible and g.metropolis.slide_body(p, alt, radius).distance_squared_to(p) > 0.0025: return false
	if g.world.story and g.world.story.visible and bool(g.world.story.resolve_prop_collision(p, alt, radius).hit): return false
	if g.world.ecology and g.world.ecology.visible:
		if bool(g.world.ecology.camp_deck_slide(p, alt, radius).hit): return false
		if bool(g.world.ecology.stunt_ramp_slide(p, alt, radius).hit): return false
	if g.world.life and g.world.life.visible:
		for pr in g.world.life.props:
			var prp: Vector3 = pr.pos
			if Vector2(prp.x, prp.z).distance_to(p) < radius + 1.05:
				return false
		for ct in g.world.life.citizens:
			var ctp: Vector2 = ct.pos
			if ctp.distance_to(p) < radius + 0.85:
				return false
	if g.chemistry and g.chemistry.visible and g.chemistry.slide_body(p, alt, radius).distance_squared_to(p) > 0.0025: return false
	return true


static func safe_spot(g: Node, center: Vector2, radius: float, offset: float) -> Vector2:
	for pass_i in 2:
		var min_slope := 0.94 if pass_i == 0 else 0.84
		var max_spread := 0.36 if pass_i == 0 else 0.72
		for i in 48:
			var p := center + Vector2.from_angle(i * 2.4) * (offset + floorf(i / 8.0) * 1.83)
			var h: float = g.world.height(p)
			if h <= Island.SEA + 0.25 or g.world.slope(p).y <= min_slope: continue
			if not is_spot_clear(g, p, h + 0.35, radius): continue
			var h_min := h
			var h_max := h
			var deck_clash := false
			for corner: Vector2 in [Vector2(-1.0, -1.6), Vector2(1.0, -1.6), Vector2(-1.0, 1.6), Vector2(1.0, 1.6)]:
				var cp := p + corner
				var ch: float = g.world.height(cp)
				h_min = minf(h_min, ch)
				h_max = maxf(h_max, ch)
				if g.world.deck_height(cp, h + 1.6) > ch + 0.15:
					deck_clash = true
					break
			if not deck_clash and (h_max - h_min) <= max_spread:
				return p
	return Vector2.INF


static func relocate(g: Node, p: Vector2) -> void:
	reset_locomotion_state(g)
	g.fx.clear_wake()
	g.pos = p
	var floor_y: float = maxf(g.world.footing(g.pos, g.BODY_RADIUS), g.extra_floor_at(g.pos, g.world.footing(g.pos, g.BODY_RADIUS) + 2.5))
	g.altitude = maxf(floor_y, Island.SEA)
	g.vertical = 0.0
	g.velocity = Vector2.ZERO
	g.plunging = false
	g.hero.reset_pose()
	g.dodge_cooldown = 0.0
	g.queued_dash = Vector2.ZERO
	if g.mode in [g.Mode.PAUSE, g.Mode.MAP]: g.keys.clear()
	g.exhausted = false
	g.grounded = g.altitude <= floor_y + 0.01
	var nr: String = g.world.region(g.pos, g.altitude)
	g.region = nr
	g.region_time = 0.0
	if g.world and g.world.story: g.world.story.clear_ambient_line()
	if g.interiors: g.interiors.current_interior = ""
	g.jump_buffer = 0.0
	g.coyote = 0.0
	g.aim = false
	g.fire = false
	g.freeze = 0.0
	g.bullet_time = 0.0
	g.aerial_focus = false
	g.driveby_cd = 0.0
	g.counter_ready = 0.0
	g.shake = 0.0
	g.red_edge = 0.0
	g.hit_from = Vector2.ZERO
	g.driving = false
	if g.car: g.car.set_driver(false)
	g.gliding = false
	g.swimming = false
	g.oxygen = 100.0
	g.climb_leap_t = 0.0
	g.stamina = 100.0
	g.dodge = 0.0
	g.stop_rally()
	g.hero.position = Vector3(g.pos.x, g.altitude, g.pos.y)
	g.hero.visible = true
	g.hero.rotation.y = 0.0
	g.yaw = 0.0
	g.pitch = -0.131
	g.shadow.visible = g.hero.visible
	g.shadow.position = g.world.point(g.pos, 0.14)
	g.duel.clear_shots()
	g.camera_step(0.0, true)


static func travel(g: Node, id: int) -> void:
	if id != -1 and id not in g.progress.lit: return
	if g.party.active and g.party.field.roaming and g.exploration:
		if g.party.field.local.recovery > 0.0 or g.party.field.local.hp <= 0.0: return
		g.party.request_travel(id + 1)
		return
	if g.wanted and g.wanted.stars > 0:
		g.notify("警方通缉追捕中无法快速传送！请先甩开追兵", 2.6)
		g.switch(g.Mode.PLAY)
		return
	if g.racing or (g.missions and not String(g.missions.active_job).is_empty()) or (g.events and (not g.events.street.is_empty() or g.events.city_circuit.get("active", false))):
		g.notify("计时任务或竞速进行中无法传送，请先完成或取消", 2.6)
		g.switch(g.Mode.PLAY)
		return
	var dst: Vector2 = Island.START if id < 0 else Island.SITES[id] + Vector2(0.0, 5.0)
	relocate(g, dst)
	g.pin = Vector2.INF
	g.region = g.world.region(g.pos, g.altitude)
	g.region_time = 0.0
	g.invulnerable = 2.0
	if g.car.flat().distance_to(g.pos) > 12.0: g.call_car()
	g.next_goal()
	g.switch(g.Mode.PLAY)
	g.fx.pulse(g.focus(), "7effef", 5.0)
	g.sound.play("orb", -9.0)


static func unstuck(g: Node) -> void:
	if g.arena.visible or g.unstuck_cooldown > 0.0: return
	if g.royale and g.royale.active:
		if g.driving: return
		var br_dst := safe_spot(g, g.pos, 0.61, 2.8)
		if br_dst.is_finite():
			g.pos = br_dst
			g.altitude = maxf(g.world.footing(g.pos, g.BODY_RADIUS), Island.SEA)
			g.vertical = 0.0
			g.velocity = Vector2.ZERO
			g.hero.position = Vector3(g.pos.x, g.altitude, g.pos.y)
			g.hero.reset_physics_interpolation()
			g.camera_step(0.0, true)
			g.unstuck_cooldown = 4.0
			g.notify("已脱离卡点", 1.8)
		return
	if g.racing:
		g.reset_rally_car()
		g.unstuck_cooldown = 1.0
		g.notify("已回到赛道  ·  计时继续", 1.6)
		return
	if g.driving: return
	var destination := safe_spot(g, g.pos, 0.61, 3.6)
	var facing: float = g.yaw
	if destination.is_finite():
		relocate(g, destination)
		g.yaw = facing
		g.camera_step(0.0, true)
	else:
		travel(g, g.progress.checkpoint)
	g.unstuck_cooldown = 3.0
	g.notify("已回到安全地面")


static func walk(g: Node, dt: float) -> void:
	var input: Vector2 = g.wish()
	g.climb_cooldown = maxf(0.0, g.climb_cooldown - dt)
	if g.climbing:
		ClimbController.tick_climbing(g, dt)
		return
	g.hero.climbing = false
	if g.shield_surfing:
		if _tick_shield_surf(g, dt):
			return
	if SkywakeTacticalPosture.tick_vault(g, dt):
		return
	SkywakeTacticalPosture.tick_posture(g, dt)
	if not g.grounded or g.swimming or g.gliding or g.dodge > 0.02 or g.arena.visible or g.party.active:
		g.crouching = false
		g.stealth_hidden = false
	if g.prone:
		input *= 0.34
	elif g.crouching:
		input *= 0.56
	var br_healing: bool = g.royale != null and g.royale.active and float(g.royale.heal_cast) > 0.0
	if br_healing:
		input *= 0.58
	var running: bool = (g.keys.has(KEY_SHIFT) or bool(g.touch_sprint)) and not g.crouching and not g.prone and not br_healing and not g.exhausted and not g.aim and input.length_squared() > 0.1
	if g.swimming or g.stamina < g.DASH_COST: g.queued_dash = Vector2.ZERO
	if g.dodge_cooldown <= 0.0 and g.queued_dash != Vector2.ZERO:
		begin_dash(g, g.queued_dash)
		g.queued_dash = Vector2.ZERO
	if not g.prone and Motor.try_jump(g, dt):
		g.sound.play("leap", -16.0)
		g.fx.pulse(g.hero.position + Vector3.UP * 0.17, "d2ffda", 1.53)
	if g.dodge > 0.0 and Engine.get_physics_frames() % 3 == 0: g.fx.burst(g.focus(), "58fff1", 3, 0.48)
	var impact: float = g.vertical - Motor.GRAVITY * dt if not g.grounded else 0.0
	var dive_axis := -1.0 if (g.swimming and g.keys.has(KEY_C)) else 0.0
	var br_dropping: bool = g.royale != null and g.royale.active and g.royale.dropping
	var sp_held: bool = g.space_down() or br_dropping
	var can_aerial: bool = not br_dropping and g.aim and g.hero.selected == 1 and not g.grounded and not g.swimming and not g.climbing and not g.plunging and not g.party.active and not g.duo.active and not g.arena.visible and g.stamina > 4.0 and (g.altitude > g.world.footing(g.pos, g.BODY_RADIUS) + 1.35 or g.gliding)
	if can_aerial:
		if not g.aerial_focus:
			g.sound.play("orb", -12.5, 0.72)
			g.fx.pulse(g.hero.position + Vector3.UP * 1.1, "6ef8ff", 3.6)
		g.aerial_focus = true
		g.gliding = false
		sp_held = false
		g.bullet_time = maxf(g.bullet_time, 0.24)
		g.stamina = maxf(0.0, g.stamina - dt * 19.0)
		if g.stamina <= 0.5:
			g.exhausted = true
			g.aerial_focus = false
	else:
		g.aerial_focus = false
	if g.plunging:
		sp_held = false
		g.vertical = minf(g.vertical, -34.0)
		if Engine.get_physics_frames() % 2 == 0:
			g.fx.burst_dir(g.focus(), Vector3.UP, "6ef8ff" if Engine.get_physics_frames() % 4 == 0 else "ffe278", 5, 0.95, 0.72)
	var move_dt := dt * 0.22 if g.aerial_focus else dt
	var pre_extra_floor: float = g.extra_floor_at(g.pos, g.altitude)
	var land: float = Motor.advance(g, g.world, move_dt, input, running, sp_held, dive_axis, pre_extra_floor)
	if br_dropping and not g.grounded and not g.swimming:
		var extra_drop := (13.0 if (g.keys.has(KEY_SHIFT) or g.touch_sprint) else 5.4) * dt
		g.altitude = maxf(land, g.altitude - extra_drop)
		if g.altitude <= land + 0.06:
			g.altitude = land
			g.vertical = 0.0
			g.grounded = true
			g.gliding = false
	g.hero.crouching = g.crouching
	var in_int_walk: bool = g.interiors != null and not g.interiors.current_interior.is_empty()
	var sf_stealth: int = g.world.surface_kind(g.pos, g.altitude)
	var natural_cover := (sf_stealth == 1) if g.world.map_id == Island.MapId.PACIFIC else (sf_stealth in [1, 2, 3])
	g.stealth_hidden = g.crouching and g.grounded and not g.swimming and not in_int_walk and not g.arena.visible and not g.party.active and natural_cover
	if g.city_buff_timer > 0.0:
		g.city_buff_timer = maxf(0.0, g.city_buff_timer - dt)
		g.stamina = minf(100.0, g.stamina + dt * 14.0)
		if not input.is_zero_approx() and not g.swimming:
			var extra := input * (2.6 if g.gliding else (2.2 if running else 1.4)) * dt
			g.pos = g.world.slide(g.pos, extra, g.altitude + 0.55, g.BODY_RADIUS)
	land = _resolve_foot_collisions(g, land)
	_tick_updrafts_and_landing(g, dt, input, running, sp_held, impact)
	g.place_hero(land)
	if g.duel.attack > 0.31 and g.hero.selected in [0, 2]:
		g.hero.rotation.y = lerp_angle(g.hero.rotation.y, g.duel.facing, 1.0 - exp(-dt * 26.0))
	elif g.aim or (g.duel.attack > 0.0 and (g.hero.selected == 1 or g.hero.selected >= 3)):
		g.hero.rotation.y = lerp_angle(g.hero.rotation.y, g.yaw, 1.0 - exp(-dt * 23.0))
	elif g.velocity.length_squared() > 0.16 and g.duel.attack < 0.66:
		g.hero.rotation.y = lerp_angle(g.hero.rotation.y, atan2(-g.velocity.x, -g.velocity.y), 1.0 - exp(-dt * 19.0))
	if g.grounded and g.velocity.length() > 2.2:
		g.footstep -= dt
		if g.footstep <= 0.0:
			g.footstep = 0.24 if running else 0.35
			g.left_foot = not g.left_foot
			if g.swimming:
				g.fx.burst_dir(Vector3(g.pos.x, Island.SEA + 0.04, g.pos.y), Vector3(-g.velocity.x * 0.15, 0.9, -g.velocity.y * 0.15), "e4faff", 5, 0.65, 0.95)
			else:
				var fsurf: int = g.world.surface_kind(g.pos, g.altitude)
				var in_int: bool = g.interiors != null and not g.interiors.current_interior.is_empty()
				var raining_w: bool = g.world.is_raining() if g.world.has_method("is_raining") else (g.world.weather == Island.Weather.STORM and g.world.map_id == Island.MapId.PACIFIC)
				var wet_step: bool = (g.altitude < Island.SEA + 0.72 and fsurf == 2) or (not in_int and raining_w)
				g.sound.play_surface_step(Vector3(g.pos.x, g.altitude, g.pos.y), fsurf, running, in_int, wet_step)
				if not in_int and g.altitude < Island.SEA + 0.72 and fsurf == 2:
					g.fx.pulse(Vector3(g.pos.x, maxf(g.altitude, Island.SEA) + 0.05, g.pos.y), "a6f6ff", 1.55, Vector3.UP)
					g.fx.burst_dir(Vector3(g.pos.x, g.altitude + 0.12, g.pos.y), Vector3.UP, "d2fbff", 4, 0.55, 0.95)
				if not in_int and (fsurf in [2, 3] or (fsurf == 1 and raining_w)):
					g.fx.footprint(Vector3(g.pos.x, g.altitude, g.pos.y), g.hero.rotation.y, g.world.slope(g.pos), fsurf, g.left_foot)
					if running: g.fx.surface_spray(Vector3(g.pos.x, g.altitude + 0.10, g.pos.y), Vector3(-g.velocity.x * 0.25, 0.85, -g.velocity.y * 0.25), fsurf)
	if g.world.life and not g.arena.visible and g.velocity.length() > 4.5:
		g.world.life.hit_props_with_mover(g.hero.position, Vector3(g.velocity.x, 0.0, g.velocity.y), 0.72, g.fx, g.sound)


static func _tick_shield_surf(g: Node, dt: float) -> bool:
	if g.swimming or g.arena.visible or g.party.active or (g.royale and g.royale.active):
		g.shield_surfing = false
		g.hero.surfing = false
		return false
	var steer: float = clampf(-g.axis(KEY_A, KEY_D), -1.0, 1.0)
	var fwd2: Vector2 = g.velocity.normalized() if g.velocity.length_squared() > 0.25 else Vector2(-sin(g.yaw), -cos(g.yaw))
	var sn: Vector3 = g.world.slope(g.pos)
	var sf_surf: int = g.world.surface_kind(g.pos, g.altitude)
	if g.grounded:
		g._air_surf_used = false
		fwd2 = fwd2.rotated(-steer * 2.15 * dt).normalized()
		var downhill := Vector2(sn.x, sn.z)
		var slope_push := downhill.dot(fwd2) * 34.0
		var surf_drag := 1.15 if sf_surf == 3 else (2.0 if sf_surf == 1 else (2.5 if sf_surf == 2 else 3.2))
		g.surf_speed = clampf(g.surf_speed + (slope_push - surf_drag) * dt, 0.0, 36.0 if sf_surf == 3 else 32.0)
		if g.axis(KEY_S, KEY_W) > 0.25 and slope_push >= -1.0:
			g.surf_speed = maxf(g.surf_speed, minf(9.2, g.surf_speed + 5.5 * dt))
	else:
		g.surf_speed = maxf(0.0, g.surf_speed * exp(-dt * 0.14))
	g.velocity = fwd2 * g.surf_speed
	var pre_surf_pos: Vector2 = g.pos
	g.pos = g.world.slide(g.pos, g.velocity * dt, g.altitude + 0.45, g.BODY_RADIUS)
	if g.velocity.length() > 2.0 and g.pos.distance_to(pre_surf_pos) < g.velocity.length() * dt * 0.45:
		g.surf_speed *= 0.45
	if g.world.has_method("slide_trees"): g.pos = g.world.slide_trees(g.pos, g.altitude + 0.45, g.BODY_RADIUS)
	if g.world.ecology and g.world.ecology.visible:
		g.pos = Vector2(g.world.ecology.camp_deck_slide(g.pos, g.altitude + 0.45, g.BODY_RADIUS).pos)
		g.pos = Vector2(g.world.ecology.stunt_ramp_slide(g.pos, g.altitude + 0.45, g.BODY_RADIUS).pos)
	if g.chemistry and g.chemistry.visible: g.pos = g.chemistry.slide_body(g.pos, g.altitude + 0.45, g.BODY_RADIUS)
	if g.interiors and g.interiors.visible: g.pos = g.interiors.slide_player(g.pos, g.altitude + 0.45, g.BODY_RADIUS)
	if g.shrines and g.shrines.visible: g.pos = g.shrines.slide_body(g.pos, g.altitude + 0.45, g.BODY_RADIUS)
	if g.world.story and g.world.story.visible:
		var sp_s: Dictionary = g.world.story.resolve_prop_collision(g.pos, g.altitude + 0.45, g.BODY_RADIUS)
		if bool(sp_s.hit): g.pos = Vector2(sp_s.pos); g.surf_speed *= 0.35
		var st_s: Dictionary = g.world.story.resolve_traffic_collision(g.pos, g.altitude + 0.45, g.BODY_RADIUS, false)
		if bool(st_s.hit): g.pos = Vector2(st_s.pos); g.surf_speed *= 0.3
	if g.wanted:
		var wc_s: Dictionary = g.wanted.resolve_cruiser_collision(g.pos, g.altitude + 0.45, g.BODY_RADIUS, false)
		if bool(wc_s.hit): g.pos = Vector2(wc_s.pos); g.surf_speed *= 0.3
	if g.world.life:
		g.pos = g.world.life.resolve_citizen_collision(g.pos, g.altitude + 0.45, g.BODY_RADIUS, false, g.surf_speed, g.fx, g.sound)
	if g.metropolis and g.metropolis.visible: g.pos = g.metropolis.slide_body(g.pos, g.altitude + 0.45, g.BODY_RADIUS)
	if g.car and g.car.visible and not g.driving and absf(g.altitude - g.car.position.y) < 1.8:
		var cc_s: Dictionary = g._push_out_local_obb(g.pos, g.car.flat(), Vector2(1.02, 2.22), g.car.rotation.y, g.BODY_RADIUS)
		if bool(cc_s.hit): g.pos = Vector2(cc_s.pos); g.surf_speed *= 0.3
	if g.boat and g.boat.visible and not g.boating and absf(g.altitude - g.boat.position.y) < 1.8:
		var bc_s: Dictionary = g._push_out_local_obb(g.pos, g.boat.flat(), Vector2(1.65, 4.15), g.boat.rotation.y, g.BODY_RADIUS)
		if bool(bc_s.hit): g.pos = Vector2(bc_s.pos); g.surf_speed *= 0.3
	var gy: float = maxf(maxf(g.world.footing(g.pos, g.BODY_RADIUS), g.world.deck_height(g.pos, g.altitude + 0.5)), g.extra_floor_at(g.pos, g.altitude + 0.5))
	if gy <= Island.SEA + 0.2:
		g.shield_surfing = false
		g.hero.surfing = false
		return false
	if not g.grounded:
		var surf_impact: float = g.vertical - 22.0 * dt
		g.vertical = maxf(-48.0, surf_impact)
		g.altitude += g.vertical * dt
		if g.interiors and g.interiors.visible and g.vertical > 0.0:
			var sf_ceil: float = g.interiors.ceiling_height(g.pos, g.altitude)
			if sf_ceil < 1e4 and g.altitude + 1.85 > sf_ceil:
				g.altitude = sf_ceil - 1.85
				g.vertical = 0.0
		if g.altitude <= gy:
			g.altitude = gy
			g.vertical = 0.0
			g.grounded = true
			g._air_surf_used = false
			g.fx.pulse(Vector3(g.pos.x, gy + 0.1, g.pos.y), "64f8ff", 3.4, Vector3.UP)
			if surf_impact < -18.5 and not g.arena.visible and not g.party.active and not g.duo.active:
				g.hurt(clampf((-surf_impact - 18.5) * 3.2, 8.0, 62.0), Vector2.ZERO)
	elif g.altitude - gy > 0.55:
		g.grounded = false
		g.vertical = -1.2
	else:
		g.altitude = gy
	g.hero.surfing = true
	var fwd3 := Vector3(fwd2.x, 0.0, fwd2.y).normalized()
	var right3 := fwd3.cross(Vector3.UP).normalized()
	var s_pitch := -clampf(asin(clampf(sn.dot(fwd3), -0.55, 0.55)), -0.45, 0.45)
	var s_roll := -clampf(asin(clampf(sn.dot(right3), -0.55, 0.55)), -0.42, 0.42)
	g.hero.surf_slope_pitch = lerpf(g.hero.surf_slope_pitch, s_pitch, 1.0 - exp(-dt * 12.0))
	g.hero.surf_slope_roll = lerpf(g.hero.surf_slope_roll, s_roll, 1.0 - exp(-dt * 12.0))
	g.hero.rotation.y = lerp_angle(g.hero.rotation.y, atan2(-fwd2.x, -fwd2.y), 1.0 - exp(-dt * 14.0))
	g.hero.motion = g.velocity
	g.place_hero(gy)
	if g.grounded and g.surf_speed > 5.0 and Engine.get_physics_frames() % 2 == 0:
		g.fx.burst(Vector3(g.pos.x, gy + 0.12, g.pos.y), "d8faff" if sf_surf == 3 else ("ffbe58" if sf_surf == 0 else "64f8ff"), 4, 0.65)
	if g.grounded and g.surf_speed > 8.5 and Engine.get_physics_frames() % 18 == 0:
		g.sound.play("step", -20.0, 1.42 if sf_surf == 0 else (0.72 if sf_surf == 3 else 1.05))
	if g.grounded and g.surf_speed < 2.2 and g.axis(KEY_S, KEY_W) <= 0.25:
		g.shield_surfing = false
		g.hero.surfing = false
	return true


static func _resolve_foot_collisions(g: Node, land: float) -> float:
	if g.arena.visible or g.party.active:
		return land
	if g.grounded: g._air_surf_used = false
	var pre_walk_pos: Vector2 = g.pos
	var extra_roof: float = g.extra_floor_at(g.pos, g.altitude)
	if g.world.has_method("slide_trees"):
		g.pos = g.world.slide_trees(g.pos, g.altitude, g.BODY_RADIUS)
	if g.world.ecology and g.world.ecology.visible:
		g.pos = Vector2(g.world.ecology.camp_deck_slide(g.pos, g.altitude, g.BODY_RADIUS).pos)
		g.pos = Vector2(g.world.ecology.stunt_ramp_slide(g.pos, g.altitude, g.BODY_RADIUS).pos)
	if g.chemistry and g.chemistry.visible:
		g.pos = g.chemistry.slide_body(g.pos, g.altitude, g.BODY_RADIUS)
	if g.world.story and g.world.story.visible:
		var pcol: Dictionary = g.world.story.resolve_prop_collision(g.pos, g.altitude, g.BODY_RADIUS)
		if bool(pcol.hit): g.pos = pcol.pos
		extra_roof = maxf(extra_roof, float(pcol.roof_y))
		var tcol: Dictionary = g.world.story.resolve_traffic_collision(g.pos, g.altitude, g.BODY_RADIUS + 0.14, false)
		if bool(tcol.hit): g.pos = tcol.pos
		extra_roof = maxf(extra_roof, float(tcol.roof_y))
	var in_br: bool = g.royale != null and g.royale.active
	if g.world.life and g.world.life.visible and not in_br:
		g.pos = g.world.life.resolve_citizen_collision(g.pos, g.altitude, g.BODY_RADIUS, false, g.velocity.length())
	if g.wanted and not in_br:
		var fccol: Dictionary = g.wanted.resolve_cruiser_collision(g.pos, g.altitude, g.BODY_RADIUS, false)
		if bool(fccol.hit): g.pos = fccol.pos
	if g.interiors and g.interiors.visible and not in_br:
		g.pos = g.interiors.slide_player(g.pos, g.altitude, g.BODY_RADIUS)
		extra_roof = maxf(extra_roof, g.interiors.floor_height(g.pos, g.altitude))
	if g.shrines and g.shrines.visible and not in_br:
		g.pos = g.shrines.slide_body(g.pos, g.altitude, g.BODY_RADIUS)
		extra_roof = maxf(extra_roof, g.shrines.floor_height(g.pos, g.altitude))
	if g.metropolis and g.metropolis.visible and not in_br:
		g.pos = g.metropolis.slide_body(g.pos, g.altitude, g.BODY_RADIUS)
		extra_roof = maxf(extra_roof, g.metropolis.deck_height(g.pos, g.altitude))
	if g.car and g.car.visible and not g.driving and absf(g.altitude - g.car.position.y) < 1.8:
		var car_c: Dictionary = g._push_out_local_obb(g.pos, g.car.flat(), Vector2(1.02, 2.22), g.car.rotation.y, g.BODY_RADIUS)
		if bool(car_c.hit):
			if g.altitude >= g.car.position.y + 1.05:
				extra_roof = maxf(extra_roof, g.car.position.y + 1.38)
			else:
				g.pos = Vector2(car_c.pos)
	if g.boat and g.boat.visible and not g.boating and g.altitude >= g.boat.position.y - 1.35 and g.altitude < g.boat.position.y + 1.8:
		var bt_c: Dictionary = g._push_out_local_obb(g.pos, g.boat.flat(), Vector2(1.65, 4.15), g.boat.rotation.y, g.BODY_RADIUS)
		if bool(bt_c.hit):
			if g.altitude >= g.boat.position.y + 0.85:
				extra_roof = maxf(extra_roof, g.boat.position.y + 1.15)
			else:
				g.pos = Vector2(bt_c.pos)
	if g.world.blocked(g.pos, g.altitude + 0.45, g.BODY_RADIUS):
		g.pos = g.world.slide(pre_walk_pos, g.pos - pre_walk_pos, g.altitude + 0.45, g.BODY_RADIUS)
	if g.interiors and g.interiors.visible:
		g.pos = g.interiors.slide_player(g.pos, g.altitude, g.BODY_RADIUS)
	if extra_roof > land and g.altitude >= extra_roof - 0.55 and g.altitude <= extra_roof + 0.35 and g.vertical <= 0.0:
		land = extra_roof
		g.altitude = extra_roof
		g.vertical = 0.0
		g.grounded = true
		g.gliding = false
	return land


static func _tick_updrafts_and_landing(g: Node, dt: float, input: Vector2, _running: bool, sp_held: bool, impact: float) -> void:
	if not g.arena.visible and not g.swimming:
		var sky_up: float = g.world.sky_updraft(Vector3(g.pos.x, g.altitude, g.pos.y))
		var chem_up: float = g.chemistry.thermal_updraft(Vector3(g.pos.x, g.altitude, g.pos.y)) if g.chemistry else 0.0
		if sky_up > 0.05 and not g.aerial_focus and (g.gliding or not g.grounded or sp_held):
			g.grounded = false
			g.gliding = true
			g.stamina = minf(100.0, g.stamina + dt * 32.0)
			g.vertical = lerpf(g.vertical, 26.0 * sky_up, minf(1.0, dt * 5.2))
			if Engine.get_physics_frames() % 6 == 0: g.fx.burst(Vector3(g.pos.x, g.altitude + 0.4, g.pos.y), "76f7ff", 3, 0.65)
		elif chem_up > 0.05 and not g.aerial_focus and (g.gliding or not g.grounded or sp_held):
			g.grounded = false
			g.gliding = true
			g.stamina = minf(100.0, g.stamina + dt * 24.0)
			g.vertical = lerpf(g.vertical, 16.5 * chem_up, minf(1.0, dt * 5.0))
			if Engine.get_physics_frames() % 5 == 0: g.fx.burst(Vector3(g.pos.x, g.altitude + 0.4, g.pos.y), "ffaa38", 3, 0.72)
		elif g.gliding and g.world.ecology:
			var updraft: float = g.world.ecology.waterfall_updraft(Vector3(g.pos.x, g.altitude, g.pos.y))
			if updraft > 0.05:
				g.vertical = lerpf(g.vertical, 11.5 * updraft, minf(1.0, dt * 4.5))
				if Engine.get_physics_frames() % 8 == 0: g.fx.burst(Vector3(g.pos.x, g.altitude + 0.4, g.pos.y), "8cf4ff", 2, 0.55)
			var sand_tw: Vector2 = g.world.ecology.sandstorm_tailwind()
			if sand_tw.length_squared() > 0.25:
				g.velocity = (g.velocity + sand_tw * dt).limit_length(24.0)
				if Engine.get_physics_frames() % 6 == 0:
					g.fx.burst(Vector3(g.pos.x, g.altitude + 0.5, g.pos.y), "ffbe58", 2, 0.55)
	if g.plunging and (g.grounded or g.swimming):
		var drop_m := maxf(2.0, g.plunge_height - g.altitude)
		g.plunging = false
		if g.swimming:
			g.fx.pulse(Vector3(g.pos.x, Island.SEA + 0.06, g.pos.y), "a6f6ff", 6.5, Vector3.UP)
			g.fx.burst_dir(Vector3(g.pos.x, Island.SEA + 0.15, g.pos.y), Vector3.UP, "e4faff", 22, 1.4, 1.1)
			g.sound.play("splash", -8.0, 0.82)
		else:
			g.hero.landing = 1.0
			g.duel.plunge_impact(Vector3(g.pos.x, g.altitude, g.pos.y), drop_m)
			if drop_m > 28.0 and not g.arena.visible and not g.party.active and not g.duo.active:
				g.hurt(clampf((drop_m - 28.0) * 1.15, 6.0, 48.0), Vector2.ZERO)
	elif g.grounded and impact < -5.5:
		var br_drop_safe: bool = g.royale != null and g.royale.active and g.royale.dropping
		if impact < -18.5 and not br_drop_safe and not g.swimming and not g.arena.visible and not g.party.active and not g.duo.active:
			var fall_dmg := clampf((-impact - 18.5) * 3.8, 8.0, 72.0)
			g.hurt(fall_dmg, Vector2.ZERO)
		if g.jump_buffer <= 0.0:
			g.hero.landing = minf(1.0, -impact / 13.0)
			var l_str := clampf(-impact / 11.0, 0.45, 1.35)
			g.fx.burst(Vector3(g.pos.x, g.altitude + 0.18, g.pos.y), "fbd989", roundi(7.0 + l_str * 5.0), 0.42 + l_str * 0.25)
			g.fx.pulse(Vector3(g.pos.x, g.altitude + 0.08, g.pos.y), "efe2c6", clampf(1.5 + l_str * 1.8, 1.6, 3.8), Vector3.UP)
			g.sound.play("step", -11.0, clampf(1.12 - l_str * 0.20, 0.78, 1.15))
			g.shake = maxf(g.shake, 0.032 + l_str * 0.035)
	if g.grounded and not g.swimming and input.length_squared() > 0.25 and g.velocity.length() > 8.2:
		if input.normalized().dot(g.velocity.normalized()) < -0.55 and Engine.get_physics_frames() % 4 == 0:
			g.fx.burst_dir(Vector3(g.pos.x, g.altitude + 0.14, g.pos.y), Vector3(-g.velocity.x, 3.2, -g.velocity.y), "e6d8bc", 5, 0.65, 0.85)
			g.sound.play("step", -18.0, 1.28)
	if not g.grounded and not g.arena.visible and not g.party.active and not (g.royale and g.royale.active) and not g.swimming and not g.plunging and g.climb_cooldown <= 0.0 and g.stamina > 14.0 and input.length_squared() > 0.25:
		var cw: Dictionary = g._probe_climb_wall(g.pos, g.altitude, input)
		if bool(cw.hit):
			if String(cw.get("kind", "")) == "tree":
				g._start_tree_climb(cw.tree as Dictionary)
			else:
				g.climb_push_t += dt * 3.5
				if g.climb_push_t >= 0.06:
					g.dispatch_mode_event("grab_wall")
					g.aim = false
					g.climbing = true
					g.climb_tree = {}
					g.climb_normal = Vector2(cw.normal)
					g.climb_push_t = 0.0
					g.gliding = false
					g.grounded = false
					g.vertical = 0.0
					g.velocity = Vector2.ZERO
					if g.chemistry and g.chemistry.grabbed_idx >= 0: g.chemistry.release_grab(true)
					g.hero.climbing = true
					g.fx.burst(g.hero.position + Vector3.UP * 1.0, "e8dcc4", 8, 0.72)
					g.sound.play("step", -13.0, 0.92)
		else:
			g.climb_push_t = 0.0
	else:
		g.climb_push_t = 0.0
	if g.swimming and g.altitude < Island.SEA - 1.55:
		g.oxygen = maxf(0.0, g.oxygen - dt * 4.6)
		if Engine.get_physics_frames() % (16 if g.oxygen < 25.0 else 36) == 0:
			g.fx.burst_dir(g.hero.position + Vector3.UP * 1.15, Vector3.UP, "d2fbff" if g.oxygen >= 25.0 else "ff8c7a", 3, 0.48, 0.62)
		if g.oxygen <= 0.0 and not g.arena.visible and not g.party.active:
			g.hp = maxf(0.0, g.hp - dt * 5.2)
			g.red_edge = maxf(g.red_edge, 0.42)
			if g.hp <= 0.01:
				g.hurt(999.0, Vector2.ZERO, true)
	else:
		g.oxygen = minf(100.0, g.oxygen + dt * 36.0)
	if g.swimming and g.velocity.length() > 1.2 and g.altitude >= Island.SEA - 1.38:
		if Engine.get_physics_frames() % 10 == 0:
			g.fx.burst_dir(Vector3(g.pos.x, Island.SEA + 0.04, g.pos.y), Vector3.UP, "e6faff", 4, 0.65, 0.85)
		if Engine.get_physics_frames() % 42 == 0:
			g.sound.play("splash", -24.0, randf_range(0.95, 1.15))
