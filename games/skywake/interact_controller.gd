class_name SkywakeInteractController
extends RefCounted
const Island = preload("res://island.gd")
## Skywake custom interaction controller extracted from game.gd (Strangler Decomposition).
## Owns unified E-key world interaction priority, NPC quick-action radial menu,
## shard radar pinning, sparring duel trigger, and 1:1 mirrored HUD interaction hints.

static func interact(g: Node):
	if g.riding:
		g.dismount_stag()
		return
	if g.boating:
		if absf(g.boat.speed) > 9.0:
			g.notify("松开油门减速后再离艇")
			return
		g.boating = false
		g.dispatch_mode_event("stop")
		g.boat.set_pilot(false)
		g.boat.speed = 0.0
		var spot: Vector2 = g.safe_spot(g.boat.flat(), 0.4, 3.6)
		if spot.is_finite():
			g.relocate(spot)
		else:
			g.pos = g.boat.flat() + Vector2.RIGHT.rotated(-g.boat.yaw) * 3.4
			g.altitude = Island.SEA - 1.36
			g.swimming = true
			g.grounded = false
			g.vertical = 0.0
			g.velocity = Vector2.ZERO
			g.hero.visible = true
			g.hero.swimming = true
			g.hero.swim = 1.0
			g.hero.position = Vector3(g.pos.x, g.altitude, g.pos.y)
			g.hero.reset_physics_interpolation()
			g.shadow.visible = false
		g.yaw = g.boat.yaw
		g.camera_step(0., true)
		g.sound.play("splash", -12., 1.05)
		return
	if g.driving:
		if g.interiors and not g.interiors.current_interior.is_empty() and g.wanted and g.wanted.stars > 0:
			if g.interiors.try_interact(g.car.position): return
		if g.car.aero_mode:
			g.notify("请先按 F 收起飞翼并降落后下车")
			return
		if absf(g.car.speed) > 7.:
			if g.racing:
				g.notify("比赛中无法高速跳车 · 按住空格刹车")
				return
			# Kinetic high-speed roof eject straight into wing-glide!
			var carry_v: Vector2 = Vector2(-sin(g.car.yaw), -cos(g.car.yaw)) * clampf(absf(g.car.speed) * 0.65, 10.0, 22.0)
			var c_pos: Vector3 = g.car.position
			g.driving = false
			g.dispatch_mode_event("stop")
			g.car.set_driver(false)
			g.car.speed *= 0.35
			g.hero.visible = true
			g.pos = Vector2(c_pos.x, c_pos.z)
			g.altitude = c_pos.y + 3.2
			g.velocity = carry_v
			g.vertical = 7.8
			g.grounded = false
			g.gliding = true
			g.hero.position = Vector3(g.pos.x, g.altitude, g.pos.y)
			g.hero.reset_physics_interpolation()
			g.yaw = g.car.yaw
			g.fx.pulse(c_pos + Vector3.UP * 1.4, "6cf8ff", 5.8, Vector3.UP)
			g.sound.play("dash", -8.0, 1.24)
			g.stunt_toast = "高速弹射展翼 · 顺风滑翔!"
			g.stunt_toast_time = 1.8; g.stunt_toast_col = Color("6cf8ff")
			return
		var spot: Vector2 = g.safe_spot(g.pos, .37, 2.9)
		var on_deck: bool = g.world.deck_height(g.pos, g.car.position.y) > -1e5 or g.extra_floor_at(g.pos, g.car.position.y) > -1e5
		if on_deck:
			var deck_exit := Vector2.INF
			for off_d: Vector2 in [Vector2.RIGHT.rotated(-g.car.yaw) * 2.5, -Vector2.RIGHT.rotated(-g.car.yaw) * 2.5, Vector2.UP.rotated(-g.car.yaw) * 2.8, -Vector2.UP.rotated(-g.car.yaw) * 2.8]:
				var cand: Vector2 = g.pos + off_d
				var cy := maxf(g.world.deck_height(cand, g.car.position.y + 1.5), g.extra_floor_at(cand, g.car.position.y + 1.5))
				if cy > -1e4 and g.is_spot_clear(cand, cy + 0.35, g.BODY_RADIUS):
					deck_exit = cand
					break
			if not deck_exit.is_finite():
				if spot.is_finite(): deck_exit = spot
				else:
					g.notify("车门被挡住了，换个地方停车")
					return
			g.car.park(g.world, g.pos, g.car.yaw, g.car.position.y)
			g._exit_car_to(deck_exit, maxf(g.world.footing(deck_exit, g.BODY_RADIUS), maxf(g.world.deck_height(deck_exit, g.car.position.y + 1.5), g.extra_floor_at(deck_exit, g.car.position.y + 1.5))))
			return
		if spot.is_finite():
			g.car.park(g.world, g.pos, g.car.yaw, g.car.position.y)
			g._exit_car_to(spot, maxf(g.world.footing(spot, g.BODY_RADIUS), g.extra_floor_at(spot, g.car.position.y + 1.5)))
		else:
			g.notify("车门被挡住了，换个地方停车")
		return
	if g.royale and g.royale.active:
		if g.royale.interact_loot(): return
		if not g.royale.car_wrecked and g.car.visible and g.car.position.distance_to(g.hero.position) < 9.5 and g._can_board_target(g.car.position):
			g._enter_car()
		elif g.boat and g.boat.visible and g.boat.position.distance_to(g.hero.position) < 10.5 and g._can_board_target(g.boat.position):
			g._board_boat()
		else:
			g.notify("靠近补给箱按 E 拾取 · 或靠近可用载具登乘")
		return
	var id: int = g.can_light()
	if id >= 0:
		g.progress.lit.append(id)
		g.progress.checkpoint = id
		g.hp = g.max_hp()
		g.hero.trigger_interact()
		g.mark_lit(id)
		if g.progress.lit.size() == 5: g.duel.boss()
		g.next_goal()
		g.pin = Vector2.INF
		g.fx.interact_ripple(g.hero.position + Vector3.UP * 1.1, "6bfffa")
		g.fx.burst(g.world.point(Island.SITES[id], 4.), "5dfff0", 57, 2.5)
		g.fx.pulse(g.world.point(Island.SITES[id], .63), "5dfff0", 26.)
		g.sound.play("gong", -7.)
		g.sound.play_voice("vo_ow_tower", -4.0, 3.5, true)
		g.award_credits(150, "风塔共鸣奖励", true, Color("6ef8ff"))
		var sname: String = g.world.site_name(id)
		g.notify(sname + " 已点亮  ·  传送点已解锁", 4.)
		if g.world.story and not g.arena.visible and not g.party.active:
			g.world.story.on_tower_lit(g.progress.lit.size(), sname)
		g.save()
		if id == 5: g.switch(g.Mode.WIN)
	elif g.car.visible and g.car.position.distance_to(g.hero.position) < 3.2 and g._can_board_target(g.car.position):
		g._enter_car()
	elif not g.arena.visible and not g.party.active:
		if g.interiors and g.interiors.try_interact(g.hero.position):
			return
		if g.shrines and g.shrines.try_interact(g.hero.position):
			return
		if g.survival and g.survival.try_interact(g.hero.position):
			return
		if g.chemistry and g.chemistry.try_open_chest(g.hero.position):
			return
		if g.world.ecology:
			var sg_i: int = g.world.ecology.nearest_stag(g.hero.position, 5.2)
			if sg_i >= 0:
				var sg_d: Dictionary = g.world.ecology.stags[sg_i]
				if (bool(sg_d.get("tamed", false)) or g.crouching or g.stealth_hidden or (sg_d.pos as Vector3).distance_to(g.hero.position) < 4.5) and g._can_board_target(sg_d.pos as Vector3):
					g.mount_stag(sg_i)
					return
		if g.wanted:
			var pol_idx: int = g.wanted.nearest_cruiser(g.hero.position, 5.8)
			if pol_idx >= 0 and g._can_board_target((g.wanted.cruisers[pol_idx].node as Node3D).position):
				var pres: Dictionary = g.wanted.hijack_cruiser(pol_idx)
				if not pres.is_empty():
					var ppos: Vector3 = pres.pos
					g.reset_locomotion_state()
					g.car.set_chassis("police")
					g.car.police_siren_on = true
					g.car.park(g.world, Vector2(ppos.x, ppos.z), float(pres.yaw), ppos.y)
					g.car.juice = 100.
					g.dispatch_mode_event("enter_vehicle")
					g.driving = true
					g.notice_time = 0.
					g.queued_dash = Vector2.ZERO
					g.hero.visible = false
					g.car.set_driver(true, g.hero.runner, g.hero.outfit)
					g.shadow.visible = false
					g.fire = false
					g.aim = false
					g.duel.reset_action()
					g.yaw = g.car.yaw
					g.pitch = -.212
					g.pos = g.car.flat()
					g.altitude = g.car.position.y
					g.velocity = Vector2.ZERO
					g.camera_step(0., true)
					g.fx.pulse(g.car.position + Vector3.UP * 0.8, "ff4a58", 9.0)
					g.sound.play("buzz", -10.0, 1.32)
					g.stunt_toast = "劫持「镜海警用截击车」· 警笛已开启 (左键开关警笛)!"
					g.stunt_toast_time = 3.2
					g.stunt_toast_col = Color("64b4ff")
					return
		if g.world.story:
			var t_idx: int = g.world.story.nearest_terminal(g.hero.position, 4.0)
			if t_idx >= 0:
				var res: Dictionary = g.world.story.trigger_terminal(t_idx, false)
				var tpos: Vector3 = res.pos
				var to_t := Vector2(tpos.x - g.pos.x, tpos.z - g.pos.y)
				if to_t.length_squared() > 0.04: g.hero.rotation.y = atan2(-to_t.x, -to_t.y)
				g.hero.trigger_interact()
				g.hp = g.max_hp()
				g.stamina = 100.
				g.exhausted = false
				g.duel.wind = minf(100., g.duel.wind + 35.)
				g.fx.interact_ripple(tpos + Vector3.UP * 1.4, "5ef4eb")
				g.fx.pulse(tpos + Vector3.UP * 0.4, "ffdc86", 4.5)
				g.sound.play("orb", -10., 1.12)
				if res.get("first", false):
					g.award_credits(120, "黑匣子解密奖金", true, Color("ffdc86"))
				g.save()
				return
			var sn_idx: int = g.world.story.nearest_story_npc(g.hero.position, 6.2)
			if sn_idx >= 0:
				var sn_data: Dictionary = g.world.story.story_npcs[sn_idx]
				var sres: Dictionary = g.world.story.talk_story_npc(sn_idx)
				var sn_pos: Vector3 = sres.pos
				var to_sn := Vector2(sn_pos.x - g.pos.x, sn_pos.z - g.pos.y)
				if to_sn.length_squared() > 0.04: g.hero.rotation.y = atan2(-to_sn.x, -to_sn.y)
				g.hero.trigger_wave()
				g.fx.interact_ripple(sn_pos + Vector3.UP * 0.04, "7effef")
				g.sound.play("harp", -14., 1.08)
				var started_cc: bool = sn_data.get("city_race", false) and g.events != null and g.events.start_city_circuit()
				if not started_cc:
					g._open_npc_menu("story", sn_idx, String(sn_data.title), sn_pos, [
						"打听附近风晶/遗物坐标",
						"实战切磋（召唤陪练机）",
						"挥手致意",
					])
				if not started_cc and sn_data.get("barista_buff", false):
					g.stamina = 100.
					g.exhausted = false
					g.car.juice = minf(100., g.car.juice + 50.)
					g.city_buff_timer = maxf(g.city_buff_timer, 30.0)
					g.stunt_toast = "「外带冷萃试饮」生效 · 体力回满 + 30s 疾风步!"
					g.stunt_toast_time = 2.6
					g.stunt_toast_col = Color("ffdc86")
				return
			var tcar: Dictionary = g.world.story.nearest_traffic_car(g.hero.position, 5.4)
			if tcar.get("ok", false) and g._can_board_target(Vector3(tcar.get("pos", g.hero.position))):
				var cres: Dictionary = g.world.story.commandeer_traffic_car(tcar, g.sound)
				if not cres.is_empty():
					var cp: Vector3 = cres.pos
					g.reset_locomotion_state()
					var arch: String = String(cres.get("archetype", "coupe"))
					var ckind := "suv" if arch == "suv" else ("taxi" if arch == "taxi" else ("sedan" if arch == "sedan" else "supercar"))
					g.car.set_chassis(ckind, String(cres.paint))
					g.car.park(g.world, Vector2(cp.x, cp.z), float(cres.yaw), cp.y)
					g.car.juice = 100.
					g.dispatch_mode_event("enter_vehicle")
					g.driving = true
					g.notice_time = 0.
					g.queued_dash = Vector2.ZERO
					g.hero.visible = false
					g.car.set_driver(true, g.hero.runner, g.hero.outfit)
					g.shadow.visible = false
					g.fire = false
					g.aim = false
					g.duel.reset_action()
					g.yaw = g.car.yaw
					g.pitch = -.212
					g.pos = g.car.flat()
					g.altitude = g.car.position.y
					g.velocity = Vector2.ZERO
					g.camera_step(0., true)
					g.fx.pulse(g.car.position + Vector3.UP * 0.6, "ffdc74", 8.0)
					if g.world.life: g.world.life.disturb(g.car.position, 20.0, "horn", g.fx, g.sound)
					if g.wanted: g.wanted.report_crime("hijack", g.car.position, 1)
					g.stunt_toast = "路人司机：喂！！那是我的车！！ · 已换乘实车「%s」!" % g.car.chassis_label
					g.stunt_toast_time = 3.2
					g.stunt_toast_col = Color("ffdc86")
					return
		if g.world.ecology:
			var npc_idx: int = g.world.ecology.nearest_npc(g.hero.position, 6.5)
			if npc_idx >= 0:
				var npc_pos: Vector3 = g.world.ecology.npcs[npc_idx].pos
				var to_npc := Vector2(npc_pos.x - g.pos.x, npc_pos.z - g.pos.y)
				if to_npc.length_squared() > 0.04:
					g.hero.rotation.y = atan2(-to_npc.x, -to_npc.y)
				g.hero.trigger_wave()
				g.fx.interact_ripple(npc_pos + Vector3.UP * 1.1, "7effef")
				g.sound.play("harp", -16., 1.08)
				g.notify(g.world.ecology.talk_to_npc(npc_idx), 4.6)
				g._open_npc_menu("camp", npc_idx, String(g.world.ecology.npcs[npc_idx].title), npc_pos, [
					"打听附近风晶/风塔坐标",
					"向导师请教切磋",
					"挥手致意",
				])
				return
		if g.world.life:
			var cit_idx: int = g.world.life.nearest_citizen(g.hero.position, 4.4)
			if cit_idx >= 0:
				var cres: Dictionary = g.world.life.talk_to_citizen(cit_idx, g.hero.position)
				var cpos: Vector3 = cres.pos
				var to_c := Vector2(cpos.x - g.pos.x, cpos.z - g.pos.y)
				if to_c.length_squared() > 0.04: g.hero.rotation.y = atan2(-to_c.x, -to_c.y)
				g.hero.trigger_wave()
				g.fx.interact_ripple(cpos + Vector3.UP * 1.1, "84ffeb")
				g.sound.play("harp", -14., 1.16)
				if g.world.story:
					g.world.story.say("市民 · " + String(cres.name), "风屿居民", "84ffeb", String(cres.text), 5.0)
				if bool(cres.get("first_tip", false)):
					g.award_credits(20, "热心市民小费 · %s" % String(cres.name), true, Color("84ffeb"))
				g._open_npc_menu("citizen", cit_idx, "市民 · " + String(cres.name), cpos, [
					"打听附近风晶位置（自动标点）",
					"分享风能 · 互助回血回体力",
					"挥手致意 · 缓和街区气氛",
				])
				return
		if g.world.story:
			var c_idx: int = g.world.story.nearest_cafe(g.hero.position, 6.8)
			if c_idx >= 0:
				g.stamina = 100.
				g.exhausted = false
				g.car.juice = minf(100., g.car.juice + 50.)
				g.city_buff_timer = maxf(g.city_buff_timer, 30.0)
				g.hero.trigger_interact()
				g.fx.interact_ripple(g.hero.position + Vector3.UP * 0.9, "ffcf7a")
				g.sound.play("upgrade", -11., 1.14)
				g.world.story.say("露天咖啡师", String(g.world.story.cafes[c_idx].name), "ffcf7a", "免费试饮一杯冷萃！体力回满并附带 30 秒疾风加速；完整特调回血请进室内风铃咖啡馆。", 4.6)
				g.stunt_toast = "「露天冷萃」生效 · 体力回满 + 30s 疾风加速!"
				g.stunt_toast_time = 2.6
				g.stunt_toast_col = Color("ffdc86")
				return
			var v_idx: int = g.world.story.nearest_vending(g.hero.position, 4.4)
			if v_idx >= 0:
				var vpos: Vector3 = g.world.story.vending_kiosks[v_idx].pos
				g.stamina = 100.
				g.exhausted = false
				g.city_buff_timer = maxf(g.city_buff_timer, 25.0)
				g.hero.trigger_interact()
				g.fx.interact_ripple(vpos + Vector3.UP * 1.0, "64f8ff")
				g.sound.play("orb", -10., 1.18)
				g.stunt_toast = "%s · 能量饮补满体力 + 25s 疾风加速!" % String(g.world.story.vending_kiosks[v_idx].name)
				g.stunt_toast_time = 2.6
				g.stunt_toast_col = Color("6ef8ff")
				return
		if g.world.ecology:
			var fire_pos: Vector3 = g.world.ecology.nearest_campfire(g.hero.position, 5.2)
			if fire_pos.is_finite():
				g.hp = g.max_hp()
				g.stamina = 100.
				g.exhausted = false
				g.hero.trigger_interact()
				g.fx.interact_ripple(fire_pos + Vector3.UP * 0.35, "ffb448")
				g.sound.play("orb", -13., 0.88)
				g.notify("篝火歇息  ·  生命与体力已完全恢复", 3.0)
				return
		var bench_pos: Vector3 = g.world.nearest_plaza_bench(g.hero.position, 3.6)
		if bench_pos.is_finite():
			g.hp = minf(g.max_hp(), g.hp + 40.0)
			g.stamina = 100.
			g.exhausted = false
			g.hero.trigger_interact()
			g.fx.interact_ripple(bench_pos + Vector3.UP * 0.45, "74ffd6")
			g.sound.play("harp", -13., 1.12)
			g.notify("在镜海广场长椅小憩  ·  体力回满、生命 +40", 3.0)
			return
		if not g.swimming and not g.climbing and g.stamina > 14.0:
			var tr_hit: Dictionary = g.world.find_tree_trunk(g.pos, g.altitude + 0.5, 1.05)
			if bool(tr_hit.get("hit", false)):
				g._start_tree_climb(tr_hit)
				return
		if g.car.visible and g.car.position.distance_to(g.hero.position) < 8.4 and g._can_board_target(g.car.position):
			g._enter_car()
			return
		if g.boat and g.boat.visible and g.boat.position.distance_to(g.hero.position) < 10.5 and g._can_board_target(g.boat.position):
			g._board_boat()
			return
		g.notify("按 V 在身边召唤跑车")
	elif g.car.visible and g.car.position.distance_to(g.hero.position) < 8.4 and g._can_board_target(g.car.position):
		g._enter_car()
	else:
		g.notify("按 V 在身边召唤跑车")

static func open_npc_menu(g: Node, kind: String, idx: int, label: String, at_pos: Vector3, opts: Array):
	if g.wheel_open: g.close_weapon_wheel(false)
	if g.missions: g.missions.phone_open = false
	g.npc_menu = {"active": true, "kind": kind, "idx": idx, "name": label, "pos": at_pos, "opts": opts, "timer": 11.0}

static func pin_nearest_shard(g: Node) -> String:
	var best_p := Vector2.INF
	var best_d := INF
	for i in g.shards.size():
		if not g.shards[i].visible: continue
		var sp := Vector2(g.shards[i].position.x, g.shards[i].position.z)
		var d: float = g.pos.distance_to(sp)
		if d < best_d:
			best_d = d
			best_p = sp
	if best_p.is_finite():
		g.pin = best_p
		return "已在雷达标记最近风晶（距此 %d 米）" % roundi(best_d)
	return "周边风晶已全部收集！"

static func pick_npc_option(g: Node, opt: int):
	if not g.npc_menu.active: return
	var kind: String = String(g.npc_menu.kind)
	var idx: int = int(g.npc_menu.idx)
	var npc_pos: Vector3 = g.npc_menu.pos
	var label: String = String(g.npc_menu.name)
	g.npc_menu.active = false
	if opt == 0:
		var msg: String = g._pin_nearest_shard()
		g.hero.trigger_interact()
		g.fx.interact_ripple(npc_pos + Vector3.UP * 1.15, "6ef8ff")
		g.sound.play("orb", -11., 1.15)
		g.notify("%s：%s" % [label, msg], 4.2)
	elif opt == 1:
		if kind == "citizen":
			var last_h := float(g._cit_heal_cd.get(idx, -999.0))
			if g.clock - last_h < 60.0:
				g.notify("%s 刚与你共鸣过风能，请稍候 %.0f 秒再试" % [label, 60.0 - (g.clock - last_h)], 2.4)
				return
			g._cit_heal_cd[idx] = g.clock
			g.hp = minf(g.max_hp(), g.hp + 30.0)
			g.stamina = minf(100.0, g.stamina + 55.0)
			g.exhausted = false
			g.hero.trigger_wave()
			g.fx.pulse(g.hero.position + Vector3.UP * 1.0, "74ffd6", 4.2)
			g.fx.interact_ripple(npc_pos + Vector3.UP * 1.1, "ffdc86")
			g.sound.play("upgrade", -12., 1.18)
			if g.world.life: g.world.life.calm_nearby_citizens(npc_pos, 24.0)
			g.notify("%s 与你共鸣风能 · 生命 +30 / 体力 +55" % label, 3.4)
		else:
			for bf in g.duel.foes:
				if is_instance_valid(bf) and bf.hp > 0.0 and bf.has_meta("sparring_host"):
					g.notify("场上已有实战陪练机，请先击败当前对手！", 2.4)
					return
			var last_s := float(g._spar_cd.get(label, -999.0))
			if g.clock - last_s < 45.0:
				g.notify("%s 的陪练机正在充能，请稍候 %.0f 秒" % [label, 45.0 - (g.clock - last_s)], 2.4)
				return
			g._spar_cd[label] = g.clock
			var base_xz := Vector2(npc_pos.x, npc_pos.z)
			var base_ang := atan2(g.pos.y - base_xz.y, g.pos.x - base_xz.x)
			var sp_xz := Vector2.INF
			for try_i in 12:
				var ang := base_ang + (float(try_i) - 2.0) * (TAU / 12.0)
				for dist_m: float in [6.2, 8.2, 4.8]:
					var cand: Vector2 = base_xz + Vector2(cos(ang), sin(ang)) * dist_m
					var ch: float = g.world.height(cand)
					if ch <= Island.SEA + 0.5 or g.world.slope(cand).y < 0.78: continue
					if g.world.blocked(cand, ch, 0.85): continue
					if g.world.story and bool(g.world.story.resolve_prop_collision(cand, ch, 0.85).hit): continue
					if cand.distance_to(g.pos) < 3.2: continue
					sp_xz = cand
					break
				if sp_xz.is_finite(): break
			if sp_xz.is_finite():
				var bot = g.duel.spawn(-1, 0, sp_xz)
				bot.max_hp = 120.0
				bot.hp = 120.0
				bot.alert = true
				bot.set_meta("sparring_host", label)
				bot.set_meta("sparring_npc_pos", npc_pos)
				var to_bot: Vector2 = sp_xz - g.pos
				if to_bot.length_squared() > 0.2:
					g.hero.rotation.y = atan2(-to_bot.x, -to_bot.y)
				g.stamina = 100.0
				g.exhausted = false
				g.fx.pulse(bot.position + Vector3.UP * 0.6, "ffe278", 7.8)
				g.fx.burst_dir(bot.position + Vector3.UP * 0.8, Vector3.UP, "6ef8ff", 16, 1.2, 0.9)
				g.sound.play("gong", -8.0, 1.18)
				g.notify("%s 放出实战陪练机！击败赢取 +80 风币！" % label, 3.8)
			else:
				g.hp = g.max_hp()
				g.stamina = 100.
				g.award_credits(45, "%s 战术补给" % label, true, Color("ffdc86"))
	else:
		g.hero.trigger_wave()
		if g.world.life:
			g.world.life.calm_nearby_citizens(npc_pos, 26.0)
			if kind == "citizen" and idx >= 0 and idx < g.world.life.citizens.size():
				g.world.life.citizens[idx].greet_t = 1.6
				g.world.life.citizens[idx].bubble = "祝你一路顺风，风行者！"
				g.world.life.citizens[idx].bubble_time = 3.2
		g.fx.interact_ripple(npc_pos + Vector3.UP * 1.2, "84ffeb")
		g.sound.play("harp", -14., 1.22)
		g.notify("你向 %s 挥手致意" % label, 2.4)

static func world_interact_hint(g: Node) -> String:
	if g.driving or g.boating or g.arena.visible or g.party.active: return ""
	if g.riding:
		return "E    下鹿 · Shift 策鹿疾驰 (冲刺 %d/3) · 空格飞跃" % g.mount_spurs
	if g.royale and g.royale.active:
		if not g.royale.car_wrecked and g.car.visible and g.car.position.distance_to(g.hero.position) < 9.5 and g._can_board_target(g.car.position):
			return "E    驾驶" + String(g.car.chassis_label)
		if g.boat and g.boat.visible and g.boat.position.distance_to(g.hero.position) < 10.5 and g._can_board_target(g.boat.position):
			return "E    驾驶苍穹快艇"
		return ""
	if g.chemistry and g.chemistry.stasis_idx >= 0:
		return "左键 击打动能蓄力 (%d/5) · Alt / ~ 提前释放弹射!" % g.chemistry.stasis_hits
	if g.crouching and g.duel and g.hero.selected in [0, 2]:
		for foe in g.duel.foes:
			if is_instance_valid(foe) and foe.hp > 0.0 and not foe.ally and not foe.alert and foe.kind < 2:
				if g.pos.distance_to(foe.flat()) < 4.2:
					var foe_fwd := Vector2(-sin(foe.rotation.y), -cos(foe.rotation.y))
					var to_foe: Vector2 = (foe.flat() - g.pos).normalized()
					if foe_fwd.dot(to_foe) > 0.25 and g.duel.unobstructed(g.focus(), foe.center()):
						return "左键    潜行背刺 · 致命一击 ×3.5!!"
	# Exact 1:1 mirror of interact() priority so HUD E-prompt NEVER disagrees with pressing E!
	if g.car.visible and g.car.position.distance_to(g.hero.position) < 3.2 and g._can_board_target(g.car.position):
		return "E    驾驶" + String(g.car.chassis_label)
	if g.interiors:
		var ih: String = g.interiors.interact_hint(g.hero.position)
		if not ih.is_empty(): return ih
	if g.shrines:
		var shh: String = g.shrines.interact_hint(g.hero.position)
		if not shh.is_empty(): return shh
	if g.survival:
		var svh: String = g.survival.interact_hint(g.hero.position)
		if not svh.is_empty(): return svh
	if g.chemistry:
		var chh: String = g.chemistry.chest_interact_hint(g.hero.position)
		if not chh.is_empty(): return chh
	if g.world.ecology:
		var sg_hi: int = g.world.ecology.nearest_stag(g.hero.position, 5.2)
		if sg_hi >= 0 and g._can_board_target(g.world.ecology.stags[sg_hi].pos as Vector3):
			var sgh: String = g.world.ecology.stag_interact_hint(g.hero.position, g.crouching or g.stealth_hidden)
			if not sgh.is_empty(): return sgh
	if g.wanted:
		var pi_h: int = g.wanted.nearest_cruiser(g.hero.position, 5.8)
		if pi_h >= 0 and g._can_board_target((g.wanted.cruisers[pi_h].node as Node3D).position):
			return "E    劫持「镜海警用截击车」· 实车警笛巡航"
	if g.world.story:
		var sh: String = g.world.story.interact_hint(g.hero.position)
		if not sh.is_empty(): return sh
		var tc: Dictionary = g.world.story.nearest_traffic_car(g.hero.position, 5.4)
		if tc.get("ok", false) and g._can_board_target(Vector3(tc.get("pos", g.hero.position))):
			return "E    征用「%s」· 立即驾驶并同步车漆" % String(tc.label)
	if g.world.ecology:
		var npc_idx: int = g.world.ecology.nearest_npc(g.hero.position, 6.5)
		if npc_idx >= 0: return "E    与 %s 交谈" % String(g.world.ecology.npcs[npc_idx].title)
	if g.world.life and not g.aim and not g.hero.action_active and not g.duel.danger:
		var cit_idx: int = g.world.life.nearest_citizen(g.hero.position, 4.4)
		if cit_idx >= 0 and int(g.world.life.citizens[cit_idx].state) == 0:
			return "E    与市民「%s」搭话" % String(g.world.life.citizens[cit_idx].name)
	if g.world.ecology:
		if g.world.ecology.nearest_campfire(g.hero.position, 5.2).is_finite(): return "E    篝火歇息  ·  恢复生命与体力"
	if g.world.nearest_plaza_bench(g.hero.position, 3.6).is_finite():
		return "E    广场长椅小憩  ·  恢复体力与生命"
	if not g.swimming and not g.climbing and g.world.find_tree_trunk(g.pos, g.altitude + 0.5, 1.05).get("hit", false):
		return "E    攀爬树干（或跳向树干直接抓爬 · W/S上下 A/D绕树）"
	if g.car.visible and g.car.position.distance_to(g.hero.position) < 8.4 and g._can_board_target(g.car.position):
		return "E    驾驶" + String(g.car.chassis_label)
	if g.boat and g.boat.visible and g.boat.position.distance_to(g.hero.position) < 10.5 and g._can_board_target(g.boat.position):
		return "E    驾驶苍穹快艇"
	if g.chemistry and g.chemistry.grabbed_idx < 0 and not g.climbing:
		var gi: int = g.chemistry.find_grabbable(g.camera.global_position, -g.camera.global_basis.z, 12.0)
		if gi >= 0:
			return "Y    念力抓取「%s」 · 操控 / 左键投掷" % g.chemistry.obj_label(String(g.chemistry.objects[gi].kind))
	return ""
