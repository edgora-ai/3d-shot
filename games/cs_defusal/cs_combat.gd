class_name CSCombat
extends RefCounted
## Layer 3 CS 5v5 Ballistics, Single-Source CS2 Recoil, True 3D Hitbox, Wallbang,
## Real Bot Raycast Fire, Source AirAccelerate Movement, Molotov Fire Pools & Spectator Cam.

const _AimAssist = preload("res://platform/input/mobile_aim_assist.gd")

const WEAPON_SFX := {
	"usp": "cs_usp_sup",
	"glock": "cs_glock",
	"deagle": "cs_deagle",
	"mp9": "cs_mp9",
	"famas": "cs_famas",
	"galil": "cs_galil",
	"m4a1": "cs_m4",
	"ak47": "cs_ak",
	"awp": "cs_awp",
}

const WEAPON_FEEL := {
	"usp":    {"cam_p": 0.32, "cam_y": 0.05, "roll": 0.08, "fov": 0.28, "vm": 0.85, "heat": 0.14, "gain": -10.0, "pitch": 1.00, "casing": 0},
	"glock":  {"cam_p": 0.30, "cam_y": 0.06, "roll": 0.08, "fov": 0.26, "vm": 0.82, "heat": 0.13, "gain": -9.2,  "pitch": 1.12, "casing": 0},
	"deagle": {"cam_p": 1.72, "cam_y": 0.24, "roll": 0.32, "fov": 1.40, "vm": 1.78, "heat": 0.42, "gain": -5.6,  "pitch": 1.00, "casing": 2},
	"mp9":    {"cam_p": 0.36, "cam_y": 0.14, "roll": 0.12, "fov": 0.34, "vm": 0.92, "heat": 0.08, "gain": -8.4,  "pitch": 1.00, "casing": 0},
	"famas":  {"cam_p": 0.56, "cam_y": 0.15, "roll": 0.14, "fov": 0.56, "vm": 1.12, "heat": 0.13, "gain": -7.4,  "pitch": 1.04, "casing": 0},
	"galil":  {"cam_p": 0.64, "cam_y": 0.18, "roll": 0.16, "fov": 0.66, "vm": 1.22, "heat": 0.14, "gain": -6.8,  "pitch": 1.06, "casing": 0},
	"m4a1":   {"cam_p": 0.48, "cam_y": 0.13, "roll": 0.12, "fov": 0.48, "vm": 1.06, "heat": 0.12, "gain": -10.2, "pitch": 0.86, "casing": 0},
	"ak47":   {"cam_p": 0.88, "cam_y": 0.26, "roll": 0.22, "fov": 0.92, "vm": 1.42, "heat": 0.16, "gain": -6.2,  "pitch": 1.00, "casing": 0},
	"awp":    {"cam_p": 2.45, "cam_y": 0.20, "roll": 0.36, "fov": 2.45, "vm": 1.95, "heat": 0.48, "gain": -4.2,  "pitch": 1.00, "casing": 2},
}


static func melee_slash(cs: CSMatchState, wcfg: Dictionary, heavy := false) -> void:
	cs.fire_cd = 0.78 if heavy else 0.46
	if is_instance_valid(cs.viewmodel):
		cs.viewmodel.trigger_slash(heavy)
	if cs.game and cs.game.sound:
		cs.game.sound.play("blade", -8.0 if heavy else -10.5, 0.84 if heavy else 1.18)
	var eye := cs._player_eye_world()
	var origin: Vector3 = cs.map_data.origin
	var fwd := -cs._aim_basis().z.normalized()
	var is_lan_cli := false
	if cs.has_method("get_lan_net"):
		var net_m: Variant = cs.get_lan_net(false)
		if net_m != null and net_m.is_active() and not net_m.is_host and net_m.connected:
			is_lan_cli = true
			net_m.send_local_melee(eye, fwd, heavy)
	var hit_bot := false
	if not is_lan_cli:
		for bot in cs.bots:
			if not bool(bot.alive) or int(bot.team) == cs.rules.player_team or not is_instance_valid(bot.node):
				continue
			var bp := (bot.node as Node3D).global_position + Vector3.UP * 1.1
			var dist := eye.distance_to(bp)
			if dist > (2.45 if heavy else 2.65) or fwd.dot((bp - eye).normalized()) <= 0.55:
				continue
			var wr := CSMapBuilder.raycast_map(eye - origin, bp - origin, cs.map_data)
			if wr.hit and float(wr.dist) < dist - 0.35:
				continue
			var w_arm := float(bot.wallet.get("armor", 0.0))
			var w_hlm := bool(bot.wallet.get("helmet", false))
			var bot_fwd := -(bot.node as Node3D).global_basis.z.normalized()
			var backstab := heavy and fwd.dot(bot_fwd) > 0.35
			var eff_cfg := wcfg.duplicate()
			if backstab:
				eff_cfg["damage"] = 180.0
			elif heavy:
				eff_cfg["damage"] = 68.0
			var dmg_res := CoreTacticalBallistics.compute_damage(eff_cfg, CoreTacticalBallistics.HIT_CHEST, dist, w_arm, w_hlm)
			bot.wallet["armor"] = maxf(0.0, w_arm - float(dmg_res.armor_damage))
			var wid_tag := "knife_back" if backstab else cs.active_weapon_id
			cs._damage_bot(bot, float(dmg_res.hp_damage), false, bool(dmg_res.armored), wid_tag, "你", true, fwd)
			if cs.game and cs.game.fx:
				cs.game.fx.burst(bp, "ff4238" if backstab else "ffe078", 20 if backstab else 12, 1.15)
			cs.recoil_vel.z += -0.65 if heavy else 0.42
			hit_bot = true
			break
	if not hit_bot:
		var wall_m := CSMapBuilder.raycast_map(eye - origin, eye - origin + fwd * 2.35, cs.map_data)
		if wall_m.hit:
			var wpt: Vector3 = origin + Vector3(wall_m.point)
			var wnrm: Vector3 = wall_m.get("normal", Vector3.UP)
			if cs.game and cs.game.fx:
				cs.game.fx.burst_dir(wpt, wnrm, "ffe496", 8, 0.72, 0.65)
			if cs.game and cs.game.sound:
				cs.game.sound.play("casing", -9.0, 0.85 if heavy else 1.15)


static func _penetrable_exit_dist(entry_l: Vector3, dir: Vector3, map_data: Dictionary) -> float:
	## Computes exact ray-exit distance through a penetrable wooden door/crate AABB (rejects concrete wallbang tunneling!).
	var pens: Array = map_data.get("penetrable", [])
	for pb_v in pens:
		var pb: AABB = pb_v
		if not pb.grow(0.03).has_point(entry_l):
			continue
		var t_exit := 1.45
		for ax in 3:
			var d_c: float = dir[ax]
			if absf(d_c) < 0.0001:
				continue
			var bound: float = pb.end[ax] if d_c > 0.0 else pb.position[ax]
			var t_c := (bound - entry_l[ax]) / d_c
			if t_c > 0.02 and t_c < t_exit:
				t_exit = t_c
		var exit_d := clampf(t_exit + 0.04, 0.10, 1.45)
		var exit_pt := entry_l + dir * exit_d
		for col_v in map_data.get("colliders", []):
			var col: AABB = col_v
			if col != pb and col.has_point(exit_pt):
				return -1.0
		return exit_d
	return -1.0


static func alert_bots_to_sound(cs: CSMatchState, local_xz: Vector2, hear_radius: float, shooter_team: int) -> void:
	for b in cs.bots:
		if not bool(b.alive) or int(b.team) == shooter_team:
			continue
		if Vector2(b.local_xz).distance_to(local_xz) <= hear_radius:
			b.alert_t = maxf(float(b.get("alert_t", 0.0)), 3.2)
			b["last_heard_xz"] = local_xz


static func fire_player_bullet(cs: CSMatchState, wcfg: Dictionary) -> void:
	## Single-Source CS2 Ballistics: pure mouse _aim_basis() + 1x spray_offset_deg (ZERO double stacking, ZERO fake ADS!)
	var eye := cs._player_eye_world()
	var origin: Vector3 = cs.map_data.origin
	var ab := cs._aim_basis()
	var fwd := -ab.z.normalized()
	var right := ab.x.normalized()
	var up := ab.y.normalized()
	var scope_pen := clampf(cs._awp_scope_t / 0.13, 0.0, 1.0) * 0.052 if (cs.scoped_level > 0 and cs._awp_scope_t > 0.0) else 0.0
	var mob_recoil_bal: float = 0.80 if (cs.game != null and cs.game.is_mobile_ui()) else 1.0
	cs.live_spread_rad = CoreTacticalBallistics.compute_spread_rad(wcfg, cs.player_speed, cs.player_grounded, cs.player_crouching, cs.scoped_level, cs.recoil_heat, scope_pen) * mob_recoil_bal
	var eff_spray_n: int = maxi(0, roundi(float(cs.spray_shots) * mob_recoil_bal)) if cs.spray_shots > 1 else cs.spray_shots
	var shot_dir := CoreTacticalBallistics.apply_ballistic_direction(fwd, right, up, wcfg, eff_spray_n, cs.live_spread_rad, cs.rng)
	var max_r := float(wcfg.get("range_m", 100.0))
	var wid := cs.active_weapon_id
	var is_suppressed := bool(wcfg.get("suppressed", false))

	var wall_res := CSMapBuilder.raycast_map(eye - origin, eye - origin + shot_dir * max_r, cs.map_data)
	var best_d := float(wall_res.dist) if wall_res.hit else max_r
	var hit_pt := origin + Vector3(wall_res.point) if wall_res.hit else (eye + shot_dir * max_r)
	var hit_bot: Dictionary = {}
	var hit_zone := CoreTacticalBallistics.HIT_CHEST
	var wallbang_mul := 1.0

	# Exact AABB exit distance for penetrable wood doors / crates (authentic thickness-scaled CS wallbang!)
	var can_pen := wid in ["ak47", "m4a1", "awp", "deagle", "famas", "galil"]
	var pen_d := best_d
	var did_pen := false
	var pen_mul := 0.58
	if wall_res.hit and can_pen:
		var exit_step := _penetrable_exit_dist(Vector3(wall_res.point), shot_dir, cs.map_data)
		if exit_step > 0.0:
			did_pen = true
			pen_mul = clampf(0.76 - exit_step * 0.28, 0.38, 0.72)
			var pen_pt := origin + Vector3(wall_res.point)
			CSFXHelper.spawn_bullet_decal(cs.prop_root, pen_pt, wall_res.get("normal", Vector3.UP), cs.decals)
			var cont_from := Vector3(wall_res.point) + shot_dir * exit_step
			var rem_r := maxf(1.0, max_r - best_d - exit_step)
			var wall2 := CSMapBuilder.raycast_map(cont_from, cont_from + shot_dir * rem_r, cs.map_data)
			pen_d = (best_d + exit_step + float(wall2.dist)) if wall2.hit else max_r
			hit_pt = (origin + Vector3(wall2.point)) if wall2.hit else (eye + shot_dir * max_r)
			wall_res = wall2

	var did_wallbang := false
	for bot in cs.bots:
		if not bool(bot.alive) or int(bot.team) == cs.rules.player_team or not is_instance_valid(bot.node):
			continue
		var bpos: Vector3 = (bot.node as Node3D).global_position
		var hit_check := ray_hitbox_3d(eye, shot_dir, pen_d, bpos, false)
		if bool(hit_check.hit):
			pen_d = float(hit_check.dist)
			hit_pt = hit_check.point
			hit_bot = bot
			hit_zone = String(hit_check.zone)
			did_wallbang = did_pen and pen_d > best_d
			wallbang_mul = pen_mul if did_wallbang else 1.0

	var feel: Dictionary = WEAPON_FEEL.get(wid, WEAPON_FEEL["usp"])
	var kick_deg := CoreTacticalBallistics.spray_offset_deg(wcfg, cs.spray_shots)
	var yaw_dir := -signf(kick_deg.x) if absf(kick_deg.x) > 0.05 else (-1.0 if cs.spray_shots % 2 == 0 else 1.0)
	var mob_recoil: float = 0.78 if (cs.game != null and cs.game.is_mobile_ui()) else 1.0
	var p_rad := deg_to_rad(float(feel.cam_p)) * mob_recoil
	var y_rad := deg_to_rad(float(feel.cam_y) * 0.55 + absf(kick_deg.x) * 0.09) * yaw_dir * mob_recoil
	var r_rad := deg_to_rad(float(feel.roll)) * yaw_dir
	cs.recoil_vel += Vector3(p_rad * 20.0, y_rad * 15.0, r_rad * 13.0)
	cs.recoil_vis.x = minf(0.11, cs.recoil_vis.x + p_rad * 0.36)
	cs.recoil_vis.y = clampf(cs.recoil_vis.y + y_rad * 0.30, -0.055, 0.055)
	cs._fp_fov_punch = minf(3.6, cs._fp_fov_punch + float(feel.fov))
	cs.spray_shots += 1
	cs.recoil_heat = minf(1.0, cs.recoil_heat + float(feel.heat))
	var next_k := CoreTacticalBallistics.spray_offset_deg(wcfg, cs.spray_shots)
	cs.recoil_climb = Vector2(deg_to_rad(next_k.y) * 0.42 * mob_recoil, -deg_to_rad(next_k.x) * 0.42 * mob_recoil)
	if OS.has_feature("mobile"):
		_AimAssist.haptic("crit" if wid in ["awp", "deagle"] else "fire")
	if is_instance_valid(cs.viewmodel):
		cs.viewmodel.kick(float(feel.vm), not is_suppressed)
	if cs.game and cs.game.sound:
		var sfx_id := String(WEAPON_SFX.get(wid, "cs_m4"))
		var base_p := float(feel.get("pitch", 1.0))
		cs.game.sound.play(sfx_id, float(feel.gain), base_p * cs.rng.randf_range(0.97, 1.03))
	if cs.game and cs.game.fx:
		var breech := eye + right * 0.19 - up * 0.07 + fwd * 0.24
		cs.game.fx.eject_casing(breech, right, Vector3(cs.player_vel_xz.x, 0.0, cs.player_vel_xz.y), int(feel.casing))
	alert_bots_to_sound(cs, cs.player_local_xz, 15.0 if is_suppressed else 30.0, cs.rules.player_team)
	var is_lan_client := false
	if cs.has_method("get_lan_net"):
		var net_c: Variant = cs.get_lan_net(false)
		if net_c != null and net_c.is_active() and not net_c.is_host and net_c.connected:
			is_lan_client = true
			net_c.send_local_shot(eye, shot_dir, wid)

	var muz_origin := eye + right * 0.15 - up * 0.08 + fwd * 0.48
	if not is_suppressed:
		CSFXHelper.spawn_tracer(cs.prop_root, muz_origin, hit_pt, Color("ffe88c") if wid != "awp" else Color("76f6ff"), cs.tracers)
		CSFXHelper.spawn_muzzle_smoke(cs.prop_root, muz_origin + fwd * 0.18, fwd, cs.tracers)
	if not hit_bot.is_empty() and not is_lan_client:
		var w_arm := float(hit_bot.wallet.get("armor", 0.0))
		var w_hlm := bool(hit_bot.wallet.get("helmet", false))
		var dmg_res := CoreTacticalBallistics.compute_damage(wcfg, hit_zone, pen_d, w_arm, w_hlm)
		var eff_hp := float(dmg_res.hp_damage) * wallbang_mul
		hit_bot.wallet["armor"] = maxf(0.0, w_arm - float(dmg_res.armor_damage) * wallbang_mul)
		var hs_hit := bool(dmg_res.headshot)
		var arm_hit := bool(dmg_res.armored)
		var through_smoke := CoreTacticalBallistics.ray_blocked_by_smoke(eye, hit_pt, cs.smoke_clouds)
		cs._damage_bot(hit_bot, eff_hp, hs_hit, arm_hit, wid, "你", true, shot_dir, not through_smoke, did_wallbang)
		if cs.game and cs.game.fx and not through_smoke:
			var sp_col := "ff2e22" if (hs_hit and not arm_hit) else ("86f6ff" if arm_hit else "ff4838")
			cs.game.fx.burst_dir(hit_pt, -shot_dir, sp_col, 24 if hs_hit else 12, 1.32 if hs_hit else 0.92, 0.72)
			if arm_hit or hs_hit:
				cs.game.fx.burst_dir(hit_pt, -shot_dir, "ffea88", 10 if hs_hit else 6, 1.05, 0.60)
	elif wall_res.hit:
		var wnrm: Vector3 = wall_res.get("normal", Vector3.UP)
		CSFXHelper.spawn_bullet_decal(cs.prop_root, hit_pt, wnrm, cs.decals)
		if cs.game and cs.game.fx:
			cs.game.fx.burst_dir(hit_pt, wnrm, "e8d4ae", 9, 0.78, 0.55)
	if wid == "awp":
		cs._awp_rescope = cs.scoped_level
		cs.scoped_level = 0
		cs._awp_bolt_t = 0.62
		if is_instance_valid(cs.fp_cam): cs.fp_cam.fov = cs._base_fov()


static func _ray_sphere(ro: Vector3, rd: Vector3, c: Vector3, r: float, max_d: float) -> float:
	var oc := ro - c
	var b := oc.dot(rd)
	var cc := oc.length_squared() - r * r
	var disc := b * b - cc
	if disc < 0.0:
		return -1.0
	var t := -b - sqrt(disc)
	if t < 0.08:
		t = -b + sqrt(disc)
	if t >= 0.08 and t <= max_d:
		return t
	return -1.0


static func _ray_capsule(ro: Vector3, rd: Vector3, a: Vector3, b: Vector3, r: float, max_d: float) -> float:
	## Exact 3D ray-vs-vertical-capsule intersection (accurate at ALL elevation angles!).
	var best := -1.0
	var ab := b - a
	var ab_len := ab.y
	if ab_len > 0.001:
		var dx := rd.x; var dz := rd.z
		var ox := ro.x - a.x; var oz := ro.z - a.z
		var qa := dx * dx + dz * dz
		if qa > 0.00001:
			var qb := ox * dx + oz * dz
			var qc := ox * ox + oz * oz - r * r
			var disc := qb * qb - qa * qc
			if disc >= 0.0:
				var t := (-qb - sqrt(disc)) / qa
				if t >= 0.08 and t <= max_d:
					var py := ro.y + rd.y * t
					if py >= a.y and py <= b.y:
						best = t
	for cap in [a, b]:
		var tc := _ray_sphere(ro, rd, cap, r, max_d)
		if tc > 0.0 and (best < 0.0 or tc < best):
			best = tc
	return best


static func ray_hitbox_3d(ray_o: Vector3, ray_d: Vector3, max_d: float, feet_pos: Vector3, crouching := false) -> Dictionary:
	## True 3D Head-Sphere + Non-Overlapping Chest/Stomach/Leg Capsules: head NEVER stolen by chest cap!
	var rd := ray_d.normalized()
	var best_t := max_d + 1.0
	var best_zone := ""
	var head_y := 1.12 if crouching else 1.54
	var head_r := 0.145 if crouching else 0.148
	var th := _ray_sphere(ray_o, rd, feet_pos + Vector3(0.0, head_y, 0.0), head_r, max_d)
	if th > 0.0 and th < best_t:
		best_t = th; best_zone = CoreTacticalBallistics.HIT_HEAD
	var parts := [
		[CoreTacticalBallistics.HIT_CHEST,   0.70 if crouching else 1.00, 0.84 if crouching else 1.18, 0.20],
		[CoreTacticalBallistics.HIT_STOMACH, 0.44 if crouching else 0.72, 0.70 if crouching else 1.00, 0.20],
		[CoreTacticalBallistics.HIT_LIMB,    0.12 if crouching else 0.14, 0.44 if crouching else 0.72, 0.18],
	]
	for p in parts:
		var lim := (th - 0.10) if th > 0.0 else minf(max_d, best_t)
		if lim <= 0.08:
			continue
		var tc := _ray_capsule(ray_o, rd, feet_pos + Vector3(0.0, float(p[1]), 0.0), feet_pos + Vector3(0.0, float(p[2]), 0.0), float(p[3]), lim)
		if tc > 0.0 and tc < best_t:
			best_t = tc; best_zone = String(p[0])
	if best_zone.is_empty() or best_t > max_d:
		return {"hit": false}
	return {"hit": true, "dist": best_t, "point": ray_o + rd * best_t, "zone": best_zone}


static func ray_capsule_hit(ray_o: Vector3, ray_d: Vector3, max_d: float, feet_pos: Vector3) -> Dictionary:
	return ray_hitbox_3d(ray_o, ray_d, max_d, feet_pos, false)


static func fire_bot_shot(cs: CSMatchState, bot: Dictionary, from_w: Vector3, target_w: Vector3, target_info: Dictionary) -> void:
	## Authentic 3D ballistic raycast bot fire: respects crouch height, waist-high cover, headglitch & movement spread!
	if cs.staging_ceasefire:
		return
	var origin: Vector3 = cs.map_data.origin
	var wid := String(bot.weapon_id)
	var sock_m: Node3D = bot.get("w_info", {}).get("sock_m", null) as Node3D
	var muzzle_w := sock_m.global_position if is_instance_valid(sock_m) else (from_w - Vector3.UP * 0.26)
	var wcfg := cs.weapon_cfg(wid)
	var is_p := bool(target_info.get("is_player", false))
	var tgt_feet: Vector3
	var tgt_crouch := false
	if is_p:
		if not cs.player_alive: return
		tgt_feet = origin + Vector3(cs.player_local_xz.x, cs.player_y, cs.player_local_xz.y)
		tgt_crouch = cs.player_crouching
	else:
		var vref: Dictionary = target_info.bot_ref
		if not bool(vref.alive) or not is_instance_valid(vref.node): return
		tgt_feet = (vref.node as Node3D).global_position
	# Pick visible aim point (chest if clear, else head if player is headglitching behind cover!)
	var aim_pt := tgt_feet + Vector3(0.0, 0.88 if tgt_crouch else 1.24, 0.0)
	var los_chest := CSMapBuilder.raycast_map(from_w - origin, aim_pt - origin, cs.map_data)
	if los_chest.hit and float(los_chest.dist) < from_w.distance_to(aim_pt) - 0.35:
		aim_pt = tgt_feet + Vector3(0.0, 1.12 if tgt_crouch else 1.54, 0.0)

	var base_dir := (aim_pt - from_w).normalized()
	var diff_mul: float = [1.45, 1.0, 0.78, 0.58][clampi(cs.bot_difficulty, 0, 3)]
	var spread := (0.015 if wid == "awp" else (0.023 if wid in ["m4a1", "ak47"] else (0.027 if wid in ["famas", "galil", "deagle"] else (0.030 if wid in ["usp", "glock"] else 0.038)))) * diff_mul
	if float(bot.get("move_spd", 0.0)) > 1.5:
		spread += 0.028
	if float(bot.get("blind_t", 0.0)) > 0.1:
		spread += 0.22
	var up_ref := Vector3.UP if absf(base_dir.y) < 0.96 else Vector3.RIGHT
	var b_right := base_dir.cross(up_ref).normalized()
	var b_up := b_right.cross(base_dir).normalized()
	var ra := cs.rng.randf() * TAU
	var rr := sqrt(cs.rng.randf()) * spread
	var shot_dir := (base_dir + b_right * (cos(ra) * rr) + b_up * (sin(ra) * rr)).normalized()
	var max_r := float(wcfg.get("range_m", 95.0))
	var wall_r := CSMapBuilder.raycast_map(from_w - origin, from_w - origin + shot_dir * max_r, cs.map_data)
	var best_d := float(wall_r.dist) if wall_r.hit else max_r
	var hit_pt := (origin + Vector3(wall_r.point)) if wall_r.hit else (from_w + shot_dir * max_r)
	var hb := ray_hitbox_3d(from_w, shot_dir, best_d, tgt_feet, tgt_crouch)
	if bool(hb.hit):
		hit_pt = hb.point

	var is_sup := bool(wcfg.get("suppressed", false))
	if not is_sup:
		CSFXHelper.spawn_muzzle_flash(cs.prop_root, muzzle_w, shot_dir, bool(bot.is_ct), cs.tracers)
		CSFXHelper.spawn_tracer(cs.prop_root, muzzle_w + shot_dir * 0.08, hit_pt, Color("ff9e58") if not bool(bot.is_ct) else Color("68e4ff"), cs.tracers)
	if cs.game and cs.game.sound and from_w.distance_to(cs._player_eye_world()) < 88.0:
		var bsfx := String(WEAPON_SFX.get(wid, "cs_m4"))
		var bp := float(WEAPON_FEEL.get(wid, {}).get("pitch", 1.0))
		cs.game.sound.play_3d(bsfx, muzzle_w, -13.0 if is_sup else -7.5, bp * cs.rng.randf_range(0.95, 1.05), 48.0 if is_sup else 95.0)
	if not is_sup:
		cs.push_gunfire_ping(Vector2(bot.local_xz), int(bot.team))
	alert_bots_to_sound(cs, Vector2(bot.local_xz), 14.0 if is_sup else 26.0, int(bot.team))

	if not bool(hb.hit):
		if wall_r.hit and cs.game and cs.game.fx and hit_pt.distance_to(cs._player_eye_world()) < 34.0:
			cs.game.fx.burst_dir(hit_pt, wall_r.get("normal", Vector3.UP), "e8d4ae", 5, 0.55, 0.45)
		return
	var dist := float(hb.dist)
	var zone := String(hb.zone)
	var hs := zone == CoreTacticalBallistics.HIT_HEAD
	if is_p:
		var dmg_res := CoreTacticalBallistics.compute_damage(wcfg, zone, dist, float(cs.player_wallet.armor), bool(cs.player_wallet.helmet))
		var eff_d := float(dmg_res.hp_damage)
		cs.player_wallet["armor"] = maxf(0.0, float(cs.player_wallet.armor) - float(dmg_res.armor_damage))
		cs.player_hp = maxf(0.0, cs.player_hp - eff_d)
		CSMatchMeta.record_damage(cs, String(bot.name), "你", eff_d, hs, false, true)
		bot["round_dmg"] = float(bot.get("round_dmg", 0.0)) + eff_d
		cs.game.red_edge = maxf(cs.game.red_edge, 0.62 if hs else 0.44)
		cs.push_damage_arc(Vector2(from_w.x - origin.x, from_w.z - origin.z), hs, bool(dmg_res.armored))
		if cs.player_hp <= 0.0:
			bot["round_kills"] = int(bot.get("round_kills", 0)) + 1
			cs._kill_player(String(bot.name), wid, hs, int(bot.team), bot, from_w)
	else:
		var victim: Dictionary = target_info.bot_ref
		var dmg_res := CoreTacticalBallistics.compute_damage(wcfg, zone, dist, float(victim.wallet.armor), bool(victim.wallet.helmet))
		victim.wallet["armor"] = maxf(0.0, float(victim.wallet.armor) - float(dmg_res.armor_damage))
		bot["round_dmg"] = float(bot.get("round_dmg", 0.0)) + float(dmg_res.hp_damage)
		cs._damage_bot(victim, float(dmg_res.hp_damage), hs, bool(dmg_res.armored), wid, String(bot.name), false, shot_dir)
		if not bool(victim.alive):
			bot.kills = int(bot.kills) + 1
			bot["round_kills"] = int(bot.get("round_kills", 0)) + 1
			CoreTacticalEconomy.award_kill(bot.wallet, wcfg)


static func throw_utility(cs: CSMatchState, kind: String, throw_mode := 0) -> void:
	## 3-Mode CS2 Grenade Throw (0=LMB Overhand, 1=LMB+RMB Medium Lob, 2=RMB Underhand) + Full Jump-Throw Velocity Inheritance!
	var cur := int(cs.player_wallet.get(kind, 0))
	if cur <= 0: return
	cs.player_wallet[kind] = cur - 1
	# Prevent buy-throw-refund infinite utility exploit!
	for pi in range(cs._round_purchases.size() - 1, -1, -1):
		var pid := String(cs._round_purchases[pi].get("id", ""))
		var pwk := "molo" if pid in ["molotov", "incendiary"] else pid
		if pwk == kind:
			cs._round_purchases.remove_at(pi)
			break
	var eye := cs._player_eye_world()
	var dir := -cs._aim_basis().z.normalized()
	var origin_u: Vector3 = cs.map_data.origin
	var raw_spawn := eye + dir * 0.55
	var w_chk := CSMapBuilder.raycast_map(eye - origin_u, raw_spawn - origin_u, cs.map_data)
	var spawn_pos := (origin_u + Vector3(w_chk.point) + Vector3(w_chk.get("normal", -dir)) * 0.10) if bool(w_chk.hit) else raw_spawn
	var gn := CSFXHelper.spawn_thrown_nade(cs.prop_root, kind, spawn_pos)
	var spd := 9.8 if throw_mode == 2 else (14.2 if throw_mode == 1 else 19.0)
	var lift := 3.2 if throw_mode == 2 else (4.2 if throw_mode == 1 else 5.2)
	var inherit_v := Vector3(cs.player_vel_xz.x, 0.0, cs.player_vel_xz.y) * 0.65 + Vector3.UP * (cs.player_vy * 0.72)
	var vel := dir * spd + Vector3.UP * lift + inherit_v
	var fuse_t := 1.65 if kind == "flash" else (4.2 if kind == "smoke" else (2.1 if kind == "molo" else 1.85))
	cs.active_nades.append({
		"kind": kind, "node": gn, "pos": gn.position, "owner_team": cs.rules.player_team, "owner_is_player": true,
		"vel": vel, "fuse": fuse_t, "wait_ground": kind == "smoke", "break_on_floor": kind == "molo", "hit_floor": false,
	})
	if cs.has_method("get_lan_net"):
		var net_u: Variant = cs.get_lan_net(false)
		if net_u != null and net_u.is_active():
			net_u.send_local_utility(kind, spawn_pos, vel)
	if is_instance_valid(cs.viewmodel):
		cs.viewmodel.trigger_throw()
	if cs.game and cs.game.sound:
		cs.game.sound.play("dash", -11.0, 1.15 if throw_mode == 2 else (1.28 if throw_mode == 1 else 1.42))
		if kind == "flash":
			cs.game.sound.play_voice("vo_cs_flash", -6.5, 2.5)
	alert_bots_to_sound(cs, cs.player_local_xz, 10.0, cs.rules.player_team)
	# Keep Flashbang equipped if player still holds a 2nd flash (enables CS2 double-flash executes!)
	if int(cs.player_wallet.get(kind, 0)) <= 0:
		cs._post_throw_switch_t = 0.20
	cs.mark_hud_dirty()


static func spawn_network_utility(cs: CSMatchState, kind: String, pos: Vector3, vel: Vector3, team: int) -> void:
	## Replicates a remote LAN player's thrown grenade (HE / Flash / Smoke / Molotov) locally.
	if cs == null or not cs.active or not is_instance_valid(cs.prop_root):
		return
	var gn := CSFXHelper.spawn_thrown_nade(cs.prop_root, kind, pos)
	var fuse_t := 1.65 if kind == "flash" else (4.2 if kind == "smoke" else (2.1 if kind == "molo" else 1.85))
	cs.active_nades.append({
		"kind": kind, "node": gn, "pos": gn.position, "owner_team": team, "owner_is_player": false,
		"vel": vel, "fuse": fuse_t, "wait_ground": kind == "smoke", "break_on_floor": kind == "molo", "hit_floor": false,
	})
	if cs.game and cs.game.sound:
		cs.game.sound.play_3d("dash", pos, -12.0, 1.32, 48.0)


static func bot_throw_utility(cs: CSMatchState, bot: Dictionary, kind: String, target_world: Vector3) -> void:
	## Allows tactical bots to throw real smokes/flashes onto choke points & sites!
	var cur := int(bot.wallet.get(kind, 0))
	if cur <= 0 or not is_instance_valid(bot.node): return
	bot.wallet[kind] = cur - 1
	var from_w := (bot.node as Node3D).global_position + Vector3.UP * 1.45
	var to_t := target_world - from_w
	var horiz := Vector3(to_t.x, 0.0, to_t.z)
	var d := maxf(2.0, horiz.length())
	var dir := (horiz / d) * clampf(d * 0.72, 8.0, 18.0) + Vector3.UP * clampf(3.8 + d * 0.14, 3.8, 7.2)
	var gn := CSFXHelper.spawn_thrown_nade(cs.prop_root, kind, from_w + horiz.normalized() * 0.45)
	cs.active_nades.append({
		"kind": kind, "node": gn, "pos": gn.position, "owner_team": int(bot.team), "owner_is_player": false,
		"vel": dir, "fuse": 1.55 if kind == "flash" else 4.2, "wait_ground": kind == "smoke", "break_on_floor": false,
	})


static func detonate_utility(cs: CSMatchState, nd: Dictionary) -> void:
	var pos: Vector3 = nd.pos
	var kind := String(nd.kind)
	if is_instance_valid(nd.node): (nd.node as Node3D).queue_free()
	var origin: Vector3 = cs.map_data.origin
	if kind == "smoke":
		var sp_node := CSFXHelper.spawn_smoke_volume(cs.prop_root, pos)
		sp_node.scale = Vector3.ONE * 0.18
		cs.smoke_clouds.append({"pos": pos, "radius": 4.4, "age": 0.0, "life": 15.0, "node": sp_node})
		# CS2 Authentic Smoke-Extinguishes-Molotov interaction!
		for fi in range(cs.fire_pools.size() - 1, -1, -1):
			if Vector3(cs.fire_pools[fi].pos).distance_to(pos) <= 5.5:
				if is_instance_valid(cs.fire_pools[fi].node): (cs.fire_pools[fi].node as Node3D).queue_free()
				cs.fire_pools.remove_at(fi)
		if cs.game and cs.game.sound:
			cs.game.sound.play_3d("cs_smoke_hiss", pos, -5.5, 1.0, 72.0)
	elif kind == "molo":
		# Mid-air fuse expiry fizzles harmlessly in CS2 (NEVER spawns a floating fire disc in mid-air!)
		if not bool(nd.get("hit_floor", false)):
			if cs.game and cs.game.fx: cs.game.fx.burst(pos, "ff9a42", 14, 0.9)
			if cs.game and cs.game.sound: cs.game.sound.play_3d("cs_smoke_hiss", pos, -11.0, 1.45, 50.0)
			return
		# Extinguish immediately if thrown straight into active smoke!
		for sc in cs.smoke_clouds:
			if Vector3(sc.pos).distance_to(pos) <= 5.0:
				if cs.game and cs.game.sound: cs.game.sound.play_3d("cs_smoke_hiss", pos, -8.5, 1.35, 55.0)
				return
		var f_node := CSFXHelper.spawn_fire_pool(cs.prop_root, pos, 3.4)
		cs.fire_pools.append({"pos": pos, "radius": 3.4, "life": 7.0, "age": 0.0, "tick_acc": 0.0, "sfx_acc": 0.6, "owner_team": int(nd.get("owner_team", cs.rules.player_team)), "owner_is_player": bool(nd.get("owner_is_player", true)), "node": f_node})
		if cs.game and cs.game.sound:
			cs.game.sound.play_3d("cs_molotov_burst", pos, -4.5, 1.0, 88.0)
		if cs.game and cs.game.fx:
			cs.game.fx.burst(pos + Vector3.UP * 0.3, "ff7a22", 22, 1.45)
	elif kind == "flash":
		if cs.game and cs.game.fx: cs.game.fx.pulse(pos, "ffffff", 11.0)
		if cs.game and cs.game.sound: cs.game.sound.play_3d("blast", pos, -8.0, 1.85, 80.0)
		if cs.player_alive:
			var p_eye := cs._player_eye_world()
			var w_p := CSMapBuilder.raycast_map(pos - origin, p_eye - origin, cs.map_data)
			var p_los := ((not bool(w_p.hit)) or float(w_p.dist) >= pos.distance_to(p_eye) - 0.5) and not CoreTacticalBallistics.ray_blocked_by_smoke(pos, p_eye, cs.smoke_clouds)
			var inten := CoreTacticalBallistics.flash_intensity(pos, p_eye, -cs._aim_basis().z, p_los)
			cs.flash_blind = maxf(cs.flash_blind, inten)
			if inten > 0.45 and cs.game and cs.game.sound:
				cs.game.sound.play("cs_flash_ring", -11.5, 1.0)
		for bot in cs.bots:
			if not bool(bot.alive) or not is_instance_valid(bot.node): continue
			var b_eye := (bot.node as Node3D).global_position + Vector3.UP * 1.5
			var b_fwd := -(bot.node as Node3D).global_basis.z
			var w_b := CSMapBuilder.raycast_map(pos - origin, b_eye - origin, cs.map_data)
			var b_los := ((not bool(w_b.hit)) or float(w_b.dist) >= pos.distance_to(b_eye) - 0.5) and not CoreTacticalBallistics.ray_blocked_by_smoke(pos, b_eye, cs.smoke_clouds)
			var inten_b := CoreTacticalBallistics.flash_intensity(pos, b_eye, b_fwd, b_los)
			if inten_b > 0.25:
				bot.blind_t = maxf(float(bot.blind_t), inten_b * 3.8)
	else:
		if cs.game and cs.game.fx:
			cs.game.fx.burst(pos + Vector3.UP * 0.4, "ff7a2e", 34, 2.0)
			cs.game.fx.pulse(pos + Vector3.UP * 0.2, "ff8842", 10.5, Vector3.UP)
		if cs.game and cs.game.sound: cs.game.sound.play_3d("blast", pos, -4.5, 0.72, 110.0)
		var blast_l := pos - origin + Vector3.UP * 0.35
		var net_he: Variant = cs.get_lan_net(false) if cs.has_method("get_lan_net") else null
		var is_lan_cli_he: bool = net_he != null and bool(net_he.is_active()) and not bool(net_he.is_host)
		var he_team: int = int(nd.get("owner_team", cs.rules.player_team))
		var he_is_p: bool = bool(nd.get("owner_is_player", true))
		var he_killer: String = "你" if he_is_p else "高爆手雷"
		if not is_lan_cli_he:
			for bot in cs.bots:
				if not bool(bot.alive) or int(bot.team) == he_team or not is_instance_valid(bot.node):
					continue
				var b_mid := (bot.node as Node3D).global_position + Vector3.UP * 1.0
				var d := b_mid.distance_to(pos)
				if d >= 9.5: continue
				var wb := CSMapBuilder.raycast_map(blast_l, b_mid - origin, cs.map_data)
				if wb.hit and float(wb.dist) < blast_l.distance_to(b_mid - origin) - 0.45:
					continue
				var raw_dmg := 88.0 * (1.0 - d / 10.2)
				var arm := float(bot.wallet.get("armor", 0.0))
				var eff_dmg := raw_dmg * (0.62 if arm > 0.0 else 1.0)
				if arm > 0.0:
					bot.wallet["armor"] = maxf(0.0, arm - raw_dmg * 0.25)
				cs._damage_bot(bot, eff_dmg, false, arm > 0.0, "he", he_killer, he_is_p)
		if cs.player_alive:
			var p_mid: Vector3 = origin + Vector3(cs.player_local_xz.x, cs.player_y + 1.0, cs.player_local_xz.y)
			var pd: float = p_mid.distance_to(pos)
			if pd < 16.0:
				cs.recoil_vel += Vector3(0.45, cs.rng.randf_range(-0.3, 0.3), cs.rng.randf_range(-0.5, 0.5)) * clampf(1.0 - pd / 16.0, 0.15, 1.0)
			if not is_lan_cli_he and pd < 8.5 and (he_team != cs.rules.player_team or he_is_p):
				var wp := CSMapBuilder.raycast_map(blast_l, p_mid - origin, cs.map_data)
				if not wp.hit or float(wp.dist) >= blast_l.distance_to(p_mid - origin) - 0.45:
					var self_raw: float = 62.0 * (1.0 - pd / 9.0)
					var p_arm := float(cs.player_wallet.get("armor", 0.0))
					var self_eff: float = self_raw * (0.62 if p_arm > 0.0 else 1.0)
					if p_arm > 0.0:
						cs.player_wallet["armor"] = maxf(0.0, p_arm - self_raw * 0.25)
					cs.player_hp = maxf(0.0, cs.player_hp - self_eff)
					cs.game.red_edge = maxf(cs.game.red_edge, 0.52)
					cs.push_damage_arc(Vector2(pos.x - origin.x, pos.z - origin.z), false, p_arm > 0.0)
					if cs.player_hp <= 0.0:
						cs._kill_player("高爆手雷", "he", false, he_team, {}, pos)


static func tick_nades_and_fx(cs: CSMatchState, dt: float) -> void:
	var origin: Vector3 = cs.map_data.origin
	for i in range(cs.active_nades.size() - 1, -1, -1):
		var nd: Dictionary = cs.active_nades[i]
		nd.fuse = float(nd.fuse) - dt
		var pos: Vector3 = nd.pos
		var vel: Vector3 = nd.vel
		vel.y -= 19.5 * dt
		var next_p := pos + vel * dt
		var wr := CSMapBuilder.raycast_map(pos - origin, next_p - origin, cs.map_data)
		var pop_now := false
		if wr.hit:
			var nrm: Vector3 = wr.get("normal", Vector3.UP)
			var imp_spd := vel.length()
			next_p = origin + Vector3(wr.point) + nrm * 0.08
			if bool(nd.get("break_on_floor", false)) and nrm.y > 0.55:
				nd["hit_floor"] = true
				pop_now = true
			else:
				vel = vel.bounce(nrm) * (0.42 if nrm.y > 0.5 else 0.56)
				if imp_spd > 1.5 and cs.game and cs.game.sound:
					cs.game.sound.play_3d("casing", next_p, -11.5, 0.72 + clampf(imp_spd * 0.018, 0.0, 0.30), 42.0)
				if nrm.y > 0.55 and vel.length() < 2.2:
					vel = Vector3.ZERO
					nd["hit_floor"] = true
					if bool(nd.get("wait_ground", false)):
						nd.fuse = minf(float(nd.fuse), 0.30)
		nd.pos = next_p; nd.vel = vel
		if bool(nd.get("wait_ground", false)) and not bool(nd.get("hit_floor", false)) and next_p.y > origin.y - 12.0:
			nd.fuse = maxf(float(nd.fuse), 0.35)
		if is_instance_valid(nd.node):
			(nd.node as Node3D).position = next_p
			if vel.length_squared() > 0.1:
				(nd.node as Node3D).rotation += Vector3(6.0, 4.0, 5.0) * dt
		if pop_now or float(nd.fuse) <= 0.0:
			cs.active_nades.remove_at(i)
			detonate_utility(cs, nd)
	# Tick active Molotov / Incendiary fire pools (wall-LOS checked, ramping 36 -> 58 DPS + audible burn crackle!)
	for fi in range(cs.fire_pools.size() - 1, -1, -1):
		var fp: Dictionary = cs.fire_pools[fi]
		fp.life = float(fp.life) - dt
		fp["age"] = float(fp.get("age", 0.0)) + dt
		fp.tick_acc = float(fp.tick_acc) + dt
		fp["sfx_acc"] = float(fp.get("sfx_acc", 0.0)) + dt
		if float(fp.sfx_acc) >= 0.85:
			fp.sfx_acc = 0.0
			if cs.game and cs.game.sound and Vector3(fp.pos).distance_to(cs._player_eye_world()) < 32.0:
				cs.game.sound.play_3d("cs_molo_burn", fp.pos, -12.0, cs.rng.randf_range(0.9, 1.12), 28.0)
		if is_instance_valid(fp.node):
			var fade_f := clampf(float(fp.life) / 1.0, 0.0, 1.0)
			var flick := 0.92 + 0.14 * sin(float(fp.life) * 28.0 + float(fi))
			(fp.node as Node3D).scale = Vector3(fade_f, fade_f * flick, fade_f)
		if float(fp.tick_acc) >= 0.25:
			fp.tick_acc = float(fp.tick_acc) - 0.25
			var fpos: Vector3 = fp.pos
			var frad: float = float(fp.radius)
			var oteam: int = int(fp.owner_team)
			var oplayer: bool = bool(fp.owner_is_player)
			var tick_dmg := lerpf(9.0, 14.5, clampf(float(fp.age) / 3.0, 0.0, 1.0))
			var f_l := fpos - origin + Vector3.UP * 0.45
			var net_fp: Variant = cs.get_lan_net(false) if cs.has_method("get_lan_net") else null
			var is_lan_cli_fp: bool = net_fp != null and bool(net_fp.is_active()) and not bool(net_fp.is_host)
			if not is_lan_cli_fp:
				for bot in cs.bots:
					if not bool(bot.alive) or int(bot.team) == oteam or not is_instance_valid(bot.node): continue
					var bpos := (bot.node as Node3D).global_position
					if Vector2(bpos.x - fpos.x, bpos.z - fpos.z).length() <= frad and absf(bpos.y - fpos.y) <= 1.8:
						var wb := CSMapBuilder.raycast_map(f_l, bpos - origin + Vector3.UP * 0.55, cs.map_data)
						if wb.hit and float(wb.dist) < f_l.distance_to(bpos - origin + Vector3.UP * 0.55) - 0.35:
							continue
						cs._damage_bot(bot, tick_dmg, false, false, "molo", "你" if oplayer else "燃烧弹", oplayer)
				if cs.player_alive and (oteam != cs.rules.player_team or oplayer):
					var ppos := origin + Vector3(cs.player_local_xz.x, cs.player_y, cs.player_local_xz.y)
					if Vector2(ppos.x - fpos.x, ppos.z - fpos.z).length() <= frad and absf(ppos.y - fpos.y) <= 1.8:
						var wp := CSMapBuilder.raycast_map(f_l, ppos - origin + Vector3.UP * 0.55, cs.map_data)
						if not wp.hit or float(wp.dist) >= f_l.distance_to(ppos - origin + Vector3.UP * 0.55) - 0.35:
							cs.player_hp = maxf(0.0, cs.player_hp - tick_dmg)
							cs.game.red_edge = maxf(cs.game.red_edge, 0.38)
							if cs.player_hp <= 0.0:
								cs._kill_player("燃烧弹", "molo", false, oteam, {}, fpos)
		if float(fp.life) <= 0.0:
			if is_instance_valid(fp.node): (fp.node as Node3D).queue_free()
			cs.fire_pools.remove_at(fi)
	for i in range(cs.smoke_clouds.size() - 1, -1, -1):
		var sc: Dictionary = cs.smoke_clouds[i]
		sc.life = float(sc.life) - dt
		sc["age"] = float(sc.get("age", 1.0)) + dt
		if is_instance_valid(sc.node):
			var bloom := 1.0 - pow(1.0 - clampf(float(sc.age) / 0.45, 0.0, 1.0), 3.0)
			var fade_out := clampf(float(sc.life) / 1.2, 0.0, 1.0)
			(sc.node as Node3D).scale = Vector3.ONE * maxf(0.18, bloom * fade_out)
		if float(sc.life) <= 0.0:
			if is_instance_valid(sc.node): (sc.node as Node3D).queue_free()
			cs.smoke_clouds.remove_at(i)
	for i in range(cs.tracers.size() - 1, -1, -1):
		var tr: Dictionary = cs.tracers[i]
		tr.t = float(tr.t) - dt
		if float(tr.t) <= 0.0:
			if is_instance_valid(tr.node): (tr.node as Node3D).queue_free()
			cs.tracers.remove_at(i)
		elif bool(tr.get("smoke_puff", false)) and is_instance_valid(tr.node):
			var sn := tr.node as Node3D
			var frac := 1.0 - clampf(float(tr.t) / maxf(0.01, float(tr.get("dur", 0.16))), 0.0, 1.0)
			sn.position += Vector3(tr.get("vel", Vector3.UP)) * dt
			sn.scale = Vector3.ONE * lerpf(0.07, 0.36, frac)
		elif bool(tr.get("move", false)) and is_instance_valid(tr.node):
			var frac := 1.0 - clampf(float(tr.t) / maxf(0.01, float(tr.get("dur", 0.075))), 0.0, 1.0)
			var a_p: Vector3 = tr.a; var b_p: Vector3 = tr.b; var d_p: Vector3 = tr.dir
			var slen: float = float(tr.seg_len)
			var cur_a := a_p.lerp(b_p - d_p * minf(slen, a_p.distance_to(b_p)), frac)
			(tr.node as Node3D).global_position = cur_a + d_p * (slen * 0.5)


static func _ceiling_y_at(local_xz: Vector2, feet_y: float, radius: float, map_data: Dictionary) -> float:
	var best_ceil := INF
	var colliders: Array = map_data.get("colliders", [])
	for box_v in colliders:
		var box: AABB = box_v
		if box.position.y > feet_y + 0.65 and box.position.y < best_ceil:
			if local_xz.x + radius > box.position.x and local_xz.x - radius < box.end.x \
			and local_xz.y + radius > box.position.z and local_xz.y - radius < box.end.z:
				best_ceil = box.position.y
	return best_ceil


static func step_player_movement(cs: CSMatchState, dt: float) -> void:
	## Authentic CS2 Counter-Strafe + Accurate Crab-Walk + Source AirAccelerate + Ceiling Headroom + Smooth Crouch-Tuck!
	var wcfg := cs.weapon_cfg(cs.active_weapon_id)
	var tgt_eye := CSMatchState.PLAYER_EYE_CROUCH if cs.player_crouching else CSMatchState.PLAYER_EYE_STAND
	cs._eye_h = lerpf(cs._eye_h, tgt_eye, 1.0 - exp(-dt * 18.0))
	if not cs.player_alive or cs._player_planting or cs._player_defusing or cs.rules.phase in [CoreDefusalRules.Phase.FREEZE_BUY, CoreDefusalRules.Phase.HALFTIME, CoreDefusalRules.Phase.MATCH_OVER]:
		cs.player_vel_xz = Vector2.ZERO
		cs.player_speed = 0.0
		cs._strafe_inp = 0.0
		cs.live_spread_rad = CoreTacticalBallistics.compute_spread_rad(wcfg, 0.0, true, cs.player_crouching, cs.scoped_level, cs.recoil_heat)
		return
	var inp := Vector2.ZERO
	if cs.game.keys.has(KEY_W): inp.y -= 1.0
	if cs.game.keys.has(KEY_S): inp.y += 1.0
	if cs.game.keys.has(KEY_A): inp.x -= 1.0
	if cs.game.keys.has(KEY_D): inp.x += 1.0
	if cs.game.touch_move.length_squared() > 0.0001:
		inp += cs.game.touch_move
	cs._strafe_inp = clampf(inp.x, -1.0, 1.0)
	cs.player_walking = cs.game.keys.has(KEY_SHIFT)
	var want_crouch: bool = cs._crouch_toggled if cs.crouch_toggle else cs.game.keys.has(KEY_CTRL)
	var ceil_y := _ceiling_y_at(cs.player_local_xz, cs.player_y, 0.44, cs.map_data)
	# Never allow uncrouching into an overhead bridge or crate (prevents trap/wallhack)!
	if not want_crouch and cs.player_crouching and ceil_y < cs.player_y + 1.66:
		want_crouch = true
	cs.player_crouching = want_crouch
	var p_height := 1.22 if cs.player_crouching else 1.65
	var max_spd := float(wcfg.get("move_speed", 5.5))
	if cs.player_crouching: max_spd *= 0.44
	elif cs.player_walking: max_spd *= 0.54
	if cs.scoped_level > 0: max_spd *= 0.52
	# Landing no longer penalizes run speed (CS2 keeps full air->ground momentum); only a soft tag slow remains.
	if cs._tag_slow_t > 0.0: max_spd *= 0.50

	if inp.length_squared() > 0.01:
		inp = inp.normalized()
		var fwd := Vector2(-sin(cs.player_yaw), -cos(cs.player_yaw))
		var right := Vector2(cos(cs.player_yaw), -sin(cs.player_yaw))
		var wish_dir := (right * inp.x - fwd * inp.y).normalized()
		var wish_vel := wish_dir * max_spd
		if cs.player_grounded:
			var opposing := cs.player_vel_xz.length_squared() > 0.16 and wish_dir.dot(cs.player_vel_xz.normalized()) < -0.20
			if opposing:
				var brake_step := 82.0 * dt
				if cs.player_vel_xz.length() <= brake_step:
					cs.player_vel_xz = Vector2.ZERO
				else:
					cs.player_vel_xz = cs.player_vel_xz.move_toward(Vector2.ZERO, brake_step)
			else:
				cs.player_vel_xz = cs.player_vel_xz.move_toward(wish_vel, 50.0 * dt)
		else:
			# Authentic Source AirAccelerate: commits jump momentum (no Mario mid-air reverse braking!), allows smooth A/D curves!
			var air_cap := minf(max_spd, 1.35)
			var add_spd := air_cap - cs.player_vel_xz.dot(wish_dir)
			if add_spd > 0.0:
				cs.player_vel_xz += wish_dir * minf(add_spd, 20.0 * dt)
	else:
		var fric := 20.0 if cs.player_grounded else 0.8
		cs.player_vel_xz = cs.player_vel_xz.move_toward(Vector2.ZERO, fric * dt)

	var prev := cs.player_local_xz
	var prev_y := cs.player_y
	var want_tuck := 0.34 if (not cs.player_grounded and cs.player_crouching) else 0.0
	cs._crouch_tuck = lerpf(cs._crouch_tuck, want_tuck, 1.0 - exp(-dt * 24.0))
	if cs.player_vel_xz.length_squared() > 0.0001:
		var sl := CSMapBuilder.slide_xz_3d(cs.player_local_xz, cs.player_vel_xz * dt, cs.player_y + cs._crouch_tuck, 0.44, cs.map_data, p_height, 0.48 if cs.player_grounded else 0.16)
		cs.player_local_xz = sl.xz
		if cs.player_grounded and float(sl.y) > cs.player_y + 0.005:
			var dy_up := float(sl.y) - cs.player_y
			cs.player_y = float(sl.y)
			cs._step_eye_off = clampf(cs._step_eye_off - dy_up, -0.45, 0.0)
		var actual_disp := cs.player_local_xz - prev
		if dt > 0.001:
			var actual_v := actual_disp / dt
			if actual_v.length() < cs.player_vel_xz.length() * 0.45:
				cs.player_vel_xz = actual_v
	cs.player_speed = cs.player_vel_xz.length()

	var floor_y := CSMapBuilder.floor_height_at(cs.player_local_xz, cs.player_y + cs._crouch_tuck, 0.44, cs.map_data, 0.48 if cs.player_grounded else 0.18)
	if cs.player_grounded:
		if floor_y < cs.player_y - 0.38:
			cs.player_grounded = false
			cs._coyote_t = 0.08
		else:
			if absf(floor_y - prev_y) > 0.005 and floor_y != cs.player_y:
				cs._step_eye_off = clampf(cs._step_eye_off - (floor_y - cs.player_y), -0.45, 0.45)
			cs.player_y = floor_y
			cs._coyote_t = 0.08
	else:
		cs._coyote_t = maxf(0.0, cs._coyote_t - dt)
	# Crisp buffered jump on fresh Space press ONLY (disables hold-space infinite auto-bhop!)
	if cs._jump_buf_t > 0.0 and (cs.player_grounded or cs._coyote_t > 0.0):
		cs.player_vy = CSMatchState.JUMP_VEL
		cs.player_grounded = false
		cs._jump_buf_t = 0.0; cs._coyote_t = 0.0
		if cs.game and cs.game.sound: cs.game.sound.play("leap", -16.0, 1.15)
	if not cs.player_grounded:
		cs.player_vy -= CSMatchState.GRAVITY * dt
		cs.player_y += cs.player_vy * dt
		if cs.player_vy > 0.0:
			var c_now := _ceiling_y_at(cs.player_local_xz, prev_y, 0.44, cs.map_data)
			if cs.player_y + p_height > c_now - 0.04:
				cs.player_y = maxf(floor_y, c_now - p_height - 0.04)
				cs.player_vy = 0.0
		if cs.player_y <= floor_y and cs.player_vy <= 0.0:
			var imp := clampf(-cs.player_vy / 9.5, 0.22, 1.0)
			if floor_y > prev_y + 0.05:
				cs._step_eye_off = clampf(cs._step_eye_off - (floor_y - cs.player_y), -0.35, 0.0)
			cs.player_y = floor_y
			cs.player_vy = 0.0
			cs.player_grounded = true
			cs._crouch_tuck = 0.0
			cs._land_dip = -0.095 * imp
			cs._land_slow_t = 0.0
			if is_instance_valid(cs.viewmodel): cs.viewmodel.add_land_dip(imp)
			if cs.game and cs.game.sound:
				if cs.current_map_id in ["de_dust2", "de_mirage"]:
					cs.game.sound.play("step_sand", -12.5, 0.78)
				elif cs.current_map_id == "de_skyport" and cs.player_y > 0.35:
					cs.game.sound.play("step_metal", -12.5, 0.78)
				else:
					cs.game.sound.play("step_stone", -12.5, 0.78)
			alert_bots_to_sound(cs, cs.player_local_xz, 14.0, cs.rules.player_team)
	elif not cs.player_walking and not cs.player_crouching and cs.player_speed > 2.4:
		cs._step_dist += cs.player_speed * dt
		if cs._step_dist >= 1.85:
			cs._step_dist -= 1.85
			if cs.game and cs.game.sound:
				var spitch := cs.rng.randf_range(0.92, 1.08)
				if cs.current_map_id in ["de_dust2", "de_mirage"]:
					cs.game.sound.play("step_sand", -15.5, spitch)
				elif cs.current_map_id == "de_skyport" and cs.player_y > 0.35:
					cs.game.sound.play("step_metal", -15.5, spitch)
				else:
					cs.game.sound.play("step_stone", -15.5, spitch)
			alert_bots_to_sound(cs, cs.player_local_xz, 16.0, cs.rules.player_team)
	else:
		cs._step_dist = 0.0
	var scope_pen := clampf(cs._awp_scope_t / 0.13, 0.0, 1.0) * 0.052 if (cs.scoped_level > 0 and cs._awp_scope_t > 0.0) else 0.0
	cs.live_spread_rad = CoreTacticalBallistics.compute_spread_rad(wcfg, cs.player_speed, cs.player_grounded, cs.player_crouching, cs.scoped_level, cs.recoil_heat, scope_pen)


static func smart_quick_buy(cs: CSMatchState) -> void:
	## Budget-aware CS2 Quick Buy: NEVER wastes $800 pistol-round cash on nades with 0 armor!
	var is_ct := cs.rules.player_team == CoreDefusalRules.Team.CT
	var m := int(cs.player_wallet.get("money", 0))
	var has_prim := not String(cs.player_wallet.get("primary", "")).is_empty()
	if m <= 950 and not has_prim:
		if float(cs.player_wallet.get("armor", 0.0)) < 50.0 and m >= 650:
			cs.buy("kevlar")
		elif m >= 700:
			cs.buy("deagle")
		return
	if m < 2100 and not has_prim:
		if float(cs.player_wallet.get("armor", 0.0)) < 50.0 and m >= 650:
			cs.buy("kevlar")
		elif m >= 700:
			cs.buy("deagle")
		return
	if m < 3550 and not has_prim:
		var budget_r := "famas" if is_ct else "galil"
		var b_cost := 2050 if is_ct else 1800
		if m >= b_cost + 650:
			cs.buy("kevlar")
			cs.buy(budget_r)
		else:
			cs.buy("kevlar")
			cs.buy("mp9")
		if int(cs.player_wallet.get("money", 0)) >= 300:
			cs.buy("smoke")
		return
	cs.buy("kevlar_helmet")
	if not has_prim or String(cs.player_wallet.get("primary", "")) in ["mp9", "famas", "galil"]:
		cs.buy("m4a1" if is_ct else "ak47")
	if is_ct and not bool(cs.player_wallet.get("defuse_kit", false)):
		cs.buy("defuse_kit")
	cs.buy("smoke")
	cs.buy("flash")
	cs.buy("incendiary" if is_ct else "molotov")
	cs.buy("he")


static func update_spectate_camera(cs: CSMatchState) -> void:
	## Collision-safe 3P spectator camera with wall raycast pull-in + alive teammate cycling!
	var spec_bot := cs.current_spectate_bot()
	if spec_bot.is_empty() or not is_instance_valid(spec_bot.node) or not is_instance_valid(cs.fp_cam):
		return
	var bn: Node3D = spec_bot.node
	var origin: Vector3 = cs.map_data.origin
	var b_fwd := -bn.global_basis.z.normalized()
	var pivot := bn.global_position + Vector3.UP * 1.62
	var desired := pivot + Vector3.UP * 0.45 - b_fwd * 2.85
	var wr := CSMapBuilder.raycast_map(pivot - origin, desired - origin, cs.map_data)
	var cam_pos := (origin + Vector3(wr.point) + b_fwd * 0.28) if wr.hit else desired
	cs.fp_cam.global_position = cam_pos
	cs.fp_cam.look_at(bn.global_position + Vector3.UP * 1.38 + b_fwd * 4.5, Vector3.UP)


static func push_damage_arc(cs: CSMatchState, from_xz: Vector2, hs: bool, armored: bool) -> void:
	cs.damage_arcs.append({"from_xz": from_xz, "t": 1.15})
	if cs.damage_arcs.size() > 6:
		cs.damage_arcs.pop_front()
	var ap_p := (0.042 if armored else 0.082) * (1.35 if hs else 1.0)
	var ap_r := (0.022 if armored else 0.042) * (-1.0 if cs.rng.randf() < 0.5 else 1.0)
	cs.recoil_vel += Vector3(ap_p * 18.0, cs.rng.randf_range(-0.32, 0.32), ap_r * 16.0)
	cs._tag_slow_t = maxf(cs._tag_slow_t, 0.34)
	if cs.game and cs.game.sound:
		if hs:
			cs.game.sound.play("cs_dink_helmet" if armored else "cs_hs_flesh", -6.5, 0.94)
		else:
			cs.game.sound.play("cs_kevlar_hit" if armored else "hit", -8.0, 0.95 if armored else 0.78)
	if OS.has_feature("mobile"):
		_AimAssist.haptic("damage")
	cs.mark_hud_dirty()


static func damage_bot(cs: CSMatchState, bot: Dictionary, dmg: float, hs: bool, armored: bool, wid: String, killer_name: String, killer_is_player: bool, hit_dir := Vector3.ZERO, show_hitmarker := true, wallbang := false) -> void:
	var prev_hp := float(bot.hp)
	bot.hp = maxf(0.0, prev_hp - dmg)
	var dealt := prev_hp - float(bot.hp)
	bot.hit_flash = 0.20 if hs else 0.14
	bot["hit_hs"] = hs
	bot["tag_slow_t"] = maxf(float(bot.get("tag_slow_t", 0.0)), 0.42)
	if hit_dir.length_squared() > 0.01:
		var hd := hit_dir.normalized()
		bot["hit_dir"] = hd
		bot["last_heard_xz"] = Vector2(bot.local_xz) - Vector2(hd.x, hd.z).normalized() * 14.0
	bot.alert_t = 4.5
	var lethal := float(bot.hp) <= 0.0 and bool(bot.alive)
	if killer_is_player:
		cs.player_damage_dealt += dealt
		cs._round_dmg_player += dealt
		CSMatchMeta.record_damage(cs, "你", String(bot.name), dealt, hs, true, false)
		if show_hitmarker:
			cs.hitmarker_t = 0.34 if lethal else 0.22
			cs.hitmarker_hs = hs
			cs.hitmarker_kill = lethal
			if OS.has_feature("mobile"):
				_AimAssist.haptic("kill" if lethal else ("crit" if hs else "hit"))
		if cs.game and cs.game.sound:
			if show_hitmarker:
				if hs:
					cs.game.sound.play("cs_dink_helmet" if armored else "cs_hs_flesh", -5.8, cs.rng.randf_range(0.97, 1.04))
				else:
					cs.game.sound.play("cs_kevlar_hit" if armored else "hit", -8.5, cs.rng.randf_range(0.96, 1.08))
			if lethal:
				cs._round_kills += 1
				if hs: cs.player_hs_kills += 1
				cs._kill_emblem_t = 2.1
				cs._kill_emblem_hs = hs
				cs._kill_emblem_n = cs._round_kills
				var chime_id := "cs_kill_%d" % clampi(cs._round_kills, 1, 5)
				cs.game.sound.play(chime_id, -6.2, 1.04 if hs else 1.0)
				if cs._round_kills >= 5:
					cs.game.sound.play_voice("vo_cs_ace", -3.0, 2.0, true)
				elif cs._round_kills == 4:
					cs.game.sound.play_voice("vo_cs_quad", -3.2, 1.8, true)
				elif cs._round_kills == 3:
					cs.game.sound.play_voice("vo_cs_triple", -3.5, 1.6, true)
				elif cs._round_kills == 2:
					cs.game.sound.play_voice("vo_cs_double", -3.8, 1.5, true)
				elif hs:
					cs.game.sound.play_voice("vo_cs_hs", -4.2, 1.8)
				cs._fp_fov_punch = minf(3.8, cs._fp_fov_punch + (1.05 if hs else 0.55))
	if lethal:
		var drop_prim := String(bot.wallet.get("primary", ""))
		var drop_c4 := bool(bot.has_c4)
		var drop_kit := bool(bot.wallet.get("defuse_kit", false))
		bot.alive = false
		bot["death_t"] = 0.001
		bot.deaths = int(bot.deaths) + 1
		CoreTacticalEconomy.reset_on_death(bot.wallet)
		if drop_c4:
			bot.has_c4 = false
			var cb: Node3D = bot.get("c4_back", null) as Node3D
			if is_instance_valid(cb): cb.visible = false
		CSDrops.drop_on_death(cs, drop_prim, drop_c4, Vector2(bot.local_xz), float(bot.get("y", 0.0)), drop_kit)
		if killer_is_player:
			cs.player_kills += 1
			CSMatchMeta.record_kill_stattrak(cs, wid)
			var reward_cfg := {"kill_reward": 300} if wid in ["he", "molo"] else ({"kill_reward": 1500} if wid == "knife_back" else cs.weapon_cfg(wid))
			CoreTacticalEconomy.award_kill(cs.player_wallet, reward_cfg)
			# Deathmatch kill flow: +35 HP + armor refresh + instant active magazine refill!
			if cs.match_format == 2 and cs.player_alive:
				cs.player_hp = minf(100.0, cs.player_hp + 35.0)
				cs.player_wallet["armor"] = 100.0
				var cur_cfg := cs.weapon_cfg(cs.active_weapon_id)
				if int(cur_cfg.get("mag", 0)) > 0:
					cs.mag_ammo[cs.active_weapon_id] = int(cur_cfg.get("mag", 30))
		cs._push_kill(killer_name, String(bot.name), wid, hs, cs.rules.player_team if killer_is_player else (1 - int(bot.team)), wallbang)
	cs.mark_hud_dirty()
