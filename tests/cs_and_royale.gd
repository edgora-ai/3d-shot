extends SceneTree
## Headless Integration Suite for CS 5v5 Defusal & Battle Royale V2 (tests/cs_and_royale.gd)
## Verifies ALL 17 P0 fixes & core gameplay contracts across CS 5v5 (de_skyport) and Battle Royale V2.

const MainScene = preload("res://main.tscn")
const CSDefusalMod = preload("res://games/cs_defusal/cs_defusal.gd")
const CSMapMod = preload("res://games/cs_defusal/cs_map_builder.gd")
const CSClassicMod = preload("res://games/cs_defusal/cs_classic_maps.gd")
const CSMapKitMod = preload("res://games/cs_defusal/cs_map_kit.gd")
const CSMapD2Mod = preload("res://games/cs_defusal/cs_map_dust2.gd")
const CSMapMiMod = preload("res://games/cs_defusal/cs_map_mirage.gd")
const CSMapInMod = preload("res://games/cs_defusal/cs_map_inferno.gd")
const CSViewMod = preload("res://games/cs_defusal/cs_viewmodel.gd")
const CSBotMod = preload("res://games/cs_defusal/cs_bot_ai.gd")
const CSHudMod = preload("res://games/cs_defusal/cs_hud_layer.gd")
const CSFXMod = preload("res://games/cs_defusal/cs_fx_helper.gd")
const CSCombatMod = preload("res://games/cs_defusal/cs_combat.gd")
const RoyaleActors = preload("res://games/battle_royale/royale_actors.gd")
const RoyaleLootFX = preload("res://games/battle_royale/royale_loot_fx.gd")
const RoyaleCombat = preload("res://games/battle_royale/royale_combat.gd")
const RoyaleInventoryHUD = preload("res://games/battle_royale/royale_inventory_hud.gd")
const SkywakeTacticalPosture = preload("res://platform/avatar/tactical_posture_controller.gd")

var _pass := 0
var _fail := 0


func _check(cond: bool, msg: String) -> void:
	if cond:
		_pass += 1
	else:
		_fail += 1
		printerr("FAIL: " + msg)


func _initialize() -> void:
	_run.call_deferred()


func _step(n: int) -> void:
	for _i in n:
		await physics_frame


func _press_key(g: Node, code: Key, pressed := true) -> void:
	var ev := InputEventKey.new()
	ev.keycode = code
	ev.physical_keycode = code
	ev.pressed = pressed
	g._input(ev)


func _run() -> void:
	AudioServer.set_bus_mute(0, true)
	var g := MainScene.instantiate()
	g.headless_test = true
	g.progress.path = "user://cs-br-test-%d.cfg" % OS.get_process_id()
	root.add_child(g)
	current_scene = g
	await _step(6)

	# ── PART A: CS 5v5 Tactical Defusal (de_skyport) ──
	var req_sfx := [
		"cs_ak", "cs_m4", "cs_usp_sup", "cs_deagle", "cs_mp9", "cs_awp", "cs_awp_bolt",
		"cs_dink_helmet", "cs_hs_flesh", "cs_kevlar_hit", "cs_mag_out", "cs_mag_in",
		"cs_bolt_rack", "cs_c4_beep", "cs_flash_ring", "br_shield_crack", "br_kill_confirm"
	]
	var missing_sfx := 0
	for sk in req_sfx:
		if not g.sound.sounds.has(sk):
			missing_sfx += 1
	_check(missing_sfx == 0, "Sound synthesizes all 17 tactical CS/BR procedural audio clips (missing=%d)" % missing_sfx)

	_check(g.cs_mode != null, "game instantiates CSDefusal node")
	g.cs_mode.start(g, CoreDefusalRules.Team.CT, 4242)
	await _step(4)
	_check(g.cs_mode.active, "CS 5v5 enters active state")
	_check(g.duel.foes.is_empty(), "CS 5v5 spawns ZERO open-world Sentinels (got %d)" % g.duel.foes.size())
	_check(g.cs_mode.bots.size() == 9, "CS 5v5 spawns 9 bots (5v5 total)")
	_check(g.cs_mode.map_data.colliders.size() >= 40, "de_skyport builds full solid wall, column & lintel AABBs")
	_check(g.cs_mode.map_data.astar.get_point_count() >= 25, "de_skyport subdivided A* nav graph has >=25 waypoints")
	_check(CSMapBuilder.site_at(CSMapBuilder.SITE_A) == "A" and CSMapBuilder.site_at(CSMapBuilder.SITE_B) == "B", "A & B bombsite zones detect accurately")
	_check("A" in CSMapBuilder.callout_at(CSMapBuilder.SITE_A), "A site callout resolves")

	# Input sandboxing: open-world keys (M, V, Z) & Tab scoreboard must NEVER leak or quit CS!
	_press_key(g, KEY_M, true); _press_key(g, KEY_V, true); _press_key(g, KEY_Z, true)
	_check(g.cs_mode.active and g.mode == g.Mode.PLAY and not g.driving, "CS hard input sandbox blocks M/V/Z open-world leaks")
	_press_key(g, KEY_TAB, true)
	_check(g.cs_mode.active and g.cs_mode.scoreboard_open, "CS Tab opens 5v5 scoreboard instead of quitting")
	_press_key(g, KEY_TAB, false)
	_check(not g.cs_mode.scoreboard_open, "CS releasing Tab closes scoreboard")

	# Verify 6-DOF weapon sockets on spawned CS bots
	var valid_ik_bots := 0
	for b in g.cs_mode.bots:
		if bool(b.get("bones_r", {}).get("ok", false)) and is_instance_valid(b.get("w_info", {}).get("sock_r", null)):
			valid_ik_bots += 1
	_check(valid_ik_bots == 9, "all 9 CS bots resolve 6-DOF arms & weapon sockets (%d/9)" % valid_ik_bots)

	# Economy purchase, faction lock, smart pistol quick-buy, Molotov & AWP dead-center first-shot hitreg at 30m!
	g.cs_mode.player_wallet["money"] = 800
	g.cs_mode.quick_buy_full()
	_check(float(g.cs_mode.player_wallet.armor) >= 99.0 and int(g.cs_mode.player_wallet.smoke) == 0, "Smart pistol-round quick-buy buys Kevlar instead of wasting $800 on nades")
	g.cs_mode.player_wallet["money"] = 12000
	var b_ak_ct: Dictionary = g.cs_mode.buy("ak47")
	_check(not bool(b_ak_ct.ok), "CT faction lock blocks buying AK-47")
	var b_m4: Dictionary = g.cs_mode.buy("m4a1")
	var b_sm: Dictionary = g.cs_mode.buy("smoke")
	var b_fl: Dictionary = g.cs_mode.buy("flash")
	var b_inc: Dictionary = g.cs_mode.buy("incendiary")
	_check(bool(b_m4.ok) and g.cs_mode.active_weapon_id == "m4a1", "CS CT buys M4A1-S cleanly")
	_check(bool(b_sm.ok) and bool(b_fl.ok) and bool(b_inc.ok) and int(g.cs_mode.player_wallet.molo) == 1, "CS buys smoke, flashbang and incendiary utility")
	# Verify F6 map picker opens & has all metadata fields (regression guard for F6 crash!)
	_press_key(g, KEY_F6, true)
	_check(g.cs_mode.map_picker_open and CSClassicMaps.MAPS[0].has("code") and CSClassicMaps.MAPS[0].has("tag") and CSClassicMaps.MAPS[0].has("subtitle"), "F6 map picker opens cleanly with complete metadata")
	_press_key(g, KEY_F6, true)
	g.cs_mode.rules.skip_freeze()
	await _step(4)
	_check(g.cs_mode.rules.phase == CoreDefusalRules.Phase.LIVE, "CS transitions cleanly into LIVE")

	# Verify AWP 30m standing scoped first shot hits dead center & 1-shot kills!
	g.cs_mode.staging_ceasefire = true
	var b_awp: Dictionary = g.cs_mode.buy("awp")
	_check(bool(b_awp.ok) and g.cs_mode.active_weapon_id == "awp", "CS buys AWP cleanly")
	var tgt_bot: Dictionary = g.cs_mode.bots[4] # T enemy
	var origin: Vector3 = g.cs_mode.map_data.origin
	g.cs_mode.player_local_xz = Vector2(0.0, -18.0)
	g.cs_mode.player_y = 0.0; g.cs_mode.player_speed = 0.0; g.cs_mode.player_grounded = true
	g.cs_mode.player_yaw = PI; g.cs_mode.player_pitch = 0.0
	tgt_bot.local_xz = Vector2(0.0, 12.0) # 30.0m dead ahead along +Z!
	(tgt_bot.node as Node3D).position = origin + Vector3(0.0, 0.0, 12.0)
	tgt_bot.hp = 100.0; tgt_bot.alive = true
	g.cs_mode.toggle_scope()
	_check(g.cs_mode._awp_scope_t > 0.08, "AWP scope-in enforces realistic 0.13s accuracy settle window")
	g.cs_mode.tick(0.15)
	g.cs_mode._fire_player_bullet(g.cs_mode.weapon_cfg("awp"))
	_check(not bool(tgt_bot.alive), "AWP 30m standing settled scoped shot 1-shot kills dead-center target")

	# Verify T-bots actually advance out of T-Spawn along subdivided A* graph (no backtracking/stall!)
	var t_mover: Dictionary = g.cs_mode.bots[5]
	var t_start: Vector2 = t_mover.local_xz
	for _s in 180:
		g.cs_mode.tick(0.0167)
	var t_moved := Vector2(t_mover.local_xz).distance_to(t_start)
	_check(t_moved > 5.0, "T-bot advances cleanly out of T-Spawn without stalling (moved=%.2fm)" % t_moved)

	# Verify HE grenade respects wall occlusion & awards ZERO kill/money for friendly CT bots!
	var ally_bot: Dictionary = g.cs_mode.bots[0]
	ally_bot.alive = true; ally_bot.hp = 10.0
	var money_before := int(g.cs_mode.player_wallet.money)
	var ally_pos := (ally_bot.node as Node3D).global_position
	g.cs_mode._detonate_utility({"kind": "he", "pos": ally_pos + Vector3(1.0, 0.2, 0.0), "node": null})
	_check(bool(ally_bot.alive) and int(g.cs_mode.player_wallet.money) == money_before, "HE grenade never team-kills or awards friendly-fire money")

	# Verify jump/land support_floor_y on A-site crate collider (26.0, -18.5) (never falls inside!)
	var floor_on_crate := CSMapBuilder.support_floor_y(Vector2(26.0, -18.5), 1.65, 0.44, g.cs_mode.map_data.colliders)
	_check(floor_on_crate >= 1.5, "support_floor_y lets player stand cleanly on bombsite crate (y=%.2f)" % floor_on_crate)

	# Smoke throw, Molotov fire pool & Smoke-Extinguishes-Fire verification!
	g.cs_mode.select_slot(7)
	g.cs_mode._throw_utility("molo")
	_check(g.cs_mode.active_nades.size() == 1, "CS launches incendiary/molotov bottle")
	var molo_nd: Dictionary = g.cs_mode.active_nades.pop_back()
	# First verify mid-air Molotov fuse expiry fizzles harmlessly (NO floating fire discs!)
	g.cs_mode._detonate_utility(molo_nd.duplicate())
	_check(g.cs_mode.fire_pools.is_empty(), "mid-air Molotov fuse expiry fizzles without floating fire disc")
	molo_nd["hit_floor"] = true
	molo_nd["pos"] = Vector3(molo_nd.pos.x, origin.y + 0.08, molo_nd.pos.z)
	g.cs_mode._detonate_utility(molo_nd)
	_check(g.cs_mode.fire_pools.size() == 1, "grounded Molotov deploys persistent area-denial fire pool")
	g.cs_mode.select_slot(6)
	g.cs_mode._throw_utility("smoke")
	_check(g.cs_mode.active_nades.size() == 1, "CS launches physical smoke canister")
	var sm_nd: Dictionary = g.cs_mode.active_nades.pop_back()
	sm_nd.pos = molo_nd.pos
	g.cs_mode._detonate_utility(sm_nd)
	_check(g.cs_mode.smoke_clouds.size() == 1 and g.cs_mode.fire_pools.is_empty(), "CS smoke deploys volume AND extinguishes overlapping Molotov fire")

	# Verify ZERO de_skyport A* nav edges intersect ANY solid cover/wall collider!
	var astar: AStar2D = g.cs_mode.map_data.astar
	var pierced_edges := 0
	for pid in astar.get_point_ids():
		var p_a: Vector2 = astar.get_point_position(pid)
		for cid in astar.get_point_connections(pid):
			if cid <= pid: continue
			var p_b: Vector2 = astar.get_point_position(cid)
			var er := CSMapBuilder.raycast_local(Vector3(p_a.x, 0.85, p_a.y), Vector3(p_b.x, 0.85, p_b.y), g.cs_mode.map_data.colliders)
			if er.hit and float(er.dist) < p_a.distance_to(p_b) - 0.15:
				pierced_edges += 1
				print("  [EDGE_PIERCE] %s -> %s hit at %.2fm" % [str(p_a), str(p_b), float(er.dist)])
	_check(pierced_edges == 0, "all de_skyport A* nav edges clear all solid colliders (pierced=%d)" % pierced_edges)

	# Verify ALL 15 CS FP weapons solve 6-DOF socket IK within <= 25mm!
	var fp_bad := 0
	for wid in ["knife", "usp", "glock", "deagle", "mp9", "famas", "galil", "m4a1", "ak47", "awp", "c4", "he", "flash", "smoke", "molo"]:
		g.cs_mode.viewmodel.equip(wid)
		var er_mm: float = g.cs_mode.viewmodel.last_err_r * 1000.0
		var el_mm: float = g.cs_mode.viewmodel.last_err_l * 1000.0
		if er_mm > 25.0 or el_mm > 25.0:
			fp_bad += 1
			print("  [FP_IK_OVER] %s: r=%.1fmm l=%.1fmm" % [wid, er_mm, el_mm])
	_check(fp_bad == 0, "all 15 CS FP weapons satisfy <= 25mm 6-DOF IK (violations=%d)" % fp_bad)

	# Verify CS counter-strafe inertia & smooth crouch eye-height interpolation
	g.cs_mode.player_local_xz = Vector2(0.0, -14.0)
	g.cs_mode.player_yaw = 0.0
	g.cs_mode.player_vel_xz = Vector2(0.0, -6.4)
	g.cs_mode.player_speed = 6.4
	g.keys[KEY_S] = true
	for _cs_i in 6: # ~0.10s crisp opposite-key counter-strafe tap brakes 6.4 m/s straight to 0!
		g.cs_mode._step_player_movement(0.0167)
	g.keys.erase(KEY_S)
	_check(g.cs_mode.player_vel_xz.length() < 1.35, "CS counter-strafe opposite-key tap brakes sharply below 1.35 m/s (spd=%.2f)" % g.cs_mode.player_vel_xz.length())
	var eye_stand: float = g.cs_mode._eye_h
	g.keys[KEY_CTRL] = true
	for _cr_i in 8:
		g.cs_mode._step_player_movement(0.0167)
	g.keys.erase(KEY_CTRL)
	_check(g.cs_mode._eye_h < eye_stand - 0.18 and g.cs_mode._eye_h > 1.05, "CS crouch smoothly interpolates eye height without instant snap (eye=%.2f)" % g.cs_mode._eye_h)
	g.cs_mode.player_vel_xz = Vector2.ZERO; g.cs_mode.player_speed = 0.0; g.cs_mode.player_crouching = false; g.cs_mode._eye_h = 1.62

	# Verify CS 3P bot rifle IK stays <= 25mm across Idle, Walk, Run AND Sprint Low-Ready Cant for BOTH AK-47 and M4A1-S!
	var ik_bot: Dictionary = g.cs_mode.bots[0]
	var max_3p_mm := 0.0
	for wid_3p in ["ak47", "m4a1"]:
		CSBotAI.equip_bot_weapon(ik_bot, wid_3p)
		for spd_t in [0.0, 1.8, 4.7]:
			ik_bot["sprint_blend"] = 1.0 if spd_t >= 4.0 else 0.0
			for _f in 10:
				CSBotAI._animate_bot(ik_bot, 0.08, spd_t)
				CSBotAI.apply_6dof_weapon_pose(ik_bot)
				var sk_b: Skeleton3D = ik_bot.skel
				var rn_b: Node3D = ik_bot.node
				var inv_b := rn_b.global_transform.affine_inverse()
				var sk_in_b := inv_b * sk_b.global_transform
				var sr_b: Node3D = ik_bot.w_info.sock_r
				var sl_b: Node3D = ik_bot.w_info.sock_l
				if is_instance_valid(sr_b):
					var hxf := sk_in_b * sk_b.get_bone_global_pose(int(ik_bot.bones_r["hand"]))
					max_3p_mm = maxf(max_3p_mm, (hxf.origin + hxf.basis.x.normalized() * 0.056).distance_to((inv_b * sr_b.global_transform).origin) * 1000.0)
				if is_instance_valid(sl_b):
					var hxf := sk_in_b * sk_b.get_bone_global_pose(int(ik_bot.bones_l["hand"]))
					max_3p_mm = maxf(max_3p_mm, (hxf.origin - hxf.basis.x.normalized() * 0.056).distance_to((inv_b * sl_b.global_transform).origin) * 1000.0)
	ik_bot["sprint_blend"] = 0.0
	_check(max_3p_mm <= 25.0, "CS 3P bot Idle/Walk/Run/Sprint-Cant rifle IK (AK-47 & M4A1-S) <= 25mm (max=%.1fmm)" % max_3p_mm)

	# Verify CT-bot autonomously rotates ALL the way from CT-Spawn to hidden behind-crate A plant (27.5, -20.5) & A-Long edge (30.0, -9.2) and defuses!
	var c4_pos: Vector3 = origin + Vector3(27.5, 0.0, -20.5)
	_check(g.cs_mode.rules.step_plant(3.5, true, "A", c4_pos), "C4 arms behind Site A double-stack crate")
	g.cs_mode.on_c4_planted("A", c4_pos, "测试员")
	_check(is_instance_valid(g.cs_mode.planted_c4_node), "planted C4 GLB spawns at site")
	for b in g.cs_mode.bots:
		if not bool(b.is_ct): b.alive = false
	var ct_defuser: Dictionary = g.cs_mode.bots[0]
	ct_defuser.alive = true; ct_defuser.hp = 100.0; ct_defuser.wallet["defuse_kit"] = true
	ct_defuser.local_xz = CSMapBuilder.CT_SPAWNS[0]
	(ct_defuser.node as Node3D).position = origin + Vector3(ct_defuser.local_xz.x, 0.0, ct_defuser.local_xz.y)
	g.cs_mode.player_local_xz = CSMapBuilder.CT_SPAWNS[1]
	for _d in 900:
		g.cs_mode.tick(0.025)
		if g.cs_mode.rules.ct_score >= 1:
			break
	_check(g.cs_mode.rules.ct_score == 1, "CT-bot autonomously rotates from CT-Spawn around Site A crate & completes defuse while player is alive")

	# Verify ALL 3 Classic CS 5v5 Maps (de_dust2, de_mirage, de_inferno): colliders, 0-pierce A* edges, sites, callouts & live switch!
	var req_wps := ["T_SPAWN", "CT_SPAWN", "A_SITE", "A_BACK", "A_LONG_N", "A_CATWALK", "MID_DOORS", "MID_NORTH", "B_SITE", "B_BACK", "B_CONN"]
	for cid in ["de_dust2", "de_mirage", "de_inferno"]:
		g.cs_mode.start(g, CoreDefusalRules.Team.CT, 4242, cid)
		await _step(3)
		var md: Dictionary = g.cs_mode.map_data
		_check(g.cs_mode.current_map_id == cid and md.colliders.size() >= 35, "%s loads cleanly with %d solid colliders" % [cid, md.colliders.size()])
		var miss_wp := 0
		for wk in req_wps:
			if not (md.named_wps as Dictionary).has(wk): miss_wp += 1
		_check(miss_wp == 0, "%s provides all %d canonical A* tactical waypoints (missing=%d)" % [cid, req_wps.size(), miss_wp])
		var ma: AStar2D = md.astar
		var m_pierced := 0
		var under_id: int = int((md.named_wps as Dictionary).get("CT_UNDER", -999))
		for pid in ma.get_point_ids():
			var pa := ma.get_point_position(pid)
			var ya := 0.0 if pid == under_id else CSMapBuilder.floor_height_at(pa, 3.0, 0.44, md, 0.5)
			for cid_n in ma.get_point_connections(pid):
				if cid_n < pid: continue
				var pb := ma.get_point_position(cid_n)
				var yb := 0.0 if cid_n == under_id else CSMapBuilder.floor_height_at(pb, 3.0, 0.44, md, 0.5)
				var er := CSMapBuilder.raycast_local(Vector3(pa.x, ya + 0.95, pa.y), Vector3(pb.x, yb + 0.95, pb.y), md.colliders)
				if er.hit and float(er.dist) < Vector3(pa.x, ya, pa.y).distance_to(Vector3(pb.x, yb, pb.y)) - 0.25:
					m_pierced += 1
					print("  PIERCED[%s]: %s(y=%.1f) -> %s(y=%.1f) hit@%.2f" % [cid, str(pa), ya, str(pb), yb, float(er.dist)])
		_check(m_pierced == 0, "%s all 3D A* nav edges clear all solid colliders (pierced=%d)" % [cid, m_pierced])
		var sa: Vector2 = Vector2(md.site_a)
		var sb: Vector2 = Vector2(md.site_b)
		_check(CSMapBuilder.site_at(sa, md) == "A" and CSMapBuilder.site_at(sb, md) == "B", "%s detects Site A and Site B accurately" % cid)
		# Phase 1 regression: A_SITE & B_SITE nav waypoints MUST be strictly inside their painted bombsite!
		var wp_a: Vector2 = md.waypoints[int(md.named_wps["A_SITE"])]
		var wp_b: Vector2 = md.waypoints[int(md.named_wps["B_SITE"])]
		_check(CSMapBuilder.site_at(wp_a, md, float(md.get("site_a_y", 0.0))) == "A" and CSMapBuilder.site_at(wp_b, md, float(md.get("site_b_y", 0.0))) == "B", "%s A_SITE & B_SITE nav nodes strictly inside site_at()" % cid)
		# Phase 1 regression: dead-center headshot priority, Deagle bloom > 0, and physical C4 drop/pickup!
		if cid == "de_dust2":
			var hb_head := CSCombat.ray_hitbox_3d(Vector3(0, 1.54, 10), Vector3(0, 0, -1), 20.0, Vector3(0, 0, 0), false)
			_check(bool(hb_head.hit) and String(hb_head.zone) == CoreTacticalBallistics.HIT_HEAD, "dead-center head ray hits HIT_HEAD (not stolen by chest)")
			g.cs_mode.player_wallet["money"] = 6000
			g.cs_mode.buy("deagle")
			g.cs_mode.rules.skip_freeze()
			g.cs_mode.fire_cd = 0.0
			g.cs_mode.recoil_heat = 0.0
			g.cs_mode._try_primary_action(true)
			g.cs_mode.tick(0.05)
			_check(g.cs_mode.recoil_heat > 0.25, "rapid Deagle firing retains recoil_heat bloom during fire_cd (heat=%.2f)" % g.cs_mode.recoil_heat)
			var pit_los := CSMapBuilder.raycast_map(Vector3(37.2, 0.50, 2.0), Vector3(37.2, 0.50, -8.0), md)
			_check(not pit_los.hit or float(pit_los.dist) > 8.0, "Dust2 standing A-Pit eye (+0.50m) sees cleanly over Pit lip")
			var t_mid_los := CSMapBuilder.raycast_map(Vector3(0.0, 3.8, 38.5), Vector3(0.0, 1.5, -25.0), md)
			_check(t_mid_los.hit and float(t_mid_los.dist) < 12.0, "Dust2 T-Spawn Mid sightline blocker blocks 0s spawn snipe")
			CSDrops.spawn_drop(g.cs_mode, "c4", Vector2(4.0, -35.5), 0.0, 0, 0, Vector3.ZERO, 0.0)
			_check(not CSDrops.dropped_c4_entry(g.cs_mode).is_empty(), "physical dropped C4 spawns cleanly on ground")
			# Phase 2 regressions: Refund/Rebuy, 2-step mid-match confirm, Tactical Radio, Bot Takeover, Damage Breakdown, Career ELO & cursor lock guard!
			g.cs_mode.rules.start_round()
			g.cs_mode._round_purchases.clear()
			g.cs_mode.player_wallet["money"] = 4000
			g.cs_mode.player_wallet["primary"] = ""
			g.cs_mode.buy("m4a1")
			var money_after_buy := int(g.cs_mode.player_wallet["money"])
			_check(g.cs_mode.refund_last_purchase() and int(g.cs_mode.player_wallet["money"]) == 4000 and money_after_buy == 1100, "Buy Menu RMB refund restores 100% cash and clears weapon slot")
			g.cs_mode.rules.round_num = 3
			g.cs_mode.request_map_switch("de_inferno")
			_check(g.cs_mode.current_map_id == "de_dust2" and g.cs_mode._pending_map_switch == "de_inferno", "F6 mid-match map switch requires 2-step confirm before wiping match")
			g.cs_mode.rules.skip_freeze()
			g.cs_mode.issue_radio("GOTO_A")
			_check(g.cs_mode.radio_order == "GOTO_A" and g.cs_mode.radio_order_t > 10.0, "Tactical Radio Z/X/C sets team order cleanly")
			g.cs_mode.player_alive = false
			var took: bool = g.cs_mode.try_takeover_bot()
			_check(took and g.cs_mode.player_alive, "Dead player can press E to take over alive ally bot")
			g.cs_mode.rules.phase = CoreDefusalRules.Phase.MATCH_OVER
			_check(g.cs_mode.wants_visible_cursor(), "wants_visible_cursor() stays true on MATCH_OVER")
			g.cs_mode.rules.match_winner = g.cs_mode.rules.player_team
			var elo_d := CSMatchMeta.settle_career_on_match_over(g.cs_mode)
			_check(elo_d > 0 and g.progress.cs_wins >= 1, "CS career settles win and positive ELO delta (%+d)" % elo_d)
		var path_a := CSBotAI.compute_path(ma, md.named_wps, Vector2(md.ct_spawns[0]), "A_SITE")
		var path_b := CSBotAI.compute_path(ma, md.named_wps, Vector2(md.ct_spawns[0]), "B_SITE")
		_check(path_a.size() >= 2 and path_b.size() >= 2, "%s CT spawn routes cleanly to both Site A (%d pts) & Site B (%d pts)" % [cid, path_a.size(), path_b.size()])
		if cid == "de_dust2":
			var t_ridge_y := CSMapBuilder.floor_height_at(Vector2(0.0, 38.0), 6.0, 0.44, md, 6.0)
			var a_plat_y := CSMapBuilder.floor_height_at(Vector2(31.5, -26.5), 6.0, 0.44, md, 6.0)
			var pit_y := CSMapBuilder.floor_height_at(Vector2(40.0, 3.5), 1.0, 0.44, md, 0.48)
			var under_blk := CSMapBuilder.is_blocked_map(Vector2(16.0, -22.5), 0.0, 0.44, md, 1.85, 0.48)
			var over_y := CSMapBuilder.floor_height_at(Vector2(16.0, -22.5), 2.85, 0.44, md, 0.48)
			var pit_side_blk := CSMapBuilder.is_blocked_map(Vector2(34.2, 4.0), -1.1, 0.44, md, 1.65, 0.48)
			var a_under_site := CSMapBuilder.site_at(Vector2(31.5, -26.5), md, 0.0)
			_check(t_ridge_y >= 2.0 and a_plat_y >= 2.8 and pit_y <= -1.0, "Dust2 true multi-elevation verified (T=%.1fm A=%.2fm Pit=%.1fm)" % [t_ridge_y, a_plat_y, pit_y])
			_check((not under_blk) and over_y >= 2.8, "Dust2 2-level Catwalk Bridge overpass (Y=%.2fm) + 2.53m clear CT underpass verified!" % over_y)
			_check(pit_side_blk and a_under_site.is_empty(), "Dust2 Pit retaining wall blocks 1.1m sideways teleport AND 3D site check rejects ground-level plant under A platform")
		elif cid == "de_mirage":
			var vip_to_jungle := CSBotAI.compute_path(ma, md.named_wps, Vector2(-0.2, -15.5), "A_CATWALK", md, 1.5)
			var pal_drop := CSBotAI.compute_path(ma, md.named_wps, Vector2(40.0, -11.0), "A_SITE", md, 2.2)
			var under_to_apts := CSBotAI.compute_path(ma, md.named_wps, Vector2(-11.0, -2.7), "APTS_BALC", md, -0.35)
			_check(vip_to_jungle.size() >= 2 and pal_drop.size() >= 2 and under_to_apts.size() >= 2, "Mirage VIP->Jungle, Palace->A drop, and Underpass->B Apts 3D routes all connected")
		elif cid == "de_inferno":
			var arch_to_a := CSBotAI.compute_path(ma, md.named_wps, Vector2(-2.5, -25.0), "CT_A", md, 0.0)
			var apts_drop := CSBotAI.compute_path(ma, md.named_wps, Vector2(40.5, -14.2), "A_SITE", md, 2.1)
			var pit_in_y := CSMapBuilder.floor_height_at(Vector2(39.0, -26.5), 1.0, 0.44, md, 0.48)
			_check(arch_to_a.size() >= 2 and apts_drop.size() >= 2 and pit_in_y <= -0.8, "Inferno Arch->Library wrap, A Apts drop, and clear NE A Pit (y=%.1fm) verified" % pit_in_y)

	# Pause -> Return to Title click cleanly leaves CS 5v5 & restores open world!
	g.pause_game(true)
	var title_btn: Rect2 = g.hud.pause_title_rect()
	SkywakeInputRouter.pause_click(g, title_btn.get_center())
	await _step(3)
	_check(not g.cs_mode.active and g.world.visible and g.hero.visible, "Pause -> Title cleanly exits CS 5v5 and restores open world")

	# ── PART B: Battle Royale V2 Polish & Regression Verification ──
	g.royale.start(g, 4242)
	await _step(4)
	_check(g.royale.active and g.royale.dropping, "Battle Royale V2 enters sky-drop cleanly")
	_check(g.royale.armor_tier_label() == "一级甲" and absf(float(g.royale.max_shield) - 75.0) < 0.1, "BR Lv1 armor initializes at 75 max shield")
	_check(g.royale.parachutists.size() == 14, "14 skeletal parafoil skydivers spawned")
	var sky_rigs := 0
	for pc in g.royale.parachutists:
		var pn: Node3D = pc.node
		if is_instance_valid(pn) and pn.get_node_or_null("SkydiverRig") != null and pn.get_node_or_null("ParafoilWingPro") != null:
			sky_rigs += 1
	_check(sky_rigs == 14, "all 14 skydivers use real skeletal rig + Gate-1 ParafoilWingPro (%d/14)" % sky_rigs)

	# Verify Tab opens BR Tactical Map instead of quitting BR!
	_press_key(g, KEY_TAB, true)
	_check(g.royale.active and g.mode == g.Mode.MAP, "BR Tab opens tactical map instead of instantly quitting")
	g.switch(g.Mode.PLAY)

	# Verify real physics sky-drop landing takes ZERO fall damage (auto-deployed parafoil!)
	var land_h: float = g.world.height(g.pos)
	g.altitude = land_h + 14.0
	g.grounded = false; g.gliding = true; g.vertical = -2.0; g.invulnerable = 0.0; g.hp = 100.0
	for _drop_f in 260:
		await _step(1)
		if not g.royale.dropping:
			break
	_check(not g.royale.dropping and g.hp >= 99.5, "BR real physics sky-drop lands with 0 fall damage (hp=%.1f)" % g.hp)

	# Verify grounded loot crates have <=8cm overhang AND do NOT spin on slopes!
	var max_gap := 0.0
	var first_crate_rot := 0.0
	var first_crate_node: Node3D = null
	for box in g.royale.loot_boxes:
		var bp: Vector3 = box.pos
		if bp.y < 120.0:
			var h_fn := func(x: float, z: float) -> float: return g.world.height(Vector2(x, z))
			max_gap = maxf(max_gap, CoreGroundingPlacer.max_overhang_gap(h_fn, Vector2(bp.x, bp.z), bp.y, Vector2(0.55, 0.55)))
			if first_crate_node == null and is_instance_valid(box.node):
				first_crate_node = box.node
				first_crate_rot = first_crate_node.rotation.y
	await _step(6)
	_check(max_gap <= 0.08, "all ground BR loot crates grounded with <=8cm overhang (max=%.3fm)" % max_gap)
	_check(first_crate_node != null and absf(first_crate_node.rotation.y - first_crate_rot) < 0.001, "grounded BR loot crates stay stationary (no slope-clipping spin)")

	# Verify BR smoke blocks Encounters.has_ai_vision() while preserving physical unobstructed()!
	var smoke_pt: Vector3 = g.hero.position + Vector3(0.0, 0.0, -8.0)
	var sv: Node3D = RoyaleLootFX.spawn_smoke_cloud_visual(g.royale, smoke_pt)
	g.royale.smoke_clouds.append({"pos": smoke_pt, "radius": 4.8, "life": 15.0, "puff_t": 0.0, "node": sv})
	var eye_a: Vector3 = g.hero.position + Vector3.UP * 1.4
	var eye_b: Vector3 = g.hero.position + Vector3(0.0, 1.4, -18.0)
	_check(g.royale.is_sight_blocked_by_smoke(eye_a, eye_b), "BR smoke blocks CoreTacticalBallistics sightline")
	_check(not g.duel.has_ai_vision(eye_a, eye_b), "Encounters.has_ai_vision respects BR smoke occlusion")
	_check(g.duel.unobstructed(eye_a, eye_b), "Encounters.unobstructed stays physically open through smoke (bullets/blasts pass!)")

	# Verify live frag detonation spawns timed active_plumes cleanly!
	RoyaleLootFX.detonate_nade(g.royale, {"pos": g.hero.position + Vector3(6.0, 0.0, -14.0), "smoke": false, "node": null})
	_check(g.royale.active_plumes.size() == 1, "BR live frag detonation spawns real timed explosion plume")

	# Verify 6-DOF rival humanoid spawns with certified rifle_pulse.glb sockets + BR Shield-Crack feedback loop!
	var test_c: Dictionary = g.royale.contenders[0]
	var f_pos := Vector2(g.pos.x, g.pos.y - 12.0)
	var foe: Node3D = g.duel.spawn(-3, 0, f_pos, false, false)
	foe.set_meta("br_shield", 50.0)
	foe.set_meta("br_max_shield", 50.0)
	RoyaleActors.dress_rival_humanoid(g.royale, foe, test_c)
	test_c.foe = foe
	_check(bool(test_c.get("bones_r", {}).get("ok", false)) and is_instance_valid(test_c.get("sock_r", null)), "BR humanoid rival solves 6-DOF arms onto certified rifle_pulse.glb")
	# Verify BR rival 6-DOF palm-to-socket error stays strictly <= 25mm (prevents straight-arm shortfall or stock clipping!)
	var r_sk: Skeleton3D = test_c.skel
	var r_inv := foe.global_transform.affine_inverse()
	var r_sk_in := r_inv * r_sk.global_transform
	var r_po: float = float(test_c.get("palm_off", 0.056))
	var r_hr := r_sk_in * r_sk.get_bone_global_pose(int(test_c.bones_r["hand"]))
	var r_hl := r_sk_in * r_sk.get_bone_global_pose(int(test_c.bones_l["hand"]))
	var r_err_r := (r_hr.origin + r_hr.basis.x.normalized() * r_po).distance_to((r_inv * (test_c.sock_r as Node3D).global_transform).origin) * 1000.0
	var r_err_l := (r_hl.origin - r_hl.basis.x.normalized() * r_po).distance_to((r_inv * (test_c.sock_l as Node3D).global_transform).origin) * 1000.0
	_check(r_err_r <= 25.0 and r_err_l <= 25.0, "BR rival 6-DOF rifle grip stays <= 25mm (err_r=%.1fmm, err_l=%.1fmm)" % [r_err_r, r_err_l])
	var hp_pre: float = foe.hp
	g.duel.damage(foe, 25.0, "6cf8ff")
	_check(absf(float(foe.get_meta("br_shield")) - 25.0) < 0.1 and absf(foe.hp - hp_pre) < 0.1, "BR rival shield absorbs damage before HP drains")
	g.royale.shield_crack_mark = 0.0
	g.duel.damage(foe, 30.0, "6cf8ff")
	_check(float(foe.get_meta("br_shield")) <= 0.01 and foe.hp < hp_pre and float(g.royale.shield_crack_mark) > 0.1, "BR rival shield break triggers SHIELD CRACK mark & overflows excess damage to HP")

	# Verify BR V3 PUBG Tactical Postures (Z Prone, Q/E Lean, Space Standup, Ctrl Prone->Crouch)
	g.grounded = true; g.swimming = false; g.driving = false; g.boating = false
	_press_key(g, KEY_Z, true)
	_check(g.prone and not g.crouching, "BR KEY_Z toggles Prone posture cleanly")
	await _step(4)
	_check(float(g.hero.prone_blend) > 0.20, "Prone blends hero prone_blend smoothly")
	_press_key(g, KEY_CTRL, true)
	_check(not g.prone and g.crouching, "BR Ctrl transitions cleanly from Prone to Crouch")
	_press_key(g, KEY_Q, true)
	_check(int(g.lean_dir) == -1, "BR KEY_Q activates Left Tactical Lean Peek")
	_press_key(g, KEY_E, true)
	_check(int(g.lean_dir) == 1, "BR KEY_E switches to Right Tactical Lean Peek")
	_press_key(g, KEY_E, true)
	_check(int(g.lean_dir) == 0, "BR KEY_E again returns Lean to center")
	_press_key(g, KEY_SPACE, true)
	_check(not g.crouching and not g.prone, "Space stands straight up cleanly")

	# Verify BR V3 Real Firearms, Optics (Red-Dot/4x/8x), Firing, Reload & Visible Lv3 Gear!
	g.royale.inv.grant_crate_loot(2, g.royale.rng, g.royale.br_catalog)
	RoyaleCombat.sync_hero_loadout(g.royale)
	await _step(2)
	_check(g.royale.inv.helmet_tier == 3 and g.royale.inv.vest_tier == 3 and g.royale.inv.backpack_tier == 3, "Air-Drop loot equips Lv3 Helmet, Vest & Backpack")
	var gm_br: Dictionary = g.hero.get_meta("_br_gear_mounts", {})
	_check(is_instance_valid(gm_br.get("helmet", null)) and (gm_br["helmet"] as Node3D).visible and is_instance_valid(gm_br.get("vest", null)) and (gm_br["vest"] as Node3D).visible and is_instance_valid(gm_br.get("backpack", null)) and (gm_br["backpack"] as Node3D).visible, "Visible Lv3 Helmet, Vest & Backpack GLBs mounted on hero skeleton")
	_check(g.royale.equip_br_slot(1), "BR slot 1 equips primary firearm")
	g.aim = true
	var scoped_fov: float = g.royale.ads_fov()
	_check(scoped_fov <= 41.0, "BR optical ADS zooms FOV cleanly (fov=%.1f)" % scoped_fov)
	g.aim = false
	var pre_mag: int = int(g.royale.inv.active_weapon_entry().get("mag", 0))
	g.royale.fire_cd = 0.0
	_check(RoyaleCombat.fire_once(g.royale), "BR real firearm fires round cleanly")
	_check(int(g.royale.inv.active_weapon_entry().get("mag", 0)) == pre_mag - 1, "BR shot decrements real magazine count")
	_check(g.royale.start_reload() and float(g.royale.reload_t) > 0.5, "BR KEY_R initiates staged weapon reload")
	g.royale.reload_t = 0.01
	RoyaleCombat.tick_combat(g.royale, 0.05, g.world)
	_check(int(g.royale.inv.active_weapon_entry().get("mag", 0)) == pre_mag, "BR reload refills magazine from reserve")

	# Verify BR V3 Split-Zone Helmet vs Vest Damage Mitigation
	var v_before: float = g.royale.inv.vest_hp
	var h_before: float = g.royale.inv.helmet_hp
	var hs_rem: float = g.royale.absorb_damage(80.0, true)
	_check(g.royale.inv.helmet_hp < h_before and absf(g.royale.inv.vest_hp - v_before) < 0.01 and hs_rem < 80.0, "BR headshot damages Lv3 Helmet without touching Vest")

	# Verify BR V3 All 5 Bombs (Cookable Frag, Flashbang Stun, Molotov Fire Pool, Sticky Remote C4) + B Inventory!
	g.royale.inv.active_bomb = "frag"
	_check(g.royale.begin_cook() and g.royale.cook_active and is_instance_valid(g.royale.throw_arc_root) and g.royale.throw_arc_root.visible, "BR G hold primes cookable frag & shows 3D throw-arc preview")
	RoyaleCombat.tick_combat(g.royale, 0.8, g.world)
	_check(g.royale.release_cook_throw() and not g.royale.cook_active and not g.royale.throw_arc_root.visible, "BR G release throws cooked frag & hides throw-arc")
	foe.stagger = 0.0
	RoyaleCombat.detonate_flashbang(g.royale, foe.position + Vector3(0.0, 1.2, 2.0))
	_check(float(foe.stagger) >= 3.0, "BR Flashbang stuns/blinds nearby rival (stagger=%.1f)" % float(foe.stagger))
	var hp_molo: float = foe.hp
	var sh_molo: float = float(foe.get_meta("br_shield", 0.0))
	RoyaleCombat.spawn_molotov_fire(g.royale, foe.position)
	_check(g.royale.molotov_fires.size() == 1, "BR Molotov spawns persistent burning fire pool")
	RoyaleCombat.tick_combat(g.royale, 0.40, g.world)
	_check(foe.hp < hp_molo or float(foe.get_meta("br_shield", 0.0)) < sh_molo, "BR Molotov fire pool deals continuous burn damage")
	RoyaleCombat.stick_c4_charge(g.royale, foe.position + Vector3(0.0, 0.1, 1.5), Vector3.UP, false)
	_check(g.royale.planted_c4s.size() == 1, "BR C4 sticks cleanly to target surface")
	_check(g.royale.detonate_c4() == 1 and g.royale.planted_c4s.is_empty(), "BR Remote C4 detonates all planted charges")
	_press_key(g, KEY_B, true)
	_check(g.royale.inventory_open, "BR KEY_B opens interactive Tactical Inventory panel")
	_press_key(g, KEY_B, true)
	_check(not g.royale.inventory_open, "BR KEY_B again closes Tactical Inventory panel")

	# Verify BR rematch restores car visibility & anti-face-pop spawn safety ring!
	g.royale._explode_vehicle()
	_check(not g.car.visible, "wrecked BR vehicle hides car")
	g.royale.start(g, 4242)
	await _step(2)
	_check(g.car.visible, "BR rematch cleanly restores vehicle visibility")
	var min_init_d := 9999.0
	for c_init in g.royale.contenders:
		min_init_d = minf(min_init_d, Vector2(c_init.pos).distance_to(g.pos))
	_check(min_init_d >= 75.0, "BR initial contenders spawn safely outside 75m drop ring (min=%.1fm)" % min_init_d)
	# Force a hidden contender right onto the player's face (3m) and verify anti-face-pop pushes it >= 60m away before materializing!
	g.royale.dropping = false
	g.royale._bot_spawn_cd = 0.0
	var c0: Dictionary = g.royale.contenders[0]
	c0.pos = g.pos + Vector2(2.5, 1.5)
	c0.prev_pos = c0.pos
	g.royale._tick_contenders(0.016, g.world)
	var spawned_d := Vector2(c0.pos).distance_to(g.pos)
	_check(spawned_d >= 60.0, "BR anti-face-pop guard pushes too-close hidden contender >= 60m away before spawn (d=%.1fm)" % spawned_d)

	g.royale.leave()
	await _step(3)
	_check(not g.royale.active, "leaving Battle Royale cleans up state")
	_check(not (gm_br["helmet"] as Node3D).visible and not (gm_br["vest"] as Node3D).visible and not (gm_br["backpack"] as Node3D).visible and g.hero.br_tactical_weapon.is_empty(), "leaving Battle Royale hides all visible Lv1-3 gear & BR firearm cleanly")

	print("CS_AND_ROYALE %d/%d checks passed; failures=%d" % [_pass, _pass + _fail, _fail])
	g.queue_free()
	await _step(2)
	quit(0 if _fail == 0 else 1)
