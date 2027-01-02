class_name CSMatchMeta
extends RefCounted
## Layer 3 CS 5v5 Match Telemetry, Round MVP, "88 in 3" Damage Breakdown, 1vN Clutch,
## Bot Takeover (E), Tactical Radio (Z/X/C/V), Refund/Rebuy, Career ELO & Warmup DM.

const DIFF_LABELS: Array[String] = ["新兵", "标准", "老兵", "大师"]
const FORMAT_LABELS: Array[String] = ["MR6 快局", "MR12 标准", "热身死斗"]
const CROSSHAIR_MODES: Array[String] = ["动态跟枪", "经典动态", "静态竞技"]
const CROSSHAIR_COLORS: Array[Color] = [Color("4eff88"), Color("5ef6ff"), Color("ffdc52"), Color("ffffff"), Color("ff5cc8")]

const RANK_TIERS := [
	{"min": 0,    "name": "白银新星", "col": Color("b8c4d0")},
	{"min": 1050, "name": "黄金新星", "col": Color("ffcf48")},
	{"min": 1200, "name": "大师守护", "col": Color("4ec8ff")},
	{"min": 1400, "name": "苍穹老鹰", "col": Color("a878ff")},
	{"min": 1650, "name": "全球精英", "col": Color("ff5a52")},
]
const CS_PREF_KEYS := ["map_id", "team", "bot_difficulty", "match_format", "crosshair_mode", "crosshair_color_idx", "scope_sens_mul", "crouch_toggle"]


static func load_cs_prefs(cs: CSMatchState, prefs: ConfigFile) -> void:
	if cs == null or prefs == null or not prefs.has_section("cs"):
		return
	var mid: Variant = prefs.get_value("cs", "map_id", cs.selected_map_id)
	if mid is String and mid in ["de_dust2", "de_mirage", "de_inferno", "de_skyport"]:
		cs.selected_map_id = mid
	var tm: Variant = prefs.get_value("cs", "team", cs.selected_start_team)
	if tm is int and tm in [CoreDefusalRules.Team.CT, CoreDefusalRules.Team.T]:
		cs.selected_start_team = tm
	var bd: Variant = prefs.get_value("cs", "bot_difficulty", cs.bot_difficulty)
	if bd is int: cs.bot_difficulty = clampi(bd, 0, DIFF_LABELS.size() - 1)
	var mf: Variant = prefs.get_value("cs", "match_format", cs.match_format)
	if mf is int: cs.match_format = clampi(mf, 0, FORMAT_LABELS.size() - 1)
	var cm: Variant = prefs.get_value("cs", "crosshair_mode", cs.crosshair_mode)
	if cm is int: cs.crosshair_mode = clampi(cm, 0, CROSSHAIR_MODES.size() - 1)
	var cc: Variant = prefs.get_value("cs", "crosshair_color_idx", cs.crosshair_color_idx)
	if cc is int: cs.crosshair_color_idx = clampi(cc, 0, CROSSHAIR_COLORS.size() - 1)
	var sc: Variant = prefs.get_value("cs", "scope_sens_mul", cs.scope_sens_mul)
	if sc is float or sc is int: cs.scope_sens_mul = clampf(float(sc), 0.50, 1.50)
	var ct: Variant = prefs.get_value("cs", "crouch_toggle", cs.crouch_toggle)
	if ct is bool: cs.crouch_toggle = ct


static func save_cs_prefs(cs: CSMatchState) -> bool:
	if cs == null or cs.game == null or cs.game.get("preferences") == null:
		return false
	var prefs: ConfigFile = cs.game.preferences
	prefs.set_value("cs", "map_id", cs.selected_map_id)
	prefs.set_value("cs", "team", cs.selected_start_team)
	prefs.set_value("cs", "bot_difficulty", cs.bot_difficulty)
	prefs.set_value("cs", "match_format", cs.match_format)
	prefs.set_value("cs", "crosshair_mode", cs.crosshair_mode)
	prefs.set_value("cs", "crosshair_color_idx", cs.crosshair_color_idx)
	prefs.set_value("cs", "scope_sens_mul", cs.scope_sens_mul)
	prefs.set_value("cs", "crouch_toggle", cs.crouch_toggle)
	if cs.game.has_method("save_preferences"):
		return bool(cs.game.save_preferences())
	if cs.game.get("preferences_error") == OK and cs.game.has_method("preferences_path"):
		var ok: bool = prefs.save(String(cs.game.preferences_path())) == OK
		if "settings_saved" in cs.game:
			cs.game.settings_saved = ok
		return ok
	return false


static func rank_for_elo(elo: int) -> Dictionary:
	var best: Dictionary = RANK_TIERS[0]
	for t in RANK_TIERS:
		if elo >= int(t.min):
			best = t
	return best


static func record_damage(cs: CSMatchState, attacker_name: String, victim_name: String, dmg: float, hs: bool, attacker_is_player: bool, victim_is_player: bool) -> void:
	if dmg <= 0.05:
		return
	if attacker_is_player and not victim_is_player:
		var rec: Dictionary = cs._round_dmg_given.get(victim_name, {"dmg": 0.0, "hits": 0, "hs": false})
		rec["dmg"] = float(rec.dmg) + dmg
		rec["hits"] = int(rec.hits) + 1
		rec["hs"] = bool(rec.hs) or hs
		cs._round_dmg_given[victim_name] = rec
	elif victim_is_player and not attacker_is_player:
		var rec_t: Dictionary = cs._round_dmg_taken.get(attacker_name, {"dmg": 0.0, "hits": 0, "hs": false})
		rec_t["dmg"] = float(rec_t.dmg) + dmg
		rec_t["hits"] = int(rec_t.hits) + 1
		rec_t["hs"] = bool(rec_t.hs) or hs
		cs._round_dmg_taken[attacker_name] = rec_t


static func record_kill_stattrak(cs: CSMatchState, wid: String) -> void:
	if not cs.game or not cs.game.progress or wid in ["he", "molo", "knife_back", "c4"]:
		return
	var st: Dictionary = cs.game.progress.cs_stattrak
	st[wid] = int(st.get(wid, 0)) + 1


static func check_clutch_callout(cs: CSMatchState) -> void:
	if not cs.player_alive or cs._clutch_announced or cs.match_format == 2:
		return
	if not (cs.rules.is_live_combat() or cs.rules.is_bomb_active()):
		return
	var counts := cs.alive_counts()
	var my_alive: int = counts.ct if cs.rules.player_team == CoreDefusalRules.Team.CT else counts.t
	var opp_alive: int = counts.t if cs.rules.player_team == CoreDefusalRules.Team.CT else counts.ct
	if my_alive == 1 and opp_alive >= 1:
		cs._clutch_announced = true
		cs._clutch_vs = opp_alive
		if cs.game and cs.game.sound:
			cs.game.sound.play("cs_c4_10s", -9.0, 1.15)
		cs._show_banner("1v%d 残局时刻 · CLUTCH!" % opp_alive, "全队唯一幸存者 · 保持冷静！", Color("ffcf48"), 2.8)


static func compute_round_mvp(cs: CSMatchState, objective_actor := "", objective_reason := "") -> Dictionary:
	var winner: int = cs.rules.last_winner
	var mvp_name := ""
	var mvp_sub := ""
	if not objective_actor.is_empty():
		mvp_name = objective_actor
		mvp_sub = objective_reason
		if objective_actor == "你":
			cs.player_mvps += 1
		else:
			for b in cs.bots:
				if String(b.name) == objective_actor:
					b["mvps"] = int(b.get("mvps", 0)) + 1
					break
	else:
		var best_score := -1.0
		var best_bot: Dictionary = {}
		var player_won := winner == cs.rules.player_team
		if player_won:
			var p_score := float(cs._round_kills) * 100.0 + cs._round_dmg_player
			best_score = p_score
			mvp_name = "你"
			mvp_sub = "%d 击杀 · %d 伤害" % [cs._round_kills, roundi(cs._round_dmg_player)]
		for b in cs.bots:
			if int(b.team) != winner:
				continue
			var rk := int(b.get("round_kills", 0))
			var sc := float(rk) * 100.0 + float(b.get("round_dmg", 0.0))
			if sc > best_score:
				best_score = sc
				best_bot = b
				mvp_name = String(b.name)
				mvp_sub = "%d 击杀" % rk if rk > 0 else "关键协防"
		if mvp_name == "你":
			cs.player_mvps += 1
		elif not best_bot.is_empty():
			best_bot["mvps"] = int(best_bot.get("mvps", 0)) + 1
	cs.last_mvp_name = mvp_name
	cs.last_mvp_reason = mvp_sub
	return {"name": mvp_name, "reason": mvp_sub}


static func try_takeover_bot(cs: CSMatchState) -> bool:
	## Authentic CS:GO Bot Takeover: press E while dead spectating an alive ally bot to take full control!
	if cs.player_alive or not (cs.rules.is_live_combat() or cs.rules.is_bomb_active()):
		return false
	var sb := cs.current_spectate_bot()
	if sb.is_empty() or not bool(sb.alive) or int(sb.team) != cs.rules.player_team or not is_instance_valid(sb.node):
		return false
	var bname := String(sb.name)
	cs.player_alive = true
	cs.player_hp = clampf(float(sb.hp), 1.0, 100.0)
	cs.player_local_xz = Vector2(sb.local_xz)
	cs.player_y = float(sb.get("y", 0.0))
	cs.player_yaw = float(sb.yaw)
	cs.player_pitch = 0.0
	cs.player_vel_xz = Vector2.ZERO
	cs.player_vy = 0.0
	cs.player_grounded = true
	cs.player_crouching = false
	cs._death_cam_t = 0.0
	cs._fast_forwarding = false
	# Inherit bot's live combat loadout (armor/weapons/utility/C4) while preserving player's personal $money!
	var my_money := int(cs.player_wallet.get("money", 800))
	var bw: Dictionary = sb.wallet
	for k in ["primary", "secondary", "armor", "helmet", "defuse_kit", "he", "flash", "smoke", "molo"]:
		cs.player_wallet[k] = bw.get(k, cs.player_wallet.get(k))
	cs.player_wallet["money"] = my_money
	cs.player_has_c4 = bool(sb.has_c4)
	# Retire controlled bot cleanly for this round without counting a death!
	sb.alive = false
	sb.has_c4 = false
	sb["taken_over"] = true
	(sb.node as Node3D).visible = false
	cs._refill_player_ammo()
	if is_instance_valid(cs.viewmodel):
		cs.viewmodel.visible = true
	var has_p := not String(cs.player_wallet.get("primary", "")).is_empty()
	cs.select_slot(1 if has_p else 2, false)
	if cs.game and cs.game.sound:
		cs.game.sound.play("cs_burst_toggle", -9.0, 1.25)
	cs._show_banner("已接管队友 · %s" % bname, "继承当前位置、血量与装备继续战斗！", Color("5ef6b8"), 2.4)
	cs.mark_hud_dirty()
	return true


static func issue_radio(cs: CSMatchState, order: String) -> void:
	if not cs.player_alive or cs.rules.phase in [CoreDefusalRules.Phase.HALFTIME, CoreDefusalRules.Phase.MATCH_OVER]:
		return
	var labels := {
		"FOLLOW": ["全员跟紧我!", "盟友已响应集结指令"],
		"GOTO_A": ["全员进攻 / 支援 A 点!", "盟友正向 A 包点集结"],
		"GOTO_B": ["全员进攻 / 支援 B 点!", "盟友正向 B 包点集结"],
		"HOLD":   ["稳住架点防守!", "盟友已转入保守架枪"],
	}
	if not labels.has(order):
		return
	cs.radio_order = order
	cs.radio_order_t = 18.0
	if order == "GOTO_A" and cs.rules.player_team == CoreDefusalRules.Team.T:
		cs.t_target_site = "A"
	elif order == "GOTO_B" and cs.rules.player_team == CoreDefusalRules.Team.T:
		cs.t_target_site = "B"
	elif order == "FOLLOW":
		# Direct allied bots toward player's nearest nav waypoint
		var near_wp := ""
		var best_d := INF
		for k in cs.map_data.get("named_wps", {}).keys():
			var wp_id := int(cs.map_data.named_wps[k])
			var d := cs.player_local_xz.distance_to(Vector2(cs.map_data.waypoints[wp_id]))
			if d < best_d:
				best_d = d; near_wp = String(k)
		cs.bot_bb["follow_wp"] = near_wp
	for b in cs.bots:
		if bool(b.alive) and int(b.team) == cs.rules.player_team:
			b.goal_wp = ""
	if cs.game and cs.game.sound:
		cs.game.sound.play("click", -10.5, 1.48)
	var pair: Array = labels[order]
	cs._show_banner("无线电 · " + String(pair[0]), String(pair[1]), Color("5ef6ff"), 1.8)


static func refund_last_purchase(cs: CSMatchState) -> bool:
	if not cs.player_alive or not cs.rules.can_buy() or not cs._in_buy_zone() or cs._round_purchases.is_empty():
		return false
	var last: Dictionary = cs._round_purchases.back()
	var item_id := String(last.get("id", ""))
	if last.has("prev_primary"):
		var wcfg_p: Dictionary = cs.weapon_cfg(item_id)
		if String(cs.player_wallet.get("primary", "")) != item_id or int(cs.ammo_mag.get(item_id, 0)) < int(wcfg_p.get("mag_size", 0)) or int(cs.ammo_reserve.get(item_id, 0)) < int(wcfg_p.get("reserve_max", 0)):
			cs._round_purchases.pop_back()
			return false
	elif last.has("prev_secondary"):
		var wcfg_s: Dictionary = cs.weapon_cfg(item_id)
		if String(cs.player_wallet.get("secondary", "")) != item_id or int(cs.ammo_mag.get(item_id, 0)) < int(wcfg_s.get("mag_size", 0)) or int(cs.ammo_reserve.get(item_id, 0)) < int(wcfg_s.get("reserve_max", 0)):
			cs._round_purchases.pop_back()
			return false
	elif item_id in ["he", "flash", "smoke", "molotov", "incendiary"]:
		var wk_chk := "molo" if item_id in ["molotov", "incendiary"] else item_id
		if int(cs.player_wallet.get(wk_chk, 0)) <= 0:
			cs._round_purchases.pop_back()
			return false
	cs._round_purchases.pop_back()
	var cost := int(last.get("cost", 0))
	CoreTacticalEconomy.add_money(cs.player_wallet, cost)
	if last.has("prev_primary"):
		cs.player_wallet["primary"] = String(last.prev_primary)
		if cs.active_slot == 1:
			cs.select_slot(1 if not String(cs.player_wallet.primary).is_empty() else 2, false)
	elif last.has("prev_secondary"):
		cs.player_wallet["secondary"] = String(last.prev_secondary)
		if cs.active_slot == 2:
			cs.select_slot(2, false)
	elif item_id == "kevlar":
		cs.player_wallet["armor"] = float(last.get("prev_armor", 0.0))
	elif item_id == "kevlar_helmet":
		cs.player_wallet["armor"] = float(last.get("prev_armor", 0.0))
		cs.player_wallet["helmet"] = bool(last.get("prev_helmet", false))
	elif item_id == "defuse_kit":
		cs.player_wallet["defuse_kit"] = false
	elif item_id in ["he", "flash", "smoke", "molotov", "incendiary"]:
		var wk := "molo" if item_id in ["molotov", "incendiary"] else item_id
		cs.player_wallet[wk] = maxi(0, int(cs.player_wallet.get(wk, 0)) - 1)
	if cs.game and cs.game.sound:
		cs.game.sound.play("click", -12.0, 0.88)
	cs._show_banner("已全额退款 +$%d" % cost, "当前资金 $%d" % int(cs.player_wallet.money), Color("5ef6b8"), 1.3)
	cs.mark_hud_dirty()
	return true


static func rebuy_previous(cs: CSMatchState) -> void:
	if not cs.player_alive or not cs.rules.can_buy() or not cs._in_buy_zone():
		return
	if cs._prev_round_buys.is_empty():
		cs.quick_buy_full()
		return
	var bought_n := 0
	for item_id in cs._prev_round_buys:
		var res := cs.buy(String(item_id))
		if bool(res.ok):
			bought_n += 1
	if bought_n > 0:
		cs._show_banner("已复购上一回合配置 (%d 项)" % bought_n, "剩余资金 $%d" % int(cs.player_wallet.money), Color("5ef6b8"), 1.6)


static func settle_career_on_match_over(cs: CSMatchState) -> int:
	var won := cs.rules.match_winner == cs.rules.player_team
	var is_dm := int(cs.match_format) == 2
	var net_m: Variant = cs.get_lan_net(false) if cs.has_method("get_lan_net") else null
	var is_lan_human: bool = net_m != null and bool(net_m.is_active()) and not (net_m.remote_peers as Dictionary).is_empty()
	var diff_mul: float = 1.25 if is_lan_human else float([0.35, 0.70, 1.0, 1.35][clampi(int(cs.get("bot_difficulty")), 0, 3)])
	var raw_elo := (28 if won else -18) + cs.player_mvps * 4 + (6 if cs.player_kills >= 12 else 0)
	var delta_elo := 0 if is_dm else roundi(float(raw_elo) * diff_mul)
	if cs.game and cs.game.progress:
		var pr = cs.game.progress
		if not is_dm:
			pr.cs_matches += 1
			if won:
				pr.cs_wins += 1
				pr.cs_map_wins[cs.current_map_id] = int(pr.cs_map_wins.get(cs.current_map_id, 0)) + 1
			pr.cs_mvps += cs.player_mvps
			pr.cs_elo = clampi(int(pr.cs_elo) + delta_elo, 600, 2600)
		pr.cs_kills += cs.player_kills
		pr.cs_hs_kills += cs.player_hs_kills
	return delta_elo


static func tick_deathmatch_respawns(cs: CSMatchState, dt: float) -> void:
	## Fast-paced Warmup DM (match_format == 2): instant 2.5s respawns, infinite $16000 buy anywhere, first to 30 kills!
	if cs.match_format != 2 or cs.rules.phase != CoreDefusalRules.Phase.LIVE:
		return
	cs.player_wallet["money"] = 16000
	if not cs.player_alive:
		cs._dm_respawn_t = maxf(0.0, cs._dm_respawn_t - dt)
		if cs._dm_respawn_t <= 0.0:
			var is_ct := cs.rules.player_team == CoreDefusalRules.Team.CT
			var sp_arr: Array = cs.map_data.get("ct_spawns", CSMapBuilder.CT_SPAWNS) if is_ct else cs.map_data.get("t_spawns", CSMapBuilder.T_SPAWNS)
			var pick: Vector2 = sp_arr[cs.rng.randi() % sp_arr.size()]
			cs.player_local_xz = pick
			cs.player_y = CSMapBuilder.floor_height_at(pick, 2.5, 0.44, cs.map_data, 0.5)
			cs.player_hp = 100.0; cs.player_alive = true
			cs.player_wallet["armor"] = 100.0; cs.player_wallet["helmet"] = true
			cs._refill_player_ammo()
			if is_instance_valid(cs.viewmodel): cs.viewmodel.visible = true
			cs.select_slot(1 if not String(cs.player_wallet.get("primary", "")).is_empty() else 2, false)
	for b in cs.bots:
		if not bool(b.alive):
			b["dm_respawn_t"] = float(b.get("dm_respawn_t", 2.8)) - dt
			if float(b.dm_respawn_t) <= 0.0:
				var sp_b: Array = cs.map_data.get("ct_spawns", CSMapBuilder.CT_SPAWNS) if bool(b.is_ct) else cs.map_data.get("t_spawns", CSMapBuilder.T_SPAWNS)
				var pt: Vector2 = sp_b[cs.rng.randi() % sp_b.size()]
				b.alive = true; b.hp = 100.0; b.local_xz = pt; b["death_t"] = 0.0
				b["y"] = CSMapBuilder.floor_height_at(pt, 2.5, 0.44, cs.map_data, 0.5)
				b.wallet["money"] = 16000
				b.wallet["armor"] = 100.0; b.wallet["helmet"] = true
				CoreTacticalEconomy.ai_autobuy(b.wallet, cs.catalog, bool(b.is_ct), false)
				var bw := String(b.wallet.get("primary", ""))
				if bw.is_empty():
					bw = String(b.wallet.get("secondary", "usp" if bool(b.is_ct) else "glock"))
				CSBotAI.equip_bot_weapon(b, bw)
				b["mag_left"] = int(cs.weapon_cfg(bw).get("mag_size", 30))
				var rn: Node3D = b.node as Node3D
				if is_instance_valid(rn):
					rn.visible = true
					rn.position = Vector3(cs.map_data.origin) + Vector3(pt.x, float(b.y), pt.y)
				var ci: Node3D = b.get("char_inst", null) as Node3D
				if is_instance_valid(ci): ci.rotation = Vector3.ZERO; ci.position = Vector3.ZERO
				var wh: Node3D = b.get("w_holder", null) as Node3D
				if is_instance_valid(wh): wh.visible = true
				b["dm_respawn_t"] = 2.8
	if cs.player_kills >= 30:
		cs.rules.match_winner = cs.rules.player_team
		cs.rules.phase = CoreDefusalRules.Phase.MATCH_OVER
		cs.mark_hud_dirty()
