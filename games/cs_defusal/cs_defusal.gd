class_name CSDefusal
extends CSMatchState
## Layer 3 Master Counter-Strike 5v5 Tactical Bomb Defusal Controller (Dust2/Mirage/Inferno/Skyport)
## Orchestrates CoreDefusalRules, CoreTacticalEconomy, CoreTacticalBallistics,
## CSClassicMaps, CSMapBuilder, CSViewmodel, CSBotAI, CSFXHelper, CSDrops & crisp FP gunplay.

var _prev_eye_world := Vector3.ZERO
var _curr_eye_world := Vector3.ZERO
var _hud_sync_acc := 0.0
var _hud_last_yaw := 0.0
var _hud_last_pitch := 0.0
var _lan_net: CSNet


func get_lan_net(create := false) -> CSNet:
	if game != null and game.get("cs_net") is CSNet:
		return game.cs_net as CSNet
	if _lan_net == null and create:
		_lan_net = CSNet.new()
		_lan_net.name = "CSLanNet"
		add_child(_lan_net)
		_lan_net.bind_match(self)
	return _lan_net


func toggle_lan_host() -> void:
	var net := get_lan_net(true)
	if net.is_active():
		net.close_room()
		_show_banner("已关闭 CS 局域网房间", "恢复单机 5v5 战术对战", Color("ffcf48"), 2.0)
	else:
		net.host_room(CSNet.DEFAULT_PORT)
	mark_hud_dirty()


func join_lan_local(ip := "") -> void:
	var net := get_lan_net(true)
	if net.is_active():
		return
	var use_ip := ip
	var use_port := CSNet.DEFAULT_PORT
	if use_ip.is_empty():
		var found := net.first_discovered_room()
		if not found.is_empty():
			use_ip = String(found.ip)
			use_port = int(found.port)
		else:
			use_ip = "127.0.0.1"
	net.join_room(use_ip, use_port)
	mark_hud_dirty()


static func clear_caches() -> void:
	CSFXHelper.clear_caches()
	CSMapBuilder.clear_caches()
	CSMapKit.clear_caches()
	CSViewmodel.clear_caches()
	CSBotAI.clear_caches()
	CSHudLayer.clear_caches()
	CSDrops.clear_caches()


func _ready() -> void:
	var parent_g := get_parent()
	if parent_g != null and parent_g.get("preferences") is ConfigFile:
		CSMatchMeta.load_cs_prefs(self, parent_g.preferences as ConfigFile)


func _exit_tree() -> void:
	clear_caches()


func _set_buy_menu(open: bool) -> void:
	if buy_menu_open == open:
		return
	buy_menu_open = open
	if open:
		map_picker_open = false
		_ads_held = false
	if game and not game.headless_test and game.mode == game.Mode.PLAY:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if (wants_visible_cursor() or game.is_mobile_ui()) else Input.MOUSE_MODE_CAPTURED
	mark_hud_dirty()


func _set_map_picker(open: bool) -> void:
	if map_picker_open == open:
		return
	map_picker_open = open
	_pending_map_switch = ""
	_pending_team_switch = -1
	if open:
		buy_menu_open = false
		_ads_held = false
		if game == null or not bool(game.headless_test):
			var net_d := get_lan_net(true)
			if not net_d.is_active():
				net_d.start_discovery()
	else:
		var net_s := get_lan_net(false)
		if net_s != null:
			net_s.stop_discovery()
	if game and not game.headless_test and game.mode == game.Mode.PLAY:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if (wants_visible_cursor() or game.is_mobile_ui()) else Input.MOUSE_MODE_CAPTURED
	mark_hud_dirty()


func request_map_switch(new_map_id: String, new_team := -1) -> void:
	var in_progress := active and (rules.round_num > 1 or rules.ct_score > 0 or rules.t_score > 0) and rules.phase != CoreDefusalRules.Phase.MATCH_OVER
	if in_progress and (_pending_map_switch != new_map_id or _pending_team_switch != new_team):
		_pending_map_switch = new_map_id
		_pending_team_switch = new_team
		if game and game.sound: game.sound.play("click", -12.0, 0.92)
		mark_hud_dirty()
		return
	_pending_map_switch = ""; _pending_team_switch = -1
	switch_map(new_map_id, new_team)


func refund_last_purchase() -> bool:
	return CSMatchMeta.refund_last_purchase(self)


func rebuy_previous() -> void:
	CSMatchMeta.rebuy_previous(self)


func try_takeover_bot() -> bool:
	return CSMatchMeta.try_takeover_bot(self)


func issue_radio(order: String) -> void:
	CSMatchMeta.issue_radio(self, order)


var _saved_ext_vis := {}

func switch_map(new_map_id: String, new_team := -1) -> void:
	var net_chk := get_lan_net(false)
	if net_chk != null and net_chk.is_active() and not net_chk.is_host:
		_show_banner("房主控制地图", "仅局域网房主可切换地图", Color("ffaa42"), 1.8)
		return
	selected_map_id = new_map_id
	var team_to_use := rules.player_team if new_team < 0 else new_team
	if new_team >= 0:
		selected_start_team = new_team
	CSMatchMeta.save_cs_prefs(self)
	if active and game:
		start(game, team_to_use, -1, new_map_id)


func _in_buy_zone() -> bool:
	if staging_ceasefire or match_format == 2:
		return true
	var is_ct := rules.player_team == CoreDefusalRules.Team.CT
	var sp_arr: Array = map_data.get("ct_spawns", CSMapBuilder.CT_SPAWNS) if is_ct else map_data.get("t_spawns", CSMapBuilder.T_SPAWNS)
	return player_local_xz.distance_to(Vector2(sp_arr[0])) <= BUY_ZONE_RADIUS


func start(owner: Node, p_team: int = -1, fixed_seed := -1, map_id := "") -> void:
	game = owner
	_ensure_catalog()
	var use_team: int = selected_start_team if p_team < 0 else p_team
	if p_team >= 0:
		selected_start_team = p_team
	if game.get("royale") != null and game.royale.active:
		game.royale.leave()
	var was_active := active
	if active:
		cleanup_match()
	else:
		_launched_from_title = game.mode == game.Mode.TITLE
		if game.mode == game.Mode.TITLE:
			game.mode = game.Mode.PLAY
		if game.has_method("park_solo"):
			game.park_solo()
	if game.has_method("on_enter_instanced_mode"):
		game.on_enter_instanced_mode()
	if not game.headless_test and game.is_mobile_ui() and is_instance_valid(game.mobile_hud):
		game.mobile_hud.trigger_warmup("正在加载 CS 5v5 战术战场...")
	if game.sound:
		game.sound.ensure_bank("cs")
		game.sound.ensure_bank("ext")
		game.sound.ensure_bank("hit")
		game.sound.silence() # Silence open-world wind/sea/BGM cleanly before tactical match!
		game.sound.set_cs_acoustics(true)
	if fixed_seed >= 0:
		rng.seed = fixed_seed
	else:
		rng.randomize()

	# Set active BEFORE Encounters.prepare() so open-world Sentinels NEVER spawn in CS 5v5!
	active = true
	current_map_id = map_id if not map_id.is_empty() else ("de_skyport" if fixed_seed >= 0 else selected_map_id)
	if not map_id.is_empty():
		selected_map_id = map_id
	map_picker_open = false
	scoreboard_open = false
	_action_hold = false
	player_kills = 0
	player_deaths = 0
	player_hs_kills = 0
	player_mvps = 0
	player_damage_dealt = 0.0
	last_mvp_name = ""; last_mvp_reason = ""; _match_elo_delta = 0
	_round_purchases.clear(); _prev_round_buys.clear(); _fast_forwarding = false
	_pending_map_switch = ""; _pending_team_switch = -1
	_match_credits_awarded = false
	_match_credits_earned = 0
	kill_feed.clear()
	if game.get("Encounters") != null:
		game.duel = game.Encounters.new()
		game.duel.prepare(game)

	if game.get("world") != null:
		if not was_active and "weather" in game.world:
			_saved_weather = int(game.world.weather)
		if game.world.has_method("set_weather") and game.get("Island") != null:
			game.world.visible = false
			game.world.set_weather(game.Island.Weather.CLEAR)
		if game.world.has_method("set_hour"):
			game.world.set_hour(10.5)
	_apply_cs_atmosphere()
	if not was_active:
		_saved_ext_vis.clear()
	for ext_k in ["metropolis", "events", "shrines", "interiors", "chemistry", "survival", "wanted", "spirit", "missions", "hero", "car", "boat", "shadow"]:
		var ext_n: Variant = game.get(ext_k)
		if ext_n and is_instance_valid(ext_n):
			if not was_active:
				_saved_ext_vis[ext_k] = (ext_n as Node3D).visible
			(ext_n as Node3D).visible = false

	map_data = CSClassicMaps.build_map(self, current_map_id)
	prop_root = Node3D.new(); prop_root.name = "CSDynamicProps"; add_child(prop_root)
	fp_cam = Camera3D.new(); fp_cam.name = "CSFirstPersonCam"; fp_cam.fov = _base_fov(); fp_cam.near = 0.025; fp_cam.far = 420.0
	add_child(fp_cam)
	viewmodel = CSViewmodel.new(); viewmodel.name = "CSViewmodel"; fp_cam.add_child(viewmodel)
	if game and game.has_method("apply_weapon_finish_to"):
		viewmodel.finish_applier = Callable(game, "apply_weapon_finish_to")
	fp_cam.current = true
	if not game.headless_test and (OS.has_feature("mobile") or game.is_mobile_ui()):
		CSFXHelper.prewarm_mobile_shaders(fp_cam)

	var win_target := 13 if match_format == 1 else 7
	rules.reset_match(use_team, win_target)
	player_wallet = CoreTacticalEconomy.make_wallet(use_team, 16000 if match_format == 2 else CoreTacticalEconomy.START_MONEY)
	_init_bot_wallets()
	_setup_round_entities()
	if match_format == 2:
		rules.skip_freeze()
		player_wallet["armor"] = 100.0; player_wallet["helmet"] = true

	game.hide_ui = false
	game.notice_time = 0.0
	game.switch(game.Mode.PLAY)
	game.sound.play("cs_halftime", -10.0, 1.05)
	var m_name := String(map_data.get("name_cn", "晴港沙城"))
	var fmt_s: String = CSMatchMeta.FORMAT_LABELS[clampi(match_format, 0, 2)]
	var sub_start := "第 1 回合 · 点右上「军械库」购枪 · 「一键全装」快速配装" if game.is_mobile_ui() else "第 1 回合 · 按 B 购枪 · F3 复购 · F6 设置/换图 · Z/X/C 无线电"
	_show_banner("%s · %s" % [m_name, fmt_s], sub_start, Color("5ef6ff"), 3.2)


func _init_bot_wallets() -> void:
	bots.clear()
	var p_team := rules.player_team
	var opp_team := CoreDefusalRules.Team.T if p_team == CoreDefusalRules.Team.CT else CoreDefusalRules.Team.CT
	for _i in 4:
		bots.append({"wallet": CoreTacticalEconomy.make_wallet(p_team, CoreTacticalEconomy.START_MONEY), "team": p_team, "kills": 0, "deaths": 0})
	for _i in 5:
		bots.append({"wallet": CoreTacticalEconomy.make_wallet(opp_team, CoreTacticalEconomy.START_MONEY), "team": opp_team, "kills": 0, "deaths": 0})


func _setup_round_entities(is_halftime := false) -> void:
	_clear_dynamic_props()
	var origin: Vector3 = map_data.origin
	t_target_site = "A" if rng.randf() < 0.52 else "B"

	if not _round_purchases.is_empty():
		_prev_round_buys.clear()
		for rp in _round_purchases:
			_prev_round_buys.append(String(rp.id))
	_round_purchases.clear()
	_round_dmg_given.clear(); _round_dmg_taken.clear(); _round_dmg_player = 0.0
	_clutch_announced = false; _clutch_vs = 0; _fast_forwarding = false; _crouch_toggled = false
	bot_bb = {"ct_alert_site": "", "ct_alert_t": 0.0, "ct_defuser_id": -1, "c4_retriever_id": -1}
	radio_order = ""; radio_order_t = 0.0
	var is_ct := rules.player_team == CoreDefusalRules.Team.CT
	var net_s := get_lan_net(false)
	var is_lan_cli := net_s != null and net_s.is_active() and not net_s.is_host
	var local_cid := (net_s.local_slot_bot_id if (is_lan_cli and net_s.local_slot_bot_id >= 0) else (0 if is_ct else 5))
	var p_spawns: Array = map_data.get("ct_spawns", CSMapBuilder.CT_SPAWNS) if is_ct else map_data.get("t_spawns", CSMapBuilder.T_SPAWNS)
	player_local_xz = p_spawns[local_cid % p_spawns.size()]
	player_vel_xz = Vector2.ZERO
	player_y = CSMapBuilder.floor_height_at(player_local_xz, 2.5, 0.44, map_data, 0.5)
	player_vy = 0.0; player_grounded = true
	player_crouching = false; player_walking = false; player_speed = 0.0
	_eye_h = PLAYER_EYE_STAND; _step_eye_off = 0.0; _crouch_tuck = 0.0; _jump_buf_t = 0.0; _coyote_t = 0.0; _prev_slot = 3
	_land_dip = 0.0; _land_slow_t = 0.0; _tag_slow_t = 0.0; _step_dist = 0.0; _strafe_inp = 0.0
	player_alive = true; player_hp = 100.0
	player_yaw = PI if is_ct else 0.0
	player_pitch = 0.0
	player_has_c4 = (not is_ct) and match_format != 2 and (not is_lan_cli)
	_player_planting = false; _player_defusing = false; _action_hold = false
	_plant_beep_acc = 0.0; _c4_led_t = 0.0; _c4_10s_played = false; _awp_bolt_t = 0.0; _awp_scope_t = 0.0; _awp_rescope = 0; _post_throw_switch_t = 0.0
	_nade_primed = false; _nade_throw_mode = 0; _reload_stage = 0; _burst_rem = 0; _burst_cd = 0.0; _death_cam_t = 0.0
	scoped_level = 0; flash_blind = 0.0; reload_t = 0.0
	spray_shots = 0; _spray_rec_acc = 0.0; recoil_heat = 0.0
	recoil_vis = Vector3.ZERO; recoil_vel = Vector3.ZERO; recoil_climb = Vector2.ZERO
	_ads_blend = 0.0; _ads_held = false; _round_kills = 0; _kill_emblem_t = 0.0; _fp_fov_punch = 0.0
	hitmarker_kill = false; damage_arcs.clear()
	spectate_idx = -1
	_set_buy_menu(false)
	if is_instance_valid(viewmodel):
		viewmodel.visible = true
		var hero_n: Variant = game.get("hero") if game != null else null
		viewmodel.weapon_finish = int(hero_n.finish) if is_instance_valid(hero_n) else 0
		viewmodel.set_team_ct(is_ct)
	_refill_player_ammo()
	var has_prim := not String(player_wallet.get("primary", "")).is_empty()
	select_slot(1 if has_prim else 2)

	var prev_bots := bots.duplicate()
	bots.clear()
	var ct_ids: Array[int] = []
	var t_ids: Array[int] = []
	for cid in 5:
		if cid != local_cid: ct_ids.append(cid)
	for tid in range(5, 10):
		if tid != local_cid: t_ids.append(tid)
	var ct_i := 0
	var t_i := 0
	var c4_given := player_has_c4
	for idx in prev_bots.size():
		var pb: Dictionary = prev_bots[idx]
		var w: Dictionary = pb.wallet
		var b_team: int = int(pb.team)
		var b_is_ct := b_team == CoreDefusalRules.Team.CT
		# Never let Host AI spend connected LAN human players' wallets!
		if int(pb.get("remote_peer_id", 0)) <= 0:
			CoreTacticalEconomy.ai_autobuy(w, catalog, b_is_ct, (idx % 4 == 2))
		var sp_arr: Array = map_data.get("ct_spawns", CSMapBuilder.CT_SPAWNS) if b_is_ct else map_data.get("t_spawns", CSMapBuilder.T_SPAWNS)
		var cid_use: int = ct_ids[ct_i] if (b_is_ct and ct_i < ct_ids.size()) else (t_ids[t_i] if (not b_is_ct and t_i < t_ids.size()) else idx)
		if b_is_ct: ct_i += 1
		else: t_i += 1
		var give_c4 := (not b_is_ct) and (not c4_given) and match_format != 2
		if give_c4: c4_given = true
		var sp_xz: Vector2 = sp_arr[(cid_use % 5) % sp_arr.size()]
		var sp_y := CSMapBuilder.floor_height_at(sp_xz, 2.5, 0.44, map_data, 0.5)
		var nb := CSBotAI.spawn_bot(prop_root, origin, cid_use, b_team, sp_xz, w, give_c4, sp_y)
		nb.kills = int(pb.get("kills", 0))
		nb.deaths = int(pb.get("deaths", 0))
		nb["mvps"] = int(pb.get("mvps", 0))
		nb["round_kills"] = 0
		nb["round_dmg"] = 0.0
		bots.append(nb)

	if net_s != null and net_s.is_active() and net_s.is_host:
		net_s.rebind_round_peers(is_halftime)
	_curr_eye_world = _player_eye_world()
	_prev_eye_world = _curr_eye_world
	_sync_camera_transform(0.0)
	mark_hud_dirty()


func _refill_player_ammo() -> void:
	ammo_mag.clear()
	ammo_reserve.clear()
	for wid in [String(player_wallet.get("primary", "")), String(player_wallet.get("secondary", "usp"))]:
		if wid.is_empty(): continue
		var wcfg := weapon_cfg(wid)
		ammo_mag[wid] = int(wcfg.get("mag_size", 12))
		ammo_reserve[wid] = int(wcfg.get("reserve_max", 36))


func select_slot(slot: int, apply_draw_cd := true) -> void:
	var target_id := ""
	match slot:
		1:
			target_id = String(player_wallet.get("primary", ""))
			if target_id.is_empty(): return
		2:
			target_id = String(player_wallet.get("secondary", ""))
			if target_id.is_empty(): return
		3: target_id = "knife"
		4:
			if int(player_wallet.get("he", 0)) <= 0: return
			target_id = "he"
		5:
			if int(player_wallet.get("flash", 0)) <= 0: return
			target_id = "flash"
		6:
			if int(player_wallet.get("smoke", 0)) <= 0: return
			target_id = "smoke"
		7:
			if int(player_wallet.get("molo", 0)) <= 0: return
			target_id = "molo"
		8:
			if not player_has_c4: return
			target_id = "c4"
		_: return
	if active_slot == 8 and slot != 8:
		_action_hold = false
	if slot != active_slot and active_slot in [1, 2, 3]:
		_prev_slot = active_slot
	var changed := (slot != active_slot) or (target_id != active_weapon_id)
	active_slot = slot
	active_weapon_id = target_id
	scoped_level = 0; _awp_bolt_t = 0.0; _awp_scope_t = 0.0; _awp_rescope = 0
	reload_t = 0.0; _reload_stage = 0; _burst_rem = 0; _burst_cd = 0.0
	_nade_primed = false; _nade_throw_mode = 0; _post_throw_switch_t = 0.0; _ads_held = false; _ads_blend = 0.0
	var draw_d := 0.56 if target_id == "awp" else (0.38 if target_id in ["ak47", "m4a1", "famas", "galil"] else (0.28 if target_id in ["mp9", "deagle", "usp", "glock"] else 0.22))
	if changed:
		# CS2-style clean swap: spray pattern, bloom heat and visual recoil reset on weapon change
		# so quick-switching never carries residual climb/heat into the new gun's first shot.
		spray_shots = 0; _spray_rec_acc = 0.0; recoil_heat = 0.0
		recoil_climb = Vector2.ZERO; _fp_fov_punch = 0.0
		recoil_vis = Vector3.ZERO; recoil_vel = Vector3.ZERO
		trigger_released = true
	if changed and apply_draw_cd and not staging_ceasefire:
		fire_cd = maxf(fire_cd, draw_d)
	if is_instance_valid(viewmodel):
		viewmodel.set_nade_primed(false)
		viewmodel.set_classic_pbr(current_map_id != "de_skyport")
		viewmodel.equip(target_id, draw_d if (changed and apply_draw_cd) else 0.14)
	if is_instance_valid(fp_cam):
		fp_cam.fov = _base_fov()
	mark_hud_dirty()


func toggle_scope() -> void:
	if not player_alive or _awp_bolt_t > 0.0:
		return
	var wcfg := weapon_cfg(active_weapon_id)
	if not bool(wcfg.get("scoped", false)):
		return
	scoped_level = (scoped_level + 1) % 3
	_awp_scope_t = 0.13 if scoped_level > 0 else 0.0
	if scoped_level == 0: _awp_rescope = 0
	if is_instance_valid(fp_cam):
		fp_cam.fov = [_base_fov(), 28.0, 12.0][scoped_level]
	if game and game.sound:
		game.sound.play("click", -12.0, 1.35)
	mark_hud_dirty()


func buy(item_id: String) -> Dictionary:
	if not active or not player_alive or (not rules.can_buy() and match_format != 2):
		return {"ok": false, "reason": "当前不在购买窗口内", "cost": 0}
	if not _in_buy_zone() and match_format != 2:
		return {"ok": false, "reason": "需返回出生点购买区", "cost": 0}
	var is_ct := rules.player_team == CoreDefusalRules.Team.CT
	var snap := {
		"id": item_id,
		"prev_armor": float(player_wallet.get("armor", 0.0)),
		"prev_helmet": bool(player_wallet.get("helmet", false)),
	}
	var ws_pre: Dictionary = catalog.get("weapons", {})
	if ws_pre.has(item_id):
		if int(ws_pre[item_id].get("slot", 1)) == 1: snap["prev_primary"] = String(player_wallet.get("primary", ""))
		else: snap["prev_secondary"] = String(player_wallet.get("secondary", ""))
	var res := CoreTacticalEconomy.buy_item(player_wallet, item_id, catalog, is_ct)
	if bool(res.ok):
		snap["cost"] = int(res.cost)
		_round_purchases.append(snap)
		var ws_map: Dictionary = catalog.get("weapons", {})
		if ws_map.has(item_id):
			var wcfg: Dictionary = ws_map[item_id]
			if int(wcfg.get("mag_size", 0)) > 0:
				ammo_mag[item_id] = int(wcfg.get("mag_size", 12))
				ammo_reserve[item_id] = int(wcfg.get("reserve_max", 36))
			select_slot(int(wcfg.get("slot", 1)))
		if game and game.sound:
			game.sound.play("upgrade", -12.0, 1.2)
		_show_banner(String(res.reason), "剩余资金 $%d" % int(player_wallet.money), Color("6effcc"), 1.6)
	else:
		if game and game.sound:
			game.sound.play("buzz", -16.0, 0.85)
		_show_banner(String(res.reason), "当前资金 $%d" % int(player_wallet.money), Color("ff7868"), 1.4)
	mark_hud_dirty()
	return res


func quick_buy_full() -> void:
	CSCombat.smart_quick_buy(self)


func _cycle_wheel_slot(step: int) -> void:
	var avail: Array[int] = []
	if not String(player_wallet.get("primary", "")).is_empty(): avail.append(1)
	if not String(player_wallet.get("secondary", "")).is_empty(): avail.append(2)
	avail.append(3)
	if int(player_wallet.get("he", 0)) > 0: avail.append(4)
	if int(player_wallet.get("flash", 0)) > 0: avail.append(5)
	if int(player_wallet.get("smoke", 0)) > 0: avail.append(6)
	if int(player_wallet.get("molo", 0)) > 0: avail.append(7)
	if player_has_c4: avail.append(8)
	var cur_i := avail.find(active_slot)
	if cur_i < 0: cur_i = 0
	select_slot(avail[posmod(cur_i + step, avail.size())])


func cycle_spectate(step := 1) -> void:
	var alive_list: Array[int] = []
	for i in bots.size():
		if bool(bots[i].alive) and int(bots[i].team) == rules.player_team:
			alive_list.append(i)
	if alive_list.is_empty():
		for i in bots.size():
			if bool(bots[i].alive): alive_list.append(i)
	if alive_list.is_empty():
		spectate_idx = -1
		return
	var pos := alive_list.find(spectate_idx)
	spectate_idx = alive_list[posmod(pos + step, alive_list.size())]
	mark_hud_dirty()


func current_spectate_bot() -> Dictionary:
	if spectate_idx >= 0 and spectate_idx < bots.size() and bool(bots[spectate_idx].alive):
		return bots[spectate_idx]
	for i in bots.size():
		if bool(bots[i].alive) and int(bots[i].team) == rules.player_team:
			spectate_idx = i
			return bots[i]
	for i in bots.size():
		if bool(bots[i].alive):
			spectate_idx = i
			return bots[i]
	return {}


func push_gunfire_ping(local_xz: Vector2, team: int) -> void:
	gunfire_pings.append({"xz": local_xz, "team": team, "t": 1.15})
	if gunfire_pings.size() > 12:
		gunfire_pings.pop_front()


func handle_input(event: InputEvent) -> bool:
	return CSInput.handle_input(self, event)


func _start_reload() -> void:
	if not player_alive or reload_t > 0.0 or active_slot not in [1, 2]:
		return
	var wcfg := weapon_cfg(active_weapon_id)
	var mag_cap := int(wcfg.get("mag_size", 12))
	var cur := int(ammo_mag.get(active_weapon_id, 0))
	var res := int(ammo_reserve.get(active_weapon_id, 0))
	if cur >= mag_cap or res <= 0:
		return
	reload_total = maxf(0.5, float(wcfg.get("reload_sec", 2.0)))
	reload_t = reload_total; _reload_stage = 0; _burst_rem = 0; scoped_level = 0
	if is_instance_valid(fp_cam): fp_cam.fov = _base_fov()
	CSCombat.alert_bots_to_sound(self, player_local_xz, 12.0, rules.player_team)
	mark_hud_dirty()


func _try_primary_action(initial_press: bool) -> void:
	if not player_alive or buy_menu_open or _player_planting or _player_defusing:
		return
	if rules.phase in [CoreDefusalRules.Phase.FREEZE_BUY, CoreDefusalRules.Phase.HALFTIME, CoreDefusalRules.Phase.MATCH_OVER]:
		return
	if active_slot in [4, 5, 6, 7]:
		if initial_press:
			_throw_utility(active_weapon_id)
		return
	if active_slot == 8:
		_action_hold = true
		return
	if fire_cd > 0.0 or reload_t > 0.0:
		return
	var wcfg := weapon_cfg(active_weapon_id)
	if not bool(wcfg.get("auto", false)) and not initial_press and not trigger_released:
		return
	trigger_released = false
	if active_slot == 3:
		_melee_slash(wcfg)
		return
	var cur := int(ammo_mag.get(active_weapon_id, 0))
	if cur <= 0:
		_start_reload()
		return
	var is_burst := bool(wcfg.get("burst", false)) and bool(_burst_modes.get(active_weapon_id, false))
	ammo_mag[active_weapon_id] = cur - 1
	var rpm := maxf(30.0, float(wcfg.get("rpm", 400.0)))
	fire_cd = 0.44 if is_burst else (60.0 / rpm)
	if is_burst:
		_burst_rem = mini(2, cur - 1)
		_burst_cd = 0.068
	_fire_player_bullet(wcfg)
	mark_hud_dirty()


func _aim_basis() -> Basis:
	## Pure 1:1 mouse aim basis (single-source spray pattern applied ONCE in CoreTacticalBallistics!).
	return Basis.from_euler(Vector3(clampf(player_pitch, -1.45, 1.45), player_yaw, 0.0))


func has_los_to_point(pt: Vector3) -> bool:
	## Read-only LOS check against solid map geometry AND active smoke clouds (used by mobile aim assist).
	if not active or map_data.is_empty():
		return false
	var eye := _player_eye_world()
	if CoreTacticalBallistics.ray_blocked_by_smoke(eye, pt, smoke_clouds):
		return false
	var origin: Vector3 = map_data.origin
	var wr := CSMapBuilder.raycast_map(eye - origin, pt - origin, map_data)
	return (not bool(wr.hit)) or float(wr.dist) >= eye.distance_to(pt) - 0.35


func _melee_slash(wcfg: Dictionary) -> void:
	CSCombat.melee_slash(self, wcfg)


func _fire_player_bullet(wcfg: Dictionary) -> void:
	CSCombat.fire_player_bullet(self, wcfg)


func _kill_player(killer_name: String, wid: String, hs: bool, killer_team: int, killer_bot: Dictionary = {}, killer_pos := Vector3.ZERO) -> void:
	if not player_alive: return
	var drop_prim := String(player_wallet.get("primary", ""))
	var drop_m := int(ammo_mag.get(drop_prim, -1)) if not drop_prim.is_empty() else -1
	var drop_r := int(ammo_reserve.get(drop_prim, -1)) if not drop_prim.is_empty() else -1
	var drop_c4 := player_has_c4
	var drop_kit := rules.player_team == CoreDefusalRules.Team.CT and bool(player_wallet.get("defuse_kit", false))
	player_alive = false; player_hp = 0.0; player_deaths += 1; player_has_c4 = false
	_death_cam_t = 0.55
	_death_look_pt = killer_pos if killer_pos.length_squared() > 0.1 else (_player_eye_world() - _aim_basis().z * 6.0)
	_player_planting = false; _player_defusing = false; _action_hold = false; _nade_primed = false; _ads_held = false
	scoped_level = 0; reload_t = 0.0; _set_buy_menu(false)
	if is_instance_valid(fp_cam): fp_cam.fov = _base_fov()
	if is_instance_valid(viewmodel): viewmodel.visible = false
	CSDrops.drop_on_death(self, drop_prim, drop_c4, player_local_xz, player_y, drop_m, drop_r, drop_kit)
	CoreTacticalEconomy.reset_on_death(player_wallet)
	if not killer_bot.is_empty():
		CoreTacticalEconomy.award_kill(killer_bot.wallet, weapon_cfg(wid))
		killer_bot.kills = int(killer_bot.kills) + 1
	_push_kill(killer_name, "你", wid, hs, killer_team)
	_dm_respawn_t = 2.4
	var sub_msg := "2.4 秒后自动复活热身..." if match_format == 2 else ("点下方按钮可切换观战 / 接管队友 / 快进回合" if (game != null and game.is_mobile_ui()) else "左/右键切换观战  ·  按 E 接管队友  ·  按 F 快进本回合")
	_show_banner("已阵亡 · 观战队友中" if match_format != 2 else "已阵亡 · 即将复活", sub_msg, Color("ff6c5c"), 3.0)
	mark_hud_dirty()


func push_damage_arc(from_xz: Vector2, hs: bool, armored: bool) -> void:
	CSCombat.push_damage_arc(self, from_xz, hs, armored)


func _damage_bot(bot: Dictionary, dmg: float, hs: bool, armored: bool, wid: String, killer_name: String, killer_is_player: bool, hit_dir := Vector3.ZERO, show_hitmarker := true, wallbang := false) -> void:
	CSCombat.damage_bot(self, bot, dmg, hs, armored, wid, killer_name, killer_is_player, hit_dir, show_hitmarker, wallbang)


func fire_bot_shot(bot: Dictionary, from_w: Vector3, target_w: Vector3, target_info: Dictionary) -> void:
	CSCombat.fire_bot_shot(self, bot, from_w, target_w, target_info)


func _throw_utility(kind: String, throw_mode := 0) -> void:
	CSCombat.throw_utility(self, kind, throw_mode)


func _detonate_utility(nd: Dictionary) -> void:
	CSCombat.detonate_utility(self, nd)


func on_c4_planted(site: String, world_pos: Vector3, planter: String, planter_wallet: Dictionary = {}) -> void:
	if is_instance_valid(planted_c4_node): planted_c4_node.queue_free()
	var c4_res := CSFXHelper.spawn_planted_c4(prop_root, world_pos)
	planted_c4_node = c4_res.node
	planted_c4_led = c4_res.led
	if not planter_wallet.is_empty():
		CoreTacticalEconomy.award_plant(planter_wallet)
	if planter == "你":
		var net_p := get_lan_net(false)
		if net_p != null and net_p.is_active() and not net_p.is_host and net_p.connected:
			net_p.send_local_plant(site, world_pos)
	if game and game.sound:
		game.sound.play("gong", -8.0, 0.92)
		game.sound.play_voice("vo_cs_planted", -3.8, 3.0, true)
	_show_banner("C4 已安放于 %s 包点!" % site, "%s 完成布雷 (+$300) · 40 秒倒计时启动" % planter, Color("ff5c48"), 3.4)
	mark_hud_dirty()


func on_c4_defused(defuser: String, defuser_wallet: Dictionary = {}) -> void:
	if is_instance_valid(planted_c4_node): planted_c4_node.queue_free()
	planted_c4_node = null; planted_c4_led = null
	if not defuser_wallet.is_empty():
		CoreTacticalEconomy.award_defuse(defuser_wallet)
	if defuser == "你":
		var net_d := get_lan_net(false)
		if net_d != null and net_d.is_active() and not net_d.is_host and net_d.connected:
			net_d.send_local_defuse()
	if game and game.sound:
		var p_won := rules.player_team == CoreDefusalRules.Team.CT
		game.sound.play("cs_round_win" if p_won else "cs_round_loss", -7.0, 1.0)
		game.sound.play_voice("vo_cs_defused", -3.8, 3.0, true)
	_settle_round_economy()
	CSMatchMeta.compute_round_mvp(self, defuser, "惊险拆弹 (+$300)")
	_show_banner("C4 已拆除 · CT 获胜!", "★ 本回合 MVP: %s · 惊险拆弹成功 (+$300)" % defuser, Color("5ef6ff"), 3.8)
	mark_hud_dirty()


func _apply_reload_mag() -> void:
	var wcfg := weapon_cfg(active_weapon_id)
	var cap := int(wcfg.get("mag_size", 12))
	var cur := int(ammo_mag.get(active_weapon_id, 0))
	var res := int(ammo_reserve.get(active_weapon_id, 0))
	var take := mini(cap - cur, res)
	ammo_mag[active_weapon_id] = cur + take
	ammo_reserve[active_weapon_id] = res - take
	mark_hud_dirty()


func _has_defuse_los() -> bool:
	var p_eye := _player_eye_world()
	if p_eye.distance_to(rules.bomb_pos) > 2.65:
		return false
	var origin: Vector3 = map_data.origin
	var wr := CSMapBuilder.raycast_map(p_eye - origin, rules.bomb_pos + Vector3.UP * 0.12 - origin, map_data)
	return (not bool(wr.hit)) or float(wr.dist) >= p_eye.distance_to(rules.bomb_pos) - 0.35


func tick(dt: float) -> void:
	if not active or not game:
		return
	var net_live := get_lan_net(false)
	var lan_on := net_live != null and net_live.is_active()
	var local_play: bool = game.mode == game.Mode.PLAY
	if not local_play and not lan_on:
		return
	if is_instance_valid(fp_cam):
		var pw := fp_cam.get_node_or_null("CSMobileShaderPrewarm")
		if pw != null:
			var ttl := int(pw.get_meta("ttl", 0)) - 1
			if ttl <= 0: pw.queue_free()
			else: pw.set_meta("ttl", ttl)
	if _fast_forwarding:
		if player_alive or rules.phase in [CoreDefusalRules.Phase.ROUND_END, CoreDefusalRules.Phase.HALFTIME, CoreDefusalRules.Phase.MATCH_OVER]:
			_fast_forwarding = false
		else:
			var prev_m := bool(game.sound.muted) if (game and game.sound) else false
			if game and game.sound: game.sound.muted = true
			_fast_forwarding = false
			for _ff in 10:
				tick(0.03)
				if player_alive or rules.phase in [CoreDefusalRules.Phase.ROUND_END, CoreDefusalRules.Phase.HALFTIME, CoreDefusalRules.Phase.MATCH_OVER]:
					break
			if not player_alive and rules.phase not in [CoreDefusalRules.Phase.ROUND_END, CoreDefusalRules.Phase.HALFTIME, CoreDefusalRules.Phase.MATCH_OVER]:
				_fast_forwarding = true
			if game and game.sound: game.sound.muted = prev_m
			return
	fire_cd = maxf(0.0, fire_cd - dt)
	_awp_scope_t = maxf(0.0, _awp_scope_t - dt)
	hitmarker_t = maxf(0.0, hitmarker_t - dt)
	_kill_emblem_t = maxf(0.0, _kill_emblem_t - dt)
	round_banner_t = maxf(0.0, round_banner_t - dt)
	flash_blind = maxf(0.0, flash_blind - dt * (0.28 if flash_blind >= 0.55 else 0.46))
	var wcfg_now := weapon_cfg(active_weapon_id)
	# Decay recoil_heat ONLY between shots using per-weapon exponential tau (fixes mathematically dead bloom!)
	if fire_cd <= 0.0 and _burst_rem <= 0:
		var tau := maxf(0.18, float(wcfg_now.get("heat_decay_tau", 0.35))) * (0.62 if player_crouching else 1.0)
		recoil_heat = maxf(0.0, recoil_heat * exp(-dt / tau) - 0.02 * dt)
	_ads_blend = 0.0
	var lmb_held: bool = local_play and (Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) or (game != null and bool(game.touch_fire_held))) and not buy_menu_open and not map_picker_open
	var is_auto_w := bool(wcfg_now.get("auto", false)) and not (bool(wcfg_now.get("burst", false)) and bool(_burst_modes.get(active_weapon_id, false)))
	if fire_cd <= 0.0 and _burst_rem <= 0 and (not lmb_held or not is_auto_w):
		recoil_climb = recoil_climb.lerp(Vector2.ZERO, 1.0 - exp(-dt * 13.0))
		if recoil_climb.length_squared() < 0.000004: recoil_climb = Vector2.ZERO
		_spray_rec_acc += dt * 24.0
		if _spray_rec_acc >= 1.0:
			var dec := int(floorf(_spray_rec_acc))
			_spray_rec_acc -= float(dec)
			spray_shots = maxi(0, spray_shots - dec)
	else:
		_spray_rec_acc = 0.0
	if _burst_rem > 0 and player_alive and reload_t <= 0.0:
		_burst_cd -= dt
		if _burst_cd <= 0.0:
			var cur_b := int(ammo_mag.get(active_weapon_id, 0))
			if cur_b > 0:
				ammo_mag[active_weapon_id] = cur_b - 1
				_burst_rem -= 1
				_burst_cd = 0.068
				_fire_player_bullet(wcfg_now)
				mark_hud_dirty()
			else:
				_burst_rem = 0
	_land_dip = lerpf(_land_dip, 0.0, 1.0 - exp(-dt * 18.0))
	_step_eye_off = lerpf(_step_eye_off, 0.0, 1.0 - exp(-dt * 24.0))
	_jump_buf_t = maxf(0.0, _jump_buf_t - dt); _land_slow_t = maxf(0.0, _land_slow_t - dt)
	_tag_slow_t = maxf(0.0, _tag_slow_t - dt); _death_cam_t = maxf(0.0, _death_cam_t - dt)
	_fp_fov_punch = lerpf(_fp_fov_punch, 0.0, 1.0 - exp(-dt * 18.0))
	recoil_vel += (-260.0 * recoil_vis - 32.0 * recoil_vel) * dt
	recoil_vis = (recoil_vis + recoil_vel * dt).clamp(Vector3(-0.08, -0.07, -0.04), Vector3(0.14, 0.07, 0.04))
	if _awp_bolt_t > 0.0:
		_awp_bolt_t = maxf(0.0, _awp_bolt_t - dt)
		if _awp_bolt_t <= 0.0:
			if game and game.sound: game.sound.play("cs_awp_bolt", -10.5, 1.0)
			if _awp_rescope > 0 and player_alive and active_weapon_id == "awp" and reload_t <= 0.0:
				scoped_level = _awp_rescope; _awp_rescope = 0; _awp_scope_t = 0.13
				if is_instance_valid(fp_cam): fp_cam.fov = [_base_fov(), 28.0, 12.0][scoped_level]
				mark_hud_dirty()
	if _post_throw_switch_t > 0.0:
		_post_throw_switch_t = maxf(0.0, _post_throw_switch_t - dt)
		if _post_throw_switch_t <= 0.0 and player_alive and active_slot in [4, 5, 6, 7]:
			var fb_s := 1 if not String(player_wallet.get("primary", "")).is_empty() else (2 if not String(player_wallet.get("secondary", "")).is_empty() else 3)
			select_slot(fb_s, false)
	if _c4_led_t > 0.0:
		_c4_led_t = maxf(0.0, _c4_led_t - dt)
		if is_instance_valid(planted_c4_led): planted_c4_led.visible = _c4_led_t > 0.0
	for di in range(damage_arcs.size() - 1, -1, -1):
		damage_arcs[di].t = float(damage_arcs[di].t) - dt
		if float(damage_arcs[di].t) <= 0.0: damage_arcs.remove_at(di)
	for gi in range(gunfire_pings.size() - 1, -1, -1):
		gunfire_pings[gi].t = float(gunfire_pings[gi].t) - dt
		if float(gunfire_pings[gi].t) <= 0.0: gunfire_pings.remove_at(gi)
	if buy_menu_open and (not (rules.can_buy() or match_format == 2) or not player_alive or not _in_buy_zone()):
		_set_buy_menu(false)

	if reload_t > 0.0:
		reload_t = maxf(0.0, reload_t - dt)
		var r_frac := 1.0 - (reload_t / maxf(0.01, reload_total))
		if _reload_stage == 0 and r_frac >= 0.14:
			_reload_stage = 1
			if game and game.sound: game.sound.play("cs_mag_out", -11.0, 1.0)
		elif _reload_stage == 1 and r_frac >= 0.60:
			_reload_stage = 2
			if game and game.sound: game.sound.play("cs_mag_in", -10.0, 1.0)
		elif _reload_stage == 2 and r_frac >= 0.88:
			_reload_stage = 3
			if game and game.sound: game.sound.play("cs_bolt_rack", -10.5, 1.0)
			_apply_reload_mag() # Chambering loads magazine right on bolt-rack sound!
		if reload_t <= 0.0:
			if _reload_stage < 3: _apply_reload_mag()
			_reload_stage = 0

	# Evaluate plant/defuse intent & run player movement BEFORE firing (eliminates 1-frame stale velocity on counter-strafe!)
	var is_ct := rules.player_team == CoreDefusalRules.Team.CT
	var p_site := CSMapBuilder.site_at(player_local_xz, map_data, player_y)
	var p_wants_plant := local_play and player_alive and (not is_ct) and match_format != 2 and player_has_c4 and rules.is_live_combat() and _action_hold and not p_site.is_empty()
	var p_wants_defuse := local_play and player_alive and is_ct and rules.bomb_planted and rules.is_bomb_active() and _action_hold and _has_defuse_los()
	if p_wants_plant and not _player_planting:
		_pre_plant_slot = active_slot if active_slot != 8 else (1 if not String(player_wallet.get("primary", "")).is_empty() else 2)
		_plant_beep_acc = 0.0
		if active_slot != 8: select_slot(8, false)
		CSCombat.alert_bots_to_sound(self, player_local_xz, 18.0, rules.player_team)
	elif not p_wants_plant and _player_planting and active_slot == 8 and player_alive:
		select_slot(_pre_plant_slot, true)
	if p_wants_defuse and not _player_defusing:
		if game and game.sound: game.sound.play("cs_defuse_snip", -8.0, 1.0)
		CSCombat.alert_bots_to_sound(self, player_local_xz, 18.0, rules.player_team)
	_player_planting = p_wants_plant
	_player_defusing = p_wants_defuse
	if _player_planting:
		_plant_beep_acc += dt
		if _plant_beep_acc >= 0.42:
			_plant_beep_acc -= 0.42
			if game and game.sound: game.sound.play("cs_c4_beep", -14.0, rng.randf_range(0.92, 1.18))

	if local_play:
		_step_player_movement(dt)
		if lmb_held:
			_try_primary_action(false)
	else:
		player_speed = 0.0

	# Tick Shared Team Blackboard + 9 Tactical Bots & real LOS radar spotting (10Hz throttle!)
	radio_order_t = maxf(0.0, radio_order_t - dt)
	CSBotAI.update_team_blackboard(self, dt)
	for bot in bots:
		CSBotAI.tick_bot(bot, dt, self, rules, map_data, t_target_site, rng)
	if Engine.get_physics_frames() % 6 == 0:
		CSBotAI.update_radar_spotting(self)

	# Single-planter & single-defuser arbitration
	var origin: Vector3 = map_data.origin
	if rules.is_live_combat() and not rules.bomb_planted and match_format != 2:
		if p_wants_plant:
			var p_pos := origin + Vector3(player_local_xz.x, player_y, player_local_xz.y)
			if rules.step_plant(dt, true, p_site, p_pos):
				player_has_c4 = false; _action_hold = false; _player_planting = false
				select_slot(_pre_plant_slot, false)
				on_c4_planted(p_site, p_pos, "你", player_wallet)
		else:
			var planter_bot: Dictionary = {}
			for b in bots:
				if bool(b.alive) and bool(b.get("wants_plant", false)): planter_bot = b; break
			if not planter_bot.is_empty():
				var bx: Vector2 = planter_bot.local_xz
				var b_pos := origin + Vector3(bx.x, float(planter_bot.get("y", 0.0)), bx.y)
				if rules.step_plant(dt, true, String(planter_bot.plant_site), b_pos):
					planter_bot.has_c4 = false
					var cb: Node3D = planter_bot.get("c4_back", null) as Node3D
					if is_instance_valid(cb): cb.visible = false
					on_c4_planted(String(planter_bot.plant_site), b_pos, String(planter_bot.name), planter_bot.wallet)
			else:
				rules.step_plant(dt, false, "", Vector3.ZERO)
	elif rules.is_bomb_active() and rules.bomb_planted:
		if p_wants_defuse:
			if rules.step_defuse(dt, true, bool(player_wallet.get("defuse_kit", false))):
				_action_hold = false; _player_defusing = false
				on_c4_defused("你", player_wallet)
		else:
			var defuser_bot: Dictionary = {}
			for b in bots:
				if bool(b.alive) and bool(b.get("wants_defuse", false)): defuser_bot = b; break
			if not defuser_bot.is_empty():
				if rules.step_defuse(dt, true, bool(defuser_bot.wallet.get("defuse_kit", false))):
					on_c4_defused(String(defuser_bot.name), defuser_bot.wallet)
			else:
				rules.step_defuse(dt, false, false)

	_tick_nades_and_fx(dt)
	if _lan_net != null and (_lan_net.is_active() or _lan_net.discovering):
		_lan_net.tick(dt)
	for pickup_ev in CSDrops.tick_drops(self, dt):
		CSBotAI.equip_bot_weapon(pickup_ev.bot, String(pickup_ev.weapon_id))
	CSMatchMeta.check_clutch_callout(self)
	CSMatchMeta.tick_deathmatch_respawns(self, dt)

	var net_tick := get_lan_net(false)
	var is_lan_client_tick := net_tick != null and net_tick.is_active() and not net_tick.is_host
	var counts := alive_counts()
	var prev_phase := rules.phase
	var ev := rules.tick(dt, counts.ct, counts.t) if (match_format != 2 and not is_lan_client_tick) else {"beep": false, "bomb_exploded": false, "round_ended": false, "entered_halftime": false, "halftime_swap": false, "start_next_round": false}
	if prev_phase == CoreDefusalRules.Phase.FREEZE_BUY and rules.phase == CoreDefusalRules.Phase.LIVE and game and game.sound:
		game.sound.play_voice("vo_cs_start", -4.2, 4.0)
	if bool(ev.beep):
		_c4_led_t = 0.095
		if is_instance_valid(planted_c4_led): planted_c4_led.visible = true
		if game.sound:
			game.sound.play_3d("cs_c4_beep", rules.bomb_pos, -4.5, lerpf(1.28, 1.0, clampf(rules.bomb_timer / 40.0, 0.0, 1.0)), 78.0)
	if bool(ev.bomb_exploded):
		if game.fx:
			game.fx.burst(rules.bomb_pos + Vector3.UP * 1.5, "ff6a28", 56, 3.0)
			game.fx.pulse(rules.bomb_pos + Vector3.UP * 0.5, "ff9e42", 24.0, Vector3.UP)
		if game.sound: game.sound.play_3d("blast", rules.bomb_pos, -2.5, 0.48, 160.0)
		var shk := clampf(1.0 - _player_eye_world().distance_to(rules.bomb_pos) / 58.0, 0.2, 1.0)
		recoil_vel += Vector3(1.1 * shk, rng.randf_range(-0.6, 0.6) * shk, rng.randf_range(-0.8, 0.8) * shk)
		# Authentic CS2 C4 distance-falloff lethal blast (~32m blast radius, forces real save/escape tension!)
		if player_alive:
			var pd_c4 := _player_eye_world().distance_to(rules.bomb_pos)
			if pd_c4 < 32.0:
				var c4_dmg := 450.0 * exp(-pow(pd_c4 / 15.5, 2.0))
				player_hp = maxf(0.0, player_hp - c4_dmg)
				game.red_edge = maxf(game.red_edge, clampf(c4_dmg / 90.0, 0.25, 0.95))
				if player_hp <= 0.0:
					_kill_player("C4 爆炸", "c4", false, CoreDefusalRules.Team.T, {}, rules.bomb_pos)
		for b_c4 in bots:
			if not bool(b_c4.alive) or not is_instance_valid(b_c4.node): continue
			var bd_c4 := ((b_c4.node as Node3D).global_position + Vector3.UP).distance_to(rules.bomb_pos)
			if bd_c4 < 32.0:
				var b_dmg := 450.0 * exp(-pow(bd_c4 / 15.5, 2.0))
				_damage_bot(b_c4, b_dmg, false, false, "c4", "C4 爆炸", false, Vector3.UP, false, false)
	if rules.bomb_planted and rules.bomb_timer <= 10.0 and not _c4_10s_played:
		_c4_10s_played = true
		if game and game.sound: game.sound.play("cs_c4_10s", -8.0, 1.0)
	if bool(ev.round_ended):
		_fast_forwarding = false
		_settle_round_economy()
		var mvp := CSMatchMeta.compute_round_mvp(self)
		if game and game.sound:
			game.sound.play("cs_round_win" if rules.last_winner == rules.player_team else "cs_round_loss", -7.5, 1.0)
			game.sound.play_voice("vo_cs_ct_win" if rules.last_winner == CoreDefusalRules.Team.CT else "vo_cs_t_win", -4.0, 3.0, true)
		var win_col := Color("5ef6ff") if rules.last_winner == CoreDefusalRules.Team.CT else Color("ff9e58")
		var mvp_s := (" · ★ MVP %s (%s)" % [String(mvp.name), String(mvp.reason)]) if not String(mvp.name).is_empty() else ""
		_show_banner(rules.last_win_reason, "比分 CT %d : %d T%s" % [rules.ct_score, rules.t_score, mvp_s], win_col, 4.4)
	if bool(ev.get("entered_halftime", false)):
		if game and game.sound: game.sound.play("cs_halftime", -7.0, 1.0)
		_show_banner("半场换边 · HALFTIME", "CT %d : %d T · 即将攻防互换" % [rules.ct_score, rules.t_score], Color("ffdc86"), 4.0)
	var did_halftime := bool(ev.halftime_swap)
	if did_halftime:
		CoreTacticalEconomy.reset_for_halftime(player_wallet, rules.player_team)
		for b in bots:
			b.team = CoreDefusalRules.Team.T if int(b.team) == CoreDefusalRules.Team.CT else CoreDefusalRules.Team.CT
			CoreTacticalEconomy.reset_for_halftime(b.wallet, int(b.team))
		_show_banner("攻防互换完成 · 手枪局", "经济重置 ($800) · 点右上「军械库」购甲开战" if game.is_mobile_ui() else "经济重置 ($800) · 按 B 购甲开战", Color("ffdc86"), 3.2)
	if bool(ev.start_next_round):
		_setup_round_entities(did_halftime)
		if not did_halftime:
			var r_sub := ("CT %d : %d T  ·  右上角「军械库」/「一键全装」" if game.is_mobile_ui() else "CT %d : %d T  ·  按 B 购买军械 · F4 一键买枪") % [rules.ct_score, rules.t_score]
			_show_banner("第 %d 回合" % rules.round_num, r_sub, Color("5ef6ff"), 2.6)
	if rules.phase == CoreDefusalRules.Phase.MATCH_OVER and not _match_credits_awarded:
		_match_credits_awarded = true
		_fast_forwarding = false
		var won := rules.match_winner == rules.player_team
		_match_credits_earned = (260 if won else 120) + player_kills * 18 + player_hs_kills * 10 + player_mvps * 25
		_match_elo_delta = CSMatchMeta.settle_career_on_match_over(self)
		if game and game.progress:
			game.progress.credits += _match_credits_earned
			game.save()
		if game and game.sound: game.sound.play("cs_victory" if won else "cs_defeat", -6.5, 1.0)
		if game and not game.headless_test: Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		mark_hud_dirty()

	for i in range(kill_feed.size() - 1, -1, -1):
		kill_feed[i].t = float(kill_feed[i].t) - dt
		if float(kill_feed[i].t) <= 0.0:
			kill_feed.remove_at(i)
			mark_hud_dirty()
	_sync_camera_transform(dt)


func _step_player_movement(dt: float) -> void:
	CSCombat.step_player_movement(self, dt)


func _apply_live_fp_cam(eye_override := Vector3.INF) -> void:
	fp_cam.global_position = eye_override if eye_override.is_finite() else _player_eye_world()
	fp_cam.rotation = Vector3(clampf(player_pitch + recoil_vis.x + recoil_climb.x, -1.46, 1.46), player_yaw + recoil_vis.y + recoil_climb.y, recoil_vis.z)
	var hip_fov := lerpf(_base_fov(), _base_fov() * 0.84, _ads_blend)
	var base_fov: float = [hip_fov, 28.0, 12.0][clampi(scoped_level, 0, 2)]
	fp_cam.fov = base_fov + (_fp_fov_punch if scoped_level == 0 else _fp_fov_punch * 0.22)


func render_sync(dt: float) -> void:
	if not active or (game and game.headless_test) or not is_instance_valid(fp_cam) or not player_alive:
		return
	var frac := clampf(Engine.get_physics_interpolation_fraction(), 0.0, 1.0)
	var eye_interp := _prev_eye_world.lerp(_curr_eye_world, frac) if _prev_eye_world.distance_squared_to(_curr_eye_world) < 25.0 else _curr_eye_world
	_apply_live_fp_cam(eye_interp)
	if is_instance_valid(viewmodel):
		var r_frac := 1.0 - (reload_t / maxf(0.01, reload_total)) if reload_t > 0.0 else 0.0
		var p_frac := rules.plant_progress / CoreDefusalRules.PLANT_DURATION if rules.plant_progress > 0.0 else 0.0
		viewmodel.step(dt, player_speed, player_grounded, r_frac, scoped_level, p_frac, _strafe_inp, _ads_blend)
	# 120-144Hz native crosshair & recoil-projection HUD redraw (throttled when idle on mobile to save CanvasItem CPU!)
	if game and is_instance_valid(game.hud):
		if game.is_mobile_ui():
			_hud_sync_acc += dt
			var moving_cam := absf(player_yaw - _hud_last_yaw) > 0.0008 or absf(player_pitch - _hud_last_pitch) > 0.0008
			var active_fx := player_speed > 0.15 or recoil_vis.length_squared() > 0.00001 or recoil_climb.length_squared() > 0.00001 or hitmarker_t > 0.0 or _kill_emblem_t > 0.0 or flash_blind > 0.0 or reload_t > 0.0 or scoped_level > 0 or _ads_blend > 0.01
			var min_dt := 0.016 if (moving_cam or active_fx) else 0.10
			if _hud_sync_acc >= min_dt:
				_hud_sync_acc = 0.0
				_hud_last_yaw = player_yaw
				_hud_last_pitch = player_pitch
				game.hud.queue_redraw()
		else:
			game.hud.queue_redraw()


func _sync_camera_transform(dt: float) -> void:
	if not is_instance_valid(fp_cam): return
	if player_alive:
		_prev_eye_world = _curr_eye_world if dt > 0.0 else _player_eye_world()
		_curr_eye_world = _player_eye_world()
		_apply_live_fp_cam(_curr_eye_world)
		if game and game.headless_test and is_instance_valid(viewmodel):
			var r_frac := 1.0 - (reload_t / maxf(0.01, reload_total)) if reload_t > 0.0 else 0.0
			var p_frac := rules.plant_progress / CoreDefusalRules.PLANT_DURATION if rules.plant_progress > 0.0 else 0.0
			viewmodel.step(dt, player_speed, player_grounded, r_frac, scoped_level, p_frac, _strafe_inp, _ads_blend)
	else:
		if is_instance_valid(viewmodel): viewmodel.visible = false
		if _death_cam_t > 0.0:
			var prog := 1.0 - clampf(_death_cam_t / 0.55, 0.0, 1.0)
			var drop_p: Vector3 = Vector3(map_data.origin) + Vector3(player_local_xz.x, player_y + lerpf(1.48, 0.34, prog * prog), player_local_xz.y)
			fp_cam.global_position = drop_p
			if drop_p.distance_squared_to(_death_look_pt) > 0.04: fp_cam.look_at(_death_look_pt, Vector3.UP)
			fp_cam.rotation.z = lerpf(0.0, 0.38, prog)
			return
		CSCombat.update_spectate_camera(self)


func _fast_forward_round() -> void:
	if player_alive or rules.phase in [CoreDefusalRules.Phase.ROUND_END, CoreDefusalRules.Phase.HALFTIME, CoreDefusalRules.Phase.MATCH_OVER]:
		return
	_fast_forwarding = not _fast_forwarding
	mark_hud_dirty()


func _tick_nades_and_fx(dt: float) -> void:
	CSCombat.tick_nades_and_fx(self, dt)


func _settle_round_economy() -> void:
	player_wallet["alive_at_end"] = player_alive
	var wallets: Array = [player_wallet]
	for b in bots:
		b.wallet["alive_at_end"] = bool(b.alive)
		wallets.append(b.wallet)
	var streaks := CoreTacticalEconomy.award_round_result(
		wallets, rules.last_winner, rules.last_was_objective_win(),
		rules.bomb_planted, CoreDefusalRules.Team.T, rules.ct_loss_streak, rules.t_loss_streak, rules.last_timeout_win
	)
	rules.ct_loss_streak = int(streaks.ct_loss_streak)
	rules.t_loss_streak = int(streaks.t_loss_streak)


func get_combatants_for_enemy_check(my_team: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if rules.player_team != my_team and player_alive:
		out.append({"alive": true, "local_xz": player_local_xz, "eye_y": player_y + (PLAYER_EYE_CROUCH if player_crouching else PLAYER_EYE_STAND), "is_player": true})
	for b in bots:
		if bool(b.alive) and int(b.team) != my_team:
			out.append({"alive": true, "local_xz": b.local_xz, "eye_y": float(b.get("y", 0.0)) + 1.50, "is_player": false, "bot_ref": b})
	return out


func alive_counts() -> Dictionary:
	var ct := 1 if (player_alive and rules.player_team == CoreDefusalRules.Team.CT) else 0
	var t := 1 if (player_alive and rules.player_team == CoreDefusalRules.Team.T) else 0
	for b in bots:
		if not bool(b.alive): continue
		if int(b.team) == CoreDefusalRules.Team.CT: ct += 1
		else: t += 1
	return {"ct": ct, "t": t}


func _player_eye_world() -> Vector3:
	return map_data.origin + Vector3(player_local_xz.x, player_y + _eye_h + _land_dip + _step_eye_off, player_local_xz.y)


func _push_kill(killer: String, victim: String, wid: String, hs: bool, killer_team: int, wallbang := false) -> void:
	var w_map := {"he": "高爆手雷", "molo": "燃烧弹", "knife_back": "战术短刃(背刺)"}
	var wname := String(w_map[wid]) if w_map.has(wid) else String(weapon_cfg(wid).get("name", wid))
	kill_feed.push_front({"killer": killer, "victim": victim, "weapon": wname, "hs": hs, "wb": wallbang, "team": killer_team, "t": 5.5})
	while kill_feed.size() > 5: kill_feed.pop_back()
	var net_k := get_lan_net(false)
	if net_k != null and net_k.is_active() and net_k.is_host:
		net_k.broadcast_kill(killer, victim, wid, hs, killer_team)
	mark_hud_dirty()


func _show_banner(title: String, sub: String, col: Color, dur := 2.6) -> void:
	round_banner = title; round_banner_sub = sub; round_banner_col = col; round_banner_t = dur
	mark_hud_dirty()


func _clear_dynamic_props() -> void:
	if is_instance_valid(prop_root):
		for c in prop_root.get_children(): c.queue_free()
	planted_c4_node = null; planted_c4_led = null
	active_nades.clear(); smoke_clouds.clear(); fire_pools.clear(); gunfire_pings.clear(); tracers.clear(); decals.clear(); dropped_items.clear()


func _apply_cs_atmosphere() -> void:
	CSMapKit.apply_cs_environment(game, current_map_id, _saved_env)


func cleanup_match() -> void:
	active = false
	if game and game.sound:
		game.sound.set_cs_acoustics(false)
	CSMapKit.restore_cs_environment(game, _saved_env)
	_set_buy_menu(false); _set_map_picker(false)
	scoreboard_open = false; _action_hold = false; _player_planting = false; _player_defusing = false; _ads_held = false
	_clear_dynamic_props()
	if is_instance_valid(prop_root): prop_root.queue_free()
	prop_root = null
	if map_data.has("root") and is_instance_valid(map_data.root): (map_data.root as Node3D).queue_free()
	map_data.clear()
	if is_instance_valid(fp_cam): fp_cam.queue_free()
	fp_cam = null; viewmodel = null; bots.clear()
	CSHudLayer.clear_caches()
	if game and game.has_method("clear_battle"): game.clear_battle()


func leave() -> void:
	if not active: return
	var left_name := String(map_data.get("name_cn", "CS 5v5"))
	if _lan_net != null and _lan_net.is_active():
		_lan_net.close_room()
	cleanup_match()
	clear_caches()
	if game:
		if game.has_method("on_cs_standalone_leave"):
			game.on_cs_standalone_leave()
			return
		if game.get("world") != null:
			game.world.visible = true
			if game.world.has_method("set_weather"):
				game.world.set_weather(_saved_weather)
		for ext_k in ["metropolis", "events", "shrines", "interiors", "chemistry", "survival", "wanted", "spirit", "missions", "hero", "car", "boat", "shadow"]:
			var ext_n: Variant = game.get(ext_k)
			if ext_n and is_instance_valid(ext_n):
				(ext_n as Node3D).visible = bool(_saved_ext_vis.get(ext_k, ext_k in ["hero", "car", "shadow"]))
		_saved_ext_vis.clear()
		if game.get("camera") != null: game.camera.current = true
		if game.has_method("leave_battle"): game.leave_battle()
		if _launched_from_title:
			_launched_from_title = false
			if game.has_method("portrait"): game.portrait()
			if game.has_method("frame_title"): game.frame_title()
			game.switch(game.Mode.TITLE)
		else:
			if game.has_method("notify"): game.notify("已离开 %s · 返回自由探索" % left_name, 2.4)
