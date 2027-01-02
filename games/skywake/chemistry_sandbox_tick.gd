extends RefCounted
## Layer 3 Skywake Chemistry Sandbox Physics, Wildfire, Telekinesis/Stasis & Grenade Tick Runner.
## Extracted from chemistry.gd to enforce the <= 1,200 LOC module ceiling with zero API change.

const Terrain = preload("res://games/skywake/terrain.gd")


static func tick(ch, dt: float, eye: Vector3) -> void:
	var game = ch.game
	var world = ch.world
	if not game or not is_instance_valid(world) or game.arena.visible or game.party.active or (game.royale and game.royale.active):
		if ch.grabbed_idx >= 0:
			ch.release_grab(true)
		ch.visible = false
		return
	if ch.grabbed_idx >= 0:
		var bad_grab: bool = game.driving or game.boating or game.climbing or game.swimming or game.riding or game.gliding or game.shield_surfing or game.plunging or game.in_safe_interior()
		if not bad_grab:
			if ch.grabbed_idx >= ch.objects.size():
				bad_grab = true
			else:
				var gobj: Dictionary = ch.objects[ch.grabbed_idx]
				bad_grab = not bool(gobj.alive) or Vector3(gobj.pos).distance_to(eye) > 22.0
		if bad_grab:
			ch.release_grab(true)
	ch.visible = true
	ch.time += dt
	ch._last_reaction_cd = maxf(0.0, ch._last_reaction_cd - dt)
	var in_storm: bool = world.is_raining() if world.has_method("is_raining") else (world.weather == world.Weather.STORM and world.map_id == Terrain.MapId.PACIFIC)

	for oi in ch.objects.size():
		var obj: Dictionary = ch.objects[oi]
		var nd: Node3D = obj.node
		if not is_instance_valid(nd):
			continue
		if not bool(obj.alive):
			obj.respawn_t = maxf(0.0, float(obj.respawn_t) - dt)
			if float(obj.respawn_t) <= 0.0 and (obj.home as Vector3).distance_to(eye) > 55.0:
				obj.alive = true
				obj.pos = obj.home; obj.vel = Vector3.ZERO; obj.rvel = Vector3.ZERO; obj.rot = Vector3.ZERO
				obj.burning = false; obj.fuse_t = 0.0; obj.shock_t = 0.0
				obj.thrown = false; obj.pushed = false
				nd.position = obj.home; nd.rotation = Vector3.ZERO; nd.visible = true
			continue
		if float(obj.fuse_t) > 0.0:
			obj.fuse_t = maxf(0.0, float(obj.fuse_t) - dt)
			if game.fx and Engine.get_physics_frames() % 2 == 0:
				game.fx.burst(Vector3(obj.pos) + Vector3.UP * 1.1, "ff9e38", 3, 0.8)
			if float(obj.fuse_t) <= 0.0:
				ch.detonate_barrel(oi)
				continue
		if float(obj.shock_t) > 0.0:
			obj.shock_t = maxf(0.0, float(obj.shock_t) - dt)
			if game.fx and Engine.get_physics_frames() % 4 == 0:
				game.fx.burst(Vector3(obj.pos) + Vector3.UP * 0.65, "64f8ff", 3, 0.7)
		if oi == ch.stasis_idx:
			var prev_st: float = ch.stasis_t
			ch.stasis_t = maxf(0.0, ch.stasis_t - dt)
			var tick_hz := 7.0 if ch.stasis_t < 1.0 else (3.5 if ch.stasis_t < 2.4 else 1.5)
			if int(floorf(prev_st * tick_hz)) != int(floorf(ch.stasis_t * tick_hz)) and game.sound:
				game.sound.play("click", -12.0, 1.65 if ch.stasis_t < 1.0 else 1.25)
			var spos: Vector3 = Vector3(obj.pos) + Vector3.UP * 0.72
			var pulse_col := "ff3b30" if ch.stasis_t < 1.2 else ("ff9432" if ch.stasis_hits >= 2 else "ffe048")
			if is_instance_valid(ch._stasis_ring):
				ch._stasis_ring.visible = true
				ch._stasis_ring.position = spos
				ch._stasis_ring.rotation = Vector3(sin(ch.time * 4.0) * 0.25, ch.time * 5.2, cos(ch.time * 3.5) * 0.25)
				ch._stasis_ring.material_override = ch.art.paint(pulse_col, 4.6)
			if ch.stasis_hits > 0 and is_instance_valid(ch._stasis_arrow_shaft) and is_instance_valid(ch._stasis_arrow_head):
				var alen := 1.4 + float(ch.stasis_hits) * 0.72
				ch._stasis_arrow_shaft.visible = true
				ch._stasis_arrow_head.visible = true
				ch._stasis_arrow_shaft.scale = Vector3(1.0, 1.0, alen)
				ch._stasis_arrow_shaft.position = spos + ch.stasis_dir * (0.75 + alen * 0.5)
				ch._stasis_arrow_shaft.look_at(ch._stasis_arrow_shaft.position + ch.stasis_dir, Vector3.UP)
				ch._stasis_arrow_head.position = spos + ch.stasis_dir * (0.95 + alen)
				ch._stasis_arrow_head.look_at(ch._stasis_arrow_head.position + ch.stasis_dir, Vector3.UP)
				ch._stasis_arrow_head.rotate_object_local(Vector3.RIGHT, -PI * 0.5)
			else:
				if is_instance_valid(ch._stasis_arrow_shaft):
					ch._stasis_arrow_shaft.visible = false
				if is_instance_valid(ch._stasis_arrow_head):
					ch._stasis_arrow_head.visible = false
			if ch.stasis_t <= 0.0:
				ch._release_stasis()
			continue
		if oi == ch.grabbed_idx:
			var cam_p: Vector3 = game.camera.global_position
			var cam_f: Vector3 = -game.camera.global_basis.z
			var want_p: Vector3 = cam_p + cam_f * float(ch.grab_dist)
			var obj_r: float = float(obj.get("radius", 0.55))
			if game.hero:
				var hp2 := Vector2(game.hero.position.x, game.hero.position.z)
				var wp2 := Vector2(want_p.x, want_p.z)
				var min_clear := obj_r + 1.15
				var hdiff := wp2 - hp2
				if hdiff.length() < min_clear:
					var hdir := hdiff.normalized() if hdiff.length_squared() > 0.001 else Vector2(cam_f.x, cam_f.z).normalized()
					wp2 = hp2 + hdir * min_clear
					want_p.x = wp2.x
					want_p.z = wp2.y
			var min_y: float = ch._support_y(Vector2(want_p.x, want_p.z), want_p.y + 0.8) + 0.35
			var max_y: float = ch._ceiling_y(Vector2(want_p.x, want_p.z), want_p.y) - obj_r - 0.15
			want_p.y = clampf(want_p.y, min_y, maxf(min_y, max_y))
			var cur_p: Vector3 = obj.pos
			var target_p := cur_p.lerp(want_p, 1.0 - exp(-dt * 12.0))
			var next_p := cur_p
			var g_steps := clampi(ceili(cur_p.distance_to(target_p) / 0.25), 1, 10)
			for _gi in g_steps:
				var step_t := next_p.lerp(target_p, 1.0 / float(g_steps - _gi))
				if not ch._prop_blocked(Vector2(step_t.x, step_t.z), step_t.y, obj_r):
					next_p = step_t
				else:
					var sx := Vector3(step_t.x, step_t.y, next_p.z)
					var sz := Vector3(next_p.x, step_t.y, step_t.z)
					if not ch._prop_blocked(Vector2(sx.x, sx.z), sx.y, obj_r):
						next_p = sx
					elif not ch._prop_blocked(Vector2(sz.x, sz.z), sz.y, obj_r):
						next_p = sz
					else:
						break
			obj.vel = (next_p - cur_p) / maxf(0.001, dt)
			obj.pos = next_p
			var rot_h := Vector3(sin(ch.time * 2.2) * 0.10, float(obj.rot.y) + dt * 1.15, cos(ch.time * 2.0) * 0.10)
			obj.rot = rot_h
			nd.position = next_p
			nd.rotation = rot_h
			if is_instance_valid(ch._grab_ring):
				ch._grab_ring.visible = true
				ch._grab_ring.position = next_p + Vector3.UP * 0.62
				ch._grab_ring.rotation = Vector3(sin(ch.time * 2.4) * 0.35, ch.time * 2.6, cos(ch.time * 2.1) * 0.25)
			if is_instance_valid(ch._grab_ring_2):
				ch._grab_ring_2.visible = true
				ch._grab_ring_2.position = next_p + Vector3.UP * 0.62
				ch._grab_ring_2.rotation = Vector3(cos(ch.time * 2.1) * 0.45, -ch.time * 3.1, sin(ch.time * 2.5) * 0.32)
			if game.fx and game.hero and Engine.get_physics_frames() % 2 == 0:
				var hand_w: Vector3 = game.hero.global_position + Vector3.UP * 1.32 + game.hero.global_basis * Vector3(-0.35, 0.0, -0.52)
				game.fx.trace(hand_w, next_p + Vector3.UP * 0.62, "5ef8ff", 0.068)
			if not ch.circuit_puzzle.is_empty() and not bool(ch.circuit_puzzle.solved) and oi == int(ch.circuit_puzzle.cube_idx):
				var cpos_g := next_p + Vector3.UP * 0.65
				if cpos_g.distance_to(ch.circuit_puzzle.pylon_a) <= 6.2 and cpos_g.distance_to(ch.circuit_puzzle.pylon_b) <= 6.2:
					ch.conduct_shock(cpos_g, 40.0, 3)
			continue
		var vel: Vector3 = obj.vel
		var pos: Vector3 = obj.pos
		var fy: float = ch._support_y(Vector2(pos.x, pos.z), pos.y + 0.55)
		var is_boulder := String(obj.kind) == "boulder"
		if is_boulder and not bool(obj.get("thrown", false)) and (bool(obj.get("pushed", false)) or vel.length_squared() > 0.35):
			var grounded_b := pos.y <= fy + 0.16
			var sn: Vector3 = world.slope(Vector2(pos.x, pos.z))
			var slope_acc := Vector3(sn.x, 0.0, sn.z) * 32.0
			if grounded_b:
				vel += slope_acc * dt
				vel.x *= (1.0 - dt * 0.45)
				vel.z *= (1.0 - dt * 0.45)
				vel.y = maxf(0.0, vel.y)
			else:
				vel.y -= 20.5 * dt
			var horiz_v := Vector2(vel.x, vel.z)
			if horiz_v.length() > 24.0:
				horiz_v = horiz_v.normalized() * 24.0
				vel.x = horiz_v.x
				vel.z = horiz_v.y
			var b_xz: Vector2 = world.slide(Vector2(pos.x, pos.z), Vector2(vel.x, vel.z) * dt, pos.y + 0.55, float(obj.radius))
			if game and game.interiors and game.interiors.visible:
				b_xz = game.interiors.slide_player(b_xz, pos.y + 0.55, float(obj.radius))
			if world.story and world.story.visible:
				var bs_r: Dictionary = world.story.resolve_prop_collision(b_xz, pos.y + 0.55, float(obj.radius))
				if bool(bs_r.get("hit", false)):
					b_xz = Vector2(bs_r.pos)
			if game and game.metropolis and game.metropolis.visible:
				b_xz = game.metropolis.slide_body(b_xz, pos.y + 0.55, float(obj.radius))
			var b_hit_wall := b_xz.distance_to(Vector2(pos.x + vel.x * dt, pos.z + vel.z * dt)) > 0.04
			if b_hit_wall:
				vel.x *= -0.35
				vel.z *= -0.35
			pos = Vector3(b_xz.x, pos.y + vel.y * dt, b_xz.y)
			fy = ch._support_y(b_xz, pos.y + 0.55)
			if pos.y <= fy:
				pos.y = fy
			if pos.y <= Terrain.SEA - 0.35:
				vel *= (1.0 - minf(1.0, dt * 6.5))
				if vel.length() < 0.8:
					vel = Vector3.ZERO
					obj.pushed = false
			var rot_b: Vector3 = obj.rot + Vector3(vel.z, 0.0, -vel.x) * (dt / 1.05)
			var bspd := Vector2(vel.x, vel.z).length()
			if bspd > 3.2:
				var bmid := pos + Vector3.UP * 0.9
				if game.fx and Engine.get_physics_frames() % 3 == 0:
					game.fx.burst_dir(pos + Vector3.UP * 0.25, Vector3.UP, "d2c0a4", 4, 0.95, 0.72)
				if game.duel:
					for foe in game.duel.foes.duplicate():
						if not is_instance_valid(foe) or foe.hp <= 0.0:
							continue
						if foe.center().distance_to(bmid) <= 2.35 and foe.flash <= 0.0:
							foe.poise = 0.0
							game.duel.damage(foe, 115.0, "ffe278", Vector3.INF, 0)
							ch._toast_reaction("山崖巨石碾压破防!!  ×115 重击!", Color("ffe278"))
							game.shake = maxf(game.shake, 0.16)
				for oi2 in ch.objects.size():
					if oi2 == oi:
						continue
					var o2: Dictionary = ch.objects[oi2]
					if bool(o2.alive) and (o2.pos as Vector3).distance_to(pos) <= 2.2:
						if String(o2.kind) == "explosive":
							ch.detonate_barrel(oi2)
						elif String(o2.kind) == "wood_crate":
							ch.smash_wood_crate(oi2)
				if world.life:
					var kd_r: int = world.life.knockdown_in_radius(bmid, 2.0, game.fx, game.sound)
					if kd_r > 0 and game.wanted:
						game.wanted.report_crime("assault", bmid, 1)
			elif slope_acc.length() < 3.2:
				vel = Vector3.ZERO
				obj.pushed = false
			obj.pos = pos; obj.vel = vel; obj.rot = rot_b
			nd.position = pos; nd.rotation = rot_b
		elif vel.length_squared() > 0.04 or pos.y > fy + 0.05:
			vel.y -= 20.5 * dt
			var rot: Vector3 = obj.rot + Vector3(obj.rvel) * dt
			var hit_impact := false
			var hit_wall := false
			var sub_n := clampi(ceili((vel * dt).length() / 0.28), 1, 8)
			var sub_dt := dt / float(sub_n)
			for _si in sub_n:
				var sp_prev := pos
				pos += vel * sub_dt
				if bool(obj.get("thrown", false)):
					var mid_t := pos + Vector3.UP * 0.65
					if game.duel:
						for foe in game.duel.foes.duplicate():
							if not is_instance_valid(foe) or foe.hp <= 0.0:
								continue
							if foe.center().distance_to(mid_t) <= float(obj.radius) + 1.45:
								foe.poise = 0.0
								game.duel.damage(foe, 78.0, "64f8ff" if bool(obj.conductive) else "ffe278", Vector3.INF, 0)
								hit_impact = true
								break
					if not hit_impact and game.wanted and not game.wanted.heli.is_empty():
						if (Vector3(game.wanted.heli.pos) + Vector3.UP * 1.45).distance_to(mid_t) <= float(obj.radius) + 3.8:
							game.wanted.damage_heli(95.0, mid_t)
							hit_impact = true
					if not hit_impact and world.life:
						var kd: int = world.life.knockdown_in_radius(mid_t, float(obj.radius) + 1.35, game.fx, game.sound)
						if kd > 0:
							hit_impact = true
							if game.wanted:
								game.wanted.report_crime("assault", mid_t, 1)
				if not hit_impact and ch._prop_blocked(Vector2(pos.x, pos.z), pos.y, float(obj.radius)):
					pos.x = sp_prev.x
					pos.z = sp_prev.z
					vel.x *= -0.35
					vel.z *= -0.35
					hit_wall = true
					if bool(obj.get("thrown", false)):
						hit_impact = true
				var ceil_o: float = ch._ceiling_y(Vector2(pos.x, pos.z), sp_prev.y)
				if ceil_o < INF and vel.y > 0.0 and pos.y + float(obj.radius) > ceil_o:
					pos.y = ceil_o - float(obj.radius)
					vel.y = -absf(vel.y) * 0.40
				fy = ch._support_y(Vector2(pos.x, pos.z), maxf(sp_prev.y, pos.y) + 0.55)
				if pos.y <= fy or hit_impact or hit_wall:
					break
			if pos.y <= fy or hit_impact:
				if pos.y <= fy:
					pos.y = fy
				var was_thrown: bool = bool(obj.get("thrown", false))
				obj.thrown = false
				if was_thrown:
					if String(obj.kind) == "wood_crate":
						obj.pos = pos; nd.position = pos
						ch.smash_wood_crate(oi)
						continue
					elif String(obj.kind) == "boulder":
						obj.pushed = true
					elif bool(obj.explosive):
						obj.pos = pos; nd.position = pos
						ch.detonate_barrel(oi)
						continue
					elif bool(obj.conductive):
						ch.conduct_shock(pos + Vector3.UP * 0.65, 52.0, 4)
					if game.fx:
						game.fx.pulse(pos + Vector3.UP * 0.35, "ffe278", 4.6, Vector3.UP)
						game.fx.burst(pos + Vector3.UP * 0.5, "ffcf64", 14, 1.1)
					if game.sound:
						game.sound.play_3d("break", pos, -9.0, 0.92, 120.0)
				if absf(vel.y) > 1.8 and not hit_impact and not hit_wall:
					vel.y = absf(vel.y) * 0.34
					vel.x *= 0.68
					vel.z *= 0.68
					obj.rvel = Vector3(obj.rvel) * 0.60
				elif not hit_wall:
					vel = Vector3.ZERO
					obj.rvel = Vector3.ZERO
					rot.x = 0.0
					rot.z = 0.0
			obj.pos = pos; obj.vel = vel; obj.rot = rot
			nd.position = pos; nd.rotation = rot
		if not ch.circuit_puzzle.is_empty() and not bool(ch.circuit_puzzle.solved) and oi == int(ch.circuit_puzzle.cube_idx):
			var cpos := Vector3(obj.pos) + Vector3.UP * 0.65
			var ctr_c: Vector3 = Vector3(ch.circuit_puzzle.center)
			if (Vector3(obj.pos).y < Terrain.SEA + 0.1 or Vector3(obj.pos).distance_to(ctr_c) > 35.0) and eye.distance_to(ctr_c) < 45.0:
				obj.pos = obj.home; obj.vel = Vector3.ZERO; obj.rvel = Vector3.ZERO; obj.rot = Vector3.ZERO; obj.thrown = false
				nd.position = obj.home; nd.rotation = Vector3.ZERO
				if game.fx: game.fx.pulse(Vector3(obj.home) + Vector3.UP * 0.6, "5ef8ff", 4.2, Vector3.UP)
				game.notify("导电圣砖已自动归位", 2.2)
			elif cpos.distance_to(ch.circuit_puzzle.pylon_a) <= 6.2 and cpos.distance_to(ch.circuit_puzzle.pylon_b) <= 6.2:
				ch.conduct_shock(cpos, 40.0, 3)

	if in_storm:
		ch._storm_rod_cd -= dt
		if ch._storm_rod_cd <= 0.0:
			ch._storm_rod_cd = 6.5
			for obj in ch.objects:
				if not bool(obj.alive) or not bool(obj.conductive):
					continue
				var op: Vector3 = obj.pos
				if op.distance_to(eye) < 58.0 and op.distance_to(eye) > 6.5:
					if game.fx:
						game.fx.trace(op + Vector3.UP * 85.0, op + Vector3.UP * 0.8, "c8f4ff", 0.32)
						game.fx.pulse(op + Vector3.UP * 0.5, "64f8ff", 9.0)
					if game.sound:
						game.sound.play("thunder", -6.0, 1.08)
					ch.conduct_shock(op + Vector3.UP * 0.65, 58.0, 4)
					break

	for fi in range(ch.fires.size() - 1, -1, -1):
		var f: Dictionary = ch.fires[fi]
		var fn: Node3D = f.node
		f.age = float(f.age) + dt
		var expired := float(f.age) >= float(f.life) or (in_storm and float(f.life) < 500.0)
		if expired:
			if is_instance_valid(fn):
				fn.queue_free()
			ch.fires.remove_at(fi)
			continue
		var fade := 1.0 if float(f.life) > 500.0 else clampf((float(f.life) - float(f.age)) / 2.2, 0.0, 1.0)
		var flick: float = 0.92 + 0.12 * sin(ch.time * 14.0 + float(fi) * 2.1)
		if f.has("cards") and is_instance_valid(f.cards):
			var bsc: Vector3 = f.get("base_scale", Vector3.ONE)
			(f.cards as Node3D).scale = Vector3(bsc.x, bsc.y * flick, bsc.z) * fade
		if f.has("fmat") and f.fmat is ShaderMaterial:
			(f.fmat as ShaderMaterial).set_shader_parameter("intensity", 1.15 * fade)
		if f.has("emat") and f.emat is ShaderMaterial:
			(f.emat as ShaderMaterial).set_shader_parameter("intensity", fade)
		if game.fx and (f.pos as Vector3).distance_squared_to(eye) < 95.0 * 95.0 and Engine.get_physics_frames() % 5 == 0:
			game.fx.burst_dir(Vector3(f.pos) + Vector3.UP * 0.75, Vector3.UP, "ffaa38", 2, 0.85, 0.55)
		if not game.driving and not game.boating and not game.gliding and float(f.life) < 500.0:
			var fp3: Vector3 = f.pos
			if fp3.distance_squared_to(game.hero.position) < 1.32 * 1.32 and game.invulnerable <= 0.0:
				var away2 := Vector2(game.hero.position.x - fp3.x, game.hero.position.z - fp3.z)
				game.hurt(6.0, -away2.normalized() if away2.length_squared() > 0.01 else Vector2.UP)
		if bool(f.can_spread) and ch.fires.size() < ch.MAX_FIRES:
			f.spread_cd = float(f.spread_cd) - dt
			if float(f.spread_cd) <= 0.0:
				f.spread_cd = 3.2
				var ang: float = ch.rng.randf() * TAU
				var sp_xz: Vector2 = Vector2(Vector3(f.pos).x, Vector3(f.pos).z) + Vector2(cos(ang), sin(ang)) * float(ch.rng.randf_range(2.6, 4.2))
				if world.surface_kind(sp_xz, world.height(sp_xz)) == 1:
					ch.ignite(Vector3(sp_xz.x, world.height(sp_xz), sp_xz.y), 2.8, false)

	var near_fires: Array[Dictionary] = []
	for f in ch.fires:
		var d2 := (f.pos as Vector3).distance_squared_to(eye)
		if d2 < 85.0 * 85.0:
			near_fires.append({"d2": d2, "pos": f.pos})
	near_fires.sort_custom(func(a, b): return float(a.d2) < float(b.d2))
	for li in ch._fire_lights.size():
		var fl: OmniLight3D = ch._fire_lights[li]
		if li < near_fires.size():
			fl.visible = true
			fl.position = Vector3(near_fires[li].pos) + Vector3.UP * 1.6
			fl.light_energy = 3.2 + 0.9 * sin(ch.time * 14.0 + float(li) * 1.7)
		else:
			fl.visible = false
			fl.light_energy = 0.0

	if not ch.brazier_puzzle.is_empty() and not bool(ch.brazier_puzzle.solved):
		if is_instance_valid(ch.brazier_puzzle.crystal):
			(ch.brazier_puzzle.crystal as Node3D).rotation.y = ch.time * 1.6
		if is_instance_valid(ch.brazier_puzzle.halo):
			(ch.brazier_puzzle.halo as Node3D).rotation.z = sin(ch.time * 1.8) * 0.25

	var hero_p: Vector3 = (game.car.position if game.driving else game.hero.position) + Vector3.UP * 1.0
	for pi in range(ch.pickups.size() - 1, -1, -1):
		var pk: Dictionary = ch.pickups[pi]
		var pnd: Node3D = pk.node
		pk.age = float(pk.age) + dt
		if not is_instance_valid(pnd) or float(pk.age) > 28.0:
			if is_instance_valid(pnd):
				pnd.queue_free()
			ch.pickups.remove_at(pi)
			continue
		var ppos: Vector3 = pk.pos
		var pvel: Vector3 = pk.vel
		var dist_h := ppos.distance_to(hero_p)
		if dist_h < 6.8 and float(pk.age) > 0.22:
			ppos = ppos.lerp(hero_p, 1.0 - exp(-dt * 11.0))
			pvel = Vector3.ZERO
		else:
			pvel.y -= 16.0 * dt
			ppos += pvel * dt
			var pfy: float = world.height(Vector2(ppos.x, ppos.z)) + 0.42
			if ppos.y < pfy:
				ppos.y = pfy
				pvel = Vector3(pvel.x * 0.65, absf(pvel.y) * 0.35 if absf(pvel.y) > 1.2 else 0.0, pvel.z * 0.65)
		pk.pos = ppos; pk.vel = pvel
		pnd.position = ppos + Vector3.UP * (sin(ch.time * 4.8 + float(pi)) * 0.10)
		pnd.rotation.y += dt * 3.6
		if ppos.distance_to(hero_p) < 1.35:
			if String(pk.kind) == "heal":
				game.hp = minf(game.max_hp(), game.hp + 25.0)
				game.stamina = minf(100.0, game.stamina + 40.0)
				if game.fx:
					game.fx.pulse(hero_p, "5ef2a8", 3.2)
				if game.sound:
					game.sound.play("orb", -11.0, 1.38)
			else:
				game.award_credits(30, "", false)
				if game.fx:
					game.fx.pulse(hero_p, "ffe278", 2.8)
				if game.sound:
					game.sound.play("orb", -12.0, 1.56)
			pnd.queue_free()
			ch.pickups.remove_at(pi)

	for gi in range(ch.active_grenades.size() - 1, -1, -1):
		var gr: Dictionary = ch.active_grenades[gi]
		var gnd: Node3D = gr.node
		gr.fuse = float(gr.fuse) - dt
		var gpos: Vector3 = gr.pos
		var prev_g := gpos
		var gvel: Vector3 = gr.vel
		var in_water := gpos.y < Terrain.SEA - 0.12
		if in_water:
			gvel.y -= 5.8 * dt
			gvel *= exp(-dt * 4.2)
		else:
			gvel.y -= 18.5 * dt
		var gn_steps := clampi(ceili((gvel * dt).length() / 0.28), 1, 8)
		var gn_dt := dt / float(gn_steps)
		for _gs in gn_steps:
			var sp_g := gpos
			gpos += gvel * gn_dt
			if ch._prop_blocked(Vector2(gpos.x, gpos.z), gpos.y, 0.18):
				gpos.x = sp_g.x
				gpos.z = sp_g.z
				gvel.x *= -0.45
				gvel.z *= -0.45
				if game.sound:
					game.sound.play_3d("click", gpos, -13.0, 1.42, 70.0)
			var ceil_g: float = ch._ceiling_y(Vector2(gpos.x, gpos.z), sp_g.y)
			if ceil_g < INF and gvel.y > 0.0 and gpos.y + 0.18 > ceil_g:
				gpos.y = ceil_g - 0.18
				gvel.y = -absf(gvel.y) * 0.42
		var gfy: float = ch._support_y(Vector2(gpos.x, gpos.z), maxf(prev_g.y, gpos.y) + 0.45) + 0.14
		if gpos.y < gfy:
			gpos.y = gfy
			if absf(gvel.y) > 1.8:
				gvel.y = absf(gvel.y) * (0.18 if in_water else 0.42)
				gvel.x *= 0.65
				gvel.z *= 0.65
				if game.sound and not in_water:
					game.sound.play_3d("click", gpos, -12.0, 1.35, 75.0)
			else:
				gvel = Vector3.ZERO
		if prev_g.y >= Terrain.SEA and gpos.y < Terrain.SEA and game.fx:
			game.fx.pulse(Vector3(gpos.x, Terrain.SEA + 0.05, gpos.z), "a6f6ff", 2.4, Vector3.UP)
			if game.sound:
				game.sound.play_3d("splash", gpos, -16.0, 1.25, 60.0)
		gr.pos = gpos; gr.vel = gvel
		if is_instance_valid(gnd):
			gnd.position = gpos
			gnd.rotation += Vector3(6.0, 8.0, 4.0) * dt
		if is_instance_valid(gr.get("led")):
			(gr.led as Node3D).visible = int(floorf(float(gr.fuse) * 14.0)) % 2 == 0
		if float(gr.fuse) <= 0.0:
			if is_instance_valid(gnd):
				gnd.queue_free()
			ch.active_grenades.remove_at(gi)
			ch._detonate_grenade(gpos)

	if game.duel:
		for cc in ch.camp_chests:
			if bool(cc.unlocked) or bool(cc.opened):
				continue
			if is_instance_valid(cc.seal):
				(cc.seal as Node3D).rotation.y += dt * 1.8
			if game.duel.remaining(int(cc.site)) == 0:
				cc.unlocked = true
				if is_instance_valid(cc.seal):
					(cc.seal as Node3D).visible = false
				if is_instance_valid(cc.get("core")):
					(cc.core as Node3D).visible = false
				if game.fx:
					game.fx.pulse(Vector3(cc.pos) + Vector3.UP * 0.7, "ffe278", 8.5, Vector3.UP)
					game.fx.burst(Vector3(cc.pos) + Vector3.UP * 0.8, "ffe278", 22, 1.4)
				if game.sound:
					game.sound.play_3d("upgrade", Vector3(cc.pos), -8.0, 1.24, 140.0)
