class_name MobileTouchLayouts
extends RefCounted
## Layer 2 Mobile Multi-Touch Control Layout Builder (CS 5v5 / Vehicle / Battle Royale / Open World).
## Extracted from MobileTouchHUD to keep module size comfortably under the 1,200 LOC ceiling
## and prevent top-bar Compass overlaps across 16:9, 20:9, and 4:3 screens.

const AimAssist = preload("res://platform/input/mobile_aim_assist.gd")


static func _add_circle(buttons: Array[Dictionary], id: String, label: String, center: Vector2, radius: float, accent: Color, active := false, drag_aim := false, sub := "", progress := -1.0, pulse := false) -> void:
	buttons.append({"id": id, "label": label, "sub": sub, "center": center, "radius": radius, "rect": Rect2(center - Vector2.ONE * radius, Vector2.ONE * radius * 2.0), "kind": "circle", "accent": accent, "active": active, "drag_aim": drag_aim, "progress": progress, "pulse": pulse})


static func _add_pill(buttons: Array[Dictionary], id: String, label: String, rect: Rect2, accent: Color, active := false, sub := "") -> void:
	buttons.append({"id": id, "label": label, "sub": sub, "center": rect.get_center(), "radius": 0.0, "rect": rect, "kind": "pill", "accent": accent, "active": active, "drag_aim": false, "progress": -1.0, "pulse": false})


static func build_cs_layout(hud: Control, buttons: Array[Dictionary], w: float, h: float, s: float, bs: float, mx: float, my: float) -> void:
	var game: Node = hud.game
	var assist: RefCounted = hud.assist
	var overlays: RefCounted = hud.overlays
	var cs: Node = game.cs_mode
	var top_y := my + 6.0 * s
	var pill_h := 36.0 * s
	var top_x := maxf(mx + 188.0, 196.0)
	var freeze_left := w * 0.5 - 238.0
	if top_x + 198.0 * s > w * 0.5 - 200.0:
		var bx0 := 16.0
		var by0 := 248.0
		var pw_c := 78.0 * s
		_add_pill(buttons, "pause", "暂停", Rect2(bx0, by0, pw_c, 32.0 * s), Color("d6e8f8"))
		_add_pill(buttons, "score", "战绩", Rect2(bx0 + pw_c + 6.0 * s, by0, pw_c, 32.0 * s), Color("5ef6ff"), cs.scoreboard_open)
		_add_pill(buttons, "cs_map", "换图", Rect2(bx0, by0 + 36.0 * s, pw_c, 32.0 * s), Color("ffd878"))
		_add_pill(buttons, "touch_cfg", "触控", Rect2(bx0 + pw_c + 6.0 * s, by0 + 36.0 * s, pw_c, 32.0 * s), Color("ffdc86"))
		_add_pill(buttons, "gyro", AimAssist.GYRO_LABELS[assist.gyro_mode], Rect2(bx0, by0 + 72.0 * s, pw_c, 32.0 * s), Color("72ffca"), assist.gyro_mode != AimAssist.GyroMode.OFF)
		if cs.player_alive:
			_add_pill(buttons, "cs_inspect", "检视", Rect2(bx0 + pw_c + 6.0 * s, by0 + 72.0 * s, pw_c, 32.0 * s), Color("a6dcff"))
	else:
		_add_pill(buttons, "pause", "暂停", Rect2(top_x, top_y, 62.0 * s, pill_h), Color("d6e8f8"))
		_add_pill(buttons, "score", "战绩", Rect2(top_x + 68.0 * s, top_y, 62.0 * s, pill_h), Color("5ef6ff"), cs.scoreboard_open)
		_add_pill(buttons, "cs_map", "换图", Rect2(top_x + 136.0 * s, top_y, 62.0 * s, pill_h), Color("ffd878"))
		_add_pill(buttons, "touch_cfg", "触控", Rect2(top_x, top_y + 42.0 * s, 58.0 * s, 32.0 * s), Color("ffdc86"))
		_add_pill(buttons, "gyro", AimAssist.GYRO_LABELS[assist.gyro_mode], Rect2(top_x + 64.0 * s, top_y + 42.0 * s, 72.0 * s, 32.0 * s), Color("72ffca"), assist.gyro_mode != AimAssist.GyroMode.OFF)
		if cs.player_alive:
			var insp_x := top_x + 142.0 * s
			var insp_y := top_y + 42.0 * s
			if insp_x + 54.0 * s > freeze_left:
				insp_x = top_x
				insp_y = top_y + 80.0 * s
			_add_pill(buttons, "cs_inspect", "检视", Rect2(insp_x, insp_y, 54.0 * s, 32.0 * s), Color("a6dcff"))

	if not cs.player_alive and not overlays.edit_layout_open:
		var spec_y := h - my - 92.0 * s
		_add_pill(buttons, "cs_spec", "切换视角", Rect2(w * 0.5 - 210.0 * s, spec_y, 130.0 * s, 48.0 * s), Color("5ef6ff"))
		_add_pill(buttons, "cs_takeover", "接管 Bot", Rect2(w * 0.5 - 65.0 * s, spec_y, 130.0 * s, 48.0 * s), Color("72ffae"))
		_add_pill(buttons, "cs_ff", "快进回合", Rect2(w * 0.5 + 80.0 * s, spec_y, 130.0 * s, 48.0 * s), Color("ffd878"))
		return

	var buy_x := w - mx - 104.0 * s
	if (cs.rules.can_buy() or cs.match_format == 2) and cs._in_buy_zone():
		_add_pill(buttons, "cs_buy", "军械库", Rect2(buy_x, top_y + 158.0 * s, 100.0 * s, 42.0 * s), Color("ffd878"), true)
		_add_pill(buttons, "cs_fullbuy", "一键全装", Rect2(buy_x, top_y + 206.0 * s, 100.0 * s, 38.0 * s), Color("72ffae"))
	if cs.rules.phase == CoreDefusalRules.Phase.FREEZE_BUY:
		_add_pill(buttons, "cs_skip", "跳过冻结", Rect2(w * 0.5 - 68.0 * s, top_y + 132.0 * s, 136.0 * s, 40.0 * s), Color("5ef6ff"), true)

	_add_circle(buttons, "fire_l", "开火", Vector2(mx + 64.0 * s, h - my - 304.0 * s), 34.0 * bs, Color("ff6e54"), false, false)

	var rx := w - mx
	var by := h - my - 64.0 * s
	var sp := lerpf(s, bs, 0.75)
	var wcfg: Dictionary = cs.weapon_cfg(cs.active_weapon_id)
	var is_scoped := bool(wcfg.get("scoped", false))
	var active_slot := int(cs.active_slot)
	var is_burst: bool = bool(wcfg.get("burst", false)) and active_slot in [1, 2]
	var has_alt: bool = is_scoped or is_burst or active_slot in [3, 4, 5, 6, 7]
	var alt_lbl := "开镜" if is_scoped else ("重击" if active_slot == 3 else ("连发" if is_burst else "轻抛"))
	var alt_act: bool = int(cs.scoped_level) > 0 or (is_burst and bool(cs._burst_modes.get(cs.active_weapon_id, false)))

	var e_lbl := "互动"
	var e_accent := Color("84f4ff")
	var e_hot := false
	if cs.match_format != 2 and cs.rules.player_team == CoreDefusalRules.Team.T and cs.player_has_c4 and cs.rules.is_live_combat():
		e_lbl = "下包"; e_accent = Color("ff8052"); e_hot = true
	elif cs.match_format != 2 and cs.rules.player_team == CoreDefusalRules.Team.CT and cs.rules.bomb_planted:
		e_lbl = "拆弹"; e_accent = Color("62ffba"); e_hot = true

	var rel_t := float(cs.reload_t)
	var rel_tot := float(cs.reload_total)
	var rel_prog := clampf(1.0 - rel_t / rel_tot, 0.0, 1.0) if (rel_t > 0.0 and rel_tot > 0.01) else -1.0
	var mag_sub := ""
	if active_slot in [1, 2]:
		var mag_cur := int(cs.ammo_mag.get(cs.active_weapon_id, 0))
		var mag_cap := int(wcfg.get("mag_size", 0))
		if mag_cap > 0: mag_sub = "%d/%d" % [mag_cur, mag_cap]

	var qs_active: bool = bool(assist.is_sniper_weapon(game))
	var fire_sub_cs := "松手射" if qs_active else ("自动射" if assist.fire_mode == AimAssist.FireMode.AUTO_FIRE else ("蹲+射" if assist.fire_mode == AimAssist.FireMode.HYBRID_ADS else "拖瞄"))
	_add_circle(buttons, "fire", "瞬狙" if hud._sniper_quick_scope else "开火", Vector2(rx - 134.0 * sp, by - 118.0 * sp), 52.0 * bs, Color("ffdc72") if (hud._sniper_quick_scope or hud._auto_firing) else Color("ff6248"), hud._sniper_quick_scope or hud._auto_firing, true, fire_sub_cs)
	if hud._sniper_quick_scope:
		_add_circle(buttons, "qs_cancel", "取消", Vector2(rx - 246.0 * sp, by - 254.0 * sp), 29.0 * bs, Color("ff5c5c"), hud._sniper_cancel_hover, false, "", -1.0, hud._sniper_cancel_hover)
	if has_alt:
		_add_circle(buttons, "alt", alt_lbl, Vector2(rx - 44.0 * sp, by - 216.0 * sp), 35.0 * bs, Color("5ef6ff"), alt_act)
	_add_circle(buttons, "jump", "跳跃", Vector2(rx - 42.0 * sp, by - 122.0 * sp), 33.0 * bs, Color("d4eeff"))
	_add_circle(buttons, "crouch", "下蹲", Vector2(rx - 46.0 * sp, by - 44.0 * sp), 31.0 * bs, Color("9ec6ff"), cs.player_crouching)
	_add_circle(buttons, "reload", "换弹", Vector2(rx - 138.0 * sp, by - 228.0 * sp), 32.0 * bs, Color("ffe278"), rel_prog >= 0.0, false, mag_sub, rel_prog)
	_add_circle(buttons, "interact", e_lbl, Vector2(rx - 228.0 * sp, by - 190.0 * sp), 32.0 * bs, e_accent, e_hot, false, "", -1.0, e_hot)
	_add_circle(buttons, "drop", "丢枪", Vector2(rx - 236.0 * sp, by - 96.0 * sp), 26.0 * bs, Color("b4c4d4"))
	# Tactical Radio Quick-Strip (Z/X/C/V) so mobile CS players can command 4 Bot teammates!
	var r_y := top_y + 84.0 * s if (top_x + 198.0 * s <= w * 0.5 - 200.0) else 360.0
	var r_x := top_x if (top_x + 198.0 * s <= w * 0.5 - 200.0) else 16.0
	var r_lbls := ["跟紧", "打A", "打B", "稳守"]
	for ri in 4:
		_add_pill(buttons, "cs_rad_%d" % ri, r_lbls[ri], Rect2(r_x + float(ri) * 48.0 * s, r_y, 44.0 * s, 26.0 * s), Color("72ffca"))

	var slots: Array[Dictionary] = [
		{"id": "slot_1", "lbl": "1 主", "s": 1, "ok": not String(cs.player_wallet.get("primary", "")).is_empty()},
		{"id": "slot_2", "lbl": "2 副", "s": 2, "ok": not String(cs.player_wallet.get("secondary", "")).is_empty()},
		{"id": "slot_3", "lbl": "3 刀", "s": 3, "ok": true},
		{"id": "slot_n", "lbl": "投掷", "s": 4, "ok": int(cs.player_wallet.get("he", 0)) + int(cs.player_wallet.get("flash", 0)) + int(cs.player_wallet.get("smoke", 0)) + int(cs.player_wallet.get("molo", 0)) > 0},
		{"id": "cs_qswitch", "lbl": "Q 快切", "s": 9, "ok": true},
	]
	if cs.player_has_c4:
		slots.append({"id": "slot_8", "lbl": "C4", "s": 8, "ok": true})
	var sw := 64.0 * s
	var gap := 6.0 * s
	var sx := w * 0.5 - (slots.size() * sw + (slots.size() - 1) * gap) * 0.5
	var sy := h - my - 42.0 * s
	for item in slots:
		var is_cur: bool = active_slot == int(item.s) or (String(item.id) == "slot_n" and active_slot in [4, 5, 6, 7])
		var col := Color("ff8052") if String(item.id) == "slot_8" else (Color("5ef6ff") if bool(item.ok) else Color("6c7c8e"))
		_add_pill(buttons, String(item.id), String(item.lbl), Rect2(sx, sy, sw, 36.0 * s), col, is_cur)
		sx += sw + gap


static func build_vehicle_layout(hud: Control, buttons: Array[Dictionary], w: float, h: float, s: float, bs: float, mx: float, my: float) -> void:
	var game: Node = hud.game
	var top_y := my + 6.0 * s
	var top_x := maxf(mx + 224.0 * s, 276.0)
	if top_x + 130.0 * s > w * 0.5 - clampf(w * 0.17, 132.0, 242.0) - 8.0:
		top_y = maxf(top_y, 68.0)
	_add_pill(buttons, "pause", "暂停", Rect2(top_x, top_y, 62.0 * s, 34.0 * s), Color("d6e8f8"))
	_add_pill(buttons, "map", "地图", Rect2(top_x + 68.0 * s, top_y, 62.0 * s, 34.0 * s), Color("5ef6ff"))
	var in_br: bool = hud._in_royale()
	var arena_n: Variant = game.get("arena")
	var party_n: Variant = game.get("party")
	if bool(game.driving) and not in_br and (arena_n == null or not bool(arena_n.visible)) and (party_n == null or not bool(party_n.active)):
		_add_pill(buttons, "radio", "电台", Rect2(top_x + 136.0 * s, top_y, 62.0 * s, 34.0 * s), Color("ffd878"))
	_add_pill(buttons, "touch_cfg", "触控", Rect2(top_x, top_y + 40.0 * s, 58.0 * s, 30.0 * s), Color("ffdc86"))
	if bool(game.get("racing")):
		_add_pill(buttons, "race_reset", "回赛道", Rect2(top_x + 64.0 * s, top_y + 40.0 * s, 68.0 * s, 30.0 * s), Color("ff9e58"), true)

	var rx := w - mx
	var by := h - my - 150.0 * s
	var sp := lerpf(s, bs, 0.75)
	_add_circle(buttons, "gas", "加速", Vector2(rx - 224.0 * sp, by + 34.0 * sp), 48.0 * bs, Color("68ffae"))
	_add_circle(buttons, "brake", "刹车", Vector2(rx - 322.0 * sp, by + 44.0 * sp), 38.0 * bs, Color("ff6e5a"))
	_add_circle(buttons, "nitro", "氮气", Vector2(rx - 52.0 * sp, by - 58.0 * sp), 38.0 * bs, Color("5ef6ff"))
	_add_circle(buttons, "interact", "下车" if bool(game.driving) else "离艇", Vector2(rx - 146.0 * sp, by - 58.0 * sp), 34.0 * bs, Color("ffd878"))
	if bool(game.driving):
		var aero: bool = bool(game.car.aero_mode)
		_add_circle(buttons, "wings", "收翼" if aero else "飞翼", Vector2(rx - 234.0 * sp, by - 72.0 * sp), 31.0 * bs, Color("a6b8ff"), aero)
		var hi_y := maxf(392.0, by - 144.0 * sp)
		if aero:
			_add_circle(buttons, "vtol_up", "上升", Vector2(rx - 52.0 * sp, hi_y), 32.0 * bs, Color("6ef8ff"))
			_add_circle(buttons, "vtol_down", "下降", Vector2(rx - 146.0 * sp, hi_y), 32.0 * bs, Color("ffbe78"))
		else:
			_add_circle(buttons, "drift", "漂移", Vector2(rx - 52.0 * sp, hi_y), 32.0 * bs, Color("ffdc86"), bool(game.car.drifting))
			if not bool(game.get("racing")) and game.get("hero") != null and int(game.hero.selected) in [1, 3, 4, 5]:
				_add_circle(buttons, "alt", "车枪", Vector2(rx - 146.0 * sp, hi_y), 29.0 * bs, Color("ff8066"), bool(game.aim))
		_add_circle(buttons, "horn", "开火" if bool(game.aim) else "鸣笛", Vector2(mx + 64.0 * s, h - my - 304.0 * s), 32.0 * bs, Color("ff6e54") if bool(game.aim) else Color("ffe278"))


static func build_world_layout(hud: Control, buttons: Array[Dictionary], w: float, h: float, s: float, bs: float, mx: float, my: float) -> void:
	var game: Node = hud.game
	var assist: RefCounted = hud.assist
	var in_br: bool = hud._in_royale()
	var pw := 56.0 * s
	var pg := 5.0 * s
	# Anchor cleanly right of unscaled tl_box (322px BR / 270px OW) and drop below Compass (y=64) if narrow!
	var top_x := maxf(mx + 224.0 * s, 330.0 if in_br else 278.0)
	var top_y := my + 6.0 * s
	var compass_left := w * 0.5 - clampf(w * 0.17, 132.0, 242.0) - 8.0
	if top_x + 2.0 * pw + pg > compass_left:
		top_x = maxf(mx + 8.0 * s, 26.0)
		top_y = maxf(top_y, 158.0 if in_br else 166.0)
	var arena_n: Variant = game.get("arena")
	var party_n: Variant = game.get("party")
	var duo_n: Variant = game.get("duo")
	var in_arena: bool = arena_n != null and bool(arena_n.visible)
	var in_duo: bool = duo_n != null and bool(duo_n.active)
	var in_party: bool = party_n != null and bool(party_n.active)
	var party_roaming: bool = in_party and party_n.field != null and bool(party_n.field.roaming)
	var in_instanced_arena: bool = in_arena or in_duo or (in_party and not party_roaming)
	_add_pill(buttons, "pause", "暂停", Rect2(top_x, top_y, pw, 34.0 * s), Color("d6e8f8"))
	if in_instanced_arena:
		_add_pill(buttons, "leave_mode", "离队" if in_party else "退出", Rect2(top_x + pw + pg, top_y, pw, 34.0 * s), Color("ff9e58"))
	else:
		_add_pill(buttons, "map", "地图", Rect2(top_x + pw + pg, top_y, pw, 34.0 * s), Color("5ef6ff"))
	var r2_h := maxf(30.0 * s, 28.0)
	var r2 := [top_x, top_y + 40.0 * s, compass_left if top_y < 104.0 else (w * 0.5 - 12.0)]
	var add_r2 := func(pid: String, plbl: String, pw_i: float, pcol: Color, pact := false) -> void:
		if float(r2[0]) > top_x + 1.0 and float(r2[0]) + pw_i > float(r2[2]):
			r2[0] = top_x
			r2[1] = float(r2[1]) + r2_h + 6.0 * s
			r2[2] = w * 0.5 - 12.0
		_add_pill(buttons, pid, plbl, Rect2(float(r2[0]), float(r2[1]), pw_i, r2_h), pcol, pact)
		r2[0] = float(r2[0]) + pw_i + 5.0 * s
	add_r2.call("touch_cfg", "触控", 54.0 * s, Color("ffdc86"))
	add_r2.call("gyro", AimAssist.GYRO_LABELS[assist.gyro_mode], 68.0 * s, Color("72ffca"), assist.gyro_mode != AimAssist.GyroMode.OFF)
	if in_br:
		add_r2.call("br_bag", "背包", 54.0 * s, Color("ffd878"))
		if not bool(game.royale.car_wrecked) and not bool(game.royale.dropping):
			add_r2.call("call_car", "召车", 54.0 * s, Color("72ffae"))
	elif in_party and party_roaming:
		add_r2.call("leave_mode", "离队", 54.0 * s, Color("ff9e58"))
	elif not in_arena and not in_party and not in_duo:
		add_r2.call("call_car", "召艇" if bool(game.swimming) else "召车", 54.0 * s, Color("72ffae"))
		if not bool(game.swimming):
			add_r2.call("garage", "改装", 52.0 * s, Color("ffd878"))
			if game.get("missions") != null:
				add_r2.call("phone", "派单", 52.0 * s, Color("6ef8ff"))
			add_r2.call("photo", "拍照", 52.0 * s, Color("c4e2ff"))

	# Squad Order Quick-Strip for Arena TEAM & Party ALLIES/VERSUS!
	var duel_ord: Variant = game.get("duel")
	var show_orders: bool = (in_arena and not in_duo and not in_party and int(arena_n.match_id) == 1 and duel_ord != null and not (duel_ord.allies as Array).is_empty()) or (in_party and not party_roaming and party_n.field != null and party_n.field.local != null and bool(party_n.field.can_order(int(party_n.field.local.side))))
	if show_orders:
		var ord_cur: int = int(duel_ord.order) if duel_ord != null else 0
		var ord_lbls := ["跟随", "集火", "守点", "自主"]
		var ox := top_x
		var oy := float(r2[1]) + r2_h + 6.0 * s
		for oi in 4:
			_add_pill(buttons, "order_%d" % oi, ord_lbls[oi], Rect2(ox + float(oi) * 54.0 * s, oy, 49.0 * s, 28.0 * s), Color("ffdc86") if ord_cur == oi else Color("5ef6ff"), ord_cur == oi)

	var hero_n: Variant = game.get("hero")
	var is_ranged_ow: bool = (not in_br) and hero_n != null and (int(hero_n.selected) in [1, 3, 4, 5])
	if (in_br and not bool(game.royale.dropping)) or is_ranged_ow:
		_add_circle(buttons, "fire_l", "开火", Vector2(mx + 64.0 * s, h - my - 304.0 * s), 34.0 * bs, Color("ff6e54"), false, false)

	var rx := w - mx
	var by := h - my - 150.0 * s
	var sp := lerpf(s, bs, 0.75)
	var is_melee_ow: bool = (not in_br) and hero_n != null and (int(hero_n.selected) in [0, 2])
	var can_plunge: bool = (not in_br) and (not in_arena) and (not in_party) and (not in_duo) and (not bool(game.get("grounded"))) and (not bool(game.swimming)) and (not bool(game.climbing)) and (not bool(game.get("aerial_focus"))) and (bool(game.gliding) or is_melee_ow)
	var parry_hot: bool = is_melee_ow and (not in_party) and (not in_duo) and assist.has_incoming_parry_threat(game)
	var counter_hot: bool = (not in_party) and (not in_duo) and float(game.get("counter_ready")) > 0.01

	var jump_lbl := "滑翔" if (bool(game.gliding) or (not bool(game.get("grounded")) and not bool(game.swimming) and not bool(game.climbing))) else ("上浮" if bool(game.swimming) else ("蹬墙" if bool(game.climbing) else "跳跃"))
	var alt_lbl := ("瞄准" if (in_party or in_duo) else "弹反") if is_melee_ow else ("开镜" if in_br else "瞄准")
	var hint_txt: String = game.world_interact_hint() if game.has_method("world_interact_hint") else ""
	if in_br and hint_txt.is_empty() and game.royale.has_method("nearest_unopened_crate_prompt"):
		hint_txt = String(game.royale.nearest_unopened_crate_prompt())
	var has_hint: bool = (not hint_txt.is_empty()) or (game.has_method("can_light") and int(game.can_light()) >= 0) or bool(game.get("riding"))
	var e_lbl := AimAssist.interact_label(hint_txt, game)

	var crouch_on := bool(game.get("crouching"))
	var prone_on := bool(game.get("prone"))
	var surf_on := bool(game.get("shield_surfing"))
	var crouch_lbl := "下潜" if bool(game.swimming) else ("滑盾" if (not in_br and not bool(game.get("grounded")) and not bool(game.climbing) and not bool(game.get("riding")) and not in_instanced_arena and not in_party) else ("匍匐" if prone_on else "蹲伏"))
	var crouch_sub := "长按趴" if (not bool(game.swimming) and bool(game.get("grounded")) and not prone_on and not bool(game.get("riding"))) else ""
	var crouch_prog := -1.0
	var heavy_prog := -1.0
	for info_c in hud._btn_fingers.values():
		var cid := String(info_c.id)
		if cid == "crouch" and float(info_c.get("down_t", 0.0)) > 0.04 and not bool(info_c.get("long_fired", false)):
			crouch_prog = clampf(float(info_c.down_t) / 0.32, 0.0, 1.0)
		elif cid == "fire" and is_melee_ow and not in_party and not in_duo and bool(game.get("grounded")) and float(info_c.get("down_t", 0.0)) > 0.05 and not bool(info_c.get("long_fired", false)):
			heavy_prog = clampf(float(info_c.down_t) / 0.36, 0.0, 1.0)

	var dodge_cd := float(game.get("dodge_cooldown"))
	var dash_prog := clampf(1.0 - dodge_cd / maxf(0.01, float(game.get("DASH_COOLDOWN"))), 0.0, 1.0) if dodge_cd > 0.01 else -1.0
	var dash_ok: bool = float(game.get("stamina")) >= float(game.get("DASH_COST")) and dodge_cd <= 0.01
	var qs_br: bool = in_br and bool(assist.is_sniper_weapon(game))
	var fire_lbl := "反击!" if counter_hot else ("下落斩" if can_plunge else ("瞬狙" if hud._sniper_quick_scope else ("攻击" if is_melee_ow else "开火")))
	var fire_sub := "松手射" if qs_br else ("长按重击" if (is_melee_ow and not in_party and not in_duo and bool(game.get("grounded"))) else ("自动射" if (assist.fire_mode == AimAssist.FireMode.AUTO_FIRE and not is_melee_ow) else ("镜+射" if (assist.fire_mode == AimAssist.FireMode.HYBRID_ADS and not is_melee_ow) else "拖瞄")))
	var fire_col := Color("ffdc72") if (counter_hot or hud._sniper_quick_scope or hud._auto_firing or heavy_prog > 0.0) else Color("ff6c52")

	_add_circle(buttons, "fire", fire_lbl, Vector2(rx - 224.0 * sp, by + 34.0 * sp), 50.0 * bs, fire_col, counter_hot or hud._sniper_quick_scope or hud._auto_firing, true, fire_sub, heavy_prog, counter_hot)
	if hud._sniper_quick_scope:
		_add_circle(buttons, "qs_cancel", "取消", Vector2(rx - 314.0 * sp, by - 166.0 * sp), 28.0 * bs, Color("ff5c5c"), hud._sniper_cancel_hover, false, "", -1.0, hud._sniper_cancel_hover)
	_add_circle(buttons, "jump", jump_lbl, Vector2(rx - 52.0 * sp, by - 58.0 * sp), 36.0 * bs, Color("d8f2ff"), bool(game.gliding))
	if not (in_party and is_melee_ow):
		_add_circle(buttons, "alt", alt_lbl, Vector2(rx - 146.0 * sp, by - 58.0 * sp), 34.0 * bs, Color("ffdc72") if parry_hot else Color("5ef6ff"), bool(game.aim) or parry_hot, false, "时机!" if parry_hot else "", -1.0, parry_hot)
	if bool(game.get("riding")):
		_add_circle(buttons, "stag_spur", "策马", Vector2(rx - 234.0 * sp, by - 72.0 * sp), 33.0 * bs, Color("68ffbe") if int(game.get("mount_spurs")) > 0 else Color("6e8896"), int(game.get("mount_spurs")) > 0, false, "x%d" % int(game.get("mount_spurs")))
	elif not in_br:
		# Open World Dash only (in BR, KEY_Q is hijacked by Left Lean — never show confusing Dash in BR!)
		_add_circle(buttons, "dash", "瞬步", Vector2(rx - 234.0 * sp, by - 72.0 * sp), 32.0 * bs, Color("72ffca") if dash_ok else Color("6e8896"), false, false, "", dash_prog)
	elif bool(game.royale.dropping):
		_add_circle(buttons, "br_dive", "俯冲", Vector2(rx - 234.0 * sp, by - 72.0 * sp), 36.0 * bs, Color("ffdc72"), bool(game.touch_sprint), false, "加速")
	if not in_instanced_arena:
		_add_circle(buttons, "crouch", crouch_lbl, Vector2(rx - 314.0 * sp, by - 22.0 * sp), 30.0 * bs, Color("9ec6ff"), crouch_on or prone_on or surf_on, false, crouch_sub, crouch_prog)
		_add_circle(buttons, "interact", e_lbl, Vector2(rx - 314.0 * sp, by + 64.0 * sp), 32.0 * bs, Color("ffd878") if has_hint else Color("8cc8dc"), has_hint, false, "", -1.0, has_hint)
	elif in_duo:
		var ward_cd: float = float(duel_ord.ward_cooldown) if duel_ord != null else 0.0
		var ward_ok := ward_cd <= 0.05
		var ward_prog := clampf(1.0 - ward_cd / 10.0, 0.0, 1.0) if not ward_ok else -1.0
		_add_circle(buttons, "duo_ward", "结界", Vector2(rx - 314.0 * sp, by + 44.0 * sp), 32.0 * bs, Color("65ffec") if ward_ok else Color("6e8896"), ward_ok, false, "护盾" if ward_ok else ("%.0fs" % ceilf(ward_cd)), ward_prog, ward_ok)

	var hi_y := maxf(392.0, by - 144.0 * sp)
	if in_br:
		var br: Node = game.royale
		var br_rel_prog := clampf(1.0 - float(br.reload_t) / maxf(0.01, float(br.reload_total)), 0.0, 1.0) if float(br.reload_t) > 0.01 else -1.0
		_add_circle(buttons, "reload", "换弹", Vector2(rx - 146.0 * sp, hi_y), 29.0 * bs, Color("ffe278"), br_rel_prog >= 0.0, false, "", br_rel_prog)
		var heal_prog := clampf(1.0 - float(br.heal_cast) / maxf(0.01, float(br.heal_total)), 0.0, 1.0) if float(br.heal_cast) > 0.01 else -1.0
		var heal_cnt := int(br.inv.medkits) + int(br.inv.first_aids) + int(br.inv.bandages) + int(br.inv.energy_drinks)
		var need_heal: bool = heal_cnt > 0 and (float(game.get("hp")) < 76.0 or float(br.shield) < 48.0)
		_add_circle(buttons, "br_heal", "医疗", Vector2(rx - 52.0 * sp, hi_y), 30.0 * bs, Color("68ffce") if heal_cnt > 0 else Color("6c7c8e"), heal_prog >= 0.0 or need_heal, false, "x%d" % heal_cnt, heal_prog, need_heal)
		if not br.planted_c4s.is_empty():
			_add_circle(buttons, "br_det_c4", "引爆", Vector2(rx - 234.0 * sp, hi_y - 6.0 * sp), 30.0 * bs, Color("ff4c42"), true, false, "C4x%d" % br.planted_c4s.size(), -1.0, true)
		else:
			var nade_cnt := 0
			for bc in br.inv.bombs.values(): nade_cnt += int(bc)
			_add_circle(buttons, "br_nade", "投掷", Vector2(rx - 234.0 * sp, hi_y - 6.0 * sp), 28.0 * bs, Color("ff9e58") if nade_cnt > 0 else Color("6c7c8e"), bool(br.cook_active), false, "x%d" % nade_cnt)
		if not bool(br.dropping):
			var lean_d: int = int(game.get("lean_dir"))
			# Always-available peek/lean buttons in BR (not gated behind ADS!) so players can pre-lean behind cover
			_add_circle(buttons, "lean_l", "左探", Vector2(rx - 388.0 * sp, by - 96.0 * sp), 27.0 * bs, Color("5ef6ff"), lean_d < 0)
			_add_circle(buttons, "lean_r", "右探", Vector2(rx - 318.0 * sp, by - 96.0 * sp), 27.0 * bs, Color("5ef6ff"), lean_d > 0)
		_add_pill(buttons, "w_next", "切枪械", Rect2(w * 0.5 - 168.0 * s, h - my - 42.0 * s, 80.0 * s, 36.0 * s), Color("5ef6ff"))
		_add_pill(buttons, "br_optic", "切倍镜", Rect2(w * 0.5 - 82.0 * s, h - my - 42.0 * s, 76.0 * s, 36.0 * s), Color("ffdc86"))
		_add_pill(buttons, "br_nade_next", "切雷种", Rect2(w * 0.5, h - my - 42.0 * s, 76.0 * s, 36.0 * s), Color("ff9e58"))
		_add_pill(buttons, "prone", "起身" if prone_on else "卧倒", Rect2(w * 0.5 + 82.0 * s, h - my - 42.0 * s, 76.0 * s, 36.0 * s), Color("9ec6ff"), prone_on)
	else:
		var duel_n: Variant = game.get("duel")
		if not bool(game.swimming) and duel_n != null:
			var wind_pct := clampf(float(duel_n.wind) / 100.0, 0.0, 1.0)
			var ult_ready := wind_pct >= 0.999
			_add_circle(buttons, "ult", "天风破", Vector2(rx - 52.0 * sp, hi_y), 33.0 * bs, Color("ffdc72") if ult_ready else Color("8aa8bc"), ult_ready, false, "满能" if ult_ready else ("%d%%" % floori(wind_pct * 100.0)), wind_pct, ult_ready)
		var chem_n: Variant = game.get("chemistry")
		if not bool(game.swimming) and not in_instanced_arena and not in_party and chem_n != null:
			if int(chem_n.grenades) > 0:
				_add_circle(buttons, "ow_grenade", "手雷", Vector2(rx - 146.0 * sp, hi_y), 28.0 * bs, Color("ff9e58"), false, false, "x%d" % int(chem_n.grenades))
			var grab_on: bool = int(chem_n.get("grabbed_idx")) >= 0
			var stasis_on: bool = int(chem_n.get("stasis_idx")) >= 0
			var can_grab: bool = grab_on or ("念力" in hint_txt)
			if not can_grab and game.get("camera") is Camera3D:
				var cam_c := game.get("camera") as Camera3D
				can_grab = int(chem_n.find_grabbable(cam_c.global_position, -cam_c.global_basis.z, 12.0)) >= 0
			if can_grab:
				_add_circle(buttons, "telekinesis", "放下" if grab_on else "念力", Vector2(rx - 234.0 * sp, hi_y), 28.0 * bs, Color("5ef6ff"), grab_on, false, "投掷" if grab_on else "抓物", -1.0, true)
			if can_grab or stasis_on:
				_add_circle(buttons, "stasis", "释放" if stasis_on else "时停", Vector2(rx - 314.0 * sp, hi_y), 27.0 * bs, Color("ffe048"), stasis_on, false, "", -1.0, stasis_on)
		_add_pill(buttons, "w_prev", "< 武器", Rect2(mx + 220.0 * s, h - my - 44.0 * s, 86.0 * s, 36.0 * s), Color("5ef6ff"))
		_add_pill(buttons, "w_next", "武器/轮盘", Rect2(mx + 312.0 * s, h - my - 44.0 * s, 96.0 * s, 36.0 * s), Color("ffdc86"))
