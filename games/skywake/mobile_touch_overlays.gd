class_name MobileTouchOverlays
extends RefCounted
## Layer 3 Mobile Interactive Overlays, Tactical Visual Sound Radar & Touch Settings Drawer
## Companion to MobileTouchHUD (keeps both modules well below 1,200 LOC):
## - Smoothly animated Touch Settings Drawer (Sens, Fire Mode, Aim Assist, Sound Radar, Gyro, Quick-Scope, Scale, Alpha, Haptics)
## - PUBG/Fortnite-grade Visualized Tactical Sound Radar (directional gunfire & footstep arcs) + Aim-Lock Reticle
## - Open World 8-Sector Slow-Motion Weapon Wheel Touch Hold-Drag-Release handler
## - Mobile Photo Mode Touch Suite (1-finger orbit, 2-finger pinch FOV zoom, shutter/filter/time/weather/UI bar)
## - Native 2-finger Pinch-to-Zoom & 1-finger Pan on Full-Screen Map
## - Direct touch taps for NPC Dialogue, Mirror-City Phone Jobs, Ending Scorecard Left/Right & Pause Settings bridge

const AimAssist = preload("res://games/skywake/mobile_aim_assist.gd")

const SCALE_PRESETS := [0.88, 1.00, 1.14]
const SCALE_LABELS := ["小 88%", "标准 100%", "大 114%"]
const ALPHA_PRESETS := [0.58, 0.82, 1.00]
const ALPHA_LABELS := ["淡雅 58%", "标准 82%", "高亮 100%"]

var settings_open := false
var drawer_anim := 0.0
var btn_scale_idx := 1
var btn_alpha_idx := 1

var _drawer_rects: Array[Dictionary] = []
var _photo_rects: Array[Dictionary] = []
var _map_fingers := {}
var _map_pinch_dist := 0.0
var _map_pan_finger := -1
var _map_pan_moved := false
var _photo_fingers := {}
var _photo_pinch_dist := 0.0
var _prefs_loaded := false


func load_prefs(game: Node, assist: RefCounted) -> void:
	if _prefs_loaded or not is_instance_valid(game) or game.preferences == null:
		return
	_prefs_loaded = true
	var p: ConfigFile = game.preferences
	assist.look_sens_mul = clampf(float(p.get_value("mobile", "sens_mul", 1.0)), 0.6, 1.8)
	assist.fire_mode = clampi(int(p.get_value("mobile", "fire_mode", 0)), 0, 2)
	assist.aim_assist_enabled = bool(p.get_value("mobile", "aim_assist", true))
	assist.sound_radar_enabled = bool(p.get_value("mobile", "sound_radar", true))
	assist.gyro_mode = clampi(int(p.get_value("mobile", "gyro_mode", 0)), 0, 2)
	assist.quick_scope_fire = bool(p.get_value("mobile", "quick_scope", true))
	AimAssist.haptics_enabled = bool(p.get_value("mobile", "haptics", true))
	btn_scale_idx = clampi(int(p.get_value("mobile", "btn_scale_idx", 1)), 0, 2)
	btn_alpha_idx = clampi(int(p.get_value("mobile", "btn_alpha_idx", 1)), 0, 2)


func save_prefs(game: Node, assist: RefCounted) -> void:
	if not is_instance_valid(game) or game.preferences == null:
		return
	var p: ConfigFile = game.preferences
	p.set_value("mobile", "sens_mul", assist.look_sens_mul)
	p.set_value("mobile", "fire_mode", assist.fire_mode)
	p.set_value("mobile", "aim_assist", assist.aim_assist_enabled)
	p.set_value("mobile", "sound_radar", assist.sound_radar_enabled)
	p.set_value("mobile", "gyro_mode", assist.gyro_mode)
	p.set_value("mobile", "quick_scope", assist.quick_scope_fire)
	p.set_value("mobile", "haptics", AimAssist.haptics_enabled)
	p.set_value("mobile", "btn_scale_idx", btn_scale_idx)
	p.set_value("mobile", "btn_alpha_idx", btn_alpha_idx)
	if not game.headless_test and game.has_method("preferences_path"):
		game.Progress.save_config(p, game.preferences_path())


func button_scale() -> float:
	return float(SCALE_PRESETS[clampi(btn_scale_idx, 0, 2)])


func button_alpha() -> float:
	return float(ALPHA_PRESETS[clampi(btn_alpha_idx, 0, 2)])


func tick_animations(dt: float) -> bool:
	var target := 1.0 if settings_open else 0.0
	var prev := drawer_anim
	drawer_anim = lerpf(drawer_anim, target, 1.0 - exp(-dt * 20.0))
	if absf(drawer_anim - target) < 0.008:
		drawer_anim = target
	return absf(drawer_anim - prev) > 0.001


func clear_map_touches() -> void:
	_map_fingers.clear()
	_map_pinch_dist = 0.0
	_map_pan_finger = -1
	_map_pan_moved = false
	_photo_fingers.clear()
	_photo_pinch_dist = 0.0


static func ui_font(game: Node) -> Font:
	if is_instance_valid(game) and game.hud != null and game.hud.ui != null:
		return game.hud.ui
	return ThemeDB.fallback_font


static func silent_cancel_game_inputs(game: Node, joy_sprint_owned: bool, joy_walk_owned: bool) -> void:
	## Cancels active touch holds without triggering tap-release side effects (never throws primed CS grenades or toggles crouch!).
	if not is_instance_valid(game):
		return
	game.touch_move = Vector2.ZERO
	game.touch_throttle = 0.0
	game.touch_fire_held = false
	game.touch_sprint = false
	game.aim = false
	game.fire = false
	if joy_sprint_owned or joy_walk_owned:
		game.keys.erase(KEY_SHIFT)
	game.keys.erase(KEY_C)
	game.keys.erase(KEY_Q)
	game.keys.erase(KEY_E)
	game.keys.erase(KEY_SPACE)
	if game.royale != null and game.royale.active:
		game.royale.on_fire_input(false)
		game.royale.cook_active = false
	if game.cs_mode != null and game.cs_mode.active:
		var cs: CSMatchState = game.cs_mode
		cs.scoped_level = 0
		cs._nade_primed = false
		cs._nade_throw_mode = 0
		cs._action_hold = false
		cs._ads_held = false
		if is_instance_valid(cs.viewmodel):
			cs.viewmodel.set_nade_primed(false)


static func cycle_cs_grenade(game: Node) -> void:
	var cs: CSMatchState = game.cs_mode
	var slots := [4, 5, 6, 7]
	var keys_w := ["he", "flash", "smoke", "molo"]
	var start_i := slots.find(cs.active_slot)
	for off in range(1, 5):
		var idx := (start_i + off) % 4
		if int(cs.player_wallet.get(keys_w[idx], 0)) > 0:
			cs.select_slot(slots[idx]); return


static func cycle_world_weapon(game: Node, step: int) -> void:
	if game.royale != null and game.royale.active:
		var cur_s: int = game.royale.inv.active_slot
		for off in range(1, 6):
			var nxt_s := posmod(cur_s - 1 + off * step, 5) + 1
			if game.royale.equip_br_slot(nxt_s): return
		return
	game.equip(posmod(game.hero.selected + step, game.Avatar.NAMES.size()))


func is_modal_close_needed(game: Node) -> bool:
	if not is_instance_valid(game):
		return false
	if game.mode in [game.Mode.MAP, game.Mode.STUDIO]:
		return true
	if game.mode == game.Mode.PLAY:
		if game.photo_mode or bool(game.npc_menu.get("active", false)):
			return true
		if game.missions and game.missions.phone_open:
			return true
		if game.royale and game.royale.active and game.royale.inventory_open:
			return true
		if game.cs_mode and game.cs_mode.active and (game.cs_mode.buy_menu_open or game.cs_mode.map_picker_open or game.cs_mode.scoreboard_open):
			return true
	return false


func close_active_modal(game: Node) -> void:
	if not is_instance_valid(game):
		return
	if game.mode == game.Mode.PLAY:
		if game.cs_mode and game.cs_mode.active:
			if game.cs_mode.scoreboard_open:
				game.cs_mode.scoreboard_open = false
				game.cs_mode.mark_hud_dirty()
				return
			if game.cs_mode.buy_menu_open:
				game.cs_mode._set_buy_menu(false)
				return
			if game.cs_mode.map_picker_open:
				game.cs_mode._set_map_picker(false)
				return
		if game.royale and game.royale.active and game.royale.inventory_open:
			game.royale.toggle_inventory()
			return
		if game.missions and game.missions.phone_open:
			game.missions.phone_open = false
			if game.hud: game.hud.queue_redraw()
			return
		if bool(game.npc_menu.get("active", false)):
			game.npc_menu.active = false
			if game.hud: game.hud.queue_redraw()
			return
		if game.photo_mode:
			game.toggle_photo_mode()
			return
	var ev := InputEventKey.new()
	ev.physical_keycode = KEY_ESCAPE
	ev.keycode = KEY_ESCAPE
	ev.pressed = true
	ev.echo = false
	SkywakeInputRouter.handle_input(game, ev)


func handle_ending_or_pause_tap(game: Node, pos: Vector2, vp: Vector2) -> bool:
	## Fixes unreachable Ending Scorecard Right button (Return to Open World / Leave) & bridges Pause Row-6 to Touch Settings!
	if not is_instance_valid(game) or game.hud == null:
		return false
	if game.mode == game.Mode.PAUSE and int(game.pause_tab) == 1:
		var r6: Rect2 = game.hud.setting_toggle_rect(6)
		if r6.grow(4.0).has_point(pos):
			AimAssist.haptic("tap")
			settings_open = true
			return true
		return false
	if game.mode in [game.Mode.DOWN, game.Mode.WIN]:
		# Match hud.gd draw_scorecard button geometry exactly
		var has_scorecard: bool = (game.royale != null and game.royale.active) or game.party.active or game.duo.active or game.arena.visible
		if not has_scorecard:
			return false
		var c := vp * 0.5
		var panel_end_y := c.y - 196.0 + 410.0
		var btn_l := Rect2(c.x - 244.0, panel_end_y - 62.0, 224.0, 42.0)
		var btn_r := Rect2(c.x + 20.0, panel_end_y - 62.0, 224.0, 42.0)
		if btn_l.grow(8.0).has_point(pos):
			AimAssist.haptic("hit")
			SkywakeInputRouter.confirm(game)
			return true
		if btn_r.grow(8.0).has_point(pos):
			AimAssist.haptic("tap")
			if game.royale != null and game.royale.active:
				game.royale.leave()
			elif game.party.active:
				game.party.leave()
			elif game.duo.active:
				game.duo.leave()
			elif game.arena.visible:
				game.leave_battle()
			else:
				game.switch(game.Mode.PLAY)
			return true
		return true
	return false


func handle_wheel_touch(game: Node, event: InputEvent, vp: Vector2, wheel_finger := -1) -> bool:
	## Native touch hold-drag-release for Open World 8-Sector Slow-Motion Weapon Wheel (bound to owning finger)!
	if not is_instance_valid(game) or not bool(game.wheel_open):
		return false
	var center := vp * 0.5
	if event is InputEventScreenTouch:
		var st := event as InputEventScreenTouch
		if wheel_finger >= 0 and st.index != wheel_finger:
			return true
		var off := st.position - center
		if off.length() > 18.0:
			var ang := fposmod(atan2(off.y, off.x) + PI * 0.5 + PI / 8.0, TAU)
			var nh := clampi(int(floorf(ang / (TAU / 8.0))), 0, 7)
			if nh != int(game.wheel_hover):
				game.wheel_hover = nh
				AimAssist.haptic("tick")
				if game.hud: game.hud.queue_redraw()
		if not st.pressed:
			var apply := off.length() > 18.0
			if apply: AimAssist.haptic("hit")
			game.close_weapon_wheel(apply)
		return true
	if event is InputEventScreenDrag:
		var sd := event as InputEventScreenDrag
		if wheel_finger >= 0 and sd.index != wheel_finger:
			return true
		var off_d := sd.position - center
		if off_d.length() > 18.0:
			var ang_d := fposmod(atan2(off_d.y, off_d.x) + PI * 0.5 + PI / 8.0, TAU)
			var nh_d := clampi(int(floorf(ang_d / (TAU / 8.0))), 0, 7)
			if nh_d != int(game.wheel_hover):
				game.wheel_hover = nh_d
				AimAssist.haptic("tick")
				if game.hud: game.hud.queue_redraw()
		return true
	return false


func rebuild_photo_rects(vp: Vector2, s: float) -> void:
	_photo_rects.clear()
	var items := [
		["photo_shoot", "拍摄", Color("ffdc72"), true],
		["photo_filter", "滤镜", Color("5ef6ff"), false],
		["photo_time", "时间", Color("72ffca"), false],
		["photo_weather", "天气", Color("9ec6ff"), false],
		["photo_ui", "显隐框", Color("d6e8f8"), false],
	]
	var pw := 84.0 * s
	var ph := 40.0 * s
	var gap := 8.0 * s
	var total_w := float(items.size()) * pw + float(items.size() - 1) * gap
	var x := (vp.x - total_w) * 0.5
	var y := vp.y - 62.0 * s
	for it in items:
		_photo_rects.append({"rect": Rect2(x, y, pw, ph), "action": String(it[0]), "label": String(it[1]), "accent": it[2], "hot": bool(it[3])})
		x += pw + gap


func handle_photo_touch(game: Node, event: InputEvent, vp: Vector2, s: float) -> bool:
	## Native Mobile Photo Mode controls: bottom shutter/filter/time/weather bar + 1-finger orbit + 2-finger pinch FOV zoom.
	if not is_instance_valid(game) or not bool(game.photo_mode):
		_photo_fingers.clear()
		_photo_pinch_dist = 0.0
		return false
	if _photo_rects.is_empty():
		rebuild_photo_rects(vp, s)
	if event is InputEventScreenTouch:
		var st := event as InputEventScreenTouch
		if st.pressed:
			for entry in _photo_rects:
				if (entry.rect as Rect2).grow(4.0).has_point(st.position):
					AimAssist.haptic("hit" if String(entry.action) == "photo_shoot" else "tap")
					match String(entry.action):
						"photo_shoot": game.capture_photo()
						"photo_filter":
							game.photo_filter = (int(game.photo_filter) + 1) % game.PHOTO_FILTERS.size()
							game._apply_photo_filter()
							if game.sound: game.sound.play("orb", -15.0, 1.2)
						"photo_time":
							game.world.set_hour(float(game.world.hour) + 3.0)
							if game.sound: game.sound.play("orb", -16.0, 1.05)
						"photo_weather":
							var nw: int = (int(game.world.weather) + 1) % game.Island.WEATHER_NAMES.size()
							game.world.set_weather(nw)
							if game.sound: game.sound.play("orb", -15.0, 1.1)
						"photo_ui":
							game.photo_ui = not bool(game.photo_ui)
					if game.hud: game.hud.queue_redraw()
					return true
			_photo_fingers[st.index] = st.position
			if _photo_fingers.size() == 2:
				var pts := _photo_fingers.values()
				_photo_pinch_dist = (pts[0] as Vector2).distance_to(pts[1] as Vector2)
			return true
		else:
			_photo_fingers.erase(st.index)
			if _photo_fingers.size() < 2:
				_photo_pinch_dist = 0.0
			return true
	if event is InputEventScreenDrag:
		var sd := event as InputEventScreenDrag
		if not _photo_fingers.has(sd.index):
			return false
		_photo_fingers[sd.index] = sd.position
		if _photo_fingers.size() >= 2:
			var pts_d := _photo_fingers.values()
			var nd := (pts_d[0] as Vector2).distance_to(pts_d[1] as Vector2)
			if _photo_pinch_dist > 14.0 and nd > 14.0:
				var delta_d := nd - _photo_pinch_dist
				game.photo_fov = clampf(float(game.photo_fov) - delta_d * 0.085, 24.0, 85.0)
				_photo_pinch_dist = nd
				if game.hud: game.hud.queue_redraw()
			else:
				_photo_pinch_dist = nd
			return true
		game.photo_yaw = wrapf(float(game.photo_yaw) - sd.relative.x * 0.0042, -PI, PI)
		game.photo_pitch = clampf(float(game.photo_pitch) - sd.relative.y * 0.0036, -1.35, 1.35)
		return true
	return false


func draw_photo_touch_bar(canvas: CanvasItem, vp: Vector2, s: float, pill_sb: StyleBoxFlat, font: Font = null) -> void:
	rebuild_photo_rects(vp, s)
	if font == null:
		font = ThemeDB.fallback_font
	for entry in _photo_rects:
		var rc: Rect2 = entry.rect
		var acc: Color = entry.accent
		var hot: bool = bool(entry.hot)
		pill_sb.bg_color = Color(0.16, 0.14, 0.05, 0.88) if hot else Color(0.04, 0.10, 0.16, 0.82)
		pill_sb.border_color = Color(acc, 0.92 if hot else 0.68)
		pill_sb.set_border_width_all(maxi(1, roundi(1.5 * s)))
		pill_sb.set_corner_radius_all(roundi(10.0 * s))
		canvas.draw_style_box(pill_sb, rc)
		var fs := roundi(13.0 * s)
		var lbl := String(entry.label)
		var tw := font.get_string_size(lbl, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		canvas.draw_string(font, Vector2(rc.get_center().x - tw * 0.5, rc.get_center().y + fs * 0.36), lbl, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color("ffecaa") if hot else Color.WHITE)


func handle_npc_or_phone_tap(game: Node, pos: Vector2, vp: Vector2) -> bool:
	## Direct touch selection for NPC Dialogue Options (npc_menu) and Mirror-City Phone Jobs (missions.phone_open).
	if not is_instance_valid(game) or game.mode != game.Mode.PLAY:
		return false
	if bool(game.npc_menu.get("active", false)) and not game.driving and not game.boating and not game.arena.visible:
		var m_opts: Array = game.npc_menu.get("opts", [])
		var in_br: bool = game.royale != null and game.royale.active
		var has_comms: bool = not in_br and not game.racing and game.world.story != null and not String(game.world.story.active_line).is_empty() and not game.arena.visible and not game.party.active
		var m_w := 356.0
		var m_h := 38.0 + float(m_opts.size()) * 29.0
		var m_pos := Vector2(vp.x * 0.5 - m_w * 0.5, vp.y - (152.0 if has_comms else 84.0) - m_h)
		for oi in m_opts.size():
			var oy := m_pos.y + 50.0 + float(oi) * 29.0
			var row_r := Rect2(m_pos.x + 6.0, oy - 18.0, m_w - 12.0, 27.0)
			if row_r.has_point(pos):
				AimAssist.haptic("tap")
				game._pick_npc_option(oi)
				return true
		if not Rect2(m_pos, Vector2(m_w, m_h)).grow(8.0).has_point(pos):
			game.npc_menu.active = false
			if game.hud: game.hud.queue_redraw()
			return true
		return true

	if game.missions and bool(game.missions.phone_open):
		var ph_x: float = vp.x - 510.0 if (game.wanted and int(game.wanted.stars) > 0 and vp.y <= 780.0) else (vp.x - 260.0)
		var ph := Rect2(ph_x, vp.y - 494.0, 238.0, 210.0)
		for ji in game.missions.JOBS.size():
			var jy := ph.position.y + 38.0 + float(ji) * 48.0
			var jbox := Rect2(ph.position.x + 8.0, jy, ph.size.x - 16.0, 44.0)
			if jbox.has_point(pos):
				AimAssist.haptic("hit")
				game.missions.start_job(ji)
				if game.hud: game.hud.queue_redraw()
				return true
		if not ph.grow(10.0).has_point(pos):
			game.missions.phone_open = false
			if game.hud: game.hud.queue_redraw()
			return true
		return true
	return false


func handle_map_touch(game: Node, event: InputEvent) -> bool:
	## Native 2-finger pinch-to-zoom + 1-finger pan/tap on Full-Screen Map (Mode.MAP).
	if not is_instance_valid(game) or game.mode != game.Mode.MAP or game.hud == null:
		clear_map_touches()
		return false
	var hud = game.hud
	if event is InputEventScreenTouch:
		var st := event as InputEventScreenTouch
		if st.pressed:
			_map_fingers[st.index] = st.position
			if _map_fingers.size() == 2:
				var pts := _map_fingers.values()
				_map_pinch_dist = (pts[0] as Vector2).distance_to(pts[1] as Vector2)
				if _map_pan_finger != -1:
					hud.end_map_drag(st.position)
					_map_pan_finger = -1
			elif _map_fingers.size() == 1 and hud.map_rect().has_point(st.position):
				_map_pan_finger = st.index
				_map_pan_moved = false
				hud.begin_map_drag(st.position)
			return true
		else:
			_map_fingers.erase(st.index)
			if _map_fingers.size() < 2:
				_map_pinch_dist = 0.0
			if st.index == _map_pan_finger:
				var was_drag: bool = hud.end_map_drag(st.position)
				_map_pan_finger = -1
				if not was_drag and not _map_pan_moved and hud.map_rect().has_point(st.position):
					AimAssist.haptic("tap")
					hud.pick(st.position)
				hud.queue_redraw()
			return true
	if event is InputEventScreenDrag:
		var sd := event as InputEventScreenDrag
		if not _map_fingers.has(sd.index):
			return false
		_map_fingers[sd.index] = sd.position
		if _map_fingers.size() >= 2:
			var pts := _map_fingers.values()
			var p0: Vector2 = pts[0]
			var p1: Vector2 = pts[1]
			var new_dist := p0.distance_to(p1)
			if _map_pinch_dist > 14.0 and new_dist > 14.0:
				var ratio := clampf(new_dist / _map_pinch_dist, 0.78, 1.28)
				if absf(ratio - 1.0) > 0.012:
					hud.zoom_map(ratio, (p0 + p1) * 0.5)
					_map_pinch_dist = new_dist
					hud.queue_redraw()
			else:
				_map_pinch_dist = new_dist
			_map_pan_moved = true
			return true
		if sd.index == _map_pan_finger:
			if sd.relative.length() > 2.5:
				_map_pan_moved = true
			hud.drag_map(sd.position)
			hud.queue_redraw()
			return true
	return false


func _drawer_panel_rect(vp: Vector2, s: float) -> Rect2:
	var pw := minf(506.0 * s, vp.x - 36.0)
	var ph := minf(502.0 * s, vp.y - 24.0)
	return Rect2((vp.x - pw) * 0.5, (vp.y - ph) * 0.5, pw, ph)


func rebuild_drawer_rects(vp: Vector2, s: float) -> void:
	_drawer_rects.clear()
	if not settings_open:
		return
	var panel := _drawer_panel_rect(vp, s)
	var row_h := minf(44.0 * s, (panel.size.y - 84.0 * s) / 9.0)
	var btn_h := minf(32.0 * s, row_h - 6.0 * s)
	_drawer_rects.append({"rect": Rect2(panel.end.x - 84.0 * s, panel.position.y + 10.0 * s, 70.0 * s, 30.0 * s), "action": "close"})
	var row_y := panel.position.y + 52.0 * s
	_drawer_rects.append({"rect": Rect2(panel.end.x - 210.0 * s, row_y + 3.0 * s, 44.0 * s, btn_h), "action": "sens_down"})
	_drawer_rects.append({"rect": Rect2(panel.end.x - 64.0 * s, row_y + 3.0 * s, 44.0 * s, btn_h), "action": "sens_up"})
	row_y += row_h
	for act in ["fire_mode", "aim_assist", "sound_radar", "gyro", "quick_scope", "btn_scale", "btn_alpha", "haptics"]:
		_drawer_rects.append({"rect": Rect2(panel.end.x - 210.0 * s, row_y + 3.0 * s, 190.0 * s, btn_h), "action": act})
		row_y += row_h


func handle_settings_tap(game: Node, assist: RefCounted, pos: Vector2, vp := Vector2.ZERO, s := 1.0) -> bool:
	if not settings_open:
		return false
	if _drawer_rects.is_empty() and vp.x > 10.0:
		rebuild_drawer_rects(vp, s)
	for entry in _drawer_rects:
		var rc: Rect2 = entry.rect
		if rc.grow(4.0).has_point(pos):
			var act := String(entry.action)
			AimAssist.haptic("tap")
			match act:
				"close":
					settings_open = false
				"sens_down":
					assist.look_sens_mul = snappedf(clampf(assist.look_sens_mul - 0.15, 0.60, 1.80), 0.05)
				"sens_up":
					assist.look_sens_mul = snappedf(clampf(assist.look_sens_mul + 0.15, 0.60, 1.80), 0.05)
				"fire_mode":
					assist.fire_mode = (int(assist.fire_mode) + 1) % 3
					AimAssist.haptic("hit")
				"aim_assist":
					assist.aim_assist_enabled = not assist.aim_assist_enabled
				"sound_radar":
					assist.sound_radar_enabled = not assist.sound_radar_enabled
				"gyro":
					assist.gyro_mode = (assist.gyro_mode + 1) % 3
				"quick_scope":
					assist.quick_scope_fire = not assist.quick_scope_fire
				"btn_scale":
					btn_scale_idx = (btn_scale_idx + 1) % 3
				"btn_alpha":
					btn_alpha_idx = (btn_alpha_idx + 1) % 3
				"haptics":
					AimAssist.haptics_enabled = not AimAssist.haptics_enabled
					if AimAssist.haptics_enabled:
						AimAssist.haptic("hit")
			save_prefs(game, assist)
			return true
	settings_open = false
	return true


func draw_settings_drawer(canvas: CanvasItem, vp: Vector2, s: float, assist: RefCounted, font: Font = null) -> void:
	_drawer_rects.clear()
	if not settings_open and drawer_anim <= 0.01:
		return
	var a := clampf(drawer_anim if settings_open else drawer_anim, 0.0, 1.0)
	if a <= 0.01 and settings_open:
		a = 1.0
	var slide_y := (1.0 - a) * 28.0 * s
	if font == null:
		font = ThemeDB.fallback_font
	canvas.draw_rect(Rect2(Vector2.ZERO, vp), Color(0.02, 0.05, 0.09, 0.58 * a))
	var panel := _drawer_panel_rect(vp, s)
	panel.position.y += slide_y
	canvas.draw_rect(panel, Color(0.035, 0.088, 0.142, 0.96 * a))
	canvas.draw_rect(Rect2(panel.position, Vector2(panel.size.x, 3.0 * s)), Color("5ef6ff", a))
	canvas.draw_rect(panel, Color("5ef6ff", 0.65 * a), false, 1.5 * s)

	var hfs := roundi(18.0 * s)
	canvas.draw_string(font, panel.position + Vector2(20.0 * s, 30.0 * s), "移动端手感与触控设置", HORIZONTAL_ALIGNMENT_LEFT, -1, hfs, Color("ffdc86", a))
	var close_r := Rect2(panel.end.x - 84.0 * s, panel.position.y + 10.0 * s, 70.0 * s, 30.0 * s)
	canvas.draw_rect(close_r, Color(0.08, 0.20, 0.28, 0.94 * a))
	canvas.draw_rect(close_r, Color("5ef6ff", 0.80 * a), false, 1.2 * s)
	var cfs := roundi(13.0 * s)
	var ctw := font.get_string_size("完成", HORIZONTAL_ALIGNMENT_LEFT, -1, cfs).x
	canvas.draw_string(font, Vector2(close_r.get_center().x - ctw * 0.5, close_r.get_center().y + cfs * 0.36), "完成", HORIZONTAL_ALIGNMENT_LEFT, -1, cfs, Color(1.0, 1.0, 1.0, a))
	_drawer_rects.append({"rect": close_r, "action": "close"})

	var row_h := minf(44.0 * s, (panel.size.y - 84.0 * s) / 9.0)
	var btn_h := minf(32.0 * s, row_h - 6.0 * s)
	var row_y := panel.position.y + 52.0 * s
	var lfs := roundi(14.0 * s)
	var vfs := roundi(13.0 * s)

	canvas.draw_string(font, Vector2(panel.position.x + 22.0 * s, row_y + row_h * 0.55), "触控视角倍率", HORIZONTAL_ALIGNMENT_LEFT, -1, lfs, Color(0.93, 0.96, 1.0, a))
	var r_dn := Rect2(panel.end.x - 210.0 * s, row_y + 3.0 * s, 44.0 * s, btn_h)
	var r_up := Rect2(panel.end.x - 64.0 * s, row_y + 3.0 * s, 44.0 * s, btn_h)
	for pair in [[r_dn, "-", "sens_down"], [r_up, "+", "sens_up"]]:
		var pr: Rect2 = pair[0]
		canvas.draw_rect(pr, Color(0.05, 0.14, 0.21, 0.94 * a))
		canvas.draw_rect(pr, Color("5ef6ff", 0.72 * a), false, 1.2 * s)
		var ptw := font.get_string_size(String(pair[1]), HORIZONTAL_ALIGNMENT_LEFT, -1, vfs).x
		canvas.draw_string(font, Vector2(pr.get_center().x - ptw * 0.5, pr.get_center().y + vfs * 0.36), String(pair[1]), HORIZONTAL_ALIGNMENT_LEFT, -1, vfs, Color(1.0, 1.0, 1.0, a))
		_drawer_rects.append({"rect": pr, "action": String(pair[2])})
	var sv_txt := "%.2fx" % float(assist.look_sens_mul)
	var sv_w := font.get_string_size(sv_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, vfs).x
	canvas.draw_string(font, Vector2((r_dn.end.x + r_up.position.x) * 0.5 - sv_w * 0.5, row_y + row_h * 0.55), sv_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, vfs, Color("ffdc86", a))
	row_y += row_h

	var fm_idx := clampi(int(assist.fire_mode), 0, 2)
	var rows := [
		["开火操控模式", AimAssist.FIRE_MODE_LABELS[fm_idx], fm_idx != 0, "fire_mode"],
		["双层辅助瞄准", "已开启" if assist.aim_assist_enabled else "已关闭", assist.aim_assist_enabled, "aim_assist"],
		["可视化声纹雷达", "已开启" if assist.sound_radar_enabled else "已关闭", assist.sound_radar_enabled, "sound_radar"],
		["陀螺仪微调", ["关闭", "仅开镜", "全程开启"][clampi(assist.gyro_mode, 0, 2)], assist.gyro_mode != 0, "gyro"],
		["狙击开镜松手开火", "开启 (AWP)" if assist.quick_scope_fire else "关闭 (独立开镜)", assist.quick_scope_fire, "quick_scope"],
		["触控按键尺寸", SCALE_LABELS[btn_scale_idx], btn_scale_idx != 1, "btn_scale"],
		["触控按键透明度", ALPHA_LABELS[btn_alpha_idx], btn_alpha_idx != 1, "btn_alpha"],
		["触觉震动反馈", "已开启" if AimAssist.haptics_enabled else "已关闭", AimAssist.haptics_enabled, "haptics"],
	]
	for r_item in rows:
		canvas.draw_string(font, Vector2(panel.position.x + 22.0 * s, row_y + row_h * 0.55), String(r_item[0]), HORIZONTAL_ALIGNMENT_LEFT, -1, lfs, Color(0.93, 0.96, 1.0, a))
		var pill := Rect2(panel.end.x - 210.0 * s, row_y + 3.0 * s, 190.0 * s, btn_h)
		var is_on: bool = bool(r_item[2])
		var col := Color("ffdc86") if (String(r_item[3]) == "fire_mode" and fm_idx == 2) else (Color("5ef6ff") if is_on else Color("8ea4b8"))
		canvas.draw_rect(pill, Color(0.09, 0.25, 0.34, 0.92 * a) if is_on else Color(0.06, 0.13, 0.20, 0.88 * a))
		canvas.draw_rect(pill, Color(col, 0.82 * a), false, 1.2 * s)
		var vtxt := String(r_item[1])
		var vw := font.get_string_size(vtxt, HORIZONTAL_ALIGNMENT_LEFT, -1, vfs).x
		canvas.draw_string(font, Vector2(pill.get_center().x - vw * 0.5, pill.get_center().y + vfs * 0.36), vtxt, HORIZONTAL_ALIGNMENT_LEFT, -1, vfs, Color(col.lightened(0.22), a) if is_on else Color(0.82, 0.86, 0.91, a))
		_drawer_rects.append({"rect": pill, "action": String(r_item[3])})
		row_y += row_h

	var tip := "设置即时生效并自动保存 · 桌面端键鼠零影响"
	var tip_fs := roundi(11.5 * s)
	var tip_w := font.get_string_size(tip, HORIZONTAL_ALIGNMENT_LEFT, -1, tip_fs).x
	canvas.draw_string(font, Vector2(panel.get_center().x - tip_w * 0.5, panel.end.y - 12.0 * s), tip, HORIZONTAL_ALIGNMENT_LEFT, -1, tip_fs, Color("84f4ff", 0.84 * a))


static func draw_tactical_cues(canvas: CanvasItem, vp: Vector2, s: float, anim_t: float, sound_cues: Array[Dictionary], lock_alpha: float, lock_auto: bool) -> void:
	## Draws PUBG/Fortnite Visualized Tactical Sound Radar arcs + subtle Aim-Assist / Auto-Fire lock brackets.
	var c := vp * 0.5
	var radar_r := minf(vp.x, vp.y) * 0.175
	for cue in sound_cues:
		var ang: float = float(cue.angle)
		var str_v: float = clampf(float(cue.strength), 0.15, 1.0)
		var is_shot := String(cue.kind) == "shot"
		var col := Color("ff7842", 0.82 * str_v) if is_shot else Color("5ef6ff", 0.54 * str_v)
		var span := 0.22 if is_shot else 0.17
		var r_now := radar_r + (4.0 * sin(anim_t * 14.0) if is_shot else 0.0) * s
		canvas.draw_arc(c, r_now, ang - span, ang + span, 14, col, (3.6 if is_shot else 2.2) * s, true)
		var dir := Vector2(cos(ang), sin(ang))
		var perp := dir.orthogonal()
		var tip := c + dir * (r_now + (10.5 if is_shot else 6.5) * s)
		var base := c + dir * (r_now + 1.5 * s)
		canvas.draw_colored_polygon(PackedVector2Array([tip, base + perp * (5.2 if is_shot else 3.6) * s, base - perp * (5.2 if is_shot else 3.6) * s]), col)

	if lock_alpha > 0.04:
		var l_col := Color("ffdc64", 0.88 * lock_alpha) if lock_auto else Color("5ef6ff", 0.56 * lock_alpha)
		var br_r := lerpf(28.0, 17.0, lock_alpha) * s
		var w_arc := (2.6 if lock_auto else 1.7) * s
		for q in 4:
			var a0 := float(q) * PI * 0.5 + PI * 0.16
			canvas.draw_arc(c, br_r, a0, a0 + PI * 0.18, 8, l_col, w_arc, true)


static func draw_hud_elements(canvas: CanvasItem, s: float, alpha_mul: float, anim_t: float, show_joy: bool, joy_state: Dictionary, ripples: Array[Dictionary], buttons: Array[Dictionary], pressed_ids: Dictionary, btn_scales: Dictionary, pill_sb: StyleBoxFlat, font: Font = null) -> void:
	if font == null:
		font = ThemeDB.fallback_font
	var pulse_wave := 0.5 + 0.5 * sin(anim_t * 5.6)
	var a_m := clampf(alpha_mul, 0.45, 1.0)

	if show_joy:
		var jc: Vector2 = joy_state.center
		var jr: float = float(joy_state.radius)
		var knob: Vector2 = joy_state.knob
		var active_j: bool = bool(joy_state.active)
		var auto_run: bool = bool(joy_state.auto_run)
		var ar_hover: bool = bool(joy_state.ar_hover)
		var in_cs: bool = bool(joy_state.in_cs)
		var in_veh: bool = bool(joy_state.in_veh)
		var can_ar: bool = bool(joy_state.can_ar)
		var sprint_owned: bool = bool(joy_state.sprint_owned)
		var walk_owned: bool = bool(joy_state.walk_owned)
		var defl := clampf(jc.distance_to(knob) / maxf(jr, 1.0), 0.0, 1.0)

		var rim_col := Color("72ffca", 0.90 * a_m) if auto_run else Color(0.38, 0.96, 1.0, (0.42 + 0.44 * defl if active_j else 0.34) * a_m)
		canvas.draw_circle(jc, jr, Color(0.05, 0.09, 0.15, (0.42 if active_j else 0.24) * a_m))
		canvas.draw_arc(jc, jr, 0.0, TAU, 48, rim_col, 2.2 * s, true)
		# Analog deflection directional glow arc on rim
		if active_j and defl > 0.12:
			var j_ang := (knob - jc).angle()
			var glow_c := Color("72ffca", 0.84 * defl * a_m) if (sprint_owned or auto_run) else Color("5ef6ff", 0.72 * defl * a_m)
			canvas.draw_arc(jc, jr + 1.5 * s, j_ang - 0.55, j_ang + 0.55, 16, glow_c, 3.6 * s, true)

		var ch_col := Color(0.76, 0.94, 1.0, (0.34 if active_j else 0.22) * a_m)
		var ch_r := jr - 9.0 * s
		for ang_i in 4:
			var d_dir := Vector2.from_angle(float(ang_i) * PI * 0.5)
			var perp := d_dir.orthogonal()
			var tip := jc + d_dir * (ch_r + 3.5 * s)
			canvas.draw_polyline(PackedVector2Array([tip - d_dir * 4.5 * s + perp * 4.0 * s, tip, tip - d_dir * 4.5 * s - perp * 4.0 * s]), ch_col, 1.4 * s, true)

		if in_cs:
			canvas.draw_arc(jc, jr * 0.56, 0.0, TAU, 36, Color(0.76, 0.92, 1.0, 0.26 * a_m), 1.3 * s, true)
		elif not in_veh and active_j and not auto_run:
			canvas.draw_arc(jc, jr, -PI * 0.72, -PI * 0.28, 16, Color("72ffca", 0.74 * a_m), 3.0 * s, true)
			if can_ar:
				var lock_c := jc + Vector2(0.0, -jr * 1.36)
				var lock_r := (20.0 if ar_hover else 15.0) * s
				var lock_col := Color("72ffca", a_m) if ar_hover else Color(0.72, 0.92, 1.0, 0.58 * a_m)
				canvas.draw_circle(lock_c, lock_r, Color(0.05, 0.18, 0.22, (0.80 if ar_hover else 0.45) * a_m))
				canvas.draw_arc(lock_c, lock_r, 0.0, TAU, 24, lock_col, (2.4 if ar_hover else 1.5) * s, true)
				var lfs := roundi(10.5 * s)
				var ltxt := "松手锁" if ar_hover else "自动跑"
				var ltw := font.get_string_size(ltxt, HORIZONTAL_ALIGNMENT_LEFT, -1, lfs).x
				canvas.draw_string(font, lock_c + Vector2(-ltw * 0.5, lfs * 0.36), ltxt, HORIZONTAL_ALIGNMENT_LEFT, -1, lfs, Color(1.0, 1.0, 1.0, a_m) if ar_hover else lock_col)

		var knob_r := (29.5 if active_j else 27.5) * s
		var knob_col := Color("72ffca", 0.94 * a_m) if auto_run else (Color(0.45, 0.96, 1.0, 0.90 * a_m) if active_j else Color(0.78, 0.92, 1.0, 0.48 * a_m))
		if active_j:
			canvas.draw_circle(knob, knob_r + 5.0 * s, Color(knob_col.r, knob_col.g, knob_col.b, 0.14 * a_m))
		canvas.draw_circle(knob, knob_r, Color(0.10, 0.18, 0.28, (0.76 if active_j else 0.48) * a_m))
		canvas.draw_arc(knob, knob_r, 0.0, TAU, 32, knob_col, 2.4 * s, true)
		if auto_run:
			var afs := roundi(12.5 * s)
			var atxt := "自动奔跑 · 轻触取消"
			var atw := font.get_string_size(atxt, HORIZONTAL_ALIGNMENT_LEFT, -1, afs).x
			canvas.draw_string(font, jc + Vector2(-atw * 0.5, -jr - 10.0 * s), atxt, HORIZONTAL_ALIGNMENT_LEFT, -1, afs, Color("72ffca", a_m))
		elif sprint_owned:
			var sp_fs := roundi(12.0 * s)
			canvas.draw_string(font, jc + Vector2(-18.0 * s, -jr - 8.0 * s), "疾跑", HORIZONTAL_ALIGNMENT_LEFT, -1, sp_fs, Color("72ffca", a_m))
		elif walk_owned:
			var wk_fs := roundi(12.0 * s)
			canvas.draw_string(font, jc + Vector2(-18.0 * s, -jr - 8.0 * s), "静步", HORIZONTAL_ALIGNMENT_LEFT, -1, wk_fs, Color("a6dcff", a_m))

	for rp in ripples:
		var prog := clampf(float(rp.t) / 0.22, 0.0, 1.0)
		var col_r: Color = rp.col
		var rad_r := lerpf(float(rp.r_max) * 0.52, float(rp.r_max), 1.0 - pow(1.0 - prog, 2.0))
		canvas.draw_arc(rp.pos, rad_r, 0.0, TAU, 32, Color(col_r.r, col_r.g, col_r.b, (1.0 - prog) * 0.75 * a_m), 2.2 * s, true)

	for b in buttons:
		var bid := String(b.id)
		var is_down := pressed_ids.has(bid)
		var is_act := bool(b.active)
		var is_pulse := bool(b.get("pulse", false))
		var sc := float(btn_scales.get(bid, 1.0))
		var accent: Color = b.accent
		var fill_a := (0.40 if is_down else (0.52 + (0.12 * pulse_wave if is_pulse else 0.0) if is_act else 0.46)) * a_m
		var fill := Color(accent.r, accent.g, accent.b, fill_a) if is_down else (Color(accent.r * 0.48, accent.g * 0.48, accent.b * 0.48, fill_a) if is_act else Color(0.05, 0.09, 0.15, fill_a))
		var rim := Color(accent.r, accent.g, accent.b, (0.98 if (is_down or is_act) else 0.66) * a_m)
		var lbl := String(b.label)
		var sub := String(b.sub)
		var prog := float(b.get("progress", -1.0))

		if String(b.kind) == "circle":
			var c: Vector2 = b.center
			var r: float = float(b.radius) * sc
			if is_down:
				canvas.draw_circle(c, r + 5.0 * s, Color(accent.r, accent.g, accent.b, 0.16 * a_m))
			if is_pulse:
				canvas.draw_arc(c, r + (3.5 + 3.2 * pulse_wave) * s, 0.0, TAU, 36, Color(accent.r, accent.g, accent.b, 0.48 * (1.0 - pulse_wave * 0.45) * a_m), 2.4 * s, true)
			canvas.draw_circle(c, r, fill)
			canvas.draw_arc(c, r, 0.0, TAU, 36, rim, (2.6 if is_down else 2.0) * s, true)
			if prog >= 0.0 and prog <= 1.0:
				canvas.draw_arc(c, r - 3.0 * s, -PI * 0.5, -PI * 0.5 + TAU * prog, 32, Color(accent.r, accent.g, accent.b, 0.96 * a_m), 3.6 * s, true)
			var fs := roundi(clampf(r * 0.40, 11.0, 22.0))
			var tw := font.get_string_size(lbl, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
			var ly := c.y + fs * 0.34 - (4.0 * s if not sub.is_empty() else 0.0)
			canvas.draw_string(font, Vector2(c.x - tw * 0.5, ly), lbl, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(1.0, 1.0, 1.0, minf(1.0, a_m + 0.14)))
			if not sub.is_empty():
				var sfs := roundi(11.0 * s)
				var stw := font.get_string_size(sub, HORIZONTAL_ALIGNMENT_LEFT, -1, sfs).x
				canvas.draw_string(font, Vector2(c.x - stw * 0.5, c.y + r * 0.56), sub, HORIZONTAL_ALIGNMENT_LEFT, -1, sfs, Color(accent.lightened(0.26), minf(1.0, a_m + 0.10)))
		else:
			var rc0: Rect2 = b.rect
			var sz_s := rc0.size * sc
			var rc := Rect2(rc0.get_center() - sz_s * 0.5, sz_s)
			pill_sb.bg_color = fill
			pill_sb.border_color = rim
			pill_sb.set_border_width_all(maxi(1, roundi(1.6 * s)))
			pill_sb.set_corner_radius_all(roundi(10.0 * s))
			canvas.draw_style_box(pill_sb, rc)
			var pfs := roundi(13.0 * s * sc)
			var ptw := font.get_string_size(lbl, HORIZONTAL_ALIGNMENT_LEFT, -1, pfs).x
			canvas.draw_string(font, Vector2(rc.position.x + (rc.size.x - ptw) * 0.5, rc.position.y + rc.size.y * 0.5 + pfs * 0.36), lbl, HORIZONTAL_ALIGNMENT_LEFT, -1, pfs, Color(1.0, 1.0, 1.0, minf(1.0, a_m + 0.14)))
