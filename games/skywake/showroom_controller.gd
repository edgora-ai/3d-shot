class_name SkywakeShowroomController
extends RefCounted

## Layer 3 Game Content Module (games/skywake/showroom_controller.gd)
## Strangler-peeled out of game.gd: owns Studio Character Preview & Garage Showroom
## (camera framing, Pay'n'Spray paint catalog, showroom mouse/keyboard input).

const Avatar = preload("res://avatar.gd")
const Vehicle = preload("res://vehicle.gd")
const CameraRig = preload("res://games/skywake/camera_rig.gd")
const HUD = preload("res://hud.gd")
const AvatarTacticalRig = preload("res://games/skywake/avatar_tactical_rig.gd")


static func _apply_studio_weapon(g: Node) -> void:
	var n_ow := Avatar.NAMES.size()
	var total := SkywakeCosmetics.studio_total_weapons(n_ow)
	g.preview_slot = posmod(int(g.preview_slot), total)
	if g.preview_slot < n_ow:
		AvatarTacticalRig.sync_br_weapon(g.hero, "", false)
		g.hero.equip(g.preview_slot)
		if g.hero.has_method("set_tier2") and g.progress != null:
			g.hero.set_tier2(g.progress.has_weapon_tier2(g.preview_slot))
		g.preview_yaw = PI - 0.51
		g.hero.rotation.y = g.preview_yaw
	else:
		var bi: int = int(g.preview_slot) - n_ow
		var wid := String(SkywakeCosmetics.STUDIO_BR_GUNS[bi].id)
		g.hero.equip(0)
		if g.hero.has_method("set_tier2"):
			g.hero.set_tier2(false)
		AvatarTacticalRig.sync_br_weapon(g.hero, wid, true)
		g.preview_yaw = PI + 0.52
		g.hero.rotation.y = g.preview_yaw


static func open_studio(g: Node) -> void:
	g.switch(g.Mode.STUDIO)
	g.world.preview_ground(true)
	g.preview_drag = false
	g.preview_yaw = PI - 0.51
	g.preview_pose()
	_apply_studio_weapon(g)


static func frame_studio(g: Node, dt := 0.0) -> void:
	if g.mode != g.Mode.STUDIO:
		return
	var viewport_size: Vector2 = g.get_viewport().get_visible_rect().size
	if viewport_size.x <= 0.0 or viewport_size.y <= 0.0:
		return
	g.camera.fov = 39.0
	g.camera.rotation = Vector3.ZERO
	var focal := viewport_size.y * 0.5 / tan(deg_to_rad(g.camera.fov * 0.5))
	var left := maxf(0.0, viewport_size.x * 0.5 - g.hud.studio_button(0).end.x - 24.0) / focal
	var right := maxf(0.1, viewport_size.x * 0.5 - 28.0) / focal
	var vertical_margin := maxf(0.1, viewport_size.y * 0.5 - 32.0) / focal
	var left_limit := -0.85
	var right_limit := 1.0
	var distance := 3.56 * maxf(1.0, 1.65 / viewport_size.aspect())
	var frame_root: Node = null
	if g.preview_slot >= 0 and g.preview_slot < g.hero.gear.size():
		frame_root = g.hero.gear[g.preview_slot]
	else:
		frame_root = g.hero.find_child("BRTacticalWeaponHolder", true, false)
	if frame_root != null:
		for part in frame_root.find_children("*", "MeshInstance3D", true, false):
			if not part is MeshInstance3D or not (part as MeshInstance3D).visible:
				continue
			var box: AABB = (part as MeshInstance3D).get_aabb()
			var transform: Transform3D = (part as MeshInstance3D).global_transform
			transform.origin -= g.hero.position
			for corner in 8:
				var point := transform * box.get_endpoint(corner)
				left_limit = minf(left_limit, point.x - left * point.z)
				right_limit = maxf(right_limit, point.x + right * point.z)
				distance = maxf(distance, point.z + absf(point.y - 1.03) / vertical_margin)
	distance = maxf(distance, (right_limit - left_limit) / (left + right))
	var offset := -0.86 * maxf(1.0, viewport_size.aspect() * 9.0 / 16.0)
	if dt > 0.0:
		var previous: Vector3 = g.camera.position - g.hero.position
		distance = maxf(distance, previous.z - dt * 2.0)
		offset = move_toward(previous.x, offset, dt * 1.6)
	offset = clampf(offset, right_limit - distance * right, left_limit + distance * left)
	g.camera.position = g.hero.position + Vector3(offset, 1.03, distance)
	if dt == 0.0:
		g.camera.reset_physics_interpolation()


static func studio_input(g: Node, event: InputEvent) -> void:
	var key := KEY_NONE
	if event is InputEventKey and event.pressed and not event.echo:
		key = event.physical_keycode if event.physical_keycode else event.keycode
	elif event is InputEventMouseMotion and g.preview_drag:
		g.preview_yaw += event.relative.x * 0.011
	elif event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT:
			g.preview_drag = false
			if not event.pressed:
				return
			for si in SkywakeCosmetics.skin_count():
				if SkywakeCosmetics.studio_skin_rect(g.hud.size, si).has_point(event.position):
					SkywakeCosmetics.apply_character_skin(g.hero, si)
					g.remember("outfit", g.hero.outfit)
					if g.sound: g.sound.play("orb", -14.0, 1.15)
					g.hud.queue_redraw()
					return
			for fi in SkywakeCosmetics.finish_count():
				if SkywakeCosmetics.studio_finish_rect(g.hud.size, fi).has_point(event.position):
					if not SkywakeCosmetics.is_finish_unlocked(g.progress, fi):
						var cost := SkywakeCosmetics.finish_unlock_cost(fi)
						if g.progress.credits >= cost:
							g.progress.credits -= cost
							g.progress.unlocked_finishes.append(fi)
							g.save()
							if g.sound: g.sound.play("upgrade", -10.0, 1.18)
							g.notify("已解锁武器涂装 · %s (-%d币)" % [String(SkywakeCosmetics.finish_cfg(fi).name), cost], 2.2)
						else:
							if g.sound: g.sound.play("buzz", -14.0, 0.85)
							g.notify("风币不足 (需要 %d 币 · 参与 CS 5v5 或探索获取)" % cost, 2.2)
							g.hud.queue_redraw()
							return
					g.hero.set_weapon_finish_live(fi)
					g.remember("finish", g.hero.finish)
					if g.sound: g.sound.play("click", -12.0, 1.22)
					g.hud.queue_redraw()
					return
			for index in HUD.STUDIO_KEYS.size():
				if g.hud.studio_button(index).has_point(event.position):
					key = HUD.STUDIO_KEYS[index]
			g.preview_drag = key == KEY_NONE
		elif event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			key = KEY_RIGHT if event.button_index == MOUSE_BUTTON_WHEEL_DOWN else KEY_LEFT
	if key in [KEY_ENTER, KEY_ESCAPE, KEY_Y]:
		AvatarTacticalRig.sync_br_weapon(g.hero, "", false)
		g.world.preview_ground(false)
		g.hero.equip(0)
		g.portrait()
		g.frame_title()
		g.camera.reset_physics_interpolation()
		g.switch(g.Mode.TITLE)
	elif key == KEY_P:
		g.change_runner()
		_apply_studio_weapon(g)
	elif key == KEY_C:
		SkywakeCosmetics.apply_character_skin(g.hero, (g.hero.outfit + 1) % SkywakeCosmetics.skin_count())
		g.remember("outfit", g.hero.outfit)
		if g.sound: g.sound.play("orb", -14.0, 1.15)
		g.hud.queue_redraw()
	elif key == KEY_R:
		var nxt_fin := SkywakeCosmetics.next_unlocked_finish(g.progress, g.hero.finish, 1)
		g.hero.set_weapon_finish_live(nxt_fin)
		g.remember("finish", g.hero.finish)
		if g.sound: g.sound.play("click", -12.0, 1.22)
		g.hud.queue_redraw()
	elif key in [KEY_LEFT, KEY_RIGHT] or key in range(KEY_1, KEY_8 + 1):
		var total_w := SkywakeCosmetics.studio_total_weapons(Avatar.NAMES.size())
		g.preview_slot = key - KEY_1 if key in range(KEY_1, KEY_8 + 1) else posmod(g.preview_slot + (-1 if key == KEY_LEFT else 1), total_w)
		_apply_studio_weapon(g)
		frame_studio(g)
		g.hud.queue_redraw()
	elif key in [KEY_A, KEY_D]:
		g.preview_yaw += PI * 0.25 * (-1 if key == KEY_A else 1)


static func open_garage(g: Node) -> void:
	if g.arena.visible or g.party.active or g.racing:
		return
	if g.boating or g.climbing or g.swimming or g.riding or g.gliding or g.shield_surfing:
		g.notify("请先安全着陆并站稳后再打开改装车间", 2.2)
		return
	if g.wanted and g.wanted.stars > 0:
		g.notify("警方追捕中无法远程改装！请驾车驶入赤隼车库换漆消星", 2.6)
		return
	if g.interiors and not g.interiors.current_interior.is_empty() and not (g.interiors.current_interior.contains("车库") or g.interiors.current_interior.contains("改装车间")):
		g.notify("室内建筑无法打开改装车间，请先走到室外或车库", 2.4)
		return
	g.sound.play("click", -13.0, 1.15)
	if g.car and g.car.needs_repair() and (g.wanted == null or g.wanted.stars == 0):
		g.car.repair_full()
		g.notify("赤隼移动工坊已修复受损引擎与车身", 2.4)
	g.garage_orbit = g.car.yaw + 0.58
	g.garage_drag = false
	g.car.visible = true
	if not g.driving and g.car.position.distance_to(g.hero.position) > 48.0:
		var spot: Vector2 = g.safe_spot(g.pos, 2.2, 6.2)
		if spot.is_finite():
			g.car.park(g.world, spot, g.yaw + 0.45)
	g.switch(g.Mode.GARAGE)
	frame_garage(g, 0.0)


static func frame_garage(g: Node, dt := 0.0) -> void:
	if g.mode != g.Mode.GARAGE or not g.car:
		return
	if not g.garage_drag:
		g.garage_orbit = wrapf(g.garage_orbit + dt * 0.28, -PI, PI)
	var dist := 6.35
	var cam_dir := Vector3(sin(g.garage_orbit), 0.0, cos(g.garage_orbit))
	var right_v := Vector3(cos(g.garage_orbit), 0.0, -sin(g.garage_orbit))
	var base_f: Vector3 = g.car.position + Vector3.UP * 0.92
	var f_shift := -right_v * 1.35
	var f_clear := CameraRig.camera_clearance(g, base_f, f_shift.normalized(), f_shift.length())
	var focus_pt := base_f + f_shift.normalized() * f_clear
	var raw_off := cam_dir * dist + Vector3.UP * 1.28
	var safe_reach := CameraRig.camera_clearance(g, focus_pt, raw_off.normalized(), raw_off.length())
	var cam_pos := focus_pt + raw_off.normalized() * maxf(0.45, safe_reach)
	var gh := maxf(g.world.height(Vector2(cam_pos.x, cam_pos.z)), g.extra_floor_at(Vector2(cam_pos.x, cam_pos.z), cam_pos.y)) + 0.55
	cam_pos.y = maxf(cam_pos.y, gh)
	g.camera.transform = Transform3D(Basis.looking_at((focus_pt - cam_pos).normalized(), Vector3.UP), cam_pos)
	g.camera.fov = 38.0
	if g.car:
		g.car.illumination(g.world.light_level)


static func garage_paint_catalog(g: Node) -> Array[Dictionary]:
	var factory := [
		{"hex": Vehicle.PAINTS[0], "name": "赤焰红 · 原厂漆", "unlocked": true, "boss": ""},
		{"hex": Vehicle.PAINTS[1], "name": "极地白 · 原厂漆", "unlocked": true, "boss": ""},
		{"hex": Vehicle.PAINTS[2], "name": "沧澜青 · 原厂漆", "unlocked": true, "boss": ""},
		{"hex": Vehicle.PAINTS[3], "name": "星夜黑 · 原厂漆", "unlocked": true, "boss": ""},
	]
	var out: Array[Dictionary] = []
	for f in factory:
		out.append(f)
	if g.events:
		for ob in g.events.outer_bosses:
			var p_hex := String(ob.paint)
			var is_unlk: bool = bool(ob.defeated) or (g.progress != null and p_hex in g.progress.unlocked_paints)
			out.append({
				"hex": p_hex,
				"name": String(ob.paint_name),
				"unlocked": is_unlk,
				"boss": String(ob.name),
			})
	return out


static func select_garage_paint(g: Node, idx: int) -> void:
	var cat := garage_paint_catalog(g)
	if idx < 0 or idx >= cat.size():
		return
	var item: Dictionary = cat[idx]
	if not bool(item.unlocked):
		g.sound.play("buzz", -16.0, 0.85)
		g.notify("未解锁传奇漆面 · 击败外岛领主「%s」解锁" % String(item.boss), 2.6)
		return
	if idx < Vehicle.PAINTS.size():
		g.car.color_index = idx
		g.progress.car_custom_paint = ""
		g.car.apply_paint()
	else:
		g.progress.car_custom_paint = String(item.hex)
		g.car.apply_custom_paint(String(item.hex))
	g.garage_paint_name = String(item.name)
	g.save()
	g.sound.play("orb", -10.0, 1.22)
	g.fx.pulse(g.car.position + Vector3.UP * 0.75, String(item.hex), 5.8)
	g.fx.burst(g.car.position + Vector3.UP * 1.0, String(item.hex), 18, 1.15)
	g.hud.queue_redraw()


static func garage_input(g: Node, event: InputEvent) -> void:
	if event is InputEventMouseMotion and g.garage_drag:
		g.garage_orbit = wrapf(g.garage_orbit - event.relative.x * 0.0085, -PI, PI)
		return
	var key := KEY_NONE
	if event is InputEventKey and event.pressed and not event.echo:
		key = event.physical_keycode if event.physical_keycode else event.keycode
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if not event.pressed:
			g.garage_drag = false
			return
		if g.hud.garage_close_rect().has_point(event.position):
			key = KEY_ESCAPE
		elif not g.hud.garage_panel_rect().has_point(event.position):
			g.garage_drag = true
			return
		else:
			var cat := garage_paint_catalog(g)
			for pi in cat.size():
				if g.hud.garage_paint_rect(pi).has_point(event.position):
					select_garage_paint(g, pi)
					return
			for ci in g.CORE_BUILDS.size():
				if g.hud.garage_core_rect(ci).has_point(event.position):
					g.select_core_build(ci)
					return
			for i in g.UPGRADES.size():
				if g.hud.garage_card_rect(i).has_point(event.position):
					g.buy_upgrade(i)
					return
	if key in [KEY_ESCAPE, KEY_Z, KEY_ENTER]:
		g.garage_drag = false
		g.sound.play("click", -15.0, 0.9)
		g.switch(g.Mode.PLAY)
		g.camera_step(0.0, true)
	elif key == KEY_C:
		var cat := garage_paint_catalog(g)
		var unlocked_ids: Array[int] = []
		for pi in cat.size():
			if bool(cat[pi].unlocked):
				unlocked_ids.append(pi)
		if not unlocked_ids.is_empty():
			var cur := 0
			for ui_i in unlocked_ids.size():
				if String(cat[unlocked_ids[ui_i]].name) == g.garage_paint_name:
					cur = (ui_i + 1) % unlocked_ids.size()
					break
			select_garage_paint(g, unlocked_ids[cur])
	elif key >= KEY_1 and key <= KEY_8:
		g.buy_upgrade(key - KEY_1)
	elif key == KEY_9:
		g.buy_upgrade(8)
	elif key == KEY_0:
		g.buy_upgrade(9)
	elif key == KEY_MINUS:
		g.buy_upgrade(10)
	elif key >= KEY_F1 and key <= KEY_F4:
		g.select_core_build(key - KEY_F1)


static func sync_mods(g: Node) -> void:
	if not g.car: return
	g.car.nitro_mod = g.progress.car_mod("nitro")
	g.car.drift_mod = g.progress.car_mod("drift")
	g.car.aero_mod = g.progress.car_mod("aero")


const MAX_CAR_MOD_LV := 3


static func upgrade_owned(g: Node, idx: int) -> bool:
	if idx < 0 or idx >= g.UPGRADES.size(): return false
	var item: Dictionary = g.UPGRADES[idx]
	var slot: int = int(item.slot)
	if slot >= 0: return g.progress.has_weapon_tier2(slot)
	return g.progress.car_mod(String(item.id)) >= MAX_CAR_MOD_LV


static func buy_upgrade(g: Node, idx: int) -> void:
	if idx < 0 or idx >= g.UPGRADES.size(): return
	if upgrade_owned(g, idx):
		g.notify("此项改装已满级", 1.6)
		return
	var item: Dictionary = g.UPGRADES[idx]
	var slot: int = int(item.slot)
	var cur_lv: int = 0 if slot >= 0 else g.progress.car_mod(String(item.id))
	var cost: int = int(item.cost) if slot >= 0 else int(item.cost) * (cur_lv + 1)
	if g.progress.credits < cost:
		g.sound.play("buzz", -16., 0.85)
		g.notify("风屿币不足  ·  还差 %d 币（拾取风晶 / 擦车 / 破韧 / 解密获取）" % (cost - g.progress.credits), 2.4)
		return
	g.progress.credits -= cost
	if slot >= 0:
		if not g.progress.weapon_tiers.has(slot): g.progress.weapon_tiers.append(slot)
	else:
		g.progress.car_mods[String(item.id)] = mini(MAX_CAR_MOD_LV, cur_lv + 1)
	sync_mods(g)
	g.hero.set_tier2(g.progress.has_weapon_tier2(g.hero.selected))
	g.sound.play("upgrade", -8.)
	g.fx.pulse(g.car.position + Vector3.UP * 0.8 if (g.driving or g.mode == g.Mode.GARAGE) else g.hero.position + Vector3.UP * 1.1, "ffdc86", 6.5)
	if g.mode == g.Mode.GARAGE:
		g.fx.burst(g.car.position + Vector3.UP * 1.1, "ffdc86", 22, 1.35)
	var lv_tag := "" if slot >= 0 else (" Lv.%d/%d" % [g.progress.car_mod(String(item.id)), MAX_CAR_MOD_LV])
	g.notify("改装完成  ·  " + String(item.name) + lv_tag, 2.8)
	g.save()
	g.hud.queue_redraw()


static func select_core_build(g: Node, idx: int) -> void:
	if idx < 0 or idx >= g.CORE_BUILDS.size(): return
	g.progress.core_build = idx
	var cb: Dictionary = g.CORE_BUILDS[idx]
	g.sound.play("upgrade", -10., 1.15)
	g.fx.pulse(g.hero.position + Vector3.UP * 1.1, String(cb.col), 5.2)
	g.notify("切换共鸣核心 · %s  (%s)" % [String(cb.name), String(cb.short)], 2.8)
	g.save()
	g.hud.queue_redraw()


static func unlock_achievement(g: Node, id: int) -> void:
	if g.headless_test or g.party.active or g.arena.visible: return
	if id < 0 or id >= g.ACHIEVEMENTS.size() or id in g.progress.achievements: return
	g.progress.achievements.append(id)
	var a: Dictionary = g.ACHIEVEMENTS[id]
	var rw: int = int(a.reward)
	g.progress.credits += rw
	g.ach_toast_title = String(a.name)
	g.ach_toast_sub = String(a.desc)
	g.ach_toast_reward = rw
	g.ach_toast_timer = 3.4
	g.sound.play("upgrade", -8., 1.18)
	g.sound.play("orb", -10., 1.35)
	g.save()
	if g.is_node_ready() and g.hud: g.hud.queue_redraw()


static func check_achievements(g: Node, dt: float) -> void:
	if g.headless_test or g.arena.visible or g.party.active or (g.royale and g.royale.active): return
	g._ach_check_acc += dt
	if g._ach_check_acc < 0.45: return
	g._ach_check_acc = 0.0
	if not g.progress.lit.is_empty(): unlock_achievement(g, 0)
	if g.driving and absf(g.car.speed) * 3.6 >= 185.0: unlock_achievement(g, 1)
	if g.driving and g.car.aero_mode and g.car.position.y > g.world.height(g.car.flat()) + 14.0: unlock_achievement(g, 2)
	if g.world.underwater_active: unlock_achievement(g, 3)
	if g.duel and g.duel.style_rank >= 3: unlock_achievement(g, 4)
	if g.events and g.events.ring_combo >= 3: unlock_achievement(g, 5)
	if g.events and not g.events.defeated_bosses.is_empty(): unlock_achievement(g, 6)
	if g.progress.shards.size() >= 8: unlock_achievement(g, 7)
	for sp in g.progress.speed_best:
		if sp >= 185:
			unlock_achievement(g, 8)
			break
