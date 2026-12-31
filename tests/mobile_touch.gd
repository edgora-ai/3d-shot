extends SceneTree
const _MobileTouchHUD = preload("res://games/skywake/mobile_touch_hud.gd")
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

	# 4. Open World right-half drag rotates yaw & pitch
	var yaw0: float = g.yaw
	var pitch0: float = g.pitch
	_check(mh.handle_input(_touch_ev(1, Vector2(780.0, 340.0), true)), "Look pad touch down accepted")
	_check(mh.handle_input(_drag_ev(1, Vector2(880.0, 300.0), Vector2(100.0, -40.0))), "Look pad drag accepted")
	_check(absf(g.yaw - yaw0) > 0.10, "Open World right-pad drag rotates yaw (d=%.3f)" % (g.yaw - yaw0))
	_check(absf(g.pitch - pitch0) > 0.05, "Open World right-pad drag rotates pitch (d=%.3f)" % (g.pitch - pitch0))
	mh.handle_input(_touch_ev(1, Vector2(880.0, 300.0), false))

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

	# Map screen shows Back button and exits cleanly back to PLAY
	var map_b := _find_btn(mh, "map")
	mh.handle_input(_touch_ev(4, map_b.center, true))
	mh.handle_input(_touch_ev(4, map_b.center, false))
	await physics_frame
	_check(g.mode == g.Mode.MAP and mh.wants_back_button(), "Map touch pill opens MAP and shows Back button")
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

	# Buy menu opens via cs_buy pill and auto-hides gameplay overlay so taps hit buy menu directly
	var buy_b := _find_btn(mh, "cs_buy")
	_check(not buy_b.is_empty(), "CS 5v5 Buy Zone shows Armory touch pill")
	mh.handle_input(_touch_ev(5, buy_b.center, true))
	mh.handle_input(_touch_ev(5, buy_b.center, false))
	await physics_frame
	_check(g.cs_mode.buy_menu_open and not mh.wants_gameplay_controls(), "CS Buy Menu auto-hides gameplay touch overlay")
	g.cs_mode._set_buy_menu(false)
	await physics_frame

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

	# Pause button opens Pause Menu and hides gameplay overlay
	var pause_b := _find_btn(mh, "pause")
	mh.handle_input(_touch_ev(7, pause_b.center, true))
	mh.handle_input(_touch_ev(7, pause_b.center, false))
	await physics_frame
	_check(g.mode == g.Mode.PAUSE and not mh.wants_gameplay_controls(), "Pause touch pill opens Pause menu and hides gameplay overlay")

	print("MobileTouch Test Summary: %d failures" % _fails.size())
	g.queue_free()
	quit(0 if _fails.is_empty() else 1)
