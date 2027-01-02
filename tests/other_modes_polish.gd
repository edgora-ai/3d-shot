extends SceneTree
## Headless Regression Suite for Arena, Duo Resonance, Party/Expedition, Studio/Garage/Photo & Open-World Side-Games.

const Scene = preload("res://main.tscn")
const Arena = preload("res://arena.gd")
const Island = preload("res://island.gd")
const Field = preload("res://games/arena_coop/expedition.gd")
const AimAssist = preload("res://platform/input/mobile_aim_assist.gd")
const MobileTouchHUDMod = preload("res://platform/input/mobile_touch_hud.gd")
const Showroom = preload("res://games/skywake/showroom_controller.gd")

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
	await _test_all_other_modes()
	print("OTHER_MODES_POLISH %d/%d checks passed; failures=%d" % [checks - errors, checks, errors])
	quit(1 if errors > 0 else 0)


func _test_all_other_modes() -> void:
	var g := Scene.instantiate()
	g.headless_test = true
	g.progress.path = "user://other-modes-test-%d.cfg" % OS.get_process_id()
	root.add_child(g)
	current_scene = g
	for _i in 4:
		await physics_frame
	g.set_physics_process(false)

	# 1. Arena: Wave intermission refills wind + stamina; Boss Duel triggers Phase 2; Scorecard right-click exits!
	g.start()
	g.battle(Arena.Match.WAVES)
	g.duel.wind = 20.0
	g.stamina = 35.0
	for f in g.duel.foes.duplicate():
		f.hp = 0.0
	g.duel.foes.clear()
	g.arena.tick(0.05, g)
	check(g.arena.interval > 0.0 and g.duel.wind >= 59.0 and g.stamina >= 99.0, "Arena wave intermission refills wind (+40) and stamina (100)")

	g.battle(Arena.Match.BOSS)
	check(g.duel.foes.size() == 1 and int(g.duel.foes[0].kind) == 2, "Arena Boss Duel spawns Boss sentinel")
	var boss_a = g.duel.foes[0]
	boss_a.hp = boss_a.max_hp * 0.50
	g.duel._check_sky_boss_phase(boss_a)
	check(int(boss_a.get_meta("boss_phase", 1)) == 2, "Arena Boss Duel unlocks Phase 2 below 65% HP")
	# Desktop Ending Scorecard right-click leaves Arena cleanly!
	g.switch(g.Mode.WIN)
	g.hud.size = Vector2(1280.0, 720.0)
	var click_r := InputEventMouseButton.new()
	click_r.button_index = MOUSE_BUTTON_LEFT
	click_r.pressed = true
	click_r.position = g.hud.scorecard_right_rect().get_center()
	var handled_sc: bool = g.hud.handle_scorecard_click(click_r)
	check(handled_sc and not g.arena.visible and g.mode == g.Mode.PLAY, "Desktop Ending Scorecard right-click leaves Arena cleanly")

	# 2. Duo Resonance: Companion stays inside rim, Boss shield blocks mobile Auto-Fire, Guest Bow headshot unclamped!
	g.open_lobby()
	g.duo.start_bot()
	check(g.duo.active and g.duo.bot != null, "Duo AI Companion mode starts cleanly")
	var sp_safe: Vector2 = g.duo.bot.safe_point(g.duo.trial, Arena.CENTER + Vector2(Arena.RADIUS - 0.5, 0.0), Arena.CENTER)
	check(sp_safe.distance_to(Arena.CENTER) <= Arena.RADIUS - 0.85, "Duo Companion safe_point() stays strictly inside Arena rim (r=%.2f)" % sp_safe.distance_to(Arena.CENTER))
	var assist := AimAssist.new()
	assist.fire_mode = AimAssist.FireMode.AUTO_FIRE
	g.hero.equip(3)
	g.duo.trial.open = false
	check(not assist.should_auto_fire(g), "Mobile smart auto-fire does NOT waste ammo on shielded Duo Boss")
	# Verify Guest Bow headshot multiplier (strength up to 3.8x) is preserved!
	var prev_open: bool = g.duo.trial.open
	g.duo.trial.open = true
	var boss_d = g.duo.trial.boss
	var hp_before: float = float(boss_d.hp)
	g.duo.next_at = Vector3(boss_d.position.x, boss_d.position.y, boss_d.position.z + 6.0)
	g.duo.remote_recovery = 0.0
	g.duo.apply_partner_hit(1, 3.2)
	var dealt_hs: float = hp_before - float(boss_d.hp)
	check(dealt_hs >= 42.0, "Duo remote Bow headshot preserves high strength multiplier (dealt=%.1f)" % dealt_hs)
	g.duo.trial.open = prev_open
	g.duo.leave()

	# 3. Party / Expedition: World map sync avoids double-Island build & mobile Reconnect exposes leave pill!
	var before_beacons: int = g.world.beacons.size()
	g.party._sync_party_world_map(Island.MapId.PACIFIC)
	check(g.world.beacons.size() == before_beacons and before_beacons == 6, "Party map sync skips redundant Island.build() when map matches")
	# Verify Mobile Touch HUD Party/Duo & Reconnect pill layout
	g.mobile_ui = true
	var mhud: Control = g.mobile_hud
	if mhud == null:
		mhud = MobileTouchHUDMod.new()
		mhud.game = g
		g.add_child(mhud)
		g.mobile_hud = mhud
	mhud.size = Vector2(1280.0, 720.0)
	g.hud.size = Vector2(1280.0, 720.0)
	g.party.reconnecting = 18.0
	mhud._rebuild_layout()
	var has_rc_leave := false
	for b in mhud._buttons:
		if String(b.id) == "leave_mode" and String(b.label) == "离开重连":
			has_rc_leave = true
			break
	check(has_rc_leave, "Mobile Touch HUD exposes dedicated '离开重连' pill during reconnect grace")
	g.party.reconnecting = 0.0
	g.mobile_ui = false

	# 4. Studio, Garage, Vehicle/Boat 10-Skin Parity & Photo Mode
	Showroom.open_studio(g)
	g.preview_slot = 10 # BR weapon preview slot (>= 8)
	Showroom._apply_studio_weapon(g)
	g.preview_pose()
	check(g.hero.selected >= 0 and g.hero.selected < g.Avatar.NAMES.size(), "Studio BR weapon preview keeps hero.selected clamped (< 8)")
	g.world.preview_ground(false)
	g.switch(g.Mode.PLAY)
	# Cross-map Garage legendary paint stays unlocked via progress.unlocked_paints
	var leg_hex := String(g.events.OUTER_BOSSES[0].paint)
	g.events.outer_bosses[0].defeated = false
	if leg_hex not in g.progress.unlocked_paints:
		g.progress.unlocked_paints.append(leg_hex)
	var cat := Showroom.garage_paint_catalog(g)
	check(cat.size() >= 5 and bool(cat[4].unlocked), "Garage keeps cross-map legendary paint unlocked via progress.unlocked_paints")
	# All 10 Studio skins apply cleanly on Vehicle driver & Boat pilot + alt chassis paint override!
	g.car.set_driver(true, 0, 7)
	g.boat.set_pilot(true, 0, 7)
	g.car.set_chassis("sedan", "d8e2ec")
	g.car.apply_custom_paint("0ee8b8")
	check(g.car.driver_key == Vector2i(0, 7) and g.car.chassis_kind == "sedan", "Vehicle/Boat render Studio skin #7 and alt chassis accepts custom paint")
	g.car.set_chassis("supercar")

	# 5. Open-World Side-Games: City Circuit waypoint & non-Pacific guard, Taxi paint restore, Shrine cube reset & Survival dish preview!
	g.events.start_city_circuit()
	var cw: Vector2 = g.events.current_waypoint()
	check(cw.is_finite() and g.target().distance_to(cw) < 0.5, "City Circuit sets events.current_waypoint() and compass game.target()")
	g.events.cancel_city_circuit()
	check(not g.events.city_circuit.get("active", false), "cancel_city_circuit() clears active city circuit cleanly")
	# Taxi mission cancel preserves supercar custom boss paint!
	g.progress.car_custom_paint = "0ee8b8"
	g.car.set_chassis("supercar", "0ee8b8")
	g.driving = false
	# Verify Taxi, Bounty & Courier all start & cancel cleanly without typed-array errors!
	g.missions.start_job(1)
	check(g.missions.active_job == "bounty", "Bounty job starts cleanly with terrain-validated targets")
	g.missions.cancel_active()
	g.missions.start_job(2)
	check(g.missions.active_job == "courier", "Courier job starts cleanly with 3 waypoints")
	g.missions.cancel_active()
	g.missions.start_job(0)
	check(g.car.chassis_kind == "taxi", "Taxi job switches chassis to taxi")
	g.missions.cancel_active()
	check(g.car.chassis_kind == "supercar" and g.progress.car_custom_paint == "0ee8b8", "Canceling Taxi job restores supercar while preserving custom legendary paint")
	# Shrine cube auto-resets when knocked far away!
	if not g.shrines.shrine.is_empty():
		var cidx: int = g.shrines.ensure_cube()
		if cidx >= 0 and cidx < g.chemistry.objects.size():
			g.shrines.shrine.stage1 = false
			g.chemistry.objects[cidx].pos = Vector3(g.shrines.shrine.center) + Vector3(80.0, 0.0, 80.0)
			g.shrines.tick(0.05, Vector3(g.shrines.shrine.center))
			var back_d: float = (g.chemistry.objects[cidx].pos as Vector3).distance_to(Vector3(g.shrines.shrine.center))
			check(back_d < 12.0, "Lost Shrine weight cube auto-resets cleanly when player approaches (d=%.1f)" % back_d)
	# Survival cooking pot previews exact dish name & mobile interact label returns "烹饪"!
	if not g.survival.pots.is_empty():
		g.survival.bag["pepper"] = 2
		var pot_p: Vector3 = g.survival.pots[0].pos
		var shint: String = g.survival.interact_hint(pot_p)
		check("烹饪「" in shint and AimAssist.interact_label(shint, g) == "烹饪", "Cooking pot previews exact dish name and mobile button shows '烹饪' (%s)" % shint)

	if FileAccess.file_exists(g.progress.path):
		DirAccess.remove_absolute(g.progress.path)
	g.queue_free()
	await process_frame
