extends RefCounted
## Layer 3 Skywake Combat Weapon Strike & Star-Chain Resolver.
## Extracted from encounters.gd to enforce the <= 1,200 LOC module ceiling with zero API change.

const Foe = preload("res://games/skywake/sentinel.gd")
const Avatar = preload("res://avatar.gd")
const Terrain = preload("res://games/skywake/terrain.gd")


static func star_chain(e, first: Foe, origin: Vector3, power: float, color: String, max_links := 3) -> void:
	var visited: Array[Foe] = []
	var target := first
	var decay := 0.78 if max_links > 3 else 0.72
	for _link in max_links:
		var end := target.center()
		e.fx.trace(origin, end, color, .075)
		e.fx.pulse(end, color, 1.6)
		visited.append(target)
		e.damage(target, power, color)
		origin = end
		power *= decay
		var nearest: float = e.LINK_REACH
		target = null
		for other in e.foes:
			if other in visited:
				continue
			var distance := origin.distance_to(other.center())
			if distance < nearest and e.unobstructed(origin, other.center()):
				nearest = distance
				target = other
		if target == null:
			break


static func strike(e, heavy_strike := false) -> void:
	var game = e.game
	var world = e.world
	var hero = e.hero
	var fx = e.fx
	var sound = e.sound
	var id: int = hero.selected
	var col: String = Avatar.COLORS[id]
	var in_royale: bool = game.royale != null and game.royale.active
	var tier2: bool = not game.party.active and (game.royale.has_tier2(id) if in_royale else game.progress.has_weapon_tier2(id))
	var is_counter: bool = game.counter_ready > 0. and not game.party.active
	var power: float = e.DAMAGE[id] * (1. if (game.duo.active or in_royale) else 1. + game.progress.shards.size() * .017)
	if world.arena.visible and not game.party.active and not game.duo.active:
		power *= float(world.arena.wave_dmg_mul) if ("wave_dmg_mul" in world.arena) else 1.0
	if tier2:
		power *= 1.22
	if game.survival and not game.duo.active and not game.party.active and not world.arena.visible and not in_royale:
		power *= game.survival.damage_multiplier()
	if is_counter and id != Avatar.BELL:
		power *= 2.15
		col = "ffe278"
		game.counter_ready = 0.
		game.bullet_time = minf(game.bullet_time, 0.16)
		fx.pulse(game.focus(), "ffe278", 4.4, Vector3.UP)
		sound.play("orb", -9., 1.42)
		game.notify("时空反击  ·  ×2.2 暴击!", 1.45)
	e.combo = (e.combo + 1) % 3 if e.chain > 0. else 0
	e.chain = .86
	var fin_cadence := 1.38 if (id in [0, 2] and heavy_strike) else (1.18 if (id in [0, 2] and e.combo == 2) else 1.0)
	e.cooldown = e.DELAY[id] * (0.76 if (id == 3 and tier2) else fin_cadence)
	e.swing_time = e.cooldown
	e.attack = 1.
	if game.npc_menu.active:
		game.npc_menu.active = false
	if id in [0, 2] and (heavy_strike or e.combo == 2):
		sound.play(e.CUES[id], -8.5, 0.84 if heavy_strike else 0.90)
		sound.play("dash", -12.5, 0.78 if heavy_strike else 0.92)
	else:
		sound.play(e.CUES[id], -10., 1. + e.combo * .055)
	if id == Avatar.BELL:
		e.ward_cooldown = e.WARD_RECHARGE
		var center: Vector3 = e.ward_origin(game.pos)
		e.place_ward(center)
		if not in_royale:
			game.hp = minf(game.max_hp(), game.hp + (24.0 if tier2 else 12.0))
		fx.pulse(center + Vector3.UP * 0.6, "73ffbd", 14.5 if tier2 else 9.0, Vector3.UP)
		if tier2:
			for bfoe: Foe in e.foes.duplicate():
				if is_instance_valid(bfoe) and bfoe.hp > 0. and bfoe.center().distance_to(center) < 6.8 and e.unobstructed(center + Vector3.UP * 0.8, bfoe.center()):
					var push2: Vector2 = (bfoe.flat() - Vector2(game.pos)).normalized()
					bfoe.kick += push2 * 12.5
					bfoe.poise = maxf(0.0, bfoe.poise - 30.0)
					e.damage(bfoe, 18.0, "73ffbd", Vector3.INF, id)
			for p in e.projectiles:
				if not p.friendly and is_instance_valid(p.node) and (p.node as Node3D).position.distance_to(center) < 7.2:
					p.friendly = true
					p.vel = -p.vel * 1.55
					p.color = "73ffbd"
			for al: Foe in e.allies:
				if is_instance_valid(al) and al.hp > 0. and al.center().distance_to(center) < 12.0:
					al.hp = minf(al.max_hp, al.hp + 26.0)
		if game.duo.active:
			game.duo.share_ward(center)
		return
	if id == 0 or id == 2:
		if world.life and not world.arena.visible and not in_royale:
			world.life.disturb(hero.position, 14.0, "strike", fx, sound)
			world.life.hit_props_with_mover(hero.position + Vector3(-sin(hero.rotation.y), 0., -cos(hero.rotation.y)) * 1.6, Vector3(-sin(hero.rotation.y), 0., -cos(hero.rotation.y)) * 12.0, 2.4, fx, sound)
			world.life.shake_trees(hero.position + Vector3(-sin(hero.rotation.y), 0., -cos(hero.rotation.y)) * 2.5, 9.5, fx, sound)
		var is_dodge_atk: bool = e.dodge_attack_t > 0.0 and not heavy_strike
		if is_dodge_atk:
			e.dodge_attack_t = 0.0
		var reach := ((4.35 if tier2 else 3.65) if id == 0 else (3.35 if tier2 else 2.78)) + (0.65 if heavy_strike else (0.45 if is_dodge_atk else 0.0))
		var cam_fwd := Vector2(-sin(game.yaw), -cos(game.yaw))
		var dir := cam_fwd if cam_fwd.length_squared() > 0.01 else Vector2.UP.rotated(-hero.rotation.y)
		var nearest := reach + .92
		var locked_foe := false
		if is_instance_valid(e.soft_lock) and e.soft_lock.hp > 0.0 and game.pos.distance_to(e.soft_lock.flat()) < reach + 2.4:
			dir = game.pos.direction_to(e.soft_lock.flat())
			locked_foe = true
		for foe in e.foes:
			if locked_foe:
				break
			var d: float = game.pos.distance_to(foe.flat())
			if d < nearest and absf(foe.position.y - hero.position.y) < 2.4:
				var fdir: Vector2 = game.pos.direction_to(foe.flat()) if d > 0.05 else dir
				if d < 1.4 or fdir.dot(dir) > 0.25:
					nearest = d
					dir = fdir
					locked_foe = true
		if not locked_foe and not world.arena.visible and not game.party.active and not in_royale:
			var npc_best := reach + 1.0
			var gpos: Vector2 = game.pos
			if world.story:
				for sn in world.story.story_npcs:
					var sp := Vector2(Vector3(sn.pos).x, Vector3(sn.pos).z)
					var sd: float = gpos.distance_to(sp)
					if sd < npc_best and sd > 0.2:
						var sdir: Vector2 = gpos.direction_to(sp)
						if sdir.dot(dir) > 0.22:
							npc_best = sd; dir = sdir
			if world.life:
				for ci_d in world.life.citizens:
					var cn: Node3D = ci_d.node
					if not is_instance_valid(cn) or not cn.visible:
						continue
					var cp := Vector2(cn.position.x, cn.position.z)
					var cd: float = gpos.distance_to(cp)
					if cd < npc_best and cd > 0.2:
						var cdir: Vector2 = gpos.direction_to(cp)
						if cdir.dot(dir) > 0.22:
							npc_best = cd; dir = cdir
			if world.ecology:
				for en in world.ecology.npcs:
					var ep := Vector2(Vector3(en.pos).x, Vector3(en.pos).z)
					var ed: float = gpos.distance_to(ep)
					if ed < npc_best and ed > 0.2:
						var edir: Vector2 = gpos.direction_to(ep)
						if edir.dot(dir) > 0.22:
							npc_best = ed; dir = edir
		if dir.length_squared() < .01:
			dir = Vector2.UP
		e.facing = atan2(-dir.x, -dir.y)
		hero.rotation.y = e.facing
		game.velocity += dir * ((8.2 if is_dodge_atk else (6.4 if heavy_strike else 4.6)) if id == 0 else (8.8 if is_dodge_atk else (7.0 if heavy_strike else 5.8)))
		var here: Vector3 = hero.position + Vector3.UP * 1.12
		if id == 0:
			fx.slash(here, e.facing, "ffe278" if heavy_strike else col, 2 if heavy_strike else e.combo, reach)
		else:
			fx.gauntlet_strike(here, Vector3(dir.x, 0., dir.y), "ffe278" if heavy_strike else col, 2 if heavy_strike else e.combo)
		var is_fin: bool = e.combo == 2 or heavy_strike
		if id == 0 and tier2 and (is_fin or is_counter):
			fx.crescent_wave(here, e.facing, col)
			var wdir := Vector3(-sin(e.facing), 0.0, -cos(e.facing))
			for foe: Foe in e.foes.duplicate():
				var off: Vector3 = foe.center() - here
				var proj: float = off.dot(wdir)
				if proj > reach * 0.6 and proj < 15.5 and (off - wdir * proj).length() < 2.6:
					if e.unobstructed(here, foe.center()):
						e.damage(foe, power * 0.92, "ffe278", Vector3.INF, id)
		for foe: Foe in e.foes.duplicate():
			var offset: Vector3 = foe.center() - here
			if offset.length() > reach + foe.scale.y * .59 or Vector2(offset.x, offset.z).normalized().dot(dir) < -.1:
				continue
			if e.unobstructed(here, foe.center()):
				var foe_fwd := Vector2(-sin(foe.rotation.y), -cos(foe.rotation.y))
				var gpos2: Vector2 = game.pos
				var to_foe: Vector2 = (foe.flat() - gpos2).normalized() if gpos2.distance_squared_to(foe.flat()) > 0.01 else dir
				var sneakstrike: bool = not foe.ally and game.crouching and not foe.alert and foe.kind < 2 and (foe_fwd.dot(to_foe) > 0.25 or bool(foe.get("sleeping"))) and not game.duo.active and not game.party.active
				var parried: bool = not sneakstrike and not foe.ally and foe.windup > 0.0 and foe.windup <= 0.14 and not game.duo.active and not game.party.active
				if sneakstrike:
					foe.windup = 0.0
					foe.poise = 0.0
					game.crouching = false
					game.stealth_hidden = false
					game.bullet_time = maxf(game.bullet_time, 0.28)
					game.freeze = maxf(game.freeze, 0.062)
					game.shake = maxf(game.shake, 0.18)
					game.fov_punch = minf(game.fov_punch, -4.8)
					fx.poise_break(foe.center())
					fx.pulse(foe.center(), "ffdc66", 7.8)
					sound.play("gong", -6.5, 1.56)
				elif parried:
					foe.windup = 0.0
					foe.poise = 0.0
					game.bullet_time = maxf(game.bullet_time, 0.28)
					game.freeze = maxf(game.freeze, 0.058)
					game.shake = maxf(game.shake, 0.16)
					game.fov_punch = minf(game.fov_punch, -4.2)
					fx.poise_break(foe.center())
					fx.pulse(foe.center(), "ffe278", 7.2)
					sound.play("gong", -7., 1.48)
				var move_mult := 3.5 if sneakstrike else (1.95 if parried else (1.78 if heavy_strike else (1.6 if e.combo == 2 else (1.35 if is_dodge_atk else 1.0))))
				var hit_pow := power * move_mult
				e.damage(foe, hit_pow, "ffe278" if (sneakstrike or parried or heavy_strike) else col, Vector3.INF, id, "", false, sneakstrike or parried)
				if sneakstrike and foe.hp > 0.0:
					foe.broken = maxf(foe.broken, 3.2)
					foe.stagger = maxf(foe.stagger, 3.2)
				elif parried and foe.hp > 0.0:
					foe.broken = maxf(foe.broken, 3.0)
					foe.stagger = maxf(foe.stagger, 3.0)
				if sneakstrike:
					game.stunt_toast = "潜行背刺 · 致命一击 ×3.5!!"
					game.stunt_toast_time = 2.4
					game.stunt_toast_col = Color("ffe278")
				elif parried:
					game.stunt_toast = "极限弹反 · 破防重击 ×1.95!!"
					game.stunt_toast_time = 2.0
					game.stunt_toast_col = Color("ffe278")
				if id == 2 and not game.duo.active and not game.party.active:
					var wet: bool = world.height(foe.flat()) <= Terrain.SEA + 1.35 or world.is_raining()
					if wet or (tier2 and is_fin):
						e.volt_chain(foe, power * (0.58 if wet else 0.48), wet)
		if not world.arena.visible and not game.party.active and not game.duo.active and not (game.royale and game.royale.active):
			var dir3 := Vector3(dir.x, 0.0, dir.y)
			var swing_clear: bool = e.unobstructed(here + Vector3.UP * 0.25, here + Vector3.UP * 0.25 + dir3 * minf(reach, 1.35))
			var living_hit := false
			if swing_clear and game.chemistry and game.chemistry.hit_melee(here, dir3, reach, id):
				living_hit = true
				e.hit_mark = 0.20
			if swing_clear and world.life:
				var c_hit: Dictionary = world.life.hit_citizens_melee(here, dir, reach, power * (1.6 if is_fin else 1.0), fx, sound)
				if bool(c_hit.get("hit", false)):
					living_hit = true
					e.hit_mark = 0.20
					if game.wanted:
						game.wanted.report_crime("assault", Vector3(c_hit.pos), 1)
			if swing_clear and world.story:
				var s_hit: Dictionary = world.story.strike_story_npcs(here, dir3, reach, false, fx, sound)
				if bool(s_hit.get("hit", false)):
					living_hit = true
					e.hit_mark = 0.24
					game.velocity -= dir * 4.2
				var car_hit: Dictionary = world.story.strike_traffic_cars(here, dir3, reach, false, fx, sound)
				if bool(car_hit.get("hit", false)):
					living_hit = true
			if swing_clear and world.ecology:
				var st_hit: Dictionary = world.ecology.hunt_stag_melee(here, dir3, reach)
				if bool(st_hit.get("hit", false)):
					living_hit = true
					e.hit_mark = 0.24
					fx.burst(Vector3(st_hit.pos), "ff7858", 18, 1.3)
					sound.play("orb", -10.0, 1.24)
					if game.survival:
						game.survival.bag["meat"] = int(game.survival.bag.get("meat", 0)) + 1
						game.save()
					game.stunt_toast = "狩猎成功 · 获得「鲜嫩鹿肉」×1（营火烹饪可做极品炭烤鹿排！）"
					game.stunt_toast_time = 3.0
					game.stunt_toast_col = Color("ff8e68")
				var e_hit: Dictionary = world.ecology.strike_camp_npcs(here, dir3, reach, false, fx, sound)
				if bool(e_hit.get("hit", false)):
					living_hit = true
					e.hit_mark = 0.24
					game.velocity -= dir * 3.8
					game.notify("%s 运起风障接下了你的招式！" % String(e_hit.title), 2.4)
			if living_hit:
				game.freeze = maxf(game.freeze, 0.032)
				game.shake = maxf(game.shake, 0.068)
		return
	var origin: Vector3 = hero.muzzle_global() if hero.has_method("muzzle_global") else (hero.position + Vector3.UP * 1.39 + Vector3(.24, 0, -.51).rotated(Vector3.UP, game.yaw))
	var cam: Camera3D = game.camera
	var dir := -cam.global_basis.z
	var body_ref: Vector3 = game.focus()
	var min_depth := maxf(0.35, maxf((body_ref - cam.global_position).dot(dir), (origin - cam.global_position).dot(dir)) + 0.05)
	var stop: float = e.terrain_hit(cam.global_position, dir, 146.)
	var end := cam.global_position + dir * stop
	var m_vec := end - origin
	if m_vec.length_squared() > 0.04:
		var m_len := m_vec.length()
		var m_hit: float = e.terrain_hit(origin, m_vec / m_len, m_len)
		if m_hit < m_len - 0.18:
			end = origin + (m_vec / m_len) * m_hit
			stop = minf(stop, cam.global_position.distance_to(end))
	var ray_start := cam.global_position + dir * minf(min_depth, maxf(0.0, stop - 0.05))
	var ray_stop := maxf(0.1, stop - minf(min_depth, maxf(0.0, stop - 0.05)))
	var locks: Array[Foe] = []
	var headshots := {}
	var best := INF
	for foe_v in e.foes:
		var foe: Foe = foe_v as Foe
		if not foe:
			continue
		var ray: Vector3 = foe.center() - cam.global_position
		var depth: float = ray.dot(dir)
		if depth < min_depth or depth > stop + 1.:
			continue
		var offset: float = (ray - dir * depth).length()
		var h_ray: Vector3 = foe.head_pos() - cam.global_position
		var h_depth: float = h_ray.dot(dir)
		var h_off: float = (h_ray - dir * h_depth).length()
		var is_hs: bool = id in [3, 4, 5, 6] and h_depth > 0.3 and h_off <= (0.36 * foe.scale.y + h_depth * 0.012)
		var radius: float = .84 * foe.scale.y + depth * (.025 if game.aim else .059)
		if id == 4:
			radius = .78 * foe.scale.y + depth * 0.145
		if not is_hs and offset > radius:
			continue
		if not e.unobstructed(origin, foe.center()):
			continue
		var rank: float = offset / maxf(depth, 1.) + depth * .00081
		if id == 4 and depth < 22.:
			locks.append(foe)
			if is_hs and depth < 14.:
				headshots[foe] = true
		elif id == 5:
			if locks.size() < (4 if tier2 else 2):
				locks.append(foe)
				if is_hs:
					headshots[foe] = true
				if depth > origin.distance_to(end) or locks.size() == 1:
					end = foe.head_pos() if is_hs else foe.center()
		elif id != 4 and rank < best:
			best = rank
			locks.assign([foe])
			headshots.clear()
			if is_hs:
				headshots[foe] = true
			end = foe.head_pos() if is_hs else foe.center()
	hero.kick_recoil([0., 0.35, 0., 0.24, 0.72, 0.95, 0.32, 0.][id])
	if id in [3, 4, 5]:
		game.kick_camera_recoil([0., 0., 0., 0.012, 0.036, 0.048][id])
	if id == Avatar.ORBIT:
		game.shake = maxf(game.shake, 0.035)
		fx.muzzle_flash(origin, dir, col, 0.38)
		if locks.is_empty():
			if game.wanted and not world.arena.visible and not game.party.active and not in_royale:
				var hr_o: Dictionary = game.wanted.hit_heli_ray(ray_start, dir, ray_stop, power)
				if bool(hr_o.get("hit", false)) and e.unobstructed(origin, Vector3(hr_o.pos)):
					end = Vector3(hr_o.pos)
				else:
					var cr_o: Dictionary = game.wanted.hit_cruiser_ray(ray_start, dir, ray_stop, power)
					if bool(cr_o.get("hit", false)) and e.unobstructed(origin, Vector3(cr_o.pos)):
						end = Vector3(cr_o.pos)
			if game.chemistry and not world.arena.visible and not game.party.active and not in_royale:
				var ch_o: Dictionary = game.chemistry.hit_ray(ray_start, dir, ray_stop, id)
				if bool(ch_o.get("hit", false)) and e.unobstructed(origin, Vector3(ch_o.pos)):
					end = Vector3(ch_o.pos)
			if game.shrines and not world.arena.visible and not game.party.active and not in_royale:
				var sh_o: Dictionary = game.shrines.hit_ray(ray_start, dir, ray_stop, false)
				if bool(sh_o.get("hit", false)) and e.unobstructed(origin, Vector3(sh_o.pos)):
					end = Vector3(sh_o.pos)
			fx.trace(origin, end, col, .055)
		else:
			var o_hs: bool = headshots.get(locks[0], false)
			star_chain(e, locks[0], origin, power * (1.65 if o_hs else 1.0), "ff4e42" if o_hs else ("ffe278" if tier2 else col), 5 if tier2 else 3)
		return
	game.shake = maxf(game.shake, [0., .05, 0., .042, .119, .16][id])
	if id == 1:
		var speed: float = 42. + e.charge * 63.
		var flight := origin.distance_to(end) / speed
		var velocity := origin.direction_to(end) * speed + Vector3.UP * flight * 3.6
		var full_draw: bool = e.charge >= 0.72
		var is_fire: bool = e.arrow_fire
		var is_volt: bool = (not is_fire) and (e.arrow_volt or (world.is_raining() and full_draw))
		var arrow_col := "ff7a28" if is_fire else ("64f8ff" if is_volt else ("ffe278" if full_draw else col))
		fx.muzzle_flash(origin, velocity.normalized(), arrow_col, 0.38 + e.charge * 0.32)
		if is_fire:
			fx.burst_dir(origin, velocity.normalized(), "ff8c32", 10, 1.1, 0.75)
		if full_draw:
			fx.pulse(origin, arrow_col, 2.9, velocity.normalized())
			game.fov_punch = minf(game.fov_punch, -2.2)
			sound.play("orb", -10., 1.45)
		e.shoot(origin, velocity, true, power * (1. + e.charge * 1.85), arrow_col, false, full_draw, is_fire, is_volt)
		if tier2:
			for ang in [-0.075, 0.075]:
				var v_side := velocity.rotated(Vector3.UP, ang)
				e.shoot(origin, v_side, true, power * (0.58 + e.charge * 0.95), arrow_col, false, full_draw, is_fire, is_volt)
		e.charge = 0.
		return
	var hero_vel3 := Vector3(game.velocity.x, 0., game.velocity.y)
	var right_dir := cam.global_basis.x
	if id in [3, 4, 5]:
		var breech_p: Vector3 = hero.breech_global() if hero.has_method("breech_global") else origin
		fx.eject_casing(breech_p, right_dir, hero_vel3, id - 3)
		if world.life and not world.arena.visible and not in_royale:
			world.life.disturb(origin, 54.0 if id >= 4 else 44.0, "gun", fx, sound)
	if id == 4:
		var pel_cnt := 9 if tier2 else 8
		var pel_col := "ff8432" if tier2 else col
		var shot_dir := (end - origin).normalized() if origin.distance_squared_to(end) > 0.25 else dir
		fx.muzzle_flash(origin, shot_dir, pel_col, 0.78 if tier2 else 0.68)
		for j in pel_cnt:
			var angle := TAU * j / float(pel_cnt)
			var spread := 0.118 if tier2 else 0.148
			var ray := (shot_dir + spread * (cos(angle) * cam.global_basis.x + sin(angle) * cam.global_basis.y)).normalized()
			var p_hit: float = e.terrain_hit(origin, ray, 25.)
			var p_end := origin + ray * p_hit
			fx.trace(origin, p_end, pel_col, .054 if tier2 else .048)
			if p_hit < 24.5 and j % 2 == 0:
				var psurf: int = world.surface_kind(Vector2(p_end.x, p_end.z), p_end.y)
				fx.bullet_impact(p_end, world.slope(Vector2(p_end.x, p_end.z)) if psurf != 4 else Vector3.UP, psurf, sound if j == 0 else null)
				if world.life and not world.arena.visible and not in_royale:
					world.life.disturb(p_end, 4.0, "gun", fx, sound)
					world.life.shake_trees(p_end, 6.5, fx, sound)
	elif id == 5:
		fx.muzzle_flash(origin, dir, col, 0.76)
		game.fov_punch = minf(game.fov_punch, -2.6)
	else:
		fx.muzzle_flash(origin, dir, col, 0.34)
	for foe in locks:
		if id == 4:
			fx.trace(origin, foe.center(), "ff8432" if tier2 else col, .072)
		var hs: bool = headshots.get(foe, false)
		var dist_f := origin.distance_to(foe.center())
		var falloff := lerpf(1.0, 0.35, clampf((dist_f - 6.0) / 16.0, 0.0, 1.0)) if id == 4 else 1.0
		e.damage(foe, power * falloff * (1.8 if hs else 1.0), "ff4e42" if hs else ("ff8432" if (id == 4 and tier2) else col), Vector3.INF, id, "", hs, false)
		if id == 4 and tier2 and is_instance_valid(foe) and game.chemistry and not world.arena.visible and not in_royale:
			fx.burst_dir(foe.center(), Vector3.UP, "ff7828", 12, 1.1, 0.8)
			game.chemistry.ignite(foe.position + Vector3.UP * 0.1, 2.8, false, false)
		if id == 5 and tier2 and hs and is_instance_valid(foe):
			var hpos := foe.head_pos()
			fx.pulse(hpos, "72f6ff", 6.2)
			for o_foe: Foe in e.foes.duplicate():
				if o_foe != foe and is_instance_valid(o_foe) and o_foe.hp > 0.0 and o_foe.center().distance_to(hpos) < 6.2 and e.unobstructed(hpos, o_foe.center()):
					e.damage(o_foe, power * 0.55, "72f6ff", Vector3.INF, -9)
	var hit_wanted := false
	if locks.is_empty() and game.wanted and not world.arena.visible and not game.party.active and not game.duo.active and not in_royale:
		var w_stop := minf(ray_stop, 24.0) if id == 4 else ray_stop
		var hr: Dictionary = game.wanted.hit_heli_ray(ray_start, dir, w_stop, power * (1.35 if id == 5 else 1.0))
		if bool(hr.get("hit", false)) and e.unobstructed(origin, Vector3(hr.pos)):
			end = Vector3(hr.pos)
			hit_wanted = true
		else:
			var cr_w: Dictionary = game.wanted.hit_cruiser_ray(ray_start, dir, w_stop, power * (1.25 if id == 5 else 1.0))
			if bool(cr_w.get("hit", false)) and e.unobstructed(origin, Vector3(cr_w.pos)):
				end = Vector3(cr_w.pos)
				hit_wanted = true
	var env_stop := minf(ray_stop, 22.0) if id == 4 else ray_stop
	if locks.is_empty() and not hit_wanted:
		var living_ranged := false
		if not world.arena.visible and not game.party.active and not game.duo.active and not (game.royale and game.royale.active):
			if game.shrines:
				var shr_r: Dictionary = game.shrines.hit_ray(ray_start, dir, env_stop, id in [4, 5])
				if bool(shr_r.get("hit", false)) and e.unobstructed(origin, Vector3(shr_r.pos)):
					end = Vector3(shr_r.pos)
					living_ranged = true
					e.hit_mark = 0.24
			if not living_ranged and game.chemistry:
				var chem_r: Dictionary = game.chemistry.hit_ray(ray_start, dir, env_stop, id)
				if bool(chem_r.get("hit", false)) and e.unobstructed(origin, Vector3(chem_r.pos)):
					end = Vector3(chem_r.pos)
					living_ranged = true
					e.hit_mark = 0.22
			if not living_ranged and world.ecology:
				var st_r: Dictionary = world.ecology.hunt_stag_ray(ray_start, dir, env_stop)
				if bool(st_r.get("hit", false)) and e.unobstructed(origin, Vector3(st_r.pos)):
					end = Vector3(st_r.pos)
					living_ranged = true
					e.hit_mark = 0.24
					fx.burst(end, "ff7858", 18, 1.3)
					sound.play("orb", -10.0, 1.24)
					if game.survival:
						game.survival.bag["meat"] = int(game.survival.bag.get("meat", 0)) + 1
						game.save()
					game.stunt_toast = "狩猎成功 · 获得「鲜嫩鹿肉」×1（营火烹饪可做极品炭烤鹿排！）"
					game.stunt_toast_time = 3.0
					game.stunt_toast_col = Color("ff8e68")
			if not living_ranged and world.life:
				var cr: Dictionary = world.life.hit_citizens_ray(ray_start, dir, env_stop, power, fx, sound)
				if bool(cr.get("hit", false)) and e.unobstructed(origin, Vector3(cr.pos)):
					end = Vector3(cr.pos)
					living_ranged = true
					e.hit_mark = 0.20
					if game.wanted:
						game.wanted.report_crime("assault", end, 1)
			if not living_ranged and world.story:
				var sr: Dictionary = world.story.strike_story_npcs(ray_start, dir, env_stop, true, fx, sound)
				if bool(sr.get("hit", false)) and e.unobstructed(origin, Vector3(sr.pos)):
					end = Vector3(sr.pos)
					living_ranged = true
					e.hit_mark = 0.24
				else:
					var tc: Dictionary = world.story.strike_traffic_cars(ray_start, dir, env_stop, true, fx, sound)
					if bool(tc.get("hit", false)) and e.unobstructed(origin, Vector3(tc.pos)):
						end = Vector3(tc.pos)
						living_ranged = true
			if not living_ranged and world.ecology:
				var er: Dictionary = world.ecology.strike_camp_npcs(ray_start, dir, env_stop, true, fx, sound)
				if bool(er.get("hit", false)) and e.unobstructed(origin, Vector3(er.pos)):
					end = Vector3(er.pos)
					living_ranged = true
					e.hit_mark = 0.24
					game.notify("%s 风障弹开了来袭光束！" % String(er.title), 2.2)
		if not living_ranged and env_stop < 146.:
			var esurf: int = world.surface_kind(Vector2(end.x, end.z), end.y)
			fx.bullet_impact(end, world.slope(Vector2(end.x, end.z)) if esurf != 4 else Vector3.UP, esurf, sound)
			if world.life and not world.arena.visible and not in_royale:
				world.life.disturb(end, 4.0, "gun", fx, sound)
				world.life.shake_trees(end, 7.0, fx, sound)
	if id == 5:
		fx.rail_beam(origin, end, col)
		fx.pulse(end, col, 5.2, dir)
	elif id != 4:
		fx.trace(origin, end, "ffe278" if (id == 3 and tier2) else col, .062 if (id == 3 and tier2) else .044)
