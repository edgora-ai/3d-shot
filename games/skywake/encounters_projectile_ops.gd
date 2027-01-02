extends RefCounted
## Layer 3 Skywake Combat Plunge-Slam & Projectile Physics/Hit Resolver.
## Extracted from encounters.gd to enforce the <= 1,200 LOC module ceiling with zero API change.

const Foe = preload("res://games/skywake/sentinel.gd")
const Terrain = preload("res://games/skywake/terrain.gd")


static func plunge_impact(e, at: Vector3, drop_m: float) -> void:
	var game = e.game
	var world = e.world
	var fx = e.fx
	var sound = e.sound
	var radius := 8.5
	var dmg := clampf(56.0 + drop_m * 1.45, 56.0, 118.0)
	fx.pulse(at + Vector3.UP * 0.24, "6ef8ff", radius * 1.85, Vector3.UP)
	fx.pulse(at + Vector3.UP * 0.55, "ffe278", radius * 1.25, Vector3.UP)
	fx.burst_dir(at + Vector3.UP * 0.28, Vector3.UP, "ffe278", 28, 1.65, 1.25)
	fx.burst_dir(at + Vector3.UP * 0.35, Vector3.UP, "6ef8ff", 18, 1.40, 1.10)
	game.shake = maxf(game.shake, 0.22)
	game.fov_punch = minf(game.fov_punch, -4.4)
	game.freeze = maxf(game.freeze, 0.044)
	sound.play("gong", -7.0, 0.78)
	sound.play("break", -9.0, 0.72)
	game.stunt_toast = "苍穹坠击 · 冲击波 %.0fm!!" % drop_m
	game.stunt_toast_time = 2.0
	game.stunt_toast_col = Color("ffe278")
	if world.life and not world.arena.visible:
		world.life.disturb(at, 26.0, "blast", fx, sound)
		world.life.knockdown_in_radius(at, 6.5, fx, sound)
		world.life.hit_props_with_mover(at, Vector3(0.0, 6.0, 0.0), 5.5, fx, sound)
		world.life.shake_trees(at, 14.0, fx, sound)
	if game.chemistry and not world.arena.visible:
		if game.chemistry.has_method("hit_radial"):
			game.chemistry.hit_radial(at, 8.5, 0)
		else:
			game.chemistry.hit_melee(at, Vector3.FORWARD, 8.5, 0)
	for foe: Foe in e.foes.duplicate():
		if foe.hp <= 0.0:
			continue
		if foe.center().distance_to(at) <= radius and e.unobstructed(at + Vector3.UP * 0.8, foe.center()):
			foe.poise = maxf(0.0, foe.poise - 55.0)
			e.damage(foe, dmg, "ffe278", Vector3.INF, 0)


static func shoot(e, at: Vector3, velocity: Vector3, friendly: bool, power: float, col: String, bot := false, pierce := false, is_fire := false, is_volt := false, is_bomb := false) -> void:
	var sz := Vector3.ONE * (.56 if is_bomb else .46) if bot else Vector3(.18 if pierce else .16, .18 if pierce else .16, 1.15 if pierce else .91)
	var node: Node3D = e.fx.art.piece(e.fx, "orb" if bot else "gem", at, sz, col, 4.8 if (pierce or is_fire or is_volt or is_bomb) else 3.4)
	if not bot:
		node.look_at(at + velocity)
	e.projectiles.append({"node": node, "vel": velocity, "friendly": friendly, "damage": power, "age": 0., "color": col, "bot": bot, "pierce": pierce, "fire": is_fire, "volt": is_volt, "bomb": is_bomb, "hits": []})


static func update_shots(e, dt: float) -> void:
	var game = e.game
	var world = e.world
	var fx = e.fx
	var sound = e.sound
	for i in range(e.projectiles.size() - 1, -1, -1):
		var p: Dictionary = e.projectiles[i]
		var node: Node3D = p.node
		var step_dt: float = dt * (0.18 if (not p.friendly and game.bullet_time > 0.) else 1.0)
		p.age += step_dt
		var previous := node.position
		var is_bomb: bool = bool(p.get("bomb", false))
		if is_bomb:
			p.vel.y -= 16.0 * step_dt
		elif not p.bot:
			p.vel.y -= 7.2 * step_dt
		if previous.y < Terrain.SEA:
			p.vel *= exp(-step_dt * 6.5)
		node.position += p.vel * step_dt
		var pos := node.position
		var flat := Vector2(pos.x, pos.z)
		if previous.y >= Terrain.SEA and pos.y < Terrain.SEA and world.height(flat) < Terrain.SEA - 0.15:
			fx.bullet_impact(Vector3(pos.x, Terrain.SEA, pos.z), Vector3.UP, 4, sound)
		var seg_d := previous.distance_to(pos)
		var seg_dir := (pos - previous) / seg_d if seg_d > 0.001 else Vector3.FORWARD
		var hit_d := seg_d
		var blocked_seg := false
		if seg_d > 0.04:
			hit_d = e.terrain_hit(previous, seg_dir, seg_d, false)
			if hit_d < seg_d - 0.02:
				blocked_seg = true
		var eff_len := hit_d if blocked_seg else seg_d
		var eff_pos := previous + seg_dir * eff_len
		var hit_entity := false
		var in_royale: bool = game.royale != null and game.royale.active
		if p.friendly and not p.bot and game.chemistry and not world.arena.visible and not in_royale and eff_len > 0.04:
			if game.shrines:
				var sh_arr: Dictionary = game.shrines.hit_ray(previous, seg_dir, eff_len, bool(p.get("fire", false)))
				if bool(sh_arr.get("hit", false)):
					hit_entity = true
					eff_pos = Vector3(sh_arr.pos)
			if not hit_entity and world.ecology:
				var sg_arr: Dictionary = world.ecology.hunt_stag_ray(previous, seg_dir, eff_len)
				if bool(sg_arr.get("hit", false)):
					hit_entity = true
					eff_pos = Vector3(sg_arr.pos)
					fx.burst(eff_pos, "ff7858", 18, 1.3)
					sound.play("orb", -10.0, 1.24)
					if game.survival:
						game.survival.bag["meat"] = int(game.survival.bag.get("meat", 0)) + 1
						game.save()
					game.stunt_toast = "弓箭狩猎成功 · 获得「鲜嫩鹿肉」×1!"
					game.stunt_toast_time = 3.0
					game.stunt_toast_col = Color("ff8e68")
			if not hit_entity:
				var cr_arr: Dictionary = game.chemistry.hit_ray(previous, seg_dir, eff_len, 5 if bool(p.get("pierce", false)) else 1)
				if bool(cr_arr.get("hit", false)):
					hit_entity = true
					eff_pos = Vector3(cr_arr.pos)
			if not hit_entity and game.wanted:
				var hr_arr: Dictionary = game.wanted.hit_heli_ray(previous, seg_dir, eff_len, float(p.damage))
				if bool(hr_arr.get("hit", false)):
					hit_entity = true
					eff_pos = Vector3(hr_arr.pos)
				else:
					var pc_arr: Dictionary = game.wanted.hit_cruiser_ray(previous, seg_dir, eff_len, float(p.damage))
					if bool(pc_arr.get("hit", false)):
						hit_entity = true
						eff_pos = Vector3(pc_arr.pos)
		if not p.bot:
			fx.trace(previous, eff_pos, p.color, .068 if bool(p.get("fire", false)) else .062)
			if bool(p.get("fire", false)) and Engine.get_physics_frames() % 2 == 0:
				fx.burst(eff_pos, "ff8c32", 2, 0.72)
		if not hit_entity:
			var targets: Array = e.foes if p.friendly else e.allies
			var hit_list: Array = p.get("hits", [])
			var can_pierce: bool = bool(p.get("pierce", false))
			for foe in targets:
				if foe in hit_list:
					continue
				var h_close := Geometry3D.get_closest_point_to_segment(foe.head_pos(), previous, eff_pos)
				var arrow_hs: bool = p.friendly and not p.bot and h_close.distance_to(foe.head_pos()) < 0.44 * foe.scale.y
				var close := Geometry3D.get_closest_point_to_segment(foe.center(), previous, eff_pos)
				if arrow_hs or close.distance_to(foe.center()) < .81 * foe.scale.y:
					hit_list.append(foe)
					if can_pierce:
						fx.pulse(foe.center(), "ffe278", 3.2, p.vel.normalized())
						foe.poise = maxf(0.0, foe.poise - 35.0)
					var arr_dmg: float = float(p.damage) * (1.85 if arrow_hs else 1.0)
					e.damage(foe, arr_dmg, "ff4e42" if arrow_hs else p.color, previous if p.bot else Vector3.INF, 1, "", arrow_hs, false)
					if not can_pierce or hit_list.size() >= 2:
						hit_entity = true
						eff_pos = close
						break
		if not hit_entity and p.friendly and not world.arena.visible and not game.party.active and not game.duo.active and not in_royale:
			if world.life and world.life.hit_citizens_segment(previous, eff_pos, 0.72, p.vel, p.damage, fx, sound):
				e.hit_mark = 0.20
				if game.wanted:
					game.wanted.report_crime("assault", eff_pos, 1)
				hit_entity = true
			elif world.story and eff_len > 0.04:
				var sp: Dictionary = world.story.strike_story_npcs(previous, seg_dir, eff_len, true, fx, sound)
				if bool(sp.get("hit", false)):
					e.hit_mark = 0.24
					hit_entity = true
					eff_pos = Vector3(sp.pos)
			if not hit_entity and world.ecology and eff_len > 0.04:
				var ep: Dictionary = world.ecology.strike_camp_npcs(previous, seg_dir, eff_len, true, fx, sound)
				if bool(ep.get("hit", false)):
					e.hit_mark = 0.24
					hit_entity = true
					eff_pos = Vector3(ep.pos)
		var p_hit_r := 0.44 if game.prone else (0.68 if game.crouching else 0.86)
		if not hit_entity and not p.friendly and Geometry3D.get_closest_point_to_segment(game.focus(), previous, eff_pos).distance_to(game.focus()) < p_hit_r:
			game.hurt(p.damage, -Vector2(p.vel.x, p.vel.z))
			hit_entity = true
		var done: bool = hit_entity or p.age > 3.2 or blocked_seg or pos.y < world.height(flat) or pos.y < Terrain.SEA - 1.65 or p.vel.length() < 2.2 or world.blocked(flat, pos.y, .04)
		pos = eff_pos
		if done:
			if is_bomb:
				fx.pulse(pos, "ff5a28", 8.6, Vector3.UP)
				fx.burst_dir(pos + Vector3.UP * 0.25, Vector3.UP, "ff8234", 24, 1.55, 1.15)
				sound.play_3d("blast", pos, -6.5, 0.92, 145.0)
				if not p.friendly and pos.distance_to(game.focus()) < 4.2 and e.unobstructed(pos + Vector3.UP * 0.55, game.focus()):
					game.hurt(p.damage, Vector2(pos.x - game.pos.x, pos.z - game.pos.y))
				var b_targets: Array = e.foes if p.friendly else e.allies
				for bf: Foe in b_targets.duplicate():
					if bf.hp > 0.0 and pos.distance_to(bf.center()) < 4.4 and e.unobstructed(pos + Vector3.UP * 0.55, bf.center()):
						e.damage(bf, p.damage, "ff6832", pos, -1)
				if game.chemistry and not world.arena.visible:
					game.chemistry.ignite(pos, 3.2, p.friendly)
			elif p.friendly and not p.bot and game.chemistry and not world.arena.visible:
				if bool(p.get("fire", false)):
					game.chemistry.ignite(pos, 3.8, true)
					fx.burst(pos, "ff7a28", 16, 1.35)
				elif bool(p.get("volt", false)):
					game.chemistry.conduct_shock(pos, 46.0, 4)
			if p.age <= 3.15:
				var bsurf: int = world.surface_kind(flat, pos.y)
				if bsurf == 4:
					fx.bullet_impact(Vector3(pos.x, Terrain.SEA, pos.z), Vector3.UP, 4, sound)
				else:
					fx.burst(pos, p.color, 6, .64)
			else:
				fx.burst(pos, p.color, 6, .64)
			node.queue_free()
			e.projectiles.remove_at(i)
