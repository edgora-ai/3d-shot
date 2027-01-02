class_name CSInput
extends RefCounted
## Layer 3 Counter-Strike 5v5 Dedicated Input Router.
## Keeps cs_defusal.gd lean (<1100 LOC) while cleanly handling mouse aim,
## 3-mode grenade throws, burst toggle, buy menu keys, tactical radio & bot takeover.


static func handle_input(cs: CSMatchState, event: InputEvent) -> bool:
	if not cs.active or not cs.game or cs.game.mode != cs.game.Mode.PLAY:
		return false
	if event is InputEventMouseMotion:
		if cs.buy_menu_open or cs.map_picker_open or not cs.player_alive:
			return true
		var mm := event as InputEventMouseMotion
		var md := mm.screen_relative if mm.screen_relative.length_squared() > 0.0 else mm.relative
		var z_mul: float = [1.0, 0.38 * cs.scope_sens_mul, 0.16 * cs.scope_sens_mul][clampi(cs.scoped_level, 0, 2)]
		var sens: float = float(cs.game.sensitivity)
		cs.player_yaw += -md.x * sens * z_mul
		cs.player_pitch = clampf(cs.player_pitch - md.y * sens * z_mul, -1.44, 1.44)
		if is_instance_valid(cs.fp_cam):
			cs.fp_cam.rotation = Vector3(clampf(cs.player_pitch + cs.recoil_vis.x + cs.recoil_climb.x, -1.46, 1.46), cs.player_yaw + cs.recoil_vis.y + cs.recoil_climb.y, cs.recoil_vis.z)
		if is_instance_valid(cs.viewmodel):
			cs.viewmodel.add_sway(md)
		return true
	if event is InputEventMouseButton:
		return _handle_mouse_button(cs, event as InputEventMouseButton)
	if event is InputEventKey:
		return _handle_key(cs, event as InputEventKey)
	return false


static func _handle_mouse_button(cs: CSMatchState, mb: InputEventMouseButton) -> bool:
	if cs.map_picker_open:
		if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			CSHudLayer.handle_map_picker_click(cs, mb.position)
		return true
	if cs.buy_menu_open:
		if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			CSHudLayer.handle_buy_click(cs, mb.position, cs.game.hud.size)
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_RIGHT and cs.has_method("refund_last_purchase"):
			cs.refund_last_purchase()
		return true
	if cs.rules.phase == CoreDefusalRules.Phase.MATCH_OVER:
		if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			CSHudLayer.handle_match_over_click(cs, mb.position)
		return true
	if not cs.player_alive:
		if mb.pressed and mb.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]:
			cs.cycle_spectate(1 if mb.button_index == MOUSE_BUTTON_LEFT else -1)
		return true
	if mb.button_index == MOUSE_BUTTON_LEFT:
		if mb.pressed:
			if cs.active_slot in [4, 5, 6, 7] and cs.rules.phase not in [CoreDefusalRules.Phase.FREEZE_BUY, CoreDefusalRules.Phase.HALFTIME, CoreDefusalRules.Phase.MATCH_OVER]:
				cs._nade_primed = true
				cs._nade_throw_mode = 1 if Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT) else 0
				if is_instance_valid(cs.viewmodel): cs.viewmodel.set_nade_primed(true)
				if cs.game and cs.game.sound: cs.game.sound.play("click", -13.0, 1.55)
				CSCombat.alert_bots_to_sound(cs, cs.player_local_xz, 10.0, cs.rules.player_team)
			else:
				cs._try_primary_action(true)
		else:
			cs.trigger_released = true
			if cs._nade_primed and cs.active_slot in [4, 5, 6, 7]:
				var tm := 1 if Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT) else cs._nade_throw_mode
				cs._nade_primed = false; cs._nade_throw_mode = 0
				if is_instance_valid(cs.viewmodel): cs.viewmodel.set_nade_primed(false)
				cs._throw_utility(cs.active_weapon_id, tm)
			if cs.active_slot == 8:
				cs._action_hold = false
	elif mb.button_index == MOUSE_BUTTON_RIGHT:
		if mb.pressed:
			if cs.active_slot == 3 and cs.fire_cd <= 0.0 and cs.rules.phase not in [CoreDefusalRules.Phase.FREEZE_BUY, CoreDefusalRules.Phase.HALFTIME, CoreDefusalRules.Phase.MATCH_OVER]:
				CSCombat.melee_slash(cs, cs.weapon_cfg("knife"), true)
			elif cs.active_slot in [4, 5, 6, 7] and cs.rules.phase not in [CoreDefusalRules.Phase.FREEZE_BUY, CoreDefusalRules.Phase.HALFTIME, CoreDefusalRules.Phase.MATCH_OVER]:
				cs._nade_primed = true
				cs._nade_throw_mode = 1 if Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) else 2
				if is_instance_valid(cs.viewmodel): cs.viewmodel.set_nade_primed(true)
				if cs.game and cs.game.sound: cs.game.sound.play("click", -13.0, 1.45)
				CSCombat.alert_bots_to_sound(cs, cs.player_local_xz, 10.0, cs.rules.player_team)
			elif bool(cs.weapon_cfg(cs.active_weapon_id).get("scoped", false)):
				cs.toggle_scope()
			elif bool(cs.weapon_cfg(cs.active_weapon_id).get("burst", false)) and cs.active_slot in [1, 2]:
				cs._burst_modes[cs.active_weapon_id] = not bool(cs._burst_modes.get(cs.active_weapon_id, false))
				if cs.game and cs.game.sound: cs.game.sound.play("cs_burst_toggle", -11.0, 1.15 if cs._burst_modes[cs.active_weapon_id] else 0.90)
				var burst_tip := "点「切换」随时切换射击模式" if (cs.game and cs.game.is_mobile_ui()) else "右键随时切换射击模式"
				cs._show_banner("%s · %s" % [String(cs.weapon_cfg(cs.active_weapon_id).get("name", cs.active_weapon_id)), "三连发模式" if cs._burst_modes[cs.active_weapon_id] else "标准模式"], burst_tip, Color("5ef6ff"), 1.2)
		else:
			if cs._nade_primed and cs.active_slot in [4, 5, 6, 7]:
				var tm := 1 if Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) else cs._nade_throw_mode
				cs._nade_primed = false; cs._nade_throw_mode = 0
				if is_instance_valid(cs.viewmodel): cs.viewmodel.set_nade_primed(false)
				cs._throw_utility(cs.active_weapon_id, tm)
	elif mb.pressed and mb.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		cs._cycle_wheel_slot(-1 if mb.button_index == MOUSE_BUTTON_WHEEL_UP else 1)
	return true


static func _handle_key(cs: CSMatchState, ek: InputEventKey) -> bool:
	var key: Key = ek.physical_keycode if ek.physical_keycode else ek.keycode
	if key == KEY_TAB:
		cs.scoreboard_open = ek.pressed
		cs.mark_hud_dirty()
		return true
	if ek.pressed and not ek.echo:
		if key == KEY_ESCAPE:
			if cs.map_picker_open:
				cs._set_map_picker(false)
			elif cs.buy_menu_open:
				cs._set_buy_menu(false)
			elif cs.rules.phase == CoreDefusalRules.Phase.MATCH_OVER:
				cs.leave()
			else:
				cs._action_hold = false
				cs._ads_held = false
				cs.game.pause_game(true)
			return true
		if key == KEY_F6:
			var net_m: Variant = cs.get_lan_net(false) if cs.has_method("get_lan_net") else null
			if net_m != null and bool(net_m.is_active()) and not bool(net_m.is_host):
				cs._show_banner("房主控制地图", "仅局域网房主可切换地图", Color("ffaa42"), 1.6)
				return true
			cs._set_map_picker(not cs.map_picker_open)
			return true
		if cs.map_picker_open:
			if key in [KEY_1, KEY_2, KEY_3, KEY_4]:
				cs.request_map_switch(String(CSClassicMaps.MAPS[key - KEY_1].id))
			return true
		if cs.rules.phase == CoreDefusalRules.Phase.MATCH_OVER:
			if key in [KEY_ENTER, KEY_KP_ENTER]:
				cs.start(cs.game, cs.rules.player_team, -1, cs.current_map_id)
			return true
		if key == KEY_SPACE and cs.rules.phase == CoreDefusalRules.Phase.FREEZE_BUY and not cs.buy_menu_open:
			var net_sp: Variant = cs.get_lan_net(false) if cs.has_method("get_lan_net") else null
			if net_sp != null and bool(net_sp.is_active()) and not bool(net_sp.is_host):
				return true
			cs.rules.skip_freeze()
			cs._show_banner("战斗开始 · LIVE!", "保护或攻占 A / B 包点", Color("5ef6ff"), 1.6)
			return true
		if key == KEY_B:
			var can_b := cs.rules.can_buy() or cs.match_format == 2
			if cs.buy_menu_open:
				cs._set_buy_menu(false)
			elif cs.player_alive and can_b and cs._in_buy_zone():
				cs._set_buy_menu(true)
			elif cs.player_alive and can_b:
				cs._show_banner("请返回出生点购买区", "出生点 14m 内可开启军械库", Color("ff8c6a"), 1.5)
			return true
		if key == KEY_F3 and cs.player_alive and (cs.rules.can_buy() or cs.match_format == 2):
			cs.rebuy_previous()
			return true
		if key == KEY_F4 and cs.player_alive and (cs.rules.can_buy() or cs.match_format == 2):
			cs.quick_buy_full()
			return true
		if cs.buy_menu_open:
			var is_ct_b := cs.rules.player_team == CoreDefusalRules.Team.CT
			var map_k := {
				KEY_1: "usp" if is_ct_b else "glock",
				KEY_2: "deagle",
				KEY_3: "mp9",
				KEY_4: "famas" if is_ct_b else "galil",
				KEY_5: "m4a1" if is_ct_b else "ak47",
				KEY_6: "awp",
				KEY_F1: "kevlar",
				KEY_7: "kevlar_helmet",
				KEY_8: "smoke",
				KEY_9: "flash",
				KEY_0: "he",
				KEY_M: "incendiary" if is_ct_b else "molotov",
				KEY_MINUS: "incendiary" if is_ct_b else "molotov",
				KEY_F2: "defuse_kit",
				KEY_EQUAL: "defuse_kit",
			}
			if key == KEY_BACKSPACE:
				cs.refund_last_purchase()
			elif map_k.has(key):
				cs.buy(String(map_k[key]))
			return true
		if not cs.player_alive:
			var net_d: Variant = cs.get_lan_net(false) if cs.has_method("get_lan_net") else null
			var lan_on_d: bool = net_d != null and bool(net_d.is_active())
			if key == KEY_F and not lan_on_d: cs._fast_forward_round()
			elif key == KEY_SPACE: cs.cycle_spectate(1)
			elif key == KEY_E and not lan_on_d: cs.try_takeover_bot()
			return true
		if cs.rules.phase == CoreDefusalRules.Phase.HALFTIME:
			return true
		if key == KEY_CTRL and cs.crouch_toggle:
			cs._crouch_toggled = not cs._crouch_toggled
			return true
		if key == KEY_Z:
			cs.issue_radio("FOLLOW"); return true
		if key == KEY_X:
			cs.issue_radio("GOTO_A"); return true
		if key == KEY_C:
			cs.issue_radio("GOTO_B"); return true
		if key == KEY_V:
			cs.issue_radio("HOLD"); return true
		if key == KEY_Q:
			var q_tgt := cs._prev_slot if cs._prev_slot != cs.active_slot else (1 if cs.active_slot != 1 else 2)
			if q_tgt == 1 and String(cs.player_wallet.get("primary", "")).is_empty():
				q_tgt = 2 if not String(cs.player_wallet.get("secondary", "")).is_empty() else 3
			elif q_tgt == 2 and String(cs.player_wallet.get("secondary", "")).is_empty():
				q_tgt = 1 if not String(cs.player_wallet.get("primary", "")).is_empty() else 3
			cs.select_slot(q_tgt)
			return true
		if key == KEY_R:
			cs._start_reload()
			return true
		if key == KEY_SPACE:
			cs._jump_buf_t = 0.12
		if key in [KEY_1, KEY_2, KEY_3, KEY_4, KEY_5, KEY_6, KEY_7, KEY_8]:
			cs.select_slot(key - KEY_0)
			return true
		if key == KEY_G:
			CSDrops.drop_player_active(cs)
			return true
		if key == KEY_F and cs.reload_t <= 0.0 and cs.scoped_level <= 0 and not cs._player_planting and not cs._player_defusing:
			if is_instance_valid(cs.viewmodel):
				cs.viewmodel.trigger_inspect()
				if cs.game and cs.game.sound:
					cs.game.sound.play("cs_inspect_foley", -13.5, randf_range(0.96, 1.05))
			return true
		if key == KEY_E:
			cs._action_hold = true
			var p_site_e := CSMapBuilder.site_at(cs.player_local_xz, cs.map_data, cs.player_y)
			var can_plant_e := (cs.rules.player_team == CoreDefusalRules.Team.T) and cs.player_has_c4 and cs.rules.is_live_combat() and not p_site_e.is_empty()
			var can_def_e := (cs.rules.player_team == CoreDefusalRules.Team.CT) and cs.rules.bomb_planted and cs._has_defuse_los()
			if not can_plant_e and not can_def_e:
				CSDrops.try_player_e_pickup(cs)
			return true
	elif not ek.pressed:
		if key == KEY_E:
			cs._action_hold = false
			return true
	if key in [KEY_W, KEY_A, KEY_S, KEY_D, KEY_SPACE, KEY_SHIFT, KEY_CTRL]:
		if ek.pressed: cs.game.keys[key] = true
		else: cs.game.keys.erase(key)
		return true
	return false
