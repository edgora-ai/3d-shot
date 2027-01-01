class_name RoyaleCombat
extends RefCounted
## Layer 3 Battle Royale V3 PUBG-Grade Gunplay, Optical Scopes, Real Reload & 5-Bomb Tactical Engine.
## Handles AKM/M416/MP9/S12K/AWM/Deagle/USP/Knife ballistics, live 3D parabolic throw-arc preview,
## cookable Frags, AI-occluding Smokes, Flashbangs, persistent Molotov fire pools, and Sticky Remote C4.

const Island = preload("res://island.gd")
const RoyaleLootFX = preload("res://games/battle_royale/royale_loot_fx.gd")
const AvatarTacticalRig = preload("res://games/skywake/avatar_tactical_rig.gd")
const FRAG_GLB = preload("res://assets/props/frag_grenade_pro.glb")
const FLASH_GLB = preload("res://assets/props/flashbang_pro.glb")
const MOLOTOV_GLB = preload("res://assets/props/molotov_bottle_pro.glb")
const C4_GLB = preload("res://assets/props/c4_charge_pro.glb")
const EXPLOSION_SHADER = preload("res://shaders/tactical_explosion.gdshader")
const SCORCH_SHADER = preload("res://shaders/blast_scorch.gdshader")

static var _catalog_cache: Dictionary = {}
static var _arc_dot_mesh: CylinderMesh = null
static var _arc_ring_mesh: CylinderMesh = null
static var _arc_mat: StandardMaterial3D = null
static var _molo_fire_mats: Array[ShaderMaterial] = []
static var _molo_soot_mats: Array[ShaderMaterial] = []
static var _molo_scorch_mat: ShaderMaterial = null
static var _molo_scorch_mesh: PlaneMesh = null
static var _c4_led_mat: StandardMaterial3D = null
static var _c4_led_mesh: SphereMesh = null
static var _unit_sphere: SphereMesh = null


static func clear_caches() -> void:
	_arc_dot_mesh = null
	_arc_ring_mesh = null
	_arc_mat = null
	_molo_fire_mats.clear()
	_molo_soot_mats.clear()
	_molo_scorch_mat = null
	_molo_scorch_mesh = null
	_c4_led_mat = null
	_c4_led_mesh = null
	_unit_sphere = null


static func load_catalog() -> Dictionary:
	if not _catalog_cache.is_empty():
		return _catalog_cache
	var f := FileAccess.open("res://data/skywake/br_weapons.json", FileAccess.READ)
	if f == null:
		return {}
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	if parsed is Dictionary:
		_catalog_cache = parsed
	return _catalog_cache


static func sync_hero_loadout(br: Node) -> void:
	if not br or not br.game or not is_instance_valid(br.game.hero):
		return
	var inv: CoreBRInventory = br.inv
	br.armor_tier = maxi(1, inv.vest_tier)
	br.max_shield = CoreBRInventory.VEST_MAX[br.armor_tier]
	br.shield = clampf(inv.vest_hp, 0.0, br.max_shield)
	br.medkits = inv.medkits + inv.first_aids
	br.grenades = int(inv.bombs.get("frag", 0))
	br.smokes = int(inv.bombs.get("smoke", 0))
	if br.active:
		AvatarTacticalRig.sync_visible_gear(br.game.hero, inv.helmet_tier, inv.vest_tier, inv.backpack_tier)
		var show_w: bool = not br.dropping and not br.game.driving and not br.game.boating and not br.game.swimming
		AvatarTacticalRig.sync_br_weapon(br.game.hero, inv.active_weapon_id(), show_w)
	else:
		AvatarTacticalRig.sync_visible_gear(br.game.hero, 0, 0, 0)
		AvatarTacticalRig.sync_br_weapon(br.game.hero, "", false)


static func ads_fov(br: Node) -> float:
	if not br or not br.active or not br.game or not br.game.aim or br.dropping:
		return 58.0
	var inv: CoreBRInventory = br.inv
	if inv.active_slot not in [1, 2, 3]:
		return 52.0
	var e := inv.active_weapon_entry()
	var optic := String(e.get("optic", "none"))
	var optics_tbl: Dictionary = br.br_catalog.get("optics", {})
	var ocfg: Dictionary = optics_tbl.get(optic, {})
	return float(ocfg.get("fov", 52.0))


static func active_optic(br: Node) -> String:
	if not br or not br.active:
		return "none"
	var inv: CoreBRInventory = br.inv
	if inv.active_slot not in [1, 2]:
		return "none"
	return String(inv.active_weapon_entry().get("optic", "none"))


static func equip_slot(br: Node, slot_i: int) -> bool:
	if not br.active or br.dropping:
		return false
	var inv: CoreBRInventory = br.inv
	if slot_i == 5 and inv.active_slot == 5:
		inv.cycle_bomb(1)
	elif not inv.equip_slot(slot_i):
		return false
	br.reload_t = 0.0
	br.reload_total = 0.0
	br.cook_active = false
	br.cook_t = 0.0
	hide_throw_arc(br)
	if br.game.hero:
		br.game.hero.reload_blend = 0.0
		br.game.hero.cook_blend = 0.0
		if br.game.hero.has_method("trigger_equip"):
			br.game.hero.trigger_equip()
	if slot_i in [4, 5]:
		br.game.aim = false
	sync_hero_loadout(br)
	if br.game.sound:
		br.game.sound.play("click", -14.0, 1.12)
	return true


static func start_reload(br: Node) -> bool:
	var game = br.game
	if not br.active or br.dropping or game.driving or game.boating or game.swimming:
		return false
	if br.reload_t > 0.0:
		return false
	if not br.inv.can_reload(br.br_catalog):
		return false
	var inv_r: CoreBRInventory = br.inv
	var cfg: Dictionary = inv_r.active_weapon_cfg(br.br_catalog)
	br.reload_total = maxf(0.8, float(cfg.get("reload_sec", 2.1)))
	br.reload_t = br.reload_total
	br.reload_sfx_stage = 0
	br.heal_cast = 0.0
	br.cook_active = false
	hide_throw_arc(br)
	game.aim = false
	if game.sound:
		game.sound.play("cs_mag_out", -10.0, 1.0)
	return true


static func on_fire_input(br: Node, pressed: bool) -> void:
	br.fire_held = pressed
	if not pressed:
		return
	if not br.active or br.dropping or br.inventory_open:
		return
	fire_once(br)


static func fire_once(br: Node) -> bool:
	var game = br.game
	if not br.active or br.dropping or game.driving or game.boating or game.swimming or br.inventory_open:
		return false
	var inv: CoreBRInventory = br.inv
	if inv.active_slot == 5:
		if inv.active_bomb == "c4" and not br.planted_c4s.is_empty():
			detonate_all_c4(br)
			return true
		return throw_bomb_kind(br, inv.active_bomb, 0.0)
	if br.fire_cd > 0.0:
		return false
	if br.reload_t > 0.0:
		return false
	var cfg := inv.active_weapon_cfg(br.br_catalog)
	var wid := inv.active_weapon_id()
	if wid == "knife":
		return _melee_slash(br, cfg)
	if not inv.can_fire(br.br_catalog):
		if game.sound: game.sound.play("click", -10.0, 0.72)
		start_reload(br)
		return false
	inv.consume_round()
	br.heal_cast = 0.0
	var rpm := maxf(30.0, float(cfg.get("rpm", 600.0)))
	br.fire_cd = 60.0 / rpm
	var entry := inv.active_weapon_entry()
	var muzzle_att := String(entry.get("muzzle", "none"))
	var is_sup := muzzle_att == "suppressor"
	var sfx_key := String(cfg.get("sfx_sup", cfg.get("sfx", "cs_m4"))) if is_sup else String(cfg.get("sfx", "cs_m4"))
	if game.sound:
		game.sound.play(sfx_key, -11.0 if is_sup else -7.5, randf_range(0.96, 1.04))
		if wid == "awp":
			game.sound.play("cs_awp_bolt", -12.0, 1.0)
		else:
			game.sound.play("casing", -18.0, randf_range(0.92, 1.12))
	var spread_base := float(cfg.get("base_spread", 0.004))
	var move_sp := float(cfg.get("move_spread", 0.025)) * clampf(game.velocity.length() / 5.5, 0.0, 1.0)
	var post_mul := 0.45 if game.prone else (0.72 if game.crouching else 1.0)
	var aim_mul := 0.32 if game.aim else 1.0
	var spread := (spread_base + move_sp) * post_mul * aim_mul
	var pellets := maxi(1, int(cfg.get("pellets", 1)))
	var pellet_sp := float(cfg.get("pellet_spread", 0.0))
	var cam_o: Vector3 = game.camera.global_position
	var cam_f: Vector3 = -game.camera.global_basis.z.normalized()
	var cam_r: Vector3 = game.camera.global_basis.x.normalized()
	var cam_u: Vector3 = game.camera.global_basis.y.normalized()
	var muz_p := AvatarTacticalRig.get_br_muzzle_world(game.hero)
	var col_hex := String(cfg.get("color", "ffd668"))
	if game.fx:
		game.fx.muzzle_flash(muz_p, cam_f, "ffe496" if not is_sup else "9ce8ff", 0.36 if not is_sup else 0.14)
		if wid != "knife":
			var cal_i := 2 if wid == "shotgun" else (1 if wid in ["awp", "ak47", "deagle"] else 0)
			game.fx.eject_casing(muz_p - cam_f * 0.24, cam_r, Vector3.ZERO, cal_i)
	var range_m := float(cfg.get("range_m", 200.0))
	var base_dmg := float(cfg.get("damage", 32.0))
	var head_m := float(cfg.get("head_mult", 2.2))
	var w_name := String(cfg.get("name", wid))
	var any_hit := false
	var any_head := false
	br._pending_kill_weapon = w_name
	for _pi in pellets:
		var sx: float = float(br.rng.randfn(0.0, spread + pellet_sp * 0.5))
		var sy: float = float(br.rng.randfn(0.0, spread + pellet_sp * 0.5))
		var dir: Vector3 = (cam_f + cam_r * sx + cam_u * sy).normalized()
		var hit := _raycast_br_foes(br, cam_o, dir, range_m)
		var end_pt: Vector3 = hit.get("point", cam_o + dir * minf(range_m, 110.0))
		if game.fx and (_pi == 0 or pellets <= 3 or _pi % 2 == 0):
			game.fx.trace(muz_p, end_pt, col_hex, 0.032 if wid == "awp" else 0.018)
		if bool(hit.get("hit", false)):
			any_hit = true
			var is_hs := bool(hit.get("head", false))
			if is_hs: any_head = true
			var foe = hit.foe
			var dmg := base_dmg * (head_m if is_hs else 1.0)
			if is_instance_valid(foe) and foe.hp > 0.0:
				game.duel.damage(foe, dmg, "ffdc52" if is_hs else col_hex, Vector3.INF, -1, "", is_hs)
		else:
			if game.fx and _pi == 0 and bool(hit.get("terrain", false)):
				game.fx.bullet_impact(end_pt, Vector3.UP, 0, game.sound)
	br._pending_kill_weapon = ""
	if any_hit:
		game.duel.hit_mark = 0.24
		if game.sound:
			game.sound.play("cs_dink_helmet" if any_head else "cs_kevlar_hit", -9.0, 1.05 if any_head else 1.0)
	# Recoil kick (attenuated cleanly by Compensator & Prone Bipod!)
	var rec_mul := (0.76 if muzzle_att == "comp" else 1.0) * (0.55 if game.prone else (0.78 if game.crouching else 1.0))
	var rp := float(cfg.get("recoil_pitch", 0.012)) * rec_mul
	var ry := float(cfg.get("recoil_yaw", 0.005)) * rec_mul
	game.recoil_pitch = clampf(float(game.recoil_pitch) + rp * 1.4, -0.14, 0.16)
	game.pitch = clampf(float(game.pitch) + rp * 0.55, -1.16, 0.71)
	game.yaw = wrapf(float(game.yaw) + br.rng.randf_range(-ry, ry), -PI, PI)
	game.shake = maxf(float(game.shake), minf(0.14, rp * 2.6))
	if game.hero:
		game.hero.recoil = maxf(float(game.hero.recoil), minf(1.0, rp * 24.0))
		if not game.prone:
			game.hero.rotation.y = lerp_angle(game.hero.rotation.y, game.yaw, 0.65)
	if not is_sup and game.world.life and game.world.life.visible:
		game.world.life.disturb(game.hero.position, 42.0, "shot", game.fx, game.sound)
	if int(entry.get("mag", 0)) <= 0 and inv.can_reload(br.br_catalog):
		start_reload(br)
	return true


static func _melee_slash(br: Node, cfg: Dictionary) -> bool:
	var game = br.game
	br.fire_cd = 60.0 / maxf(60.0, float(cfg.get("rpm", 135.0)))
	if game.sound: game.sound.play("blade", -9.0, 1.12)
	if game.hero: game.hero.recoil = 0.85
	var origin: Vector3 = game.hero.position + Vector3.UP * 1.25
	var fwd := Vector3(-sin(game.yaw), 0.0, -cos(game.yaw)).normalized()
	br._pending_kill_weapon = String(cfg.get("name", "战术短刃"))
	for foe in game.duel.foes.duplicate():
		if not is_instance_valid(foe) or foe.hp <= 0.0: continue
		var d: float = foe.center().distance_to(origin)
		if d <= float(cfg.get("range_m", 2.8)) + 0.6 and (foe.center() - origin).normalized().dot(fwd) > 0.25:
			var dmg := float(cfg.get("damage", 55.0))
			game.duel.damage(foe, dmg, "d8f6ff", Vector3.INF, -1)
			if game.sound: game.sound.play("hit", -8.0, 1.15)
	br._pending_kill_weapon = ""
	return true


static func _raycast_br_foes(br: Node, origin: Vector3, dir: Vector3, max_dist: float) -> Dictionary:
	var game = br.game
	var best_t := max_dist
	var best_foe = null
	var best_head := false
	var best_pt := origin + dir * max_dist
	for foe in game.duel.foes:
		if not is_instance_valid(foe) or foe.hp <= 0.0 or not foe.visible:
			continue
		var head_p: Vector3 = foe.head_pos()
		var body_p: Vector3 = foe.center()
		for pair in [[head_p, 0.24, true], [body_p, 0.44, false]]:
			var c: Vector3 = pair[0]
			var r: float = float(pair[1])
			var to_c := c - origin
			var proj := to_c.dot(dir)
			if proj <= 0.4 or proj >= best_t:
				continue
			var closest := origin + dir * proj
			if closest.distance_squared_to(c) <= r * r:
				if game.duel.unobstructed(origin, closest):
					best_t = proj
					best_foe = foe
					best_head = bool(pair[2])
					best_pt = closest
	if best_foe != null:
		return {"hit": true, "foe": best_foe, "head": best_head, "point": best_pt}
	# Sample terrain intersection for crisp dust impact & tracer termination
	var world: Island = game.world
	var step := 2.4
	var dist := 2.0
	while dist < minf(max_dist, 160.0):
		var p := origin + dir * dist
		var gh := world.height(Vector2(p.x, p.z))
		if p.y <= gh:
			return {"hit": false, "terrain": true, "point": Vector3(p.x, gh + 0.05, p.z)}
		dist += step
	return {"hit": false, "terrain": false, "point": origin + dir * minf(max_dist, 110.0)}


static func begin_cook(br: Node) -> bool:
	var game = br.game
	if not br.active or br.dropping or game.driving or game.boating or game.swimming or br.inventory_open:
		return false
	var inv: CoreBRInventory = br.inv
	# Pressing Shift+G anytime (or G while C4 is selected) remotely detonates all planted C4!
	if not br.planted_c4s.is_empty() and (game.keys.has(KEY_SHIFT) or inv.active_bomb == "c4"):
		detonate_all_c4(br)
		return true
	if int(inv.bombs.get(inv.active_bomb, 0)) <= 0:
		inv.cycle_bomb(1)
		if int(inv.bombs.get(inv.active_bomb, 0)) <= 0:
			game.stunt_toast = "战术投掷物已耗尽"
			game.stunt_toast_time = 1.6; game.stunt_toast_col = Color("ff8c6a")
			return false
	br.heal_cast = 0.0
	br.reload_t = 0.0
	br.cook_active = true
	var tcfg: Dictionary = br.br_catalog.get("throwables", {}).get(inv.active_bomb, {})
	br.cook_t = float(tcfg.get("fuse", 3.4)) if bool(tcfg.get("cookable", false)) else 0.0
	br.cook_max = br.cook_t
	inv.active_slot = 5
	sync_hero_loadout(br)
	if game.sound:
		game.sound.play("click", -12.0, 1.35) # Pin pull click!
	_update_throw_arc(br)
	return true


static func release_cook_throw(br: Node) -> bool:
	if not br.cook_active:
		return false
	br.cook_active = false
	hide_throw_arc(br)
	if br.game.hero:
		br.game.hero.cook_blend = 0.0
	var kind: String = br.inv.active_bomb
	var tcfg: Dictionary = br.br_catalog.get("throwables", {}).get(kind, {})
	var cooked_sec: float = (float(tcfg.get("fuse", 3.4)) - float(br.cook_t)) if bool(tcfg.get("cookable", false)) else 0.0
	return throw_bomb_kind(br, kind, maxf(0.0, cooked_sec))


static func throw_bomb_kind(br: Node, kind: String, cooked_sec := 0.0) -> bool:
	var game = br.game
	if not br.active or game.driving or br.dropping:
		return false
	var inv: CoreBRInventory = br.inv
	if not inv.consume_bomb(kind):
		game.stunt_toast = "该类战术弹已耗尽"
		game.stunt_toast_time = 1.5; game.stunt_toast_col = Color("ff8c6a")
		return false
	br.heal_cast = 0.0
	var aim_dir: Vector3 = -game.camera.global_basis.z.normalized()
	var origin: Vector3 = _live_throw_hand_origin(br, aim_dir)
	var throw_spd := 14.5 if kind == "c4" else (21.0 if kind == "molotov" else 23.5)
	var up_boost := 4.4 if kind == "c4" else 6.6
	var vel: Vector3 = aim_dir * throw_spd + Vector3.UP * up_boost
	var node: Node3D = br.art.node(br.root_props, origin)
	var sc_res: PackedScene = FRAG_GLB
	if kind == "flash": sc_res = FLASH_GLB
	elif kind == "molotov": sc_res = MOLOTOV_GLB
	elif kind == "c4": sc_res = C4_GLB
	var gn := sc_res.instantiate() as Node3D
	gn.name = "BRBomb_" + kind
	gn.scale = Vector3.ONE * (1.28 if kind in ["molotov", "c4"] else 1.35)
	if kind == "smoke":
		var smat := AvatarTacticalRig._get_tier_mat("br_smoke_throw", Color("36b8cc"), 0.36, 0.38)
		for mn in gn.find_children("*", "MeshInstance3D", true, false):
			var mi := mn as MeshInstance3D
			if mi and mi.mesh:
				for s in mi.mesh.get_surface_count():
					if s == 0: mi.set_surface_override_material(s, smat)
	node.add_child(gn)
	var tcfg: Dictionary = br.br_catalog.get("throwables", {}).get(kind, {})
	var base_fuse := float(tcfg.get("fuse", 2.0))
	var rem_fuse := maxf(0.18, base_fuse - cooked_sec) if base_fuse > 0.0 else 99.0
	br.active_nades.append({
		"node": node, "pos": origin, "vel": vel,
		"fuse": rem_fuse, "smoke": kind == "smoke", "kind": kind, "bounces": 0,
	})
	if game.sound: game.sound.play("dash", -12.0, 1.35)
	if game.hero and game.hero.has_method("trigger_throw"):
		game.hero.trigger_throw()
	var nm := String(tcfg.get("name", kind))
	var hint_s := "已投掷 %s!" % nm
	if kind == "frag" and cooked_sec > 0.5:
		hint_s = "瞬爆雷出手!! 剩余 %.1fs 引爆!" % rem_fuse
	elif kind == "c4":
		hint_s = "遥控 C4 已掷出 · 贴附后按 G 远程引爆!"
	elif kind == "molotov":
		hint_s = "燃烧瓶出手 · 落地即燃起持续火海!"
	elif kind == "flash":
		hint_s = "闪光震爆弹已掷出 · 致盲敌方 3.8 秒!"
	game.stunt_toast = hint_s
	game.stunt_toast_time = 2.0
	game.stunt_toast_col = Color(String(tcfg.get("color", "ff9e58")))
	sync_hero_loadout(br)
	return true


static func _ensure_throw_arc(br: Node) -> Node3D:
	if is_instance_valid(br.throw_arc_root):
		return br.throw_arc_root
	if _arc_dot_mesh == null:
		# Sleek luminous 3D dashed parabolic trajectory segments (unmistakably readable from hand to impact ring!)
		_arc_dot_mesh = CylinderMesh.new()
		_arc_dot_mesh.top_radius = 0.042; _arc_dot_mesh.bottom_radius = 0.042; _arc_dot_mesh.height = 1.0
		_arc_dot_mesh.radial_segments = 8
	if _arc_ring_mesh == null:
		_arc_ring_mesh = CylinderMesh.new()
		_arc_ring_mesh.top_radius = 0.92; _arc_ring_mesh.bottom_radius = 0.92; _arc_ring_mesh.height = 0.06
		_arc_ring_mesh.cap_top = false; _arc_ring_mesh.cap_bottom = false
		_arc_ring_mesh.radial_segments = 32
	if _arc_mat == null:
		_arc_mat = StandardMaterial3D.new()
		_arc_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_arc_mat.albedo_color = Color(0.28, 0.98, 1.0, 0.96)
		_arc_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_arc_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var root := Node3D.new()
	root.name = "BRThrowArcPreview"
	br.root_props.add_child(root)
	var dots: Array[MeshInstance3D] = []
	for i in 26:
		var mi := MeshInstance3D.new()
		mi.mesh = _arc_dot_mesh
		mi.material_override = _arc_mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(mi)
		dots.append(mi)
	var ring := MeshInstance3D.new()
	ring.name = "ImpactRing"
	ring.mesh = _arc_ring_mesh
	ring.material_override = _arc_mat
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(ring)
	root.set_meta("dots", dots)
	root.set_meta("ring", ring)
	br.throw_arc_root = root
	return root


static func hide_throw_arc(br: Node) -> void:
	if is_instance_valid(br.throw_arc_root):
		br.throw_arc_root.visible = false


static func _live_throw_hand_origin(br: Node, aim_dir: Vector3) -> Vector3:
	var game = br.game
	var h: Node3D = game.hero.get_node_or_null("BRTacticalWeaponHolder") as Node3D if is_instance_valid(game.hero) else null
	if is_instance_valid(h) and h.visible:
		return h.global_position
	var eye_off := 0.62 if game.prone else (1.18 if game.crouching else 1.56)
	return game.hero.position + Vector3.UP * eye_off + game.camera.global_basis.x.normalized() * 0.26 + aim_dir * 0.35


static func _update_throw_arc(br: Node) -> void:
	var game = br.game
	if not is_instance_valid(br.root_props):
		return
	var root := _ensure_throw_arc(br)
	root.visible = true
	var kind: String = br.inv.active_bomb
	if _arc_mat:
		_arc_mat.albedo_color = Color(0.26, 0.98, 1.0, 0.96) if kind in ["frag", "molotov", "c4"] else Color(1.0, 0.92, 0.42, 0.96)
	var aim_dir: Vector3 = -game.camera.global_basis.z.normalized()
	# Anchor segment #0 DIRECTLY to the live 3D grenade held in Hero's raised right hand (0mm detachment even during Q/E lean!)
	var p: Vector3 = _live_throw_hand_origin(br, aim_dir)
	var spd := 14.5 if kind == "c4" else (21.0 if kind == "molotov" else 23.5)
	var v: Vector3 = aim_dir * spd + Vector3.UP * (4.8 if kind == "c4" else 6.8)
	var dots: Array = root.get_meta("dots")
	var ring: MeshInstance3D = root.get_meta("ring")
	var hit_p := p
	var landed := false
	var step_dt := 0.048
	var world: Island = game.world
	for i in dots.size():
		var mi: MeshInstance3D = dots[i]
		if landed:
			mi.visible = false
			continue
		var p_prev := p
		v.y -= 20.5 * step_dt
		p += v * step_dt
		var gh := maxf(world.height(Vector2(p.x, p.z)), world.deck_height(Vector2(p.x, p.z), p.y + 0.5))
		var seg_end := p
		if p.y <= gh + 0.08:
			seg_end = Vector3(p.x, gh + 0.08, p.z)
			hit_p = seg_end
			landed = true
		else:
			hit_p = p
		var delta := seg_end - p_prev
		var slen := delta.length()
		if slen > 0.02:
			mi.visible = true
			mi.position = (p_prev + seg_end) * 0.5
			mi.basis = br.art.from_y(delta / slen)
			mi.scale = Vector3(1.0, slen * 0.72, 1.0)
		else:
			mi.visible = false
	ring.position = hit_p + Vector3.UP * 0.06


static func spawn_molotov_fire(br: Node, pos: Vector3) -> void:
	var game = br.game
	if not is_instance_valid(br.root_props):
		return
	if _unit_sphere == null:
		_unit_sphere = SphereMesh.new()
		_unit_sphere.radius = 1.0; _unit_sphere.height = 1.75
		_unit_sphere.radial_segments = 14; _unit_sphere.rings = 8
	if _molo_fire_mats.is_empty():
		for fi in 3:
			var fm := ShaderMaterial.new()
			fm.shader = EXPLOSION_SHADER
			fm.set_shader_parameter("soot_mode", 0.0)
			fm.set_shader_parameter("intensity", 2.25)
			fm.set_shader_parameter("seed_offset", float(fi) * 5.9 + 2.3)
			_molo_fire_mats.append(fm)
	if _molo_soot_mats.is_empty():
		for si in 3:
			var sm := ShaderMaterial.new()
			sm.shader = EXPLOSION_SHADER
			sm.set_shader_parameter("soot_mode", 1.0)
			sm.set_shader_parameter("seed_offset", float(si) * 6.3 + 1.9)
			_molo_soot_mats.append(sm)
	if _molo_scorch_mat == null:
		_molo_scorch_mat = ShaderMaterial.new()
		_molo_scorch_mat.shader = SCORCH_SHADER
	if _molo_scorch_mesh == null:
		_molo_scorch_mesh = PlaneMesh.new()
		_molo_scorch_mesh.size = Vector2(6.8, 6.8)
	var root := Node3D.new()
	root.name = "BRMolotovFirePool"
	root.position = pos
	br.root_props.add_child(root)
	var sc := MeshInstance3D.new()
	sc.mesh = _molo_scorch_mesh
	sc.material_override = _molo_scorch_mat
	sc.position = Vector3(0.0, 0.035, 0.0)
	sc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(sc)
	var lt := OmniLight3D.new()
	lt.light_color = Color(1.0, 0.48, 0.12)
	lt.light_energy = 4.6
	lt.omni_range = 9.5
	lt.distance_fade_enabled = true; lt.distance_fade_begin = 42.0; lt.distance_fade_length = 18.0
	lt.position = Vector3(0.0, 0.85, 0.0)
	root.add_child(lt)
	var lobes: Array[MeshInstance3D] = []
	var offsets := [
		[Vector3(0.0, 0.42, 0.0), Vector3(0.88, 0.82, 0.82)],
		[Vector3(1.32, 0.34, 0.58), Vector3(0.68, 0.68, 0.64)],
		[Vector3(-1.24, 0.36, 0.72), Vector3(0.72, 0.66, 0.68)],
		[Vector3(1.08, 0.32, -1.06), Vector3(0.64, 0.62, 0.62)],
		[Vector3(-1.18, 0.34, -0.94), Vector3(0.66, 0.64, 0.64)],
		[Vector3(0.18, 0.28, 1.72), Vector3(0.56, 0.54, 0.54)],
		[Vector3(-0.32, 0.28, -1.64), Vector3(0.56, 0.54, 0.54)],
		[Vector3(1.88, 0.26, -0.18), Vector3(0.52, 0.48, 0.48)],
		[Vector3(-1.82, 0.26, 0.16), Vector3(0.52, 0.48, 0.48)],
	]
	for idx in offsets.size():
		var mi := MeshInstance3D.new()
		mi.mesh = _unit_sphere
		mi.material_override = _molo_fire_mats[idx % _molo_fire_mats.size()]
		mi.position = offsets[idx][0]
		mi.scale = offsets[idx][1]
		mi.rotation = Vector3(0.0, float(idx) * 0.9, 0.0)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(mi)
		lobes.append(mi)
	# Organic dark gasoline smoke wisps rising above the burning pool (grounds flames naturally!)
	var soot_spots := [
		[Vector3(0.1, 1.18, 0.05), Vector3(1.05, 0.88, 0.98)],
		[Vector3(-0.95, 0.98, 0.52), Vector3(0.84, 0.72, 0.80)],
		[Vector3(0.92, 0.96, -0.48), Vector3(0.82, 0.70, 0.78)],
		[Vector3(0.05, 1.65, -0.25), Vector3(0.92, 0.76, 0.88)],
	]
	for si in soot_spots.size():
		var smi := MeshInstance3D.new()
		smi.mesh = _unit_sphere
		smi.material_override = _molo_soot_mats[si % _molo_soot_mats.size()]
		smi.position = soot_spots[si][0]
		smi.scale = soot_spots[si][1]
		smi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(smi)
	br.molotov_fires.append({"node": root, "pos": pos, "life": 9.5, "max_life": 9.5, "dmg_acc": 0.0, "light": lt, "lobes": lobes})
	if game.fx:
		game.fx.burst(pos + Vector3.UP * 0.35, "ff6a22", 20, 1.45)
	if game.sound:
		game.sound.play("break", -7.0, 1.25)
		game.sound.play("flare", -9.0, 0.72)
	br.push_feed("莫洛托夫燃烧瓶炸裂 · 形成 9.5 秒火焰封锁带!", Color("ff7838"))


static func detonate_flashbang(br: Node, pos: Vector3) -> void:
	var game = br.game
	if game.fx:
		game.fx.burst(pos + Vector3.UP * 0.5, "fffbe0", 28, 2.2)
		game.fx.pulse(pos + Vector3.UP * 0.3, "ffffff", 16.0, Vector3.UP)
	if game.sound:
		game.sound.play("break", -6.0, 1.55)
	var blinded_n := 0
	for foe in game.duel.foes:
		if not is_instance_valid(foe) or foe.hp <= 0.0: continue
		var d: float = foe.head_pos().distance_to(pos)
		if d <= 16.5 and game.duel.unobstructed(pos + Vector3.UP * 0.35, foe.head_pos()):
			foe.stagger = maxf(float(foe.stagger), 3.8)
			foe.broken = maxf(float(foe.broken), 3.8)
			blinded_n += 1
	var cam_p: Vector3 = game.camera.global_position
	var cam_f: Vector3 = -game.camera.global_basis.z.normalized()
	var d_p := cam_p.distance_to(pos)
	if d_p <= 16.0 and game.duel.unobstructed(pos + Vector3.UP * 0.35, cam_p):
		var look_dot := cam_f.dot((pos - cam_p).normalized())
		if look_dot > 0.15:
			var str_f := clampf((1.0 - d_p / 16.5) * lerpf(0.45, 1.0, look_dot), 0.25, 1.0)
			br.flash_blind = maxf(float(br.flash_blind), str_f * 2.8)
			if game.sound: game.sound.play("cs_flash_ring", -8.0, 1.0)
	if blinded_n > 0:
		game.stunt_toast = "闪光震爆生效 · 致盲 %d 名对手 3.8 秒!" % blinded_n
		game.stunt_toast_time = 2.0; game.stunt_toast_col = Color("fff2a8")


static func stick_c4_charge(br: Node, pos: Vector3, normal: Vector3, attach_car: bool) -> void:
	var game = br.game
	if not is_instance_valid(br.root_props):
		return
	var node := Node3D.new()
	node.name = "BRPlantedC4"
	node.position = pos
	if normal.length_squared() > 0.1:
		node.basis = br.art.from_y(normal.normalized())
	br.root_props.add_child(node)
	var c4_i := C4_GLB.instantiate() as Node3D
	c4_i.scale = Vector3.ONE * 1.25
	node.add_child(c4_i)
	if _c4_led_mesh == null:
		_c4_led_mesh = SphereMesh.new(); _c4_led_mesh.radius = 0.045; _c4_led_mesh.height = 0.09
	if _c4_led_mat == null:
		_c4_led_mat = StandardMaterial3D.new()
		_c4_led_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_c4_led_mat.albedo_color = Color("ff2828")
	var led := MeshInstance3D.new()
	led.mesh = _c4_led_mesh; led.material_override = _c4_led_mat
	led.position = Vector3(0.0, 0.10, 0.0)
	node.add_child(led)
	var car_local := Vector3.ZERO
	if attach_car and is_instance_valid(game.car):
		car_local = game.car.global_transform.affine_inverse() * pos
	br.planted_c4s.append({"node": node, "pos": pos, "led": led, "beep_t": 0.4, "on_car": attach_car, "car_local": car_local})
	if game.sound:
		game.sound.play("cs_c4_beep", -8.0, 1.0)
	if attach_car:
		game.stunt_toast = "C4 已贴附载具! 按 G 随时遥控引爆"
		game.stunt_toast_time = 2.0; game.stunt_toast_col = Color("ff4c48")


static func detonate_all_c4(br: Node) -> int:
	if br.planted_c4s.is_empty():
		return 0
	var game = br.game
	var cnt: int = (br.planted_c4s as Array).size()
	var list: Array = (br.planted_c4s as Array).duplicate()
	br.planted_c4s.clear()
	br._pending_kill_weapon = "遥控贴附 C4"
	for entry in list:
		var pos: Vector3 = entry.pos
		if is_instance_valid(entry.node):
			(entry.node as Node3D).queue_free()
		var plume := RoyaleLootFX.spawn_explosion_plume(br, pos)
		if is_instance_valid(plume.node):
			(plume.node as Node3D).scale = Vector3.ONE * 1.42
		br.active_plumes.append(plume)
		if game.fx:
			game.fx.burst(pos + Vector3.UP * 0.7, "ff5c24", 46, 2.8)
			game.fx.pulse(pos + Vector3.UP * 0.25, "ff4a32", 18.0, Vector3.UP)
		if game.sound:
			game.sound.play("break", -4.0, 0.48)
			game.sound.play("blast", -5.0, 0.65)
		if pos.distance_to(game.focus()) < 34.0:
			game.shake = maxf(float(game.shake), 0.36)
		for foe in game.duel.foes.duplicate():
			if not is_instance_valid(foe) or foe.hp <= 0.0: continue
			var d: float = foe.center().distance_to(pos)
			if d < 15.0 and game.duel.unobstructed(pos + Vector3.UP * 0.45, foe.center()):
				var fall := clampf(1.0 - d / 16.0, 0.35, 1.0)
				var dmg := 165.0 * fall
				game.duel.damage(foe, dmg, "ff4838", Vector3.INF, -1)
		if bool(entry.get("on_car", false)) and is_instance_valid(game.car) and not br.car_wrecked:
			br._explode_vehicle()
		var p_tgt: Vector3 = game.hero.position + Vector3.UP * 1.0
		var dp := p_tgt.distance_to(pos)
		if dp < 12.0 and not game.driving and game.invulnerable <= 0.0 and game.duel.unobstructed(pos + Vector3.UP * 0.45, p_tgt):
			var rem: float = br.absorb_damage(82.0 * clampf(1.0 - dp / 12.5, 0.2, 1.0), false)
			game.hp = maxf(0.0, game.hp - rem)
			game.red_edge = maxf(float(game.red_edge), 0.6)
			if game.hp <= 0.0:
				br.on_player_down("遥控贴附 C4")
	br._pending_kill_weapon = ""
	br.push_feed("遥控引爆 %d 枚 C4 炸药 · 震撼爆破!" % cnt, Color("ff5c4c"))
	return cnt


static func use_heal_item(br: Node, kind := "auto") -> bool:
	var game = br.game
	if not br.active or game.driving or game.boating or game.swimming or game.gliding or br.dropping or br.fire_held:
		return false
	if br.heal_cast > 0.0:
		return false
	var inv: CoreBRInventory = br.inv
	var pick := kind
	if pick == "auto":
		if game.hp < 50.0 and inv.medkits > 0: pick = "medkit"
		elif game.hp < 82.0 and inv.first_aids > 0: pick = "first_aid"
		elif game.hp < 98.0 and inv.bandages > 0: pick = "bandage"
		elif inv.energy_drinks > 0 and inv.boost < 85.0: pick = "energy_drink"
		elif inv.medkits > 0 and (game.hp < 99.5 or br.shield < br.max_shield - 0.5): pick = "medkit"
		elif inv.first_aids > 0 and (game.hp < 99.5 or br.shield < br.max_shield - 0.5): pick = "first_aid"
		else:
			game.stunt_toast = "生命与能量已满或无可用药品"
			game.stunt_toast_time = 1.6; game.stunt_toast_col = Color("84ffeb")
			return false
	var have := 0
	var cast_s := 2.0
	match pick:
		"bandage": have = inv.bandages; cast_s = 1.25
		"first_aid": have = inv.first_aids; cast_s = 2.0
		"medkit": have = inv.medkits; cast_s = 2.8
		"energy_drink": have = inv.energy_drinks; cast_s = 1.35
	if have <= 0:
		game.stunt_toast = "该医疗物品已耗尽"
		game.stunt_toast_time = 1.6; game.stunt_toast_col = Color("ff8c6a")
		return false
	br.active_heal_kind = pick
	br.heal_total = cast_s
	br.heal_cast = cast_s
	br.reload_t = 0.0
	br.cook_active = false
	hide_throw_arc(br)
	if game.sound: game.sound.play("orb", -12.0, 1.15)
	return true


static func complete_heal_item(br: Node) -> void:
	var game = br.game
	var inv: CoreBRInventory = br.inv
	var pick := String(br.active_heal_kind)
	if pick.is_empty(): pick = "first_aid"
	match pick:
		"bandage":
			inv.bandages = maxi(0, inv.bandages - 1)
			game.hp = minf(100.0, game.hp + 25.0)
			game.stunt_toast = "绷带包扎完成 · 生命 +25"
		"first_aid":
			inv.first_aids = maxi(0, inv.first_aids - 1)
			game.hp = minf(100.0, game.hp + 75.0)
			inv.vest_hp = minf(CoreBRInventory.VEST_MAX[maxi(1, inv.vest_tier)], inv.vest_hp + 45.0)
			game.stunt_toast = "急救包使用完成 · 生命 +75 / 防弹插板 +45"
		"medkit":
			inv.medkits = maxi(0, inv.medkits - 1)
			game.hp = 100.0
			if inv.vest_tier > 0: inv.vest_hp = CoreBRInventory.VEST_MAX[inv.vest_tier]
			if inv.helmet_tier > 0: inv.helmet_hp = CoreBRInventory.HELMET_MAX[inv.helmet_tier]
			game.stunt_toast = "全能医疗箱完成 · 生命 100% / 头甲全满!"
		"energy_drink":
			inv.energy_drinks = maxi(0, inv.energy_drinks - 1)
			inv.boost = minf(100.0, inv.boost + 45.0)
			game.stunt_toast = "能量饮料喝完 · 能量条 +45 (持续自动回血!)"
	br.active_heal_kind = ""
	sync_hero_loadout(br)
	if game.hero and game.hero.has_method("trigger_consume"):
		game.hero.trigger_consume()
	if game.fx: game.fx.pulse(game.hero.position + Vector3.UP * 0.4, "68ffce", 5.5, Vector3.UP)
	if game.sound: game.sound.play("upgrade", -9.0, 1.15)
	game.stunt_toast_time = 2.2; game.stunt_toast_col = Color("6effcc")


static func tick_combat(br: Node, dt: float, world: Island) -> void:
	var game = br.game
	br.fire_cd = maxf(0.0, float(br.fire_cd) - dt)
	br.flash_blind = maxf(0.0, float(br.flash_blind) - dt * 1.15)

	# PUBG Energy Boost passive HP regeneration!
	if br.inv.boost > 0.0 and game.hp > 0.0:
		var regen := 4.2 if br.inv.boost >= 60.0 else 2.2
		game.hp = minf(100.0, game.hp + regen * dt)
		br.inv.boost = maxf(0.0, br.inv.boost - 1.6 * dt)

	# Sync active weapon visibility when entering/leaving vehicles or water
	sync_hero_loadout(br)

	# Auto-fire while Left Mouse held on full-auto firearms
	var inv_t: CoreBRInventory = br.inv
	if br.fire_held and br.fire_cd <= 0.0 and br.reload_t <= 0.0 and not br.dropping and not br.inventory_open:
		var cfg: Dictionary = inv_t.active_weapon_cfg(br.br_catalog)
		if bool(cfg.get("auto", false)) and inv_t.active_slot in [1, 2, 3]:
			fire_once(br)

	# Real staged Reload progression + 3P left-hand mag swap
	if br.reload_t > 0.0:
		if game.driving or game.boating or game.swimming or br.dropping:
			br.reload_t = 0.0
			if game.hero: game.hero.reload_blend = 0.0
		else:
			br.reload_t = maxf(0.0, float(br.reload_t) - dt)
			var u := 1.0 - clampf(float(br.reload_t) / maxf(0.1, float(br.reload_total)), 0.0, 1.0)
			if game.hero: game.hero.reload_blend = u
			if br.reload_sfx_stage < 1 and u >= 0.58:
				br.reload_sfx_stage = 1
				if game.sound: game.sound.play("cs_mag_in", -10.0, 1.0)
			elif br.reload_sfx_stage < 2 and u >= 0.84:
				br.reload_sfx_stage = 2
				if game.sound: game.sound.play("cs_bolt_rack", -10.0, 1.0)
			if br.reload_t <= 0.0:
				var loaded: int = inv_t.finish_reload(br.br_catalog)
				if game.hero: game.hero.reload_blend = 0.0
				if loaded > 0:
					game.stunt_toast = "换弹完成 (+%d 发)" % loaded
					game.stunt_toast_time = 1.2; game.stunt_toast_col = Color("84ffeb")
	elif game.hero and float(game.hero.reload_blend) > 0.001:
		game.hero.reload_blend = 0.0

	# Grenade Cook countdown + live 3D Parabolic Arc Preview
	if br.cook_active:
		if game.driving or game.boating or game.swimming or br.dropping:
			br.cook_active = false
			hide_throw_arc(br)
			if game.hero: game.hero.cook_blend = 0.0
		else:
			if game.hero: game.hero.cook_blend = 1.0
			_update_throw_arc(br)
			if br.cook_max > 0.0:
				br.cook_t = maxf(0.0, float(br.cook_t) - dt)
				if br.cook_t <= 0.0:
					# Overcooked! Detonates right in hand!
					br.cook_active = false
					hide_throw_arc(br)
					if game.hero: game.hero.cook_blend = 0.0
					var k: String = br.inv.active_bomb
					br.inv.consume_bomb(k)
					if k == "flash": detonate_flashbang(br, game.hero.position + Vector3.UP * 1.2)
					else: RoyaleLootFX.detonate_nade(br, {"pos": game.hero.position + Vector3.UP * 0.6, "smoke": false, "node": null})
					sync_hero_loadout(br)
	elif game.hero and float(game.hero.cook_blend) > 0.001:
		game.hero.cook_blend = lerpf(float(game.hero.cook_blend), 0.0, minf(1.0, dt * 12.0))

	# Tick special airborne bombs (Molotov impact shatter, Flashbang burst, C4 sticky attach)
	_tick_special_nades(br, dt, world)
	_tick_molotov_fires(br, dt)
	_tick_planted_c4s(br, dt)


static func _tick_special_nades(br: Node, dt: float, world: Island) -> void:
	var game = br.game
	for i in range(br.active_nades.size() - 1, -1, -1):
		var nd: Dictionary = br.active_nades[i]
		var kind := String(nd.get("kind", "smoke" if bool(nd.get("smoke", false)) else "frag"))
		if kind in ["frag", "smoke"]:
			continue # Handled by RoyaleLootFX.tick_nades_and_smokes!
		nd.fuse = float(nd.fuse) - dt
		var pos: Vector3 = nd.pos
		var vel: Vector3 = nd.vel
		var n: Node3D = nd.node
		if not is_instance_valid(n):
			br.active_nades.remove_at(i); continue
		vel.y -= 20.5 * dt
		var prev_p := pos
		pos += vel * dt
		var p2 := Vector2(pos.x, pos.z)
		var land_h := maxf(world.height(p2), world.deck_height(p2, maxf(prev_p.y, pos.y) + 0.5))
		var wall_hit := world.blocked(p2, pos.y, 0.16)
		var car_hit: bool = (kind == "c4" and is_instance_valid(game.car) and bool(game.car.visible) and not bool(br.car_wrecked) and pos.distance_to(game.car.position + Vector3.UP * 0.9) < 2.2)
		var ground_hit := pos.y <= land_h + 0.12
		if kind == "molotov" and (ground_hit or wall_hit):
			var hit_pos := Vector3(pos.x, maxf(pos.y, land_h + 0.02), pos.z)
			n.queue_free()
			br.active_nades.remove_at(i)
			spawn_molotov_fire(br, hit_pos)
			continue
		if kind == "c4" and (car_hit or ground_hit or wall_hit):
			var stick_p := Vector3(pos.x, maxf(pos.y, land_h + 0.04), pos.z)
			var stick_n := Vector3.UP if ground_hit else (prev_p - pos).normalized()
			n.queue_free()
			br.active_nades.remove_at(i)
			stick_c4_charge(br, stick_p, stick_n, car_hit)
			continue
		if ground_hit:
			pos.y = land_h + 0.12
			vel = vel.bounce(world.slope(p2).normalized()) * 0.52
		elif wall_hit:
			pos.x = prev_p.x; pos.z = prev_p.z; vel.x *= -0.45; vel.z *= -0.45
		nd.pos = pos; nd.vel = vel
		n.position = pos
		n.rotation += Vector3(6.2, 4.5, 5.0) * dt
		if kind == "molotov" and game.fx and randf() < 0.45:
			game.fx.burst(pos, "ff8432", 1, 0.25)
		if kind == "flash" and float(nd.fuse) <= 0.0:
			n.queue_free()
			br.active_nades.remove_at(i)
			detonate_flashbang(br, pos)


static func _tick_molotov_fires(br: Node, dt: float) -> void:
	var game = br.game
	for i in range(br.molotov_fires.size() - 1, -1, -1):
		var mf: Dictionary = br.molotov_fires[i]
		mf.life = float(mf.life) - dt
		var root: Node3D = mf.node
		if not is_instance_valid(root) or float(mf.life) <= 0.0:
			if is_instance_valid(root): root.queue_free()
			br.molotov_fires.remove_at(i)
			continue
		var fade := clampf(float(mf.life) / 1.4, 0.0, 1.0)
		var lt: OmniLight3D = mf.light
		if is_instance_valid(lt):
			lt.light_energy = (4.6 + sin(br.elapsed * 18.0 + float(i)) * 1.1) * fade
		var lobes: Array = mf.lobes
		for li in lobes.size():
			var lmi: MeshInstance3D = lobes[li]
			if is_instance_valid(lmi):
				var pulse := 0.88 + 0.22 * sin(br.elapsed * 13.0 + float(li) * 1.7)
				lmi.scale.y = maxf(0.15, (0.95 if li == 0 else 0.78) * pulse * fade)
		mf.dmg_acc = float(mf.dmg_acc) + dt
		if float(mf.dmg_acc) >= 0.35:
			mf.dmg_acc = 0.0
			var fpos: Vector3 = mf.pos
			br._pending_kill_weapon = "莫洛托夫燃烧瓶"
			for foe in game.duel.foes.duplicate():
				if is_instance_valid(foe) and foe.hp > 0.0 and foe.position.distance_to(fpos) <= 4.8 and absf(foe.position.y - fpos.y) <= 2.4 and game.duel.unobstructed(fpos + Vector3.UP * 0.4, foe.center()):
					game.duel.damage(foe, 6.5, "ff5e28", Vector3.INF, -1)
			br._pending_kill_weapon = ""
			if not game.driving and game.hero.position.distance_to(fpos) <= 4.4 and absf(game.hero.position.y - fpos.y) <= 2.4 and game.invulnerable <= 0.0 and game.duel.unobstructed(fpos + Vector3.UP * 0.4, game.hero.position + Vector3.UP * 0.9):
				game.hp = maxf(0.0, game.hp - 5.5)
				game.red_edge = maxf(float(game.red_edge), 0.32)
				if game.hp <= 0.0:
					br.on_player_down("莫洛托夫燃烧瓶")


static func _tick_planted_c4s(br: Node, dt: float) -> void:
	var game = br.game
	for c4 in br.planted_c4s:
		var node: Node3D = c4.node
		if not is_instance_valid(node): continue
		if bool(c4.get("on_car", false)) and is_instance_valid(game.car) and game.car.visible:
			var wp: Vector3 = game.car.global_transform * Vector3(c4.car_local)
			node.position = wp
			c4.pos = wp
		c4.beep_t = float(c4.beep_t) - dt
		var led: MeshInstance3D = c4.led
		if is_instance_valid(led):
			led.visible = float(c4.beep_t) < 0.25
		if float(c4.beep_t) <= 0.0:
			c4.beep_t = 1.15
			if game.sound and Vector3(c4.pos).distance_to(game.focus()) < 45.0:
				game.sound.play_3d("cs_c4_beep", Vector3(c4.pos), -10.0, 1.0, 55.0)


static func cleanup_visuals(br: Node) -> void:
	hide_throw_arc(br)
	if is_instance_valid(br.throw_arc_root):
		br.throw_arc_root.queue_free()
	br.throw_arc_root = null
	for mf in br.molotov_fires:
		if is_instance_valid(mf.get("node", null)):
			(mf.node as Node3D).queue_free()
	br.molotov_fires.clear()
	for c4 in br.planted_c4s:
		if is_instance_valid(c4.get("node", null)):
			(c4.node as Node3D).queue_free()
	br.planted_c4s.clear()
	br.fire_held = false
	br.reload_t = 0.0
	br.cook_active = false
	br.cook_t = 0.0
	br.flash_blind = 0.0
	br.inventory_open = false
	if br.game and is_instance_valid(br.game.hero):
		br.game.hero.reload_blend = 0.0
		br.game.hero.cook_blend = 0.0
		AvatarTacticalRig.sync_visible_gear(br.game.hero, 0, 0, 0)
		AvatarTacticalRig.sync_br_weapon(br.game.hero, "", false)
