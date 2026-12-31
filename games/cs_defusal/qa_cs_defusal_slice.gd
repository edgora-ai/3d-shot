extends SceneTree
## Layer 3 Live CS 5v5 Tactical Defusal QA Harness (games/skywake/qa_cs_defusal_slice.gd)
## Captures 6 deterministic 1280x720 views of de_skyport (Buy Menu, FP AK-47, AWP Optical Scope,
## B-Site Planted C4 + Defuse Prompt, 3P 6-DOF Rifle Bots + Volumetric Smoke, and Sunlit Aerial).

const Scene = preload("res://main.tscn")

var _out_dir := "/tmp/cs_defusal_slice"
var _g: Node
var _qa_cam: Camera3D


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	for i in args.size():
		if args[i] == "--out" and i + 1 < args.size():
			_out_dir = args[i + 1]
	_run.call_deferred()


func _step(frames: int) -> void:
	for _i in frames:
		await physics_frame


func _capture_fp(filename: String, label: String) -> void:
	if _g and _g.cs_mode and is_instance_valid(_g.cs_mode.fp_cam):
		_g.cs_mode.fp_cam.current = true
	if _g and _g.hud:
		_g.hud.visible = true
		_g.hud.queue_redraw()
	for _rf in 5:
		await process_frame
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	if img:
		img.save_png(_out_dir.path_join(filename))
	var draws := RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
	print("CS_SLICE SHOT [%s] -> %s | draws=%d" % [label, filename, draws])


func _capture_cam(filename: String, label: String, eye: Vector3, look: Vector3, fov := 44.0, hide_hud := true) -> void:
	if _g:
		_g.set_physics_process(false)
		if _g.hud: _g.hud.visible = not hide_hud
	_qa_cam.fov = fov
	_qa_cam.current = true
	_qa_cam.look_at_from_position(eye, look, Vector3.UP)
	_qa_cam.reset_physics_interpolation()
	for _rf in 6:
		await process_frame
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	if img:
		img.save_png(_out_dir.path_join(filename))
	var draws := RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
	print("CS_SLICE SHOT [%s] -> %s | draws=%d" % [label, filename, draws])
	if _g:
		if _g.hud: _g.hud.visible = true
		if _g.cs_mode and is_instance_valid(_g.cs_mode.fp_cam):
			_g.cs_mode.fp_cam.current = true
		_g.set_physics_process(true)


func _run() -> void:
	seed(20260401)
	DirAccess.make_dir_recursive_absolute(_out_dir)
	AudioServer.set_bus_mute(0, true)

	_g = Scene.instantiate()
	_g.headless_test = true
	_g.progress.path = "user://cs-slice-%d.cfg" % OS.get_process_id()
	root.add_child(_g)
	if _g.fx: _g.fx.rng.seed = 20260401
	_g.set_process_input(false)
	_g.set_process_unhandled_input(false)
	current_scene = _g
	_qa_cam = Camera3D.new()
	_qa_cam.far = 650.0
	root.add_child(_qa_cam)
	await _step(8)

	_g.cs_mode.start(_g, CoreDefusalRules.Team.CT, 4242)
	if _g.world and _g.world.sky_mat:
		_g.world.sky_mat.set_shader_parameter("qa_time_override", 12.0)
	var cs: CSDefusal = _g.cs_mode
	cs.staging_ceasefire = true
	var origin: Vector3 = cs.map_data.origin
	await _step(4)

	# Equip ALL 9 tactical operatives with full rifles (M4A1-S / AK-47) so every bot displays 6-DOF rifle grips!
	for bi in cs.bots.size():
		var bot: Dictionary = cs.bots[bi]
		CSBotAI.equip_bot_weapon(bot, "m4a1" if bool(bot.is_ct) else "ak47")
		bot.alive = true
		bot.hp = 100.0
		if is_instance_valid(bot.node): (bot.node as Node3D).visible = true

	# ── Shot 1: Freeze-Buy Menu in CT Spawn with $5400 Available Budget (All Rifles/AWP/Gear Affordable!) ──
	cs.player_wallet["money"] = 5400
	cs.player_wallet["armor"] = 100.0
	cs.player_wallet["helmet"] = true
	cs.round_banner_t = 0.0
	cs.buy_menu_open = true
	cs.player_yaw = PI * 0.92
	cs.player_pitch = -0.04
	cs.viewmodel._equip_t = 0.0
	cs._sync_camera_transform(0.016)
	await _step(2)
	await _capture_fp("01_cs_buy_menu_freeze.png", "CS Buy Menu Freeze ($5400)")
	cs.buy_menu_open = false

	# ── Shot 2: True FP AK-47 + Sculpted Gloved Hands at Sunlit Bombsite A + Scoreboard + Kill Feed ──
	cs.rules.skip_freeze()
	cs.player_alive = true
	cs.player_hp = 100.0
	cs.player_wallet["money"] = 8000
	cs.player_wallet["primary"] = "ak47"
	cs.ammo_mag["ak47"] = 30; cs.ammo_reserve["ak47"] = 90
	cs.buy("smoke"); cs.buy("flash"); cs.buy("he")
	cs.select_slot(1, false)
	cs.round_banner_t = 0.0
	cs.player_local_xz = Vector2(24.0, -5.5)
	cs.player_yaw = 0.14
	cs.player_pitch = -0.05
	if cs.bots.size() >= 7:
		var ct1: Dictionary = cs.bots[0]
		ct1.local_xz = Vector2(31.0, -17.5); ct1.yaw = 0.55
		(ct1.node as Node3D).position = origin + Vector3(31.0, 0.0, -17.5); (ct1.node as Node3D).rotation.y = 0.55
		var t1: Dictionary = cs.bots[4]
		t1.local_xz = Vector2(22.5, -16.2); t1.yaw = PI + 0.18
		(t1.node as Node3D).position = origin + Vector3(22.5, 0.0, -16.2); (t1.node as Node3D).rotation.y = PI + 0.18
		var t2: Dictionary = cs.bots[5]
		t2.local_xz = Vector2(29.8, -13.8); t2.yaw = PI - 0.25
		(t2.node as Node3D).position = origin + Vector3(29.8, 0.0, -13.8); (t2.node as Node3D).rotation.y = PI - 0.25
		CSBotAI.apply_6dof_weapon_pose(ct1)
		CSBotAI.apply_6dof_weapon_pose(t1)
		CSBotAI.apply_6dof_weapon_pose(t2)
	# Mark the 2 killed bots in killfeed as dead so top scoreboard alive pips match killfeed 100%!
	if cs.bots.size() >= 9:
		cs.bots[3].alive = false; cs.bots[3].hp = 0.0
		if is_instance_valid(cs.bots[3].node): (cs.bots[3].node as Node3D).visible = false
		cs.bots[8].alive = false; cs.bots[8].hp = 0.0
		if is_instance_valid(cs.bots[8].node): (cs.bots[8].node as Node3D).visible = false
	cs._push_kill("猎鹰-01", "沙暴-03", "ak47", true, CoreDefusalRules.Team.CT)
	cs._push_kill("赤焰-01", "盾卫-02", "m4a1", false, CoreDefusalRules.Team.T)
	cs.viewmodel._equip_t = 0.0
	cs._sync_camera_transform(0.016)
	await _step(2)
	print("FP_AK47_6DOF_ERR: err_r=%.1fmm err_l=%.1fmm" % [cs.viewmodel.last_err_r * 1000.0, cs.viewmodel.last_err_l * 1000.0])
	await _capture_fp("02_cs_fp_ak_asite.png", "CS FP AK-47 Bombsite A")

	# ── Shot 3: Airtight 16:9 AWP Optical Scope Aiming Down Mid Oak/Iron Double Doors! ──
	cs.player_wallet["money"] = 6000
	var awp_buy := cs.buy("awp")
	assert(bool(awp_buy.ok) and cs.active_weapon_id == "awp", "QA Shot 3 must genuinely buy and equip AWP!")
	cs.round_banner_t = 0.0
	cs.player_local_xz = Vector2(0.0, -21.5)
	cs.player_yaw = PI
	cs.player_pitch = -0.02
	if cs.bots.size() >= 7:
		var t_mid: Dictionary = cs.bots[6]
		t_mid.local_xz = Vector2(0.4, 8.5); t_mid.yaw = 0.0
		(t_mid.node as Node3D).position = origin + Vector3(0.4, 0.0, 8.5); (t_mid.node as Node3D).rotation.y = 0.0
		CSBotAI.apply_6dof_weapon_pose(t_mid)
	cs.toggle_scope()
	cs._sync_camera_transform(0.016)
	await _step(2)
	await _capture_fp("03_cs_awp_mid_scope.png", "CS AWP Mid Scope")
	cs.scoped_level = 0
	cs.fp_cam.fov = 74.0

	# ── Shot 4: Bombsite B Armed C4 + Flush 14mm Ruby LED + Defuse Prompt + Gloved USP-T Grip ──
	cs.select_slot(2)
	var c4_world := origin + Vector3(-24.6, 0.0, -16.8)
	cs.rules.step_plant(3.5, true, "B", c4_world)
	cs.on_c4_planted("B", c4_world, "赤焰-01")
	cs.round_banner_t = 0.0
	cs.player_wallet["defuse_kit"] = true
	cs.player_local_xz = Vector2(-23.5, -15.1) # 2.0m from planted C4 -> guarantees defuse prompt!
	cs.player_yaw = 0.54
	cs.player_pitch = -0.44
	cs.viewmodel._equip_t = 0.0
	cs._sync_camera_transform(0.016)
	await _step(2)
	print("FP_USPT_6DOF_ERR: err_r=%.1fmm err_l=%.1fmm" % [cs.viewmodel.last_err_r * 1000.0, cs.viewmodel.last_err_l * 1000.0])
	await _capture_fp("04_cs_b_site_c4_planted.png", "CS B-Site Planted C4")

	# ── Shot 5: Unobstructed 3P Close-Up of CT vs T 6-DOF Rifle Bots + Live Muzzle Flash + Volumetric Smoke! ──
	var smoke_w := origin + Vector3(24.5, 0.0, -24.5)
	var sm_vis := CSFXHelper.spawn_smoke_volume(cs.prop_root, smoke_w)
	cs.smoke_clouds.append({"pos": smoke_w, "radius": 4.4, "life": 14.0, "age": 2.0, "node": sm_vis})
	if cs.bots.size() >= 6:
		var b_ct: Dictionary = cs.bots[0]
		var b_t: Dictionary = cs.bots[4]
		b_ct.alive = true; b_ct.hp = 100.0; (b_ct.node as Node3D).visible = true
		b_t.alive = true; b_t.hp = 100.0; (b_t.node as Node3D).visible = true
		b_ct.local_xz = Vector2(22.4, -14.8); b_ct.yaw = -PI * 0.48
		b_t.local_xz = Vector2(27.0, -14.8); b_t.yaw = PI * 0.48
		(b_ct.node as Node3D).position = origin + Vector3(22.4, 0.0, -14.8); (b_ct.node as Node3D).rotation.y = -PI * 0.48
		(b_t.node as Node3D).position = origin + Vector3(27.0, 0.0, -14.8); (b_t.node as Node3D).rotation.y = PI * 0.48
		CSBotAI.apply_6dof_weapon_pose(b_ct)
		CSBotAI.apply_6dof_weapon_pose(b_t)
		# Trigger REAL live gameplay bot fire (spawns live CSFXHelper star-spike muzzle flash + ballistic tracer — ZERO QA-only VFX!)
		var sm_t: Node3D = b_t.w_info.sock_m
		var m_from := sm_t.global_position if is_instance_valid(sm_t) else (origin + Vector3(26.2, 1.32, -14.8))
		var target_pt := Vector3((b_ct.node as Node3D).global_position.x, m_from.y, m_from.z)
		cs.staging_ceasefire = false
		cs.fire_bot_shot(b_t, origin + Vector3(27.0, 1.56, -14.8), target_pt, {"is_player": false, "bot_ref": b_ct})
		cs.staging_ceasefire = true
		b_ct.alive = true; b_ct.hp = 100.0; (b_ct.node as Node3D).visible = true
	var mid_clash := origin + Vector3(24.7, 0.96, -14.8)
	await _capture_cam(
		"05_cs_smoke_firefight_3p.png",
		"CS 6-DOF Rifle Bots & Volumetric Smoke",
		mid_clash + Vector3(0.35, 0.70, 5.35),
		mid_clash,
		46.0,
		true
	)

	# ── Shot 6: Sunlit Mediterranean Coastal Fortress Aerial Overview of de_skyport ──
	await _capture_cam(
		"06_cs_de_skyport_aerial.png",
		"de_skyport 3-Lane Aerial",
		origin + Vector3(0.0, 62.0, 56.0),
		origin + Vector3(0.0, 0.0, -6.0),
		52.0,
		true
	)

	print("CS_SLICE DONE: out=%s" % _out_dir)
	if is_instance_valid(_qa_cam):
		_qa_cam.current = false
		_qa_cam.queue_free()
		_qa_cam = null
	if is_instance_valid(_g):
		_g.set_physics_process(false)
		if _g.hud: _g.hud.visible = false
		if _g.cs_mode and _g.cs_mode.active:
			_g.cs_mode.cleanup_match()
		current_scene = null
		_g.queue_free()
		_g = null
	for _ef in 3:
		await process_frame
	await RenderingServer.frame_post_draw
	quit(0)
