class_name SkywakeInputRouter
extends RefCounted
## Layer 3 Game Content Module (games/skywake/input_router.gd)
## Extracted from game.gd (Strangler Decomposition): owns global input dispatch,
## party/lobby screens, pause menu click handling, and mode confirmation routing.

const Island = preload("res://island.gd")
const Arena = preload("res://arena.gd")
const HUD = preload("res://hud.gd")
const Party = preload("res://party.gd")
const Pilot = preload("res://pilot.gd")
const Motor = preload("res://locomotion.gd")
const Avatar = preload("res://avatar.gd")
const Encounters = preload("res://encounters.gd")


static func party_input(g: Node, event: InputEvent) -> void:
	var key := KEY_NONE
	if event is InputEventKey and not event.echo and event.pressed:
		if event.ctrl_pressed or event.meta_pressed or event.alt_pressed: return
		key = event.keycode if event.keycode else event.physical_keycode
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		for index in HUD.PARTY_KEYS.size():
			if g.hud.party_rect(index).has_point(event.position): key = HUD.PARTY_KEYS[index]
	if key == KEY_ESCAPE:
		g.party.stop()
		g.switch(g.before_lobby)
	elif g.party.peer:
		if g.party.hosting and key in [KEY_ENTER, KEY_KP_ENTER]: g.party.begin()
		else: return
	elif key == KEY_F5:
		g.party.kind = (g.party.kind + 1) % Party.RULES.size()
		g.party.message = ""
	elif key in [KEY_F2, KEY_F3] and g.party.kind != Party.Field.Kind.WORLD:
		g.change_bots(key == KEY_F3)
		g.party.original_size = g.arena.team_size
		g.party.original_level = g.arena.difficulty
	elif key == KEY_H: g.party.host()
	elif key in [KEY_ENTER, KEY_KP_ENTER, KEY_F6]: g.party.join(g.hud.address.text, key == KEY_F6)
	else: return
	g.get_viewport().set_input_as_handled()


static func lobby_input(g: Node, event: InputEvent) -> void:
	var key := KEY_NONE
	if event is InputEventKey and not event.echo:
		key = event.keycode if event.keycode else event.physical_keycode
		if not event.pressed: return
		if event.ctrl_pressed or event.meta_pressed or event.alt_pressed: return
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if g.hud.lobby_button(2).has_point(event.position): key = KEY_ESCAPE
		elif g.hud.lobby_button(0).has_point(event.position): key = KEY_H
		elif g.hud.lobby_button(1).has_point(event.position): key = KEY_ENTER
		elif g.hud.lobby_button(3).has_point(event.position): key = KEY_A
		elif g.hud.lobby_button(4).has_point(event.position): key = KEY_F2
		elif g.hud.lobby_button(5).has_point(event.position) and g.duo.hosting: key = KEY_F4
	if key == KEY_ESCAPE:
		g.duo.stop()
		g.switch(g.before_lobby)
	elif key == KEY_A: g.duo.start_bot()
	elif key == KEY_F2 and (not g.duo.peer or g.duo.hosting): g.change_bots(false)
	elif key == KEY_F4: g.duo.toggle_backup()
	elif key == KEY_H: g.duo.connect_room(true)
	elif key in [KEY_ENTER, KEY_KP_ENTER]: g.duo.connect_room(false, g.hud.address.text)
	else: return
	g.get_viewport().set_input_as_handled()


static func handle_input(g: Node, event: InputEvent) -> void:
	if not g.is_node_ready(): return
	if g.cs_mode and g.cs_mode.active and g.mode == g.Mode.PLAY:
		if g.cs_mode.handle_input(event):
			return
		# Hard input sandbox in CS 5v5: allow ONLY global window/audio/quality hotkeys; NEVER leak open-world/arena/garage/photo keys!
		if event is InputEventKey:
			var ck: Key = event.physical_keycode if event.physical_keycode else event.keycode
			if ck not in [KEY_F11, KEY_N, KEY_K, KEY_L, KEY_EQUAL, KEY_MINUS]:
				return
		else:
			return
	if event is InputEventKey and not event.pressed:
		var released: Key = event.physical_keycode if event.physical_keycode else event.keycode
		if released == KEY_SPACE: g.space_held = false
		if released == KEY_G and g.royale != null and g.royale.active and g.royale.cook_active:
			g.royale.release_cook_throw()
		g.keys.erase(released)
		return
	if g.party.dedicated or g.party.closing > 0.0 or g.duo.closing > 0.0: return
	if g.duo.reconnecting > 0.0 or g.party.reconnecting > 0.0:
		if event is InputEventKey and event.pressed and KEY_TAB in [event.keycode, event.physical_keycode]:
			if g.party.active: g.party.leave()
			else: g.leave_battle()
		return
	if g.mode == g.Mode.PARTY:
		party_input(g, event)
		return
	if g.mode == g.Mode.STUDIO:
		g.studio_input(event)
		return
	if g.mode == g.Mode.GARAGE:
		g.garage_input(event)
		return
	if g.mode == g.Mode.LOBBY:
		lobby_input(g, event)
		return
	var respawning: bool = g.party.active and g.party.field != null and g.party.field.local != null and g.party.field.local.hp <= 0.0
	if event is InputEventMouseMotion and g.mode == g.Mode.MAP:
		if g.hud and g.hud.map_drag:
			g.hud.drag_map(event.position)
			g.hud.queue_redraw()
		elif g.hud:
			g.hud.queue_redraw()
		return
	if event is InputEventMouseMotion and g.mode == g.Mode.PLAY:
		if g.royale != null and g.royale.active and g.royale.inventory_open:
			return
		if g.wheel_open:
			var woff: Vector2 = g.get_viewport().get_mouse_position() - g.get_viewport().get_visible_rect().size * 0.5
			var prev_hover: int = g.wheel_hover
			if woff.length() > 16.0:
				var ang := fposmod(atan2(woff.y, woff.x) + PI * 0.5 + PI / 8.0, TAU)
				g.wheel_hover = clampi(int(floorf(ang / (TAU / 8.0))), 0, 7)
			if g.wheel_hover != prev_hover:
				g.hud.queue_redraw()
			return
		if Engine.get_physics_frames() < g.look_ready_tick: return
		var look_delta: Vector2 = event.screen_relative * g.sensitivity * (0.61 if g.aim else 1.0)
		if look_delta.is_zero_approx(): return
		if g.photo_mode:
			g.photo_yaw = wrapf(g.photo_yaw - look_delta.x, -PI, PI)
			g.photo_pitch = clampf(g.photo_pitch - look_delta.y, -1.35, 1.35)
			return
		g.yaw = wrapf(g.yaw - look_delta.x, -PI, PI)
		g.pitch = clampf(g.pitch - look_delta.y, -1.16, 0.71)
		g.look_tick = Engine.get_physics_frames()
		g.mouse_idle = 0.0
		if not g.hide_ui: g.hud.markers.queue_redraw()
	elif event is InputEventMouseButton:
		_handle_mouse_button(g, event, respawning)
	elif event is InputEventKey and not event.echo:
		_handle_key_pressed(g, event, respawning)


static func _handle_mouse_button(g: Node, event: InputEventMouseButton, respawning: bool) -> void:
	if g.mode == g.Mode.MAP:
		if event.pressed and event.button_index == MOUSE_BUTTON_WHEEL_UP:
			g.hud.zoom_map(1.28, event.position)
		elif event.pressed and event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			g.hud.zoom_map(1.0 / 1.28, event.position)
		elif event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed:
				if g.hud.map_zoom <= 1.01:
					g.hud.pick(event.position)
				else:
					g.hud.begin_map_drag(event.position)
			elif g.hud.map_drag:
				var was_drag: bool = g.hud.end_map_drag(event.position)
				if not was_drag: g.hud.pick(event.position)
		elif event.button_index == MOUSE_BUTTON_MIDDLE:
			if event.pressed: g.hud.begin_map_drag(event.position)
			else: g.hud.end_map_drag(event.position)
		elif event.pressed and event.button_index == MOUSE_BUTTON_RIGHT:
			g.pin = Vector2.INF
			g.hud.reset_map_view()
		g.hud.queue_redraw()
		return
	if g.mode != g.Mode.PLAY:
		if event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			if g.mode == g.Mode.PAUSE:
				if pause_click(g, event.position): return
			if g.mode == g.Mode.TITLE:
				if g.hud.start_rect().has_point(event.position):
					confirm(g)
					return
				if g.hud.royale_rect().has_point(event.position):
					g.royale.start(g)
					return
				for ci_m in CSClassicMaps.MAPS.size():
					if g.hud.cs_map_chip_rect(ci_m).has_point(event.position):
						if g.cs_mode:
							g.cs_mode.selected_map_id = String(CSClassicMaps.MAPS[ci_m].id)
							g.sound.play("click", -14.0, 1.18)
							g.hud.queue_redraw()
						return
				if g.hud.cs_team_chip_rect().has_point(event.position):
					if g.cs_mode:
						g.cs_mode.selected_start_team = CoreDefusalRules.Team.T if g.cs_mode.selected_start_team == CoreDefusalRules.Team.CT else CoreDefusalRules.Team.CT
						g.sound.play("click", -14.0, 1.22)
						g.hud.queue_redraw()
					return
				if g.hud.cs_diff_chip_rect().has_point(event.position):
					if g.cs_mode:
						g.cs_mode.bot_difficulty = (g.cs_mode.bot_difficulty + 1) % 4
						g.sound.play("click", -14.0, 1.15)
						g.hud.queue_redraw()
					return
				if g.hud.cs_fmt_chip_rect().has_point(event.position):
					if g.cs_mode:
						g.cs_mode.match_format = (g.cs_mode.match_format + 1) % 3
						g.sound.play("click", -14.0, 1.18)
						g.hud.queue_redraw()
					return
				if g.hud.cs_rect().has_point(event.position):
					g.cs_mode.start(g)
					return
				if g.hud.map_selector_rect().has_point(event.position):
					g.change_map(g.world.map_id + 1)
					return
				if g.hud.online_rect().has_point(event.position):
					g.open_lobby(true)
					return
				if g.hud.studio_rect().has_point(event.position):
					g.open_studio()
					return
				if g.hud.duo_rect().has_point(event.position):
					g.open_lobby()
					return
				if g.hud.runner_rect().has_point(event.position):
					g.change_runner()
					return
				for index in 2:
					if g.hud.bot_rect(index).has_point(event.position):
						g.change_bots(index == 1)
						return
				for i in Arena.KEYS.size():
					if g.hud.battle_rect(i).has_point(event.position):
						g.battle(i)
						return
				# Never dump Title background misclicks into Open World!
				return
			confirm(g)
		return
	if respawning: return
	if g.photo_mode:
		if event.pressed and event.button_index == MOUSE_BUTTON_WHEEL_UP:
			g.photo_fov = maxf(24.0, g.photo_fov - 4.0)
		elif event.pressed and event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			g.photo_fov = minf(85.0, g.photo_fov + 4.0)
		return
	if event.button_index == MOUSE_BUTTON_MIDDLE and not g.driving and not g.boating and not g.photo_mode:
		if event.pressed: g.open_weapon_wheel(true)
		else: g.close_weapon_wheel(true)
		return
	if g.wheel_open and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		g.close_weapon_wheel(true)
		return
	if g.royale != null and g.royale.active and g.royale.inventory_open:
		if event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			RoyaleInventoryHUD.handle_click(g, event.position)
		return
	if event.button_index == MOUSE_BUTTON_LEFT:
		if g.driving:
			if not event.pressed: g.fire = false
			if g.aim and not g.racing and not g.car.aero_mode and not g.arena.visible and not g.party.active:
				g.fire = event.pressed
				if event.pressed and g.driveby_cd <= 0.0:
					g._fire_driveby()
				return
			if event.pressed and g.horn_cd <= 0.0:
				g.horn_cd = 0.48
				if g.car.chassis_kind == "police":
					var pol_on: bool = g.car.toggle_siren()
					g.sound.play("buzz" if pol_on else "click", -10.0, 1.38 if pol_on else 0.9)
					g.notify("警用截击车 · 警笛已开启 (前方车流避让)" if pol_on else "警用截击车 · 警笛已关闭", 2.0)
				else:
					g.sound.play("horn", -9.0)
				g.fx.pulse(g.car.position - g.car.basis.z * 2.1 + Vector3.UP * 0.75, "ff4a58" if g.car.chassis_kind == "police" else "ffdc86", 2.8, -g.car.basis.z)
				if g.world.life and not g.arena.visible:
					g.world.life.disturb(g.car.position, 44.0 if g.car.chassis_kind == "police" else 38.0, "horn", g.fx, g.sound)
				if g.events: g.events.accept_street_race()
			return
		if not g.driving and not g.boating and not g.climbing and event.pressed and g.chemistry and g.chemistry.grabbed_idx >= 0:
			g.chemistry.throw_grabbed(-g.camera.global_basis.z)
			return
		var high_drop_plunge: bool = not g.grounded and not g.swimming and not g.gliding and not g.climbing and not g.aerial_focus and g.keys.has(KEY_SHIFT) and g.hero.selected in [0, 2] and g.altitude > g.world.footing(g.pos, g.BODY_RADIUS) + 3.2 and g.vertical < 2.5
		if (g.gliding or high_drop_plunge) and not g.aerial_focus and event.pressed and not g.driving and not g.boating and not g.swimming and not g.party.active and not (g.royale and g.royale.active):
			g.start_plunge(true)
			return
		if not g.can_combat_action() or g.in_safe_interior():
			if not event.pressed:
				g.fire = false
				if g.royale != null and g.royale.active: g.royale.on_fire_input(false)
			return
		if g.royale != null and g.royale.active:
			g.royale.on_fire_input(event.pressed)
			return
		g.fire = event.pressed
		if g.party.active: g.party.edges |= Pilot.PRESS if g.fire else Pilot.RELEASE
		if g.fire: g.duel.pressed = true
		else: g.duel.released = true
	if event.button_index == MOUSE_BUTTON_RIGHT:
		if g.royale != null and g.royale.active and not g.driving and not g.boating:
			if event.pressed and g.royale.inv.active_slot == 5 and not g.royale.planted_c4s.is_empty():
				g.royale.detonate_c4()
				return
			g.aim = event.pressed and not g.royale.dropping and (g.royale.inv.active_slot in [1, 2, 3])
			return
		if event.pressed and g.can_combat_action() and not g.in_safe_interior() and g.hero.selected in [0, 2] and g.duel:
			g.duel.trigger_parry()
		if event.pressed and g.driving and not g.racing and not g.car.aero_mode and not (g.hero.selected in [1, 3, 4, 5]):
			g.hero.equip(3)
			g.hero.set_tier2(g.royale.has_tier2(3) if (g.royale and g.royale.active) else g.progress.has_weapon_tier2(3))
			g.notify("已切至脉冲连铳进行车载射击", 1.6)
		var can_drive_aim: bool = g.driving and not g.racing and not g.car.aero_mode and (g.hero.selected in [1, 3, 4, 5])
		var can_foot_aim: bool = g.can_combat_action() and not (g.hero.selected in [0, 2]) and not g.in_safe_interior(true)
		g.aim = event.pressed and (can_drive_aim or can_foot_aim)
	if event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_DOWN, MOUSE_BUTTON_WHEEL_UP]:
		if g.royale != null and g.royale.active and not g.royale.dropping:
			var step_d := 1 if event.button_index == MOUSE_BUTTON_WHEEL_DOWN else -1
			var cur_s: int = g.royale.inv.active_slot
			for off in range(1, 6):
				var nxt_s := posmod(cur_s - 1 + off * step_d, 5) + 1
				if g.royale.equip_br_slot(nxt_s): break
			return
		g.equip(posmod(g.hero.selected + (1 if event.button_index == MOUSE_BUTTON_WHEEL_DOWN else -1), Avatar.NAMES.size()))


static func _handle_key_pressed(g: Node, event: InputEventKey, respawning: bool) -> void:
	var key: Key = event.physical_keycode if event.physical_keycode else event.keycode
	if key == KEY_SPACE and g.mode == g.Mode.PLAY and not g.photo_mode and not respawning: g.space_held = true
	if g.mode == g.Mode.TITLE and key == KEY_P:
		g.change_runner()
		return
	if g.mode == g.Mode.TITLE and key == KEY_T:
		g.change_map(g.world.map_id + 1)
		return
	if g.mode == g.Mode.TITLE and key == KEY_R:
		g.royale.start(g)
		return
	if g.mode == g.Mode.TITLE and key == KEY_V:
		g.cs_mode.start(g)
		return
	if g.mode == g.Mode.TITLE and key == KEY_F6:
		if g.cs_mode:
			g.cs_mode.selected_map_id = CSClassicMaps.next_map_id(g.cs_mode.selected_map_id, 1)
			g.sound.play("click", -14.0, 1.18)
			g.hud.queue_redraw()
		return
	if g.mode == g.Mode.TITLE and key == KEY_F7:
		if g.cs_mode:
			g.cs_mode.selected_start_team = CoreDefusalRules.Team.T if g.cs_mode.selected_start_team == CoreDefusalRules.Team.CT else CoreDefusalRules.Team.CT
			g.sound.play("click", -14.0, 1.22)
			g.hud.queue_redraw()
		return
	if g.mode == g.Mode.TITLE and key == KEY_Y:
		g.open_studio()
		return
	if key in [KEY_O, KEY_I] and not g.party.active and not g.arena.visible and not (g.royale and g.royale.active) and not (g.cs_mode and g.cs_mode.active) and g.mode in [g.Mode.TITLE, g.Mode.PLAY]:
		g.open_lobby(key == KEY_I)
		return
	if key in [KEY_F2, KEY_F3] and not g.arena.visible and not g.party.active and not (g.royale and g.royale.active) and not (g.cs_mode and g.cs_mode.active) and g.mode in [g.Mode.TITLE, g.Mode.PLAY]:
		g.change_bots(key == KEY_F3)
		return
	if key == KEY_F11:
		var full := DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED if full else DisplayServer.WINDOW_MODE_FULLSCREEN)
		return
	if key == KEY_N:
		g.sound.muted = not g.sound.muted
		g.sound.silence()
		g.notify("声音已关闭" if g.sound.muted else "声音已开启")
		g.remember("muted", g.sound.muted)
		return
	if key == KEY_K:
		g.reduced_motion = not g.reduced_motion
		g.shake = 0.0
		if g.reduced_motion: g.fx.clear_wake()
		g.notify("镜头动效  ·  " + ("减弱" if g.reduced_motion else "标准"), 1.8)
		g.remember("reduced_motion", g.reduced_motion)
		return
	if key in [KEY_EQUAL, KEY_MINUS]:
		g.sensitivity = clampf(g.sensitivity + (0.00025 if key == KEY_EQUAL else -0.00025), 0.001, 0.006)
		g.notify("视角灵敏度  %d" % roundi(g.sensitivity * 4000.0))
		g.remember("sensitivity", roundi(g.sensitivity * 4000.0))
		return
	if key == KEY_L:
		g.set_quality(not g.performance_mode)
		g.notify("流畅模式" if g.performance_mode else "清晰模式", 1.8)
		g.remember("performance", g.performance_mode)
		return
	if g.party.active:
		if key == KEY_TAB or (key == KEY_ESCAPE and g.mode in [g.Mode.WIN, g.Mode.DOWN]):
			g.party.leave()
			return
		if respawning and g.mode == g.Mode.PLAY and key not in [KEY_ESCAPE, KEY_F1, KEY_M, KEY_H]: return
		if g.mode == g.Mode.PLAY:
			if key == KEY_SPACE: g.party.edges |= Pilot.JUMP
			if key == KEY_Q:
				g.party.edges |= Pilot.DASH
				g.party.dash_input = g.dash_direction()
			if key == KEY_F: g.party.edges |= Pilot.WIND
			if key == KEY_E and g.party.field.roaming: g.party.command(-1)
			if key in Encounters.ORDER_KEYS and not g.party.field.roaming: g.party.command(Encounters.ORDER_KEYS.find(key))
		if key in [KEY_Q, KEY_F, KEY_E, KEY_R, KEY_V, KEY_C, KEY_T, KEY_U] or key in Arena.KEYS: return
		if key == KEY_M and not g.party.field.roaming: return
	elif g.royale and g.royale.active:
		# Tab opens/toggles Tactical Map (never accidental quit!); Esc pauses or exits from WIN/DOWN!
		if key == KEY_TAB:
			if g.mode == g.Mode.PLAY: g.switch(g.Mode.MAP)
			elif g.mode == g.Mode.MAP: g.switch(g.Mode.PLAY)
			return
		if g.mode in [g.Mode.DOWN, g.Mode.WIN] and key == KEY_ESCAPE:
			g.royale.leave()
			return
		if key == KEY_J: return
	elif g.arena.visible:
		if key == KEY_F4 and g.duo.hosting and g.mode in [g.Mode.PLAY, g.Mode.PAUSE]:
			g.duo.toggle_backup()
			return
		if key == KEY_TAB or (g.mode in [g.Mode.DOWN, g.Mode.WIN] and key == KEY_ESCAPE):
			if g.duo.active: g.duo.leave()
			else: g.leave_battle()
			return
		if g.mode == g.Mode.PLAY and g.arena.match_id == Arena.Match.TEAM and key in Encounters.ORDER_KEYS:
			g.duel.command(Encounters.ORDER_KEYS.find(key))
			return
		if key in [KEY_M, KEY_E, KEY_R, KEY_V, KEY_C, KEY_T, KEY_U]: return
	elif g.mode == g.Mode.PLAY and not g.photo_mode and key == KEY_G and g.can_combat_action() and g.chemistry != null and (g.chemistry.grabbed_idx >= 0 or g.chemistry.find_grabbable(g.camera.global_position, -g.camera.global_basis.z, 18.0) >= 0):
		g.chemistry.toggle_grab(g.camera.global_position, -g.camera.global_basis.z)
		return
	elif not g.photo_mode and not g.wheel_open and not g.npc_menu.active and not g.boating and not g.climbing and not g.riding and not g.racing and not g.shield_surfing and not g.in_safe_interior() and not (g.cs_mode and g.cs_mode.active) and (g.missions == null or String(g.missions.active_job).is_empty()) and (g.wanted == null or g.wanted.stars == 0) and g.mode in [g.Mode.TITLE, g.Mode.PLAY] and key in Arena.KEYS:
		g.battle(Arena.KEYS.find(key))
		return
	if g.mode == g.Mode.TITLE and key in [KEY_W, KEY_A, KEY_S, KEY_D]: g.start()
	if g.mode != g.Mode.PLAY:
		if key in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE]: confirm(g)
		elif key == KEY_ESCAPE and g.mode == g.Mode.TITLE: g.get_tree().quit()
		elif key in [KEY_ESCAPE, KEY_M, KEY_F1] and g.mode in [g.Mode.MAP, g.Mode.PAUSE]: g.pause_game(false)
		elif g.mode == g.Mode.MAP and key == KEY_HOME and not (g.royale and g.royale.active): g.travel(-1)
		elif g.mode == g.Mode.PAUSE and key == KEY_X:
			g.get_tree().quit()
		elif g.mode == g.Mode.PAUSE and key in [KEY_1, KEY_2, KEY_3]:
			g.pause_tab = key - KEY_1
			g.sound.play("click", -14.0, 1.1)
			g.hud.queue_redraw()
		return
	if g.photo_mode:
		if key in [KEY_W, KEY_A, KEY_S, KEY_D, KEY_Q, KEY_E, KEY_SHIFT]:
			g.keys[key] = true
			return
		match key:
			KEY_P, KEY_ESCAPE: g.toggle_photo_mode()
			KEY_H: g.photo_ui = not g.photo_ui
			KEY_F:
				g.photo_filter = (g.photo_filter + 1) % g.PHOTO_FILTERS.size()
				g._apply_photo_filter()
				g.sound.play("orb", -15.0, 1.2)
			KEY_T:
				g.world.set_hour(g.world.hour + 3.0)
				g.sound.play("orb", -16.0, 1.05)
			KEY_F5:
				var nw: int = (g.world.weather + 1) % Island.WEATHER_NAMES.size()
				g.world.set_weather(nw)
				g.sound.play("orb", -15.0, 1.1)
			KEY_SPACE: g.capture_photo()
		return
	if g.npc_menu.active and key in [KEY_1, KEY_2, KEY_3]:
		g._pick_npc_option(key - KEY_1)
		return
	if g.missions and g.missions.phone_open and key in [KEY_1, KEY_2, KEY_3]:
		g.missions.start_job(key - KEY_1)
		g.hud.queue_redraw()
		return
	if g.wheel_open:
		if key == KEY_ESCAPE: g.close_weapon_wheel(false)
		elif key == KEY_BRACKETLEFT: g.close_weapon_wheel(true)
		elif key in [KEY_1, KEY_2, KEY_3, KEY_4, KEY_5, KEY_6, KEY_7, KEY_8]:
			g.wheel_hover = key - KEY_1
			g.close_weapon_wheel(true)
		return
	if key in [KEY_W, KEY_A, KEY_S, KEY_D, KEY_SHIFT, KEY_SPACE, KEY_C] or (g.driving and key == KEY_Q): g.keys[key] = true
	if g.riding and key == KEY_SHIFT and g.mount_spurs > 0 and g.mount_spur_cd <= 0.0:
		g.mount_spurs -= 1
		g.mount_spur_cd = 1.45
		g.mount_speed = maxf(g.mount_speed, 21.5)
		g.fx.burst_dir(g.hero.position, Vector3.UP, "68ffbe", 14, 1.1, 0.85)
		g.fx.pulse(g.hero.position - Vector3.UP * 0.8, "68ffbe", 4.2, Vector3.UP)
		g.sound.play("dash", -11.0, 1.22)
	_dispatch_play_key(g, key)


static func _dispatch_play_key(g: Node, key: Key) -> void:
	match key:
		KEY_TAB:
			if not g.arena.visible and not g.party.active and not (g.royale and g.royale.active) and g.missions:
				if g.wheel_open: g.close_weapon_wheel(false)
				g.npc_menu.active = false
				g.missions.toggle_phone()
				g.hud.queue_redraw()
				return
		KEY_BRACKETLEFT:
			if not g.driving and not g.boating and not g.photo_mode:
				if g.wheel_open: g.close_weapon_wheel(true)
				else: g.open_weapon_wheel(true)
				return
		KEY_ESCAPE, KEY_F1:
			if g.royale != null and g.royale.active and g.royale.inventory_open and key == KEY_ESCAPE:
				g.royale.toggle_inventory()
				return
			if g.wheel_open and key == KEY_ESCAPE:
				g.close_weapon_wheel(false)
				return
			if g.missions and g.missions.phone_open and key == KEY_ESCAPE:
				g.missions.phone_open = false
				g.hud.queue_redraw()
				return
			if g.npc_menu.active and key == KEY_ESCAPE:
				g.npc_menu.active = false
				return
			g.pause_game(true)
		KEY_M: g.switch(g.Mode.MAP)
		KEY_P:
			if not g.arena.visible and not g.party.active and not (g.royale and g.royale.active):
				if g.wheel_open: g.close_weapon_wheel(false)
				g.npc_menu.active = false
				g.toggle_photo_mode()
		KEY_H: g.hide_ui = not g.hide_ui
		KEY_1, KEY_2, KEY_3, KEY_4, KEY_5, KEY_6, KEY_7, KEY_8:
			if g.royale != null and g.royale.active:
				var ki := key - KEY_1 + 1
				if ki <= 5: g.royale.equip_br_slot(ki)
				elif ki == 6: g.royale.cycle_optic()
				elif ki == 7: g.royale.cycle_muzzle()
				elif ki == 8: g.royale.toggle_ext_mag()
				return
			g.equip(key - KEY_1)
		KEY_SPACE:
			if g.prone:
				g.prone = false
				g.crouching = false
				if g.sound: g.sound.play("step", -16.0, 1.05)
				return
			g.crouching = false
			g.stealth_hidden = false
			if g.riding:
				if g.grounded:
					g.vertical = 9.8
					g.grounded = false
					g.sound.play("leap", -12.0, 0.88)
			elif g.shield_surfing:
				if g.grounded:
					g.vertical = 9.4
					g.grounded = false
					g.sound.play("leap", -13.0, 1.15)
					g.fx.pulse(g.hero.position + Vector3.UP * 0.1, "64f8ff", 3.2, Vector3.UP)
			elif g.climbing:
				g._climb_leap()
			elif SkywakeTacticalPosture.try_vault(g):
				return
			else:
				g.jump_buffer = Motor.JUMP_BUFFER
		KEY_CTRL:
			if g.shield_surfing:
				g.shield_surfing = false
				g.hero.surfing = false
				g.sound.play("click", -14.0, 0.9)
			elif not g.grounded and not g.driving and not g.boating and not g.climbing and not g.swimming and not g.riding and not g.arena.visible and not g.party.active and not (g.royale and g.royale.active):
				g.shield_surfing = true
				g.gliding = false
				g.crouching = false
				g.stealth_hidden = false
				g.hero.surfing = true
				if not g._air_surf_used:
					g._air_surf_used = true
					g.surf_speed = maxf(13.5, g.velocity.length() + 4.5)
				else:
					g.surf_speed = maxf(10.5, g.velocity.length())
				g.fx.pulse(g.hero.position + Vector3.UP * 0.12, "5ef8ff", 3.6, Vector3.UP)
				g.sound.play("dash", -11.0, 1.32)
				g.stunt_toast = "踏盾滑坡!! A/D 压弯 · 空格跃起 · Ctrl 收盾"
				g.stunt_toast_time = 2.4
				g.stunt_toast_col = Color("5ef8ff")
			elif not g.driving and not g.boating and not g.climbing and not g.swimming and not g.riding and g.grounded and not g.arena.visible and not g.party.active:
				if g.prone:
					g.prone = false
					g.crouching = true
				else:
					g.crouching = not g.crouching
				g.sound.play("step", -20.0, 0.74 if g.crouching else 1.08)
		KEY_ALT, KEY_QUOTELEFT:
			if g.can_combat_action() and not g.in_safe_interior() and not g.arena.visible and not g.party.active and not (g.royale and g.royale.active) and g.chemistry:
				if not g.chemistry.toggle_stasis(g.camera.global_position, -g.camera.global_basis.z):
					g.notify("准星附近没有可时间静止的目标（对准巨石/圣砖/燃料桶按 Alt 或 ~）", 2.4)
		KEY_Q:
			if (g.royale != null and g.royale.active) or (g.aim and not g.driving and not g.boating and not g.climbing):
				SkywakeTacticalPosture.toggle_lean(g, -1)
				return
			g.crouching = false
			g.prone = false
			g.stealth_hidden = false
			if g.climbing: g._detach_climb(true)
			else: g.dash()
		KEY_Y:
			if g.can_combat_action() and not g.in_safe_interior() and not g.arena.visible and not g.party.active and not (g.royale and g.royale.active) and g.chemistry:
				if not g.chemistry.toggle_grab(g.camera.global_position, -g.camera.global_basis.z):
					g.notify("准星附近没有可念力抓取的物体（对准燃料桶 / 导电圣砖 / 木箱按 Y）", 2.2)
		KEY_U: g.unstuck()
		KEY_F:
			if g.driving:
				if g.royale and g.royale.active: g.notify("吃鸡战场禁用 VTOL 空中飞行模式", 2.2)
				elif g.racing: g.notify("计时赛中仅限地面竞速")
				elif g.car.chassis_kind != "supercar": g.notify("仅「赤隼 GT」超跑配备展翼飞行系统", 2.2)
				elif g.interiors and not g.interiors.current_interior.is_empty(): g.notify("室内空间受限，请先驶出室外再展开飞翼", 2.2)
				else:
					var flying: bool = g.car.toggle_aero(g.world)
					g.fx.pulse(g.car.position + Vector3.UP * 0.8, "64fbff", 7.5)
					g.sound.play("orb" if flying else "dash", -10.0, 1.25 if flying else 0.85)
					g.notify("展翼飞行  ·  空格上升  /  Q 下降  /  F 收翼" if flying else "已切回陆地巡航", 2.6)
			elif g.can_combat_action() and not g.in_safe_interior(): g.duel.wind_break()
		KEY_E:
			if g.royale != null and g.royale.active and not g.driving and not g.boating:
				if g.royale.interact_loot():
					return
				var near_car: bool = g.car and g.car.visible and not g.royale.car_wrecked and g.car.position.distance_to(g.hero.position) < 9.5 and g._can_board_target(g.car.position)
				var near_boat: bool = g.boat and g.boat.visible and g.boat.position.distance_to(g.hero.position) < 10.5 and g._can_board_target(g.boat.position)
				if near_car or near_boat:
					g.interact()
					return
				SkywakeTacticalPosture.toggle_lean(g, 1)
				return
			if g.aim and not g.driving and not g.boating and not g.climbing:
				SkywakeTacticalPosture.toggle_lean(g, 1)
				return
			g.interact()
		KEY_V: g.call_car()
		KEY_R:
			if g.royale != null and g.royale.active:
				g.royale.start_reload()
				return
			g.rally()
		KEY_G:
			if g.royale != null and g.royale.active and g.can_combat_action():
				g.royale.begin_cook()
				return
		KEY_I:
			if g.royale != null and g.royale.active:
				g.royale.toggle_inventory()
				return
		KEY_X:
			if g.royale and g.royale.active and g.can_combat_action():
				g.royale.use_medkit()
			elif g.driving and g.world.story and not g.arena.visible and not g.party.active:
				g.world.story.cycle_radio(g.sound)
			elif g.can_combat_action() and not g.in_safe_interior() and not g.arena.visible and not g.party.active and g.chemistry != null:
				g.chemistry.throw_grenade(g.hero.position + Vector3.UP * 1.45, -g.camera.global_basis.z)
		KEY_Z:
			if g.royale != null and g.royale.active:
				SkywakeTacticalPosture.toggle_prone(g)
			elif not g.arena.visible and not g.party.active:
				g.open_garage()
		KEY_B:
			if g.royale != null and g.royale.active:
				g.royale.toggle_inventory()
			elif not g.arena.visible and not g.party.active:
				SkywakeTacticalPosture.toggle_prone(g)
		KEY_C:
			if g.royale and g.royale.active:
				if g.can_combat_action():
					if g.keys.has(KEY_SHIFT): g.royale.throw_bomb("smoke")
					else: g.royale.throw_bomb(g.royale.inv.active_bomb)
				return
			elif g.driving or (not g.swimming and g.car and g.car.position.distance_to(g.hero.position) < 9.5):
				g.progress.car_custom_paint = ""
				g.car.repaint()
				g._sync_saved_paint_label()
		KEY_F5:
			if not g.arena.visible and not g.party.active:
				var next_w: int = (g.world.weather + 1) % Island.WEATHER_NAMES.size()
				g.world.set_weather(next_w)
				if next_w == Island.Weather.AURORA and g.world.light_level > 0.35: g.world.set_hour(21.4)
				elif next_w == Island.Weather.RAINBOW and g.world.light_level < 0.55: g.world.set_hour(16.2)
				elif next_w == Island.Weather.MIST and (g.world.hour < 5.4 or g.world.hour > 10.2): g.world.set_hour(6.35)
				g.sound.play("orb", -14.0, 1.1)
				var w_lbl: String = g.world.weather_name() if g.world.has_method("weather_name") else Island.WEATHER_NAMES[next_w]
				g.notify("天象流转  ·  " + w_lbl, 2.4)
		KEY_T:
			g.world.set_hour(g.world.hour + 4.0)
			g.notify("时光流转  ·  %02d:%02d" % [floori(g.world.hour), int(fmod(g.world.hour, 1.0) * 60.0)])


static func confirm(g: Node) -> void:
	if g.royale and g.royale.active and g.mode in [g.Mode.DOWN, g.Mode.WIN]:
		g.royale.start(g)
		return
	if g.party.active and g.mode in [g.Mode.DOWN, g.Mode.WIN]:
		if g.party.hosting: g.party.begin()
		return
	if g.arena.visible and g.mode in [g.Mode.DOWN, g.Mode.WIN]:
		if g.duo.active: g.duo.rematch()
		else: g.battle(g.arena.match_id)
		return
	match g.mode:
		g.Mode.TITLE: g.start()
		g.Mode.DOWN:
			if g.wasted_timer > 0.0 or g.busted_timer > 0.0:
				g._finish_wasted_or_busted(g.busted_timer > 0.0)
			else:
				g.hp = g.max_hp()
				g.travel(g.progress.checkpoint)
				g.invulnerable = 4.0
		g.Mode.PAUSE: g.pause_game(false)
		g.Mode.WIN, g.Mode.MAP: g.switch(g.Mode.PLAY)


static func pause_click(g: Node, p: Vector2) -> bool:
	for ti in 3:
		if g.hud.pause_tab_rect(ti).has_point(p):
			g.pause_tab = ti
			g.sound.play("click", -14.0, 1.1)
			g.hud.queue_redraw()
			return true
	if g.hud.pause_resume_rect().has_point(p):
		g.pause_game(false)
		return true
	if g.hud.pause_title_rect().has_point(p):
		if g.party.active: g.party.leave()
		elif g.duo.active: g.duo.leave()
		elif g.arena.visible: g.leave_battle()
		elif g.royale and g.royale.active: g.royale.leave()
		elif g.cs_mode and g.cs_mode.active: g.cs_mode.leave()
		if g.racing: g.stop_rally()
		if g.wanted: g.wanted.clear_wanted()
		if g.missions and not String(g.missions.active_job).is_empty(): g.missions.cancel_active()
		if g.events: g.events.clear_active_events()
		g.reset_locomotion_state()
		g.portrait()
		g.frame_title()
		g.switch(g.Mode.TITLE)
		return true
	if g.hud.pause_quit_rect().has_point(p):
		g.get_tree().quit()
		return true
	if g.pause_tab == 1:
		if g.hud.setting_btn_rect(0, 0).has_point(p):
			g.sound.bgm_volume = maxf(0.0, g.sound.bgm_volume - 0.15)
			g.remember("bgm_volume", g.sound.bgm_volume)
			g.sound.play("click", -14.0, 0.95)
			g.hud.queue_redraw(); return true
		if g.hud.setting_btn_rect(0, 1).has_point(p):
			g.sound.bgm_volume = minf(1.0, g.sound.bgm_volume + 0.15)
			g.remember("bgm_volume", g.sound.bgm_volume)
			g.sound.play("click", -14.0, 1.12)
			g.hud.queue_redraw(); return true
		if g.hud.setting_btn_rect(1, 0).has_point(p):
			g.sound.sfx_volume = maxf(0.0, g.sound.sfx_volume - 0.15)
			g.remember("sfx_volume", g.sound.sfx_volume)
			g.sound.play("click", -14.0, 0.95)
			g.hud.queue_redraw(); return true
		if g.hud.setting_btn_rect(1, 1).has_point(p):
			g.sound.sfx_volume = minf(1.0, g.sound.sfx_volume + 0.15)
			g.remember("sfx_volume", g.sound.sfx_volume)
			g.sound.play("click", -14.0, 1.12)
			g.hud.queue_redraw(); return true
		if g.hud.setting_btn_rect(2, 0).has_point(p):
			g.sensitivity = maxf(0.001, g.sensitivity - 0.00025)
			g.remember("sensitivity", roundi(g.sensitivity * 4000.0)); g.sound.play("click", -14.0, 0.95)
			g.hud.queue_redraw(); return true
		if g.hud.setting_btn_rect(2, 1).has_point(p):
			g.sensitivity = minf(0.006, g.sensitivity + 0.00025)
			g.remember("sensitivity", roundi(g.sensitivity * 4000.0)); g.sound.play("click", -14.0, 1.12)
			g.hud.queue_redraw(); return true
		if g.hud.setting_toggle_rect(3).has_point(p):
			g.set_quality(not g.performance_mode)
			g.remember("performance", g.performance_mode); g.sound.play("click", -14.0, 1.08)
			g.hud.queue_redraw(); return true
		if g.hud.setting_toggle_rect(4).has_point(p):
			g.reduced_motion = not g.reduced_motion
			g.remember("reduced_motion", g.reduced_motion); g.sound.play("click", -14.0, 1.08)
			g.hud.queue_redraw(); return true
		if g.hud.setting_toggle_rect(5).has_point(p):
			g.sound.muted = not g.sound.muted
			if g.sound.muted: g.sound.silence()
			g.remember("muted", g.sound.muted); g.hud.queue_redraw(); return true
		if g.hud.setting_toggle_rect(6).has_point(p):
			var fs := DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED if fs else DisplayServer.WINDOW_MODE_FULLSCREEN)
			g.hud.queue_redraw(); return true
	return false
