extends RefCounted
## Layer 3 Skywake HUD Gameplay Overlay Layer (Vitals, Stamina/O2 Wheels, Toasts, Weapon Wheel, Boss Bars).
## Extracted from hud.gd to enforce the <= 1,200 LOC module ceiling with zero API change.

const Terrain = preload("res://games/skywake/terrain.gd")
const Avatar = preload("res://avatar.gd")
const Arena = preload("res://arena.gd")
const Field = preload("res://games/arena_coop/expedition.gd")
const AimAssist = preload("res://platform/input/mobile_aim_assist.gd")


static func draw_gameplay(h) -> void:
	var game = h.game
	h.draw_texture_rect(h.shade, Rect2(0, 0, h.size.x, 88), false)
	h.draw_texture_rect(h.footing, Rect2(0, h.size.y - 184, 390, 184), false)
	if game.red_edge > 0. or not game.damage_arcs.is_empty():
		h.damage_cue()
	if game.bullet_time > 0.:
		var b_fade: float = clampf(game.bullet_time / 0.35, 0., 1.) * (.28 if game.reduced_motion else .62)
		h.draw_texture_rect(h.chrono_vignette, Rect2(Vector2.ZERO, h.size), false, Color(h.WHITE, b_fade))
	if float(game.counter_ready) > 0.02 and not game.driving and not game.reduced_motion:
		var cr_a := clampf(float(game.counter_ready) * 0.65, 0.0, 0.55) * (0.65 + 0.35 * sin(h.animation * 15.0))
		var cr_w := 8.0
		var cr_col := Color(h.GOLD.r, h.GOLD.g, h.GOLD.b, cr_a)
		h.draw_rect(Rect2(0.0, 0.0, h.size.x, cr_w), cr_col)
		h.draw_rect(Rect2(0.0, h.size.y - cr_w, h.size.x, cr_w), cr_col)
	var in_br: bool = game.royale != null and game.royale.active
	if in_br and bool(game.royale.inventory_open):
		# Clean top-priority modal: suppress active HUD clutter & toasts underneath so ZERO border collisions occur!
		RoyaleInventoryHUD.draw_inventory_panel(h)
		return
	if in_br:
		RoyaleInventoryHUD.draw_optics_and_fx(h)
	if in_br and float(game.royale.shield_break_flash) > 0.01:
		var sbf: float = clampf(float(game.royale.shield_break_flash) / 0.50, 0.0, 1.0)
		var b_col := Color(0.36, 0.94, 1.0, 0.58 * sbf).lerp(Color(1.0, 0.34, 0.28, 0.55 * sbf), 1.0 - sbf)
		var bw_s := 14.0 * sbf + 4.0
		h.draw_rect(Rect2(0.0, 0.0, h.size.x, bw_s), b_col)
		h.draw_rect(Rect2(0.0, h.size.y - bw_s, h.size.x, bw_s), b_col)
		h.draw_rect(Rect2(0.0, bw_s, bw_s, h.size.y - bw_s * 2.0), b_col)
		h.draw_rect(Rect2(h.size.x - bw_s, bw_s, bw_s, h.size.y - bw_s * 2.0), b_col)
	if in_br and game.royale.storm_edge > 0.02:
		var sf: float = float(game.royale.storm_edge) * (0.45 + 0.18 * sin(h.animation * 6.0))
		h.draw_texture_rect(h.storm_vignette, Rect2(Vector2.ZERO, h.size), false, Color(h.WHITE, sf))
		var warn := "[!] 已进入电磁风暴圈  ·  速向安全白圈撤离"
		var ww: float = h.ui.get_string_size(warn, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x + 36.
		var wr := Rect2(h.center.x - ww * 0.5, 96., ww, 34.)
		h.draw_rect(wr, Color("48146ce2"))
		h.draw_rect(wr, Color("d882ff"), false, 1.4)
		h.text(warn, Vector2(h.center.x, 119.), 16, h.WHITE, 1, h.ui, 1)
	elif in_br and game.royale.alive_count() <= 5 and game.royale.final_slowmo <= 0.0:
		var hb: float = 0.14 + 0.12 * sin(h.animation * 8.0)
		h.draw_rect(Rect2(Vector2.ZERO, Vector2(h.size.x, 10.)), Color(1.0, 0.44, 0.22, hb))
		h.draw_rect(Rect2(Vector2(0., h.size.y - 10.), Vector2(h.size.x, 10.)), Color(1.0, 0.44, 0.22, hb))
		h.text("决赛圈 · 仅剩 %d 人!" % game.royale.alive_count(), Vector2(h.center.x, 98.), 15, Color("ffbe68"), 1, h.ui, 1)
	var hp_ratio: float = clampf(game.hp / game.max_hp(), 0., 1.)
	var active_combat: bool = in_br or game.duel.danger or hp_ratio < 0.99 or game.stamina < 98. or game.dodge_cooldown > 0. or game.counter_ready > 0. or game.arena.visible or game.party.active
	var want_vital := 1.0 if active_combat else 0.78
	h.calm_alpha = lerpf(h.calm_alpha, want_vital, 0.14)
	var show_vitals: bool = in_br or not game.driving or hp_ratio < 0.98 or game.red_edge > 0.
	if show_vitals or not game.driving:
		var tl_h := 134. if not game.driving else (82. if show_vitals else 40.)
		var tl_y := 16. if in_br else 26.
		var tl_box := Rect2(28., tl_y, 294. if in_br else 246., tl_h)
		h.draw_rect(tl_box, Color(0.025, 0.075, 0.125, (0.78 if in_br else 0.62) * h.calm_alpha))
		h.draw_rect(Rect2(tl_box.position, Vector2(3.0, tl_box.size.y)), Color(h.MINT, 0.72 * h.calm_alpha))
		h.draw_rect(tl_box, Color(h.MILK, 0.14 * h.calm_alpha), false, 1.0)
	if show_vitals:
		var va: float = h.calm_alpha
		if in_br:
			var sh_ratio: float = clampf(game.royale.shield / maxf(1.0, game.royale.max_shield), 0., 1.)
			var raw_at := int(game.royale.armor_tier)
			var sh_col := Color("607080") if raw_at <= 0 else (Color("6cf8ff") if raw_at == 1 else (Color("e0a4ff") if raw_at == 2 else Color("ffe278")))
			for si in 4:
				var sseg := Rect2(42. + si * 43.5, 24., 39.5, 7.)
				h.draw_rect(sseg, Color(0.02, 0.08, 0.14, 0.78))
				var samt := clampf(sh_ratio * 4. - si, 0., 1.) if raw_at > 0 else 0.0
				if samt > 0.:
					h.draw_rect(Rect2(sseg.position, Vector2(sseg.size.x * samt, sseg.size.y)), sh_col)
				h.draw_rect(sseg, Color(sh_col, 0.52), false, 1.)
			var lv_pill := Rect2(218., 19., 92., 18.)
			h.draw_rect(lv_pill, Color(0.02, 0.06, 0.11, 0.86))
			h.draw_rect(lv_pill, Color(sh_col, 0.62), false, 1.0)
			var lv_txt := ("无甲 000" if raw_at <= 0 else ("Lv%d %03d" % [clampi(raw_at, 1, 3), roundi(game.royale.shield)]))
			h.text(lv_txt, Vector2(264., 33.), 13, sh_col, 1, h.ui if raw_at <= 0 else h.letters, 2)
		var hp_col := Color("58f3c6", va) if hp_ratio > .55 else (Color(h.GOLD, va) if hp_ratio > .28 else Color("ff5c5c", va))
		for i in 6:
			var seg := Rect2(42. + i * 29., 40., 25., 8.)
			h.draw_rect(seg, Color(0.02, 0.08, 0.13, 0.62 * va))
			var amount := clampf(hp_ratio * 6. - i, 0., 1.)
			if amount > 0.:
				h.draw_rect(Rect2(seg.position, Vector2(seg.size.x * amount, seg.size.y)), hp_col)
			h.draw_rect(seg, Color(h.MILK, .22 * va), false, 1.)
		h.text("%03d" % ceili(game.hp), Vector2(224, 49), 15, Color(h.WHITE, va), 0, h.letters, 1)
		if not game.driving:
			h.bar(Vector2(42, 62), 172., game.stamina / 100., Color(h.GOLD if game.exhausted else h.MINT, va), 3.2)
			var threshold: float = 42. + 1.72 * game.DASH_COST
			h.stroke(Vector2(threshold, 58), Vector2(threshold, 66), Color(h.INK, va), 2.2)
			h.stroke(Vector2(threshold, 59), Vector2(threshold, 65), Color(h.WHITE, va), 1.1)
	if in_br:
		h.text("苍穹吃鸡  ·  " + Terrain.MAP_SHORT[game.world.map_id], Vector2(42, 88), 14, h.GOLD, 0, h.ui, 1)
	elif game.duo.active:
		var role := "房主" if game.duo.hosting else "队员"
		if game.duo.bot:
			role = "AI 队友  " + Avatar.RUNNERS[game.duo.partner_runner]
		elif game.duo.bot_on_leave:
			role += "  ·  AI 候补"
		h.text("共享生命  ·  " + role, Vector2(42, 90), 15, h.MINT, 0, h.ui, 1)
	elif game.party.active:
		h.text("行者 %02d  ·  击破 %d" % [game.party.seat + 1, game.duel.defeated], Vector2(42, 90), 15, h.MINT, 0, h.ui, 1)
	elif game.arena.visible:
		h.text("击破  %02d" % game.duel.defeated, Vector2(42, 90), 15, h.MILK, 0, h.ui, 1)
	else:
		var compact_drive: bool = game.driving and not show_vitals
		var res_y := 46. if compact_drive else 88.
		var cr_txt := "%d 币" % game.progress.credits
		if compact_drive:
			var cr_w: float = h.ui.get_string_size(cr_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
			var cpill := Rect2(26., 24., maxf(178., 128. + cr_w), 34.)
			h.draw_rect(cpill, Color("061320bc"))
			h.draw_rect(Rect2(cpill.position, Vector2(3.0, cpill.size.y)), h.MINT)
			h.draw_rect(cpill, Color(h.MILK, 0.20), false, 1.0)
		h.diamond(Vector2(48, res_y - 5.), 5.5, Color(h.INK, .75))
		h.diamond(Vector2(48, res_y - 5.), 3.8, h.MINT)
		h.text("%02d/24" % game.progress.shards.size(), Vector2(61, res_y), 13, Color(h.MILK, .94), 0, h.letters, 1)
		h.diamond(Vector2(126, res_y - 5.), 5.5, Color(h.INK, .75))
		h.diamond(Vector2(126, res_y - 5.), 3.8, h.GOLD)
		h.text(cr_txt, Vector2(139, res_y), 13, h.GOLD, 0, h.ui, 1)
	if not game.driving and not in_br:
		var va: float = h.calm_alpha
		var wind: float = game.duel.wind
		var p := Vector2(56., 126.)
		h.draw_circle(p, 15., Color(0.02, 0.08, 0.13, 0.62 * va))
		h.draw_arc(p, 14., -PI * .5, TAU * wind * .01 - PI * .5, 36, Color(h.GOLD, va), 2.0, true)
		h.text("风" if game.is_mobile_ui() else "F", p + Vector2(0, 5), 14, Color(h.WHITE, va), 1, h.ui if game.is_mobile_ui() else h.letters, 0)
		h.text("天风破" if wind >= 100. else "%d%%" % floori(wind), p + Vector2(23, 5), 14, Color(h.GOLD, va), 0, h.ui, 1)
		if not game.swimming:
			var ready_ratio: float = 1. - game.dodge_cooldown / game.DASH_COOLDOWN
			var tint := Color(h.MINT if game.stamina >= game.DASH_COST else h.GOLD, va)
			var label := "瞬步"
			if game.stamina < game.DASH_COST:
				label = "体力不足"
			elif game.dodge_cooldown > 0.:
				label = "%.1fs" % (ceilf(game.dodge_cooldown * 10.) * .1)
			p.x += 108.
			h.draw_circle(p, 15., Color(0.02, 0.08, 0.13, 0.62 * va))
			h.draw_arc(p, 14., -PI * .5, TAU * ready_ratio - PI * .5, 36, tint, 2.0, true)
			h.text("闪" if game.is_mobile_ui() else "Q", p + Vector2(0, 5), 14, Color(h.WHITE, va), 1, h.ui if game.is_mobile_ui() else h.letters, 0)
			h.text(label, p + Vector2(23, 5), 14, tint, 0, h.ui, 1)
		var feet: Vector3 = game.party.field.local.feet() if game.party.active else game.hero.position
		var protection: float = game.duel.ward_remaining(feet)
		if protection > 0.:
			h.text("潮生守护   %.1f s" % protection, Vector2(42, 174), 15, h.MINT, 0, h.ui, 1)
			h.bar(Vector2(42, 184), 148., protection / game.duel.WARD_DURATION, h.MINT, 3.)
	var speed: float = (1. if game.car.boosting else 0.) if game.driving else maxf(game.dodge * 4., game.duel.tempest)
	if in_br and game.royale.dropping and (game.keys.has(KEY_SHIFT) or game.touch_sprint):
		speed = maxf(speed, 0.65)
	if speed > .01 and not game.reduced_motion:
		h.rush(speed)
	if game.world.underwater_active:
		h.underwater_overlay()
	var br_8x_scoped: bool = in_br and game.aim and not game.royale.dropping and game.royale.active_optic() == "x8" and game.camera and game.camera.current
	if not br_8x_scoped:
		h.compass()
	h.objective()
	# Dedicated AAA Sky-Drop Altimeter Telemetry Bar during Battle Royale Parafoil Descent
	if in_br and game.royale.dropping:
		var alt_m := maxi(0, roundi(game.altitude - Terrain.SEA))
		var v_spd := roundi(absf(game.vertical) + (13.0 if (game.keys.has(KEY_SHIFT) or game.touch_sprint) else 5.4))
		var drop_bar := Rect2(h.center.x - 186., 96., 372., 44.)
		h.chamfer_panel(drop_bar, Color("061624d8"), Color(h.MINT, 0.72), h.GOLD, false, 7.0)
		h.text("ALT  +%03d m   ·   DESCENT %02d M/S" % [alt_m, v_spd], Vector2(h.center.x, drop_bar.position.y + 19.), 14, h.GOLD, 1, h.letters, 1)
		var drop_tip := "左摇杆滑翔选点 · 点「地图」查看航线与安全区" if game.is_mobile_ui() else "WASD 滑翔选点  ·  Shift 俯冲加速  ·  Tab 战术地图"
		h.text(drop_tip, Vector2(h.center.x, drop_bar.position.y + 36.), 12, h.MILK, 1, h.ui, 0)
	var anchor: Vector2 = Vector2(h.size.x - 94., 234.) if game.is_mobile_ui() else Vector2(h.size.x - 132, h.size.y - 139)
	h.radar(anchor)
	if not game.riding and not (in_br and game.royale.dropping):
		h.weapon()
	var br_scoped: bool = in_br and game.aim and not game.royale.dropping and (game.royale.active_optic() in ["x4", "x8", "reddot"])
	if not br_scoped and not game.swimming and not game.riding and ((not game.driving and (game.aim or game.fire or (in_br and not game.royale.dropping and not game.royale.inventory_open) or game.duel.charge > 0. or game.duel.hit_mark > 0. or game.arena.visible or (game.chemistry != null and game.chemistry.grabbed_idx >= 0))) or (game.driving and game.aim and not game.racing)):
		h.crosshair()
	elif br_scoped:
		const RadarLayer = preload("res://games/skywake/hud_radar_layer.gd")
		RadarLayer.draw_hit_feedback(h)
	var show_stam_wheel: bool = not game.driving and not game.boating and (game.climbing or game.aerial_focus or game.gliding or game.stamina < 99.0 or game.exhausted)
	var show_o2_wheel: bool = not game.driving and not game.boating and (game.oxygen < 99.5 or (game.swimming and game.altitude < Terrain.SEA - 1.50))
	if show_stam_wheel or show_o2_wheel:
		var w_c := Vector2(h.center.x + 86.0, h.center.y - 22.0)
		if game.camera and game.hero and not game.camera.is_position_behind(game.hero.position + Vector3.UP * 1.55):
			var sp: Vector2 = game.camera.unproject_position(game.hero.position + Vector3.UP * 1.55) + Vector2(62.0, -14.0)
			w_c = Vector2(clampf(sp.x, 120.0, h.size.x - 160.0), clampf(sp.y, 120.0, h.size.y - 160.0))
		if show_stam_wheel:
			var st_r := clampf(game.stamina / 100.0, 0.0, 1.0)
			var st_col: Color = Color("64f8ff") if game.aerial_focus else (h.RED if (st_r < 0.25 or game.exhausted) else (h.GOLD if st_r < 0.50 else h.MINT))
			h.draw_arc(w_c, 18.0, 0.0, TAU, 28, Color(h.INK, 0.82), 7.5, true)
			h.draw_arc(w_c, 18.0, -PI * 0.5, -PI * 0.5 + TAU * st_r, 28, st_col, 4.4, true)
			if game.aerial_focus or game.climbing:
				h.text("凌空" if game.aerial_focus else "攀爬", w_c + Vector2(0.0, 32.0), 12, st_col, 1, h.ui, 1)
		if show_o2_wheel:
			var o2_c := w_c + (Vector2(44.0, 0.0) if show_stam_wheel else Vector2.ZERO)
			var o2_r := clampf(game.oxygen / 100.0, 0.0, 1.0)
			var o2_col := Color("ff5c4c") if o2_r < 0.25 else Color("68f0ff")
			h.draw_arc(o2_c, 16.0, 0.0, TAU, 26, Color(h.INK, 0.82), 6.5, true)
			h.draw_arc(o2_c, 16.0, -PI * 0.5, -PI * 0.5 + TAU * o2_r, 26, o2_col, 4.0, true)
			h.text("O2", o2_c + Vector2(0.0, 5.0), 12, o2_col, 1, h.letters, 1)
	var hint := ""
	if game.party.active:
		var field: Field = game.party.field
		if field.local.hp <= 0.:
			hint = "重新集结  ·  %d 秒" % ceili(field.local.respawn)
		elif field.roaming:
			if game.can_light() >= 0:
				hint = "E  点亮风塔  ·  全队共享"
			elif field.elapsed < 12.:
				hint = "M  查看队友和传送点    ·    清除守卫，点亮六塔"
		elif field.elapsed < 12. and field.can_order(field.local.side):
			hint = "Z  跟随    X  集火    C  守点    V  自主"
	elif game.duo.active:
		hint = h.duo_hint()
	elif game.arena.visible:
		if game.arena.interval > 0.:
			hint = "补给完成   ·   下一波 %d" % ceili(game.arena.interval)
		elif game.arena.match_id == Arena.Match.TEAM and not game.duel.allies.is_empty():
			hint = "Z  跟随    X  集火    C  守点    V  自主"
		elif game.arena.elapsed < 6.:
			hint = "左键  攻击    右键  瞄准    Q  闪避    F  天风破"
	elif game.racing:
		if game.wrong_way():
			hint = "正在远离 %02d 号光门     ·     U  返回赛道" % (game.gate + 1)
		elif game.lap_time < 6. or absf(game.car.speed) < 3.:
			hint = "空格  漂移     Shift  超频     U  返回赛道     R  退赛"
	elif game.boating:
		hint = "WASD 破浪航行  ·  Shift 水翼推进  ·  E 离艇"
	elif game.driving:
		if game.aim and not game.racing:
			hint = "左键 车载射击（可打爆警车轮胎/击落直升机） · 松开右键 恢复巡航"
		else:
			hint = "空格 上升  ·  Q 下降  ·  Shift 推进  ·  F 收翼" if game.car.aero_mode else ("右键+左键 车载射击  ·  左键 喇叭  ·  空格 漂移  ·  Shift 氮气  ·  F 展翼" if game.clock < 16. else "")
	elif game.climbing:
		hint = "WASD 自由攀爬  ·  空格 攀跃加速  ·  Q 松手滑翔"
	elif game.chemistry and game.chemistry.grabbed_idx >= 0:
		hint = "左键 念力投掷冲击  ·  Y 轻放物体  ·  移动视角操控轨迹"
	elif game.can_light() >= 0:
		hint = "E    点亮风塔"
	else:
		var br_crate_p: String = game.royale.nearest_unopened_crate_prompt() if (in_br and not game.royale.dropping) else ""
		var wh: String = game.world_interact_hint()
		if not br_crate_p.is_empty():
			hint = br_crate_p
		elif not wh.is_empty():
			hint = wh
		elif game.swimming:
			hint = "V 召唤快艇  ·  C 下潜  ·  空格 上浮  ·  Shift 潜航加速" if game.altitude > Terrain.SEA - 1.2 else "空格 上浮  ·  C 继续下潜  ·  Shift 潜航加速"
		elif game.gliding and not (in_br and game.royale.dropping):
			hint = "按住空格 持续滑翔  ·  Shift 俯冲加速  ·  松开空格 收翼"
		elif not in_br and game.clock < 14. and not game.duel.danger:
			hint = "空格 滑翔   ·   V 召车   ·   Z 改装   ·   F1 帮助"
	var mob_h: bool = game.is_mobile_ui()
	if mob_h:
		if hint.begins_with("WASD") or hint.begins_with("空格 ") or hint.begins_with("按住空格") or hint.begins_with("V 召唤") or hint.begins_with("左键 ") or hint.begins_with("右键+左键") or hint.begins_with("Z ") or hint.begins_with("M ") or hint.begins_with("Y "):
			hint = ""
		elif "U  返回赛道" in hint:
			hint = hint.replace("U  返回赛道", "点「回赛道」返回")
		elif hint.begins_with("E "):
			hint = AimAssist.strip_key_prefix(hint)
	var has_comms: bool = not in_br and not game.racing and game.world.story != null and not game.world.story.active_line.is_empty() and not game.arena.visible and not game.party.active
	var has_banner: bool = not in_br and game.world.story != null and game.world.story.banner_timer > 0.0 and not game.arena.visible and not game.party.active
	var urgent: bool = game.duo.active and game.duo.trial.exposed_to_blast(game.hero.position)
	var show_hint: bool = not hint.is_empty() and not bool(game.npc_menu.active) and (not has_comms or urgent or hint.begins_with("E ") or mob_h)
	if show_hint:
		var w: float = h.ui.get_string_size(hint, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
		var root := Vector2(h.center.x, h.size.y - (176. if has_comms else (156. if mob_h else 56.)))
		var box := Rect2(root - Vector2(w * .5 + 20, 20), Vector2(w + 40, 30))
		h.draw_rect(box, Color("7a2030e2") if urgent else Color("0614209e"))
		h.draw_rect(box, Color(h.GOLD if urgent else Color(h.MINT, .34)), false, 1.)
		h.text(hint, root, 14, h.GOLD if game.wrong_way() else h.MILK, 1, h.ui, 0)
	if has_comms:
		h.story_comms(game.world.story)
	if game.npc_menu.active and not game.driving and not game.boating and not game.arena.visible:
		var m_opts: Array = game.npc_menu.opts
		var m_w := 356.0
		var m_h := 38.0 + m_opts.size() * 29.0
		var m_pos := Vector2(h.center.x - m_w * 0.5, h.size.y - (152.0 if has_comms else 84.0) - m_h)
		var m_box := Rect2(m_pos, Vector2(m_w, m_h))
		h.draw_rect(m_box, Color("061522e6"))
		h.draw_rect(m_box, Color(h.MINT, 0.74), false, 1.3)
		h.draw_rect(Rect2(m_pos, Vector2(4.0, m_h)), h.GOLD)
		h.draw_rect(Rect2(m_pos.x + 4.0, m_pos.y + 29.0, m_w - 8.0, 1.0), Color(h.MINT, 0.24))
		h.text(String(game.npc_menu.name), m_pos + Vector2(14.0, 20.0), 13, h.GOLD, 0, h.ui, 0)
		h.text("点选选项 · 点外部关闭" if mob_h else "1/2/3 选择 · ESC 关闭", m_pos + Vector2(m_w - 12.0, 20.0), 11, Color(h.MILK, 0.68), 2, h.ui, 0)
		for oi in m_opts.size():
			var oy := m_pos.y + 50.0 + float(oi) * 29.0
			var kcap := Rect2(m_pos.x + 12.0, oy - 15.0, 22.0, 20.0)
			h.draw_rect(kcap, Color(h.MINT, 0.22))
			h.draw_rect(kcap, Color(h.MINT, 0.65), false, 1.0)
			h.text(str(oi + 1), Vector2(m_pos.x + 23.0, oy), 13, h.MINT, 1, h.letters, 0)
			h.text(String(m_opts[oi]), Vector2(m_pos.x + 42.0, oy), 13, h.MILK, 0, h.ui, 0)
	if has_banner:
		h.story_banner(game.world.story)
	if game.world.story != null and game.world.story.radio_toast_timer > 0.0 and game.driving:
		h.radio_dial_toast(game.world.story)
	var active_boss_bar := false
	var show_boss_hud: bool = not game.party.active and not in_br and not (game.duo and game.duo.active)
	if show_boss_hud:
		if game.events and not game.arena.visible and not game.events.active_boss.is_empty():
			var ab0 = game.events.active_boss.get("foe")
			if is_instance_valid(ab0) and ab0.hp > 0.0:
				active_boss_bar = true
		if not active_boss_bar:
			for sfoe0 in game.duel.foes:
				if is_instance_valid(sfoe0) and sfoe0.hp > 0.0 and sfoe0.kind == 2 and (sfoe0.site == 5 or game.arena.visible) and sfoe0.position.distance_to(game.hero.position) < 95.0:
					active_boss_bar = true
					break
	var top_banner_busy: bool = active_boss_bar or (float(game.ach_toast_timer) > 0.0 and not in_br) or (game.missions != null and float(game.missions.pass_banner_t) > 0.0 and not in_br) or (game.boss_intro_timer > 0.0)
	if not in_br and not game.arena.visible and not game.party.active and not top_banner_busy:
		var pill_y := 104.0
		if game.events and game.events.city_circuit.get("active", false):
			var cc: Dictionary = game.events.city_circuit
			var c_label := "镜海霓虹巡回赛  ·  光门 %d/%d  ·  %s" % [int(cc.gate) + 1, (cc.gates as Array).size(), game.clock_text(float(cc.time))]
			var cw: float = h.ui.get_string_size(c_label, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x + 30.0
			var cbox := Rect2(h.center.x - cw * 0.5, pill_y, cw, 28.0)
			h.chamfer_panel(cbox, Color("071826cc"), Color(h.MINT, 0.72), h.MINT, false, 6.0)
			h.text(c_label, Vector2(h.center.x, pill_y + 19.0), 14, h.GOLD, 1, h.ui, 0)
			pill_y += 34.0
		if game.shrines != null and game.shrines.has_method("active_ring_timer"):
			var rt: Dictionary = game.shrines.active_ring_timer()
			if not rt.is_empty():
				var r_lbl := "神庙疾风试炼  ·  光环 %d/%d  ·  %.1fs" % [int(rt.hit), int(rt.total), float(rt.left)]
				var rw_s: float = h.ui.get_string_size(r_lbl, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x + 30.0
				var rbox_s := Rect2(h.center.x - rw_s * 0.5, pill_y, rw_s, 28.0)
				h.chamfer_panel(rbox_s, Color("061826d4"), Color("64f8ff", 0.78), Color("64f8ff"), false, 6.0)
				h.text(r_lbl, Vector2(h.center.x, pill_y + 19.0), 14, h.GOLD if float(rt.left) > 5.0 else Color("ff7868"), 1, h.ui, 0)
				pill_y += 34.0
		var btimer: float = float(game.city_buff_timer)
		if btimer > 0.0:
			var blabel := "都市特调疾风加速  ·  %ds" % ceili(btimer)
			var bw: float = h.ui.get_string_size(blabel, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x + 26.0
			var bbox := Rect2(h.center.x - bw * 0.5, pill_y, bw, 24.0)
			h.chamfer_panel(bbox, Color("091a24b8"), Color(h.GOLD, 0.62), h.GOLD, false, 5.0)
			h.text(blabel, Vector2(h.center.x, pill_y + 17.0), 13, h.GOLD, 1, h.ui, 0)
			pill_y += 30.0
		if game.interiors and not game.interiors.current_interior.is_empty():
			var in_name: String = game.interiors.current_interior
			var in_sub: String = game.interiors.current_interior_sub
			var iw: float = maxf(h.ui.get_string_size(in_name, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x, h.ui.get_string_size(in_sub, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x) + 36.0
			var ibox := Rect2(h.center.x - iw * 0.5, pill_y, iw, 44.0)
			h.chamfer_panel(ibox, Color("071522dc"), Color(h.GOLD, 0.72), h.GOLD, false, 7.0)
			h.text(in_name, Vector2(h.center.x, pill_y + 19.0), 15, h.GOLD, 1, h.ui, 0)
			h.text(in_sub, Vector2(h.center.x, pill_y + 36.0), 12, Color(h.MILK, 0.88), 1, h.ui, 0)
	var has_claw_l: bool = mob_h and is_instance_valid(game.mobile_hud) and int(game.mobile_hud.overlays.editor.layout_preset) >= 1 and not game.driving and not game.boating
	var rail_y: float = maxf(h.size.y * 0.30, maxf(274.0 if game.world.underwater_active else 0.0, 290.0 if has_claw_l else 0.0))
	var rail_max_y: float = h.size.y - 208.0
	if not in_br and not game.arena.visible and not game.party.active and not game.duo.active and not game.racing and (game.wanted == null or int(game.wanted.stars) <= 0) and (game.missions == null or String(game.missions.active_job).is_empty()) and game.world != null and game.world.story != null:
		var ftue_i: int = game.world.story.ftue_active_index()
		if ftue_i >= 0 and rail_y + 56. <= rail_max_y:
			var fstep: Dictionary = game.world.story.FTUE_STEPS[ftue_i]
			var fdone: int = game.world.story.ftue_done_count()
			var fbox := Rect2(42., rail_y, 290., 54.)
			h.chamfer_panel(fbox, Color("071826dc"), Color(h.MINT, 0.72), h.GOLD, false, 6.0)
			h.text("新手启航 %d/5 · %s" % [fdone + 1, String(fstep.title)], Vector2(56., rail_y + 20.), 13, h.GOLD, 0, h.ui, 1)
			for fi in 5:
				var f_done_i: bool = (int(game.world.story.ftue_mask) & (1 << fi)) != 0
				var f_col: Color = h.GOLD if f_done_i else (h.MINT if fi == ftue_i else Color(h.MILK, 0.24))
				h.diamond(Vector2(fbox.end.x - 16. - float(4 - fi) * 14., rail_y + 15.), 4.5 if fi == ftue_i else 3.6, f_col, f_done_i or fi == ftue_i)
			var f_desc := String(fstep.mob if mob_h else fstep.goal) + "  (+50币)"
			h.text(f_desc, Vector2(56., rail_y + 41.), 12, h.WHITE, 0, h.ui, 1)
			rail_y += 62.
	if game.missions and not String(game.missions.active_job).is_empty() and not in_br:
		var ms = game.missions
		var m_box := Rect2(42., rail_y, 286., 48.)
		h.draw_rect(m_box, Color("071522de"))
		h.draw_rect(m_box, Color(h.GOLD, 0.85), false, 1.3)
		h.draw_rect(Rect2(m_box.position, Vector2(4.0, m_box.size.y)), h.GOLD)
		h.text("镜海派单 · %s" % String(ms.title), Vector2(56., rail_y + 19.), 13, h.GOLD, 0, h.ui, 1)
		h.text("%.1fs" % float(ms.timer), Vector2(m_box.end.x - 12., rail_y + 19.), 13, h.WHITE if float(ms.timer) > 12.0 else Color("ff5c4c"), 2, h.letters, 1)
		h.text(String(ms.objective), Vector2(56., rail_y + 39.), 13, h.WHITE, 0, h.ui, 1)
		rail_y += 56.
	if game.riding and not in_br:
		var r_box := Rect2(42., rail_y, 232., 30.)
		h.draw_rect(r_box, Color("061922d8"))
		h.draw_rect(r_box, Color("68ffbe", 0.78), false, 1.2)
		h.draw_rect(Rect2(r_box.position, Vector2(3.5, r_box.size.y)), Color("68ffbe"))
		h.text("骑乘「风屿灵鹿」· 冲刺", Vector2(54., rail_y + 20.), 13, Color("68ffbe"), 0, h.ui, 1)
		for spi in 3:
			h.diamond(Vector2(210. + float(spi) * 18., rail_y + 15.), 5.5, h.GOLD if spi < int(game.mount_spurs) else Color(h.MILK, 0.22), spi < int(game.mount_spurs))
		rail_y += 37.
	if game.shield_surfing and not in_br:
		var sf_txt := ("◈ 踏盾滑坡 · %d KM/H  (点「跳跃」跃起 · 点「蹲伏」收盾)" if game.is_mobile_ui() else "◈ 踏盾滑坡 · %d KM/H  (空格跃起 · Ctrl 收盾)") % roundi(float(game.surf_speed) * 3.6)
		var sf_w: float = h.ui.get_string_size(sf_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x + 28.
		var sf_box := Rect2(42., rail_y, sf_w, 28.)
		h.draw_rect(sf_box, Color("061822d8"))
		h.draw_rect(sf_box, Color("5ef8ff", 0.80), false, 1.2)
		h.draw_rect(Rect2(sf_box.position, Vector2(3.5, sf_box.size.y)), Color("5ef8ff"))
		h.text(sf_txt, Vector2(54., rail_y + 19.), 13, Color("5ef8ff"), 0, h.ui, 1)
		rail_y += 35.
	if game.chemistry and int(game.chemistry.stasis_idx) >= 0 and not in_br:
		var st_txt2 := "◎ 时间静止 %.1fs · 动能蓄力 %d / 5  (左键击打 · Alt 释放)" % [float(game.chemistry.stasis_t), int(game.chemistry.stasis_hits)]
		var st_w2: float = h.ui.get_string_size(st_txt2, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x + 28.
		var st_box2 := Rect2(42., rail_y, st_w2, 28.)
		h.draw_rect(st_box2, Color("141206dc"))
		h.draw_rect(st_box2, Color("ffe048", 0.86), false, 1.3)
		h.draw_rect(Rect2(st_box2.position, Vector2(3.5, st_box2.size.y)), Color("ffe048"))
		h.text(st_txt2, Vector2(54., rail_y + 19.), 13, Color("ffe048"), 0, h.ui, 1)
		rail_y += 35.
	if game.crouching and not game.driving and not game.boating and not in_br:
		var st_hid: bool = bool(game.stealth_hidden)
		var st_col: Color = h.MINT if st_hid else Color("8ce8ff")
		var st_txt := "◎ 隐匿中 · 侦测 -65% · 背刺 ×3.5" if st_hid else ("○ 潜行蹲伏 · 接近草丛隐匿 (点「蹲伏」起身)" if game.is_mobile_ui() else "○ 潜行蹲伏 · 接近草丛隐匿 (Ctrl 起身)")
		var st_w: float = h.ui.get_string_size(st_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x + 28.
		var st_box := Rect2(42., rail_y, st_w, 28.)
		h.draw_rect(st_box, Color("061822d8"))
		h.draw_rect(st_box, Color(st_col, 0.76), false, 1.2)
		h.draw_rect(Rect2(st_box.position, Vector2(3.5, st_box.size.y)), st_col)
		h.text(st_txt, Vector2(54., rail_y + 19.), 13, st_col, 0, h.ui, 1)
		rail_y += 35.
	if game.counter_ready > 0. and not game.driving:
		var pulse_c: float = 0.72 + 0.28 * sin(h.animation * 14.)
		var badge := Rect2(42., rail_y, 204., 30.)
		h.draw_rect(badge, Color(0.04, 0.14, 0.20, 0.86))
		h.draw_rect(badge, Color(h.GOLD, 0.88 * pulse_c), false, 1.4)
		h.draw_rect(Rect2(badge.position, Vector2(3.5, badge.size.y)), h.GOLD)
		h.text("时空反击 READY  ·  ×2.2", Vector2(56., rail_y + 21.), 14, h.GOLD, 0, h.ui, 1)
		rail_y += 38.
	if show_boss_hud:
		if game.events and not game.arena.visible and not game.events.active_boss.is_empty():
			var ab: Dictionary = game.events.active_boss
			var bfoe = ab.get("foe")
			if is_instance_valid(bfoe) and bfoe.hp > 0.0:
				var bw := 420.
				var bx: float = h.center.x - bw * 0.5
				var by := 126.
				h.draw_rect(Rect2(bx - 14., by - 26., bw + 28., 54.), Color("0a121ed8"))
				h.draw_rect(Rect2(bx - 14., by - 26., bw + 28., 54.), Color(String(ab.accent), 0.72), false, 1.3)
				h.text("外岛镇岛领主 · %s" % String(ab.name), Vector2(h.center.x, by - 7.), 16, Color(String(ab.accent)), 1, h.serif, 1)
				h.bar(Vector2(bx, by + 6.), bw, clampf(bfoe.hp / bfoe.max_hp, 0.0, 1.0), Color("ff5c48"), 7.)
				h.text("击败解锁传奇涂装 · %s  (%d / %d)" % [String(ab.paint_name), roundi(bfoe.hp), roundi(bfoe.max_hp)], Vector2(h.center.x, by + 24.), 12, Color(h.MILK, 0.85), 1, h.ui, 0)
		else:
			for sfoe in game.duel.foes:
				if is_instance_valid(sfoe) and sfoe.hp > 0.0 and sfoe.kind == 2 and (sfoe.site == 5 or game.arena.visible) and sfoe.position.distance_to(game.hero.position) < 95.0:
					var ph: int = int(sfoe.get_meta("boss_phase")) if sfoe.has_meta("boss_phase") else 1
					var ph_names := ["", "一阶段 · 苍穹守望", "二阶段 · 苍穹热流 (蓄力破韧!)" if game.arena.visible else "二阶段 · 苍穹热流 (乘火升空坠击!)", "终阶段 · 雷暴超频 (弹反终结!)"]
					var ph_cols := [h.GOLD, h.GOLD, Color("ff9e42"), Color("72f6ff")]
					var bcol: Color = ph_cols[clampi(ph, 1, 3)]
					var bw := 440.
					var bx: float = h.center.x - bw * 0.5
					var by := 126.
					h.draw_rect(Rect2(bx - 14., by - 26., bw + 28., 54.), Color("09121ed8"))
					h.draw_rect(Rect2(bx - 14., by - 26., bw + 28., 54.), Color(bcol, 0.78), false, 1.3)
					h.text("垂星之主  ·  %s" % ph_names[clampi(ph, 1, 3)], Vector2(h.center.x, by - 7.), 15, bcol, 1, h.serif, 1)
					h.bar(Vector2(bx, by + 6.), bw, clampf(sfoe.hp / maxf(1.0, sfoe.max_hp), 0.0, 1.0), bcol, 7.)
					for seg_x in [bx + bw * 0.33, bx + bw * 0.66]:
						h.stroke(Vector2(seg_x, by + 1.), Vector2(seg_x, by + 11.), h.INK, 2.4)
					h.text("HP  %d / %d   ·   破韧 %d%%" % [roundi(sfoe.hp), roundi(sfoe.max_hp), roundi(clampf(sfoe.poise / maxf(1.0, sfoe.max_poise), 0.0, 1.0) * 100.0)], Vector2(h.center.x, by + 24.), 12, Color(h.MILK, 0.88), 1, h.ui, 0)
					break
	if game.events and not game.arena.visible and not game.party.active and not in_br:
		if game.events.rescue.get("active", false):
			var r_rem: int = game.events.rescue.foes.size()
			var r_dist := roundi(Vector2(game.events.rescue.xz).distance_to(game.pos))
			var rb := Rect2(42., rail_y, 276., 48.)
			h.draw_rect(rb, Color("1a0a10d8"))
			h.draw_rect(rb, Color("ff5c4c", 0.85), false, 1.2)
			h.draw_rect(Rect2(rb.position, Vector2(4., rb.size.y)), Color("ff4a3a"))
			h.text("随机奇遇 · 红色信号弹救援", Vector2(56., rail_y + 19.), 13, Color("ff9486"), 0, h.ui, 1)
			h.text("击败围攻机甲 · 剩余 %d  (%d m)" % [r_rem, r_dist], Vector2(56., rail_y + 39.), 14, h.WHITE, 0, h.ui, 1)
			rail_y += 56.
		elif not game.events.street.is_empty():
			var st: Dictionary = game.events.street
			var sb := Rect2(42., rail_y, 296., 48.)
			h.draw_rect(sb, Color("120a20d8"))
			h.draw_rect(sb, Color("ffbe48", 0.85), false, 1.2)
			h.draw_rect(Rect2(sb.position, Vector2(4., sb.size.y)), Color("ff3ea8"))
			if String(st.state) == "challenge":
				h.text("即兴挑衅 · 街头车神「夜影」", Vector2(56., rail_y + 19.), 13, h.GOLD, 0, h.ui, 1)
				h.text("左键鸣笛或加速 · 开启 600m 冲刺!", Vector2(56., rail_y + 39.), 14, h.WHITE, 0, h.ui, 1)
			else:
				var rem_m := maxi(0, roundi(float(st.race_len) - float(st.player_prog)))
				var gap_m := roundi(float(st.player_prog) - float(st.rival_prog))
				var gtxt := ("领先 +%dm" % gap_m) if gap_m >= 0 else ("落后 %dm" % gap_m)
				h.text("街头即兴飙车 · 距终点 %d m" % rem_m, Vector2(56., rail_y + 19.), 13, h.GOLD, 0, h.ui, 1)
				h.text("实时差距 · %s  (冠军 +180 币)" % gtxt, Vector2(56., rail_y + 39.), 14, h.MINT if gap_m >= 0 else Color("ff7868"), 0, h.ui, 1)
			rail_y += 56.
	if game.stunt_toast_time > 0. and not game.stunt_toast.is_empty() and rail_y + 34. <= rail_max_y:
		var sf := clampf(game.stunt_toast_time * 2.2, 0., 1.)
		var tc: Color = game.stunt_toast_col
		if tc.get_luminance() < 0.42:
			tc = tc.lightened(0.32)
		var sw: float = h.ui.get_string_size(game.stunt_toast, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x + 34.
		var srect := Rect2(42., rail_y, sw, 34.)
		h.chamfer_panel(srect, Color(0.03, 0.09, 0.14, 0.88 * sf), Color(tc, 0.78 * sf), Color(tc, sf), false, 6.0)
		h.text(game.stunt_toast, Vector2(srect.position.x + 15., srect.position.y + 22.), 15, Color(tc, sf), 0, h.ui, 2)
		rail_y += 42.
	var dup_notice: bool = game.stunt_toast_time > 0.0 and not game.stunt_toast.is_empty() and game.notice == game.stunt_toast
	if game.notice_time > 0. and not game.notice.is_empty() and not dup_notice and game.boss_intro_timer <= 0.0 and rail_y + 34. <= rail_max_y:
		var nf := clampf(minf(1., game.notice_time * 2.), 0., 1.)
		var nw: float = h.ui.get_string_size(game.notice, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x + 34.
		var nrect := Rect2(42., rail_y, nw, 34.)
		h.chamfer_panel(nrect, Color(0.03, 0.09, 0.14, 0.84 * nf), Color(h.GOLD, 0.58 * nf), Color(h.GOLD, nf), false, 6.0)
		h.text(game.notice, Vector2(nrect.position.x + 15., nrect.position.y + 22.), 15, Color(h.GOLD, nf), 0, h.ui, 2)
		rail_y += 42.
	elif game.region_time > 0. and not active_boss_bar and not top_banner_busy and not (game.interiors != null and not game.interiors.current_interior.is_empty()) and not game.duel.danger and not game.racing and not has_banner and not (game.events and game.events.ring_combo_timer > 0.0):
		var alpha := minf(1., game.region_time * 1.33)
		var p := Vector2(h.center.x, h.size.y * .212)
		h.text(game.region, p, 39, Color(h.MILK, alpha), 1, h.serif)
		h.stroke(p + Vector2(-85, 16), p + Vector2(85, 16), Color(h.GOLD, alpha))
		h.diamond(p + Vector2(0, 16), 6., Color(h.GOLD, alpha))
	if game.driving and game.car.drift_time > 0.22:
		h.text("DRIFT  %.1f s" % game.car.drift_time, Vector2(42., rail_y + 24.), 24, h.GOLD, 0, h.letters, 2)
		rail_y += 36.
	if game.boss_intro_timer > 0.0:
		var bi_a := sin(clampf(game.boss_intro_timer / 2.6, 0., 1.) * PI)
		var bar_h := 20.0 * bi_a
		h.draw_rect(Rect2(0., 0., h.size.x, bar_h), Color(0.02, 0.04, 0.07, 0.92 * bi_a))
		h.draw_rect(Rect2(0., h.size.y - bar_h, h.size.x, bar_h), Color(0.02, 0.04, 0.07, 0.92 * bi_a))
		var bp := Vector2(h.center.x, h.size.y * 0.27)
		var bpanel := Rect2(h.center.x - 270., bp.y - 54., 540., 116.)
		h.draw_rect(bpanel, Color(0.03, 0.07, 0.12, 0.78 * bi_a))
		h.draw_rect(bpanel, Color(game.boss_intro_col, 0.75 * bi_a), false, 1.3)
		h.text("OUTER ARCHIPELAGO  ·  WORLD BOSS", bp - Vector2(0., 32.), 13, Color(game.boss_intro_col, bi_a * 0.96), 1, h.letters, 1)
		h.text(game.boss_intro_title, bp + Vector2(0., 6.), 40, Color(h.WHITE, bi_a), 1, h.serif, 2)
		h.stroke(bp + Vector2(-156., 22.), bp + Vector2(156., 22.), Color(game.boss_intro_col, bi_a * 0.85), 1.6)
		h.text(game.boss_intro_sub, bp + Vector2(0., 46.), 14, Color(h.GOLD, bi_a * 0.96), 1, h.ui, 1)
	if in_br and float(game.royale.kill_banner_timer) > 0.0:
		var br_kb = game.royale
		var kb_t: float = float(br_kb.kill_banner_timer)
		var kb_tot: float = maxf(0.1, float(br_kb.kill_banner_total))
		var kb_fade := clampf(minf(kb_t * 2.2, (kb_tot - kb_t) * 5.0 + 0.15), 0.0, 1.0)
		var kb_col: Color = br_kb.kill_banner_col
		var kb_title := String(br_kb.kill_banner_title)
		var kb_sub := String(br_kb.kill_banner_sub)
		var kb_w := clampf(maxf(h.serif.get_string_size(kb_title, HORIZONTAL_ALIGNMENT_LEFT, -1, 24).x, h.ui.get_string_size(kb_sub, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x) + 74., 340., 560.)
		var kb_y := 136. if (float(br_kb.storm_edge) > 0.02 or int(br_kb.alive_count()) <= 5) else 102.
		var kb_box := Rect2(h.center.x - kb_w * 0.5, kb_y, kb_w, 64.)
		h.draw_rect(kb_box, Color(0.03, 0.07, 0.13, 0.88 * kb_fade))
		h.draw_rect(Rect2(kb_box.position, Vector2(5.0, kb_box.size.y)), Color(kb_col, kb_fade))
		h.draw_rect(Rect2(kb_box.end.x - 5.0, kb_box.position.y, 5.0, kb_box.size.y), Color(kb_col, kb_fade))
		h.draw_rect(kb_box, Color(kb_col, 0.72 * kb_fade), false, 1.4)
		var kb_pop := 1.0 + 0.18 * clampf(1.0 - (kb_tot - kb_t) / 0.14, 0.0, 1.0)
		h.text(kb_title, Vector2(h.center.x, kb_y + 30.), roundi(24.0 * kb_pop), Color(kb_col, kb_fade), 1, h.serif, 2)
		h.text(kb_sub, Vector2(h.center.x, kb_y + 52.), 13, Color(h.MILK, 0.94 * kb_fade), 1, h.ui, 0)
	if game.missions and float(game.missions.pass_banner_t) > 0.0 and not in_br:
		var pt: float = float(game.missions.pass_banner_t)
		var pf := clampf(minf(pt * 2.4, (3.8 - pt) * 4.5 + 0.15), 0.0, 1.0)
		var pbox := Rect2(h.center.x - 240., 118., 480., 96.)
		h.draw_rect(pbox, Color(0.03, 0.06, 0.10, 0.90 * pf))
		h.draw_rect(Rect2(pbox.position, Vector2(pbox.size.x, 3.0)), Color(h.GOLD, pf))
		h.draw_rect(Rect2(pbox.position.x, pbox.end.y - 3.0, pbox.size.x, 3.0), Color(h.GOLD, pf))
		h.text("风屿委托  ·  任务达成", Vector2(h.center.x, pbox.position.y + 34.), 26, Color(h.GOLD, pf), 1, h.serif, 2)
		h.text("%s  ·  +%d 风币" % [String(game.missions.pass_title), int(game.missions.pass_reward)], Vector2(h.center.x, pbox.position.y + 62.), 15, Color(h.WHITE, pf), 1, h.ui, 1)
		h.text(String(game.missions.pass_sub), Vector2(h.center.x, pbox.position.y + 82.), 12, Color("68ffbe", pf * 0.95), 1, h.ui, 0)
	if game.missions and bool(game.missions.phone_open) and not in_br:
		var ph: Rect2 = h.phone_panel_rect()
		h.draw_rect(ph, Color("07121ef2"))
		h.draw_rect(ph, Color("5ef8ff", 0.82), false, 1.8)
		h.draw_rect(Rect2(ph.position, Vector2(ph.size.x, 30.)), Color("0e2234f2"))
		h.text("镜海智联手机  ·  派单", Vector2(ph.position.x + 12., ph.position.y + 20.), 13, Color("6ef8ff"), 0, h.ui, 0)
		h.text("%02d:%02d" % [floori(game.world.hour), int(fmod(game.world.hour, 1.) * 60.)], Vector2(ph.end.x - 10., ph.position.y + 20.), 12, h.GOLD, 2, h.letters, 0)
		for ji in game.missions.JOBS.size():
			var jb: Dictionary = game.missions.JOBS[ji]
			var jy := ph.position.y + 38. + float(ji) * 48.
			var jbox := Rect2(ph.position.x + 10., jy, ph.size.x - 20., 42.)
			var jc := Color(String(jb.col))
			h.draw_rect(jbox, Color("0c1d2ce0"))
			h.draw_rect(Rect2(jbox.position, Vector2(3.5, jbox.size.y)), jc)
			h.draw_rect(jbox, Color(jc, 0.55), false, 1.0)
			h.text("[%d] %s" % [ji + 1, String(jb.name)], Vector2(jbox.position.x + 10., jy + 18.), 13, jc, 0, h.ui, 0)
			h.text(String(jb.sub), Vector2(jbox.position.x + 10., jy + 35.), 12, Color(h.MILK, 0.85), 0, h.ui, 0)
		if mob_h and not String(game.missions.active_job).is_empty():
			var cbox_p := Rect2(ph.position.x + 10., ph.end.y - 34., ph.size.x - 20., 26.)
			h.draw_rect(cbox_p, Color("3c1420e4"))
			h.draw_rect(cbox_p, Color("ff7868", 0.82), false, 1.1)
			h.text("取消当前派单", cbox_p.get_center() + Vector2(0., 5.), 12, Color("ff9e90"), 1, h.ui, 0)
		else:
			var ft_p := "点选接单 · 点外部关闭" if mob_h else ("按 1/2/3 切换派单  ·  Tab 收起" if not String(game.missions.active_job).is_empty() else "按 1/2/3 接单  ·  Tab 收起手机")
			h.text(ft_p, Vector2(ph.get_center().x, ph.end.y - 10.), 12, Color(h.MILK, 0.72), 1, h.ui, 0)
	if bool(game.wheel_open):
		h.draw_circle(h.center, 174., Color(0.02, 0.06, 0.11, 0.76))
		h.draw_arc(h.center, 174., 0., TAU, 64, Color("5ef8ff", 0.72), 2.0, true)
		h.draw_circle(h.center, 58., Color(0.03, 0.08, 0.14, 0.92))
		h.draw_arc(h.center, 58., 0., TAU, 48, Color(h.GOLD, 0.75), 1.6, true)
		var hov: int = clampi(int(game.wheel_hover), 0, 7)
		for wi in 8:
			var a0 := -PI * 0.5 + float(wi) * (TAU / 8.0)
			var mid_a := a0
			var sep_a := a0 - PI / 8.0
			h.stroke(h.center + Vector2(cos(sep_a), sin(sep_a)) * 60., h.center + Vector2(cos(sep_a), sin(sep_a)) * 172., Color(h.MILK, 0.18), 1.2)
			var wp: Vector2 = h.center + Vector2(cos(mid_a), sin(mid_a)) * 118.
			var is_h := wi == hov
			var is_cur := wi == int(game.hero.selected)
			var wcol: Color = h.GOLD if is_h else (Color(Avatar.COLORS[wi]) if is_cur else Color(h.MILK, 0.85))
			if is_h:
				h.draw_circle(wp, 36., Color(h.GOLD, 0.22))
				h.draw_arc(wp, 36., 0., TAU, 32, h.GOLD, 2.0, true)
			h.text("%d" % (wi + 1), wp + Vector2(0., -11.), 11, Color(h.MINT, 0.92), 1, h.letters, 0)
			h.text(Avatar.NAMES[wi], wp + Vector2(0., 7.), 13 if is_h else 11, wcol, 1, h.serif if is_h else h.ui, 0)
		h.text(Avatar.NAMES[hov], h.center + Vector2(0., -4.), 15, h.GOLD, 1, h.serif, 1)
		h.text(Avatar.TYPES[hov], h.center + Vector2(0., 14.), 11, h.MINT, 1, h.ui, 0)
		h.text("拖动选择武器 · 松手即刻切换" if game.is_mobile_ui() else "移动鼠标选择 · 松开中键或点击装备", h.center + Vector2(0., 196.), 13, Color(h.MILK, 0.92), 1, h.ui, 1)
	if game.wanted and float(game.wanted.arrest_progress) > 0.04 and not in_br:
		var abox := Rect2(h.center.x - 160., h.size.y * 0.72, 320., 38.)
		h.draw_rect(abox, Color("0a1428e4"))
		h.draw_rect(abox, Color("ff4442", 0.88), false, 1.5)
		h.text("[!] 警方贴身拘捕中 · 快逃离或反击!", Vector2(h.center.x, abox.position.y + 17.), 13, Color("ff8078"), 1, h.ui, 1)
		h.bar(Vector2(abox.position.x + 14., abox.position.y + 28.), abox.size.x - 28., float(game.wanted.arrest_progress), Color("389aff"), 4.5)
	if float(game.ach_toast_timer) > 0.0 and not in_br:
		var at_t: float = float(game.ach_toast_timer)
		var at_fade := clampf(minf(at_t * 2.2, (3.4 - at_t) * 4.5 + 0.15), 0.0, 1.0)
		var at_w := 396.
		var at_box := Rect2(h.center.x - at_w * 0.5, 96., at_w, 60.)
		h.draw_rect(at_box, Color(0.03, 0.08, 0.14, 0.90 * at_fade))
		h.draw_rect(Rect2(at_box.position, Vector2(at_box.size.x, 2.5)), Color(h.GOLD, at_fade))
		h.draw_rect(at_box, Color(h.GOLD, 0.72 * at_fade), false, 1.3)
		var crest := Vector2(at_box.position.x + 32., at_box.get_center().y)
		h.diamond(crest, 16., Color(h.GOLD, 0.25 * at_fade))
		h.diamond(crest, 10., Color(h.GOLD, at_fade))
		h.diamond(crest, 5., Color(h.WHITE, at_fade))
		h.text("成就解锁  ·  ACHIEVEMENT", Vector2(at_box.position.x + 60., at_box.position.y + 21.), 12, Color(h.GOLD, 0.92 * at_fade), 0, h.ui, 0)
		h.text("%s  ·  %s" % [String(game.ach_toast_title), String(game.ach_toast_sub)], Vector2(at_box.position.x + 60., at_box.position.y + 45.), 15, Color(h.WHITE, at_fade), 0, h.serif, 1)
		h.text("+%d 币" % int(game.ach_toast_reward), Vector2(at_box.end.x - 14., at_box.position.y + 44.), 14, Color(h.GOLD, at_fade), 2, h.letters, 1)
	if game.arena.visible and game.arena.interval > 0.0:
		var wb := Rect2(h.center.x - 216., 104., 432., 50.)
		h.draw_rect(wb, Color("071a28e4"))
		h.draw_rect(Rect2(wb.position, Vector2(4.0, wb.size.y)), h.MINT)
		h.draw_rect(Rect2(wb.end.x - 4.0, wb.position.y, 4.0, wb.size.y), h.MINT)
		h.draw_rect(wb, Color(h.MINT, 0.72), false, 1.3)
		h.text("WAVE %02d CLEARED  ·  波次肃清" % maxi(1, game.arena.wave), Vector2(h.center.x, wb.position.y + 22.), 17, h.GOLD, 1, h.serif, 1)
		h.text("生命与天风破已补给   ·   下一波倒计时 %d 秒" % ceili(game.arena.interval), Vector2(h.center.x, wb.position.y + 42.), 12, Color(h.MINT, 0.94), 1, h.ui, 0)
	if game.events and game.events.ring_combo_timer > 0.0 and not game.arena.visible and not game.party.active and not in_br:
		var rc_box := Rect2(h.center.x - 142., 96., 284., 38.)
		h.draw_rect(rc_box, Color("061928dc"))
		h.draw_rect(rc_box, Color(h.GOLD, 0.78), false, 1.3)
		h.text("苍穹穿环连击  ×%d    ·    %.1fs" % [game.events.ring_combo, game.events.ring_combo_timer], Vector2(h.center.x, rc_box.position.y + 21.), 14, h.GOLD, 1, h.ui, 1)
		h.bar(Vector2(rc_box.position.x + 12., rc_box.end.y - 8.), rc_box.size.x - 24., clampf(game.events.ring_combo_timer / 15.0, 0., 1.), h.MINT, 3.2)
	if not in_br and game.duel.streak >= 2:
		var st_y: float = minf(maxf(rail_y + 12., h.size.y * 0.44), h.size.y - 246.)
		var rk: int = game.duel.style_rank
		var rk_letters := ["C", "B", "A", "S", "SS", "SSS"]
		var rk_titles := ["连击", "疾风", "破浪", "苍穹", "垂星", "绝尘"]
		var rk_cols := [Color("9be8ff"), Color("64f4ff"), Color("5ef2a8"), h.GOLD, Color("ff9238"), Color("ff4ca8")]
		var rc: Color = rk_cols[clampi(rk, 0, 5)]
		var pulse_r: float = 1.0 + float(game.duel.style_flash) * 0.25
		var sbox := Rect2(42., st_y, 168., 64.)
		h.draw_rect(sbox, Color("061320cc"))
		h.draw_rect(Rect2(sbox.position, Vector2(4.0, sbox.size.y)), rc)
		h.draw_rect(sbox, Color(rc, 0.75 if game.duel.style_flash > 0.0 else 0.38), false, 1.3)
		h.text(rk_letters[clampi(rk, 0, 5)], Vector2(sbox.position.x + 16., st_y + 38.), roundi(32. * pulse_r), rc, 0, h.letters, 1)
		h.text(rk_titles[clampi(rk, 0, 5)], Vector2(sbox.position.x + 92., st_y + 24.), 15, h.WHITE, 0, h.serif, 1)
		h.text("%d HIT" % game.duel.streak, Vector2(sbox.position.x + 92., st_y + 44.), 13, h.GOLD, 0, h.letters, 0)
		h.bar(Vector2(sbox.position.x + 12., sbox.end.y - 9.), sbox.size.x - 24., clampf(game.duel.streak_time / 3.2, 0., 1.), rc, 3.0)
