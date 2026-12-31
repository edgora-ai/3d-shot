class_name MobileTouchHUD
extends Control
## Layer 3 Commercial Mobile Multi-Touch Overlay Controller (games/skywake/mobile_touch_hud.gd)
## Benchmarked against Genshin Impact / Wuthering Waves + PUBG Mobile / CODM:
## - Dynamic soft-follow floating left joystick + slide-up Auto-Run Lock + haptic threshold ticks
## - Commercial non-linear look curve, finger-lift anti-jerk, flick inertia, Dual-Layer Aim Assist & Gyro
## - Full contextual controls for Open World (Ultimate/Grenade/Crouch/Prone/Dive/Swim Boat/Interact),
##   Battle Royale (Backpack/Medkit/Grenade/Smoke/Prone/ADS Lean), Vehicle/VTOL (Drift/Ascend/Descend/Drive-by),
##   and CS 5v5 (2-thumb fire, live ammo/reload arc, Gyro toggle, auto-reload on empty tap)
## - 60Hz animated press-bounce, expanding tap ripples, and radial cooldown/charge rings (0 desktop impact)

const AimAssist = preload("res://games/skywake/mobile_aim_assist.gd")

var game: Node
var assist := AimAssist.new()

var _joy_finger := -1
var _joy_center := Vector2.ZERO
var _joy_knob := Vector2.ZERO
var _joy_vec := Vector2.ZERO
var _joy_sprint_owned := false
var _joy_walk_owned := false
var _auto_run := false
var _auto_run_hover := false

var _look_finger := -1
var _look_last := Vector2.ZERO

var _btn_fingers := {} # finger_id: int -> {id, last_pos, drag_aim, down_t, long_fired}
var _pressed_ids := {} # btn_id: String -> true
var _buttons: Array[Dictionary] = []
var _layout_size := Vector2.ZERO
var _redraw_acc := 0.0
var _anim_t := 0.0
var _cs_touch_crouch := false
var _jump_ground_tap := false
var _pill_sb: StyleBoxFlat = null
var _btn_scales := {} # btn_id -> float (0.89..1.0)
var _ripples: Array[Dictionary] = [] # [{pos, r_max, t, col}]


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	visible = false
	_pill_sb = StyleBoxFlat.new()


func is_enabled() -> bool:
	return game != null and game.mobile_ui


func is_auto_running() -> bool:
	return _auto_run


func wants_gameplay_controls() -> bool:
	if not is_enabled() or not is_instance_valid(game):
		return false
	if game.mode != game.Mode.PLAY:
		return false
	if game.photo_mode or game.wheel_open:
		return false
	if bool(game.npc_menu.get("active", false)):
		return false
	if game.missions and game.missions.phone_open:
		return false
	if game.royale and game.royale.active and game.royale.inventory_open:
		return false
	if game.cs_mode and game.cs_mode.active:
		if game.cs_mode.buy_menu_open or game.cs_mode.map_picker_open:
			return false
		if game.cs_mode.rules.phase == CoreDefusalRules.Phase.MATCH_OVER:
			return false
	return true


func wants_back_button() -> bool:
	if not is_enabled() or not is_instance_valid(game):
		return false
	if game.mode in [game.Mode.MAP, game.Mode.STUDIO, game.Mode.GARAGE]:
		return true
	if game.mode == game.Mode.PLAY and (game.photo_mode or bool(game.npc_menu.get("active", false))):
		return true
	return false


func cancel_auto_run() -> void:
	if not _auto_run:
		return
	_auto_run = false
	_auto_run_hover = false
	if is_instance_valid(game):
		if _joy_finger == -1:
			game.touch_move = Vector2.ZERO
		if _joy_sprint_owned:
			game.keys.erase(KEY_SHIFT)
			_joy_sprint_owned = false


func reset_touches() -> void:
	cancel_auto_run()
	assist.reset_look()
	if game and is_instance_valid(game):
		if _joy_sprint_owned or _joy_walk_owned:
			game.keys.erase(KEY_SHIFT)
		for fid in _btn_fingers.keys():
			var info: Dictionary = _btn_fingers[fid]
			_on_button_up(String(info.get("id", "")), bool(info.get("long_fired", false)))
		game.touch_move = Vector2.ZERO
		game.touch_throttle = 0.0
		game.touch_fire_held = false
		game.keys.erase(KEY_C)
		game.keys.erase(KEY_Q)
		game.keys.erase(KEY_SPACE)
	_joy_finger = -1
	_joy_vec = Vector2.ZERO
	_joy_sprint_owned = false
	_joy_walk_owned = false
	_auto_run_hover = false
	_look_finger = -1
	_btn_fingers.clear()
	_pressed_ids.clear()
	queue_redraw()


func _process(dt: float) -> void:
	if not is_enabled():
		if visible:
			visible = false
		return
	var show_game := wants_gameplay_controls()
	var show_back := wants_back_button()
	var should_vis := show_game or show_back
	if not show_game and (_joy_finger != -1 or _look_finger != -1 or not _btn_fingers.is_empty() or _auto_run):
		reset_touches()
	if visible != should_vis:
		visible = should_vis
		if visible:
			_rebuild_layout()
			queue_redraw()
	if not visible:
		return

	_anim_t += dt
	assist.tick_timers(dt)
	var needs_redraw := false

	if show_game and is_instance_valid(game):
		# Auto-release ground jump tap right after takeoff so normal taps NEVER flash glider wings
		if _jump_ground_tap and not game.grounded and not game.swimming:
			_jump_ground_tap = false
			_send_key(KEY_SPACE, false)

		# Maintain Auto-Run lock cleanly (cancel if entering CS, vehicle, crouching, or prone)
		if _auto_run:
			if _in_cs() or _in_vehicle() or game.crouching or game.prone:
				cancel_auto_run()
				needs_redraw = true
			else:
				game.touch_move = Vector2(0.0, -1.0)
				game.keys[KEY_SHIFT] = true
				_joy_sprint_owned = true
				needs_redraw = true

		# Hold-to-prone detection on Crouch button (0.32s hold -> PUBG/CODM ergonomic prone!)
		for fid in _btn_fingers.keys():
			var info: Dictionary = _btn_fingers[fid]
			if String(info.id) == "crouch" and not bool(info.long_fired) and not _in_cs() and not _in_vehicle() and not game.swimming and game.grounded:
				info.down_t = float(info.down_t) + dt
				needs_redraw = true
				if float(info.down_t) >= 0.32:
					info.long_fired = true
					_trigger_prone_toggle()
					AimAssist.haptic("hit")

		# Apply silky flick inertia when right look pad was flicked & released
		if _look_finger == -1 and assist.is_animating():
			var sd := assist.compute_slowdown(game)
			var idelta := assist.step_inertia(dt, _ui_scale(), sd)
			if idelta.length_squared() > 0.0001:
				_apply_raw_look_rad(idelta, false)
				needs_redraw = true

		# Apply optional handheld Gyroscope micro-aim
		var is_aiming: bool = (int(game.cs_mode.scoped_level) > 0) if _in_cs() else bool(game.aim)
		var g_rad := assist.step_gyro(dt, is_aiming)
		if g_rad.length_squared() > 0.0000001:
			_apply_angular_offset(g_rad.x, g_rad.y)

		# Apply gentle Dual-Layer Aim Assist Rotational Magnetism while actively tracking/firing/ADSing
		var look_active := _look_finger != -1 or _has_drag_aim_held()
		assist.apply_rotational_magnetism(game, dt, look_active)

	# 60Hz smooth press-scale spring animation
	for bid_k in _btn_scales.keys():
		var target_sc := 0.89 if _pressed_ids.has(bid_k) else 1.0
		var cur_sc := float(_btn_scales[bid_k])
		var nxt_sc := lerpf(cur_sc, target_sc, 1.0 - exp(-dt * 24.0))
		if absf(nxt_sc - target_sc) < 0.004:
			if target_sc >= 0.999:
				_btn_scales.erase(bid_k)
			else:
				_btn_scales[bid_k] = target_sc
		else:
			_btn_scales[bid_k] = nxt_sc
			needs_redraw = true

	# 60Hz expanding tap ripples
	for ri in range(_ripples.size() - 1, -1, -1):
		_ripples[ri].t = float(_ripples[ri].t) + dt
		if float(_ripples[ri].t) >= 0.22:
			_ripples.remove_at(ri)
		needs_redraw = true

	var active_anim: bool = needs_redraw or _joy_finger != -1 or not _btn_fingers.is_empty() or (_in_cs() and float(game.cs_mode.reload_t) > 0.0) or (_in_royale() and (float(game.royale.reload_t) > 0.0 or float(game.royale.heal_cast) > 0.0)) or (not _in_cs() and not _in_vehicle() and (float(game.dodge_cooldown) > 0.0 or (game.duel != null and float(game.duel.wind) >= 100.0)))
	_redraw_acc += dt
	if size != _layout_size or active_anim or _redraw_acc >= 0.12:
		_redraw_acc = 0.0
		_rebuild_layout()
		queue_redraw()


func _has_drag_aim_held() -> bool:
	for info in _btn_fingers.values():
		if bool(info.get("drag_aim", false)):
			return true
	return false


func handle_input(event: InputEvent) -> bool:
	if not is_enabled():
		return false
	var show_game := wants_gameplay_controls()
	var show_back := wants_back_button()
	if not show_game and not show_back:
		return false

	# Swallow synthetic mouse events generated by emulate_mouse_from_touch during active gameplay
	if show_game and (event is InputEventMouseButton or event is InputEventMouseMotion):
		if event.device == InputEvent.DEVICE_ID_EMULATION:
			return true
		return false

	if event is InputEventScreenTouch:
		var st := event as InputEventScreenTouch
		_rebuild_layout()
		if show_back and not show_game:
			if st.pressed:
				var hit_b := _hit_button(st.position)
				if not hit_b.is_empty():
					AimAssist.haptic("tap")
					_on_button_down(String(hit_b.id))
					_on_button_up(String(hit_b.id), false)
					queue_redraw()
					return true
			return false
		if st.pressed:
			return _handle_touch_down(st.index, st.position)
		return _handle_touch_up(st.index)

	if event is InputEventScreenDrag and show_game:
		var sd := event as InputEventScreenDrag
		return _handle_touch_drag(sd.index, sd.position, sd.relative)

	return false


func _ui_scale() -> float:
	var h := maxf(size.y, get_viewport_rect().size.y)
	return clampf(h / 720.0, 0.72, 1.45)


func _safe_x() -> float:
	var base := roundf(22.0 * _ui_scale())
	if not OS.has_feature("mobile"):
		return base
	var win_sz := DisplayServer.window_get_size()
	if win_sz.x <= 0 or win_sz.y <= 0:
		return base
	var safe := DisplayServer.get_display_safe_area()
	var vp := size if size.x > 10.0 else get_viewport_rect().size
	var scale_x := vp.x / float(win_sz.x)
	var inset_l := maxf(0.0, float(safe.position.x)) * scale_x
	var inset_r := maxf(0.0, float(win_sz.x - safe.end.x)) * scale_x
	return maxf(base, roundf(minf(maxf(inset_l, inset_r), 84.0 * _ui_scale()) + 10.0 * _ui_scale()))


func _safe_y() -> float:
	return roundf(18.0 * _ui_scale())


func _joy_home() -> Vector2:
	var s := _ui_scale()
	var vp := size if size.x > 10.0 else get_viewport_rect().size
	return Vector2(_safe_x() + 126.0 * s, vp.y - _safe_y() - 168.0 * s)


func _joy_radius() -> float:
	return 76.0 * _ui_scale()


func _in_cs() -> bool:
	return game.cs_mode != null and game.cs_mode.active


func _in_royale() -> bool:
	return game.royale != null and game.royale.active


func _in_vehicle() -> bool:
	return not _in_cs() and (game.driving or game.boating)


func _rebuild_layout() -> void:
	var vp := size if size.x > 10.0 else get_viewport_rect().size
	_layout_size = vp
	_buttons.clear()
	var s := _ui_scale()
	var mx := _safe_x()
	var my := _safe_y()

	if wants_back_button() and not wants_gameplay_controls():
		_add_pill("back", "← 返回", Rect2(mx + 8.0 * s, my + 8.0 * s, 114.0 * s, 44.0 * s), Color("5ef6ff"), false)
		return

	if not wants_gameplay_controls():
		return

	var w := vp.x
	var h := vp.y

	if _in_cs():
		_build_cs_layout(w, h, s, mx, my)
	elif _in_vehicle():
		_build_vehicle_layout(w, h, s, mx, my)
	else:
		_build_world_layout(w, h, s, mx, my)


func _add_circle(id: String, label: String, center: Vector2, radius: float, accent: Color, active := false, drag_aim := false, sub := "", progress := -1.0, pulse := false) -> void:
	_buttons.append({
		"id": id,
		"label": label,
		"sub": sub,
		"center": center,
		"radius": radius,
		"rect": Rect2(center - Vector2.ONE * radius, Vector2.ONE * radius * 2.0),
		"kind": "circle",
		"accent": accent,
		"active": active,
		"drag_aim": drag_aim,
		"progress": progress,
		"pulse": pulse,
	})


func _add_pill(id: String, label: String, rect: Rect2, accent: Color, active := false, sub := "") -> void:
	_buttons.append({
		"id": id,
		"label": label,
		"sub": sub,
		"center": rect.get_center(),
		"radius": 0.0,
		"rect": rect,
		"kind": "pill",
		"accent": accent,
		"active": active,
		"drag_aim": false,
		"progress": -1.0,
		"pulse": false,
	})


func _build_cs_layout(w: float, h: float, s: float, mx: float, my: float) -> void:
	var cs: CSMatchState = game.cs_mode
	var top_y := my + 6.0 * s
	var pill_h := 36.0 * s
	var top_x := maxf(mx + 188.0 * s, 234.0 * s)
	_add_pill("pause", "暂停", Rect2(top_x, top_y, 62.0 * s, pill_h), Color("d6e8f8"))
	_add_pill("score", "战绩", Rect2(top_x + 68.0 * s, top_y, 62.0 * s, pill_h), Color("5ef6ff"), cs.scoreboard_open)
	_add_pill("cs_map", "换图", Rect2(top_x + 136.0 * s, top_y, 62.0 * s, pill_h), Color("ffd878"))
	_add_pill("gyro", AimAssist.GYRO_LABELS[assist.gyro_mode], Rect2(top_x, top_y + 42.0 * s, 74.0 * s, 32.0 * s), Color("72ffca"), assist.gyro_mode != AimAssist.GyroMode.OFF)

	if not cs.player_alive:
		var spec_y := h - my - 92.0 * s
		_add_pill("cs_spec", "切换视角", Rect2(w * 0.5 - 210.0 * s, spec_y, 130.0 * s, 48.0 * s), Color("5ef6ff"))
		_add_pill("cs_takeover", "接管 Bot", Rect2(w * 0.5 - 65.0 * s, spec_y, 130.0 * s, 48.0 * s), Color("72ffae"))
		_add_pill("cs_ff", "快进回合", Rect2(w * 0.5 + 80.0 * s, spec_y, 130.0 * s, 48.0 * s), Color("ffd878"))
		return

	var buy_x := w - mx - 104.0 * s
	if cs.rules.can_buy() and cs._in_buy_zone():
		_add_pill("cs_buy", "军械库", Rect2(buy_x, top_y + 74.0 * s, 100.0 * s, 44.0 * s), Color("ffd878"), true)
		_add_pill("cs_fullbuy", "一键全装", Rect2(buy_x, top_y + 126.0 * s, 100.0 * s, 40.0 * s), Color("72ffae"))
	if cs.rules.phase == CoreDefusalRules.Phase.FREEZE_BUY:
		_add_pill("cs_skip", "跳过冻结", Rect2(w * 0.5 - 68.0 * s, top_y + 132.0 * s, 136.0 * s, 40.0 * s), Color("5ef6ff"), true)

	_add_circle("fire_l", "开火", Vector2(mx + 64.0 * s, h - my - 304.0 * s), 34.0 * s, Color("ff6e54"), false, false)

	var rx := w - mx
	var by := h - my - 64.0 * s
	var wcfg := cs.weapon_cfg(cs.active_weapon_id)
	var is_scoped := bool(wcfg.get("scoped", false))
	var is_burst := bool(wcfg.get("burst", false)) and cs.active_slot in [1, 2]
	var alt_lbl := "开镜" if is_scoped else ("重击" if cs.active_slot == 3 else ("连发" if is_burst else ("轻抛" if cs.active_slot in [4, 5, 6, 7] else "右键")))
	var alt_act := cs.scoped_level > 0 or (is_burst and bool(cs._burst_modes.get(cs.active_weapon_id, false)))

	var e_lbl := "互动"
	var e_accent := Color("84f4ff")
	var e_hot := false
	if cs.rules.player_team == CoreDefusalRules.Team.T and cs.player_has_c4 and cs.rules.is_live_combat():
		e_lbl = "下包"
		e_accent = Color("ff8052")
		e_hot = true
	elif cs.rules.player_team == CoreDefusalRules.Team.CT and cs.rules.bomb_planted:
		e_lbl = "拆弹"
		e_accent = Color("62ffba")
		e_hot = true

	var rel_prog := -1.0
	if cs.reload_t > 0.0 and cs.reload_total > 0.01:
		rel_prog = clampf(1.0 - cs.reload_t / cs.reload_total, 0.0, 1.0)
	var mag_sub := ""
	if cs.active_slot in [1, 2]:
		var mag_cur := int(cs.ammo_mag.get(cs.active_weapon_id, 0))
		var mag_cap := int(wcfg.get("mag_size", 0))
		if mag_cap > 0:
			mag_sub = "%d/%d" % [mag_cur, mag_cap]

	_add_circle("fire", "开火", Vector2(rx - 134.0 * s, by - 118.0 * s), 52.0 * s, Color("ff6248"), false, true, "拖瞄")
	_add_circle("alt", alt_lbl, Vector2(rx - 44.0 * s, by - 216.0 * s), 35.0 * s, Color("5ef6ff"), alt_act)
	_add_circle("jump", "跳跃", Vector2(rx - 42.0 * s, by - 122.0 * s), 33.0 * s, Color("d4eeff"))
	_add_circle("crouch", "下蹲", Vector2(rx - 46.0 * s, by - 44.0 * s), 31.0 * s, Color("9ec6ff"), cs.player_crouching)
	_add_circle("reload", "换弹", Vector2(rx - 138.0 * s, by - 228.0 * s), 32.0 * s, Color("ffe278"), rel_prog >= 0.0, false, mag_sub, rel_prog)
	_add_circle("interact", e_lbl, Vector2(rx - 228.0 * s, by - 190.0 * s), 32.0 * s, e_accent, e_hot, false, "", -1.0, e_hot)
	_add_circle("drop", "丢枪", Vector2(rx - 236.0 * s, by - 96.0 * s), 26.0 * s, Color("b4c4d4"))

	var slots: Array[Dictionary] = [
		{"id": "slot_1", "lbl": "1 主", "s": 1, "ok": not String(cs.player_wallet.get("primary", "")).is_empty()},
		{"id": "slot_2", "lbl": "2 副", "s": 2, "ok": not String(cs.player_wallet.get("secondary", "")).is_empty()},
		{"id": "slot_3", "lbl": "3 刀", "s": 3, "ok": true},
		{"id": "slot_n", "lbl": "投掷", "s": 4, "ok": int(cs.player_wallet.get("he", 0)) + int(cs.player_wallet.get("flash", 0)) + int(cs.player_wallet.get("smoke", 0)) + int(cs.player_wallet.get("molly", 0)) > 0},
	]
	if cs.player_has_c4:
		slots.append({"id": "slot_8", "lbl": "C4", "s": 8, "ok": true})
	var sw := 64.0 * s
	var gap := 6.0 * s
	var total_w := slots.size() * sw + (slots.size() - 1) * gap
	var sx := w * 0.5 - total_w * 0.5
	var sy := h - my - 42.0 * s
	for item in slots:
		var is_cur := cs.active_slot == int(item.s) or (String(item.id) == "slot_n" and cs.active_slot in [4, 5, 6, 7])
		var col := Color("ff8052") if String(item.id) == "slot_8" else (Color("5ef6ff") if bool(item.ok) else Color("6c7c8e"))
		_add_pill(String(item.id), String(item.lbl), Rect2(sx, sy, sw, 36.0 * s), col, is_cur)
		sx += sw + gap


func _build_vehicle_layout(w: float, h: float, s: float, mx: float, my: float) -> void:
	var top_y := my + 6.0 * s
	var top_x := maxf(mx + 224.0 * s, 276.0 * s)
	_add_pill("pause", "暂停", Rect2(top_x, top_y, 66.0 * s, 36.0 * s), Color("d6e8f8"))
	_add_pill("map", "地图", Rect2(top_x + 72.0 * s, top_y, 66.0 * s, 36.0 * s), Color("5ef6ff"))
	if game.driving and not _in_royale() and not game.arena.visible and not game.party.active:
		_add_pill("radio", "电台", Rect2(top_x + 144.0 * s, top_y, 66.0 * s, 36.0 * s), Color("ffd878"))

	var rx := w - mx
	var by := h - my - 150.0 * s
	_add_circle("gas", "加速", Vector2(rx - 224.0 * s, by + 34.0 * s), 48.0 * s, Color("68ffae"))
	_add_circle("brake", "刹车", Vector2(rx - 322.0 * s, by + 44.0 * s), 38.0 * s, Color("ff6e5a"))
	_add_circle("nitro", "氮气", Vector2(rx - 52.0 * s, by - 58.0 * s), 38.0 * s, Color("5ef6ff"))
	_add_circle("interact", "下车" if game.driving else "离艇", Vector2(rx - 146.0 * s, by - 58.0 * s), 34.0 * s, Color("ffd878"))
	if game.driving:
		var aero: bool = bool(game.car.aero_mode)
		_add_circle("wings", "收翼" if aero else "飞翼", Vector2(rx - 234.0 * s, by - 72.0 * s), 31.0 * s, Color("a6b8ff"), aero)
		if aero:
			_add_circle("vtol_up", "上升", Vector2(rx - 52.0 * s, by - 144.0 * s), 32.0 * s, Color("6ef8ff"))
			_add_circle("vtol_down", "下降", Vector2(rx - 146.0 * s, by - 144.0 * s), 32.0 * s, Color("ffbe78"))
		else:
			_add_circle("drift", "漂移", Vector2(rx - 52.0 * s, by - 144.0 * s), 32.0 * s, Color("ffdc86"), bool(game.car.drifting))
			if not game.racing and game.hero.selected in [1, 3, 4, 5]:
				_add_circle("alt", "车枪", Vector2(rx - 146.0 * s, by - 144.0 * s), 29.0 * s, Color("ff8066"), game.aim)
		_add_circle("horn", "开火" if game.aim else "鸣笛", Vector2(mx + 64.0 * s, h - my - 304.0 * s), 32.0 * s, Color("ff6e54") if game.aim else Color("ffe278"))


func _build_world_layout(w: float, h: float, s: float, mx: float, my: float) -> void:
	var in_br := _in_royale()
	var top_y := my + 6.0 * s
	var top_x := maxf(mx + 224.0 * s, 276.0 * s)
	var pw := 58.0 * s
	var pg := 5.0 * s
	_add_pill("pause", "暂停", Rect2(top_x, top_y, pw, 34.0 * s), Color("d6e8f8"))
	_add_pill("map", "地图", Rect2(top_x + (pw + pg), top_y, pw, 34.0 * s), Color("5ef6ff"))
	var next_x := top_x + (pw + pg) * 2.0
	if in_br:
		_add_pill("br_bag", "背包", Rect2(next_x, top_y, pw, 34.0 * s), Color("ffd878"))
		next_x += pw + pg
		if not game.royale.car_wrecked and not game.royale.dropping:
			_add_pill("call_car", "召车", Rect2(next_x, top_y, pw, 34.0 * s), Color("72ffae"))
	elif not game.arena.visible and not game.party.active:
		_add_pill("call_car", "召艇" if game.swimming else "召车", Rect2(next_x, top_y, pw, 34.0 * s), Color("72ffae"))
		next_x += pw + pg
		if not game.swimming:
			_add_pill("garage", "改装", Rect2(next_x, top_y, pw, 34.0 * s), Color("ffd878"))
	# Place Gyro pill cleanly on row 2 directly below Pause so top row NEVER touches the center compass!
	_add_pill("gyro", AimAssist.GYRO_LABELS[assist.gyro_mode], Rect2(top_x, top_y + 40.0 * s, 74.0 * s, 30.0 * s), Color("72ffca"), assist.gyro_mode != AimAssist.GyroMode.OFF)

	# Left secondary fire button for PUBG/CODM 2-thumb shooting (BR & Open World ranged weapons)
	var is_ranged_ow: bool = (not in_br) and (int(game.hero.selected) in [1, 3, 4, 5])
	if (in_br and not game.royale.dropping) or is_ranged_ow:
		_add_circle("fire_l", "开火", Vector2(mx + 64.0 * s, h - my - 304.0 * s), 34.0 * s, Color("ff6e54"), false, false)

	var rx := w - mx
	var by := h - my - 150.0 * s
	var jump_lbl := "滑翔" if (game.gliding or (not game.grounded and not game.swimming and not game.climbing)) else ("上浮" if game.swimming else ("蹬墙" if game.climbing else "跳跃"))
	var alt_lbl := "弹反" if (not in_br and game.hero.selected in [0, 2]) else ("开镜" if in_br else "瞄准")
	var hint_txt: String = game.world_interact_hint() if game.has_method("world_interact_hint") else ""
	if in_br and hint_txt.is_empty() and game.royale.has_method("nearest_unopened_crate_prompt"):
		hint_txt = String(game.royale.nearest_unopened_crate_prompt())
	var has_hint: bool = (not hint_txt.is_empty()) or int(game.can_light()) >= 0 or bool(game.riding)
	var e_lbl := AimAssist.interact_label(hint_txt, game)

	var crouch_lbl := "下潜" if game.swimming else ("滑盾" if (not in_br and not game.grounded and not game.climbing and not game.riding and not game.arena.visible) else ("匍匐" if game.prone else "蹲伏"))
	var crouch_sub := "长按趴" if (not game.swimming and game.grounded and not game.prone and not game.riding) else ""
	var crouch_prog := -1.0
	for info_c in _btn_fingers.values():
		if String(info_c.id) == "crouch" and float(info_c.get("down_t", 0.0)) > 0.04 and not bool(info_c.get("long_fired", false)):
			crouch_prog = clampf(float(info_c.down_t) / 0.32, 0.0, 1.0)

	var dash_prog := clampf(1.0 - float(game.dodge_cooldown) / maxf(0.01, float(game.DASH_COOLDOWN)), 0.0, 1.0) if float(game.dodge_cooldown) > 0.01 else -1.0
	var dash_ok: bool = float(game.stamina) >= float(game.DASH_COST) and float(game.dodge_cooldown) <= 0.01

	_add_circle("fire", "攻击" if (not in_br and game.hero.selected in [0, 2]) else "开火", Vector2(rx - 224.0 * s, by + 34.0 * s), 50.0 * s, Color("ff6c52"), false, true, "拖瞄")
	_add_circle("jump", jump_lbl, Vector2(rx - 52.0 * s, by - 58.0 * s), 36.0 * s, Color("d8f2ff"), game.gliding)
	_add_circle("alt", alt_lbl, Vector2(rx - 146.0 * s, by - 58.0 * s), 34.0 * s, Color("5ef6ff"), game.aim)
	_add_circle("dash", "瞬步", Vector2(rx - 234.0 * s, by - 72.0 * s), 32.0 * s, Color("72ffca") if dash_ok else Color("6e8896"), false, false, "", dash_prog)
	_add_circle("crouch", crouch_lbl, Vector2(rx - 314.0 * s, by - 22.0 * s), 30.0 * s, Color("9ec6ff"), game.crouching or game.prone or game.shield_surfing, false, crouch_sub, crouch_prog)
	_add_circle("interact", e_lbl, Vector2(rx - 314.0 * s, by + 64.0 * s), 32.0 * s, Color("ffd878") if has_hint else Color("8cc8dc"), has_hint, false, "", -1.0, has_hint)

	if in_br:
		var br = game.royale
		var br_rel_prog := clampf(1.0 - float(br.reload_t) / maxf(0.01, float(br.reload_total)), 0.0, 1.0) if float(br.reload_t) > 0.01 else -1.0
		_add_circle("reload", "换弹", Vector2(rx - 146.0 * s, by - 144.0 * s), 29.0 * s, Color("ffe278"), br_rel_prog >= 0.0, false, "", br_rel_prog)
		var heal_prog := clampf(1.0 - float(br.heal_cast) / maxf(0.01, float(br.heal_total)), 0.0, 1.0) if float(br.heal_cast) > 0.01 else -1.0
		var need_heal: bool = int(br.medkits) > 0 and (float(game.hp) < 76.0 or float(br.shield) < 48.0)
		_add_circle("br_heal", "医疗", Vector2(rx - 52.0 * s, by - 144.0 * s), 30.0 * s, Color("68ffce") if int(br.medkits) > 0 else Color("6c7c8e"), heal_prog >= 0.0 or need_heal, false, "×%d" % int(br.medkits), heal_prog, need_heal)
		var nade_cnt: int = int(br.grenades) + int(br.smokes)
		_add_circle("br_nade", "投掷", Vector2(rx - 234.0 * s, by - 150.0 * s), 28.0 * s, Color("ff9e58") if nade_cnt > 0 else Color("6c7c8e"), false, false, "×%d" % nade_cnt)
		if game.aim and not br.dropping:
			var lean_d: int = int(game.lean_dir)
			_add_circle("lean_l", "左探", Vector2(rx - 388.0 * s, by - 96.0 * s), 27.0 * s, Color("5ef6ff"), lean_d < 0)
			_add_circle("lean_r", "右探", Vector2(rx - 318.0 * s, by - 96.0 * s), 27.0 * s, Color("5ef6ff"), lean_d > 0)
		_add_pill("w_next", "切枪械", Rect2(w * 0.5 - 98.0 * s, h - my - 42.0 * s, 96.0 * s, 36.0 * s), Color("5ef6ff"))
		_add_pill("prone", "起身" if game.prone else "卧倒", Rect2(w * 0.5 + 6.0 * s, h - my - 42.0 * s, 84.0 * s, 36.0 * s), Color("9ec6ff"), game.prone)
	else:
		# Open World Ultimate (天风破) with live 0..100% radial energy charge ring!
		if not game.swimming and game.duel != null:
			var wind_pct := clampf(float(game.duel.wind) / 100.0, 0.0, 1.0)
			var ult_ready := wind_pct >= 0.999
			_add_circle("ult", "天风破", Vector2(rx - 52.0 * s, by - 144.0 * s), 33.0 * s, Color("ffdc72") if ult_ready else Color("8aa8bc"), ult_ready, false, "满能" if ult_ready else ("%d%%" % floori(wind_pct * 100.0)), wind_pct, ult_ready)
		if not game.swimming and not game.arena.visible and game.chemistry != null and int(game.chemistry.grenades) > 0:
			_add_circle("ow_grenade", "手雷", Vector2(rx - 146.0 * s, by - 144.0 * s), 28.0 * s, Color("ff9e58"), false, false, "×%d" % int(game.chemistry.grenades))
		_add_pill("w_prev", "◀ 武器", Rect2(mx + 220.0 * s, h - my - 44.0 * s, 86.0 * s, 36.0 * s), Color("5ef6ff"))
		_add_pill("w_next", "武器 ▶", Rect2(mx + 312.0 * s, h - my - 44.0 * s, 86.0 * s, 36.0 * s), Color("5ef6ff"))


func _hit_button(pos: Vector2) -> Dictionary:
	for b in _buttons:
		if String(b.kind) == "circle":
			var c: Vector2 = b.center
			var r: float = float(b.radius) * 1.14
			if pos.distance_squared_to(c) <= r * r:
				return b
		else:
			var rc: Rect2 = b.rect
			if rc.grow(5.0).has_point(pos):
				return b
	return {}


func _spawn_ripple(pos: Vector2, r_max: float, col: Color) -> void:
	if _ripples.size() >= 6:
		_ripples.pop_front()
	_ripples.append({"pos": pos, "r_max": r_max, "t": 0.0, "col": col})


func _handle_touch_down(finger: int, pos: Vector2) -> bool:
	var btn := _hit_button(pos)
	if not btn.is_empty():
		var bid := String(btn.id)
		_btn_fingers[finger] = {
			"id": bid,
			"last_pos": pos,
			"drag_aim": bool(btn.get("drag_aim", false)),
			"down_t": 0.0,
			"long_fired": false,
		}
		_pressed_ids[bid] = true
		_btn_scales[bid] = 0.89
		var r_max := (float(btn.radius) * 1.48) if String(btn.kind) == "circle" else (maxf((btn.rect as Rect2).size.x, (btn.rect as Rect2).size.y) * 0.62)
		_spawn_ripple(btn.center, r_max, btn.accent)
		if bool(btn.get("drag_aim", false)):
			assist.begin_look()
		AimAssist.haptic("fire" if bid in ["fire", "fire_l"] else ("heavy" if bid == "ult" else "tap"))
		_on_button_down(bid)
		queue_redraw()
		return true

	var vp := _layout_size if _layout_size.x > 10.0 else get_viewport_rect().size
	if pos.x < vp.x * 0.44 and pos.y > vp.y * 0.22 and _joy_finger == -1:
		cancel_auto_run()
		var r := _joy_radius()
		_joy_finger = finger
		_joy_center = Vector2(clampf(pos.x, r + 18.0, vp.x * 0.40), clampf(pos.y, vp.y * 0.34, vp.y - r - 18.0))
		_joy_knob = _joy_center
		_update_joystick(pos)
		queue_redraw()
		return true

	if _look_finger == -1:
		_look_finger = finger
		_look_last = pos
		assist.begin_look()
		return true

	return false


func _handle_touch_drag(finger: int, pos: Vector2, rel: Vector2) -> bool:
	if finger == _joy_finger:
		_update_joystick(pos)
		queue_redraw()
		return true

	if finger == _look_finger:
		var delta := pos - _look_last
		_look_last = pos
		if delta.length_squared() <= 0.0001:
			delta = rel
		_apply_camera_look(delta)
		return true

	if _btn_fingers.has(finger):
		var info: Dictionary = _btn_fingers[finger]
		if bool(info.get("drag_aim", false)):
			var prev: Vector2 = info.last_pos
			info.last_pos = pos
			var delta := pos - prev
			if delta.length_squared() > 0.0001:
				_apply_camera_look(delta)
		return true

	return false


func _handle_touch_up(finger: int) -> bool:
	if finger == _joy_finger:
		var lock_now := _auto_run_hover and not _in_cs() and not _in_vehicle()
		_joy_finger = -1
		_auto_run_hover = false
		if lock_now:
			_auto_run = true
			_joy_vec = Vector2(0.0, -1.0)
			game.touch_move = _joy_vec
			game.keys[KEY_SHIFT] = true
			_joy_sprint_owned = true
			AimAssist.haptic("hit")
		else:
			_joy_vec = Vector2.ZERO
			game.touch_move = Vector2.ZERO
			if _joy_sprint_owned or _joy_walk_owned:
				game.keys.erase(KEY_SHIFT)
				_joy_sprint_owned = false
				_joy_walk_owned = false
		queue_redraw()
		return true

	if finger == _look_finger:
		_look_finger = -1
		var scoped: bool = (int(game.cs_mode.scoped_level) > 0) if _in_cs() else bool(game.aim)
		assist.end_look(_in_cs(), scoped)
		return true

	if _btn_fingers.has(finger):
		var info: Dictionary = _btn_fingers[finger]
		var bid := String(info.id)
		var long_fired := bool(info.get("long_fired", false))
		_btn_fingers.erase(finger)
		var still_held := false
		for other in _btn_fingers.values():
			if String(other.id) == bid:
				still_held = true
				break
		if not still_held:
			_pressed_ids.erase(bid)
			_on_button_up(bid, long_fired)
		queue_redraw()
		return true

	return false


func _update_joystick(pos: Vector2) -> void:
	var r := _joy_radius()
	var vp := _layout_size if _layout_size.x > 10.0 else get_viewport_rect().size
	var d := pos - _joy_center
	var mag := d.length()

	# Slide-up Auto-Run Lock zone (Open World & BR, Genshin / PUBG Mobile standard!)
	var can_autorun: bool = (not _in_cs()) and (not _in_vehicle()) and (not bool(game.crouching)) and (not bool(game.prone))
	var prev_hover := _auto_run_hover
	_auto_run_hover = can_autorun and mag > r * 1.32 and (d.y / maxf(mag, 1.0)) < -0.76
	if _auto_run_hover and not prev_hover:
		AimAssist.haptic("tick")

	# Soft-follow floating base when dragging outside outer rim (except while hovering auto-run lock!)
	if mag > r * 1.12 and not _auto_run_hover:
		var excess := mag - r * 1.12
		var dir := d / mag
		var next_c := _joy_center + dir * (excess * 0.45)
		_joy_center = Vector2(clampf(next_c.x, r + 16.0, vp.x * 0.41), clampf(next_c.y, vp.y * 0.32, vp.y - r - 16.0))
		d = pos - _joy_center
		mag = d.length()

	if mag > r:
		d = d * (r / mag)
		mag = r
	_joy_knob = _joy_center + d
	var norm := d / maxf(r, 1.0)
	if norm.length() < 0.09:
		_joy_vec = Vector2.ZERO
	else:
		# Remap deadzone smoothly [0.09..1.0] -> [0.0..1.0] for crisp micro-stepping
		var remapped := clampf((norm.length() - 0.09) / 0.91, 0.0, 1.0)
		_joy_vec = norm.normalized() * remapped
	game.touch_move = _joy_vec

	if _in_cs():
		var len_v := _joy_vec.length()
		var want_walk := len_v >= 0.06 and len_v < 0.56
		if want_walk and not _joy_walk_owned:
			AimAssist.haptic("tick")
		if want_walk:
			game.keys[KEY_SHIFT] = true
			_joy_walk_owned = true
		elif _joy_walk_owned:
			game.keys.erase(KEY_SHIFT)
			_joy_walk_owned = false
	elif not _in_vehicle():
		var want_sprint: bool = _joy_vec.length() > 0.85 and _joy_vec.y < -0.50 and not bool(game.crouching) and not bool(game.prone)
		if want_sprint and not _joy_sprint_owned:
			AimAssist.haptic("tick")
		if want_sprint:
			game.keys[KEY_SHIFT] = true
			_joy_sprint_owned = true
		elif _joy_sprint_owned:
			game.keys.erase(KEY_SHIFT)
			_joy_sprint_owned = false


func _apply_camera_look(delta: Vector2) -> void:
	if not is_instance_valid(game) or delta.is_zero_approx():
		return
	var slowdown := assist.compute_slowdown(game)
	var shaped := assist.filter_and_shape_delta(delta, _ui_scale(), slowdown)
	if shaped.is_zero_approx():
		return
	_apply_raw_look_rad(shaped, true)


func _apply_raw_look_rad(d: Vector2, apply_sway: bool) -> void:
	if _in_cs():
		var cs: CSMatchState = game.cs_mode
		if cs.buy_menu_open or cs.map_picker_open or not cs.player_alive:
			return
		var z_mul: float = [1.0, 0.38 * cs.scope_sens_mul, 0.16 * cs.scope_sens_mul][clampi(cs.scoped_level, 0, 2)]
		var sens: float = float(game.sensitivity)
		_apply_angular_offset(-d.x * sens * z_mul, -d.y * sens * z_mul)
		if apply_sway and is_instance_valid(cs.viewmodel):
			cs.viewmodel.add_sway(d)
		return
	var look_delta: Vector2 = d * float(game.sensitivity) * (0.61 if game.aim else 1.0)
	_apply_angular_offset(-look_delta.x, -look_delta.y)


func _apply_angular_offset(dyaw: float, dpitch: float) -> void:
	if _in_cs():
		var cs: CSMatchState = game.cs_mode
		if cs.buy_menu_open or cs.map_picker_open or not cs.player_alive:
			return
		cs.player_yaw = wrapf(cs.player_yaw + dyaw, -PI, PI)
		cs.player_pitch = clampf(cs.player_pitch + dpitch, -1.44, 1.44)
		if is_instance_valid(cs.fp_cam):
			cs.fp_cam.rotation = Vector3(
				clampf(cs.player_pitch + cs.recoil_vis.x + cs.recoil_climb.x, -1.46, 1.46),
				cs.player_yaw + cs.recoil_vis.y + cs.recoil_climb.y,
				cs.recoil_vis.z
			)
		return
	game.yaw = wrapf(game.yaw + dyaw, -PI, PI)
	game.pitch = clampf(game.pitch + dpitch, -1.16, 0.71)
	game.look_tick = Engine.get_physics_frames()
	game.mouse_idle = 0.0
	if not game.hide_ui and game.hud and game.hud.markers:
		game.hud.markers.queue_redraw()


func _send_key(key: Key, pressed: bool) -> void:
	var ev := InputEventKey.new()
	ev.physical_keycode = key
	ev.keycode = key
	ev.pressed = pressed
	ev.echo = false
	SkywakeInputRouter.handle_input(game, ev)


func _send_mouse_btn(btn: MouseButton, pressed: bool) -> void:
	var ev := InputEventMouseButton.new()
	ev.button_index = btn
	ev.pressed = pressed
	ev.device = 0
	SkywakeInputRouter.handle_input(game, ev)


func _trigger_prone_toggle() -> void:
	cancel_auto_run()
	SkywakeTacticalPosture.toggle_prone(game)


func _on_button_down(bid: String) -> void:
	match bid:
		"back", "pause":
			_send_key(KEY_ESCAPE, true)
		"map":
			_send_key(KEY_M, true)
		"garage":
			_send_key(KEY_Z, true)
		"radio":
			_send_key(KEY_X, true)
		"gyro":
			assist.gyro_mode = (assist.gyro_mode + 1) % 3
			if game and game.has_method("notify"):
				game.notify("陀螺仪瞄准：" + ["已关闭", "仅开镜启用", "全程启用"][assist.gyro_mode], 1.6)
		"call_car":
			_send_key(KEY_V, true)
		"br_bag":
			_send_key(KEY_I, true)
		"score":
			if _in_cs():
				game.cs_mode.scoreboard_open = not game.cs_mode.scoreboard_open
				game.cs_mode.mark_hud_dirty()
		"cs_map":
			_send_key(KEY_F6, true)
		"cs_buy":
			_send_key(KEY_B, true)
		"cs_fullbuy":
			_send_key(KEY_F4, true)
		"cs_skip":
			_send_key(KEY_SPACE, true)
		"cs_spec":
			_send_key(KEY_SPACE, true)
		"cs_takeover":
			_send_key(KEY_E, true)
		"cs_ff":
			_send_key(KEY_F, true)
		"fire", "fire_l":
			# Mobile auto-reload comfort when tapping Fire on empty mag in CS 5v5
			if _in_cs():
				var cs: CSMatchState = game.cs_mode
				if cs.active_slot in [1, 2] and cs.reload_t <= 0.0 and int(cs.ammo_mag.get(cs.active_weapon_id, 1)) <= 0 and int(cs.ammo_reserve.get(cs.active_weapon_id, 0)) > 0:
					_send_key(KEY_R, true)
					return
			game.touch_fire_held = true
			_send_mouse_btn(MOUSE_BUTTON_LEFT, true)
		"alt":
			if _in_cs():
				_send_mouse_btn(MOUSE_BUTTON_RIGHT, true)
			elif _in_vehicle():
				_send_mouse_btn(MOUSE_BUTTON_RIGHT, not game.aim)
			elif not _in_royale() and game.hero.selected in [0, 2]:
				_send_mouse_btn(MOUSE_BUTTON_RIGHT, true)
			else:
				_send_mouse_btn(MOUSE_BUTTON_RIGHT, not game.aim)
		"jump":
			_jump_ground_tap = (not _in_cs() and not _in_vehicle() and game.grounded and not game.swimming and not game.climbing)
			_send_key(KEY_SPACE, true)
		"crouch":
			if _in_cs():
				game.cs_mode.crouch_toggle = true
				_cs_touch_crouch = not game.cs_mode._crouch_toggled
				game.cs_mode._crouch_toggled = _cs_touch_crouch
			elif game.swimming:
				game.keys[KEY_C] = true
			elif not game.grounded:
				# Mid-air Shield Surf in Open World triggers immediately!
				_send_key(KEY_CTRL, true)
			# Grounded Open World / BR crouch triggers on short release (<0.32s) so long-press cleanly enters Prone!
		"prone":
			_trigger_prone_toggle()
		"dash":
			_send_key(KEY_Q, true)
		"ult":
			_send_key(KEY_F, true)
		"ow_grenade":
			_send_key(KEY_X, true)
		"br_heal":
			_send_key(KEY_X, true)
		"br_nade":
			_send_key(KEY_C, true)
		"lean_l":
			_send_key(KEY_Q, true)
		"lean_r":
			_send_key(KEY_E, true)
		"reload":
			_send_key(KEY_R, true)
		"interact":
			_send_key(KEY_E, true)
		"drop":
			_send_key(KEY_G, true)
		"gas":
			game.touch_throttle = 1.0
		"brake":
			game.touch_throttle = -1.0
			if game.driving and not game.car.aero_mode and absf(game.car.speed) > 10.0:
				game.keys[KEY_SPACE] = true
		"drift", "vtol_up":
			game.keys[KEY_SPACE] = true
		"vtol_down":
			game.keys[KEY_Q] = true
		"nitro":
			game.keys[KEY_SHIFT] = true
		"wings":
			_send_key(KEY_F, true)
		"horn":
			if game.aim:
				game.touch_fire_held = true
			_send_mouse_btn(MOUSE_BUTTON_LEFT, true)
		"slot_1":
			_send_key(KEY_1, true)
		"slot_2":
			_send_key(KEY_2, true)
		"slot_3":
			_send_key(KEY_3, true)
		"slot_8":
			_send_key(KEY_8, true)
		"slot_n":
			if _in_cs():
				_cycle_cs_grenade()
		"w_prev":
			_cycle_world_weapon(-1)
		"w_next":
			_cycle_world_weapon(1)


func _on_button_up(bid: String, long_fired: bool) -> void:
	match bid:
		"fire", "fire_l":
			game.touch_fire_held = false
			_send_mouse_btn(MOUSE_BUTTON_LEFT, false)
		"alt":
			if _in_cs():
				_send_mouse_btn(MOUSE_BUTTON_RIGHT, false)
			elif not _in_vehicle() and not _in_royale() and game.hero.selected in [0, 2]:
				_send_mouse_btn(MOUSE_BUTTON_RIGHT, false)
		"jump":
			_jump_ground_tap = false
			_send_key(KEY_SPACE, false)
		"crouch":
			if game.swimming:
				game.keys.erase(KEY_C)
			elif not _in_cs() and not _in_vehicle() and game.grounded and not long_fired:
				cancel_auto_run()
				_send_key(KEY_CTRL, true)
				_send_key(KEY_CTRL, false)
		"interact":
			_send_key(KEY_E, false)
		"gas":
			if game.touch_throttle > 0.0:
				game.touch_throttle = 0.0
		"brake":
			if game.touch_throttle < 0.0:
				game.touch_throttle = 0.0
			if not _pressed_ids.has("drift") and not _pressed_ids.has("vtol_up"):
				game.keys.erase(KEY_SPACE)
		"drift", "vtol_up":
			game.keys.erase(KEY_SPACE)
		"vtol_down":
			game.keys.erase(KEY_Q)
		"nitro":
			if not _joy_sprint_owned and not _joy_walk_owned:
				game.keys.erase(KEY_SHIFT)
		"horn":
			game.touch_fire_held = false
			_send_mouse_btn(MOUSE_BUTTON_LEFT, false)


func _cycle_cs_grenade() -> void:
	var cs: CSMatchState = game.cs_mode
	var slots := [4, 5, 6, 7]
	var keys_w := ["he", "flash", "smoke", "molly"]
	var start_i := slots.find(cs.active_slot)
	for off in range(1, 5):
		var idx := (start_i + off) % 4
		if int(cs.player_wallet.get(keys_w[idx], 0)) > 0:
			cs.select_slot(slots[idx])
			return


func _cycle_world_weapon(step: int) -> void:
	if _in_royale():
		var cur_s: int = game.royale.inv.active_slot
		for off in range(1, 6):
			var nxt_s := posmod(cur_s - 1 + off * step, 5) + 1
			if game.royale.equip_br_slot(nxt_s):
				return
		return
	var n: int = game.Avatar.NAMES.size()
	game.equip(posmod(game.hero.selected + step, n))


func _draw() -> void:
	if not visible or not is_enabled():
		return
	var font := ThemeDB.fallback_font
	var s := _ui_scale()
	var pulse_wave := 0.5 + 0.5 * sin(_anim_t * 5.6)

	# Draw virtual joystick & Auto-Run Lock target during active gameplay
	if wants_gameplay_controls() and not (_in_cs() and not game.cs_mode.player_alive):
		var jc := _joy_center if _joy_finger != -1 else _joy_home()
		var jr := _joy_radius()
		var knob := _joy_knob if _joy_finger != -1 else (jc + Vector2(0.0, -jr * 0.92) if _auto_run else jc)
		var active_j := _joy_finger != -1 or _auto_run
		var rim_col := Color("72ffca", 0.88) if _auto_run else Color(0.38, 0.96, 1.0, 0.76 if active_j else 0.34)
		draw_circle(jc, jr, Color(0.05, 0.09, 0.15, 0.38 if active_j else 0.24))
		draw_arc(jc, jr, 0.0, TAU, 48, rim_col, 2.2 * s, true)
		if _in_cs():
			draw_arc(jc, jr * 0.56, 0.0, TAU, 36, Color(0.76, 0.92, 1.0, 0.24), 1.3 * s, true)
		elif not _in_vehicle() and active_j and not _auto_run:
			# Subtle top sprint arc & Auto-Run Lock node above joystick!
			draw_arc(jc, jr, -PI * 0.72, -PI * 0.28, 16, Color("72ffca", 0.72), 3.0 * s, true)
			if not game.crouching and not game.prone:
				var lock_c := jc + Vector2(0.0, -jr * 1.36)
				var lock_r := (20.0 if _auto_run_hover else 15.0) * s
				var lock_col := Color("72ffca") if _auto_run_hover else Color(0.72, 0.92, 1.0, 0.55)
				draw_circle(lock_c, lock_r, Color(0.05, 0.18, 0.22, 0.76 if _auto_run_hover else 0.42))
				draw_arc(lock_c, lock_r, 0.0, TAU, 24, lock_col, (2.4 if _auto_run_hover else 1.5) * s, true)
				var lfs := roundi(10.5 * s)
				var ltxt := "松手锁" if _auto_run_hover else "自动跑"
				var ltw := font.get_string_size(ltxt, HORIZONTAL_ALIGNMENT_LEFT, -1, lfs).x
				draw_string(font, lock_c + Vector2(-ltw * 0.5, lfs * 0.36), ltxt, HORIZONTAL_ALIGNMENT_LEFT, -1, lfs, Color.WHITE if _auto_run_hover else lock_col)
		var knob_r := 28.0 * s
		var knob_col := Color("72ffca", 0.92) if _auto_run else (Color(0.45, 0.96, 1.0, 0.88) if active_j else Color(0.78, 0.92, 1.0, 0.45))
		draw_circle(knob, knob_r, Color(0.10, 0.18, 0.28, 0.72 if active_j else 0.46))
		draw_arc(knob, knob_r, 0.0, TAU, 32, knob_col, 2.4 * s, true)
		if _auto_run:
			var afs := roundi(12.5 * s)
			var atxt := "自动奔跑 · 轻触取消"
			var atw := font.get_string_size(atxt, HORIZONTAL_ALIGNMENT_LEFT, -1, afs).x
			draw_string(font, jc + Vector2(-atw * 0.5, -jr - 10.0 * s), atxt, HORIZONTAL_ALIGNMENT_LEFT, -1, afs, Color("72ffca"))
		elif _joy_sprint_owned:
			var sp_fs := roundi(12.0 * s)
			draw_string(font, jc + Vector2(-18.0 * s, -jr - 8.0 * s), "疾跑", HORIZONTAL_ALIGNMENT_LEFT, -1, sp_fs, Color("72ffca"))
		elif _joy_walk_owned:
			var wk_fs := roundi(12.0 * s)
			draw_string(font, jc + Vector2(-18.0 * s, -jr - 8.0 * s), "静步", HORIZONTAL_ALIGNMENT_LEFT, -1, wk_fs, Color("a6dcff"))

	# Draw expanding tap ripples
	for rp in _ripples:
		var prog := clampf(float(rp.t) / 0.22, 0.0, 1.0)
		var col_r: Color = rp.col
		var rad_r := lerpf(float(rp.r_max) * 0.52, float(rp.r_max), 1.0 - pow(1.0 - prog, 2.0))
		draw_arc(rp.pos, rad_r, 0.0, TAU, 32, Color(col_r.r, col_r.g, col_r.b, (1.0 - prog) * 0.72), 2.2 * s, true)

	# Draw action buttons with 60Hz press-scale bounce & radial progress rings
	for b in _buttons:
		var bid := String(b.id)
		var is_down := _pressed_ids.has(bid)
		var is_act := bool(b.active)
		var is_pulse := bool(b.get("pulse", false))
		var sc := float(_btn_scales.get(bid, 1.0))
		var accent: Color = b.accent
		var fill := Color(accent.r, accent.g, accent.b, 0.36) if is_down else (Color(accent.r * 0.48, accent.g * 0.48, accent.b * 0.48, 0.50 + (0.12 * pulse_wave if is_pulse else 0.0)) if is_act else Color(0.05, 0.09, 0.15, 0.44))
		var rim := Color(accent.r, accent.g, accent.b, 0.98 if (is_down or is_act) else 0.64)
		var lbl := String(b.label)
		var sub := String(b.sub)
		var prog := float(b.get("progress", -1.0))

		if String(b.kind) == "circle":
			var c: Vector2 = b.center
			var r: float = float(b.radius) * sc
			if is_pulse:
				draw_arc(c, r + (3.5 + 3.0 * pulse_wave) * s, 0.0, TAU, 36, Color(accent.r, accent.g, accent.b, 0.42 * (1.0 - pulse_wave * 0.5)), 2.2 * s, true)
			draw_circle(c, r, fill)
			draw_arc(c, r, 0.0, TAU, 36, rim, (2.6 if is_down else 2.0) * s, true)
			if prog >= 0.0 and prog <= 1.0:
				draw_arc(c, r - 3.0 * s, -PI * 0.5, -PI * 0.5 + TAU * prog, 32, Color(accent.r, accent.g, accent.b, 0.95), 3.4 * s, true)
			var fs := roundi(clampf(r * 0.40, 11.0, 21.0))
			var tw := font.get_string_size(lbl, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
			var ly := c.y + fs * 0.34 - (4.0 * s if not sub.is_empty() else 0.0)
			draw_string(font, Vector2(c.x - tw * 0.5, ly), lbl, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color.WHITE)
			if not sub.is_empty():
				var sfs := roundi(11.0 * s)
				var stw := font.get_string_size(sub, HORIZONTAL_ALIGNMENT_LEFT, -1, sfs).x
				draw_string(font, Vector2(c.x - stw * 0.5, c.y + r * 0.56), sub, HORIZONTAL_ALIGNMENT_LEFT, -1, sfs, Color(accent.lightened(0.25), 0.96))
		else:
			var rc0: Rect2 = b.rect
			var sz_s := rc0.size * sc
			var rc := Rect2(rc0.get_center() - sz_s * 0.5, sz_s)
			if _pill_sb == null:
				_pill_sb = StyleBoxFlat.new()
			_pill_sb.bg_color = fill
			_pill_sb.border_color = rim
			_pill_sb.set_border_width_all(maxi(1, roundi(1.6 * s)))
			_pill_sb.set_corner_radius_all(roundi(10.0 * s))
			draw_style_box(_pill_sb, rc)
			var pfs := roundi(13.0 * s * sc)
			var ptw := font.get_string_size(lbl, HORIZONTAL_ALIGNMENT_LEFT, -1, pfs).x
			draw_string(font, Vector2(rc.position.x + (rc.size.x - ptw) * 0.5, rc.position.y + rc.size.y * 0.5 + pfs * 0.36), lbl, HORIZONTAL_ALIGNMENT_LEFT, -1, pfs, Color.WHITE)
