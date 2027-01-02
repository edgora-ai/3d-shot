extends RefCounted

const Island = preload("res://island.gd")
const CameraRig = preload("res://games/skywake/camera_rig.gd")

static func toggle(g):
	g.photo_mode = not g.photo_mode
	g.keys.clear()
	g.fire = false
	g.aim = false
	g.wheel_open = false
	if g.missions: g.missions.phone_open = false
	if g.photo_mode:
		if not g.driving and not g.boating and is_instance_valid(g.hero):
			g.hero.visible = true
		g.sound.silence()
		g._saved_cam_xf = g.camera.global_transform
		g._saved_cam_fov = g.camera.fov
		# Snapshot world environment & time/weather so Photo Mode never permanently pollutes live gameplay state!
		if g.world:
			g.set_meta("_photo_hour", g.world.hour)
			g.set_meta("_photo_weather", g.world.weather)
			if g.world.env:
				g.set_meta("_photo_env_on", g.world.env.adjustment_enabled)
				g.set_meta("_photo_env_b", g.world.env.adjustment_brightness)
				g.set_meta("_photo_env_c", g.world.env.adjustment_contrast)
				g.set_meta("_photo_env_s", g.world.env.adjustment_saturation)
		g.photo_pos = g.camera.global_position
		var eul: Vector3 = g.camera.global_basis.get_euler()
		g.photo_pitch = clampf(eul.x, -1.35, 1.35)
		g.photo_yaw = eul.y
		g.photo_fov = clampf(g.camera.fov, 24.0, 85.0)
		g.photo_ui = true
		g.photo_flash = 0.0
		apply_filter(g)
		g.sound.play("orb", -12., 1.32)
	else:
		g.photo_filter = 0
		if g.world:
			if g.has_meta("_photo_hour"):
				if g.world.has_method("set_hour"): g.world.set_hour(float(g.get_meta("_photo_hour")))
				else: g.world.hour = float(g.get_meta("_photo_hour"))
			if g.has_meta("_photo_weather"):
				if g.world.has_method("set_weather"): g.world.set_weather(int(g.get_meta("_photo_weather")))
				else: g.world.weather = int(g.get_meta("_photo_weather"))
			if g.world.env and g.has_meta("_photo_env_on"):
				g.world.env.adjustment_enabled = bool(g.get_meta("_photo_env_on"))
				g.world.env.adjustment_brightness = float(g.get_meta("_photo_env_b"))
				g.world.env.adjustment_contrast = float(g.get_meta("_photo_env_c"))
				g.world.env.adjustment_saturation = float(g.get_meta("_photo_env_s"))
			g.world.apply_atmosphere()
		g.camera.global_transform = g._saved_cam_xf
		g.camera.fov = g._saved_cam_fov
		if g.world and g.world.has_method("set_underwater"):
			g.world.set_underwater(maxf(0.0, Island.SEA - g.camera.global_position.y))
		g.sound.play("orb", -14., 0.88)

static func apply_filter(g):
	if not g.world or not g.world.env: return
	var e: Environment = g.world.env
	e.adjustment_enabled = true
	if g.photo_filter == 0:
		e.adjustment_brightness = 1.00; e.adjustment_contrast = 1.04; e.adjustment_saturation = 1.12
	elif g.photo_filter == 1: # 日系青橙胶片
		e.adjustment_brightness = 1.06; e.adjustment_contrast = 1.10; e.adjustment_saturation = 1.24
	elif g.photo_filter == 2: # 赛博霓虹暗调
		e.adjustment_brightness = 0.90; e.adjustment_contrast = 1.20; e.adjustment_saturation = 1.32
	else: # 黑金电影大片
		e.adjustment_brightness = 0.95; e.adjustment_contrast = 1.22; e.adjustment_saturation = 0.42

static func tick(g, dt: float):
	g.photo_flash = maxf(0.0, g.photo_flash - dt * 3.8)
	var basis_p := Basis.from_euler(Vector3(g.photo_pitch, g.photo_yaw, 0.0))
	var spd := 22.0 if g.keys.has(KEY_SHIFT) else 10.5
	var move := Vector3.ZERO
	move += -basis_p.z * g.axis(KEY_S, KEY_W)
	move += basis_p.x * g.axis(KEY_A, KEY_D)
	move += Vector3.UP * g.axis(KEY_Q, KEY_E)
	if move.length_squared() > 0.001:
		var delta_v := move.normalized() * spd * dt
		# Axis-decomposed camera slide so grazing a low interior ceiling NEVER freezes WASD movement!
		var try_step := func(cur: Vector3, dv: Vector3) -> Vector3:
			if dv.length_squared() < 0.000001: return cur
			var d_dir := dv.normalized()
			var d_len := dv.length()
			var clr := CameraRig.camera_clearance(g, cur, d_dir, d_len)
			var cand: Vector3 = cur + d_dir * clr
			var flat_c := Vector2(cand.x, cand.z)
			var floor_h: float = float(g.world.height(flat_c))
			cand.y = maxf(floor_h + 0.42, cand.y)
			if floor_h < Island.SEA - 0.12 and absf(cand.y - Island.SEA) < 0.23:
				cand.y = (Island.SEA - 0.23) if cur.y < Island.SEA else (Island.SEA + 0.23)
			return cand if not CameraRig.camera_blocked(g, cand) else cur
		var full_c: Vector3 = try_step.call(g.photo_pos, delta_v)
		if full_c.distance_squared_to(g.photo_pos) > 0.000001:
			g.photo_pos = full_c
		else:
			g.photo_pos = try_step.call(g.photo_pos, Vector3(delta_v.x, 0.0, delta_v.z))
			g.photo_pos = try_step.call(g.photo_pos, Vector3(0.0, delta_v.y, 0.0))
	g.camera.global_position = g.photo_pos
	g.camera.global_basis = basis_p
	g.camera.fov = lerpf(g.camera.fov, g.photo_fov, 1.0 - exp(-dt * 12.0))
	if g.world and g.world.has_method("set_underwater"):
		g.world.set_underwater(maxf(0.0, Island.SEA - g.camera.global_position.y))
	g.hud.queue_redraw()


static func capture(g) -> void:
	if g._capturing_photo: return
	g._capturing_photo = true
	g.sound.play("casing", -8., 1.65)
	var prev_ui: bool = g.photo_ui
	var prev_mh: bool = is_instance_valid(g.mobile_hud) and g.mobile_hud.visible
	g.photo_flash = 0.0
	g.photo_ui = false
	if is_instance_valid(g.mobile_hud): g.mobile_hud.visible = false
	g.hud.queue_redraw()
	await RenderingServer.frame_post_draw
	if g.is_inside_tree() and g.get_viewport():
		var stamp := Time.get_datetime_string_from_system().replace(":", "-")
		var path := "user://skywake_photo_%s.png" % stamp
		g.get_viewport().get_texture().get_image().save_png(path)
		g.stunt_toast = "摄影大片已保存 · " + path.get_file()
		g.stunt_toast_time = 2.6
		g.stunt_toast_col = Color("ffdc86")
	g.photo_ui = prev_ui
	if is_instance_valid(g.mobile_hud): g.mobile_hud.visible = prev_mh
	g.photo_flash = 1.0
	g._capturing_photo = false
