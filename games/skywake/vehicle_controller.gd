class_name SkywakeVehicleController
extends RefCounted

## Layer 3 Game Content Module (games/skywake/vehicle_controller.gd)
## Strangler-peeled out of game.gd: owns Supercar calling/boarding/driving/drive-by/rally,
## Speedboat boarding/sailing/forced exit, and Forest Stag taming/mounting/riding.

const Island = preload("res://island.gd")


static func exit_boat_force(g: Node) -> void:
	if not g.boating:
		return
	g.boating = false
	if g.boat:
		g.boat.set_pilot(false)
		g.boat.speed = 0.0
	g.hero.visible = true
	g.shadow.visible = true


static func call_car(g: Node) -> void:
	if g.driving or g.boating or g.racing:
		return
	if g.climbing or g.riding or g.gliding or g.shield_surfing:
		g.notify("请先安全着陆并站稳后再召唤载具", 2.2)
		return
	if g.interiors and not g.interiors.current_interior.is_empty():
		g.notify("室内建筑无法召唤载具，请走到室外空旷处", 2.2)
		return
	if g.royale and g.royale.active and g.royale.car_wrecked:
		g.notify("空投载具已损毁，无法再次召唤", 2.2)
		return
	if g.wanted and g.wanted.stars >= 5 and not g.swimming:
		g.notify("5★ 全城封锁中，无法远程召车！请夺取街头载具突围", 2.6)
		return
	if g.swimming:
		if g.altitude < Island.SEA - 2.0:
			g.notify("请先上浮至海面再召唤苍穹快艇", 2.2)
			return
		if g.boat and not g.arena.visible and not g.party.active:
			g.boat.visible = true
			g.boat.dock(g.world, g.pos + Vector2.UP.rotated(-g.yaw) * 4.8, g.yaw)
			g.fx.pulse(g.boat.position + Vector3.UP * 0.25, "6ef8ff", 7.0, Vector3.UP)
			g.sound.play("splash", -10., 0.92)
			g.notify("苍穹快艇已就位  ·  按 E 登艇启航")
		return
	var keep_taxi: bool = g.missions != null and String(g.missions.active_job) == "taxi"
	var on_deck: bool = g.world.deck_height(g.pos, g.altitude) > -1e5
	if on_deck:
		var deck_p: Vector2 = g.pos + Vector2.UP.rotated(-g.yaw) * 4.2
		var deck_y: float = g.world.deck_height(deck_p, g.altitude + 2.0)
		if deck_y < -1e4 or not g.is_spot_clear(deck_p, deck_y + 0.45, 1.75):
			deck_p = g.pos - Vector2.UP.rotated(-g.yaw) * 4.2
			deck_y = g.world.deck_height(deck_p, g.altitude + 2.0)
		if deck_y > -1e4 and g.is_spot_clear(deck_p, deck_y + 0.45, 1.75):
			g.car.set_chassis("taxi" if keep_taxi else "supercar")
			g.car.park(g.world, deck_p, g.yaw, g.altitude + 2.0)
			g.fx.pulse(g.car.position + Vector3.UP * 0.43, "55ecff", 6.0)
			g.sound.play("orb", -14.0, 0.71)
			g.notify(String(g.car.chassis_label) + " 已就位  ·  按 E 上车")
			return
	var parking: Vector2 = g.safe_spot(g.pos, 2.55, 4.8)
	if not parking.is_finite():
		g.notify("附近没有平坦的停车位置")
		return
	g.car.set_chassis("taxi" if keep_taxi else "supercar")
	g.car.park(g.world, parking, g.yaw)
	g.fx.pulse(g.car.position + Vector3.UP * 0.43, "55ecff", 6.0)
	g.sound.play("orb", -14.0, 0.71)
	g.notify(String(g.car.chassis_label) + " 已就位  ·  按 E 上车")


static func exit_car_to(g: Node, spot: Vector2, floor_y: float) -> void:
	g.driving = false
	g.dispatch_mode_event("stop")
	g.car.set_driver(false)
	if g.world.story:
		g.world.story.clear_ambient_line()
	g.pos = spot
	g.altitude = maxf(floor_y, Island.SEA)
	g.vertical = 0.0
	g.velocity = Vector2.ZERO
	g.grounded = g.altitude <= floor_y + 0.05
	g.swimming = g.altitude < Island.SEA - 0.1
	g.gliding = false
	g.aim = false
	g.fire = false
	g.hero.visible = true
	g.hero.position = Vector3(g.pos.x, g.altitude, g.pos.y)
	g.hero.rotation.y = g.car.yaw
	g.shadow.visible = not g.swimming
	g.shadow.position = Vector3(g.pos.x, floor_y + 0.06, g.pos.y)
	g.yaw = g.car.yaw
	g.camera_step(0.0, true)


static func can_board_target(g: Node, target_p: Vector3) -> bool:
	if absf(target_p.y - g.hero.position.y) > 2.4:
		return false
	var a: Vector3 = g.hero.position + Vector3.UP * 1.1
	var b: Vector3 = target_p + Vector3.UP * 0.9
	if g.interiors and g.interiors.ray_blocked(a, b):
		return false
	if g.duel and not g.duel.unobstructed(a, b):
		return false
	return true


static func enter_car(g: Node) -> void:
	if g.car and g.car.submerged:
		g.notify("车辆已进水熄火，请按 V 重新召车", 2.4)
		return
	if g.car and not can_board_target(g, g.car.position):
		g.notify("车门被墙体或高度差阻隔，请靠近车旁后再上车", 2.0)
		return
	g.reset_locomotion_state()
	g.dispatch_mode_event("enter_vehicle")
	g.driving = true
	g.notice_time = 0.0
	g.queued_dash = Vector2.ZERO
	g.hero.visible = false
	g.car.set_driver(true, g.hero.runner, g.hero.outfit)
	g.shadow.visible = false
	g.gliding = false
	g.swimming = false
	g.fire = false
	g.aim = false
	g.duel.reset_action()
	g.yaw = g.car.yaw
	g.pitch = -0.212
	g.pos = g.car.flat()
	g.altitude = g.car.position.y
	g.velocity = Vector2.ZERO
	g.camera_step(0.0, true)
	g.sound.play("buzz", -12.0, 0.78)


static func board_boat(g: Node) -> void:
	if g.boat and not can_board_target(g, g.boat.position):
		g.notify("与快艇之间有阻隔，请靠近码头或水面后再登艇", 2.0)
		return
	g.reset_locomotion_state()
	g.dispatch_mode_event("enter_vehicle")
	g.boating = true
	g.driving = false
	g.notice_time = 0.0
	if g.world and g.world.story:
		g.world.story.clear_ambient_line()
	g.queued_dash = Vector2.ZERO
	g.hero.visible = false
	g.boat.set_pilot(true, g.hero.runner, g.hero.outfit)
	g.shadow.visible = false
	g.gliding = false
	g.swimming = false
	g.fire = false
	g.aim = false
	g.duel.reset_action()
	g.yaw = g.boat.yaw
	g.pitch = -0.20
	g.pos = g.boat.flat()
	g.altitude = g.boat.position.y
	g.velocity = Vector2.ZERO
	g.camera_step(0.0, true)
	g.sound.play("splash", -10.0, 0.88)


static func rally(g: Node) -> void:
	if g.racing:
		stop_rally(g)
		g.notify("已退出环岛挑战")
		return
	if g.wanted and g.wanted.stars > 0:
		g.notify("警方通缉追捕中无法参加环岛计时赛！", 2.4)
		return
	if (g.missions and not String(g.missions.active_job).is_empty()) or (g.events and (not g.events.street.is_empty() or bool(g.events.city_circuit.get("active", false)))):
		g.notify("已有其他计时任务或街头竞速进行中！", 2.4)
		return
	if not g.driving:
		g.notify("先按 V 召唤跑车，按 E 上车后再按 R 参赛")
		return
	g.car.juice = 100.0
	g.gate = 0
	g.lap_time = 0.0
	g.unstuck_cooldown = 0.0
	g.racing = true
	reset_rally_car(g)
	show_gate(g)
	g.sound.play("gong", -11.0)
	g.notice_time = 0.0


static func reset_rally_car(g: Node) -> void:
	var offset: float = g.gate * g.world.track.get_baked_length() / g.world.gates.size()
	g.pos = g.world.track.sample_baked(offset)
	var tangent: Vector2 = g.world.track.sample_baked(offset + 2.0) - g.pos
	g.yaw = atan2(-tangent.x, -tangent.y)
	g.pitch = -0.203
	g.car.park(g.world, g.pos, g.yaw)
	g.altitude = g.car.position.y
	g.away_time = 0.0
	g.shake = 0.0
	g.camera_step(0.0, true)


static func show_gate(g: Node) -> void:
	g.away_time = 0.0
	var length: float = g.world.track.get_baked_length()
	var spacing: float = length / g.world.gates.size()
	g.race_route.clear()
	for sample in (21 if g.gate == g.world.gates.size() - 1 else 31):
		g.race_route.append(g.world.track.sample_baked((g.gate + sample / 20.0) * spacing))
	g.checkpoint_ring.visible = g.racing
	var p: Vector2 = g.world.gates[g.gate]
	var ahead: Vector2 = g.world.track.sample_baked(fposmod((g.gate + 1) * spacing + 2.0, length))
	var dir: Vector2 = p.direction_to(ahead)
	g.checkpoint_ring.position = g.world.point(p)
	g.checkpoint_ring.rotation.y = atan2(dir.x, dir.y)


static func stop_rally(g: Node) -> void:
	g.racing = false
	g.away_time = 0.0
	g.race_route.clear()
	g.checkpoint_ring.visible = false


static func wrong_way(g: Node) -> bool:
	return g.racing and g.away_time >= 0.65


static func clock_text(seconds: float) -> String:
	var hundredths := roundi(seconds * 100.0)
	var whole := floori(hundredths / 100.0)
	return "%02d:%02d.%02d" % [floori(whole / 60.0), whole % 60, hundredths % 100]


static func fire_driveby(g: Node) -> void:
	if not g.driving or g.racing or g.car.aero_mode or g.arena.visible or g.party.active:
		return
	if g.interiors and not g.interiors.current_interior.is_empty():
		return
	var in_br_db: bool = g.royale != null and g.royale.active
	if not in_br_db and not (g.hero.selected in [1, 3, 4, 5]):
		return
	if in_br_db:
		if float(g.royale.reload_t) > 0.0:
			return
		var br_inv: CoreBRInventory = g.royale.inv
		if br_inv.active_slot not in [1, 2, 3]:
			if not br_inv.primary_1.is_empty(): g.royale.equip_br_slot(1)
			elif not br_inv.sidearm.is_empty(): g.royale.equip_br_slot(3)
			else: return
		var entry_db := br_inv.active_weapon_entry()
		if int(entry_db.get("mag", 0)) <= 0:
			g.royale.start_reload()
			return
		entry_db["mag"] = int(entry_db.get("mag", 0)) - 1
		g.royale._pending_kill_weapon = "车载射击"
	g.driveby_cd = 0.14
	var cam_p: Vector3 = g.camera.global_position
	var cam_d: Vector3 = -g.camera.global_basis.z
	var muzzle: Vector3 = g.car.global_transform * Vector3(-0.72, 1.12, -0.35)
	if not in_br_db and g.wanted and (g.world.in_city(g.pos) or g.wanted.stars > 0):
		g.wanted.report_crime("assault", muzzle, 1)
	var stop: float = g.duel.terrain_hit(cam_p, cam_d, 138.0)
	var end: Vector3 = cam_p + cam_d * stop
	var mv_d: Vector3 = end - muzzle
	if mv_d.length_squared() > 0.04:
		var ml_d: float = mv_d.length()
		var mh_d: float = g.duel.terrain_hit(muzzle, mv_d / ml_d, ml_d)
		if mh_d < ml_d - 0.18:
			end = muzzle + (mv_d / ml_d) * mh_d
			stop = minf(stop, cam_p.distance_to(end))
	var hit_any := false
	var dmg: float = 24.0 if in_br_db else (26.0 * (1.0 + float(g.progress.shards.size()) * 0.015))
	if not in_br_db and g.wanted:
		var hr: Dictionary = g.wanted.hit_heli_ray(cam_p, cam_d, stop, dmg)
		if bool(hr.get("hit", false)):
			end = Vector3(hr.pos)
			hit_any = true
		else:
			var cr_d: Dictionary = g.wanted.hit_cruiser_ray(cam_p, cam_d, stop, dmg * 1.45)
			if bool(cr_d.get("hit", false)):
				end = Vector3(cr_d.pos)
				hit_any = true
	if not hit_any and g.duel:
		var best_foe: Node3D = null
		var best_depth := stop + 0.01
		for foe in g.duel.foes:
			if not is_instance_valid(foe) or foe.hp <= 0.0:
				continue
			var ray: Vector3 = foe.center() - cam_p
			var depth: float = ray.dot(cam_d)
			if depth < 1.0 or depth >= best_depth:
				continue
			if (ray - cam_d * depth).length() <= 1.25 * foe.scale.y:
				best_depth = depth
				best_foe = foe
		if best_foe != null:
			end = best_foe.center()
			g.duel.damage(best_foe, dmg, "ffcf64", Vector3.INF, 3)
			hit_any = true
	if in_br_db:
		g.royale._pending_kill_weapon = ""
	if not hit_any and g.chemistry:
		var ch_r: Dictionary = g.chemistry.hit_ray(cam_p, cam_d, stop, 3)
		if bool(ch_r.get("hit", false)):
			end = Vector3(ch_r.pos)
			hit_any = true
	if not hit_any and stop < 138.0:
		var bsurf: int = g.world.surface_kind(Vector2(end.x, end.z), end.y)
		g.fx.bullet_impact(end, Vector3.UP, bsurf, null)
	g.fx.muzzle_flash(muzzle, cam_d, "ffcf64", 0.42)
	g.fx.trace(muzzle, end, "ffe278", 0.056)
	g.fx.eject_casing(muzzle, g.camera.global_basis.x, -g.car.basis.z * g.car.speed, 0)
	g.sound.play("rapid", -9.5, randf_range(0.95, 1.12))
	g.kick_camera_recoil(0.012)
	g.shake = maxf(g.shake, 0.036)
	if g.world.life:
		g.world.life.disturb(muzzle, 46.0, "gun", g.fx, g.sound)


static func ride(g: Node, dt: float) -> void:
	g.driveby_cd = maxf(0.0, g.driveby_cd - dt)
	if g.aim and g.fire and not g.racing and g.driveby_cd <= 0.0:
		fire_driveby(g)
	var was_air: bool = g.car.airborne
	var prev_air_t: float = g.car.air_time
	var previous: Vector2 = g.car.flat()
	var ext_fl: float = g.extra_floor_at(g.car.flat(), g.car.position.y)
	var crash: float = g.car.drive(dt, g.axis(KEY_S, KEY_W), g.axis(KEY_A, KEY_D), g.space_down(), g.keys.has(KEY_SHIFT), g.world, g.keys.has(KEY_Q), ext_fl, Callable(g, "extra_floor_at"))
	g.car.tick_driver(dt, g.aim and not g.racing and not g.car.aero_mode and g.hero.selected in [1, 3, 4, 5])
	g.pos = g.car.flat()
	g.altitude = g.car.position.y
	if g.car.submerged:
		if g.racing:
			stop_rally(g)
		g.reset_locomotion_state()
		g.hero.visible = true
		g.swimming = true
		g.grounded = false
		g.altitude = maxf(g.world.height(g.pos) + 0.45, Island.SEA - 1.36)
		g.velocity = Vector2(-sin(g.car.yaw), -cos(g.car.yaw)) * 2.5
		g.vertical = 0.0
		g.hero.position = Vector3(g.pos.x, g.altitude, g.pos.y)
		g.hero.swimming = true
		g.hero.swim = 1.0
		g.hero.reset_physics_interpolation()
		g.shadow.visible = false
		g.fx.burst_dir(Vector3(g.pos.x, Island.SEA + 0.12, g.pos.y), Vector3.UP, "d8f6ff", 22, 1.5, 1.2)
		g.fx.pulse(Vector3(g.pos.x, Island.SEA + 0.08, g.pos.y), "8ee8ff", 9.0, Vector3.UP)
		g.sound.play("splash", -6.5, 0.78)
		g.camera_step(0.0, true)
		g.notify("车辆入水熄火！已自动脱离驾驶舱（按 V 召唤快艇）", 3.6)
		return
	g._bump_cd = maxf(0.0, g._bump_cd - dt)
	if g.city_buff_timer > 0.0:
		g.city_buff_timer = maxf(0.0, g.city_buff_timer - dt)
	var fwd_car := Vector2(-sin(g.car.yaw), -cos(g.car.yaw))
	var low_aero: bool = g.car.aero_mode and g.altitude < maxf(g.world.footing(g.pos, 1.5), ext_fl) + 72.0
	if not g.arena.visible and not g.party.active and (not g.car.aero_mode or low_aero):
		if g.world.has_method("slide_trees"):
			var tr_c: Vector2 = g.world.slide_trees(g.pos, g.altitude + 0.4, 1.55)
			if tr_c.distance_squared_to(g.pos) > 0.0004:
				var hn: Vector2 = (tr_c - g.pos).normalized()
				var head_on: float = absf(hn.dot(fwd_car))
				g.pos = tr_c; g.car.position.x = tr_c.x; g.car.position.z = tr_c.y
				if absf(g.car.speed) * head_on > 4.5:
					crash = maxf(crash, absf(g.car.speed) * head_on * 0.72)
				g.car.speed = (-signf(g.car.speed) * minf(3.8, absf(g.car.speed) * 0.24)) if head_on > 0.65 else (g.car.speed * (1.0 - head_on * 0.50))
		if g.world.ecology and g.world.ecology.visible:
			var ec_c: Vector2 = Vector2(g.world.ecology.camp_deck_slide(g.pos, g.altitude + 0.35, 1.55).pos)
			ec_c = Vector2(g.world.ecology.stunt_ramp_slide(ec_c, g.altitude + 0.35, 1.55).pos)
			if ec_c.distance_squared_to(g.pos) > 0.0004:
				var hn: Vector2 = (ec_c - g.pos).normalized()
				var head_on: float = absf(hn.dot(fwd_car))
				g.pos = ec_c; g.car.position.x = ec_c.x; g.car.position.z = ec_c.y
				if absf(g.car.speed) * head_on > 4.5:
					crash = maxf(crash, absf(g.car.speed) * head_on * 0.72)
				g.car.speed = (-signf(g.car.speed) * minf(3.8, absf(g.car.speed) * 0.24)) if head_on > 0.65 else (g.car.speed * (1.0 - head_on * 0.50))
		if g.chemistry and g.chemistry.visible:
			var ch_c: Vector2 = g.chemistry.slide_body(g.pos, g.altitude + 0.35, 1.45)
			if ch_c.distance_squared_to(g.pos) > 0.0004:
				g.pos = ch_c; g.car.position.x = ch_c.x; g.car.position.z = ch_c.y
		if g.interiors:
			var ip_c: Vector2 = g.interiors.slide_player(g.pos, g.altitude + 0.35, 1.55)
			if ip_c.distance_squared_to(g.pos) > 0.0004:
				var hn: Vector2 = (ip_c - g.pos).normalized()
				var head_on: float = absf(hn.dot(fwd_car))
				g.pos = ip_c; g.car.position.x = ip_c.x; g.car.position.z = ip_c.y
				if absf(g.car.speed) * head_on > 4.0:
					crash = maxf(crash, absf(g.car.speed) * head_on * 0.78)
				g.car.speed = (-signf(g.car.speed) * minf(3.8, absf(g.car.speed) * 0.25)) if head_on > 0.65 else (g.car.speed * (1.0 - head_on * 0.55))
		if g.shrines:
			var sh_c: Vector2 = g.shrines.slide_body(g.pos, g.altitude + 0.35, 1.55)
			if sh_c.distance_squared_to(g.pos) > 0.0004:
				var hn: Vector2 = (sh_c - g.pos).normalized()
				var head_on: float = absf(hn.dot(fwd_car))
				g.pos = sh_c; g.car.position.x = sh_c.x; g.car.position.z = sh_c.y
				if absf(g.car.speed) * head_on > 4.0:
					crash = maxf(crash, absf(g.car.speed) * head_on * 0.78)
				g.car.speed = (-signf(g.car.speed) * minf(3.8, absf(g.car.speed) * 0.25)) if head_on > 0.65 else (g.car.speed * (1.0 - head_on * 0.55))
		if g.metropolis:
			var mp_c: Vector2 = g.metropolis.slide_body(g.pos, g.altitude + 0.35, 1.55)
			if mp_c.distance_squared_to(g.pos) > 0.0004:
				var hn: Vector2 = (mp_c - g.pos).normalized()
				var head_on: float = absf(hn.dot(fwd_car))
				g.pos = mp_c; g.car.position.x = mp_c.x; g.car.position.z = mp_c.y
				if absf(g.car.speed) * head_on > 4.0:
					crash = maxf(crash, absf(g.car.speed) * head_on * 0.78)
				g.car.speed = (-signf(g.car.speed) * minf(3.8, absf(g.car.speed) * 0.25)) if head_on > 0.65 else (g.car.speed * (1.0 - head_on * 0.55))
		if g.events and not g.events.street.is_empty():
			var rn: Node3D = g.events.street.get("rival_node", null)
			if is_instance_valid(rn) and rn.visible and absf(g.altitude - rn.position.y) < 2.2:
				var r_hit: Dictionary = g._push_out_local_obb(g.pos, Vector2(rn.position.x, rn.position.z), Vector2(1.05, 2.25), rn.rotation.y, 1.1)
				if bool(r_hit.hit):
					var rp: Vector2 = Vector2(r_hit.pos)
					var hn: Vector2 = (rp - g.pos).normalized()
					var head_on: float = absf(hn.dot(fwd_car))
					g.pos = rp; g.car.position.x = rp.x; g.car.position.z = rp.y
					g.car.speed *= (1.0 - head_on * 0.45)
					if g._bump_cd <= 0.0:
						g._bump_cd = 0.35
						g.fx.burst((g.car.position + rn.position) * 0.5 + Vector3.UP * 0.7, "ffcf64", 12, 1.1)
						g.sound.play("break", -15.0, randf_range(0.95, 1.15))
		if g.world.story:
			var pcol: Dictionary = g.world.story.resolve_prop_collision(g.pos, g.altitude, 1.58)
			if bool(pcol.hit):
				var np: Vector2 = pcol.pos
				var hn: Vector2 = (np - g.pos).normalized()
				var head_on: float = absf(hn.dot(fwd_car))
				g.pos = np; g.car.position.x = np.x; g.car.position.z = np.y
				var hit_spd: float = absf(g.car.speed) * head_on
				if hit_spd > 4.5:
					crash = maxf(crash, hit_spd * 0.82)
				g.car.speed = (-signf(g.car.speed) * minf(4.5, absf(g.car.speed) * 0.26)) if head_on > 0.65 else (g.car.speed * (1.0 - head_on * 0.55))
			var tcol: Dictionary = {"hit": false} if g.racing else g.world.story.resolve_traffic_collision(g.pos, g.altitude, 1.05, true)
			if bool(tcol.hit):
				var tp: Vector2 = tcol.pos
				var hn: Vector2 = (tp - g.pos).normalized()
				var head_on: float = absf(hn.dot(fwd_car))
				g.pos = tp; g.car.position.x = tp.x; g.car.position.z = tp.y
				var hit_spd: float = absf(g.car.speed) * maxf(0.35, head_on)
				if hit_spd > 5.0:
					crash = maxf(crash, hit_spd * 0.85)
				g.car.speed = (-signf(g.car.speed) * minf(5.5, absf(g.car.speed) * 0.30)) if head_on > 0.68 else (g.car.speed * (1.0 - head_on * 0.48))
				if g._bump_cd <= 0.0:
					g._bump_cd = 0.48
					g.shake = maxf(g.shake, clampf(hit_spd * 0.012, 0.08, 0.28))
					g.fx.burst((g.car.position + Vector3(tcol.car_pos)) * 0.5 + Vector3.UP * 0.8, "ffcf64", 16, 1.3)
					g.sound.play("break", -14.0, randf_range(0.86, 1.12))
					g.sound.play("horn", -16.0, randf_range(0.82, 1.06))
					if g.world.life:
						g.world.life.disturb(g.car.position, 22.0, "horn", g.fx, g.sound)
		if g.wanted:
			var rb_hit: float = g.wanted.resolve_roadblock_breach(g.car.position, g.car.speed)
			if rb_hit > 0.0:
				g.pos = g.car.flat()
				crash = maxf(crash, rb_hit)
				g.shake = maxf(g.shake, 0.24)
			var ccol: Dictionary = g.wanted.resolve_cruiser_collision(g.pos, g.altitude, 1.45, true)
			if bool(ccol.hit):
				var cp2: Vector2 = ccol.pos
				var hn: Vector2 = (cp2 - g.pos).normalized()
				var head_on: float = absf(hn.dot(fwd_car))
				g.pos = cp2; g.car.position.x = cp2.x; g.car.position.z = cp2.y
				var hit_spd_c: float = absf(g.car.speed) * maxf(0.35, head_on)
				if hit_spd_c > 4.5:
					crash = maxf(crash, hit_spd_c * 0.78)
				g.car.speed = (-signf(g.car.speed) * minf(5.0, absf(g.car.speed) * 0.28)) if head_on > 0.68 else (g.car.speed * (1.0 - head_on * 0.48))
				if g._bump_cd <= 0.0:
					g._bump_cd = 0.42
					g.shake = maxf(g.shake, clampf(hit_spd_c * 0.014, 0.10, 0.28))
					g.fx.burst((g.car.position + Vector3(ccol.car_pos)) * 0.5 + Vector3.UP * 0.8, "64b8ff", 16, 1.3)
					g.sound.play("break", -12.0, randf_range(0.84, 1.08))
		var post_car: Vector2 = g.world.slide(previous, g.pos - previous, g.altitude + 0.45, 1.52)
		if g.interiors and g.interiors.visible:
			post_car = g.interiors.slide_player(post_car, g.altitude + 0.35, 1.52)
		if post_car.distance_squared_to(g.pos) > 0.0004:
			g.pos = post_car; g.car.position.x = post_car.x; g.car.position.z = post_car.y
		if g.world.life:
			g.world.life.resolve_citizen_collision(g.pos, g.altitude, 1.68, true, absf(g.car.speed), g.fx, g.sound)
			if g.world.life.last_car_knockdown.is_finite():
				if g.wanted:
					g.wanted.report_crime("assault", g.world.life.last_car_knockdown, 1)
				g.world.life.last_car_knockdown = Vector3.INF
	if crash > 8.5 and not g.car.aero_mode:
		g.car.apply_crash_damage(crash, g.fx, g.sound)
		if g.royale and g.royale.active:
			g.royale.damage_vehicle(crash * 1.1)
	g.car.tick_damage_fx(dt, g.fx, g.world)
	if not g.car.aero_mode and not g.car.airborne and absf(g.car.speed) >= 18.0 and g.world.ecology and g.world.ecology.visible and not g.arena.visible:
		for rm in g.world.ecology.stunt_ramps:
			if float(rm.cd) > 0.0 or not rm.has("xform_inv"):
				continue
			var lp: Vector3 = (rm.xform_inv as Transform3D) * g.car.position
			var r_fwd2: Vector2 = Vector2(rm.fwd).normalized()
			if absf(lp.x) <= float(rm.get("hw", 3.15)) + 0.5 and lp.z <= -3.2 and lp.z >= -6.6 and absf(lp.y - 2.95) < 2.2 and fwd_car.dot(r_fwd2) > 0.55 and g.car.speed > 0.0:
				rm.cd = 5.5
				g.car.launch_stunt(float(rm.up), 12.5)
				g.car.juice = minf(100.0, g.car.juice + 32.0)
				g.fx.pulse(g.car.position + Vector3.UP * 0.6, "ffbe48", 9.5)
				g.fx.burst(g.car.position, "6ef8ff", 18, 1.45)
				g.sound.play("backfire", -8.0, 1.15)
				g.sound.play("dash", -8.0, 0.85)
				g.stunt_toast = "%s · 腾空飞跃!!" % String(rm.name)
				g.stunt_toast_time = 2.0
				g.stunt_toast_col = Color("ffdc86")
				break
	if was_air and not g.car.airborne and prev_air_t >= 0.65:
		g.car.kick_suspension(-clampf(prev_air_t * 3.4, 1.6, 4.4), -0.08)
		g.shake = maxf(g.shake, 0.14)
		g.fx.pulse(g.car.position + Vector3.UP * 0.25, "ffcf58", 8.5, Vector3.UP)
		g.sound.play("hit", -11.0, 0.72)
		g.award_credits(80, "飞跃大峡谷 %.1fs" % prev_air_t, true, Color("ffdc86"))
	if crash > 6.0:
		g.shake = minf(0.37, 0.014 * crash)
		g.fx.burst(g.focus(), "ffbc5a", 13, 1.41)
		g.sound.play("break", -13.0)
	if (g.car.boosting and not g.car.was_boosting) or g.car.backfire_triggered:
		var is_nitro_pop: bool = g.car.boosting and not g.car.was_boosting
		g.car.backfire_triggered = false
		if is_nitro_pop:
			g.fov_punch = maxf(g.fov_punch, 4.2)
			g.shake = maxf(g.shake, 0.085)
			g.car.kick_suspension(1.1, 0.055)
		for side: float in [-1.0, 1.0]:
			var nozzle: Vector3 = g.car.position + g.car.basis.z * 2.18 + g.car.basis.x * (0.60 * side) + Vector3.UP * 0.34
			g.fx.backfire_flash(nozzle, g.car.basis.z, is_nitro_pop)
		g.sound.play("backfire", -10.0 if is_nitro_pop else -13.5, randf_range(0.95, 1.12) if is_nitro_pop else randf_range(1.12, 1.32))
	var surf: int = g.world.surface_kind(g.pos, g.altitude)
	var road_n: Vector3 = g.world.deck_normal(g.pos, g.altitude) if g.world.deck_height(g.pos, g.altitude) > g.world.height(g.pos) - 0.5 else g.world.slope(g.pos)
	var abs_spd: float = absf(g.car.speed)
	if not g.car.aero_mode and abs_spd > 3.5:
		var leave_rut: bool = (surf >= 1 and surf <= 3) or (g.car.drifting and abs_spd > 11.0) or (g.car.braking and abs_spd > 16.0)
		if leave_rut and Engine.get_physics_frames() % 2 == 0:
			var back_vel: Vector3 = g.car.basis.z * (2.6 + abs_spd * 0.08)
			for side: float in [-1.0, 1.0]:
				var wheel_p: Vector3 = g.car.position + g.car.basis.z * 1.52 + g.car.basis.x * (0.84 * side)
				var w_xz := Vector2(wheel_p.x, wheel_p.z)
				var w_y: float = maxf(g.world.height(w_xz), g.world.deck_height(w_xz, g.altitude + 1.0))
				g.fx.skid_mark(Vector3(wheel_p.x, w_y, wheel_p.z), -g.car.basis.z, road_n, surf, 1.18 if surf >= 1 else 1.0)
				if g.car.drifting or (surf >= 1 and abs_spd > 9.5 and Engine.get_physics_frames() % 4 == 0):
					if surf == 0:
						g.fx.tire_smoke(wheel_p + Vector3.UP * 0.16, back_vel, g.car.drift_time > 1.4)
					else:
						g.fx.surface_spray(wheel_p + Vector3.UP * 0.16, back_vel, surf)
		if g.world.life and not g.arena.visible:
			g.world.life.hit_props_with_mover(g.car.position, -g.car.basis.z * g.car.speed, 2.35, g.fx, g.sound)
	if g.car.drifting and abs_spd > 12.0:
		g.car.drift_time += dt
		if Engine.get_physics_frames() % 4 == 0:
			g.fx.burst(g.car.position + g.car.basis.z * 1.81, "ffda85", 3, 0.53)
	elif g.car.drift_time > 0.0:
		if g.car.drift_time >= 0.72 and not g.car.aero_mode:
			var d_credits := clampi(roundi(g.car.drift_time * 18.0), 15, 75)
			g.car.juice = minf(100.0, g.car.juice + 22.0)
			if g.car.speed > 5.0:
				g.car.speed = minf(g.car.speed + 6.5, 76.0)
			g.fov_punch = maxf(g.fov_punch, 2.6)
			g.shake = maxf(g.shake, 0.055)
			for side_d: float in [-1.0, 1.0]:
				var noz_d: Vector3 = g.car.position + g.car.basis.z * 2.15 + g.car.basis.x * (0.60 * side_d) + Vector3.UP * 0.34
				g.fx.burst_dir(noz_d, g.car.basis.z, "64f8ff", 10, 1.35, 0.75)
			g.sound.play("backfire", -11.5, 1.18)
			g.sound.play("orb", -12.0, 1.24)
			g.award_credits(d_credits, "完美漂移 %.1fs  ·  出弯涡轮 +22%% 氮气" % g.car.drift_time, true, Color("ffdc86"))
		g.car.drift_time = 0.0
	if g.world.story != null and not g.arena.visible and not g.party.active:
		for trap in g.world.story.speed_traps:
			if float(trap.cd) > 0.0:
				trap.cd = maxf(0.0, float(trap.cd) - dt)
			elif absf(g.car.speed) >= 22.2 and g.pos.distance_to(trap.xz) < 8.4:
				trap.cd = 8.0
				var kmh := roundi(absf(g.car.speed) * 3.6)
				var stars := 3 if kmh >= 185 else (2 if kmh >= 140 else 1)
				var star_str: String = ["★", "★★", "★★★"][stars - 1]
				var reward: int = [40, 75, 120][stars - 1]
				var tid: int = int(trap.id)
				var new_rec: bool = tid >= 0 and tid < g.progress.speed_best.size() and kmh > g.progress.speed_best[tid]
				if new_rec:
					g.progress.speed_best[tid] = kmh
				g.car.juice = minf(100.0, g.car.juice + 35.0)
				g.fx.pulse(g.car.position + Vector3.UP * 1.1, "ffe278" if stars >= 2 else "6ef8ff", 9.0)
				g.sound.play("upgrade" if stars == 3 or new_rec else "nearmiss", -8.5)
				var rec_tag := "  ·  新纪录!" if new_rec else ""
				g.award_credits(reward, "测速 %d KM/H %s · %s%s" % [kmh, star_str, String(trap.name), rec_tag], true, Color("ffdc86") if stars >= 2 else Color("6ef8ff"))
				if new_rec:
					g.save()
	for k in g.near_miss_cd.keys():
		g.near_miss_cd[k] = float(g.near_miss_cd[k]) - dt
		if float(g.near_miss_cd[k]) <= 0.0:
			g.near_miss_cd.erase(k)
	if not g.car.aero_mode and absf(g.car.speed) >= 20.0 and g.world.story != null and not g.arena.visible and not g.party.active:
		for ci in g.world.story.highway_cars.size():
			if g.near_miss_cd.has(ci):
				continue
			var hcar: Node3D = g.world.story.highway_cars[ci].node
			var h_xz := Vector2(hcar.position.x, hcar.position.z)
			if g.pos.distance_to(h_xz) < 4.25 and absf(g.altitude - hcar.position.y) < 3.0:
				g.near_miss_cd[ci] = 3.6
				g.car.juice = minf(100.0, g.car.juice + 26.0)
				g.shake = maxf(g.shake, 0.055)
				g.fx.pulse(g.car.position + Vector3.UP * 0.72, "6ef8ff", 4.8, -g.car.basis.z)
				g.sound.play("nearmiss", -8.5)
				g.award_credits(20, "极限擦车  ·  +26% 氮气", true, Color("6ef8ff"))
				break
	if g.racing:
		g.lap_time += dt
		var to_gate: Vector2 = g.world.gates[g.gate] - g.pos
		var approach: float = (g.pos - previous).dot(to_gate.normalized()) / dt
		if approach < -3.0:
			g.away_time += dt
		elif approach > 1.0:
			g.away_time = 0.0
		else:
			g.away_time = maxf(0.0, g.away_time - dt)
		if to_gate.length() < 8.1:
			g.fx.pulse(g.focus(), "82fff6", 9.5)
			g.sound.play("orb", -12.0)
			g.car.juice = minf(100.0, g.car.juice + 9.0)
			g.gate += 1
			if g.gate >= g.world.gates.size():
				stop_rally(g)
				var record: bool = g.progress.best <= 0.0 or g.lap_time < g.progress.best
				if record:
					g.progress.best = g.lap_time
				var result := "刷新个人最佳" if record else "个人最佳  " + clock_text(g.progress.best)
				g.award_credits(200, "环岛赛完赛奖金", true, Color("ffdc86"))
				g.notify("环岛完赛  " + clock_text(g.lap_time) + "    ·    " + result, 6.0)
				g.save()
			else:
				show_gate(g)


static func steer_boat(g: Node, dt: float) -> void:
	g.boat.sail(dt, g.axis(KEY_S, KEY_W), g.axis(KEY_A, KEY_D), g.keys.has(KEY_SHIFT), g.world, g.fx, g.car)
	g.pos = g.boat.flat()
	g.altitude = g.boat.position.y
	g.hero.position = g.boat.position


static func mount_stag(g: Node, idx: int) -> void:
	if not g.world.ecology or idx < 0 or idx >= g.world.ecology.stags.size():
		return
	var s: Dictionary = g.world.ecology.stags[idx]
	var sp: Vector3 = s.pos
	g.reset_locomotion_state()
	var first_tame := not bool(s.get("tamed", false))
	s.tamed = true
	s.mounted = true
	g.riding = true
	g.mounted_stag_idx = idx
	g.mount_speed = 0.0
	g.mount_spurs = 3
	g.mount_spur_cd = 0.0
	g.mount_yaw = (s.node as Node3D).rotation.y if is_instance_valid(s.node) else g.yaw
	g.pos = Vector2(sp.x, sp.z)
	var stag_sc: float = float(s.get("sc", 1.0))
	g.altitude = sp.y + (1.16 * stag_sc - 0.78)
	g.grounded = true
	g.vertical = 0.0
	g.velocity = Vector2.ZERO
	g.hero.riding_mount = true
	g.hero.visible = true
	g.yaw = g.mount_yaw
	if is_instance_valid(s.node):
		var snd: Node3D = s.node
		g.hero.position = snd.position + snd.basis.orthonormalized() * Vector3(0.0, 1.16 * stag_sc - 0.78, 0.04 * stag_sc)
	g.fx.pulse(sp + Vector3.UP * 0.8, "68ffbe", 5.8, Vector3.UP)
	g.sound.play("harp", -10.0, 1.28)
	g.stunt_toast = "潜行驯服成功!! 已骑乘「风屿灵鹿」· Shift 策鹿疾驰!" if first_tame else "已骑乘「风屿灵鹿」· WASD 驰骋 / Shift 冲刺 / E 下鹿"
	g.stunt_toast_time = 3.0
	g.stunt_toast_col = Color("68ffbe")


static func dismount_stag(g: Node) -> void:
	if not g.riding:
		return
	if g.world.ecology and g.mounted_stag_idx >= 0 and g.mounted_stag_idx < g.world.ecology.stags.size():
		var stg: Dictionary = g.world.ecology.stags[g.mounted_stag_idx]
		stg.mounted = false
		if is_instance_valid(stg.node):
			(stg.node as Node3D).rotation.x = 0.0
	g.riding = false
	g.mounted_stag_idx = -1
	g.hero.riding_mount = false
	var side_dir := Vector2.RIGHT.rotated(-g.mount_yaw)
	var side_p: Vector2 = g.pos
	for cand_dir: Vector2 in [side_dir, -side_dir, -Vector2(-sin(g.mount_yaw), -cos(g.mount_yaw)), Vector2(-sin(g.mount_yaw), -cos(g.mount_yaw))]:
		var try_p: Vector2 = g.world.slide(g.pos, cand_dir * 1.45, g.altitude + 0.4, g.BODY_RADIUS)
		if g.is_spot_clear(try_p, g.altitude + 0.35, g.BODY_RADIUS):
			side_p = try_p
			side_dir = cand_dir
			break
	g.pos = side_p
	g.grounded = false
	g.vertical = 5.2
	g.velocity = side_dir * 2.4 + Vector2(-sin(g.mount_yaw), -cos(g.mount_yaw)) * (g.mount_speed * 0.45)
	g.hero.rotation.y = g.mount_yaw
	g.camera_step(0.0, false)
	g.sound.play("leap", -13.5, 1.12)


static func ride_stag(g: Node, dt: float) -> void:
	if not g.world.ecology or g.mounted_stag_idx < 0 or g.mounted_stag_idx >= g.world.ecology.stags.size():
		dismount_stag(g)
		return
	var s: Dictionary = g.world.ecology.stags[g.mounted_stag_idx]
	var nd: Node3D = s.node
	if not is_instance_valid(nd) or not bool(s.get("alive", true)):
		dismount_stag(g)
		return
	g.mount_spur_cd = maxf(0.0, g.mount_spur_cd - dt)
	if g.mount_spurs < 3:
		g.mount_spur_regen += dt
		if g.mount_spur_regen >= 3.6:
			g.mount_spur_regen = 0.0
			g.mount_spurs += 1
	var raw_fwd: float = clampf(g.axis(KEY_S, KEY_W), -1.0, 1.0)
	var fwd_in: float = raw_fwd if raw_fwd >= 0.0 else raw_fwd * 0.55
	var turn_in: float = clampf(-g.axis(KEY_A, KEY_D), -1.0, 1.0)
	g.mount_yaw = wrapf(g.mount_yaw + turn_in * (2.35 if g.mount_speed > 1.0 else 1.85) * dt, -PI, PI)
	var target_spd := fwd_in * (18.5 if (g.keys.has(KEY_SHIFT) and g.mount_spur_cd > 0.0) else 12.2)
	if g.mount_spur_cd > 0.0 and fwd_in >= 0.0:
		target_spd = maxf(target_spd, 20.5)
	g.mount_speed = move_toward(g.mount_speed, target_spd, dt * (18.0 if absf(target_spd) > absf(g.mount_speed) else 14.0))
	var dir2 := Vector2(-sin(g.mount_yaw), -cos(g.mount_yaw))
	var sc: float = float(s.get("sc", 1.0))
	var saddle_h := 1.260 * sc - 0.78
	var cur_ground_y: float = g.altitude - saddle_h
	var next_p: Vector2 = g.world.slide(g.pos, dir2 * g.mount_speed * dt, cur_ground_y + 0.35, 0.72)
	if g.world.has_method("slide_trees"):
		next_p = g.world.slide_trees(next_p, cur_ground_y + 0.4, 0.72)
	if g.world.ecology and g.world.ecology.visible:
		next_p = Vector2(g.world.ecology.camp_deck_slide(next_p, cur_ground_y + 0.35, 0.72).pos)
		next_p = Vector2(g.world.ecology.stunt_ramp_slide(next_p, cur_ground_y + 0.35, 0.72).pos)
	if g.interiors and g.interiors.visible:
		next_p = g.interiors.slide_player(next_p, cur_ground_y + 0.35, 0.72)
	if g.world.story and g.world.story.visible:
		var sp_c: Dictionary = g.world.story.resolve_prop_collision(next_p, cur_ground_y + 0.35, 0.72)
		if bool(sp_c.hit):
			next_p = Vector2(sp_c.pos); g.mount_speed *= 0.4
		var st_c: Dictionary = g.world.story.resolve_traffic_collision(next_p, cur_ground_y + 0.35, 0.72, false)
		if bool(st_c.hit):
			next_p = Vector2(st_c.pos); g.mount_speed *= 0.3
	if g.shrines and g.shrines.visible:
		next_p = g.shrines.slide_body(next_p, cur_ground_y + 0.35, 0.72)
	if g.metropolis and g.metropolis.visible:
		next_p = g.metropolis.slide_body(next_p, cur_ground_y + 0.35, 0.72)
	if g.wanted:
		var wc_m: Dictionary = g.wanted.resolve_cruiser_collision(next_p, cur_ground_y + 0.35, 0.72, false)
		if bool(wc_m.hit):
			next_p = Vector2(wc_m.pos); g.mount_speed *= 0.3
	if g.chemistry and g.chemistry.visible:
		next_p = g.chemistry.slide_body(next_p, cur_ground_y + 0.35, 0.72)
	var dk_m: float = maxf(g.world.deck_height(next_p, cur_ground_y + 1.4), g.extra_floor_at(next_p, cur_ground_y + 0.6))
	var gy: float = maxf(g.world.footing(next_p, 0.72), dk_m)
	var on_artificial_m: bool = dk_m > g.world.height(next_p) - 0.5
	if gy <= Island.SEA + 0.35 or (not on_artificial_m and g.world.slope(next_p).y < 0.54):
		g.mount_speed = 0.0
		gy = maxf(g.world.footing(g.pos, 0.72), maxf(g.world.deck_height(g.pos, cur_ground_y + 1.4), g.extra_floor_at(g.pos, cur_ground_y + 0.6)))
	else:
		g.pos = next_p
	if not g.grounded:
		var m_impact: float = g.vertical - 22.0 * dt
		g.vertical = maxf(-48.0, m_impact)
		g.altitude += g.vertical * dt
		if g.interiors and g.interiors.visible and g.vertical > 0.0:
			var m_ceil: float = g.interiors.ceiling_height(g.pos, g.altitude)
			if m_ceil < 1e4 and g.altitude + 1.95 > m_ceil:
				g.altitude = m_ceil - 1.95
				g.vertical = 0.0
		if g.altitude <= gy + saddle_h:
			g.altitude = gy + saddle_h
			g.vertical = 0.0
			g.grounded = true
			g.fx.burst(Vector3(g.pos.x, gy + 0.15, g.pos.y), "d8f0b8", 8, 0.65)
			if m_impact < -19.0 and not g.arena.visible and not g.party.active:
				g.hurt(clampf((-m_impact - 19.0) * 3.2, 8.0, 56.0), Vector2.ZERO)
	else:
		if cur_ground_y - gy > 0.65:
			g.grounded = false
			g.vertical = -1.5
		else:
			var hop := absf(sin(g.clock * (12.5 if g.mount_speed > 13.0 else 9.0))) * clampf((absf(g.mount_speed) - 4.0) / 14.0, 0.0, 0.12)
			g.altitude = gy + saddle_h + hop
	var stag_y: float = g.altitude - saddle_h
	s.pos = Vector3(g.pos.x, stag_y, g.pos.y)
	nd.position = s.pos
	var st_sn: Vector3 = g.world.deck_normal(g.pos, cur_ground_y + 1.4) if on_artificial_m else g.world.slope(g.pos)
	var st_fwd := Vector3(-sin(g.mount_yaw), 0.0, -cos(g.mount_yaw))
	var st_right := st_fwd.cross(st_sn).normalized()
	if st_right.length_squared() < 0.01:
		st_right = Vector3(cos(g.mount_yaw), 0.0, -sin(g.mount_yaw))
	var st_afwd := st_sn.cross(st_right).normalized()
	nd.basis = nd.basis.orthonormalized().slerp(Basis(st_right, st_sn, -st_afwd).orthonormalized(), minf(1.0, dt * 9.0)).scaled(Vector3.ONE * sc)
	g.world.ecology.animate_stag_gait(s, dt, g.mount_speed, true)
	g.hero.position = nd.position + nd.basis.orthonormalized() * Vector3(0.0, saddle_h, 0.04 * sc)
	g.hero.rotation.y = g.mount_yaw
	# Pass exact live Stag bridle bit-ring positions in hero-local space so live leather reins lock 0.0mm from bit rings straight into closed gloved fists!
	var hn_nd: Node3D = s.get("head") as Node3D
	if is_instance_valid(hn_nd):
		var bit_l_sock := hn_nd.find_child("Socket_BitL", true, false) as Node3D
		var bit_r_sock := hn_nd.find_child("Socket_BitR", true, false) as Node3D
		var bl_w := bit_l_sock.global_position if is_instance_valid(bit_l_sock) else (hn_nd.global_transform * Vector3(-0.068, 0.60, -0.43))
		var br_w := bit_r_sock.global_position if is_instance_valid(bit_r_sock) else (hn_nd.global_transform * Vector3( 0.068, 0.60, -0.43))
		var h_xf := Transform3D(Basis.from_euler(Vector3(0.0, g.mount_yaw, 0.0)), g.hero.position)
		var h_inv := h_xf.affine_inverse()
		g.hero.mount_bit_l = h_inv * bl_w
		g.hero.mount_bit_r = h_inv * br_w
	g.velocity = dir2 * g.mount_speed
	g.hero.motion = g.velocity
	g.shadow.visible = true
	g.shadow.position = Vector3(g.pos.x, gy + 0.06, g.pos.y)
	if absf(g.mount_speed) > 9.0 and g.grounded and Engine.get_physics_frames() % 4 == 0:
		g.fx.burst(Vector3(g.pos.x, gy + 0.12, g.pos.y), "68ffbe" if g.mount_spur_cd > 0.0 else "d8caa4", 3, 0.55)
	if absf(g.mount_speed) > 4.5 and g.grounded and Engine.get_physics_frames() % (9 if g.mount_speed > 13.0 else 13) == 0:
		g.sound.play("step", -17.0, randf_range(0.76, 0.96))
