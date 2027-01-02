class_name DressUpInput
extends RefCounted

## Handles touch, multi-touch pinch/scroll, virtual joystick, tap-to-walk, and rhythm input.

var _touch_rhythm_lanes := {} # touch_index -> lane_idx


func handle_input(game: DressUpMain, event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		var st := event as InputEventScreenTouch
		game.touch_ui_active = true
		game._emu_touch_until_ms = Time.get_ticks_msec() + 900
		if st.pressed:
			game._touch_pts[st.index] = st.position
			if game._touch_pts.size() == 2 and game.in_wardrobe:
				var vals := game._touch_pts.values()
				game._pinch_prev_dist = (vals[0] as Vector2).distance_to(vals[1] as Vector2)
				game._scroll_touch_idx = -1
				game._pending_touch_hit = {}
				game._orbit_touch_idx = -1
				return
			if game.ui != null:
				var hit := game.ui.hit_test(st.position)
				if game.in_wardrobe and not game.polaroid_modal and game.ui.wardrobe_panel_rect().has_point(st.position):
					game._scroll_touch_idx = st.index
					game._press_pos = st.position
					game._pending_touch_hit = hit
					game._scroll_touch_moved = false
					return
				if not hit.is_empty():
					game._haptic(8)
					if String(hit.get("action", "")) == "rhythm_lane":
						_touch_rhythm_lanes[st.index] = int(hit.get("idx", 0))
					game._handle_ui_action(hit)
					return
				var vp := game.ui.size if game.ui.size.x > 10.0 else game.get_viewport().get_visible_rect().size
				var r_off := (game.rhythm == null or not game.rhythm.active) and not game.polaroid_modal
				var in_joy_zone := not game.in_wardrobe and r_off and (game.ui.joystick_rect().has_point(st.position) or (st.position.x < vp.x * 0.40 and st.position.y > vp.y * 0.36))
				if in_joy_zone and game._joy_touch_idx < 0:
					game._joy_touch_idx = st.index
					game._joy_active = true
					var jc := game.ui.joystick_center()
					game.joy_anchor = jc if st.position.distance_to(jc) <= 64.0 else Vector2(clampf(st.position.x, 76.0, vp.x * 0.36), clampf(st.position.y, vp.y * 0.45, vp.y - 84.0))
					update_joy_from_pos(game, st.position)
					return
			if game.polaroid_modal or (game.rhythm != null and game.rhythm.active):
				return
			game._orbit_touch_idx = st.index
			game._press_pos = st.position
			game._drag_orbit = true
		else:
			if _touch_rhythm_lanes.has(st.index):
				if game.rhythm != null:
					game.rhythm.release_lane(int(_touch_rhythm_lanes[st.index]))
				_touch_rhythm_lanes.erase(st.index)
			game._touch_pts.erase(st.index)
			if game._touch_pts.size() < 2:
				game._pinch_prev_dist = -1.0
			if st.index == game._joy_touch_idx:
				game._joy_touch_idx = -1
				game._joy_active = false
				game.joy_vec = Vector2.ZERO
				game.joy_anchor = Vector2(-1.0, -1.0)
				if game.ui != null: game.ui.queue_redraw()
			elif st.index == game._scroll_touch_idx:
				if not game._scroll_touch_moved and not game._pending_touch_hit.is_empty():
					game._haptic(8)
					game._handle_ui_action(game._pending_touch_hit)
				game._scroll_touch_idx = -1
				game._pending_touch_hit = {}
				game._scroll_touch_moved = false
			elif st.index == game._orbit_touch_idx:
				if game._drag_orbit and game._press_pos.distance_to(st.position) < 14.0:
					if game.in_wardrobe: try_pet_avatar(game, st.position)
					elif not try_pet_avatar(game, st.position) and (game.rhythm == null or not game.rhythm.active): raycast_play_target(game, st.position)
				game._orbit_touch_idx = -1
				game._drag_orbit = false
		return

	if event is InputEventScreenDrag:
		var sd := event as InputEventScreenDrag
		game.touch_ui_active = true
		game._emu_touch_until_ms = Time.get_ticks_msec() + 900
		game._touch_pts[sd.index] = sd.position
		if game.in_wardrobe and game._touch_pts.size() >= 2:
			var vals := game._touch_pts.values()
			var cur_d := (vals[0] as Vector2).distance_to(vals[1] as Vector2)
			if game._pinch_prev_dist > 10.0:
				game.wardrobe_zoom = clampf(game.wardrobe_zoom - (cur_d - game._pinch_prev_dist) * 0.0028, 0.72, 1.38)
			game._pinch_prev_dist = cur_d
			return
		if game._joy_active and sd.index == game._joy_touch_idx:
			update_joy_from_pos(game, sd.position)
		elif sd.index == game._scroll_touch_idx and game.ui != null:
			if sd.position.distance_to(game._press_pos) >= 10.0 * game.ui.virtual_scale():
				game._scroll_touch_moved = true
				game._pending_touch_hit = {}
			if game._scroll_touch_moved:
				game.ui.scroll_panel(-sd.relative.y)
		elif game._drag_orbit and sd.index == game._orbit_touch_idx:
			if game.in_wardrobe:
				game.preview_yaw += sd.relative.x * 0.011
			else:
				game.cam_yaw = wrapf(game.cam_yaw - sd.relative.x * 0.0075, -PI, PI)
				game.cam_pitch = clampf(game.cam_pitch + sd.relative.y * 0.0055, -0.05, 0.72)
		return

	if event is InputEventPanGesture:
		if game.in_wardrobe and not game.polaroid_modal and game.ui != null and game.ui.wardrobe_panel_rect().has_point(event.position):
			game.ui.scroll_panel(event.delta.y * 18.0)
			return

	if event is InputEventMouseMotion:
		if event.device == -1 or Time.get_ticks_msec() < game._emu_touch_until_ms:
			return
		if game.ui != null:
			game.ui.update_hover(event.position)
		if game._joy_active and not game.in_wardrobe:
			update_joy_from_pos(game, event.position)
		elif game._drag_orbit:
			if game.in_wardrobe:
				game.preview_yaw += event.relative.x * 0.010
			else:
				game.cam_yaw = wrapf(game.cam_yaw - event.relative.x * 0.007, -PI, PI)
				game.cam_pitch = clampf(game.cam_pitch + event.relative.y * 0.005, -0.05, 0.72)
		return

	if event is InputEventMouseButton:
		if event.device == -1 or Time.get_ticks_msec() < game._emu_touch_until_ms:
			return
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			if not mb.pressed:
				if game.rhythm != null and game.rhythm.active:
					for li in 4:
						game.rhythm.release_lane(li)
				if game._joy_active:
					game._joy_active = false
					game.joy_vec = Vector2.ZERO
					game.joy_anchor = Vector2(-1.0, -1.0)
					if game.ui != null: game.ui.queue_redraw()
				elif game._drag_orbit and game._press_pos.distance_to(mb.position) < 10.0:
					if game.in_wardrobe:
						try_pet_avatar(game, mb.position)
					elif not try_pet_avatar(game, mb.position):
						raycast_play_target(game, mb.position)
				game._drag_orbit = false
				return
			if game.ui != null:
				var hit := game.ui.hit_test(mb.position)
				if not hit.is_empty():
					game._handle_ui_action(hit)
					return
				if game.polaroid_modal:
					return
				if game.in_wardrobe and game.ui.wardrobe_panel_rect().has_point(mb.position):
					return
				if not game.in_wardrobe and (game.rhythm == null or not game.rhythm.active) and game.ui.joystick_rect().has_point(mb.position):
					game._joy_active = true
					game.joy_anchor = game.ui.joystick_center()
					update_joy_from_pos(game, mb.position)
					return
			if game.polaroid_modal or (game.rhythm != null and game.rhythm.active):
				return
			game._press_pos = mb.position
			game._drag_orbit = true
			return
		elif mb.pressed and mb.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			if game.in_wardrobe and not game.polaroid_modal:
				if game.ui != null and game.ui.wardrobe_panel_rect().has_point(mb.position):
					game.ui.scroll_panel(-28.0 if mb.button_index == MOUSE_BUTTON_WHEEL_UP else 28.0)
				else:
					game.wardrobe_zoom = clampf(game.wardrobe_zoom + (-0.08 if mb.button_index == MOUSE_BUTTON_WHEEL_UP else 0.08), 0.72, 1.38)
			return

	if event is InputEventKey:
		var ek := event as InputEventKey
		var key := ek.physical_keycode if ek.physical_keycode else ek.keycode
		if not ek.pressed:
			game._keys.erase(key)
			if game.rhythm != null and game.rhythm.active:
				var rel_l := DressUpRhythm.key_to_lane(key)
				if rel_l >= 0:
					game.rhythm.release_lane(rel_l)
			return
		if ek.echo:
			return
		if not game.in_wardrobe and game.rhythm != null and game.rhythm.active:
			var r_lane := DressUpRhythm.key_to_lane(key)
			if r_lane >= 0:
				game.rhythm.hit_lane(r_lane, game.avatar, game.toys, game.world, game.audio, game.catalog, game.ui, game)
				return
			if key == KEY_SPACE and game.rhythm.fever >= 0.50:
				game.rhythm.trigger_showtime_action(game.avatar, game.toys, game.world, game.audio, game.catalog, game.ui, game)
				return
			if key == KEY_ESCAPE:
				game.set_dancing(false); return
		game._keys[key] = true
		if key == KEY_TAB or (key == KEY_C and not game.in_wardrobe):
			if game.in_wardrobe: game.exit_wardrobe_to_play()
			else: game.enter_wardrobe()
			return
		if game.in_wardrobe:
			if key == KEY_ENTER or key == KEY_KP_ENTER: game.exit_wardrobe_to_play()
			elif key == KEY_R: game.randomize_look()
			return
		if key == KEY_SPACE: game.trigger_jump()
		elif key == KEY_Q or key == KEY_F: game.trigger_twirl_action()
		elif key == KEY_M: game.set_dancing(not game.dancing)
		elif key == KEY_E and game.mode_ctrl != null: game.mode_ctrl.dispatch("pose")


func update_joy_from_pos(game: DressUpMain, pos: Vector2) -> void:
	if game.ui == null:
		return
	var base := game.joy_anchor if game.joy_anchor.x >= 0.0 else game.ui.joystick_center()
	var rad: float = maxf(38.0, game.ui.joystick_radius() * 0.72)
	var d := (pos - base) / rad
	game.joy_vec = d.normalized() if d.length() > 1.0 else d
	game._has_tap_target = false
	game.ui.queue_redraw()


func raycast_play_target(game: DressUpMain, screen_pos: Vector2) -> bool:
	if game.camera == null or game.world == null:
		return false
	var ray_o := game.camera.project_ray_origin(screen_pos)
	var ray_d := game.camera.project_ray_normal(screen_pos)
	var prev_p := ray_o
	for i in range(1, 88):
		var t := float(i) * 0.45
		var pt := ray_o + ray_d * t
		var fy := game.world.floor_height_at(Vector2(pt.x, pt.z), prev_p.y + 0.5)
		if pt.y <= fy + 0.08:
			var xz := Vector2(pt.x, pt.z)
			if xz.length() > DressUpWorld.PLAY_BOUNDS_R:
				xz = xz.normalized() * DressUpWorld.PLAY_BOUNDS_R
			game._tap_target_xz = xz
			game._has_tap_target = true
			game._tap_stall_t = 0.0
			game._tap_prev_dist = game.pos_xz.distance_to(xz)
			game.world.spawn_sparkles(Vector3(xz.x, fy + 0.15, xz.y), "ff8ec6", 10, 0.35)
			return true
		prev_p = pt
	return false


func try_pet_avatar(game: DressUpMain, screen_pos: Vector2) -> bool:
	if game.camera == null or game.avatar == null or game.camera.is_position_behind(game.avatar.position + Vector3.UP * 1.0):
		return false
	var head_sp := game.camera.unproject_position(game.avatar.position + Vector3.UP * 1.25)
	var body_sp := game.camera.unproject_position(game.avatar.position + Vector3.UP * 0.72)
	var hit_r := 92.0 if game.in_wardrobe else 68.0
	var pet_hit := false
	if game.toys != null and is_instance_valid(game.toys.pet_root) and not game.camera.is_position_behind(game.toys.pet_root.position + Vector3.UP * 0.3):
		pet_hit = screen_pos.distance_to(game.camera.unproject_position(game.toys.pet_root.position + Vector3.UP * 0.32)) <= 64.0
	if screen_pos.distance_to(head_sp) > hit_r and screen_pos.distance_to(body_sp) > hit_r and not pet_hit:
		return false
	if pet_hit and game.world != null and game.toys != null:
		game.toys.pet_taps += 1
		game.toys.trigger_pet_celebrate()
		game.world.spawn_sparkles(game.toys.pet_root.position + Vector3.UP * 0.45, "ff9ac6", 12, 0.45)
		if game.audio != null:
			var psfx := "du_pet_kitty" if game.toys.pet_type == 2 else ("du_pet_bunny" if game.toys.pet_type == 0 else "du_chime")
			game.audio.play(psfx)
		game._haptic(10)
		game.show_speech_bubble("🐾 小可爱转圈讨抱抱！💗", 2.0)
		if game.ui != null: game.ui.queue_redraw()
		return true
	game.avatar.trigger_giggle_pose()
	if game.world != null:
		game.world.spawn_sparkles(game.avatar.position + Vector3.UP * 1.15, "ff7eb8", 14, 0.65)
		game.world.spawn_sparkles(game.avatar.position + Vector3.UP * 1.35, "ffd86b", 10, 0.55)
		game.world.trigger_deer_reaction()
	if game.toys != null:
		game.toys.pet_taps += 1
		game.toys.trigger_pet_celebrate()
	if game.audio != null:
		game.audio.play("du_giggle")
	game._haptic(10)
	var lines := ["嘻嘻，好开心呀！💗", "要不要换件漂亮裙子呀？✨", "最喜欢和你一起玩啦！🌸", "看我的闪耀魔法！🌟"]
	game.show_speech_bubble(lines[game._rng.randi_range(0, lines.size() - 1)], 2.2)
	if game.ui != null:
		game.ui.queue_redraw()
	return true
