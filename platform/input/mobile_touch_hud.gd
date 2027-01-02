class_name MobileTouchHUD
extends Control
## Layer 3 Commercial Mobile Multi-Touch Overlay Controller (games/skywake/mobile_touch_hud.gd)
## Benchmarked against Genshin Impact / Wuthering Waves + PUBG Mobile / CODM:
## - Dynamic soft-follow floating left joystick + slide-up Auto-Run Lock + haptic ticks
## - Commercial non-linear look curve, anti-jerk, flick inertia, Dual-Layer Aim Assist & Gyro
## - ARPG feel: Hold-to-Heavy Attack, Airborne Plunge Strike, Melee Soft Auto-Turn & Parry/Counter Flash Cues
## - FPS feel: Sniper Quick-Scope Release-to-Fire (AWP / BR 8x) with Cancel zone + Auto-Reload + C4 Detonate
## - Companion MobileTouchOverlays: Live Touch Settings Drawer, Map Pinch-Zoom, NPC/Phone taps & Universal Modal Close

const AimAssist = preload("res://platform/input/mobile_aim_assist.gd")
const TouchOverlays = preload("res://platform/input/mobile_touch_overlays.gd")

var game: Node
var assist := AimAssist.new()
var overlays := TouchOverlays.new()

var _joy_finger := -1
var _joy_center := Vector2.ZERO
var _joy_knob := Vector2.ZERO
var _joy_vis_center := Vector2.ZERO
var _joy_vis_knob := Vector2.ZERO
var _joy_vec := Vector2.ZERO
var _joy_sprint_owned := false
var _joy_walk_owned := false
var _auto_run := false
var _auto_run_hover := false

var _look_finger := -1
var _look_last := Vector2.ZERO

var _btn_fingers := {} # finger_id: int -> {id, last_pos, drag_aim, down_t, long_fired}
var _pressed_ids := {}
var _buttons: Array[Dictionary] = []
var _layout_size := Vector2.ZERO
var _redraw_acc := 0.0
var _layout_acc := 0.0
var _cue_acc := 0.0
var _anim_t := 0.0
var _cs_touch_crouch := false
var _prev_cs_alive := true
var _jump_ground_tap := false
var _sniper_quick_scope := false
var _sniper_cancel_hover := false
var _sniper_release_timer := 0.0
var _hybrid_ads_active := false
var _auto_firing := false
var _wheel_finger := -1
var _emu_block_until := 0
var _prev_hit_mark := 0.0
var _prev_hs_mark := 0.0
var _prev_shield_crack := 0.0
var _sound_cues: Array[Dictionary] = []
var _pill_sb: StyleBoxFlat = null
var _btn_scales := {}
var _ripples: Array[Dictionary] = []

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	visible = false
	_pill_sb = StyleBoxFlat.new()

func is_enabled() -> bool: return game != null and game.mobile_ui
func is_auto_running() -> bool: return _auto_run
func trigger_warmup(label: String) -> void: overlays.trigger_warmup(label); visible = true; queue_redraw()

func wants_gameplay_controls() -> bool:
	if not is_enabled() or not is_instance_valid(game) or overlays.settings_open or overlays.edit_layout_open or overlays.warmup_t > 0.0 or game.mode != game.Mode.PLAY: return false
	if game.photo_mode or game.wheel_open or bool(game.npc_menu.get("active", false)): return false
	if game.missions and game.missions.phone_open: return false
	if game.royale and game.royale.active and game.royale.inventory_open: return false
	if game.cs_mode and game.cs_mode.active and (game.cs_mode.buy_menu_open or game.cs_mode.map_picker_open or game.cs_mode.scoreboard_open or game.cs_mode.rules.phase == CoreDefusalRules.Phase.MATCH_OVER): return false
	return true

func wants_back_button() -> bool:
	return is_enabled() and is_instance_valid(game) and not overlays.settings_open and not overlays.edit_layout_open and overlays.warmup_t <= 0.0 and overlays.is_modal_close_needed(game)

func cancel_auto_run() -> void:
	if not _auto_run: return
	_auto_run = false; _auto_run_hover = false
	if is_instance_valid(game):
		if _joy_finger == -1: game.touch_move = Vector2.ZERO
		if _joy_sprint_owned: game.touch_sprint = false; _joy_sprint_owned = false


func reset_touches() -> void:
	cancel_auto_run()
	assist.reset_look()
	overlays.clear_map_touches()
	_sniper_quick_scope = false
	_sniper_cancel_hover = false
	_sniper_release_timer = 0.0
	_hybrid_ads_active = false
	_auto_firing = false
	_wheel_finger = -1
	_sound_cues.clear()
	TouchOverlays.silent_cancel_game_inputs(game, _joy_sprint_owned, _joy_walk_owned)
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
	overlays.load_prefs(game, assist)
	var drawer_animating := overlays.tick_animations(dt)
	var warmup_anim := overlays.tick_warmup(dt)
	var show_game := wants_gameplay_controls()
	var show_back := wants_back_button()
	var should_vis := show_game or show_back or overlays.settings_open or overlays.edit_layout_open or overlays.drawer_anim > 0.01 or warmup_anim
	var has_active_hold := _joy_finger != -1 or _look_finger != -1 or not _btn_fingers.is_empty() or _auto_run or _auto_firing or _sniper_quick_scope or _hybrid_ads_active or _sniper_release_timer > 0.0
	if not show_game and has_active_hold:
		if not (is_instance_valid(game) and bool(game.wheel_open)):
			reset_touches()
	if _in_cs():
		var alive_now := bool(game.cs_mode.player_alive)
		if _prev_cs_alive and not alive_now:
			reset_touches()
		_prev_cs_alive = alive_now
	else:
		_prev_cs_alive = true
	if visible != should_vis:
		visible = should_vis
		if visible:
			_joy_vis_center = _joy_home()
			_joy_vis_knob = _joy_vis_center
			_rebuild_layout()
			queue_redraw()
	if not visible:
		return

	_anim_t += dt
	assist.tick_timers(dt)
	var needs_redraw := overlays.settings_open or overlays.edit_layout_open or drawer_animating or warmup_anim

	if show_game and is_instance_valid(game):
		# Silky floating joystick spring return-to-home
		var j_home := _joy_home()
		var target_jc := _joy_center if _joy_finger != -1 else j_home
		var target_jk := _joy_knob if _joy_finger != -1 else (j_home + Vector2(0.0, -_joy_radius() * 0.92) if _auto_run else j_home)
		if _joy_vis_center == Vector2.ZERO:
			_joy_vis_center = target_jc; _joy_vis_knob = target_jk
		if _joy_finger != -1:
			_joy_vis_center = target_jc; _joy_vis_knob = target_jk
		else:
			var j_lerp := 1.0 - exp(-dt * 18.0)
			_joy_vis_center = _joy_vis_center.lerp(target_jc, j_lerp)
			_joy_vis_knob = _joy_vis_knob.lerp(target_jk, j_lerp)
			if _joy_vis_knob.distance_squared_to(target_jk) > 0.5:
				needs_redraw = true

		# 120Hz zero-lag sub-frame look tail bridge & smooth ARPG melee auto-turn drain
		var tail_d := assist.step_look_tail(dt)
		if tail_d.length_squared() > 0.00001:
			_apply_raw_look_rad(tail_d, false)
		if assist.step_melee_turn(game, dt):
			needs_redraw = true

		# Smart Auto-Fire (CODM / PUBG Mobile killer feature!)
		var manual_fire := _pressed_ids.has("fire") or _pressed_ids.has("fire_l") or _sniper_quick_scope
		if assist.fire_mode == AimAssist.FireMode.AUTO_FIRE and not manual_fire:
			var want_af := assist.should_auto_fire(game)
			if want_af and not _auto_firing:
				_auto_firing = true
				game.touch_fire_held = true
				_send_mouse_btn(MOUSE_BUTTON_LEFT, true)
			elif not want_af and _auto_firing:
				_auto_firing = false
				game.touch_fire_held = false
				_send_mouse_btn(MOUSE_BUTTON_LEFT, false)
		elif _auto_firing:
			_auto_firing = false
			if not manual_fire:
				game.touch_fire_held = false
				_send_mouse_btn(MOUSE_BUTTON_LEFT, false)

		# Tactile hit-confirm & shield-crack haptics across Open World & Battle Royale
		if game.duel != null:
			var hm: float = float(game.duel.hit_mark)
			var hsm: float = float(game.duel.headshot_mark)
			if hsm > _prev_hs_mark + 0.05:
				AimAssist.haptic("crit")
			elif hm > _prev_hit_mark + 0.05:
				AimAssist.haptic("hit")
			_prev_hit_mark = hm
			_prev_hs_mark = hsm
		if _in_royale():
			var scm: float = float(game.royale.shield_crack_mark)
			if scm > _prev_shield_crack + 0.05:
				AimAssist.haptic("heavy")
			_prev_shield_crack = scm

		_cue_acc += dt
		if _cue_acc >= 0.066:
			_cue_acc = 0.0
			assist.tick_lock_indicator(game, 0.066)
			_sound_cues = assist.collect_sound_cues(game)
		if not _sound_cues.is_empty() or assist.target_lock_alpha() > 0.04:
			needs_redraw = true

		if _sniper_quick_scope and not assist.is_sniper_weapon(game):
			_sniper_quick_scope = false
			_sniper_cancel_hover = false
		if _sniper_release_timer > 0.0:
			_sniper_release_timer -= dt
			if _sniper_release_timer <= 0.0:
				game.touch_fire_held = false
				_send_mouse_btn(MOUSE_BUTTON_LEFT, false)
				if _in_royale() and game.aim:
					_send_mouse_btn(MOUSE_BUTTON_RIGHT, false)

		# Seamless brake -> reverse once car slows down (release auto-handbrake below 1.5 m/s)
		if _pressed_ids.has("brake") and not _pressed_ids.has("drift") and not _pressed_ids.has("vtol_up") and game.driving and absf(game.car.speed) < 1.5:
			game.keys.erase(KEY_SPACE)

		if _jump_ground_tap and not game.grounded and not game.swimming:
			_jump_ground_tap = false
			_send_key(KEY_SPACE, false)

		if _auto_run:
			if _in_cs() or _in_vehicle() or game.crouching or game.prone:
				cancel_auto_run()
				needs_redraw = true
			else:
				game.touch_move = Vector2(0.0, -1.0)
				game.touch_sprint = true
				_joy_sprint_owned = true
				needs_redraw = true

		# Hold-to-prone on Crouch (0.32s), Hold-to-Heavy-Strike on Melee Fire (0.36s), Hold-to-Weapon-Wheel on w_next (0.24s)
		for fid in _btn_fingers.keys():
			var info: Dictionary = _btn_fingers[fid]
			var bid := String(info.id)
			if bid == "crouch" and not bool(info.long_fired) and not _in_cs() and not _in_vehicle() and not game.swimming and game.grounded:
				info.down_t = float(info.down_t) + dt
				needs_redraw = true
				if float(info.down_t) >= 0.32:
					info.long_fired = true
					_trigger_prone_toggle()
					AimAssist.haptic("hit")
			elif bid == "fire" and not bool(info.long_fired) and not _in_cs() and not _in_royale() and not _in_vehicle() and game.grounded and int(game.hero.selected) in [0, 2]:
				info.down_t = float(info.down_t) + dt
				needs_redraw = true
				if float(info.down_t) >= 0.36:
					info.long_fired = true
					if game.duel != null and game.can_combat_action() and not game.in_safe_interior():
						assist.melee_soft_auto_turn(game)
						game.duel.strike(true)
						AimAssist.haptic("crit")
			elif bid == "w_next" and not bool(info.long_fired) and not _in_cs() and not _in_royale() and not _in_vehicle() and not game.photo_mode:
				info.down_t = float(info.down_t) + dt
				if float(info.down_t) >= 0.24:
					info.long_fired = true
					cancel_auto_run()
					_joy_finger = -1; _joy_vec = Vector2.ZERO; game.touch_move = Vector2.ZERO; game.touch_sprint = false
					_look_finger = -1; _btn_fingers.clear(); _pressed_ids.clear()
					_wheel_finger = int(fid)
					game.open_weapon_wheel(true)
					AimAssist.haptic("hit")
					break

		if _look_finger == -1 and assist.is_animating():
			var sd := assist.compute_slowdown(game)
			var idelta := assist.step_inertia(dt, _ui_scale(), sd)
			if idelta.length_squared() > 0.0001:
				_apply_raw_look_rad(idelta, false)
				needs_redraw = true

		var is_aiming: bool = (int(game.cs_mode.scoped_level) > 0) if _in_cs() else bool(game.aim)
		var g_rad := assist.step_gyro(dt, is_aiming)
		if g_rad.length_squared() > 0.0000001:
			_apply_angular_offset(g_rad.x, g_rad.y)

		var look_active := _look_finger != -1 or _has_drag_aim_held()
		assist.apply_rotational_magnetism(game, dt, look_active)

	for bid_k in _btn_scales.keys():
		var target_sc := 0.89 if _pressed_ids.has(bid_k) else 1.0
		var cur_sc := float(_btn_scales[bid_k])
		var nxt_sc := lerpf(cur_sc, target_sc, 1.0 - exp(-dt * 24.0))
		if absf(nxt_sc - target_sc) < 0.004:
			if target_sc >= 0.999: _btn_scales.erase(bid_k)
			else: _btn_scales[bid_k] = target_sc
		else:
			_btn_scales[bid_k] = nxt_sc
			needs_redraw = true

	for ri in range(_ripples.size() - 1, -1, -1):
		_ripples[ri].t = float(_ripples[ri].t) + dt
		if float(_ripples[ri].t) >= 0.22: _ripples.remove_at(ri)
		needs_redraw = true

	var fast_anim: bool = overlays.settings_open or overlays.edit_layout_open or drawer_animating or warmup_anim or _joy_finger != -1 or not _btn_fingers.is_empty() or not _ripples.is_empty() or not _btn_scales.is_empty() or _sniper_quick_scope
	var prog_anim: bool = needs_redraw or (_in_cs() and float(game.cs_mode.reload_t) > 0.0) or (_in_royale() and (float(game.royale.reload_t) > 0.0 or float(game.royale.heal_cast) > 0.0)) or (not _in_cs() and not _in_vehicle() and (float(game.dodge_cooldown) > 0.0 or float(game.counter_ready) > 0.0))
	var pulse_idle: bool = not _in_cs() and not _in_vehicle() and game.duel != null and float(game.duel.wind) >= 100.0
	_redraw_acc += dt
	_layout_acc += dt
	if size != _layout_size or _layout_acc >= 0.12:
		_layout_acc = 0.0
		_redraw_acc = 0.0
		_rebuild_layout()
		queue_redraw()
	elif (fast_anim and _redraw_acc >= 0.016) or (prog_anim and _redraw_acc >= 0.033) or (pulse_idle and _redraw_acc >= 0.066):
		_redraw_acc = 0.0
		queue_redraw()


func handle_input(event: InputEvent) -> bool:
	if not is_enabled():
		return false
	if overlays.warmup_t > 0.0:
		return event is InputEventScreenTouch or event is InputEventScreenDrag or ((event is InputEventMouseButton or event is InputEventMouseMotion) and event.device == InputEvent.DEVICE_ID_EMULATION)
	if overlays.edit_layout_open:
		var vp_e := _layout_size if _layout_size.x > 10.0 else get_viewport_rect().size
		if _buttons.is_empty(): _rebuild_layout()
		if overlays.handle_layout_editor_input(game, assist, event, vp_e, _ui_scale(), _buttons, _joy_home(), _joy_radius()):
			if not overlays.edit_layout_open: _emu_block_until = Time.get_ticks_msec() + 220
			_rebuild_layout(); queue_redraw()
			return true
		return (event is InputEventMouseButton or event is InputEventMouseMotion) and event.device == InputEvent.DEVICE_ID_EMULATION

	# Priority 1: Live Touch Settings Drawer intercepts all taps & Android Back (KEY_ESCAPE) cleanly
	if overlays.settings_open:
		if event is InputEventKey:
			var ek := event as InputEventKey
			if ek.pressed and not ek.echo and (ek.physical_keycode == KEY_ESCAPE or ek.keycode == KEY_ESCAPE):
				overlays.settings_open = false
				_emu_block_until = Time.get_ticks_msec() + 220
				_rebuild_layout()
				queue_redraw()
				return true
		if event is InputEventMouseButton or event is InputEventMouseMotion:
			return event.device == InputEvent.DEVICE_ID_EMULATION
		if event is InputEventScreenTouch:
			var st_s := event as InputEventScreenTouch
			if st_s.pressed:
				var vp_s := _layout_size if _layout_size.x > 10.0 else get_viewport_rect().size
				overlays.handle_settings_tap(game, assist, st_s.position, vp_s, _ui_scale())
				if not overlays.settings_open:
					_emu_block_until = Time.get_ticks_msec() + 220
				_rebuild_layout()
				queue_redraw()
			return true
		if event is InputEventScreenDrag:
			return true
		return false

	# Swallow residual emulated mouse clicks right after closing Touch Settings Drawer (prevents Pause click-through!)
	if (event is InputEventMouseButton or event is InputEventMouseMotion) and event.device == InputEvent.DEVICE_ID_EMULATION:
		if Time.get_ticks_msec() <= _emu_block_until or overlays.drawer_anim > 0.01:
			return true

	var vp_cur := _layout_size if _layout_size.x > 10.0 else get_viewport_rect().size

	# Priority 1b: Slow-motion 8-Sector Weapon Wheel touch drag-release (locked to owning finger)!
	if bool(game.wheel_open):
		if event is InputEventMouseButton or event is InputEventMouseMotion:
			return event.device == InputEvent.DEVICE_ID_EMULATION
		if event is InputEventScreenTouch or event is InputEventScreenDrag:
			var handled_w := overlays.handle_wheel_touch(game, event, vp_cur, _wheel_finger)
			if not bool(game.wheel_open):
				_wheel_finger = -1
			return handled_w
		return false

	# Priority 1c: Title Settings button, Ending Scorecard taps & Pause Settings Row-6 touch drawer bridge
	if game.mode in [game.Mode.TITLE, game.Mode.DOWN, game.Mode.WIN, game.Mode.PAUSE]:
		if (event is InputEventMouseButton or event is InputEventMouseMotion) and event.device == InputEvent.DEVICE_ID_EMULATION:
			if Time.get_ticks_msec() <= _emu_block_until:
				return true
		if event is InputEventScreenTouch and (event as InputEventScreenTouch).pressed:
			if overlays.handle_ending_or_pause_tap(game, (event as InputEventScreenTouch).position, vp_cur):
				_emu_block_until = Time.get_ticks_msec() + 180
				if overlays.settings_open: visible = true
				_rebuild_layout()
				queue_redraw()
				return true
		return false

	var show_game := wants_gameplay_controls()
	var show_back := wants_back_button()
	if not show_game and not show_back:
		return false

	# Swallow synthetic mouse events during gameplay, Photo Mode, Map pinch/pan, NPC menu, or Phone menu
	var swallow_emu: bool = show_game or bool(game.photo_mode) or (game.mode == game.Mode.MAP) or bool(game.npc_menu.get("active", false)) or (game.missions != null and bool(game.missions.phone_open))
	if swallow_emu and (event is InputEventMouseButton or event is InputEventMouseMotion):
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
				if overlays.handle_npc_or_phone_tap(game, st.position, vp_cur):
					queue_redraw()
					return true
			if bool(game.photo_mode):
				return overlays.handle_photo_touch(game, event, vp_cur, _ui_scale())
			if game.mode == game.Mode.MAP:
				return overlays.handle_map_touch(game, event)
			return false
		if st.pressed:
			return _handle_touch_down(st.index, st.position)
		return _handle_touch_up(st.index)

	if event is InputEventScreenDrag:
		var sd := event as InputEventScreenDrag
		if show_back and not show_game:
			if bool(game.photo_mode):
				return overlays.handle_photo_touch(game, event, vp_cur, _ui_scale())
			if game.mode == game.Mode.MAP:
				return overlays.handle_map_touch(game, event)
		if show_game:
			return _handle_touch_drag(sd.index, sd.position, sd.relative)

	return false


func _ui_scale() -> float:
	var vp := size if (size.x > 10.0 and size.y > 10.0) else get_viewport_rect().size
	return clampf(minf(vp.y / 720.0, vp.x / 1280.0), 0.72, 1.45)
func _btn_scale() -> float: return _ui_scale() * overlays.button_scale()
func _safe_y() -> float: return roundf(18.0 * _ui_scale())
func _joy_radius() -> float: return 76.0 * _btn_scale()
func _in_cs() -> bool: return game.cs_mode != null and game.cs_mode.active
func _in_royale() -> bool: return game.royale != null and game.royale.active
func _in_vehicle() -> bool: return not _in_cs() and (game.driving or game.boating)

func _joy_home() -> Vector2:
	var s := _ui_scale(); var r := _joy_radius()
	var vp := size if size.x > 10.0 else get_viewport_rect().size
	var base := Vector2(_safe_x() + 126.0 * s, vp.y - _safe_y() - 168.0 * s) + overlays.joy_offset(vp)
	return Vector2(clampf(base.x, r + 16.0, vp.x * 0.44), clampf(base.y, vp.y * 0.30, vp.y - r - 14.0))

func _safe_x() -> float:
	var base := roundf(22.0 * _ui_scale())
	if not OS.has_feature("mobile"): return base
	var win_sz := DisplayServer.window_get_size()
	if win_sz.x <= 0 or win_sz.y <= 0: return base
	var safe := DisplayServer.get_display_safe_area()
	var vp := size if size.x > 10.0 else get_viewport_rect().size
	var scale_x := vp.x / float(win_sz.x)
	var inset := maxf(maxf(0.0, float(safe.position.x)), maxf(0.0, float(win_sz.x - safe.end.x))) * scale_x
	return maxf(base, roundf(minf(inset, 84.0 * _ui_scale()) + 10.0 * _ui_scale()))


func _rebuild_layout() -> void:
	var vp := size if size.x > 10.0 else get_viewport_rect().size
	_layout_size = vp
	_buttons.clear()
	var s := _ui_scale()
	var bs := _btn_scale()
	var mx := _safe_x()
	var my := _safe_y()

	if overlays.settings_open:
		return

	if wants_back_button() and not wants_gameplay_controls():
		var close_lbl := "关闭" if (game.mode == game.Mode.PLAY) else "< 返回"
		_add_pill("back", close_lbl, Rect2(mx + 8.0 * s, my + 8.0 * s, 108.0 * s, 44.0 * s), Color("5ef6ff"), false)
		if game.mode == game.Mode.MAP:
			var zm_x := mx + 130.0 * s
			_add_pill("map_zin", "+ 放大", Rect2(zm_x, my + 8.0 * s, 82.0 * s, 44.0 * s), Color("72ffca"))
			_add_pill("map_zout", "- 缩小", Rect2(zm_x + 88.0 * s, my + 8.0 * s, 82.0 * s, 44.0 * s), Color("5ef6ff"))
			_add_pill("map_zrst", "复位", Rect2(zm_x + 176.0 * s, my + 8.0 * s, 68.0 * s, 44.0 * s), Color("ffd878"))
		return

	if not wants_gameplay_controls() and not overlays.edit_layout_open:
		return

	var w := vp.x
	var h := vp.y

	if _in_cs():
		_build_cs_layout(w, h, s, bs, mx, my)
	elif _in_vehicle():
		_build_vehicle_layout(w, h, s, bs, mx, my)
	else:
		_build_world_layout(w, h, s, bs, mx, my)
	overlays.apply_layout_overrides(_buttons, vp, s, bs, mx, my, _in_cs(), _in_vehicle())


func _add_circle(id: String, label: String, center: Vector2, radius: float, accent: Color, active := false, drag_aim := false, sub := "", progress := -1.0, pulse := false) -> void:
	_buttons.append({"id": id, "label": label, "sub": sub, "center": center, "radius": radius, "rect": Rect2(center - Vector2.ONE * radius, Vector2.ONE * radius * 2.0), "kind": "circle", "accent": accent, "active": active, "drag_aim": drag_aim, "progress": progress, "pulse": pulse})

func _add_pill(id: String, label: String, rect: Rect2, accent: Color, active := false, sub := "") -> void:
	_buttons.append({"id": id, "label": label, "sub": sub, "center": rect.get_center(), "radius": 0.0, "rect": rect, "kind": "pill", "accent": accent, "active": active, "drag_aim": false, "progress": -1.0, "pulse": false})


func _build_cs_layout(w: float, h: float, s: float, bs: float, mx: float, my: float) -> void:
	var cs: Node = game.cs_mode
	var top_y := my + 6.0 * s
	var pill_h := 36.0 * s
	var top_x := maxf(mx + 188.0 * s, 234.0 * s)
	_add_pill("pause", "暂停", Rect2(top_x, top_y, 62.0 * s, pill_h), Color("d6e8f8"))
	_add_pill("score", "战绩", Rect2(top_x + 68.0 * s, top_y, 62.0 * s, pill_h), Color("5ef6ff"), cs.scoreboard_open)
	_add_pill("cs_map", "换图", Rect2(top_x + 136.0 * s, top_y, 62.0 * s, pill_h), Color("ffd878"))
	_add_pill("touch_cfg", "触控", Rect2(top_x, top_y + 42.0 * s, 58.0 * s, 32.0 * s), Color("ffdc86"))
	_add_pill("gyro", AimAssist.GYRO_LABELS[assist.gyro_mode], Rect2(top_x + 64.0 * s, top_y + 42.0 * s, 72.0 * s, 32.0 * s), Color("72ffca"), assist.gyro_mode != AimAssist.GyroMode.OFF)
	if cs.player_alive:
		_add_pill("cs_inspect", "检视", Rect2(top_x + 142.0 * s, top_y + 42.0 * s, 54.0 * s, 32.0 * s), Color("a6dcff"))

	if not cs.player_alive and not overlays.edit_layout_open:
		var spec_y := h - my - 92.0 * s
		_add_pill("cs_spec", "切换视角", Rect2(w * 0.5 - 210.0 * s, spec_y, 130.0 * s, 48.0 * s), Color("5ef6ff"))
		_add_pill("cs_takeover", "接管 Bot", Rect2(w * 0.5 - 65.0 * s, spec_y, 130.0 * s, 48.0 * s), Color("72ffae"))
		_add_pill("cs_ff", "快进回合", Rect2(w * 0.5 + 80.0 * s, spec_y, 130.0 * s, 48.0 * s), Color("ffd878"))
		return

	var buy_x := w - mx - 104.0 * s
	if (cs.rules.can_buy() or cs.match_format == 2) and cs._in_buy_zone():
		_add_pill("cs_buy", "军械库", Rect2(buy_x, top_y + 158.0 * s, 100.0 * s, 42.0 * s), Color("ffd878"), true)
		_add_pill("cs_fullbuy", "一键全装", Rect2(buy_x, top_y + 206.0 * s, 100.0 * s, 38.0 * s), Color("72ffae"))
	if cs.rules.phase == CoreDefusalRules.Phase.FREEZE_BUY:
		_add_pill("cs_skip", "跳过冻结", Rect2(w * 0.5 - 68.0 * s, top_y + 132.0 * s, 136.0 * s, 40.0 * s), Color("5ef6ff"), true)

	_add_circle("fire_l", "开火", Vector2(mx + 64.0 * s, h - my - 304.0 * s), 34.0 * bs, Color("ff6e54"), false, false)

	var rx := w - mx
	var by := h - my - 64.0 * s
	var sp := lerpf(s, bs, 0.75)
	var wcfg: Dictionary = cs.weapon_cfg(cs.active_weapon_id)
	var is_scoped := bool(wcfg.get("scoped", false))
	var active_slot := int(cs.active_slot)
	var is_burst: bool = bool(wcfg.get("burst", false)) and active_slot in [1, 2]
	var has_alt: bool = is_scoped or is_burst or active_slot in [3, 4, 5, 6, 7]
	var alt_lbl := "开镜" if is_scoped else ("重击" if active_slot == 3 else ("连发" if is_burst else "轻抛"))
	var alt_act: bool = int(cs.scoped_level) > 0 or (is_burst and bool(cs._burst_modes.get(cs.active_weapon_id, false)))

	var e_lbl := "互动"
	var e_accent := Color("84f4ff")
	var e_hot := false
	if cs.match_format != 2 and cs.rules.player_team == CoreDefusalRules.Team.T and cs.player_has_c4 and cs.rules.is_live_combat():
		e_lbl = "下包"; e_accent = Color("ff8052"); e_hot = true
	elif cs.match_format != 2 and cs.rules.player_team == CoreDefusalRules.Team.CT and cs.rules.bomb_planted:
		e_lbl = "拆弹"; e_accent = Color("62ffba"); e_hot = true

	var rel_t := float(cs.reload_t)
	var rel_tot := float(cs.reload_total)
	var rel_prog := clampf(1.0 - rel_t / rel_tot, 0.0, 1.0) if (rel_t > 0.0 and rel_tot > 0.01) else -1.0
	var mag_sub := ""
	if active_slot in [1, 2]:
		var mag_cur := int(cs.ammo_mag.get(cs.active_weapon_id, 0))
		var mag_cap := int(wcfg.get("mag_size", 0))
		if mag_cap > 0: mag_sub = "%d/%d" % [mag_cur, mag_cap]

	var qs_active := assist.is_sniper_weapon(game)
	var fire_sub_cs := "松手射" if qs_active else ("自动射" if assist.fire_mode == AimAssist.FireMode.AUTO_FIRE else ("镜+射" if assist.fire_mode == AimAssist.FireMode.HYBRID_ADS else "拖瞄"))
	_add_circle("fire", "瞬狙" if _sniper_quick_scope else "开火", Vector2(rx - 134.0 * sp, by - 118.0 * sp), 52.0 * bs, Color("ffdc72") if (_sniper_quick_scope or _auto_firing) else Color("ff6248"), _sniper_quick_scope or _auto_firing, true, fire_sub_cs)
	if _sniper_quick_scope:
		_add_circle("qs_cancel", "取消", Vector2(rx - 246.0 * sp, by - 254.0 * sp), 29.0 * bs, Color("ff5c5c"), _sniper_cancel_hover, false, "", -1.0, _sniper_cancel_hover)
	if has_alt:
		_add_circle("alt", alt_lbl, Vector2(rx - 44.0 * sp, by - 216.0 * sp), 35.0 * bs, Color("5ef6ff"), alt_act)
	_add_circle("jump", "跳跃", Vector2(rx - 42.0 * sp, by - 122.0 * sp), 33.0 * bs, Color("d4eeff"))
	_add_circle("crouch", "下蹲", Vector2(rx - 46.0 * sp, by - 44.0 * sp), 31.0 * bs, Color("9ec6ff"), cs.player_crouching)
	_add_circle("reload", "换弹", Vector2(rx - 138.0 * sp, by - 228.0 * sp), 32.0 * bs, Color("ffe278"), rel_prog >= 0.0, false, mag_sub, rel_prog)
	_add_circle("interact", e_lbl, Vector2(rx - 228.0 * sp, by - 190.0 * sp), 32.0 * bs, e_accent, e_hot, false, "", -1.0, e_hot)
	_add_circle("drop", "丢枪", Vector2(rx - 236.0 * sp, by - 96.0 * sp), 26.0 * bs, Color("b4c4d4"))

	var slots: Array[Dictionary] = [
		{"id": "slot_1", "lbl": "1 主", "s": 1, "ok": not String(cs.player_wallet.get("primary", "")).is_empty()},
		{"id": "slot_2", "lbl": "2 副", "s": 2, "ok": not String(cs.player_wallet.get("secondary", "")).is_empty()},
		{"id": "slot_3", "lbl": "3 刀", "s": 3, "ok": true},
		{"id": "slot_n", "lbl": "投掷", "s": 4, "ok": int(cs.player_wallet.get("he", 0)) + int(cs.player_wallet.get("flash", 0)) + int(cs.player_wallet.get("smoke", 0)) + int(cs.player_wallet.get("molo", 0)) > 0},
	]
	if cs.player_has_c4:
		slots.append({"id": "slot_8", "lbl": "C4", "s": 8, "ok": true})
	var sw := 64.0 * s
	var gap := 6.0 * s
	var sx := w * 0.5 - (slots.size() * sw + (slots.size() - 1) * gap) * 0.5
	var sy := h - my - 42.0 * s
	for item in slots:
		var is_cur: bool = active_slot == int(item.s) or (String(item.id) == "slot_n" and active_slot in [4, 5, 6, 7])
		var col := Color("ff8052") if String(item.id) == "slot_8" else (Color("5ef6ff") if bool(item.ok) else Color("6c7c8e"))
		_add_pill(String(item.id), String(item.lbl), Rect2(sx, sy, sw, 36.0 * s), col, is_cur)
		sx += sw + gap


func _build_vehicle_layout(w: float, h: float, s: float, bs: float, mx: float, my: float) -> void:
	var top_y := my + 6.0 * s
	var top_x := maxf(mx + 224.0 * s, 276.0 * s)
	_add_pill("pause", "暂停", Rect2(top_x, top_y, 62.0 * s, 34.0 * s), Color("d6e8f8"))
	_add_pill("map", "地图", Rect2(top_x + 68.0 * s, top_y, 62.0 * s, 34.0 * s), Color("5ef6ff"))
	if game.driving and not _in_royale() and not game.arena.visible and not game.party.active:
		_add_pill("radio", "电台", Rect2(top_x + 136.0 * s, top_y, 62.0 * s, 34.0 * s), Color("ffd878"))
	_add_pill("touch_cfg", "触控", Rect2(top_x, top_y + 40.0 * s, 58.0 * s, 30.0 * s), Color("ffdc86"))

	var rx := w - mx
	var by := h - my - 150.0 * s
	var sp := lerpf(s, bs, 0.75)
	_add_circle("gas", "加速", Vector2(rx - 224.0 * sp, by + 34.0 * sp), 48.0 * bs, Color("68ffae"))
	_add_circle("brake", "刹车", Vector2(rx - 322.0 * sp, by + 44.0 * sp), 38.0 * bs, Color("ff6e5a"))
	_add_circle("nitro", "氮气", Vector2(rx - 52.0 * sp, by - 58.0 * sp), 38.0 * bs, Color("5ef6ff"))
	_add_circle("interact", "下车" if game.driving else "离艇", Vector2(rx - 146.0 * sp, by - 58.0 * sp), 34.0 * bs, Color("ffd878"))
	if game.driving:
		var aero: bool = bool(game.car.aero_mode)
		_add_circle("wings", "收翼" if aero else "飞翼", Vector2(rx - 234.0 * sp, by - 72.0 * sp), 31.0 * bs, Color("a6b8ff"), aero)
		if aero:
			_add_circle("vtol_up", "上升", Vector2(rx - 52.0 * sp, by - 144.0 * sp), 32.0 * bs, Color("6ef8ff"))
			_add_circle("vtol_down", "下降", Vector2(rx - 146.0 * sp, by - 144.0 * sp), 32.0 * bs, Color("ffbe78"))
		else:
			_add_circle("drift", "漂移", Vector2(rx - 52.0 * sp, by - 144.0 * sp), 32.0 * bs, Color("ffdc86"), bool(game.car.drifting))
			if not game.racing and int(game.hero.selected) in [1, 3, 4, 5]:
				_add_circle("alt", "车枪", Vector2(rx - 146.0 * sp, by - 144.0 * sp), 29.0 * bs, Color("ff8066"), game.aim)
		_add_circle("horn", "开火" if game.aim else "鸣笛", Vector2(mx + 64.0 * s, h - my - 304.0 * s), 32.0 * bs, Color("ff6e54") if game.aim else Color("ffe278"))


func _build_world_layout(w: float, h: float, s: float, bs: float, mx: float, my: float) -> void:
	var in_br := _in_royale()
	var top_y := my + 6.0 * s
	var top_x := maxf(mx + 224.0 * s, (332.0 if in_br else 276.0) * s)
	var pw := 56.0 * s
	var pg := 5.0 * s
	# Row 1: ONLY 2 pills (<= 452px on 1440w) so center Compass has clean air on every screen!
	_add_pill("pause", "暂停", Rect2(top_x, top_y, pw, 34.0 * s), Color("d6e8f8"))
	_add_pill("map", "地图", Rect2(top_x + pw + pg, top_y, pw, 34.0 * s), Color("5ef6ff"))
	# Row 2: Touch Settings + Gyro + contextual mode tools (incl. Photo Mode!)
	var r2_y := top_y + 40.0 * s
	var r2_x := top_x
	_add_pill("touch_cfg", "触控", Rect2(r2_x, r2_y, 54.0 * s, 30.0 * s), Color("ffdc86")); r2_x += 59.0 * s
	_add_pill("gyro", AimAssist.GYRO_LABELS[assist.gyro_mode], Rect2(r2_x, r2_y, 68.0 * s, 30.0 * s), Color("72ffca"), assist.gyro_mode != AimAssist.GyroMode.OFF); r2_x += 73.0 * s
	if in_br:
		_add_pill("br_bag", "背包", Rect2(r2_x, r2_y, 54.0 * s, 30.0 * s), Color("ffd878")); r2_x += 59.0 * s
		if not game.royale.car_wrecked and not game.royale.dropping:
			_add_pill("call_car", "召车", Rect2(r2_x, r2_y, 54.0 * s, 30.0 * s), Color("72ffae"))
	elif not game.arena.visible and not game.party.active:
		_add_pill("call_car", "召艇" if game.swimming else "召车", Rect2(r2_x, r2_y, 54.0 * s, 30.0 * s), Color("72ffae")); r2_x += 59.0 * s
		if not game.swimming:
			_add_pill("garage", "改装", Rect2(r2_x, r2_y, 52.0 * s, 30.0 * s), Color("ffd878")); r2_x += 57.0 * s
			if game.missions != null:
				_add_pill("phone", "派单", Rect2(r2_x, r2_y, 52.0 * s, 30.0 * s), Color("6ef8ff")); r2_x += 57.0 * s
			_add_pill("photo", "拍照", Rect2(r2_x, r2_y, 52.0 * s, 30.0 * s), Color("c4e2ff"))

	var is_ranged_ow: bool = (not in_br) and (int(game.hero.selected) in [1, 3, 4, 5])
	if (in_br and not game.royale.dropping) or is_ranged_ow:
		_add_circle("fire_l", "开火", Vector2(mx + 64.0 * s, h - my - 304.0 * s), 34.0 * bs, Color("ff6e54"), false, false)

	var rx := w - mx
	var by := h - my - 150.0 * s
	var sp := lerpf(s, bs, 0.75)
	var is_melee_ow: bool = (not in_br) and (int(game.hero.selected) in [0, 2])
	var can_plunge: bool = (not in_br) and (not game.grounded) and (not game.swimming) and (not game.climbing) and (not game.arena.visible) and (not game.aerial_focus) and (game.gliding or is_melee_ow)
	var parry_hot: bool = is_melee_ow and assist.has_incoming_parry_threat(game)
	var counter_hot: bool = float(game.counter_ready) > 0.01

	var jump_lbl := "滑翔" if (game.gliding or (not game.grounded and not game.swimming and not game.climbing)) else ("上浮" if game.swimming else ("蹬墙" if game.climbing else "跳跃"))
	var alt_lbl := "弹反" if is_melee_ow else ("开镜" if in_br else "瞄准")
	var hint_txt: String = game.world_interact_hint() if game.has_method("world_interact_hint") else ""
	if in_br and hint_txt.is_empty() and game.royale.has_method("nearest_unopened_crate_prompt"):
		hint_txt = String(game.royale.nearest_unopened_crate_prompt())
	var has_hint: bool = (not hint_txt.is_empty()) or int(game.can_light()) >= 0 or bool(game.riding)
	var e_lbl := AimAssist.interact_label(hint_txt, game)

	var crouch_lbl := "下潜" if game.swimming else ("滑盾" if (not in_br and not game.grounded and not game.climbing and not game.riding and not game.arena.visible) else ("匍匐" if game.prone else "蹲伏"))
	var crouch_sub := "长按趴" if (not game.swimming and game.grounded and not game.prone and not game.riding) else ""
	var crouch_prog := -1.0
	var heavy_prog := -1.0
	for info_c in _btn_fingers.values():
		var cid := String(info_c.id)
		if cid == "crouch" and float(info_c.get("down_t", 0.0)) > 0.04 and not bool(info_c.get("long_fired", false)):
			crouch_prog = clampf(float(info_c.down_t) / 0.32, 0.0, 1.0)
		elif cid == "fire" and is_melee_ow and game.grounded and float(info_c.get("down_t", 0.0)) > 0.05 and not bool(info_c.get("long_fired", false)):
			heavy_prog = clampf(float(info_c.down_t) / 0.36, 0.0, 1.0)

	var dash_prog := clampf(1.0 - float(game.dodge_cooldown) / maxf(0.01, float(game.DASH_COOLDOWN)), 0.0, 1.0) if float(game.dodge_cooldown) > 0.01 else -1.0
	var dash_ok: bool = float(game.stamina) >= float(game.DASH_COST) and float(game.dodge_cooldown) <= 0.01
	var qs_br := in_br and assist.is_sniper_weapon(game)
	var fire_lbl := "反击!" if counter_hot else ("下落斩" if can_plunge else ("瞬狙" if _sniper_quick_scope else ("攻击" if is_melee_ow else "开火")))
	var fire_sub := "松手射" if qs_br else ("长按重击" if (is_melee_ow and game.grounded) else ("自动射" if (assist.fire_mode == AimAssist.FireMode.AUTO_FIRE and not is_melee_ow) else ("镜+射" if (assist.fire_mode == AimAssist.FireMode.HYBRID_ADS and not is_melee_ow) else "拖瞄")))
	var fire_col := Color("ffdc72") if (counter_hot or _sniper_quick_scope or _auto_firing or heavy_prog > 0.0) else Color("ff6c52")

	_add_circle("fire", fire_lbl, Vector2(rx - 224.0 * sp, by + 34.0 * sp), 50.0 * bs, fire_col, counter_hot or _sniper_quick_scope or _auto_firing, true, fire_sub, heavy_prog, counter_hot)
	if _sniper_quick_scope:
		_add_circle("qs_cancel", "取消", Vector2(rx - 314.0 * sp, by - 166.0 * sp), 28.0 * bs, Color("ff5c5c"), _sniper_cancel_hover, false, "", -1.0, _sniper_cancel_hover)
	_add_circle("jump", jump_lbl, Vector2(rx - 52.0 * sp, by - 58.0 * sp), 36.0 * bs, Color("d8f2ff"), game.gliding)
	_add_circle("alt", alt_lbl, Vector2(rx - 146.0 * sp, by - 58.0 * sp), 34.0 * bs, Color("ffdc72") if parry_hot else Color("5ef6ff"), game.aim or parry_hot, false, "时机!" if parry_hot else "", -1.0, parry_hot)
	if game.riding:
		_add_circle("stag_spur", "策马", Vector2(rx - 234.0 * sp, by - 72.0 * sp), 33.0 * bs, Color("68ffbe") if int(game.mount_spurs) > 0 else Color("6e8896"), int(game.mount_spurs) > 0, false, "x%d" % int(game.mount_spurs))
	else:
		_add_circle("dash", "瞬步", Vector2(rx - 234.0 * sp, by - 72.0 * sp), 32.0 * bs, Color("72ffca") if dash_ok else Color("6e8896"), false, false, "", dash_prog)
	_add_circle("crouch", crouch_lbl, Vector2(rx - 314.0 * sp, by - 22.0 * sp), 30.0 * bs, Color("9ec6ff"), game.crouching or game.prone or game.shield_surfing, false, crouch_sub, crouch_prog)
	_add_circle("interact", e_lbl, Vector2(rx - 314.0 * sp, by + 64.0 * sp), 32.0 * bs, Color("ffd878") if has_hint else Color("8cc8dc"), has_hint, false, "", -1.0, has_hint)

	if in_br:
		var br = game.royale
		var br_rel_prog := clampf(1.0 - float(br.reload_t) / maxf(0.01, float(br.reload_total)), 0.0, 1.0) if float(br.reload_t) > 0.01 else -1.0
		_add_circle("reload", "换弹", Vector2(rx - 146.0 * sp, by - 144.0 * sp), 29.0 * bs, Color("ffe278"), br_rel_prog >= 0.0, false, "", br_rel_prog)
		var heal_prog := clampf(1.0 - float(br.heal_cast) / maxf(0.01, float(br.heal_total)), 0.0, 1.0) if float(br.heal_cast) > 0.01 else -1.0
		var heal_cnt := int(br.inv.medkits) + int(br.inv.first_aids) + int(br.inv.bandages) + int(br.inv.energy_drinks)
		var need_heal: bool = heal_cnt > 0 and (float(game.hp) < 76.0 or float(br.shield) < 48.0)
		_add_circle("br_heal", "医疗", Vector2(rx - 52.0 * sp, by - 144.0 * sp), 30.0 * bs, Color("68ffce") if heal_cnt > 0 else Color("6c7c8e"), heal_prog >= 0.0 or need_heal, false, "x%d" % heal_cnt, heal_prog, need_heal)
		if not br.planted_c4s.is_empty():
			_add_circle("br_det_c4", "引爆", Vector2(rx - 234.0 * sp, by - 150.0 * sp), 30.0 * bs, Color("ff4c42"), true, false, "C4x%d" % br.planted_c4s.size(), -1.0, true)
		else:
			var nade_cnt := 0
			for bc in br.inv.bombs.values(): nade_cnt += int(bc)
			_add_circle("br_nade", "投掷", Vector2(rx - 234.0 * sp, by - 150.0 * sp), 28.0 * bs, Color("ff9e58") if nade_cnt > 0 else Color("6c7c8e"), bool(br.cook_active), false, "x%d" % nade_cnt)
		if game.aim and not br.dropping:
			var lean_d: int = int(game.lean_dir)
			_add_circle("lean_l", "左探", Vector2(rx - 388.0 * sp, by - 96.0 * sp), 27.0 * bs, Color("5ef6ff"), lean_d < 0)
			_add_circle("lean_r", "右探", Vector2(rx - 318.0 * sp, by - 96.0 * sp), 27.0 * bs, Color("5ef6ff"), lean_d > 0)
		_add_pill("w_next", "切枪械", Rect2(w * 0.5 - 98.0 * s, h - my - 42.0 * s, 96.0 * s, 36.0 * s), Color("5ef6ff"))
		_add_pill("prone", "起身" if game.prone else "卧倒", Rect2(w * 0.5 + 6.0 * s, h - my - 42.0 * s, 84.0 * s, 36.0 * s), Color("9ec6ff"), game.prone)
	else:
		if not game.swimming and game.duel != null:
			var wind_pct := clampf(float(game.duel.wind) / 100.0, 0.0, 1.0)
			var ult_ready := wind_pct >= 0.999
			_add_circle("ult", "天风破", Vector2(rx - 52.0 * sp, by - 144.0 * sp), 33.0 * bs, Color("ffdc72") if ult_ready else Color("8aa8bc"), ult_ready, false, "满能" if ult_ready else ("%d%%" % floori(wind_pct * 100.0)), wind_pct, ult_ready)
		if not game.swimming and not game.arena.visible and game.chemistry != null and int(game.chemistry.grenades) > 0:
			_add_circle("ow_grenade", "手雷", Vector2(rx - 146.0 * sp, by - 144.0 * sp), 28.0 * bs, Color("ff9e58"), false, false, "x%d" % int(game.chemistry.grenades))
		_add_pill("w_prev", "< 武器", Rect2(mx + 220.0 * s, h - my - 44.0 * s, 86.0 * s, 36.0 * s), Color("5ef6ff"))
		_add_pill("w_next", "武器/轮盘", Rect2(mx + 312.0 * s, h - my - 44.0 * s, 96.0 * s, 36.0 * s), Color("ffdc86"))


func _hit_button(pos: Vector2) -> Dictionary:
	for b in _buttons:
		if String(b.kind) == "circle":
			var c: Vector2 = b.center
			var r: float = float(b.radius) * 1.14
			if pos.distance_squared_to(c) <= r * r: return b
		else:
			if (b.rect as Rect2).grow(5.0).has_point(pos): return b
	return {}


func _spawn_ripple(pos: Vector2, r_max: float, col: Color) -> void:
	if _ripples.size() >= 6: _ripples.pop_front()
	_ripples.append({"pos": pos, "r_max": r_max, "t": 0.0, "col": col})


func _handle_touch_down(finger: int, pos: Vector2) -> bool:
	var btn := _hit_button(pos)
	if not btn.is_empty():
		var bid := String(btn.id)
		var ckind := "swim" if game.swimming else ("air" if not game.grounded else "ground")
		_btn_fingers[finger] = {"id": bid, "last_pos": pos, "drag_aim": bool(btn.get("drag_aim", false)), "down_t": 0.0, "long_fired": false, "crouch_kind": ckind}
		_pressed_ids[bid] = true
		_btn_scales[bid] = 0.89
		var r_max := (float(btn.radius) * 1.48) if String(btn.kind) == "circle" else (maxf((btn.rect as Rect2).size.x, (btn.rect as Rect2).size.y) * 0.62)
		_spawn_ripple(btn.center, r_max, btn.accent)
		if bool(btn.get("drag_aim", false)): assist.begin_look()
		AimAssist.haptic("fire" if bid in ["fire", "fire_l"] else ("heavy" if bid in ["ult", "br_det_c4"] else "tap"))
		_on_button_down(bid)
		queue_redraw()
		return true

	var vp := _layout_size if _layout_size.x > 10.0 else get_viewport_rect().size
	var allow_joy: bool = not (_in_cs() and not bool(game.cs_mode.player_alive))
	if allow_joy and pos.x < vp.x * 0.44 and pos.y > vp.y * 0.22 and _joy_finger == -1:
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
		if delta.length_squared() <= 0.0001: delta = rel
		_apply_camera_look(delta)
		return true
	if _btn_fingers.has(finger):
		var info: Dictionary = _btn_fingers[finger]
		if _sniper_quick_scope and String(info.id) == "fire":
			var cancel_b := _find_cached_btn("qs_cancel")
			_sniper_cancel_hover = (not cancel_b.is_empty()) and pos.distance_to(cancel_b.center) <= float(cancel_b.radius) * 1.45
		if bool(info.get("drag_aim", false)):
			var prev: Vector2 = info.last_pos
			info.last_pos = pos
			var delta := pos - prev
			if delta.length_squared() > 0.0001:
				_apply_camera_look(delta)
		return true
	return false


func _find_cached_btn(bid: String) -> Dictionary:
	for b in _buttons:
		if String(b.id) == bid: return b
	return {}
func _has_drag_aim_held() -> bool:
	for info in _btn_fingers.values():
		if bool(info.get("drag_aim", false)): return true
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
			game.touch_sprint = true
			_joy_sprint_owned = true
			AimAssist.haptic("hit")
		else:
			_joy_vec = Vector2.ZERO
			game.touch_move = Vector2.ZERO
			if _joy_sprint_owned:
				game.touch_sprint = false
				_joy_sprint_owned = false
			if _joy_walk_owned:
				game.keys.erase(KEY_SHIFT)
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
		var ckind := String(info.get("crouch_kind", "ground"))
		_btn_fingers.erase(finger)
		var still_held := false
		for other in _btn_fingers.values():
			if String(other.id) == bid:
				still_held = true
				break
		if not still_held:
			_pressed_ids.erase(bid)
			_on_button_up(bid, long_fired, ckind)
		queue_redraw()
		return true
	return false


func _update_joystick(pos: Vector2) -> void:
	var r := _joy_radius()
	var vp := _layout_size if _layout_size.x > 10.0 else get_viewport_rect().size
	var d := pos - _joy_center
	var mag := d.length()

	var can_autorun: bool = (not _in_cs()) and (not _in_vehicle()) and (not bool(game.crouching)) and (not bool(game.prone))
	var prev_hover := _auto_run_hover
	_auto_run_hover = can_autorun and mag > r * 1.32 and (d.y / maxf(mag, 1.0)) < -0.76
	if _auto_run_hover and not prev_hover: AimAssist.haptic("tick")

	if mag > r * 1.12 and not _auto_run_hover:
		var excess := mag - r * 1.12
		var next_c := _joy_center + (d / mag) * (excess * 0.45)
		_joy_center = Vector2(clampf(next_c.x, r + 16.0, vp.x * 0.41), clampf(next_c.y, vp.y * 0.32, vp.y - r - 16.0))
		d = pos - _joy_center
		mag = d.length()

	if mag > r:
		d = d * (r / mag)
		mag = r
	_joy_knob = _joy_center + d
	var norm := d / maxf(r, 1.0)
	_joy_vec = Vector2.ZERO if norm.length() < 0.09 else norm.normalized() * clampf((norm.length() - 0.09) / 0.91, 0.0, 1.0)
	game.touch_move = _joy_vec

	if _in_cs():
		var len_v := _joy_vec.length()
		var want_walk := len_v >= 0.06 and len_v < 0.56
		if want_walk and not _joy_walk_owned: AimAssist.haptic("tick")
		if want_walk:
			game.keys[KEY_SHIFT] = true; _joy_walk_owned = true
		elif _joy_walk_owned:
			game.keys.erase(KEY_SHIFT); _joy_walk_owned = false
	elif not _in_vehicle():
		var want_sprint: bool = _joy_vec.length() > 0.85 and _joy_vec.y < -0.50 and not bool(game.crouching) and not bool(game.prone)
		if want_sprint and not _joy_sprint_owned: AimAssist.haptic("tick")
		game.touch_sprint = want_sprint
		_joy_sprint_owned = want_sprint


func _apply_camera_look(delta: Vector2) -> void:
	if not is_instance_valid(game) or delta.is_zero_approx(): return
	var shaped := assist.filter_and_shape_delta(delta, _ui_scale(), assist.compute_slowdown(game))
	if not shaped.is_zero_approx():
		# Hybrid Zero-Lag 120Hz Damper: 72% instant (0ms feel) + 28% micro-spring bridge (eliminates 60Hz touch judder!)
		_apply_raw_look_rad(shaped * 0.72, true)
		assist.queue_look_tail(shaped * 0.28)


func _apply_raw_look_rad(d: Vector2, apply_sway: bool) -> void:
	if _in_cs():
		var cs: Node = game.cs_mode
		if cs.buy_menu_open or cs.map_picker_open or not cs.player_alive: return
		var z_mul: float = [1.0, 0.38 * cs.scope_sens_mul, 0.16 * cs.scope_sens_mul][clampi(cs.scoped_level, 0, 2)]
		_apply_angular_offset(-d.x * float(game.sensitivity) * z_mul, -d.y * float(game.sensitivity) * z_mul)
		if apply_sway and is_instance_valid(cs.viewmodel): cs.viewmodel.add_sway(d)
		return
	var look_delta: Vector2 = d * float(game.sensitivity) * (0.61 if game.aim else 1.0)
	_apply_angular_offset(-look_delta.x, -look_delta.y)


func _apply_angular_offset(dyaw: float, dpitch: float) -> void:
	if _in_cs():
		var cs: Node = game.cs_mode
		if cs.buy_menu_open or cs.map_picker_open or not cs.player_alive: return
		cs.player_yaw = wrapf(cs.player_yaw + dyaw, -PI, PI)
		cs.player_pitch = clampf(cs.player_pitch + dpitch, -1.44, 1.44)
		if is_instance_valid(cs.fp_cam):
			cs.fp_cam.rotation = Vector3(clampf(cs.player_pitch + cs.recoil_vis.x + cs.recoil_climb.x, -1.46, 1.46), cs.player_yaw + cs.recoil_vis.y + cs.recoil_climb.y, cs.recoil_vis.z)
		return
	game.yaw = wrapf(game.yaw + dyaw, -PI, PI)
	game.pitch = clampf(game.pitch + dpitch, -1.16, 0.71)
	game.look_tick = Engine.get_physics_frames()
	game.mouse_idle = 0.0


func _send_key(key: Key, pressed: bool) -> void:
	var ev := InputEventKey.new()
	ev.physical_keycode = key; ev.keycode = key; ev.pressed = pressed; ev.echo = false
	game.route_input(ev)


func _send_mouse_btn(btn: MouseButton, pressed: bool) -> void:
	var ev := InputEventMouseButton.new()
	ev.button_index = btn; ev.pressed = pressed; ev.device = 0
	game.route_input(ev)


func _trigger_prone_toggle() -> void:
	cancel_auto_run()
	SkywakeTacticalPosture.toggle_prone(game)


func _on_button_down(bid: String) -> void:
	match bid:
		"back":
			overlays.close_active_modal(game)
		"pause":
			_send_key(KEY_ESCAPE, true)
		"touch_cfg":
			reset_touches()
			overlays.settings_open = true
			queue_redraw()
		"phone":
			_send_key(KEY_TAB, true)
		"photo":
			game.toggle_photo_mode()
		"map":
			_send_key(KEY_M, true)
		"map_zin":
			if game.hud: game.hud.zoom_map(1.35, game.hud.map_rect().get_center()); game.hud.queue_redraw()
		"map_zout":
			if game.hud: game.hud.zoom_map(1.0 / 1.35, game.hud.map_rect().get_center()); game.hud.queue_redraw()
		"map_zrst":
			if game.hud: game.hud.reset_map_view(); game.hud.queue_redraw()
		"garage": _send_key(KEY_Z, true)
		"radio": _send_key(KEY_X, true)
		"gyro":
			assist.gyro_mode = (assist.gyro_mode + 1) % 3
			overlays.save_prefs(game, assist)
			if game and game.has_method("notify"):
				game.notify("陀螺仪瞄准：" + ["已关闭", "仅开镜启用", "全程启用"][assist.gyro_mode], 1.6)
		"call_car": _send_key(KEY_V, true)
		"br_bag": _send_key(KEY_I, true)
		"br_det_c4":
			if _in_royale():
				game.royale.detonate_c4()
		"score":
			if _in_cs():
				game.cs_mode.scoreboard_open = not game.cs_mode.scoreboard_open
				game.cs_mode.mark_hud_dirty()
		"cs_map": _send_key(KEY_F6, true)
		"cs_buy": _send_key(KEY_B, true)
		"cs_fullbuy": _send_key(KEY_F4, true)
		"cs_skip", "cs_spec": _send_key(KEY_SPACE, true)
		"cs_takeover": _send_key(KEY_E, true)
		"cs_ff", "cs_inspect": _send_key(KEY_F, true)
		"fire", "fire_l":
			_sniper_release_timer = 0.0
			# 1. CS 5v5 empty-mag auto-reload
			if _in_cs():
				var cs: Node = game.cs_mode
				if cs.active_slot in [1, 2] and cs.reload_t <= 0.0 and int(cs.ammo_mag.get(cs.active_weapon_id, 1)) <= 0 and int(cs.ammo_reserve.get(cs.active_weapon_id, 0)) > 0:
					_send_key(KEY_R, true); return
			# 2. CODM/PUBG Sniper Quick-Scope Release-to-Fire (right Fire button ONLY; left Fire stays instant hipfire!)
			if bid == "fire" and assist.is_sniper_weapon(game):
				_sniper_quick_scope = true
				_sniper_cancel_hover = false
				if _in_cs() and game.cs_mode.scoped_level == 0:
					_send_mouse_btn(MOUSE_BUTTON_RIGHT, true)
					_send_mouse_btn(MOUSE_BUTTON_RIGHT, false)
				elif _in_royale() and not game.aim:
					_send_mouse_btn(MOUSE_BUTTON_RIGHT, true)
				return
			# 2b. CODM Hybrid ADS-Fire (right Fire auto-ADS + shoot for BR / Open World Ranged; left Fire stays hipfire!)
			if bid == "fire" and assist.fire_mode == AimAssist.FireMode.HYBRID_ADS and not _in_cs() and not _in_vehicle():
				var ranged_now: bool = _in_royale() or (int(game.hero.selected) in [1, 3, 4, 5, 6])
				if ranged_now and not game.aim:
					_hybrid_ads_active = true
					_send_mouse_btn(MOUSE_BUTTON_RIGHT, true)
			# 3. Open World Airborne Plunge Attack (only while gliding or holding melee; never intercepts Bow aerial focus or guns!)
			if not _in_cs() and not _in_royale() and not _in_vehicle() and not game.grounded and not game.swimming and not game.climbing and not game.arena.visible and not game.aerial_focus and (game.gliding or int(game.hero.selected) in [0, 2]):
				game.start_plunge(true)
				AimAssist.haptic("crit")
				return
			# 4. Open World Melee Soft Auto-Turn toward closest enemy
			if not _in_cs() and not _in_royale() and not _in_vehicle() and int(game.hero.selected) in [0, 2]:
				assist.melee_soft_auto_turn(game)
			game.touch_fire_held = true
			_send_mouse_btn(MOUSE_BUTTON_LEFT, true)
		"alt":
			if _in_cs(): _send_mouse_btn(MOUSE_BUTTON_RIGHT, true)
			elif _in_vehicle(): _send_mouse_btn(MOUSE_BUTTON_RIGHT, not game.aim)
			elif not _in_royale() and int(game.hero.selected) in [0, 2]: _send_mouse_btn(MOUSE_BUTTON_RIGHT, true)
			else: _send_mouse_btn(MOUSE_BUTTON_RIGHT, not game.aim)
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
				_send_key(KEY_CTRL, true)
		"prone": _trigger_prone_toggle()
		"stag_spur":
			_send_key(KEY_SHIFT, true)
			_send_key(KEY_SHIFT, false)
		"dash", "lean_l": _send_key(KEY_Q, true)
		"ult", "wings": _send_key(KEY_F, true)
		"ow_grenade", "br_heal": _send_key(KEY_X, true)
		"br_nade":
			if _in_royale():
				game.royale.begin_cook()
		"reload": _send_key(KEY_R, true)
		"interact", "lean_r": _send_key(KEY_E, true)
		"drop": _send_key(KEY_G, true)
		"gas": game.touch_throttle = 1.0
		"brake":
			game.touch_throttle = -1.0
			if game.driving and not game.car.aero_mode and absf(game.car.speed) > 10.0:
				game.keys[KEY_SPACE] = true
		"drift", "vtol_up": game.keys[KEY_SPACE] = true
		"vtol_down": game.keys[KEY_Q] = true
		"nitro": game.keys[KEY_SHIFT] = true
		"horn":
			if game.aim: game.touch_fire_held = true
			_send_mouse_btn(MOUSE_BUTTON_LEFT, true)
		"slot_1": _send_key(KEY_1, true)
		"slot_2": _send_key(KEY_2, true)
		"slot_3": _send_key(KEY_3, true)
		"slot_8": _send_key(KEY_8, true)
		"slot_n":
			if _in_cs(): _cycle_cs_grenade()
		"w_prev": _cycle_world_weapon(-1)
		"w_next":
			if _in_royale(): _cycle_world_weapon(1)


func _on_button_up(bid: String, long_fired: bool, crouch_kind := "ground") -> void:
	match bid:
		"fire", "fire_l":
			if bid == "fire" and _sniper_quick_scope:
				var cancelled := _sniper_cancel_hover
				_sniper_quick_scope = false
				_sniper_cancel_hover = false
				if cancelled:
					if _in_cs(): game.cs_mode.scoped_level = 0
					elif _in_royale() and game.aim: _send_mouse_btn(MOUSE_BUTTON_RIGHT, false)
					return
				# Release-to-Fire crisp scoped sniper shot!
				AimAssist.haptic("crit")
				game.touch_fire_held = true
				_send_mouse_btn(MOUSE_BUTTON_LEFT, true)
				_sniper_release_timer = 0.05
				return
			game.touch_fire_held = false
			_send_mouse_btn(MOUSE_BUTTON_LEFT, false)
			if bid == "fire" and _hybrid_ads_active:
				_hybrid_ads_active = false
				if game.aim:
					_send_mouse_btn(MOUSE_BUTTON_RIGHT, false)
		"br_nade":
			if _in_royale():
				game.royale.release_cook_throw()
		"w_next":
			if not _in_royale() and not long_fired:
				_cycle_world_weapon(1)
		"alt":
			if _in_cs(): _send_mouse_btn(MOUSE_BUTTON_RIGHT, false)
			elif not _in_vehicle() and not _in_royale() and int(game.hero.selected) in [0, 2]:
				_send_mouse_btn(MOUSE_BUTTON_RIGHT, false)
		"jump":
			_jump_ground_tap = false
			_send_key(KEY_SPACE, false)
		"crouch":
			if crouch_kind == "swim":
				game.keys.erase(KEY_C)
			elif crouch_kind == "ground" and not _in_cs() and not _in_vehicle() and game.grounded and not long_fired:
				cancel_auto_run()
				_send_key(KEY_CTRL, true)
				_send_key(KEY_CTRL, false)
		"interact": _send_key(KEY_E, false)
		"gas":
			if game.touch_throttle > 0.0: game.touch_throttle = 0.0
		"brake":
			if game.touch_throttle < 0.0: game.touch_throttle = 0.0
			if not _pressed_ids.has("drift") and not _pressed_ids.has("vtol_up"): game.keys.erase(KEY_SPACE)
		"drift", "vtol_up": game.keys.erase(KEY_SPACE)
		"vtol_down": game.keys.erase(KEY_Q)
		"nitro":
			if not _joy_walk_owned: game.keys.erase(KEY_SHIFT)
		"horn":
			game.touch_fire_held = false
			_send_mouse_btn(MOUSE_BUTTON_LEFT, false)


func _cycle_cs_grenade() -> void: TouchOverlays.cycle_cs_grenade(game)
func _cycle_world_weapon(step: int) -> void: TouchOverlays.cycle_world_weapon(game, step)


func _draw() -> void:
	if not visible or not is_enabled():
		return
	var s := _ui_scale()
	var vp := size if size.x > 10.0 else get_viewport_rect().size
	var fnt := TouchOverlays.ui_font(game)
	if _pill_sb == null:
		_pill_sb = StyleBoxFlat.new()
	if overlays.warmup_t > 0.0:
		overlays.draw_warmup_overlay(self, vp, s, _anim_t, fnt)
		return
	if overlays.edit_layout_open:
		overlays.draw_layout_editor(self, vp, s, _buttons, _joy_home(), _joy_radius(), _pill_sb, fnt)
		return
	if overlays.settings_open:
		overlays.draw_settings_drawer(self, vp, s, assist, fnt)
		return
	if is_instance_valid(game) and bool(game.photo_mode):
		overlays.draw_photo_touch_bar(self, vp, s, _pill_sb, fnt)
		TouchOverlays.draw_hud_elements(self, s, overlays.button_alpha(), _anim_t, false, {}, _ripples, _buttons, _pressed_ids, _btn_scales, _pill_sb, fnt)
		return
	var show_joy: bool = wants_gameplay_controls() and not (_in_cs() and not bool(game.cs_mode.player_alive))
	if show_joy and (not _sound_cues.is_empty() or assist.target_lock_alpha() > 0.04):
		TouchOverlays.draw_tactical_cues(self, vp, s, _anim_t, _sound_cues, assist.target_lock_alpha(), assist.target_lock_is_auto())
	var jc := _joy_vis_center if _joy_vis_center != Vector2.ZERO else _joy_home()
	var jr := _joy_radius()
	var joy_state := {
		"center": jc, "radius": jr,
		"knob": _joy_vis_knob if _joy_vis_knob != Vector2.ZERO else jc,
		"active": _joy_finger != -1 or _auto_run,
		"auto_run": _auto_run, "ar_hover": _auto_run_hover,
		"in_cs": _in_cs(), "in_veh": _in_vehicle(),
		"can_ar": (not bool(game.crouching)) and (not bool(game.prone)),
		"sprint_owned": _joy_sprint_owned, "walk_owned": _joy_walk_owned,
	}
	TouchOverlays.draw_hud_elements(self, s, overlays.button_alpha(), _anim_t, show_joy, joy_state, _ripples, _buttons, _pressed_ids, _btn_scales, _pill_sb, fnt)
	if overlays.drawer_anim > 0.01:
		overlays.draw_settings_drawer(self, vp, s, assist, fnt)
