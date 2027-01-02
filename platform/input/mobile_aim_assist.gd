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
enum FireMode { STANDARD = 0, HYBRID_ADS = 1, AUTO_FIRE = 2 }

const GYRO_LABELS := ["陀螺:关", "陀螺:镜", "陀螺:开"]
const FIRE_MODE_LABELS := ["标准双键", "一键开镜射", "智能自动射"]

var aim_assist_enabled := true
var gyro_mode: int = GyroMode.OFF
var gyro_sens_mul := 1.0
var gyro_invert_y := false
var fire_mode: int = FireMode.STANDARD
var sound_radar_enabled := true
var look_sens_mul := 1.0
var quick_scope_fire := true

# Per-finger look filter, 120Hz zero-lag sub-frame micro-damper, flick inertia & smooth melee auto-turn
var _prev_delta := Vector2.ZERO
var _smooth_vel := Vector2.ZERO
var _look_rem := Vector2.ZERO
var _inertia_vel := Vector2.ZERO # rad/s equivalent in raw look-pixel space
var _active_aim_timer := 0.0
var _melee_turn_rem := 0.0
var _lock_alpha := 0.0
var _lock_is_auto := false

static var haptics_enabled := true
static var _last_haptic_ms := 0


static func haptic(kind: String) -> void:
	## Crisp throttled Android handheld vibration; 100% no-op on desktop, headless, or when disabled.
	if not haptics_enabled or not OS.has_feature("mobile"):
		return
	var now_ms := Time.get_ticks_msec()
	var dur_ms := 10
	var min_gap := 36
	var amp := 0.45
	match kind:
		"tick":
			dur_ms = 8
			min_gap = 45
			amp = 0.22
		"tap":
			dur_ms = 10
			min_gap = 30
			amp = 0.32
		"fire":
			dur_ms = 12
			min_gap = 42
			amp = 0.52
		"hit":
			dur_ms = 18
			min_gap = 32
			amp = 0.72
		"crit":
			dur_ms = 26
			min_gap = 20
			amp = 0.92
		"heavy":
			dur_ms = 36
			min_gap = 24
			amp = 1.0
	if now_ms - _last_haptic_ms < min_gap:
		return
	_last_haptic_ms = now_ms
	Input.vibrate_handheld(dur_ms, amp)


func reset_look() -> void:
	_prev_delta = Vector2.ZERO
	_smooth_vel = Vector2.ZERO
	_look_rem = Vector2.ZERO
	_inertia_vel = Vector2.ZERO
	_melee_turn_rem = 0.0


func begin_look() -> void:
	_prev_delta = Vector2.ZERO
	_smooth_vel = Vector2.ZERO
	_look_rem = Vector2.ZERO
	_inertia_vel = Vector2.ZERO


func queue_look_tail(tail: Vector2) -> void:
	## Accumulates the 28% sub-frame micro-bridge tail drained at native 90-120Hz for silky zero-judder panning.
	_look_rem = (_look_rem + tail).limit_length(120.0)


func step_look_tail(dt: float) -> Vector2:
	if _look_rem.length_squared() < 0.0025:
		var out := _look_rem
		_look_rem = Vector2.ZERO
		return out
	var frac := 1.0 - exp(-dt * 48.0)
	var step := _look_rem * frac
	_look_rem -= step
	return step


func step_melee_turn(game: Node, dt: float) -> bool:
	if absf(_melee_turn_rem) < 0.002 or not is_instance_valid(game):
		_melee_turn_rem = 0.0
		return false
	var step := _melee_turn_rem * (1.0 - exp(-dt * 26.0))
	_melee_turn_rem -= step
	game.yaw = wrapf(float(game.yaw) + step, -PI, PI)
	game.look_tick = Engine.get_physics_frames()
	return true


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


func step_gyro(dt: float, is_aiming: bool, fov_scale := 1.0) -> Vector2:
	## Returns yaw/pitch angular delta in radians from handheld gyroscope when enabled.
	## Automatically respects 180-degree reverse-landscape orientation & physical scope FOV scaling!
	if gyro_mode == GyroMode.OFF or not OS.has_feature("mobile"):
		return Vector2.ZERO
	if gyro_mode == GyroMode.ADS_ONLY and not is_aiming:
		return Vector2.ZERO
	var g := Input.get_gyroscope()
	if g.length_squared() < 0.0004:
		return Vector2.ZERO
	var orient := DisplayServer.screen_get_orientation()
	var flip := -1.0 if orient == DisplayServer.SCREEN_REVERSE_LANDSCAPE else 1.0
	var y_sign := -1.0 if gyro_invert_y else 1.0
	var sens := (0.72 if is_aiming else 0.52) * clampf(gyro_sens_mul, 0.35, 2.2) * clampf(fov_scale, 0.16, 1.0)
	return Vector2(-g.y * flip * sens * dt, g.x * flip * y_sign * sens * dt)


func tick_timers(dt: float) -> void:
	_active_aim_timer = maxf(0.0, _active_aim_timer - dt)


func is_animating() -> bool:
	return _inertia_vel.length_squared() > 0.09 or _look_rem.length_squared() > 0.0025 or absf(_melee_turn_rem) > 0.002


func target_lock_alpha() -> float:
	return _lock_alpha


func target_lock_is_auto() -> bool:
	return _lock_is_auto


func should_auto_fire(game: Node) -> bool:
	## Commercial CODM / PUBG Mobile Smart Auto-Fire: triggers ONLY when crosshair rests on a visible LOS-verified enemy.
	if fire_mode != FireMode.AUTO_FIRE or not is_instance_valid(game):
		_lock_is_auto = false
		return false
	if game.cs_mode != null and game.cs_mode.active:
		var cs: Node = game.cs_mode
		if not cs.player_alive or cs.buy_menu_open or cs.map_picker_open or cs.reload_t > 0.0:
			_lock_is_auto = false
			return false
		if cs.rules.phase in [CoreDefusalRules.Phase.FREEZE_BUY, CoreDefusalRules.Phase.HALFTIME, CoreDefusalRules.Phase.MATCH_OVER]:
			_lock_is_auto = false
			return false
		if cs.active_slot not in [1, 2]:
			_lock_is_auto = false
			return false
		# Never misfire unscoped / still-scoping AWP in Smart Auto-Fire mode!
		if String(cs.active_weapon_id) == "awp" and (int(cs.scoped_level) <= 0 or float(cs.get("_awp_scope_t")) > 0.04 or float(cs.get("_awp_bolt_t")) > 0.0):
			_lock_is_auto = false
			return false
		var t_cs := _find_cs_target(cs)
		var wcfg_a: Dictionary = cs.weapon_cfg(String(cs.active_weapon_id))
		var is_cqb_auto := String(cs.active_weapon_id) in ["mp9", "glock", "usp"]
		var stable_cs := bool(cs.player_grounded) and (is_cqb_auto or float(cs.player_speed) <= 2.35 or float(t_cs.get("dist", 99.0)) < 9.5)
		var heat_ok := float(cs.recoil_heat) < 0.85 or is_cqb_auto
		var trig_cs := deg_to_rad(2.1 if cs.scoped_level > 0 else 2.8)
		var ok_cs := bool(t_cs.get("valid", false)) and stable_cs and heat_ok and float(t_cs.get("ang_rad", 9.9)) <= trig_cs
		_lock_is_auto = ok_cs
		return ok_cs
	if bool(game.get("driving")) or bool(game.get("boating")) or bool(game.get("swimming")) or bool(game.get("climbing")) or bool(game.get("gliding")) or (game.has_method("in_safe_interior") and bool(game.in_safe_interior())):
		_lock_is_auto = false
		return false
	var roy_af: Variant = game.get("royale")
	var hero_af: Variant = game.get("hero")
	var in_br: bool = roy_af != null and bool(roy_af.active)
	if in_br:
		if bool(roy_af.dropping) or float(roy_af.reload_t) > 0.0 or int(roy_af.inv.active_slot) not in [1, 2, 3]:
			_lock_is_auto = false
			return false
	elif hero_af == null or not (int(hero_af.selected) in [3, 4, 5, 6]):
		_lock_is_auto = false
		return false
	var duo_a: Variant = game.get("duo")
	if duo_a != null and bool(duo_a.active) and duo_a.trial != null and not bool(duo_a.trial.open):
		_lock_is_auto = false
		return false
	var t_w := _find_world_target(game)
	var trig_w := deg_to_rad(3.2 if game.aim else 4.2)
	var ok_w := bool(t_w.get("valid", false)) and float(t_w.get("ang_rad", 9.9)) <= trig_w
	_lock_is_auto = ok_w
	return ok_w


func tick_lock_indicator(game: Node, dt: float) -> void:
	var t := find_best_target(game)
	var goal := 0.0
	if bool(t.get("valid", false)):
		var cone := maxf(0.01, float(t.get("cone_rad", 0.1)))
		goal = clampf(1.0 - float(t.get("ang_rad", cone)) / cone, 0.25, 1.0)
	_lock_alpha = lerpf(_lock_alpha, goal, 1.0 - exp(-dt * 18.0))
	if _lock_alpha < 0.015:
		_lock_alpha = 0.0


func collect_sound_cues(game: Node) -> Array[Dictionary]:
	## PUBG Mobile / Fortnite Visualized Tactical Sound Radar: returns [{angle, kind, strength}] in screen radar space.
	var out: Array[Dictionary] = []
	if not sound_radar_enabled or not is_instance_valid(game):
		return out
	if game.cs_mode != null and game.cs_mode.active:
		var cs: Node = game.cs_mode
		if not cs.player_alive or cs.buy_menu_open or cs.map_picker_open:
			return out
		var p_fwd := Vector2(-sin(cs.player_yaw), -cos(cs.player_yaw))
		var p_right := Vector2(cos(cs.player_yaw), -sin(cs.player_yaw))
		for gp in cs.gunfire_pings:
			if int(gp.get("team", -1)) == cs.rules.player_team:
				continue
			var dv: Vector2 = Vector2(gp.xz) - cs.player_local_xz
			var d := dv.length()
			if d < 0.5 or d > 42.0:
				continue
			var dn := dv / d
			var ang := atan2(dn.dot(p_right), dn.dot(p_fwd)) - PI * 0.5
			var str_v := clampf(float(gp.get("t", 0.5)) / 1.15, 0.2, 1.0) * clampf(1.0 - d / 44.0, 0.35, 1.0)
			out.append({"angle": ang, "kind": "shot", "strength": str_v})
		for bot in cs.bots:
			if not bool(bot.alive) or int(bot.team) == cs.rules.player_team:
				continue
			# Authentic acoustic stealth: ignore stationary, crouched, or Shift-walking enemies!
			if float(bot.get("move_spd", 0.0)) <= 2.65 or bool(bot.get("stealth_walk", false)):
				continue
			if absf(float(bot.get("y", 0.0)) - float(cs.player_y)) > 4.5:
				continue
			var dv_b: Vector2 = Vector2(bot.local_xz) - cs.player_local_xz
			var db := dv_b.length()
			if db < 1.0 or db > 16.5:
				continue
			var dn_b := dv_b / db
			var ang_b := atan2(dn_b.dot(p_right), dn_b.dot(p_fwd)) - PI * 0.5
			out.append({"angle": ang_b, "kind": "step", "strength": clampf(1.0 - db / 17.0, 0.25, 0.92)})
			if out.size() >= 6:
				break
		return out
	var duel_w: Variant = game.get("duel")
	if bool(game.get("driving")) or bool(game.get("boating")) or duel_w == null:
		return out
	var p_fwd_w := Vector2(-sin(float(game.yaw)), -cos(float(game.yaw)))
	var p_right_w := Vector2(cos(float(game.yaw)), -sin(float(game.yaw)))
	var roy_sr: Variant = game.get("royale")
	var in_br_sr: bool = roy_sr != null and bool(roy_sr.active)
	for foe in duel_w.foes:
		if not is_instance_valid(foe) or foe.hp <= 0.0 or not foe.visible or foe.ally:
			continue
		var dv_w: Vector2 = Vector2(foe.flat()) - Vector2(game.pos)
		var dw := dv_w.length()
		var attacking: bool = float(foe.windup) > 0.01 or (float(foe.get("cooldown")) > 0.35 and dw < (140.0 if in_br_sr else 30.0))
		var foe_vel: Variant = foe.get("vel")
		var gs: Variant = foe.get("gait_speed")
		var moving: bool = (foe_vel is Vector2 and (foe_vel as Vector2).length() > 0.45) or (foe_vel is Vector3 and Vector2((foe_vel as Vector3).x, (foe_vel as Vector3).z).length() > 0.45) or ((gs is float or gs is int) and float(gs) > 0.45) or (foe.has_meta("br_moving") and bool(foe.get_meta("br_moving")))
		if not attacking and not moving:
			continue
		var max_r := (140.0 if in_br_sr else 28.0) if attacking else (24.0 if in_br_sr else 18.0)
		if dw < 1.0 or dw > max_r:
			continue
		var dn_w := dv_w / dw
		var ang_w := atan2(dn_w.dot(p_right_w), dn_w.dot(p_fwd_w)) - PI * 0.5
		out.append({"angle": ang_w, "kind": "shot" if attacking else "step", "strength": clampf(1.0 - dw / (max_r + 2.0), 0.25, 0.96)})
		if out.size() >= 6:
			break
	var party_w: Variant = game.get("party")
	if out.size() < 6 and party_w != null and bool(party_w.active) and party_w.field != null and party_w.field.local != null:
		var l_side: int = int(party_w.field.local.side)
		for member in party_w.field.actors:
			if member == party_w.field.local or float(member.hp) <= 0.0 or int(member.side) == l_side:
				continue
			var dv_p: Vector2 = Vector2(member.pos) - Vector2(game.pos)
			var dp := dv_p.length()
			var p_atk: bool = float(member.swing) > 0.01 or bool(member.fire)
			var max_rp := 30.0 if p_atk else 18.0
			if dp < 1.0 or dp > max_rp:
				continue
			var dn_p := dv_p / dp
			var ang_p := atan2(dn_p.dot(p_right_w), dn_p.dot(p_fwd_w)) - PI * 0.5
			out.append({"angle": ang_p, "kind": "shot" if p_atk else "step", "strength": clampf(1.0 - dp / (max_rp + 2.0), 0.30, 0.96)})
			if out.size() >= 6:
				break
	return out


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
	var to_head := ((best_pt + Vector3(0.0, 0.22, 0.0)) - eye).normalized()
	var tgt_yaw := atan2(-to_best.x, -to_best.z)
	var tgt_pitch := asin(clampf(to_best.y, -0.98, 0.98))
	var head_pitch := asin(clampf(to_head.y, -0.98, 0.98))
	return {"valid": true, "ang_rad": best_ang, "target_yaw": tgt_yaw, "target_pitch": tgt_pitch, "head_pitch": head_pitch, "dist": best_dist, "is_cs": true, "cone_rad": max_cone}


func _find_world_target(game: Node) -> Dictionary:
	var duel_w: Variant = game.get("duel")
	if bool(game.get("driving")) or bool(game.get("boating")) or bool(game.get("swimming")) or bool(game.get("climbing")) or bool(game.get("gliding")) or duel_w == null:
		return {"valid": false}
	var cam_w: Camera3D = game.get("camera") as Camera3D
	if not is_instance_valid(cam_w):
		return {"valid": false}
	var roy_w: Variant = game.get("royale")
	var hero_w: Variant = game.get("hero")
	var in_br: bool = roy_w != null and bool(roy_w.active)
	var is_ranged: bool = in_br or (hero_w != null and int(hero_w.selected) in [1, 3, 4, 5, 6])
	var max_cone := deg_to_rad(8.2 if is_ranged else 12.5)
	var max_range := (220.0 if in_br else 95.0) if is_ranged else 9.5
	var cam_p: Vector3 = cam_w.global_position
	var cam_fwd: Vector3 = -cam_w.global_basis.z.normalized()
	var best_ang := max_cone
	var best_pt := Vector3.ZERO
	var best_dist := 0.0
	var found := false
	var duo_w: Variant = game.get("duo")
	var duo_shielded: bool = duo_w != null and bool(duo_w.active) and duo_w.trial != null and not bool(duo_w.trial.open)
	for foe in duel_w.foes:
		if not is_instance_valid(foe) or foe.hp <= 0.0 or not foe.visible or foe.ally:
			continue
		if duo_shielded and foe == duo_w.trial.boss:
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
		if not duel_w.unobstructed(cam_p, aim_pt, clampf(dist * 0.06, 0.35, 1.2)):
			continue
		if in_br and roy_w.is_sight_blocked_by_smoke(cam_p, aim_pt):
			continue
		best_ang = ang
		best_pt = aim_pt
		best_dist = dist
		found = true
	var party_t: Variant = game.get("party")
	if party_t != null and bool(party_t.active) and party_t.field != null and party_t.field.local != null:
		var my_side: int = int(party_t.field.local.side)
		for member in party_t.field.actors:
			if member == party_t.field.local or float(member.hp) <= 0.0 or int(member.side) == my_side:
				continue
			var m_pt: Vector3 = member.feet() + Vector3.UP * 1.15
			var to_m := m_pt - cam_p
			var dist_m := to_m.length()
			if dist_m < 1.0 or dist_m > max_range:
				continue
			var dir_m := to_m / dist_m
			var ang_m := acos(clampf(cam_fwd.dot(dir_m), -1.0, 1.0))
			if ang_m >= best_ang:
				continue
			if not duel_w.unobstructed(cam_p, m_pt, clampf(dist_m * 0.06, 0.35, 1.2)):
				continue
			best_ang = ang_m
			best_pt = m_pt
			best_dist = dist_m
			found = true
	if not found:
		return {"valid": false}
	var to_best := (best_pt - cam_p).normalized()
	var to_head_w := ((best_pt + Vector3(0.0, 0.24, 0.0)) - cam_p).normalized()
	var tgt_yaw := atan2(-to_best.x, -to_best.z)
	var tgt_pitch := asin(clampf(to_best.y, -0.95, 0.95))
	var head_pitch_w := asin(clampf(to_head_w.y, -0.95, 0.95))
	return {"valid": true, "ang_rad": best_ang, "target_yaw": tgt_yaw, "target_pitch": tgt_pitch, "head_pitch": head_pitch_w, "dist": best_dist, "is_cs": false, "cone_rad": max_cone}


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
		var cur_p := float(cs.player_pitch)
		var chest_p := clampf(float(t.target_pitch), -1.44, 1.44)
		var head_p := clampf(float(t.get("head_pitch", chest_p + 0.03)), -1.44, 1.44)
		# Spray-friendly CS Aim Assist: NEVER fight player's downward spray recoil pull-down on shots >= 2,
		# and NEVER drag crosshair down off the headshot band!
		var spraying: bool = int(cs.get("spray_shots")) >= 2
		var dp := 0.0 if (spraying or (cur_p >= chest_p and cur_p <= head_p + 0.028)) else (chest_p - cur_p)
		cs.player_yaw = wrapf(float(cs.player_yaw) + dy * alpha * (0.55 if spraying else 1.0), -PI, PI)
		cs.player_pitch = clampf(cur_p + dp * alpha * 0.82, -1.44, 1.44)
		return true

	var dy_w := wrapf(float(t.target_yaw) - float(game.yaw), -PI, PI)
	var cur_pw := float(game.pitch)
	var chest_pw := clampf(float(t.target_pitch), -1.16, 0.71)
	var head_pw := clampf(float(t.get("head_pitch", chest_pw + 0.03)), -1.16, 0.71)
	# Protect BR/Open-World headshot line-up band (never pull player's headshot aim down to chest!)
	var dp_w := 0.0 if (cur_pw >= chest_pw and cur_pw <= head_pw + 0.025) else (chest_pw - cur_pw)
	game.yaw = wrapf(float(game.yaw) + dy_w * alpha, -PI, PI)
	game.pitch = clampf(cur_pw + dp_w * alpha * 0.78, -1.16, 0.71)
	game.look_tick = Engine.get_physics_frames()
	return true


static func interact_label(hint_txt: String, game: Node) -> String:
	## Maps Open World / BR contextual interact hints to crisp 2-char mobile button labels.
	if game != null and game.has_method("can_light") and int(game.can_light()) >= 0:
		return "点亮"
	if game != null and bool(game.get("riding")):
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
	if "烹饪" in hint_txt or "锅" in hint_txt or "炖" in hint_txt:
		return "烹饪"
	if "采摘" in hint_txt or "烤" in hint_txt:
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
	var cs_s: Variant = game.get("cs_mode")
	if cs_s != null and bool(cs_s.active):
		return bool(cs_s.player_alive) and String(cs_s.active_weapon_id) == "awp"
	var roy_s: Variant = game.get("royale")
	if roy_s != null and bool(roy_s.active):
		return (not bool(roy_s.dropping)) and roy_s.inv != null and String(roy_s.inv.active_weapon_id()) == "awp"
	return false


func melee_soft_auto_turn(game: Node) -> bool:
	## Genshin / Wuthering Waves ARPG mobile melee auto-turn: gently faces closest enemy within 8.8m on Attack tap!
	var duel_m: Variant = game.get("duel") if is_instance_valid(game) else null
	if not aim_assist_enabled or not is_instance_valid(game) or duel_m == null:
		return false
	if bool(game.get("driving")) or bool(game.get("boating")) or bool(game.get("swimming")) or bool(game.get("climbing")) or bool(game.get("gliding")):
		return false
	var cs_m: Variant = game.get("cs_mode")
	if cs_m != null and bool(cs_m.active):
		return false
	var hero_m: Variant = game.get("hero")
	if hero_m == null or not (int(hero_m.selected) in [0, 2]):
		return false
	var hero_p: Vector3 = hero_m.position + Vector3.UP * 1.1
	var best_xz := Vector2.INF
	var best_d := 8.8
	var duo_m: Variant = game.get("duo")
	var duo_m_shield: bool = duo_m != null and bool(duo_m.active) and duo_m.trial != null and not bool(duo_m.trial.open)
	for foe in game.duel.foes:
		if not is_instance_valid(foe) or foe.hp <= 0.0 or not foe.visible or foe.ally:
			continue
		if duo_m_shield and foe == duo_m.trial.boss:
			continue
		var d: float = Vector2(foe.flat()).distance_to(game.pos)
		if d < best_d and absf(foe.position.y - game.altitude) < 3.6:
			if game.duel.unobstructed(hero_p, foe.center()):
				best_d = d
				best_xz = Vector2(foe.flat())
	var party_m: Variant = game.get("party")
	if party_m != null and bool(party_m.active) and party_m.field != null and party_m.field.local != null:
		var my_s: int = int(party_m.field.local.side)
		for member in party_m.field.actors:
			if member == party_m.field.local or float(member.hp) <= 0.0 or int(member.side) == my_s:
				continue
			var dm: float = Vector2(member.pos).distance_to(game.pos)
			if dm < best_d and absf(float(member.altitude) - float(game.altitude)) < 3.6:
				if game.duel.unobstructed(hero_p, member.feet() + Vector3.UP * 1.1):
					best_d = dm
					best_xz = Vector2(member.pos)
	if not best_xz.is_finite():
		return false
	var delta2: Vector2 = best_xz - Vector2(game.pos)
	if delta2.length_squared() < 0.04:
		return false
	var target_yaw := atan2(-delta2.x, -delta2.y)
	var dy := wrapf(target_yaw - float(game.yaw), -PI, PI)
	# Snappy 45% immediate turn + silky 55% damped glide over ~0.09s (zero jarring snap!)
	var total_step := clampf(dy * 0.64, -1.28, 1.28)
	var instant_step := total_step * 0.48
	_melee_turn_rem = total_step - instant_step
	game.yaw = wrapf(float(game.yaw) + instant_step, -PI, PI)
	game.hero.rotation.y = target_yaw
	game.look_tick = Engine.get_physics_frames()
	return true


func has_incoming_parry_threat(game: Node) -> bool:
	## Detects telegraphed enemy melee/boss attack windup nearby to flash Parry / Dodge cues (Wuthering Waves / ZZZ feel!).
	var duel_p: Variant = game.get("duel") if is_instance_valid(game) else null
	if not is_instance_valid(game) or duel_p == null:
		return false
	var cs_p: Variant = game.get("cs_mode")
	if bool(game.get("driving")) or bool(game.get("boating")) or (cs_p != null and bool(cs_p.active)):
		return false
	for foe in duel_p.foes:
		if not is_instance_valid(foe) or foe.hp <= 0.0 or not foe.visible or foe.ally:
			continue
		if float(foe.windup) > 0.02 and float(foe.windup) <= 0.50:
			if Vector2(foe.flat()).distance_to(game.pos) <= 9.5:
				return true
	return false
