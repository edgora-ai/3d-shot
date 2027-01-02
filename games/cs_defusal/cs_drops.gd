class_name CSDrops
extends RefCounted
## Layer 3 Physical Ground Weapon & C4 Drop/Pickup System for CS 5v5 Defusal.
## Replaces C4 teleportation with real tossed 3D props, walk-over auto-pickup,
## E-to-swap primary/secondary, G-to-drop, and LOS-aware dropped C4 radar intel.

const C4_GLB = preload("res://assets/props/c4_charge_pro.glb")
const AK47_GLB = preload("res://assets/weapons/ak47_tactical_pro.glb")
const RIFLE_GLB = preload("res://assets/weapons/rifle_pulse.glb")
const SNIPER_GLB = preload("res://assets/weapons/lance_rail.glb")
const PISTOL_GLB = preload("res://assets/weapons/pistol_sidearm_pro.glb")
const DEAGLE_GLB = preload("res://assets/weapons/deagle_pro.glb")
const SMG_GLB = preload("res://assets/weapons/mp9_smg_pro.glb")

const DROP_GLBS := {
	"ak47": AK47_GLB,
	"galil": AK47_GLB,
	"m4a1": RIFLE_GLB,
	"famas": RIFLE_GLB,
	"awp": SNIPER_GLB,
	"mp9": SMG_GLB,
	"deagle": DEAGLE_GLB,
	"usp": PISTOL_GLB,
	"glock": PISTOL_GLB,
	"c4": C4_GLB,
	"kit": C4_GLB,
}

static var _c4_ring_mat: StandardMaterial3D
static var _c4_ring_mesh: TorusMesh


static func clear_caches() -> void:
	_c4_ring_mat = null
	_c4_ring_mesh = null


static func _spawn_drop_node(parent: Node3D, item_id: String, world_pos: Vector3, yaw: float) -> Node3D:
	var root := Node3D.new()
	root.name = "Drop_" + item_id
	root.position = world_pos
	root.rotation.y = yaw
	parent.add_child(root)
	var scene: PackedScene = DROP_GLBS.get(item_id, RIFLE_GLB)
	var inst := scene.instantiate() as Node3D
	if item_id == "c4" or item_id == "kit":
		var is_kit := item_id == "kit"
		inst.scale = Vector3.ONE * (0.92 if is_kit else 1.18)
		inst.position = Vector3(0.0, 0.05, 0.0)
		if _c4_ring_mat == null:
			_c4_ring_mat = StandardMaterial3D.new()
			_c4_ring_mat.albedo_color = Color("ff9e32")
			_c4_ring_mat.emission_enabled = true
			_c4_ring_mat.emission = Color("ff8c28")
			_c4_ring_mat.emission_energy_multiplier = 2.6
			_c4_ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		if _c4_ring_mesh == null:
			_c4_ring_mesh = TorusMesh.new()
			_c4_ring_mesh.inner_radius = 0.24
			_c4_ring_mesh.outer_radius = 0.29
			_c4_ring_mesh.rings = 16
			_c4_ring_mesh.ring_segments = 8
		var ring := MeshInstance3D.new()
		ring.mesh = _c4_ring_mesh
		if is_kit:
			var km := _c4_ring_mat.duplicate() as StandardMaterial3D
			km.albedo_color = Color("4ee6ff")
			km.emission = Color("4ee6ff")
			ring.material_override = km
		else:
			ring.material_override = _c4_ring_mat
		ring.position = Vector3(0.0, 0.04, 0.0)
		ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(ring)
	else:
		var is_pistol := item_id in ["usp", "glock", "deagle"]
		inst.scale = Vector3.ONE * (1.02 if is_pistol else 0.86)
		inst.rotation_degrees = Vector3(0.0, 0.0, 90.0)
		inst.position = Vector3(0.0, 0.09, 0.0)
	for mn in inst.find_children("*", "MeshInstance3D", true, false):
		(mn as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(inst)
	return root


static func spawn_drop(
	cs: CSMatchState,
	item_id: String,
	local_xz: Vector2,
	local_y: float,
	mag := -1,
	reserve := -1,
	throw_vel := Vector3.ZERO,
	pickup_cd := 0.35
) -> Dictionary:
	if item_id.is_empty() or not DROP_GLBS.has(item_id) or not is_instance_valid(cs.prop_root):
		return {}
	# Prevent duplicate C4 drops on ground
	if item_id == "c4":
		for i in range(cs.dropped_items.size() - 1, -1, -1):
			if String(cs.dropped_items[i].id) == "c4":
				if is_instance_valid(cs.dropped_items[i].node):
					(cs.dropped_items[i].node as Node3D).queue_free()
				cs.dropped_items.remove_at(i)
	var origin: Vector3 = cs.map_data.origin
	var floor_y := CSMapBuilder.floor_height_at(local_xz, local_y + 0.6, 0.28, cs.map_data, 0.5)
	var start_y := maxf(floor_y, local_y)
	var yaw := cs.rng.randf_range(0.0, TAU)
	var node := _spawn_drop_node(cs.prop_root, item_id, origin + Vector3(local_xz.x, start_y, local_xz.y), yaw)
	var wcfg := cs.weapon_cfg(item_id) if item_id != "c4" else {}
	var slot := 8 if item_id == "c4" else int(wcfg.get("slot", 1))
	var entry := {
		"id": item_id,
		"slot": slot,
		"local_xz": local_xz,
		"y": start_y,
		"vel": throw_vel,
		"grounded": throw_vel.length_squared() < 0.04,
		"mag": mag if mag >= 0 else int(wcfg.get("mag_size", 12)),
		"reserve": reserve if reserve >= 0 else int(wcfg.get("reserve_max", 36)),
		"pickup_cd": pickup_cd,
		"spotted_by_ct": false,
		"node": node,
	}
	cs.dropped_items.append(entry)
	# Cap non-C4 weapon drops at 14 so long rounds stay lean on draw calls
	var wep_count := 0
	for d in cs.dropped_items:
		if String(d.id) != "c4": wep_count += 1
	if wep_count > 14:
		for i in cs.dropped_items.size():
			if String(cs.dropped_items[i].id) != "c4":
				if is_instance_valid(cs.dropped_items[i].node):
					(cs.dropped_items[i].node as Node3D).queue_free()
				cs.dropped_items.remove_at(i)
				break
	cs.mark_hud_dirty()
	return entry


static func drop_player_active(cs: CSMatchState) -> bool:
	## G-Key weapon / C4 drop with forward toss impulse!
	if not cs.player_alive or cs.buy_menu_open or cs.map_picker_open:
		return false
	if cs.rules.phase in [CoreDefusalRules.Phase.HALFTIME, CoreDefusalRules.Phase.MATCH_OVER]:
		return false
	var fwd := -cs._aim_basis().z.normalized()
	var toss := Vector3(fwd.x, 0.0, fwd.z).normalized() * 5.8 + Vector3.UP * 2.2
	var drop_xz := cs.player_local_xz + Vector2(fwd.x, fwd.z).normalized() * 0.45
	if cs.active_slot == 8 and cs.player_has_c4:
		cs.player_has_c4 = false
		cs._player_planting = false
		cs._action_hold = false
		spawn_drop(cs, "c4", drop_xz, cs.player_y + 1.05, 0, 0, toss, 0.75)
		if cs.game and cs.game.sound: cs.game.sound.play("click", -10.0, 0.85)
		var next_s := 1 if not String(cs.player_wallet.get("primary", "")).is_empty() else (2 if not String(cs.player_wallet.get("secondary", "")).is_empty() else 3)
		cs.select_slot(next_s)
		cs._show_banner("已丢弃 C4 炸药包", "队友或自己靠近可重新拾取", Color("ffaa42"), 1.6)
		return true
	if cs.active_slot == 1:
		var wid := String(cs.player_wallet.get("primary", ""))
		if wid.is_empty(): return false
		var cur_m := int(cs.ammo_mag.get(wid, 0))
		var cur_r := int(cs.ammo_reserve.get(wid, 0))
		cs.player_wallet["primary"] = ""
		for pi in range(cs._round_purchases.size() - 1, -1, -1):
			if String(cs._round_purchases[pi].get("id", "")) == wid:
				cs._round_purchases.remove_at(pi); break
		spawn_drop(cs, wid, drop_xz, cs.player_y + 1.05, cur_m, cur_r, toss, 0.75)
		if cs.game and cs.game.sound: cs.game.sound.play("click", -10.0, 0.90)
		var next_after_p := 2 if not String(cs.player_wallet.get("secondary", "")).is_empty() else 3
		cs.select_slot(next_after_p)
		return true
	if cs.active_slot == 2:
		var wid2 := String(cs.player_wallet.get("secondary", ""))
		if wid2.is_empty(): return false
		var cur_m2 := int(cs.ammo_mag.get(wid2, 0))
		var cur_r2 := int(cs.ammo_reserve.get(wid2, 0))
		cs.player_wallet["secondary"] = ""
		for pi2 in range(cs._round_purchases.size() - 1, -1, -1):
			if String(cs._round_purchases[pi2].get("id", "")) == wid2:
				cs._round_purchases.remove_at(pi2); break
		spawn_drop(cs, wid2, drop_xz, cs.player_y + 1.05, cur_m2, cur_r2, toss, 0.75)
		if cs.game and cs.game.sound: cs.game.sound.play("click", -10.0, 0.95)
		var has_p := not String(cs.player_wallet.get("primary", "")).is_empty()
		cs.select_slot(1 if has_p else 3)
		return true
	return false


static func drop_on_death(cs: CSMatchState, primary_id: String, has_c4: bool, local_xz: Vector2, local_y: float, mag := -1, reserve := -1, has_kit := false) -> void:
	if has_c4:
		var c4_toss := Vector3(cs.rng.randf_range(-1.4, 1.4), 1.8, cs.rng.randf_range(-1.4, 1.4))
		spawn_drop(cs, "c4", local_xz, local_y + 0.75, 0, 0, c4_toss, 0.25)
		if cs.rules.player_team == CoreDefusalRules.Team.T:
			cs._show_banner("C4 已掉落!", "查看雷达橙色标记 · 前往地面拾取", Color("ffaa42"), 2.4)
	if has_kit:
		var kit_toss := Vector3(cs.rng.randf_range(-1.2, 1.2), 1.5, cs.rng.randf_range(-1.2, 1.2))
		spawn_drop(cs, "kit", local_xz, local_y + 0.65, 0, 0, kit_toss, 0.25)
	if not primary_id.is_empty() and DROP_GLBS.has(primary_id):
		var w_toss := Vector3(cs.rng.randf_range(-2.2, 2.2), 2.1, cs.rng.randf_range(-2.2, 2.2))
		spawn_drop(cs, primary_id, local_xz, local_y + 0.85, mag, reserve, w_toss, 0.25)


static func nearest_pickup_for_player(cs: CSMatchState) -> Dictionary:
	if not cs.player_alive or cs.dropped_items.is_empty():
		return {}
	var best: Dictionary = {}
	var best_d := 2.45
	var p_fwd := Vector2(-sin(cs.player_yaw), -cos(cs.player_yaw))
	for d in cs.dropped_items:
		if float(d.get("pickup_cd", 0.0)) > 0.0:
			continue
		var id := String(d.id)
		if id == "c4" and cs.rules.player_team != CoreDefusalRules.Team.T:
			continue
		if id == "kit" and (cs.rules.player_team != CoreDefusalRules.Team.CT or bool(cs.player_wallet.get("defuse_kit", false))):
			continue
		var dxz: Vector2 = d.local_xz
		var dist := cs.player_local_xz.distance_to(dxz)
		if dist > best_d or absf(cs.player_y - float(d.y)) > 1.35:
			continue
		if dist > 0.55 and p_fwd.dot((dxz - cs.player_local_xz) / dist) < 0.20:
			continue
		best_d = dist
		best = d
	return best


static func try_player_e_pickup(cs: CSMatchState) -> bool:
	## E-key explicit weapon pickup/swap (never triggers while actively planting or defusing!).
	if not cs.player_alive or cs._player_planting or cs._player_defusing:
		return false
	var target := nearest_pickup_for_player(cs)
	if target.is_empty():
		return false
	return _equip_drop_to_player(cs, target, true)


static func _equip_drop_to_player(cs: CSMatchState, drop: Dictionary, allow_swap: bool) -> bool:
	var id := String(drop.id)
	var idx := cs.dropped_items.find(drop)
	if idx < 0:
		return false
	if id == "kit":
		if cs.rules.player_team != CoreDefusalRules.Team.CT or bool(cs.player_wallet.get("defuse_kit", false)):
			return false
		cs.player_wallet["defuse_kit"] = true
		if is_instance_valid(drop.node): (drop.node as Node3D).queue_free()
		cs.dropped_items.remove_at(idx)
		if cs.game and cs.game.sound: cs.game.sound.play("cs_defuse_snip", -9.5, 1.15)
		cs._show_banner("已拾取拆弹器!", "拆弹耗时缩短至 5.0 秒", Color("5ef6ff"), 1.8)
		cs.mark_hud_dirty()
		return true
	if id == "c4":
		if cs.rules.player_team != CoreDefusalRules.Team.T or cs.player_has_c4:
			return false
		cs.player_has_c4 = true
		if is_instance_valid(drop.node): (drop.node as Node3D).queue_free()
		cs.dropped_items.remove_at(idx)
		if cs.game and cs.game.sound: cs.game.sound.play("click", -9.5, 1.30)
		cs._show_banner("已拾取 C4 炸药包", "前往 A / B 包点按 E 安放", Color("ffaa42"), 2.0)
		cs.mark_hud_dirty()
		return true
	var slot := int(drop.slot)
	var w_key := "primary" if slot == 1 else "secondary"
	var cur_id := String(cs.player_wallet.get(w_key, ""))
	if not cur_id.is_empty():
		var same_more_ammo := cur_id == id and (int(drop.mag) + int(drop.reserve)) > (int(cs.ammo_mag.get(cur_id, 0)) + int(cs.ammo_reserve.get(cur_id, 0)))
		if not allow_swap or (cur_id == id and not same_more_ammo):
			return false
		# Swap: drop old weapon at feet
		var old_m := int(cs.ammo_mag.get(cur_id, 0))
		var old_r := int(cs.ammo_reserve.get(cur_id, 0))
		spawn_drop(cs, cur_id, cs.player_local_xz, cs.player_y + 0.85, old_m, old_r, Vector3(0.0, 1.6, 0.0), 0.75)
	cs.player_wallet[w_key] = id
	cs.ammo_mag[id] = int(drop.mag)
	cs.ammo_reserve[id] = int(drop.reserve)
	var rm_idx := cs.dropped_items.find(drop)
	if rm_idx >= 0:
		if is_instance_valid(drop.node): (drop.node as Node3D).queue_free()
		cs.dropped_items.remove_at(rm_idx)
	if cs.game and cs.game.sound: cs.game.sound.play("cs_mag_in", -10.5, 1.15)
	if allow_swap or (slot == 1 and cs.active_slot != 8):
		cs.select_slot(slot)
	cs.mark_hud_dirty()
	return true


static func dropped_c4_entry(cs: CSMatchState) -> Dictionary:
	for d in cs.dropped_items:
		if String(d.id) == "c4":
			return d
	return {}


static func tick_drops(cs: CSMatchState, dt: float) -> Array[Dictionary]:
	var bot_equips: Array[Dictionary] = []
	if cs.dropped_items.is_empty():
		return bot_equips
	var origin: Vector3 = cs.map_data.origin
	for i in range(cs.dropped_items.size() - 1, -1, -1):
		var d: Dictionary = cs.dropped_items[i]
		d["pickup_cd"] = maxf(0.0, float(d.get("pickup_cd", 0.0)) - dt)
		# Physics toss integration until resting cleanly on map floor
		if not bool(d.get("grounded", true)):
			var vel: Vector3 = d.vel
			vel.y -= 18.0 * dt
			var cur_xz: Vector2 = d.local_xz
			var cur_y: float = float(d.y)
			var sl := CSMapBuilder.slide_xz_3d(cur_xz, Vector2(vel.x, vel.z) * dt, cur_y, 0.28, cs.map_data, 0.45, 0.25)
			var next_xz: Vector2 = sl.xz
			var floor_y := CSMapBuilder.floor_height_at(next_xz, cur_y + 0.5, 0.28, cs.map_data, 0.45)
			var next_y := cur_y + vel.y * dt
			if next_y <= floor_y:
				next_y = floor_y
				if absf(vel.y) > 1.4:
					vel.y = -vel.y * 0.28
					vel.x *= 0.55; vel.z *= 0.55
				else:
					vel = Vector3.ZERO
					d["grounded"] = true
			d["local_xz"] = next_xz
			d["y"] = next_y
			d["vel"] = vel
			if is_instance_valid(d.node):
				(d.node as Node3D).position = origin + Vector3(next_xz.x, next_y, next_xz.y)
		# Subtle pulse on dropped C4 marker ring & CT LOS spotting for radar
		if String(d.id) == "c4":
			if is_instance_valid(d.node):
				(d.node as Node3D).rotation.y += dt * 0.85
			if not bool(d.get("spotted_by_ct", false)):
				var c4_eye := Vector3(d.local_xz.x, float(d.y) + 0.25, d.local_xz.y)
				if cs.player_alive and cs.rules.player_team == CoreDefusalRules.Team.CT:
					var pe := Vector3(cs.player_local_xz.x, cs.player_y + cs._eye_h, cs.player_local_xz.y)
					if pe.distance_to(c4_eye) < 42.0:
						var wr := CSMapBuilder.raycast_map(pe, c4_eye, cs.map_data)
						if (not wr.hit or float(wr.dist) >= pe.distance_to(c4_eye) - 0.5) and not CoreTacticalBallistics.ray_blocked_by_smoke(origin + pe, origin + c4_eye, cs.smoke_clouds):
							d["spotted_by_ct"] = true
				for b in cs.bots:
					if bool(b.alive) and bool(b.is_ct):
						var be := Vector3(b.local_xz.x, float(b.get("y", 0.0)) + 1.5, b.local_xz.y)
						if be.distance_to(c4_eye) < 34.0:
							var wr2 := CSMapBuilder.raycast_map(be, c4_eye, cs.map_data)
							if not wr2.hit or float(wr2.dist) >= be.distance_to(c4_eye) - 0.5:
								d["spotted_by_ct"] = true
								break
		if float(d.pickup_cd) > 0.0:
			continue
		# Walk-over auto-pickup for Player (C4 on T-side, or Primary/Secondary when slot is empty!)
		if cs.player_alive:
			var dist_p := cs.player_local_xz.distance_to(Vector2(d.local_xz))
			if dist_p <= 1.50 and absf(cs.player_y - float(d.y)) <= 1.25:
				var did := String(d.id)
				if did == "c4" and cs.rules.player_team == CoreDefusalRules.Team.T and not cs.player_has_c4:
					_equip_drop_to_player(cs, d, false)
					continue
				elif did != "c4":
					var wk := "primary" if int(d.slot) == 1 else "secondary"
					if String(cs.player_wallet.get(wk, "")).is_empty():
						_equip_drop_to_player(cs, d, false)
						continue
		# Walk-over auto-pickup for T-Bots retrieving dropped C4 (and upgrading eco bots to dropped rifles!)
		for b in cs.bots:
			if not bool(b.alive):
				continue
			var bxz: Vector2 = b.local_xz
			if bxz.distance_to(Vector2(d.local_xz)) <= 1.65 and absf(float(b.get("y", 0.0)) - float(d.y)) <= 1.35:
				var did_b := String(d.id)
				if did_b == "c4" and not bool(b.is_ct) and not bool(b.has_c4):
					b["has_c4"] = true
					var cb: Node3D = b.get("c4_back", null) as Node3D
					if is_instance_valid(cb): cb.visible = true
					if is_instance_valid(d.node): (d.node as Node3D).queue_free()
					cs.dropped_items.remove_at(i)
					cs.mark_hud_dirty()
					break
				elif int(d.slot) == 1 and String(b.wallet.get("primary", "")).is_empty():
					b.wallet["primary"] = did_b
					bot_equips.append({"bot": b, "weapon_id": did_b})
					if is_instance_valid(d.node): (d.node as Node3D).queue_free()
					cs.dropped_items.remove_at(i)
					break
	return bot_equips
