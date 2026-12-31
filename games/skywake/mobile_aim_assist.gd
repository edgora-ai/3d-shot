class_name MobileAimAssist
extends RefCounted
## Layer 3 Commercial Mobile Feel Engine (games/skywake/mobile_aim_assist.gd)
## Provides zero-desktop-impact commercial-grade mobile aiming & tactile systems:
## - Non-linear touch look curve (precision inner micro-aim + fast 180-deg flick boost)
## - Capacitive finger-lift anti-jerk guard + silky flick inertia decay
## - Dual-layer mobile Aim Assist (crosshair target slowdown + gentle rotational magnetism)
##   supporting CS 5v5 (cs_mode.bots) AND Open World / Battle Royale (duel.foes)
## - Optional Gyroscope micro-aim (OFF / ADS-only / Always-on)
## - Throttled Android native haptics (Input.vibrate_handheld) + contextual interact labels

enum GyroMode { OFF = 0, ADS_ONLY = 1, ALWAYS = 2 }

const GYRO_LABELS := ["陀螺:关", "陀螺:镜", "陀螺:开"]

var aim_assist_enabled := true
var gyro_mode: int = GyroMode.OFF
var look_sens_mul := 1.0
var quick_scope_fire := true

# Per-finger look filter & flick inertia state
var _prev_delta := Vector2.ZERO
var _smooth_vel := Vector2.ZERO
var _inertia_vel := Vector2.ZERO # rad/s equivalent in raw look-pixel space
var _active_aim_timer := 0.0

static var haptics_enabled := true
static var _last_haptic_ms := 0


static func haptic(kind: String) -> void:
	## Crisp throttled Android handheld vibration; 100% no-op on desktop, headless, or when disabled.
	if not haptics_enabled or not OS.has_feature("mobile"):
		return
	var now_ms := Time.get_ticks_msec()
	var dur_ms := 10
	var min_gap := 36
	match kind:
		"tick":
			dur_ms = 8
			min_gap = 45
		"tap":
			dur_ms = 10
			min_gap = 30
		"fire":
			dur_ms = 12
			min_gap = 42
		"hit":
			dur_ms = 18
			min_gap = 32
		"crit":
			dur_ms = 26
			min_gap = 20
		"heavy":
			dur_ms = 36
			min_gap = 24
	if now_ms - _last_haptic_ms < min_gap:
		return
	_last_haptic_ms = now_ms
	Input.vibrate_handheld(dur_ms)


func reset_look() -> void:
	_prev_delta = Vector2.ZERO
	_smooth_vel = Vector2.ZERO
	_inertia_vel = Vector2.ZERO


func begin_look() -> void:
	_prev_delta = Vector2.ZERO
	_smooth_vel = Vector2.ZERO
	_inertia_vel = Vector2.ZERO


func end_look(in_cs: bool, scoped: bool) -> void:
	## Trigger silky short flick inertia ONLY on deliberate fast horizontal swipes (not micro-aim / scoped sniping).
	if scoped:
		_inertia_vel = Vector2.ZERO
		return
	var spd := _smooth_vel.length()
	var threshold := 15.0 if in_cs else 11.5
	if spd >= threshold:
		# Damp vertical inertia strongly so flicks stay on head-level horizon!
		var boost := 0.52 if in_cs else 0.68
		_inertia_vel = Vector2(_smooth_vel.x * boost, _smooth_vel.y * boost * 0.28).limit_length(44.0)
	else:
		_inertia_vel = Vector2.ZERO
	_prev_delta = Vector2.ZERO
	_smooth_vel = Vector2.ZERO


func filter_and_shape_delta(raw_delta: Vector2, ui_scale: float, slowdown: float) -> Vector2:
	## Filters capacitive touch tremor & lift spikes, then applies commercial non-linear sensitivity curve.
	var mag := raw_delta.length()
	if mag < 0.35:
		return Vector2.ZERO

	# Finger-lift anti-jerk guard: drop sharp erratic capacitive jump right at edge lift
	var prev_mag := _prev_delta.length()
	if prev_mag > 1.2 and mag > maxf(24.0, prev_mag * 3.4):
		if raw_delta.normalized().dot(_prev_delta.normalized()) < -0.35:
			return Vector2.ZERO

	_prev_delta = raw_delta
	_smooth_vel = _smooth_vel.lerp(raw_delta, 0.45)
	_active_aim_timer = 0.22

	# Normalize pixel delta across screen densities (720p logical baseline)
	var norm_px := mag / maxf(ui_scale, 0.72)
	var curve_gain: float
	if norm_px < 3.5:
		# Precision inner micro-aim zone (headshot fine-tuning)
		curve_gain = lerpf(0.72, 1.0, norm_px / 3.5)
	elif norm_px < 22.0:
		# Linear muscle-memory tracking zone
		curve_gain = lerpf(1.0, 1.28, (norm_px - 3.5) / 18.5)
	else:
		# Fast 180-degree flick outer acceleration zone
		curve_gain = clampf(1.28 + (norm_px - 22.0) * 0.022, 1.28, 2.05)

	var scale_adj := (1.42 * clampf(look_sens_mul, 0.6, 1.8)) / maxf(ui_scale, 0.72)
	return raw_delta * scale_adj * curve_gain * clampf(slowdown, 0.42, 1.0)


func step_inertia(dt: float, ui_scale: float, slowdown: float) -> Vector2:
	if _inertia_vel.length_squared() < 0.09:
		_inertia_vel = Vector2.ZERO
		return Vector2.ZERO
	var step_px := _inertia_vel * (dt * 60.0)
	_inertia_vel *= exp(-dt * 19.0)
	if _inertia_vel.length() < 0.45:
		_inertia_vel = Vector2.ZERO
	var scale_adj := (1.30 * clampf(look_sens_mul, 0.6, 1.8)) / maxf(ui_scale, 0.72)
	return step_px * scale_adj * clampf(slowdown, 0.48, 1.0)


func step_gyro(dt: float, is_aiming: bool) -> Vector2:
	## Returns yaw/pitch angular delta in radians from handheld gyroscope when enabled.
	if gyro_mode == GyroMode.OFF or not OS.has_feature("mobile"):
		return Vector2.ZERO
	if gyro_mode == GyroMode.ADS_ONLY and not is_aiming:
		return Vector2.ZERO
	var g := Input.get_gyroscope()
	if g.length_squared() < 0.0004:
		return Vector2.ZERO
	# Landscape right-handed phone mapping: y = yaw turn, x = pitch tilt
	var sens := 0.72 if is_aiming else 0.52
	return Vector2(-g.y * sens * dt, g.x * sens * dt)


func tick_timers(dt: float) -> void:
	_active_aim_timer = maxf(0.0, _active_aim_timer - dt)


func is_animating() -> bool:
	return _inertia_vel.length_squared() > 0.09


func find_best_target(game: Node) -> Dictionary:
	## Finds closest enemy inside mobile aim-assist angular cone with verified Line-of-Sight.
	## Returns {valid, ang_rad, target_yaw, target_pitch, dist, is_cs}
	if not aim_assist_enabled or not is_instance_valid(game):
		return {"valid": false}
	if game.cs_mode != null and game.cs_mode.active:
		return _find_cs_target(game.cs_mode)
	return _find_world_target(game)


func _find_cs_target(cs: Node) -> Dictionary:
	if not cs.player_alive or cs.buy_menu_open or cs.map_picker_open:
		return {"valid": false}
	if cs.active_slot in [3, 4, 5, 6, 7, 8]:
		return {"valid": false}
	if not is_instance_valid(cs.fp_cam):
		return {"valid": false}
	var eye: Vector3 = cs._player_eye_world()
	var fwd: Vector3 = -cs._aim_basis().z.normalized()
	var max_cone := deg_to_rad(5.8 if cs.scoped_level == 0 else (3.6 if cs.scoped_level == 1 else 2.2))
	var best_ang := max_cone
	var best_pt := Vector3.ZERO
	var best_dist := 0.0
	var found := false
	for bot in cs.bots:
		if not bool(bot.alive) or int(bot.team) == cs.rules.player_team or not is_instance_valid(bot.node):
			continue
		var feet: Vector3 = (bot.node as Node3D).global_position
		# Upper chest / collar aim point (feels crisp without auto-locking pure headshots!)
		var aim_pt := feet + Vector3(0.0, 1.32, 0.0)
		var to_t := aim_pt - eye
		var dist := to_t.length()
		if dist < 1.2 or dist > 82.0:
			continue
		var dir := to_t / dist
		var ang := acos(clampf(fwd.dot(dir), -1.0, 1.0))
		if ang >= best_ang:
			continue
		if cs.has_method("has_los_to_point") and not cs.has_los_to_point(aim_pt):
			continue
		best_ang = ang
		best_pt = aim_pt
		best_dist = dist
		found = true
	if not found:
		return {"valid": false}
	var to_best := (best_pt - eye).normalized()
	var tgt_yaw := atan2(-to_best.x, -to_best.z)
	var tgt_pitch := asin(clampf(to_best.y, -0.98, 0.98))
	return {"valid": true, "ang_rad": best_ang, "target_yaw": tgt_yaw, "target_pitch": tgt_pitch, "dist": best_dist, "is_cs": true, "cone_rad": max_cone}


func _find_world_target(game: Node) -> Dictionary:
	if game.driving or game.boating or game.swimming or game.climbing or game.gliding or game.duel == null:
		return {"valid": false}
	if not is_instance_valid(game.camera):
		return {"valid": false}
	var in_br: bool = game.royale != null and game.royale.active
	var is_ranged: bool = in_br or (game.hero != null and game.hero.selected in [1, 3, 4, 5, 6])
	var max_cone := deg_to_rad(8.2 if is_ranged else 12.5)
	var max_range := 95.0 if is_ranged else 9.5
	var cam_p: Vector3 = game.camera.global_position
	var cam_fwd: Vector3 = -game.camera.global_basis.z.normalized()
	var best_ang := max_cone
	var best_pt := Vector3.ZERO
	var best_dist := 0.0
	var found := false
	for foe in game.duel.foes:
		if not is_instance_valid(foe) or foe.hp <= 0.0 or not foe.visible or foe.ally:
			continue
		var aim_pt: Vector3 = foe.center() + Vector3.UP * 0.14
		var to_t := aim_pt - cam_p
		var dist := to_t.length()
		if dist < 1.0 or dist > max_range:
			continue
		var dir := to_t / dist
		var ang := acos(clampf(cam_fwd.dot(dir), -1.0, 1.0))
		if ang >= best_ang:
			continue
		if not game.duel.unobstructed(cam_p, aim_pt, clampf(dist * 0.06, 0.35, 1.2)):
			continue
		if in_br and game.royale.is_sight_blocked_by_smoke(cam_p, aim_pt):
			continue
		best_ang = ang
		best_pt = aim_pt
		best_dist = dist
		found = true
	if not found:
		return {"valid": false}
	var to_best := (best_pt - cam_p).normalized()
	var tgt_yaw := atan2(-to_best.x, -to_best.z)
	var tgt_pitch := asin(clampf(to_best.y, -0.95, 0.95))
	return {"valid": true, "ang_rad": best_ang, "target_yaw": tgt_yaw, "target_pitch": tgt_pitch, "dist": best_dist, "is_cs": false, "cone_rad": max_cone}


func compute_slowdown(game: Node) -> float:
	## Sticky crosshair slowdown (Layer A): smoothly lowers turn speed when sweeping across a visible enemy.
	var t := find_best_target(game)
	if not bool(t.get("valid", false)):
		return 1.0
	var cone: float = maxf(0.01, float(t.cone_rad))
	var ratio := clampf(float(t.ang_rad) / cone, 0.0, 1.0)
	var min_mul := 0.50 if bool(t.is_cs) else 0.56
	# Smooth ease: strongest slowdown near center of target, fades smoothly to 1.0 at cone edge
	return lerpf(min_mul, 1.0, ratio * ratio)


func apply_rotational_magnetism(game: Node, dt: float, look_active: bool) -> bool:
	## Gentle Rotational Magnetism (Layer B): ONLY while player is actively firing, ADSing, or micro-tracking!
	if not aim_assist_enabled or not is_instance_valid(game):
		return false
	var in_cs: bool = game.cs_mode != null and game.cs_mode.active
	var engaged := look_active or _active_aim_timer > 0.0 or bool(game.touch_fire_held)
	if in_cs:
		engaged = engaged or game.cs_mode.scoped_level > 0
	else:
		engaged = engaged or bool(game.aim) or bool(game.fire)
	if not engaged:
		return false

	var t := find_best_target(game)
	if not bool(t.get("valid", false)):
		return false

	var cone: float = maxf(0.01, float(t.cone_rad))
	var ang: float = float(t.ang_rad)
	# Soft deadband near exact center so player can still micro-adjust up to head cleanly
	if ang < deg_to_rad(0.45):
		return false
	var edge_weight := clampf(1.0 - (ang / cone) * 0.72, 0.18, 1.0)
	var rate := (5.8 if bool(game.touch_fire_held) else 3.8) if in_cs else (6.5 if (bool(game.aim) or bool(game.touch_fire_held)) else 4.2)
	var alpha := clampf(1.0 - exp(-dt * rate * edge_weight), 0.0, 0.24)

	if in_cs:
		var cs: Node = game.cs_mode
		var dy := wrapf(float(t.target_yaw) - float(cs.player_yaw), -PI, PI)
		var dp := clampf(float(t.target_pitch), -1.44, 1.44) - float(cs.player_pitch)
		cs.player_yaw = wrapf(float(cs.player_yaw) + dy * alpha, -PI, PI)
		cs.player_pitch = clampf(float(cs.player_pitch) + dp * alpha * 0.82, -1.44, 1.44)
		return true

	var dy_w := wrapf(float(t.target_yaw) - float(game.yaw), -PI, PI)
	var dp_w := clampf(float(t.target_pitch), -1.16, 0.71) - float(game.pitch)
	game.yaw = wrapf(float(game.yaw) + dy_w * alpha, -PI, PI)
	game.pitch = clampf(float(game.pitch) + dp_w * alpha * 0.78, -1.16, 0.71)
	game.look_tick = Engine.get_physics_frames()
	return true


static func interact_label(hint_txt: String, game: Node) -> String:
	## Maps Open World / BR contextual interact hints to crisp 2-char mobile button labels.
	if game != null and game.can_light() >= 0:
		return "点亮"
	if game != null and game.riding:
		return "下鹿"
	if hint_txt.is_empty():
		return "交互"
	if "上车" in hint_txt or "驾驶" in hint_txt or "劫车" in hint_txt or "乘车" in hint_txt:
		return "上车"
	if "登艇" in hint_txt or "快艇" in hint_txt:
		return "登艇"
	if "驯服" in hint_txt or "骑乘" in hint_txt or "灵鹿" in hint_txt:
		return "骑鹿"
	if "对话" in hint_txt or "交谈" in hint_txt or "询问" in hint_txt:
		return "对话"
	if "补给" in hint_txt or "空投" in hint_txt or "宝箱" in hint_txt or "开箱" in hint_txt or "拾取" in hint_txt or "搜刮" in hint_txt:
		return "拾取"
	if "采摘" in hint_txt or "烹饪" in hint_txt or "烤" in hint_txt:
		return "采摘"
	if "进入" in hint_txt or "车库" in hint_txt or "安全屋" in hint_txt:
		return "进入"
	if "离开" in hint_txt or "出门" in hint_txt:
		return "出门"
	if "点亮" in hint_txt or "激活" in hint_txt or "风塔" in hint_txt:
		return "点亮"
	return "交互"


static func strip_key_prefix(hint_txt: String) -> String:
	## Strips desktop "E " / "E  " key prefixes on mobile for clean touch prompts.
	var s := hint_txt.strip_edges()
	if s.begins_with("E "):
		return s.substr(2).strip_edges()
	return s


func is_sniper_weapon(game: Node) -> bool:
	## Detects scoped sniper weapons eligible for CODM/PUBG Mobile quick-scope release-to-fire.
	if not quick_scope_fire or not is_instance_valid(game):
		return false
	if game.cs_mode != null and game.cs_mode.active:
		return game.cs_mode.player_alive and String(game.cs_mode.active_weapon_id) == "awp"
	if game.royale != null and game.royale.active:
		return (not game.royale.dropping) and game.royale.has_method("active_optic") and String(game.royale.active_optic()) == "x8"
	return false


func melee_soft_auto_turn(game: Node) -> bool:
	## Genshin / Wuthering Waves ARPG mobile melee auto-turn: gently faces closest enemy within 8.8m on Attack tap!
	if not aim_assist_enabled or not is_instance_valid(game) or game.duel == null:
		return false
	if game.driving or game.boating or game.swimming or game.climbing or game.gliding:
		return false
	if game.cs_mode != null and game.cs_mode.active:
		return false
	if game.hero == null or not (int(game.hero.selected) in [0, 2]):
		return false
	var hero_p: Vector3 = game.hero.position + Vector3.UP * 1.1
	var best_foe = null
	var best_d := 8.8
	for foe in game.duel.foes:
		if not is_instance_valid(foe) or foe.hp <= 0.0 or not foe.visible or foe.ally:
			continue
		var d: float = Vector2(foe.flat()).distance_to(game.pos)
		if d < best_d and absf(foe.position.y - game.altitude) < 3.6:
			if game.duel.unobstructed(hero_p, foe.center()):
				best_d = d
				best_foe = foe
	if best_foe == null:
		return false
	var delta2: Vector2 = Vector2(best_foe.flat()) - Vector2(game.pos)
	if delta2.length_squared() < 0.04:
		return false
	var target_yaw := atan2(-delta2.x, -delta2.y)
	var dy := wrapf(target_yaw - float(game.yaw), -PI, PI)
	# Smooth decisive turn toward target (never snaps abruptly 180deg if player was running away!)
	var step := clampf(dy * 0.62, -1.25, 1.25)
	game.yaw = wrapf(float(game.yaw) + step, -PI, PI)
	game.hero.rotation.y = target_yaw
	game.look_tick = Engine.get_physics_frames()
	return true


func has_incoming_parry_threat(game: Node) -> bool:
	## Detects telegraphed enemy melee/boss attack windup nearby to flash Parry / Dodge cues (Wuthering Waves / ZZZ feel!).
	if not is_instance_valid(game) or game.duel == null:
		return false
	if game.driving or game.boating or (game.cs_mode != null and game.cs_mode.active):
		return false
	for foe in game.duel.foes:
		if not is_instance_valid(foe) or foe.hp <= 0.0 or not foe.visible or foe.ally:
			continue
		if float(foe.windup) > 0.02 and float(foe.windup) <= 0.50:
			if Vector2(foe.flat()).distance_to(game.pos) <= 9.5:
				return true
	return false
