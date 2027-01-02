extends SceneTree
const _MobileTouchHUD = preload("res://platform/input/mobile_touch_hud.gd")
const _AimAssist = preload("res://platform/input/mobile_aim_assist.gd")
## Headless automated test for Android multi-touch HUD & input wiring.
## Verifies:
## 1. Desktop default keeps mobile_ui == false (zero desktop regression)
## 2. Enabling mobile_ui displays gameplay controls in PLAY and hides them on menus
## 3. Left virtual joystick drives analog movement in Open World AND CS 5v5
## 4. Right-half touch drag AND fire-button drag-to-aim rotate yaw/pitch in Open World & CS 5v5
## 5. Multi-touch buttons trigger Jump, Crouch, Fire, Reload, Buy Menu, Weapon Switch, Pause & Back

var _fails: Array[String] = []


func _check(cond: bool, msg: String) -> void:
	if not cond:
		_fails.append(msg)
		push_error("FAIL: " + msg)
	else:
		print("PASS: " + msg)


func _touch_ev(finger: int, pos: Vector2, pressed: bool) -> InputEventScreenTouch:
	var ev := InputEventScreenTouch.new()
	ev.index = finger
	ev.position = pos
	ev.pressed = pressed
	return ev


func _drag_ev(finger: int, pos: Vector2, rel: Vector2) -> InputEventScreenDrag:
	var ev := InputEventScreenDrag.new()
	ev.index = finger
	ev.position = pos
	ev.relative = rel
	return ev


func _find_btn(mh: MobileTouchHUD, bid: String) -> Dictionary:
	mh._rebuild_layout()
	for b in mh._buttons:
		if String(b.id) == bid:
			return b
	return {}


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var g: Node = load("res://main.tscn").instantiate()
	g.headless_test = true
	root.add_child(g)
	await physics_frame
	await physics_frame

	# 1. Desktop default: mobile_ui must be OFF unless --mobile-ui or mobile device
	_check(not g.is_mobile_ui(), "Desktop default keeps mobile_ui disabled")
	_check(not is_instance_valid(g.mobile_hud) or not g.mobile_hud.visible, "Desktop default hides MobileTouchHUD")

	# Attach MobileTouchHUD and enable mobile_ui for simulated Android testing
	g.mobile_ui = true
	if not is_instance_valid(g.mobile_hud):
		var tl := CanvasLayer.new()
		tl.layer = 10
		g.add_child(tl)
		g.mobile_hud = MobileTouchHUD.new()
		g.mobile_hud.game = g
		tl.add_child(g.mobile_hud)
	var mh: MobileTouchHUD = g.mobile_hud

	# 2. Title menu must hide gameplay overlay
	_check(not mh.wants_gameplay_controls(), "Title screen hides gameplay touch overlay")

	# Enter Open World PLAY
	g.start()
	await physics_frame
	mh._process(0.2)
	_check(mh.wants_gameplay_controls() and mh.visible, "Open World PLAY shows MobileTouchHUD")

	# Emulated mouse event must be swallowed during active gameplay
	var emu := InputEventMouseButton.new()
	emu.button_index = MOUSE_BUTTON_LEFT
	emu.pressed = true
	emu.device = InputEvent.DEVICE_ID_EMULATION
	_check(mh.handle_input(emu), "Emulated touch-mouse event is swallowed during active gameplay")

	# 3. Open World left virtual joystick moves player forward
	var p0: Vector2 = g.pos
	var j_start := mh._joy_home()
	var j_drag := Vector2(0.0, -mh._joy_radius() * 0.95)
	_check(mh.handle_input(_touch_ev(0, j_start, true)), "Joystick touch down accepted")
	_check(mh.handle_input(_drag_ev(0, j_start + j_drag, j_drag)), "Joystick drag accepted")
	_check(g.touch_move.y < -0.85, "Joystick outputs forward analog touch_move (y=%.2f)" % g.touch_move.y)
	for _i in 18:
		await physics_frame
	var dist_moved: float = g.pos.distance_to(p0)
	_check(dist_moved > 0.6, "Open World player moved via virtual joystick (%.2fm)" % dist_moved)
	mh.handle_input(_touch_ev(0, j_start + j_drag, false))
	_check(g.touch_move.length() < 0.01, "Joystick release resets touch_move to zero")

	# 4. Open World right-half drag rotates yaw & pitch + commercial non-linear curve + anti-jerk + flick inertia
	var yaw0: float = g.yaw
	var pitch0: float = g.pitch
	_check(mh.handle_input(_touch_ev(1, Vector2(780.0, 340.0), true)), "Look pad touch down accepted")
	_check(mh.handle_input(_drag_ev(1, Vector2(880.0, 300.0), Vector2(100.0, -40.0))), "Look pad drag accepted")
	_check(absf(g.yaw - yaw0) > 0.10, "Open World right-pad drag rotates yaw (d=%.3f)" % (g.yaw - yaw0))
	_check(absf(g.pitch - pitch0) > 0.05, "Open World right-pad drag rotates pitch (d=%.3f)" % (g.pitch - pitch0))
	mh.handle_input(_touch_ev(1, Vector2(880.0, 300.0), false))
	var yaw_rel: float = g.yaw
	for _fi in 6:
		mh._process(1.0 / 60.0)
	_check(absf(wrapf(g.yaw - yaw_rel, -PI, PI)) > 0.012, "Fast swipe release glides smoothly with flick inertia (d=%.3f)" % absf(wrapf(g.yaw - yaw_rel, -PI, PI)))

	# Finger-lift anti-jerk guard & non-linear look curve precision
	mh.assist.begin_look()
	var small_out := mh.assist.filter_and_shape_delta(Vector2(2.0, 0.0), 1.0, 1.0)
	var jerk_out := mh.assist.filter_and_shape_delta(Vector2(-32.0, 0.0), 1.0, 1.0)
	mh.assist.begin_look()
	var fast_out := mh.assist.filter_and_shape_delta(Vector2(40.0, 0.0), 1.0, 1.0)
	_check(jerk_out.is_zero_approx(), "Capacitive finger-lift opposite spike is rejected cleanly")
	_check((fast_out.x / 40.0) > (small_out.x / 2.0) * 1.4, "Non-linear look curve damps micro-aim and boosts fast flicks")

	# 4b. Joystick slide-up Auto-Run Lock + tap cancel
	var ar_start := mh._joy_home()
	var ar_up := Vector2(0.0, -mh._joy_radius() * 1.45)
	mh.handle_input(_touch_ev(0, ar_start, true))
	mh.handle_input(_drag_ev(0, ar_start + ar_up, ar_up))
	mh.handle_input(_touch_ev(0, ar_start + ar_up, false))
	mh._process(1.0 / 60.0)
	_check(mh.is_auto_running() and g.touch_move.y <= -0.95 and g.touch_sprint and not g.keys.has(KEY_SHIFT), "Slide-up past joystick rim locks Auto-Run sprint via touch_sprint (without hijacking KEY_SHIFT)")
	mh.handle_input(_touch_ev(0, ar_start, true))
	mh.handle_input(_touch_ev(0, ar_start, false))
	_check(not mh.is_auto_running() and g.touch_move.length() < 0.01, "Touching joystick again cancels Auto-Run cleanly")

	# 4c. Open World Crouch tap (KEY_CTRL fix!), Hold-to-Prone (KEY_B), Ultimate (KEY_F), Gyro toggle & Mobile Auto-Follow
	g.relocate(g.world.START)
	await physics_frame
	mh._process(0.15)
	var ow_crouch := _find_btn(mh, "crouch")
	_check(not ow_crouch.is_empty(), "Open World Crouch touch button present")
	mh.handle_input(_touch_ev(8, ow_crouch.center, true))
	mh.handle_input(_touch_ev(8, ow_crouch.center, false))
	await physics_frame
	_check(g.crouching and not g.prone, "Open World Crouch tap activates crouch (KEY_CTRL fix)")
	mh.handle_input(_touch_ev(8, ow_crouch.center, true))
	for _hp in 24:
		mh._process(0.02)
	mh.handle_input(_touch_ev(8, ow_crouch.center, false))
	await physics_frame
	_check(g.prone, "Holding Crouch button >=0.32s toggles Prone cleanly")
	g.prone = false
	g.crouching = false

	g.duel.wind = 100.0
	mh._process(0.15)
	var ult_b := _find_btn(mh, "ult")
	_check(not ult_b.is_empty() and String(ult_b.label) == "天风破", "Open World Ultimate (天风破) touch button present")
	mh.handle_input(_touch_ev(8, ult_b.center, true))
	mh.handle_input(_touch_ev(8, ult_b.center, false))
	await physics_frame
	_check(g.duel.tempest > 0.0, "Open World Ultimate touch button casts Wind Break (天风破)")
	g.duel.tempest = 0.0

	var gyro_b := _find_btn(mh, "gyro")
	_check(not gyro_b.is_empty(), "Gyro toggle touch pill present")
	var gm0: int = mh.assist.gyro_mode
	mh.handle_input(_touch_ev(8, gyro_b.center, true))
	mh.handle_input(_touch_ev(8, gyro_b.center, false))
	_check(mh.assist.gyro_mode == (gm0 + 1) % 3, "Gyro pill cycles gyro mode cleanly")
	mh.assist.gyro_mode = _AimAssist.GyroMode.OFF

	# 4c-2. Live Mobile Touch Settings Drawer + Phone / NPC modal direct close + ARPG combat feel
	var cfg_b := _find_btn(mh, "touch_cfg")
	_check(not cfg_b.is_empty(), "Touch Settings (触控) pill present")
	mh.handle_input(_touch_ev(8, cfg_b.center, true))
	mh.handle_input(_touch_ev(8, cfg_b.center, false))
	_check(mh.overlays.settings_open and not mh.wants_gameplay_controls(), "Touch Settings drawer opens and pauses gameplay touch overlay")
	mh.overlays.rebuild_drawer_rects(mh.get_viewport_rect().size, 1.0)
	var sens_before: float = mh.assist.look_sens_mul
	var sc_before: int = mh.overlays.btn_scale_idx
	for dr in mh.overlays._drawer_rects.duplicate():
		if String(dr.action) == "sens_up":
			mh.handle_input(_touch_ev(8, (dr.rect as Rect2).get_center(), true))
		elif String(dr.action) == "btn_scale":
			mh.handle_input(_touch_ev(8, (dr.rect as Rect2).get_center(), true))
	_check(mh.assist.look_sens_mul > sens_before, "Touch Settings sens_up increases look_sens_mul (%.2f -> %.2f)" % [sens_before, mh.assist.look_sens_mul])
	_check(mh.overlays.btn_scale_idx != sc_before, "Touch Settings btn_scale cycles button scale preset")
	mh.assist.look_sens_mul = 1.0
	mh.overlays.btn_scale_idx = 1
	mh.overlays.settings_open = false
	mh._process(0.15)

	# Phone modal opens via pill & closes cleanly via universal Close button
	var phone_b := _find_btn(mh, "phone")
	if not phone_b.is_empty():
		mh.handle_input(_touch_ev(8, phone_b.center, true))
		mh.handle_input(_touch_ev(8, phone_b.center, false))
		await physics_frame
		_check(g.missions.phone_open and mh.wants_back_button(), "Mirror-City Phone pill opens Phone & shows universal Close button")
		var pb_close := _find_btn(mh, "back")
		mh.handle_input(_touch_ev(8, pb_close.center, true))
		mh.handle_input(_touch_ev(8, pb_close.center, false))
		await physics_frame
		_check(not g.missions.phone_open and g.mode == g.Mode.PLAY, "Universal Close button closes Mirror-City Phone cleanly without pausing")

	# ARPG Melee Soft Auto-Turn + Parry Threat Cue + Hold-to-Heavy Attack + Airborne Plunge Attack
	g.equip(0)
	await physics_frame
	var test_foe = g.duel.spawn(-1, 0, g.pos + Vector2(4.2, -2.0))
	await physics_frame
	test_foe.visible = true
	test_foe.windup = 0.25
	mh._process(0.15)
	_check(mh.assist.has_incoming_parry_threat(g), "Enemy attack windup triggers mobile Parry Threat detector")
	var alt_parry := _find_btn(mh, "alt")
	_check(String(alt_parry.get("sub", "")) == "时机!", "Parry button flashes timing cue (时机!) during enemy windup")
	g.yaw = PI
	var turned := mh.assist.melee_soft_auto_turn(g)
	_check(turned and absf(wrapf(g.yaw - PI, -PI, PI)) > 0.25, "ARPG Melee Soft Auto-Turn gently rotates toward nearby enemy")
	# Hold-to-Heavy Attack (>= 0.36s on grounded melee Fire)
	g.relocate(g.world.START)
	await physics_frame
	mh._process(0.15)
	var ow_fire := _find_btn(mh, "fire")
	g.duel.cooldown = 0.0
	mh.handle_input(_touch_ev(8, ow_fire.center, true))
	for _hf in 22:
		mh._process(0.02)
	mh.handle_input(_touch_ev(8, ow_fire.center, false))
	_check(g.duel.cooldown > 0.35, "Holding Melee Fire >=0.36s triggers charged Heavy Strike (cd=%.3f grounded=%s sel=%d)" % [g.duel.cooldown, str(g.grounded), g.hero.selected])
	if is_instance_valid(test_foe):
		g.duel.foes.erase(test_foe)
		test_foe.queue_free()
	# Airborne Plunge Attack (下落斩)
	g.altitude += 6.0
	g.grounded = false
	g.vertical = -1.0
	mh._process(0.15)
	var air_fire := _find_btn(mh, "fire")
	_check(String(air_fire.get("label", "")) == "下落斩", "Airborne Open World Fire button dynamically relabels to 下落斩")
	mh.handle_input(_touch_ev(8, air_fire.center, true))
	mh.handle_input(_touch_ev(8, air_fire.center, false))
	_check(g.plunging, "Tapping airborne 下落斩 triggers Plunge Attack cleanly")
	g.plunging = false
	g.relocate(g.world.START)
	await physics_frame

	# 4d. Vehicle throttle separation + Drift + VTOL Ascend/Descend buttons
	g.call_car()
	await physics_frame
	g.relocate(g.car.flat() + Vector2(1.4, 0.0))
	await physics_frame
	g.interact()
	await physics_frame
	mh._process(0.15)
	_check(g.driving, "Entered supercar for mobile vehicle control test")
	if g.driving:
		var gas_b := _find_btn(mh, "gas")
		var drift_b := _find_btn(mh, "drift")
		var wings_b := _find_btn(mh, "wings")
		_check(not drift_b.is_empty() and not wings_b.is_empty(), "Ground driving shows Drift and VTOL Wings buttons")
		g.touch_move = Vector2(0.4, 0.85) # Slight down-right on left stick should NOT cancel gas pedal!
		mh.handle_input(_touch_ev(9, gas_b.center, true))
		_check(g.axis(KEY_S, KEY_W) > 0.9, "Vehicle Gas pedal overrides joystick Y conflict (axis=%.2f)" % g.axis(KEY_S, KEY_W))
		mh.handle_input(_touch_ev(9, gas_b.center, false))
		g.touch_move = Vector2.ZERO
		mh.handle_input(_touch_ev(9, wings_b.center, true))
		mh.handle_input(_touch_ev(9, wings_b.center, false))
		await physics_frame
		mh._process(0.15)
		var vup_b := _find_btn(mh, "vtol_up")
		var vdn_b := _find_btn(mh, "vtol_down")
		_check(g.car.aero_mode and not vup_b.is_empty() and not vdn_b.is_empty(), "VTOL flight mode shows Ascend (上升) & Descend (下降) buttons")
		if not vup_b.is_empty() and not vdn_b.is_empty():
			mh.handle_input(_touch_ev(9, vup_b.center, true))
			_check(g.keys.has(KEY_SPACE), "VTOL Ascend button holds KEY_SPACE")
			mh.handle_input(_touch_ev(9, vup_b.center, false))
			mh.handle_input(_touch_ev(9, vdn_b.center, true))
			_check(g.keys.has(KEY_Q), "VTOL Descend button holds KEY_Q")
			mh.handle_input(_touch_ev(9, vdn_b.center, false))
		mh.handle_input(_touch_ev(9, wings_b.center, true))
		mh.handle_input(_touch_ev(9, wings_b.center, false))
		g.car.speed = 0.0
		g.interact()
		await physics_frame

	# 4e. Battle Royale mobile controls: Backpack (KEY_I fix!), Medkit, Grenade, Crouch without grenade leak
	g.royale.start(g)
	await physics_frame
	g.royale.dropping = false
	g.grounded = true
	g.gliding = false
	mh._process(0.15)
	var br_heal_b := _find_btn(mh, "br_heal")
	var br_nade_b := _find_btn(mh, "br_nade")
	var br_bag_b := _find_btn(mh, "br_bag")
	var br_crouch_b := _find_btn(mh, "crouch")
	_check(not br_heal_b.is_empty() and not br_nade_b.is_empty() and not br_bag_b.is_empty(), "Battle Royale shows Medkit, Grenade and Backpack touch buttons")
	var nades_before: int = int(g.royale.grenades)
	mh.handle_input(_touch_ev(10, br_crouch_b.center, true))
	mh.handle_input(_touch_ev(10, br_crouch_b.center, false))
	await physics_frame
	_check(g.crouching and int(g.royale.grenades) == nades_before, "BR Crouch button crouches WITHOUT throwing a grenade (KEY_CTRL fix)")
	mh.handle_input(_touch_ev(10, br_bag_b.center, true))
	mh.handle_input(_touch_ev(10, br_bag_b.center, false))
	await physics_frame
	_check(g.royale.inventory_open and not mh.wants_gameplay_controls() and mh.wants_back_button(), "BR Backpack pill opens inventory (KEY_I fix) and shows universal Close button")
	var br_close := _find_btn(mh, "back")
	mh.handle_input(_touch_ev(10, br_close.center, true))
	mh.handle_input(_touch_ev(10, br_close.center, false))
	await physics_frame
	_check(not g.royale.inventory_open and g.mode == g.Mode.PLAY, "Universal Close button closes BR Backpack cleanly")
	g.royale.leave()
	await physics_frame
	g.start()
	await physics_frame
	mh._process(0.15)

	# 5. Open World Fire button supports simultaneous drag-to-aim + weapon switch + map back button
	var fire_b := _find_btn(mh, "fire")
	_check(not fire_b.is_empty(), "Open World Fire button present")
	var yaw_f0: float = g.yaw
	mh.handle_input(_touch_ev(2, fire_b.center, true))
	_check(g.touch_fire_held, "Fire button sets touch_fire_held")
	mh.handle_input(_drag_ev(2, fire_b.center + Vector2(-60.0, 0.0), Vector2(-60.0, 0.0)))
	_check(absf(g.yaw - yaw_f0) > 0.06, "Fire button drag-to-aim rotates yaw simultaneously")
	mh.handle_input(_touch_ev(2, fire_b.center + Vector2(-60.0, 0.0), false))
	_check(not g.touch_fire_held, "Fire button release clears touch_fire_held")

	var w0: int = g.hero.selected
	var wn_b := _find_btn(mh, "w_next")
	mh.handle_input(_touch_ev(3, wn_b.center, true))
	mh.handle_input(_touch_ev(3, wn_b.center, false))
	_check(g.hero.selected != w0, "Weapon cycle touch pill switches weapon (%d -> %d)" % [w0, g.hero.selected])

	# 5b. Grounded touch Jump tap/hold jumps cleanly WITHOUT accidentally flashing hang-glider wings; mid-air tap DOES glide!
	g.relocate(g.world.START)
	await physics_frame
	mh._process(0.2)
	var jump_b := _find_btn(mh, "jump")
	_check(not jump_b.is_empty(), "Open World Jump touch button present")
	var jumped_g := false
	var flashed_wings := false
	mh.handle_input(_touch_ev(6, jump_b.center, true))
	for _jf in 38:
		await physics_frame
		mh._process(1.0 / 60.0)
		if g.vertical > 2.0 or not g.grounded: jumped_g = true
		if g.gliding or (g.hero.wings.size() > 0 and g.hero.wings[0].visible): flashed_wings = true
	mh.handle_input(_touch_ev(6, jump_b.center, false))
	_check(jumped_g and not flashed_wings, "Touch Jump from ground jumps without flashing glider wings (jumped=%s flash=%s)" % [str(jumped_g), str(flashed_wings)])
	g.altitude += 5.5
	g.grounded = false
	g.vertical = -2.0
	mh.handle_input(_touch_ev(7, jump_b.center, true))
	var midair_glide := false
	for _gf in 14:
		await physics_frame
		mh._process(1.0 / 60.0)
		if g.gliding and g.hero.wings.size() > 0 and g.hero.wings[0].visible: midair_glide = true
	mh.handle_input(_touch_ev(7, jump_b.center, false))
	_check(midair_glide, "Touch Jump while airborne deploys hang-glider wings cleanly")
	g.relocate(g.world.START)
	await physics_frame

	# Map screen shows Back + Zoom pills, supports 2-finger pinch-zoom & exits cleanly back to PLAY
	var map_b := _find_btn(mh, "map")
	mh.handle_input(_touch_ev(4, map_b.center, true))
	mh.handle_input(_touch_ev(4, map_b.center, false))
	await physics_frame
	_check(g.mode == g.Mode.MAP and mh.wants_back_button(), "Map touch pill opens MAP and shows Back button")
	var zin_b := _find_btn(mh, "map_zin")
	var zrst_b := _find_btn(mh, "map_zrst")
	_check(not zin_b.is_empty() and not zrst_b.is_empty(), "Map screen shows mobile Zoom In/Out/Reset pills")
	mh.handle_input(_touch_ev(4, zin_b.center, true))
	mh.handle_input(_touch_ev(4, zin_b.center, false))
	_check(g.hud.map_zoom > 1.2, "Map Zoom In pill zooms map (zoom=%.2f)" % g.hud.map_zoom)
	var zm_mid: Vector2 = g.hud.map_rect().get_center()
	var z_pre: float = g.hud.map_zoom
	mh.handle_input(_touch_ev(11, zm_mid - Vector2(40.0, 0.0), true))
	mh.handle_input(_touch_ev(12, zm_mid + Vector2(40.0, 0.0), true))
	mh.handle_input(_drag_ev(12, zm_mid + Vector2(72.0, 0.0), Vector2(32.0, 0.0)))
	mh.handle_input(_touch_ev(11, zm_mid - Vector2(40.0, 0.0), false))
	mh.handle_input(_touch_ev(12, zm_mid + Vector2(72.0, 0.0), false))
	_check(g.hud.map_zoom > z_pre, "Map 2-finger pinch-out zooms smoothly (%.2f -> %.2f)" % [z_pre, g.hud.map_zoom])
	mh.handle_input(_touch_ev(4, zrst_b.center, true))
	mh.handle_input(_touch_ev(4, zrst_b.center, false))
	_check(absf(g.hud.map_zoom - 1.0) < 0.05, "Map Reset pill resets zoom to 1.0x")
	var back_b := _find_btn(mh, "back")
	_check(not back_b.is_empty(), "Back pill exists on MAP screen")
	mh.handle_input(_touch_ev(4, back_b.center, true))
	mh.handle_input(_touch_ev(4, back_b.center, false))
	await physics_frame
	_check(g.mode == g.Mode.PLAY, "Back pill returns cleanly from MAP to PLAY")

	# 6. CS 5v5 Touch Controls: Skip Freeze, Joystick Move, Look Drag, Fire Full-Auto, Crouch, Slot Switch, Buy Menu Auto-Hide
	g.cs_mode.start(g, CoreDefusalRules.Team.CT, -1, "de_dust2")
	await physics_frame
	await physics_frame
	mh._process(0.2)
	_check(mh.wants_gameplay_controls(), "CS 5v5 live round shows MobileTouchHUD")

	# Buy menu opens via cs_buy pill, auto-hides gameplay overlay & closes cleanly via universal Close pill
	var buy_b := _find_btn(mh, "cs_buy")
	_check(not buy_b.is_empty(), "CS 5v5 Buy Zone shows Armory touch pill")
	mh.handle_input(_touch_ev(5, buy_b.center, true))
	mh.handle_input(_touch_ev(5, buy_b.center, false))
	await physics_frame
	_check(g.cs_mode.buy_menu_open and not mh.wants_gameplay_controls() and mh.wants_back_button(), "CS Buy Menu auto-hides gameplay overlay & shows universal Close button")
	var cs_close := _find_btn(mh, "back")
	mh.handle_input(_touch_ev(5, cs_close.center, true))
	mh.handle_input(_touch_ev(5, cs_close.center, false))
	await physics_frame
	_check(not g.cs_mode.buy_menu_open and g.mode == g.Mode.PLAY, "Universal Close button closes CS Buy Menu cleanly")

	# Skip freeze via touch pill
	var skip_b := _find_btn(mh, "cs_skip")
	if not skip_b.is_empty():
		mh.handle_input(_touch_ev(5, skip_b.center, true))
		mh.handle_input(_touch_ev(5, skip_b.center, false))
		await physics_frame
	_check(g.cs_mode.rules.is_live_combat(), "CS 5v5 Skip Freeze touch pill starts live combat")

	# CS 5v5 virtual joystick movement + right-pad look
	var cs_p0: Vector2 = g.cs_mode.player_local_xz
	var cs_y0: float = g.cs_mode.player_yaw
	mh.handle_input(_touch_ev(0, j_start, true))
	mh.handle_input(_drag_ev(0, j_start + Vector2(68.0, -30.0), Vector2(68.0, -30.0)))
	mh.handle_input(_touch_ev(1, Vector2(760.0, 320.0), true))
	mh.handle_input(_drag_ev(1, Vector2(850.0, 290.0), Vector2(90.0, -30.0)))
	for _i in 20:
		await physics_frame
	var cs_moved: float = g.cs_mode.player_local_xz.distance_to(cs_p0)
	_check(cs_moved > 0.5, "CS 5v5 player moved via virtual joystick (%.2fm)" % cs_moved)
	_check(absf(g.cs_mode.player_yaw - cs_y0) > 0.10, "CS 5v5 multi-touch look pad rotates player_yaw")
	mh.handle_input(_touch_ev(0, j_start, false))
	mh.handle_input(_touch_ev(1, Vector2(850.0, 290.0), false))

	# CS 5v5 Crouch toggle + Knife slot tap + Fire tap
	var crouch_b := _find_btn(mh, "crouch")
	mh.handle_input(_touch_ev(6, crouch_b.center, true))
	mh.handle_input(_touch_ev(6, crouch_b.center, false))
	await physics_frame
	_check(g.cs_mode.player_crouching, "CS 5v5 Crouch button toggles crouch cleanly")

	var slot3_b := _find_btn(mh, "slot_3")
	mh.handle_input(_touch_ev(6, slot3_b.center, true))
	mh.handle_input(_touch_ev(6, slot3_b.center, false))
	await physics_frame
	_check(g.cs_mode.active_slot == 3, "CS 5v5 Slot 3 touch button equips knife")

	# 7. CS 5v5 Dual-Layer Aim Assist (Target Slowdown + Rotational Magnetism) + Empty-Mag Auto-Reload
	g.cs_mode.select_slot(2, false)
	await physics_frame
	var cs_e_bot: Dictionary = {}
	for b_cs in g.cs_mode.bots:
		if bool(b_cs.alive) and int(b_cs.team) != g.cs_mode.rules.player_team and is_instance_valid(b_cs.node):
			cs_e_bot = b_cs
			break
	if not cs_e_bot.is_empty():
		var origin_cs: Vector3 = g.cs_mode.map_data.origin
		var eye_cs: Vector3 = g.cs_mode._player_eye_world()
		# Place enemy bot 10m directly along clear sightline at ~2.4 deg off player aim
		var clear_dir: Vector3 = (-g.cs_mode._aim_basis().z).normalized()
		var bot_pos: Vector3 = eye_cs + clear_dir * 6.0
		bot_pos.y = float(g.cs_mode.player_y) + origin_cs.y
		(cs_e_bot.node as Node3D).global_position = bot_pos
		var aim_tgt: Vector3 = bot_pos + Vector3(0.0, 1.32, 0.0)
		var to_b: Vector3 = (aim_tgt - eye_cs).normalized()
		var exact_yaw := atan2(-to_b.x, -to_b.z)
		var exact_pitch := asin(clampf(to_b.y, -0.98, 0.98))
		g.cs_mode.player_yaw = wrapf(exact_yaw + deg_to_rad(2.4), -PI, PI)
		g.cs_mode.player_pitch = exact_pitch
		var sd_val := mh.assist.compute_slowdown(g)
		_check(sd_val < 0.80, "CS 5v5 mobile Aim Assist slows crosshair over visible enemy (slowdown=%.2f)" % sd_val)
		var err_before := absf(wrapf(exact_yaw - g.cs_mode.player_yaw, -PI, PI))
		var pulled := mh.assist.apply_rotational_magnetism(g, 0.05, true)
		var err_after := absf(wrapf(exact_yaw - g.cs_mode.player_yaw, -PI, PI))
		_check(pulled and err_after < err_before, "CS 5v5 mobile Aim Assist gently pulls crosshair toward enemy (%.3f -> %.3f rad)" % [err_before, err_after])

	# Auto-reload when tapping Fire on empty mag in CS 5v5
	g.cs_mode.ammo_mag[g.cs_mode.active_weapon_id] = 0
	g.cs_mode.ammo_reserve[g.cs_mode.active_weapon_id] = 24
	g.cs_mode.reload_t = 0.0
	var cs_fire_b := _find_btn(mh, "fire")
	mh.handle_input(_touch_ev(6, cs_fire_b.center, true))
	mh.handle_input(_touch_ev(6, cs_fire_b.center, false))
	await physics_frame
	_check(g.cs_mode.reload_t > 0.0, "CS 5v5 empty-mag Fire tap triggers automatic reload")

	# 8. CODM-style Sniper Quick-Scope Release-to-Fire (AWP)
	g.cs_mode.reload_t = 0.0
	g.cs_mode.player_wallet["primary"] = "awp"
	g.cs_mode.ammo_mag["awp"] = 5
	g.cs_mode.ammo_reserve["awp"] = 20
	g.cs_mode.select_slot(1, false)
	g.cs_mode.scoped_level = 0
	g.cs_mode.fire_cd = 0.0
	await physics_frame
	mh._process(0.15)
	var awp_fire := _find_btn(mh, "fire")
	mh.handle_input(_touch_ev(6, awp_fire.center, true))
	await physics_frame
	_check(g.cs_mode.scoped_level == 1 and mh._sniper_quick_scope, "Holding Fire with AWP auto-scopes for Sniper Quick-Scope")
	mh.handle_input(_touch_ev(6, awp_fire.center, false))
	await physics_frame
	mh._process(0.06)
	_check(int(g.cs_mode.ammo_mag.get("awp", 5)) == 4, "Releasing Fire with AWP fires scoped shot cleanly (mag=%d)" % int(g.cs_mode.ammo_mag.get("awp", 5)))

	# 8b. Round 3 Commercial-Exceeding Tests: Smart Auto-Fire + Sound Radar + 120Hz Eye Interp + Pause Row-6 Bridge
	g.cs_mode.select_slot(2, false)
	g.cs_mode.ammo_mag[g.cs_mode.active_weapon_id] = 12
	g.cs_mode.fire_cd = 0.0
	g.cs_mode.reload_t = 0.0
	if not cs_e_bot.is_empty():
		var origin_cs2: Vector3 = g.cs_mode.map_data.origin
		var eye_cs2: Vector3 = g.cs_mode._player_eye_world()
		var clear_d2: Vector3 = (-g.cs_mode._aim_basis().z).normalized()
		var bpos2: Vector3 = eye_cs2 + clear_d2 * 6.0
		bpos2.y = float(g.cs_mode.player_y) + origin_cs2.y
		(cs_e_bot.node as Node3D).global_position = bpos2
		cs_e_bot.local_xz = Vector2(bpos2.x - origin_cs2.x, bpos2.z - origin_cs2.z)
		var to_b2: Vector3 = (bpos2 + Vector3(0.0, 1.32, 0.0) - eye_cs2).normalized()
		g.cs_mode.player_yaw = atan2(-to_b2.x, -to_b2.z)
		g.cs_mode.player_pitch = asin(clampf(to_b2.y, -0.98, 0.98))
		mh.assist.fire_mode = _AimAssist.FireMode.AUTO_FIRE
		_check(mh.assist.should_auto_fire(g), "Smart Auto-Fire detects visible enemy inside trigger cone")
		g.cs_mode.push_gunfire_ping(cs_e_bot.local_xz, int(cs_e_bot.team))
		var cues_cs: Array[Dictionary] = mh.assist.collect_sound_cues(g)
		_check(not cues_cs.is_empty(), "Visual Tactical Sound Radar collects CS enemy gunfire/footstep cues (%d)" % cues_cs.size())
		mh.assist.fire_mode = _AimAssist.FireMode.STANDARD
	_check(g.cs_mode._curr_eye_world.length_squared() > 0.01, "CS 5v5 tracks 120Hz physics interpolation eye world position")

	# Pause button opens Pause Menu, Tab 1 Row-6 opens Touch Settings Drawer cleanly
	var pause_b := _find_btn(mh, "pause")
	mh.handle_input(_touch_ev(7, pause_b.center, true))
	mh.handle_input(_touch_ev(7, pause_b.center, false))
	await physics_frame
	_check(g.mode == g.Mode.PAUSE and not mh.wants_gameplay_controls(), "Pause touch pill opens Pause menu and hides gameplay overlay")
	g.pause_tab = 1
	var r6_rect: Rect2 = g.hud.setting_toggle_rect(6)
	mh.handle_input(_touch_ev(7, r6_rect.get_center(), true))
	_check(mh.overlays.settings_open, "Pause Settings Row-6 bridges directly into Touch Settings Drawer on mobile")
	mh.overlays.settings_open = false
	g.cs_mode.leave()
	await physics_frame
	g.start()
	await physics_frame
	mh._process(0.15)

	# 9. Open World Round 3: Hold-to-Weapon-Wheel drag-release + Photo Mode Touch + Hybrid ADS + Climbing/Surf/Stag Touch + Ending Right Button
	var w_pre: int = g.hero.selected
	var wn_wh := _find_btn(mh, "w_next")
	mh.handle_input(_touch_ev(14, wn_wh.center, true))
	for _wt in 16:
		mh._process(0.02)
	_check(bool(g.wheel_open), "Holding Weapon pill >=0.24s opens 8-sector slow-motion Weapon Wheel")
	var vp_w: Vector2 = mh.get_viewport_rect().size
	var wheel_pick: Vector2 = vp_w * 0.5 + Vector2(105.0, 0.0) # Right sector (slot 2)
	mh.handle_input(_drag_ev(14, wheel_pick, Vector2(40.0, 0.0)))
	mh.handle_input(_touch_ev(14, wheel_pick, false))
	_check(not bool(g.wheel_open) and g.hero.selected == 2, "Dragging and releasing Weapon Wheel equips selected sector (slot=%d, prev=%d)" % [g.hero.selected, w_pre])

	# CODM Hybrid ADS-Fire on Open World Ranged weapon
	g.equip(3)
	await physics_frame
	mh.assist.fire_mode = _AimAssist.FireMode.HYBRID_ADS
	mh._process(0.15)
	var hyb_fire := _find_btn(mh, "fire")
	mh.handle_input(_touch_ev(15, hyb_fire.center, true))
	_check(g.aim and mh._hybrid_ads_active, "Hybrid ADS-Fire auto-engages ADS on right Fire press")
	mh.handle_input(_touch_ev(15, hyb_fire.center, false))
	_check(not g.aim and not mh._hybrid_ads_active, "Hybrid ADS-Fire cleanly releases ADS on finger lift")
	mh.assist.fire_mode = _AimAssist.FireMode.STANDARD

	# Mobile Photo Mode touch bar + 2-finger pinch FOV zoom
	g.toggle_photo_mode()
	await physics_frame
	mh._process(0.15)
	_check(g.photo_mode and mh.wants_back_button(), "Photo Mode activates mobile touch bar and Exit button")
	var fov0: float = g.photo_fov
	var pc := vp_w * 0.5
	mh.handle_input(_touch_ev(16, pc - Vector2(50.0, 0.0), true))
	mh.handle_input(_touch_ev(17, pc + Vector2(50.0, 0.0), true))
	mh.handle_input(_drag_ev(17, pc + Vector2(110.0, 0.0), Vector2(60.0, 0.0)))
	mh.handle_input(_touch_ev(16, pc - Vector2(50.0, 0.0), false))
	mh.handle_input(_touch_ev(17, pc + Vector2(110.0, 0.0), false))
	_check(g.photo_fov < fov0 - 1.0, "Photo Mode 2-finger pinch zooms FOV smoothly (%.1f -> %.1f)" % [fov0, g.photo_fov])
	var f0: int = g.photo_filter
	mh.overlays.rebuild_photo_rects(vp_w, mh._ui_scale())
	for pe in mh.overlays._photo_rects:
		if String(pe.action) == "photo_filter":
			mh.handle_input(_touch_ev(18, (pe.rect as Rect2).get_center(), true))
			break
	_check(g.photo_filter != f0, "Photo Mode Filter touch button cycles filter cleanly")
	g.toggle_photo_mode()
	await physics_frame

	# Shield Surfing & Climbing analog joystick support (no longer keyboard-only!)
	g.relocate(g.world.START)
	await physics_frame
	g.shield_surfing = true
	g.surf_speed = 12.0
	g.velocity = Vector2(0.0, -12.0)
	g.touch_move = Vector2(0.85, -0.5)
	var v_pre_surf: Vector2 = g.velocity
	g.walk(0.08)
	_check(g.velocity.normalized().dot(v_pre_surf.normalized()) < 0.999, "Shield Surfing responds to analog left touch joystick steering")
	g.shield_surfing = false
	g.touch_move = Vector2.ZERO

	# Ending Scorecard Right Button leaves Battle Royale cleanly instead of restarting!
	g.royale.start(g)
	await physics_frame
	g.switch(g.Mode.DOWN)
	await physics_frame
	var ec := vp_w * 0.5
	var end_r_btn := Vector2(ec.x + 132.0, ec.y - 196.0 + 410.0 - 41.0)
	mh.handle_input(_touch_ev(19, end_r_btn, true))
	await physics_frame
	_check(not g.royale.active, "Ending Scorecard right button leaves Battle Royale back to Exploration cleanly")

	# 10. Round 4 Gold Master Polish & Anti-Regression Tests
	g.start()
	await physics_frame
	mh._process(0.15)
	# 10a. Photo Mode entry pill reachable directly from Open World HUD
	var photo_b := _find_btn(mh, "photo")
	_check(not photo_b.is_empty(), "Open World top bar exposes Photo Mode (拍照) touch pill")
	if not photo_b.is_empty():
		mh.handle_input(_touch_ev(20, photo_b.center, true))
		mh.handle_input(_touch_ev(20, photo_b.center, false))
		await physics_frame
		_check(g.photo_mode, "Photo Mode touch pill enters Photo Mode cleanly")
		g.toggle_photo_mode()
		await physics_frame

	# 10b. Open World Airborne Star Bow does NOT get hijacked by melee Plunge & excluded from Auto-Fire
	g.equip(1)
	await physics_frame
	g.altitude += 5.0
	g.grounded = false
	g.gliding = false
	g.vertical = -1.0
	mh._process(0.15)
	var bow_fire := _find_btn(mh, "fire")
	_check(String(bow_fire.get("label", "")) != "下落斩", "Airborne Star Bow keeps Fire label instead of Plunge Strike")
	mh.handle_input(_touch_ev(21, bow_fire.center, true))
	mh.handle_input(_touch_ev(21, bow_fire.center, false))
	_check(not g.plunging, "Tapping Fire mid-air with Star Bow does NOT hijack into Plunge Attack")
	mh.assist.fire_mode = _AimAssist.FireMode.AUTO_FIRE
	_check(not mh.assist.should_auto_fire(g), "Smart Auto-Fire excludes charge-release Star Bow (slot 1)")
	mh.assist.fire_mode = _AimAssist.FireMode.STANDARD
	g.relocate(g.world.START)
	await physics_frame

	# 10c. Settings drawer Android Back (KEY_ESCAPE) close, anti-clickthrough emulation guard & [mobile] ConfigFile schema validation
	var tmp_cfg := ConfigFile.new()
	var tmp_path := "user://skywake_mobile_schema_test.cfg"
	tmp_cfg.set_value("options", "performance", true)
	tmp_cfg.set_value("mobile", "sens_mul", 1.25)
	tmp_cfg.set_value("mobile", "fire_mode", 1)
	tmp_cfg.set_value("mobile", "aim_assist", true)
	tmp_cfg.set_value("mobile", "sound_radar", true)
	tmp_cfg.set_value("mobile", "gyro_mode", 0)
	tmp_cfg.set_value("mobile", "quick_scope", true)
	tmp_cfg.set_value("mobile", "haptics", true)
	tmp_cfg.set_value("mobile", "btn_scale_idx", 1)
	tmp_cfg.set_value("mobile", "btn_alpha_idx", 1)
	tmp_cfg.set_value("mobile", "layout_preset", 2)
	tmp_cfg.set_value("mobile", "custom_layout", "{\"fire\":[-0.05,-0.04]}")
	tmp_cfg.set_value("mobile", "fps_cap_idx", 2)
	tmp_cfg.set_value("mobile", "render_scale_idx", 3)
	g.Progress.save_config(tmp_cfg, tmp_path)
	var reload_cfg := ConfigFile.new()
	var load_err: Error = g.Progress.load_config(reload_cfg, tmp_path, {
		"options": ["reduced_motion","muted","performance","sensitivity","runner","outfit","finish","difficulty","team_size","bgm_volume","sfx_volume"],
		"mobile": ["sens_mul","fire_mode","aim_assist","sound_radar","gyro_mode","quick_scope","haptics","btn_scale_idx","btn_alpha_idx","layout_preset","custom_layout","fps_cap_idx","render_scale_idx"],
	})
	_check(load_err == OK, "Mobile [mobile] section passes Progress.load_config schema validation cleanly")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(tmp_path))
	mh.overlays.settings_open = true
	var esc_ev := InputEventKey.new()
	esc_ev.physical_keycode = KEY_ESCAPE; esc_ev.keycode = KEY_ESCAPE; esc_ev.pressed = true
	_check(mh.handle_input(esc_ev) and not mh.overlays.settings_open, "KEY_ESCAPE / Android Back closes Touch Settings Drawer cleanly")
	var post_emu := InputEventMouseButton.new()
	post_emu.button_index = MOUSE_BUTTON_LEFT; post_emu.pressed = true; post_emu.device = InputEvent.DEVICE_ID_EMULATION
	_check(mh.handle_input(post_emu), "Residual emulated mouse click is swallowed immediately after closing Touch Settings Drawer")

	# 10d. Weapon Wheel multi-touch isolation & >230px outer drag commit
	var wn_wh2 := _find_btn(mh, "w_next")
	mh.handle_input(_touch_ev(22, wn_wh2.center, true))
	for _wt2 in 16:
		mh._process(0.02)
	_check(bool(g.wheel_open), "Weapon Wheel opens for multi-touch safety test")
	mh.handle_input(_touch_ev(23, Vector2(120.0, 120.0), true))
	mh.handle_input(_touch_ev(23, Vector2(120.0, 120.0), false))
	_check(bool(g.wheel_open), "Secondary finger touch/release does NOT prematurely cancel Weapon Wheel")
	var far_pick := vp_w * 0.5 + Vector2(300.0, 0.0) # >230px outer drag must STILL commit!
	mh.handle_input(_drag_ev(22, far_pick, Vector2(100.0, 0.0)))
	mh.handle_input(_touch_ev(22, far_pick, false))
	_check(not bool(g.wheel_open) and g.hero.selected == 2, "Dragging Weapon Wheel beyond 230px still equips selected sector")

	# 10e. Vehicle brake -> reverse releases handbrake cleanly below 1.5 m/s
	g.call_car()
	await physics_frame
	g.relocate(g.car.flat() + Vector2(1.4, 0.0))
	await physics_frame
	g.interact()
	await physics_frame
	mh._process(0.15)
	if g.driving:
		g.car.speed = 18.0
		var brk_b := _find_btn(mh, "brake")
		mh.handle_input(_touch_ev(24, brk_b.center, true))
		_check(g.keys.has(KEY_SPACE), "High-speed mobile Brake engages handbrake initially")
		g.car.speed = 0.4
		mh._process(0.02)
		_check(not g.keys.has(KEY_SPACE) and g.touch_throttle < -0.5, "Mobile Brake auto-releases handbrake below 1.5 m/s for seamless reversing")
		mh.handle_input(_touch_ev(24, brk_b.center, false))
		g.car.speed = 0.0
		g.interact()
		await physics_frame

	# 10f. BR cooked grenade via touch + AWP-only quick-scope check
	g.royale.start(g)
	await physics_frame
	g.royale.dropping = false
	g.grounded = true
	g.royale.inv.active_slot = 1
	g.royale.inv.primary_1 = {"id": "m4a1", "mag": 30, "optic": "x8", "muzzle": "none", "ext_mag": false}
	_check(not mh.assist.is_sniper_weapon(g), "BR AR with 8x optic does NOT hijack into sniper release-to-fire")
	g.royale.inv.primary_1 = {"id": "awp", "mag": 5, "optic": "x8", "muzzle": "none", "ext_mag": false}
	_check(mh.assist.is_sniper_weapon(g), "BR AWP sniper DOES activate quick-scope release-to-fire")
	g.royale.inv.bombs["he"] = 2
	g.royale.inv.active_bomb = "he"
	mh._process(0.15)
	var br_n_b := _find_btn(mh, "br_nade")
	mh.handle_input(_touch_ev(25, br_n_b.center, true))
	_check(bool(g.royale.cook_active), "Pressing BR Throw button starts grenade cook preview")
	mh.handle_input(_touch_ev(25, br_n_b.center, false))
	_check(not bool(g.royale.cook_active), "Releasing BR Throw button throws cooked grenade cleanly")
	# 10f-2. Kernel improvements: BR E-key boards car at 6.5m (previously missed >4.8m) & BR melee triggers single-counted player_hit feedback
	g.relocate(g.world.START)
	await physics_frame
	g.royale.car_wrecked = false
	g.car.visible = true
	g.car.park(g.world, g.pos + Vector2(6.5, 0.0), 0.0)
	await physics_frame
	var e_br_ev := InputEventKey.new()
	e_br_ev.physical_keycode = KEY_E; e_br_ev.keycode = KEY_E; e_br_ev.pressed = true
	SkywakeInputRouter.handle_input(g, e_br_ev)
	await physics_frame
	_check(g.driving and int(g.lean_dir) == 0, "BR KEY_E boards nearby car at 6.5m instead of falling back to lean")
	if g.driving:
		g.car.speed = 0.0
		g.interact()
		await physics_frame
	var br_foe = g.duel.spawn(-1, 0, g.pos + Vector2(0.0, -1.8))
	await physics_frame
	if is_instance_valid(br_foe):
		br_foe.visible = true
		br_foe.hp = 200.0; br_foe.max_hp = 200.0
		br_foe.set_meta("br_shield", 0.0)
		g.yaw = 0.0
		g.royale.damage_dealt = 0.0
		g.duel.streak = 0
		g.royale.inv.active_slot = 4
		g.royale.fire_cd = 0.0
		g.royale.on_fire_input(true)
		await physics_frame
		g.royale.on_fire_input(false)
		_check(g.duel.streak >= 1 and g.royale.damage_dealt > 0.0 and g.royale.damage_dealt < 95.0, "BR melee triggers player_hit streak & single-counted damage_dealt (dmg=%.1f streak=%d)" % [g.royale.damage_dealt, g.duel.streak])
		g.duel.foes.erase(br_foe)
		br_foe.queue_free()
	g.royale.leave()
	await physics_frame

	# 10g. CS 5v5 Warmup DM (no C4, buy anywhere), Molotov "molo" touch cycle & silent reset_touches()
	g.cs_mode.match_format = 2
	g.cs_mode.start(g, CoreDefusalRules.Team.T, -1, "de_dust2")
	await physics_frame
	await physics_frame
	_check(not g.cs_mode.player_has_c4, "CS Warmup DM never spawns C4 on player")
	_check(g.cs_mode._in_buy_zone(), "CS Warmup DM allows buying anywhere on map")
	_check(g.cs_mode.viewmodel != null and g.cs_mode.viewmodel.finish_applier.is_valid(), "CSViewmodel receives finish_applier Callable cleanly without cross-system import")
	g.cs_mode.player_wallet["he"] = 0; g.cs_mode.player_wallet["flash"] = 0; g.cs_mode.player_wallet["smoke"] = 0; g.cs_mode.player_wallet["molo"] = 1
	mh._cycle_cs_grenade()
	_check(g.cs_mode.active_slot == 7, "CS touch grenade cycle selects Molotov via wallet key 'molo'")
	g.cs_mode._nade_primed = true
	g.cs_mode.scoped_level = 1
	var molo_before: int = int(g.cs_mode.player_wallet.get("molo", 0))
	mh.reset_touches()
	_check(not g.cs_mode._nade_primed and g.cs_mode.scoped_level == 0 and int(g.cs_mode.player_wallet.get("molo", 0)) == molo_before, "Silent reset_touches() unscopes & cancels primed grenade WITHOUT throwing it")
	g.cs_mode.match_format = 0
	g.cs_mode.leave()
	await physics_frame

	# 11. v1.0.6 Commercial Leap Tests (Claw Presets, Drag Layout Editor, FPS/Scale, Warmup Mask, Acoustics & CS Weapon Inspect)
	# 11a. 2/3/4-Finger Claw Presets in Open World Ranged
	g.start()
	await physics_frame
	g.equip(3)
	await physics_frame
	mh.overlays.layout_preset = 0
	mh.overlays.custom_offsets.clear()
	mh._rebuild_layout()
	var fl_2f := _find_btn(mh, "fire_l")
	var alt_2f := _find_btn(mh, "alt")
	mh.overlays.layout_preset = 1
	mh._rebuild_layout()
	var fl_3f := _find_btn(mh, "fire_l")
	_check(not fl_2f.is_empty() and not fl_3f.is_empty() and (fl_3f.center as Vector2).y < (fl_2f.center as Vector2).y - 120.0, "3-Finger Claw preset moves left fire button into upper-left claw pocket")
	mh.overlays.layout_preset = 2
	mh._rebuild_layout()
	var alt_4f := _find_btn(mh, "alt")
	var jmp_4f := _find_btn(mh, "jump")
	_check((alt_4f.center as Vector2).y < (alt_2f.center as Vector2).y - 120.0 and (jmp_4f.center as Vector2).y < vp_w.y * 0.38, "4-Finger Claw preset moves ADS & Jump into upper-right claw pocket (alt_y=%.1f jmp_y=%.1f vp_h=%.1f)" % [(alt_4f.center as Vector2).y, (jmp_4f.center as Vector2).y, vp_w.y])

	# 11b. Live Drag Layout Editor & JSON persistence round-trip
	mh.overlays.layout_preset = 0
	mh.overlays.custom_offsets.clear()
	mh.overlays.settings_open = true
	mh.overlays.rebuild_drawer_rects(vp_w, mh._ui_scale())
	var ed_btn_pos := Vector2.ZERO
	for dr in mh.overlays._drawer_rects:
		if String(dr.action) == "edit_layout":
			ed_btn_pos = (dr.rect as Rect2).get_center()
	mh.handle_input(_touch_ev(30, ed_btn_pos, true))
	_check(mh.overlays.edit_layout_open and not mh.overlays.settings_open, "Tapping Custom Layout in Settings Drawer opens Blueprint Drag Editor")
	var fire_before := _find_btn(mh, "fire")
	var f0_ed: Vector2 = fire_before.center
	mh.handle_input(_touch_ev(31, f0_ed, true))
	mh.handle_input(_drag_ev(31, f0_ed + Vector2(-110.0, -70.0), Vector2(-110.0, -70.0)))
	mh.handle_input(_touch_ev(31, f0_ed + Vector2(-110.0, -70.0), false))
	var fire_after := _find_btn(mh, "fire")
	_check(mh.overlays.custom_offsets.has("fire") and (fire_after.center as Vector2).x < f0_ed.x - 60.0, "Dragging Fire button in Layout Editor persists custom offset and shifts button live")
	var save_tb := Vector2.ZERO
	for tb in mh.overlays._edit_toolbar_rects:
		if String(tb.action) == "ed_save":
			save_tb = (tb.rect as Rect2).get_center()
	mh.handle_input(_touch_ev(32, save_tb, true))
	_check(not mh.overlays.edit_layout_open and not String(g.preferences.get_value("mobile", "custom_layout", "")).is_empty(), "Saving Layout Editor closes editor and serializes custom_layout JSON to preferences")
	var fresh_ov: RefCounted = mh.TouchOverlays.new()
	fresh_ov.load_prefs(g, mh.assist)
	_check(fresh_ov.custom_offsets.has("fire"), "Reloading saved preferences restores custom_offsets from JSON cleanly")
	mh.overlays.custom_offsets.clear()
	mh.overlays.save_prefs(g, mh.assist)

	# 11c. Explicit FPS Cap & Render Scale Controls
	mh.overlays.fps_cap_idx = 1
	mh.overlays.res_scale_idx = 0
	mh.overlays.settings_open = true
	mh.overlays.rebuild_drawer_rects(vp_w, mh._ui_scale())
	var fps_pos := Vector2.ZERO
	var res_pos := Vector2.ZERO
	for dr2 in mh.overlays._drawer_rects:
		if String(dr2.action) == "fps_cap": fps_pos = (dr2.rect as Rect2).get_center()
		elif String(dr2.action) == "res_scale": res_pos = (dr2.rect as Rect2).get_center()
	mh.handle_input(_touch_ev(33, fps_pos, true))
	mh.handle_input(_touch_ev(34, res_pos, true))
	_check(mh.overlays.fps_cap_idx == 2 and g.fps_cap_idx == 2 and Engine.max_fps == 90, "FPS Cap toggle applies 90 FPS cap to Engine.max_fps cleanly")
	_check(mh.overlays.res_scale_idx == 1 and g.render_scale_idx == 0, "Render Scale toggle cycles to 65% (idx 0) cleanly")
	mh.overlays.settings_open = false
	mh.overlays.fps_cap_idx = 1; mh.overlays.res_scale_idx = 0
	mh.overlays.save_prefs(g, mh.assist)

	# 11d. Animated Loading / Shader Pre-Warm Mask
	mh.trigger_warmup("测试着色器预热...")
	_check(mh.overlays.warmup_t > 0.0 and not mh.wants_gameplay_controls(), "Warmup mask blocks gameplay controls while active")
	_check(mh.handle_input(_touch_ev(35, Vector2(400.0, 400.0), true)), "Warmup mask swallows stray touches cleanly")
	for _wu in 24:
		mh._process(0.05)
	_check(mh.overlays.warmup_t <= 0.0 and mh.wants_gameplay_controls(), "Warmup mask fades out after rendered frames and restores gameplay controls")

	# 11e. Dynamic Acoustics + CS 5v5 First-Person Weapon Inspect (KEY_F + mobile pill)
	_check(g.sound.sounds.has("cs_inspect_foley"), "Sound bank synthesizes cs_inspect_foley clip cleanly")
	g.cs_mode.start(g, CoreDefusalRules.Team.CT, -1, "de_dust2")
	await physics_frame
	await physics_frame
	_check(bool(g.sound._cs_acoustic), "CS 5v5 match enables tactical courtyard reverb acoustics")
	mh._process(0.15)
	var insp_b := _find_btn(mh, "cs_inspect")
	_check(not insp_b.is_empty(), "CS 5v5 mobile HUD exposes Weapon Inspect (检视) pill while alive")
	if not insp_b.is_empty():
		mh.handle_input(_touch_ev(36, insp_b.center, true))
		mh.handle_input(_touch_ev(36, insp_b.center, false))
		_check(g.cs_mode.viewmodel.is_inspecting(), "Tapping CS mobile Inspect pill activates first-person weapon inspect animation")
		g.cs_mode.viewmodel.kick(1.0, false)
		_check(not g.cs_mode.viewmodel.is_inspecting(), "Firing shot immediately auto-cancels CS weapon inspect animation")
	var f_key := InputEventKey.new()
	f_key.physical_keycode = KEY_F; f_key.keycode = KEY_F; f_key.pressed = true
	CSInput.handle_input(g.cs_mode, f_key)
	_check(g.cs_mode.viewmodel.is_inspecting(), "Pressing KEY_F activates CS first-person weapon inspect animation")
	g.cs_mode.viewmodel.step(0.016, 0.0, true, 0.25, 0)
	_check(not g.cs_mode.viewmodel.is_inspecting(), "Reloading auto-cancels CS weapon inspect animation")
	g.cs_mode.leave()
	await physics_frame
	_check(not bool(g.sound._cs_acoustic), "Leaving CS 5v5 cleanly restores open-world acoustic reverb defaults")

	print("MobileTouch Test Summary: %d failures" % _fails.size())
	g.queue_free()
	quit(0 if _fails.is_empty() else 1)
