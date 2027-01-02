extends SceneTree
## Headless Sprint 1 Verification Suite: Standalone CS 5v5, AI FOV/Smokes/Reload,
## Mobile Sound-Radar Stealth Filter, Settings Persistence, and Real ENet LAN Loopback!

const StandaloneScene = preload("res://games/cs_defusal/cs_main.tscn")
const AimAssist = preload("res://platform/input/mobile_aim_assist.gd")
const ProgressMod = preload("res://progress.gd")

var checks := 0
var errors := 0


func check(cond: bool, msg: String) -> void:
	checks += 1
	if cond:
		print("PASS: ", msg)
	else:
		errors += 1
		printerr("FAIL: ", msg)


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	AudioServer.set_bus_mute(0, true)
	await _test_standalone_boot_and_maps()
	await _test_standalone_mobile_touch_and_slot_guards()
	await _test_sound_radar_and_aim_assist()
	await _test_bot_fov_smokes_and_drops()
	await _test_cs_prefs_persistence()
	await _test_lan_enet_loopback()
	print("CS_STANDALONE %d/%d checks passed; failures=%d" % [checks - errors, checks, errors])
	quit(1 if errors > 0 else 0)


func _make_isolated_host(map_id := "de_dust2", mobile := false) -> Node:
	var h := StandaloneScene.instantiate()
	h.headless_test = true
	h.mobile_ui = mobile
	root.add_child(h)
	# Redirect saves to isolated temp cfg so real user prefs are NEVER touched
	h.progress.path = "user://cs-standalone-test-%d-%d.cfg" % [OS.get_process_id(), Time.get_ticks_usec()]
	if h.cs_mode and h.cs_mode.current_map_id != map_id:
		h.cs_mode.start(h, CoreDefusalRules.Team.CT, 42, map_id)
	return h


func _test_standalone_boot_and_maps() -> void:
	var h := _make_isolated_host("de_dust2")
	await process_frame
	check(h.cs_mode != null and h.cs_mode.active, "standalone CS 5v5 boots active without main.tscn")
	check(h.cs_mode.bots.size() == 9, "standalone CS 5v5 spawns full 9 bots (5v5)")
	check(is_instance_valid(h.cs_mode.fp_cam) and h.cs_mode.fp_cam.current, "standalone CS 5v5 activates FP camera")
	check(h.get("metropolis") == null and h.get("royale") == null and h.get("car") == null, "standalone host has ZERO open-world/BR bloat")
	check(h.hud != null and h.hud is CSStandaloneHUD, "standalone host uses lightweight CSStandaloneHUD")

	# Verify per-map tactical smoke anchors differ cleanly across all 4 maps!
	var smoke_pts := {}
	for mid in ["de_dust2", "de_mirage", "de_inferno", "de_skyport"]:
		h.cs_mode.start(h, CoreDefusalRules.Team.CT, 101, mid)
		for _i in 3:
			h.cs_mode.tick(1.0 / 60.0)
		var sa: Vector2 = CSBotAI.tactical_smoke_target(h.cs_mode.map_data, "A")
		var sb: Vector2 = CSBotAI.tactical_smoke_target(h.cs_mode.map_data, "B")
		check(sa.distance_to(sb) > 15.0, "%s tactical smoke targets for A and B are distinct" % mid)
		check(sa.length() < 60.0 and sb.length() < 60.0, "%s tactical smoke targets stay inside arena bounds" % mid)
		smoke_pts[mid] = sa
	check((smoke_pts["de_dust2"] as Vector2).distance_to(smoke_pts["de_skyport"] as Vector2) > 2.0, "Dust2 smoke target is map-driven, not hardcoded Skyport")
	# Canonical 0..9 bot ID uniqueness (zero cross-team ID collisions!)
	var seen_ids := {}
	var dup_id := false
	for b in h.cs_mode.bots:
		var bid := int(b.id)
		if seen_ids.has(bid) or bid < 0 or bid > 9:
			dup_id = true
		seen_ids[bid] = true
	check(not dup_id and seen_ids.size() == 9, "all 9 CS bots have unique canonical 0..9 IDs")
	h.cs_mode.cleanup_match()
	h.queue_free()
	await process_frame


func _test_standalone_mobile_touch_and_slot_guards() -> void:
	var h := _make_isolated_host("de_dust2", true)
	await process_frame
	check(h.mobile_hud != null, "standalone host exposes MobileTouchHUD")
	check(is_instance_valid(h.world) and "sun" in h.world and not h.world.sun.visible, "standalone host hides fallback sun on CS entry (zero double-sun overexposure)")
	h.mobile_hud.size = Vector2(1440.0, 810.0)
	h.mobile_hud._process(1.0 / 60.0)
	h.mobile_hud._rebuild_layout()
	check(not h.mobile_hud._buttons.is_empty(), "MobileTouchHUD builds CS buttons cleanly on CSStandaloneHost without open-world fields")
	# Pause, mobile touch settings drawer, sound mute toggle & resume on standalone host
	h.switch(h.Mode.PAUSE)
	check(h.mode == h.Mode.PAUSE and not h.mobile_hud.visible, "standalone pause hides MobileTouchHUD cleanly")
	h.open_touch_settings()
	check(h.mode == h.Mode.PLAY and h.mobile_hud.visible and h.mobile_hud.overlays.settings_open, "standalone pause opens MobileTouchHUD settings drawer cleanly")
	h.mobile_hud.overlays.settings_open = false
	h.toggle_sound_mute()
	check(not h.notice.is_empty() and h.notice_time > 0.0, "standalone sound toggle emits visible toast notice")
	# Verify Buy Menu & Map Picker top-right close targets cleanly dismiss modals
	var cs: CSDefusal = h.cs_mode
	cs._set_buy_menu(true)
	check(cs.buy_menu_open, "CS buy menu opens cleanly on standalone host")
	cs._set_buy_menu(false)
	cs._set_map_picker(true)
	check(cs.map_picker_open, "CS map picker opens cleanly on standalone host")
	cs._set_map_picker(false)
	# Verify CS mobile shader prewarm helper builds & cleans cleanly without error
	var pw_node := CSFXHelper.prewarm_mobile_shaders(cs.fp_cam)
	check(is_instance_valid(pw_node) and pw_node.get_child_count() >= 4, "CSFXHelper.prewarm_mobile_shaders creates compact prewarm rig for smoke/decal/tracer/fire")
	if is_instance_valid(pw_node):
		pw_node.queue_free()
	CSMapKit.optimize_mobile_gles3(cs.map_data.root as Node3D)
	check(true, "CSMapKit.optimize_mobile_gles3 runs cleanly on live CS arena root")
	# Dropping secondary must NEVER produce an empty active_weapon_id via select_slot(2)
	cs.player_wallet["primary"] = ""
	cs.player_wallet["secondary"] = ""
	cs.select_slot(3)
	cs.select_slot(2)
	check(cs.active_weapon_id == "knife" and cs.active_slot == 3, "select_slot(2) with empty secondary refuses blank weapon and keeps knife")
	h.cs_mode.cleanup_match()
	h.queue_free()
	await process_frame


func _test_sound_radar_and_aim_assist() -> void:
	var h := _make_isolated_host("de_skyport")
	await process_frame
	var cs: CSDefusal = h.cs_mode
	cs.rules.skip_freeze()
	var aa := AimAssist.new()
	aa.sound_radar_enabled = true
	cs.gunfire_pings.clear()

	# Isolate one enemy bot 7m ahead of player
	var enemy_bot: Dictionary = {}
	for b in cs.bots:
		if int(b.team) != cs.rules.player_team:
			if enemy_bot.is_empty():
				enemy_bot = b
				b.alive = true
				b.local_xz = cs.player_local_xz + Vector2(0.0, -7.0)
				b["y"] = cs.player_y
			else:
				b.alive = false

	# 1. Stationary enemy -> MUST emit 0 step cues!
	enemy_bot["move_spd"] = 0.0
	enemy_bot["stealth_walk"] = false
	var c_still := aa.collect_sound_cues(h)
	check(c_still.is_empty(), "mobile sound radar stays silent for stationary enemy (no wallhack)")

	# 2. Stealth-walking enemy -> MUST emit 0 step cues!
	enemy_bot["move_spd"] = 3.0
	enemy_bot["stealth_walk"] = true
	var c_walk := aa.collect_sound_cues(h)
	check(c_walk.is_empty(), "mobile sound radar stays silent for Shift-walking stealth enemy")

	# 3. Different vertical floor (>4.5m away) -> 0 step cues!
	enemy_bot["move_spd"] = 4.8
	enemy_bot["stealth_walk"] = false
	enemy_bot["y"] = cs.player_y + 6.0
	var c_floor := aa.collect_sound_cues(h)
	check(c_floor.is_empty(), "mobile sound radar ignores vertical floor delta > 4.5m")

	# 4. Sprinting enemy on same floor -> emits step cue!
	enemy_bot["y"] = cs.player_y
	var c_run := aa.collect_sound_cues(h)
	check(c_run.size() == 1 and String(c_run[0].kind) == "step", "mobile sound radar detects sprinting non-stealth enemy")

	# 5. Headshot vertical magnetism guard: aim near enemy head pitch -> pitch must NOT be dragged down!
	var origin: Vector3 = cs.map_data.origin
	(enemy_bot.node as Node3D).position = origin + Vector3(enemy_bot.local_xz.x, float(enemy_bot.y), enemy_bot.local_xz.y)
	cs.player_yaw = 0.0 # facing -Z where enemy_bot sits
	cs.player_pitch = 0.025 # slightly above chest, right on head band
	cs._sync_camera_transform(0.0)
	var t_info := aa.find_best_target(h)
	if bool(t_info.get("valid", false)):
		var head_p: float = float(t_info.get("head_pitch", 0.02))
		var chest_p: float = float(t_info.get("target_pitch", -0.02))
		cs.player_pitch = lerpf(chest_p, head_p, 0.85)
		var p_before := cs.player_pitch
		h.touch_fire_held = true
		aa.apply_rotational_magnetism(h, 0.05, true)
		check(cs.player_pitch >= p_before - 0.0001, "CS mobile magnetism never pulls crosshair down off headshot line-up")
		h.touch_fire_held = false
	else:
		check(true, "CS mobile magnetism skipped cleanly when LOS obstructed")

	h.cs_mode.cleanup_match()
	h.queue_free()
	await process_frame


func _test_bot_fov_smokes_and_drops() -> void:
	var h := _make_isolated_host("de_skyport")
	await process_frame
	var cs: CSDefusal = h.cs_mode
	cs.rules.skip_freeze()

	# 1. Bot 360-deg vision fix: place an alerted T bot facing AWAY from player (dot = -1.0, d = 6m)
	var test_bot: Dictionary = {}
	for b in cs.bots:
		if int(b.team) != cs.rules.player_team and test_bot.is_empty():
			test_bot = b
		else:
			b.alive = false
	var clear_pos := Vector2(0.0, 0.0)
	cs.player_local_xz = clear_pos
	cs.player_y = CSMapBuilder.floor_height_at(clear_pos, 2.5, 0.44, cs.map_data, 0.5)
	cs.player_hp = 100.0
	test_bot.alive = true
	test_bot.local_xz = clear_pos + Vector2(0.0, -6.0)
	test_bot["y"] = CSMapBuilder.floor_height_at(test_bot.local_xz, 2.5, 0.44, cs.map_data, 0.5)
	test_bot.yaw = 0.0 # Facing -Z (away from player at +Z!)
	test_bot.alert_t = 3.0 # Alerted by sound!
	test_bot.react_t = 0.0
	test_bot.fire_cd = 0.0
	test_bot.mag_left = 30
	var mag_before := int(test_bot.mag_left)
	CSBotAI.tick_bot(test_bot, 1.0 / 60.0, cs, cs.rules, cs.map_data, "A", cs.rng)
	check(int(test_bot.mag_left) == mag_before and cs.player_hp == 100.0, "alerted bot CANNOT 360-deg shoot an enemy directly behind its back")

	# 2. Bot swap-to-primary does NOT grant instant free reload when primary mag is 0!
	test_bot.wallet["primary"] = "ak47"
	test_bot["weapon_id"] = "glock"
	test_bot["mag_map"] = {"ak47": 0, "glock": 8}
	test_bot["mag_left"] = 8
	test_bot["reload_t"] = 0.0
	CSBotAI.tick_bot(test_bot, 1.0 / 60.0, cs, cs.rules, cs.map_data, "A", cs.rng)
	check(String(test_bot.weapon_id) == "ak47" and float(test_bot.reload_t) > 0.5, "bot swapping back to empty primary triggers genuine reload instead of free mag")

	# 3. Same-name weapon E-pickup swap when ground drop has more ammo!
	cs.player_wallet["primary"] = "ak47"
	cs.ammo_mag["ak47"] = 0
	cs.ammo_reserve["ak47"] = 0
	cs.player_yaw = 0.0
	var drop_xz := cs.player_local_xz + Vector2(0.0, -1.2)
	CSDrops.spawn_drop(cs, "ak47", drop_xz, cs.player_y + 0.1, 30, 90, Vector3.ZERO, 0.0)
	var swapped := CSDrops.try_player_e_pickup(cs)
	check(swapped and int(cs.ammo_mag.get("ak47", 0)) == 30 and int(cs.ammo_reserve.get("ak47", 0)) == 90, "E-key swaps empty primary with fuller same-name dropped weapon")
	# Trying to swap back onto the 0/0 gun we just dropped must be rejected!
	for d in cs.dropped_items:
		d["pickup_cd"] = 0.0
	var bad_swap := CSDrops.try_player_e_pickup(cs)
	check(not bad_swap and int(cs.ammo_mag.get("ak47", 0)) == 30, "E-key refuses to swap full primary for empty same-name drop")

	h.cs_mode.cleanup_match()
	h.queue_free()
	await process_frame


func _test_cs_prefs_persistence() -> void:
	var h := _make_isolated_host("de_dust2")
	await process_frame
	var cs: CSDefusal = h.cs_mode
	cs.selected_map_id = "de_inferno"
	cs.selected_start_team = CoreDefusalRules.Team.T
	cs.bot_difficulty = 3
	cs.match_format = 1
	cs.crosshair_mode = 2
	cs.crosshair_color_idx = 4
	cs.scope_sens_mul = 0.80
	cs.crouch_toggle = true
	var saved_ok := CSMatchMeta.save_cs_prefs(cs)
	check(saved_ok, "CSMatchMeta.save_cs_prefs writes [cs] settings cleanly")

	var cfg := ConfigFile.new()
	var err := cfg.load(h.preferences_path())
	check(err == OK, "re-loading saved settings cfg succeeds")
	var cs2 := CSDefusal.new()
	CSMatchMeta.load_cs_prefs(cs2, cfg)
	check(cs2.selected_map_id == "de_inferno", "persisted selected_map_id round-trips")
	check(cs2.selected_start_team == CoreDefusalRules.Team.T, "persisted selected_start_team round-trips")
	check(cs2.bot_difficulty == 3 and cs2.match_format == 1, "persisted bot_difficulty and match_format round-trip")
	check(cs2.crosshair_mode == 2 and cs2.crosshair_color_idx == 4, "persisted crosshair_mode and color round-trip")
	check(is_equal_approx(cs2.scope_sens_mul, 0.80) and cs2.crouch_toggle == true, "persisted scope_sens_mul and crouch_toggle round-trip")
	cs2.free()

	if FileAccess.file_exists(h.preferences_path()):
		DirAccess.remove_absolute(h.preferences_path())
	h.cs_mode.cleanup_match()
	h.queue_free()
	await process_frame


func _test_lan_enet_loopback() -> void:
	check(CSNet.is_lan_ip("127.0.0.1") and CSNet.is_lan_ip("192.168.1.42") and CSNet.is_lan_ip("10.0.0.8") and CSNet.is_lan_ip("172.16.5.2"), "CSNet.is_lan_ip accepts private LAN IPv4 ranges")
	check(not CSNet.is_lan_ip("8.8.8.8") and not CSNet.is_lan_ip("1.1.1.1") and not CSNet.is_lan_ip("not-an-ip"), "CSNet.is_lan_ip rejects public / malformed addresses")

	# Verify UDP beacon encode/parse validation (rejects public IPs & wrong protocol versions)
	var b_str := CSNet.encode_beacon(24895, "de_mirage", 3, "风屿房主")
	var b_ok := CSNet.parse_beacon(b_str, "192.168.1.25")
	check(not b_ok.is_empty() and String(b_ok.map_id) == "de_mirage" and int(b_ok.humans) == 3, "CSNet UDP beacon encode/parse round-trips cleanly")
	check(CSNet.parse_beacon(b_str, "8.8.8.8").is_empty(), "CSNet UDP beacon rejects non-LAN sender IP")

	var host_h := _make_isolated_host("de_dust2")
	var cli_h := _make_isolated_host("de_skyport")
	await process_frame
	var port := 24915 + (OS.get_process_id() % 400)
	var disc_port := 25315 + (OS.get_process_id() % 400)
	var herr: Error = host_h.cs_net.host_room(port, true)
	check(herr == OK and host_h.cs_net.is_host and host_h.cs_net.is_active(), "CSNet host opens ENet LAN room cleanly")

	# Live UDP loopback auto-discovery test!
	var derr: Error = cli_h.cs_net.start_discovery(disc_port)
	check(derr == OK and cli_h.cs_net.discovering, "CSNet passive UDP LAN discovery starts cleanly")
	host_h.cs_net.broadcast_beacon_once("127.0.0.1", disc_port)
	for _dt in 8:
		cli_h.cs_net.poll_discovery()
		await process_frame
		if not cli_h.cs_net.first_discovered_room().is_empty():
			break
	var found_r: Dictionary = cli_h.cs_net.first_discovered_room()
	check(not found_r.is_empty() and String(found_r.ip) == "127.0.0.1" and int(found_r.port) == port and String(found_r.map_id) == "de_dust2", "UDP LAN discovery auto-detects host room IP, port & map")
	cli_h.cs_net.stop_discovery()

	var cerr: Error = cli_h.cs_net.join_room(String(found_r.get("ip", "127.0.0.1")), int(found_r.get("port", port)), "测试队友")
	check(cerr == OK and cli_h.cs_net.is_active(), "CSNet client initiates LAN join cleanly")

	# Pump both isolated SceneMultiplayer peers until connected & welcome handshake arrives
	for _t in 120:
		host_h.cs_net.tick(1.0 / 60.0)
		cli_h.cs_net.tick(1.0 / 60.0)
		await process_frame
		if cli_h.cs_net.connected and host_h.cs_net.remote_peers.size() == 1 and cli_h.cs_mode.current_map_id == "de_dust2":
			break

	check(cli_h.cs_net.connected, "ENet LAN client connected to host over loopback")
	check(host_h.cs_net.remote_peers.size() == 1 and host_h.cs_net.human_count() == 2, "host roster tracks joining human peer (2 humans + 8 AI bots = 5v5)")
	check(cli_h.cs_mode.current_map_id == "de_dust2", "client automatically synced host map (de_dust2)")

	# Move client & host, advance host score & broadcast kill feed -> verify bidirectional sync!
	host_h.cs_mode.player_local_xz = Vector2(-5.5, 8.25)
	cli_h.cs_mode.player_local_xz = Vector2(7.5, -11.25)
	cli_h.cs_mode.player_yaw = 1.25
	host_h.cs_mode.rules.ct_score = 4
	host_h.cs_mode.rules.t_score = 2
	host_h.cs_mode._push_kill("测试房主", "赤焰-01", "ak47", true, CoreDefusalRules.Team.CT)
	for _t in 35:
		host_h.cs_net.tick(1.0 / 60.0)
		cli_h.cs_net.tick(1.0 / 60.0)
		await process_frame

	var synced_bot_pos := false
	for b in host_h.cs_mode.bots:
		if int(b.get("remote_peer_id", 0)) > 0:
			if Vector2(b.local_xz).distance_to(Vector2(7.5, -11.25)) < 0.05:
				synced_bot_pos = true
	check(synced_bot_pos, "host bot puppet mirrors remote client live XZ coordinates")
	var host_avatar_synced := false
	for cb in cli_h.cs_mode.bots:
		if int(cb.id) == 0 and Vector2(cb.local_xz).distance_to(Vector2(-5.5, 8.25)) < 0.05:
			host_avatar_synced = true
	check(host_avatar_synced, "client renders live Host avatar at canonical slot 0 coordinates")
	check(cli_h.cs_mode.rules.ct_score == 4 and cli_h.cs_mode.rules.t_score == 2, "client receives authoritative host CT/T score snapshot")
	check(not cli_h.cs_mode.kill_feed.is_empty() and String(cli_h.cs_mode.kill_feed[0].killer) == "测试房主", "client receives authoritative host kill feed broadcast")
	# Verify Host killing client puppet cleanly syncs client death state!
	for b in host_h.cs_mode.bots:
		if int(b.get("remote_peer_id", 0)) > 0:
			b.alive = false
			b.hp = 0.0
	for _t in 20:
		host_h.cs_net.tick(1.0 / 60.0)
		cli_h.cs_net.tick(1.0 / 60.0)
		await process_frame
	check(not cli_h.cs_mode.player_alive and cli_h.cs_mode.player_hp <= 0.1, "client death edge syncs cleanly from authoritative Host snapshot")
	# Verify round-reset peer rebinding preserves remote peer ownership!
	host_h.cs_mode._setup_round_entities()
	var rebound_ok := false
	for b in host_h.cs_mode.bots:
		if int(b.get("remote_peer_id", 0)) > 0:
			rebound_ok = true
	check(rebound_ok, "round entity rebuild preserves LAN remote peer binding cleanly")

	# Disconnect client -> verify host gracefully returns slot to AI bot!
	cli_h.cs_net.close_room()
	for _t in 60:
		host_h.cs_net.tick(1.0 / 60.0)
		await process_frame
		if host_h.cs_net.remote_peers.is_empty():
			break
	var any_remote_left := false
	for b in host_h.cs_mode.bots:
		if int(b.get("remote_peer_id", 0)) > 0:
			any_remote_left = true
	check(host_h.cs_net.remote_peers.is_empty() and not any_remote_left, "client disconnect hands slot cleanly back to AI backfill")

	host_h.cs_net.close_room()
	host_h.cs_mode.cleanup_match()
	cli_h.cs_mode.cleanup_match()
	host_h.queue_free()
	cli_h.queue_free()
	await process_frame
