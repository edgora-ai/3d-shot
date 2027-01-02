class_name DressUpPlayController
extends RefCounted

## Handles Wardrobe/Playground simulation ticks, pinhole-verified 3D cameras, and mobile perf governor.

const GRAVITY := 24.5
const RUN_SPEED := 6.6
const SPRINT_SPEED := 10.2
const TRAMPOLINE_SPEED := 15.8

var _perf_gov := PlatformMobilePerfGovernor.new()
var _step_acc := 0.0
var _sparkle_acc := 0.0


func reset_perf(is_mobile_hw: bool) -> void:
	_perf_gov.reset(is_mobile_hw)


func tick_perf(dt: float, game: DressUpMain) -> void:
	if game == null or game.headless_test:
		return
	var is_mob := OS.has_feature("mobile") and not game._warmup.is_active()
	_perf_gov.tick(dt, game.get_viewport(), is_mob, 60)


func step_wardrobe(game: DressUpMain, dt: float) -> void:
	if game.avatar == null:
		return
	game.avatar.position = Vector3(0.0, DressUpWorld.STAGE_TOP_Y, 0.0)
	game.avatar.rotation.y = game.preview_yaw
	game.avatar.animate(dt, 0.0, true, 0.0, true, 0.0)
	if game._drop_shadow != null:
		game._drop_shadow.visible = true
		game._drop_shadow.position = Vector3(0.0, DressUpWorld.STAGE_TOP_Y + 0.014, 0.0)
		game._drop_shadow.scale = Vector3(0.84, 1.0, 0.84)
		var w_sm := game._drop_shadow.material_override as StandardMaterial3D
		if w_sm != null:
			w_sm.albedo_color.a = 0.72
	snap_wardrobe_camera(game, dt)


func snap_wardrobe_camera(game: DressUpMain, dt: float) -> void:
	if game.camera == null or game.avatar == null:
		return
	var focus_head := (game.wardrobe_closeup_mode == 1) or (game.wardrobe_closeup_mode == -1 and game.ui != null and game.ui.active_tab in [2, 4])
	var is_port := game.ui != null and game.ui.is_portrait()
	var tgt_fov := ((35.0 if focus_head else 41.0) if is_port else (34.0 if focus_head else 39.0)) * game.wardrobe_zoom
	# Portrait places panel in bottom 44.5% -> shift look_at down so boots + Bunny fit center of top 55.5%!
	var tgt_y := (0.98 if focus_head else -0.06) if is_port else (1.38 if focus_head else 0.90)
	var dist := ((2.42 if focus_head else 5.48) if is_port else (2.15 if focus_head else 3.55)) * game.wardrobe_zoom
	var side_shift := 0.0 if is_port else (-0.34 if focus_head else -0.62)
	var goal_pos := game.avatar.position + Vector3(side_shift, tgt_y + (0.04 if focus_head else 0.22), dist)
	var look_at := game.avatar.position + Vector3(side_shift, tgt_y, 0.0)
	if dt <= 0.0:
		game.camera.fov = tgt_fov
		game.camera.look_at_from_position(goal_pos, look_at, Vector3.UP)
	else:
		var k := 1.0 - exp(-dt * 7.5)
		game.camera.fov = lerpf(game.camera.fov, tgt_fov, k)
		game.camera.position = game.camera.position.lerp(goal_pos, k)
		var cur_basis := game.camera.basis
		var want_basis := Basis.looking_at((look_at - game.camera.position).normalized(), Vector3.UP)
		game.camera.basis = cur_basis.slerp(want_basis, k).orthonormalized()


func input_wish_xz(game: DressUpMain) -> Vector2:
	if game.rhythm != null and game.rhythm.active:
		return Vector2.ZERO
	var ix := float(game._keys.has(KEY_D) or game._keys.has(KEY_RIGHT)) - float(game._keys.has(KEY_A) or game._keys.has(KEY_LEFT))
	var iz := float(game._keys.has(KEY_S) or game._keys.has(KEY_DOWN)) - float(game._keys.has(KEY_W) or game._keys.has(KEY_UP))
	var v := Vector2(ix, iz)
	if v.length_squared() >= 0.001:
		game._has_tap_target = false
		return v.normalized().rotated(-game.cam_yaw)
	if game.joy_vec.length_squared() >= 0.02:
		game._has_tap_target = false
		var jcl := game.joy_vec.normalized() if game.joy_vec.length() > 1.0 else game.joy_vec
		return jcl.rotated(-game.cam_yaw)
	if game._has_tap_target:
		var delta := game._tap_target_xz - game.pos_xz
		if delta.length() < 0.42:
			game._has_tap_target = false
			return Vector2.ZERO
		return delta.normalized()
	return Vector2.ZERO


func step_playground(game: DressUpMain, dt: float) -> void:
	var wish := input_wish_xz(game)
	var sprinting := bool(game._keys.has(KEY_SHIFT))
	var top_spd := SPRINT_SPEED if sprinting else RUN_SPEED
	if game.toys != null and game.toys.rainbow_trail_t > 0.0:
		top_spd += 1.6
	var resp := 28.0 if game.grounded else 14.0
	game.vel_xz = game.vel_xz.move_toward(wish * top_spd, resp * dt)

	var next_xz := game.pos_xz + game.vel_xz * dt
	if next_xz.length() > DressUpWorld.PLAY_BOUNDS_R:
		next_xz = next_xz.normalized() * DressUpWorld.PLAY_BOUNDS_R
	if game.world != null:
		for obs in game.world.obstacles:
			if game.alt_y >= float(obs.get("top_y", 99.0)) - 0.15:
				continue
			var o_xz: Vector2 = obs["xz"]
			var min_d := float(obs["r"]) + 0.42
			var delta := next_xz - o_xz
			if delta.length_squared() < min_d * min_d:
				var d_len := delta.length()
				var nrm := delta / d_len if d_len > 1e-4 else Vector2(1.0, 0.0)
				next_xz = o_xz + nrm * min_d
	game.pos_xz = next_xz
	if game._has_tap_target:
		var now_d := game.pos_xz.distance_to(game._tap_target_xz)
		if now_d < game._tap_prev_dist - 0.015:
			game._tap_prev_dist = now_d
			game._tap_stall_t = 0.0
		else:
			game._tap_stall_t += dt
			if game._tap_stall_t >= 0.55:
				game._has_tap_target = false
				game._tap_stall_t = 0.0

	var floor_y := game.world.floor_height_at(game.pos_xz, game.alt_y) if game.world != null else 0.0
	var was_grounded := game.grounded
	game.coyote_t = 0.14 if game.grounded else maxf(0.0, game.coyote_t - dt)
	game.jump_buf_t = maxf(0.0, game.jump_buf_t - dt)
	game._try_consume_jump()

	game.vel_y = maxf(-36.0, game.vel_y - GRAVITY * dt)
	game.alt_y += game.vel_y * dt

	if game.alt_y <= floor_y + 0.02 and game.vel_y <= 0.0:
		game.alt_y = floor_y
		game.vel_y = 0.0
		game.grounded = true
		game.air_jumps_left = 1
		if not was_grounded and game.mode_ctrl != null:
			game.mode_ctrl.dispatch("land")
	else:
		game.grounded = false

	if game.world != null and game.vel_y <= 2.0:
		for tr in game.world.trampolines:
			var tc: Vector3 = tr["center"]
			if game.pos_xz.distance_to(Vector2(tc.x, tc.z)) <= 1.20 and absf(game.alt_y - tc.y) < 0.55:
				game.vel_y = TRAMPOLINE_SPEED
				game.grounded = false
				game.air_jumps_left = 1
				tr["squish"] = 1.0
				game.world.spawn_sparkles(tc + Vector3.UP * 0.2, "ffe278", 18)
				game._haptic(18)
				if game.audio != null: game.audio.play("du_boing")
				game.ui.show_toast("花朵弹跳垫！飞高高啦！", DressUpUI.COL_GOLD, 1.8)
				break

	if game.world != null:
		var hero_center := Vector3(game.pos_xz.x, game.alt_y + 0.9, game.pos_xz.y)
		for s in game.world.stars:
			if bool(s["collected"]):
				continue
			if hero_center.distance_to(Vector3(s["pos"])) < 1.35:
				s["collected"] = true
				var sn := s["node"] as Node3D
				if is_instance_valid(sn):
					sn.visible = false
				game.world.spawn_sparkles(Vector3(s["pos"]), "ffe278", 16)
				game.world.trigger_deer_reaction()
				var cnt := game.world.collected_star_count()
				game.catalog.star_bank += 1
				game.persist_progress()
				game._haptic(14)
				if game.audio != null:
					var penta := [1.0, 1.122, 1.26, 1.498, 1.682, 2.0]
					game.audio.play("du_star", -5.0, float(penta[cnt % penta.size()]))
				if cnt >= game.world.stars.size():
					game.ui.show_toast("太棒啦！集齐全部 %d 颗星星糖！✨" % cnt, DressUpUI.COL_GOLD, 3.5)
				else:
					game.ui.show_toast("星星糖 +1  (%d / %d)" % [cnt, game.world.stars.size()], DressUpUI.COL_GOLD, 1.5)
				game.ui.queue_redraw()

	var spd := game.vel_xz.length()
	if game.dancing and spd > 0.45: game.set_dancing(false)
	if game.grounded and game.mode_ctrl != null:
		var st_now := game.mode_ctrl.state()
		if (st_now == "TWIRL" and game.avatar._twirl_t <= 0.01) or (st_now == "POSE" and game.avatar._wave_t <= 0.01):
			game.mode_ctrl.dispatch("move" if spd > 0.25 else "stop")

	if game.world != null:
		for az in [-7.8, -24.5]:
			var ak := str(az)
			if game.pos_xz.distance_to(Vector2(0.0, az)) < 1.9:
				if not bool(game._arch_burst_done.get(ak, false)):
					game._arch_burst_done[ak] = true
					game.world.spawn_sparkles(Vector3(game.pos_xz.x, game.alt_y + 2.1, az), "ffb8dc", 16, 0.85)
					game.world.trigger_deer_reaction()
					if game.audio != null: game.audio.play("du_chime")
					game.show_speech_bubble("🌸 穿过花门啦！", 1.8)
			elif game.pos_xz.distance_to(Vector2(0.0, az)) > 3.5:
				game._arch_burst_done[ak] = false

	var turn_rate := 0.0
	if spd > 0.25:
		var tgt_yaw := atan2(-game.vel_xz.x, -game.vel_xz.y)
		var diff := angle_difference(game.hero_yaw, tgt_yaw)
		game.hero_yaw = lerp_angle(game.hero_yaw, tgt_yaw, 1.0 - exp(-dt * 14.0))
		turn_rate = clampf(diff * 2.0, -1.5, 1.5)
		if game.grounded and game.mode_ctrl != null and game.mode_ctrl.state() == "IDLE":
			game.mode_ctrl.dispatch("move")
		if not game._drag_orbit and not game._joy_active:
			var lat := absf(game.vel_xz.rotated(game.cam_yaw).x) / maxf(spd, 0.1)
			if lat > 0.35:
				game.cam_yaw = lerp_angle(game.cam_yaw, tgt_yaw, dt * 0.65)
	elif game.grounded and game.mode_ctrl != null and game.mode_ctrl.state() == "RUN":
		game.mode_ctrl.dispatch("stop")

	if game._double_spin_t > 0.0:
		game._double_spin_t = maxf(0.0, game._double_spin_t - dt)
		var p := 1.0 - (game._double_spin_t / 0.45)
		game.avatar.rotation.y = game.hero_yaw + smoothstep(0.0, 1.0, p) * TAU
	else:
		game.avatar.rotation.y = game.hero_yaw

	game.avatar.position = Vector3(game.pos_xz.x, game.alt_y, game.pos_xz.y)
	game.avatar.animate(dt, spd, game.grounded, game.vel_y, false, turn_rate)
	if game.rhythm != null and game.rhythm.active:
		game.rhythm.tick(dt, game.avatar, game.toys, game.world, game.audio, game.catalog, game.ui, game)
	_process_toys(game, dt, spd, floor_y, sprinting)
	_step_play_camera(game, dt, floor_y, sprinting)


func _process_toys(game: DressUpMain, dt: float, spd: float, floor_y: float, sprinting: bool) -> void:
	if game.toys != null:
		var toy_ev: Dictionary = game.toys.tick(dt, false, game.avatar.position, game.hero_yaw, game.grounded, game.vel_y)
		if bool(toy_ev.get("bubble_pop", false)):
			game._haptic(10)
			game.ui.show_toast("🫧 啵！戳破彩虹泡泡 ×%d ✨" % game.toys.bubbles_popped, DressUpUI.COL_LILAC, 1.4)
			game.ui.queue_redraw()
		if bool(toy_ev.get("scale_clear", false)):
			game._haptic(18)
			game.catalog.star_bank += 2
			game.persist_progress()
			game.ui.show_toast("🎶 奏响完整七彩音阶！⭐+2！✨", DressUpUI.COL_GOLD, 2.6)
			game.show_speech_bubble("🎹 我会弹一整首歌啦！", 2.4)
			game.ui.queue_redraw()
		if bool(toy_ev.get("gift_open", false)):
			game._haptic(18)
			var rw: Dictionary = game.catalog.unlock_random_reward(game._rng)
			if not rw.is_empty():
				game.ui.show_toast("🎁 礼盒开出新收藏！且获得🌈彩虹加速！", DressUpUI.COL_GOLD, 2.8)
				game.show_speech_bubble("🎁 解锁新珍藏啦！✨", 2.5)
			else:
				game.catalog.star_bank += 3
				game.ui.show_toast("🎁 拆开魔法礼盒！⭐+3 并开启🌈彩虹光环！", DressUpUI.COL_GOLD, 2.5)
				game.show_speech_bubble("🎁 好耶！我有彩虹尾巴啦！", 2.4)
			game.ui.queue_redraw()
		if bool(toy_ev.get("hoop_pass", false)):
			game._haptic(18)
			game.catalog.star_bank += 3
			game.ui.show_toast("🌈 哇！穿过空中彩虹圈！⭐+3！✨", DressUpUI.COL_PINK, 2.4)
			game.show_speech_bubble("🌈 飞过彩虹圈啦！！", 2.2)
			game.ui.queue_redraw()
		if bool(toy_ev.get("party", false)):
			game._haptic(22)
			game.ui.show_toast("🎉 贴纸全集齐！开启星梦彩虹烟花派对！🎆", DressUpUI.COL_GOLD, 3.6)
			game.show_speech_bubble("🎆 太棒啦！你是星梦小公主！", 3.0)
			game.ui.queue_redraw()

	var air_h := maxf(0.0, game.alt_y - floor_y)
	if game._drop_shadow != null:
		game._drop_shadow.visible = true
		var sh_sc := clampf(1.0 - air_h * 0.10, 0.58, 1.04)
		game._drop_shadow.position = Vector3(game.pos_xz.x, floor_y + 0.018, game.pos_xz.y)
		game._drop_shadow.scale = Vector3(sh_sc, 1.0, sh_sc)
		var sm := game._drop_shadow.material_override as StandardMaterial3D
		if sm != null:
			sm.albedo_color.a = clampf(0.95 - air_h * 0.09, 0.48, 0.95)
	if game.grounded and spd > 1.2:
		_step_acc += spd * dt
		if _step_acc >= 1.65:
			_step_acc = 0.0
			if game.audio != null: game.audio.play("du_step", -14.0)
	if sprinting and spd > 5.0 and game.world != null:
		_sparkle_acc += dt
		if _sparkle_acc >= 0.09:
			_sparkle_acc = 0.0
			game.world.spawn_sparkles(game.avatar.position + Vector3.UP * 0.25, "ffb3d9", 2)


func _step_play_camera(game: DressUpMain, dt: float, floor_y: float, sprinting: bool) -> void:
	var r_on := game.rhythm != null and game.rhythm.active
	var r_port := game.ui != null and game.ui.is_portrait()
	var air_h := maxf(0.0, game.alt_y - floor_y)
	var eff_yaw := game.cam_yaw + (sin(game.rhythm.song_t * 0.95) * 0.12 if r_on else 0.0)
	var cam_back := Vector3(sin(eff_yaw) * cos(game.cam_pitch), sin(game.cam_pitch), cos(eff_yaw) * cos(game.cam_pitch))
	# Rhythm Mode focuses near torso midpoint so crown/wand clear top HUD AND boots clear bottom lanes!
	var r_fy := game.avatar.position.y + (0.64 if r_port else 0.74)
	var focus_y := r_fy if r_on else (lerpf(floor_y + 0.85, game.avatar.position.y + 1.05, 0.58) if air_h > 0.25 else (game.avatar.position.y + 1.18))
	var focus := Vector3(game.avatar.position.x, focus_y, game.avatar.position.z)
	var cam_dist := ((5.75 if r_port else 5.85) + sin(game.rhythm.song_t * 1.9) * 0.08) if r_on else (4.6 + clampf(air_h * 0.85, 0.0, 2.2))
	var desired_cam := focus + cam_back * cam_dist
	var ground_floor := (game.world.height_at(desired_cam.x, desired_cam.z) if game.world != null else 0.0) + 0.45
	desired_cam.y = maxf(desired_cam.y, ground_floor)
	game.camera.position = game.camera.position.lerp(desired_cam, 1.0 - exp(-dt * 12.0))
	game.camera.fov = lerpf(game.camera.fov, 52.0 if sprinting else 46.0, 1.0 - exp(-dt * 8.0))
	game.camera.look_at(focus, Vector3.UP)
