extends RefCounted
## Layer 3 Skywake Citizen Combat Strike, Aim Surrender, Dialogue & Collision Reactions.
## Extracted from world_life.gd to enforce the <= 1,200 LOC module ceiling with zero API change.


static func knockdown_citizen(wl, c: Dictionary, push_dir: Vector2, fx_ref = null, sound_ref = null) -> void:
	var cn: Node3D = c.node
	if not is_instance_valid(cn) or not cn.visible:
		return
	var rng: RandomNumberGenerator = wl.rng
	var pdir := push_dir.normalized() if push_dir.length_squared() > 0.01 else Vector2.RIGHT
	c.state = 5
	c.pair_idx = -1
	c.down_t = 1.65
	c.recover_t = 0.65
	c.down_roll = rng.randf_range(-0.22, 0.22)
	c.hit_stagger = 0.55
	c.hit_vel = pdir * 9.5
	c.hop_y = 0.52
	c.flee_dir = pdir
	c.wary_t = 24.0
	c.bubble = wl.REACT_DOWN[rng.randi() % wl.REACT_DOWN.size()]
	c.bubble_col = Color("ff6e5e")
	c.bubble_time = 4.6
	cn.rotation.y = atan2(pdir.x, pdir.y)
	if fx_ref:
		fx_ref.burst_dir(cn.position + Vector3.UP * 0.9, Vector3(pdir.x, 0.45, pdir.y), "ffaa72", 14, 1.25, 0.85)
		fx_ref.pulse(cn.position + Vector3.UP * 0.15, "e8dcc4", 2.6, Vector3.UP)
	if sound_ref:
		sound_ref.play("hit", -10.0, 0.78)


static func knockdown_in_radius(wl, at: Vector3, radius: float, fx_ref = null, sound_ref = null) -> int:
	if not wl.visible:
		return 0
	var count := 0
	for c in wl.citizens:
		var cn: Node3D = c.node
		if not is_instance_valid(cn) or not cn.visible:
			continue
		if cn.position.distance_to(at) <= radius:
			var away := Vector2(cn.position.x - at.x, cn.position.z - at.z)
			knockdown_citizen(wl, c, away, fx_ref, sound_ref)
			count += 1
	return count


static func apply_citizen_strike(wl, c: Dictionary, push_dir: Vector2, power: float, hit_pos: Vector3, fx_ref, sound_ref) -> void:
	if power >= 48.0:
		knockdown_citizen(wl, c, push_dir, fx_ref, sound_ref)
		wl.disturb(hit_pos, 24.0, "strike", fx_ref, sound_ref)
		return
	var rng: RandomNumberGenerator = wl.rng
	var cn: Node3D = c.node
	c.hit_stagger = clampf(0.68 + power * 0.008, 0.65, 1.15)
	c.hit_vel = push_dir * clampf(4.8 + power * 0.14, 5.0, 12.5)
	c.hit_lean = push_dir.rotated(cn.rotation.y)
	c.state = 2
	c.pair_idx = -1
	c.react_timer = rng.randf_range(4.8, 7.2)
	c.flee_dir = push_dir
	c.wary_t = 20.0
	c.hop_y = 0.28
	c.bubble = wl.REACT_HIT[rng.randi() % wl.REACT_HIT.size()]
	c.bubble_col = Color("ff7868")
	c.bubble_time = 4.6
	if fx_ref:
		fx_ref.burst_dir(hit_pos, Vector3(push_dir.x, 0.35, push_dir.y), "ffaa72", 14, 1.15, 0.72)
		fx_ref.pulse(hit_pos, "ff8c64", 2.4, Vector3(push_dir.x, 0.1, push_dir.y).normalized())
	if sound_ref:
		sound_ref.play("hit", -10.5, rng.randf_range(0.92, 1.18))
	for other in wl.citizens:
		if other == c:
			continue
		var onode: Node3D = other.node
		if not is_instance_valid(onode) or not onode.visible:
			continue
		var od := onode.position.distance_to(hit_pos)
		if od < 18.0:
			var away := Vector2(onode.position.x - hit_pos.x, onode.position.z - hit_pos.z)
			other.flee_dir = away.normalized() if away.length_squared() > 0.04 else Vector2.RIGHT
			other.wary_t = maxf(float(other.wary_t), 15.0)
			if int(other.state) != 2:
				other.state = 1
				other.pair_idx = -1
				other.react_timer = rng.randf_range(3.0, 4.8)
				other.hop_y = 0.34
				if float(other.bubble_time) <= 0.5:
					other.bubble = wl.REACT_WITNESS[rng.randi() % wl.REACT_WITNESS.size()]
					other.bubble_col = Color("ffd07a")
					other.bubble_time = 3.8
	wl.disturb(hit_pos, 22.0, "strike", fx_ref, sound_ref)


static func hit_citizens_melee(wl, origin: Vector3, dir2: Vector2, reach: float, power: float, fx_ref = null, sound_ref = null) -> Dictionary:
	if not wl.visible:
		return {"hit": false}
	var count := 0
	var first_pos := Vector3.ZERO
	var first_name := ""
	for c in wl.citizens:
		var cn: Node3D = c.node
		if not is_instance_valid(cn) or not cn.visible:
			continue
		var c_mid := cn.position + Vector3.UP * 1.05
		var off := c_mid - origin
		if off.length() > reach + 0.65:
			continue
		var flat_off := Vector2(off.x, off.z)
		if flat_off.length_squared() > 0.04 and flat_off.normalized().dot(dir2) < -0.15:
			continue
		var push := flat_off.normalized() if flat_off.length_squared() > 0.02 else dir2
		apply_citizen_strike(wl, c, push, power, c_mid, fx_ref, sound_ref)
		count += 1
		if count == 1:
			first_pos = c_mid
			first_name = String(c.name)
	return {"hit": count > 0, "count": count, "pos": first_pos, "name": first_name}


static func hit_citizens_ray(wl, origin: Vector3, dir: Vector3, max_dist: float, power: float, fx_ref = null, sound_ref = null) -> Dictionary:
	if not wl.visible:
		return {"hit": false}
	var best_d := max_dist
	var best_c: Dictionary = {}
	var best_p := Vector3.ZERO
	for c in wl.citizens:
		var cn: Node3D = c.node
		if not is_instance_valid(cn) or not cn.visible:
			continue
		var c_mid := cn.position + Vector3.UP * 1.02
		var ray := c_mid - origin
		var depth := ray.dot(dir)
		if depth < 0.4 or depth > best_d:
			continue
		var perp := (ray - dir * depth).length()
		if perp <= 0.62:
			best_d = depth
			best_c = c
			best_p = origin + dir * depth
	if not best_c.is_empty():
		var push := Vector2(dir.x, dir.z)
		push = push.normalized() if push.length_squared() > 0.01 else Vector2.UP
		apply_citizen_strike(wl, best_c, push, power, best_p, fx_ref, sound_ref)
		return {"hit": true, "dist": best_d, "pos": best_p, "name": String(best_c.name)}
	return {"hit": false}


static func hit_citizens_point(wl, point: Vector3, radius: float, push3: Vector3, power: float, fx_ref = null, sound_ref = null) -> bool:
	if not wl.visible:
		return false
	var any := false
	for c in wl.citizens:
		var cn: Node3D = c.node
		if not is_instance_valid(cn) or not cn.visible:
			continue
		var c_mid := cn.position + Vector3.UP * 1.02
		if c_mid.distance_to(point) <= radius:
			var push := Vector2(push3.x, push3.z)
			if push.length_squared() < 0.01:
				push = Vector2(c_mid.x - point.x, c_mid.z - point.z)
			push = push.normalized() if push.length_squared() > 0.01 else Vector2.RIGHT
			apply_citizen_strike(wl, c, push, power, c_mid, fx_ref, sound_ref)
			any = true
	return any


static func hit_citizens_segment(wl, seg_a: Vector3, seg_b: Vector3, radius: float, push3: Vector3, power: float, fx_ref = null, sound_ref = null) -> bool:
	if not wl.visible:
		return false
	var any := false
	for c in wl.citizens:
		var cn: Node3D = c.node
		if not is_instance_valid(cn) or not cn.visible:
			continue
		var c_mid := cn.position + Vector3.UP * 1.02
		var closest := Geometry3D.get_closest_point_to_segment(c_mid, seg_a, seg_b)
		if c_mid.distance_to(closest) <= radius:
			var push := Vector2(push3.x, push3.z)
			if push.length_squared() < 0.01:
				push = Vector2(c_mid.x - closest.x, c_mid.z - closest.z)
			push = push.normalized() if push.length_squared() > 0.01 else Vector2.RIGHT
			apply_citizen_strike(wl, c, push, power, c_mid, fx_ref, sound_ref)
			any = true
	return any


static func nearest_citizen(wl, pos: Vector3, max_dist := 4.8) -> int:
	if not wl.visible:
		return -1
	var best := -1
	var best_d := max_dist
	for i in wl.citizens.size():
		var c: Dictionary = wl.citizens[i]
		if not (int(c.state) in [0, 1, 3]):
			continue
		var cn: Node3D = c.node
		if not is_instance_valid(cn) or not cn.visible:
			continue
		var d := pos.distance_to(cn.position)
		if d < best_d:
			best_d = d
			best = i
	return best


static func calm_nearby_citizens(wl, origin: Vector3, radius := 24.0) -> void:
	for c in wl.citizens:
		var cn: Node3D = c.node
		if is_instance_valid(cn) and cn.position.distance_to(origin) < radius:
			c.wary_t = 0.0
			if int(c.state) in [1, 2, 4]:
				c.state = 0
				c.react_timer = 0.0


static func react_to_aim(wl, cam_pos: Vector3, cam_dir: Vector3, max_dist := 14.0, sound_ref = null, los_fn: Callable = Callable()) -> int:
	if not wl.visible:
		return 0
	var rng: RandomNumberGenerator = wl.rng
	var count := 0
	for c in wl.citizens:
		if int(c.state) == 5:
			continue
		var cn: Node3D = c.node
		if not is_instance_valid(cn) or not cn.visible:
			continue
		var target_pt := cn.position + Vector3.UP * 1.15
		var to_c := target_pt - cam_pos
		var depth := to_c.dot(cam_dir)
		if depth < 0.8 or depth > max_dist:
			continue
		var perp := (to_c - cam_dir * depth).length()
		var align := to_c.normalized().dot(cam_dir)
		if align > 0.945 or perp < 1.05:
			if los_fn.is_valid() and not bool(los_fn.call(cam_pos, target_pt)):
				continue
			var was_surrender: bool = int(c.state) == 4
			c.state = 4
			c.pair_idx = -1
			c.react_timer = maxf(float(c.react_timer), 2.4)
			c.wary_t = maxf(float(c.wary_t), 12.0)
			c.flee_dir = Vector2.ZERO
			if not was_surrender or float(c.bubble_time) <= 0.35:
				c.bubble = wl.REACT_AIM[rng.randi() % wl.REACT_AIM.size()]
				c.bubble_col = Color("ff8f6b")
				c.bubble_time = 3.2
			if not was_surrender and sound_ref and wl.chatter_sound_cd <= 0.0:
				wl.chatter_sound_cd = 1.6
				sound_ref.play("harp", -16.0, 1.48)
			count += 1
	return count


static func talk_to_citizen(wl, idx: int, player_pos: Vector3) -> Dictionary:
	if idx < 0 or idx >= wl.citizens.size():
		return {}
	var c: Dictionary = wl.citizens[idx]
	var cn: Node3D = c.node
	var to_p := Vector2(player_pos.x - cn.position.x, player_pos.z - cn.position.z)
	if to_p.length_squared() > 0.04:
		cn.rotation.y = atan2(-to_p.x, -to_p.y)
	c.state = 1
	c.pair_idx = -1
	c.react_timer = 4.5
	c.greet_t = 1.6
	c.wary_t = maxf(0.0, float(c.wary_t) - 10.0)
	c.flee_dir = Vector2.ZERO
	var first_tip: bool = not bool(c.get("talked", false))
	c.talked = true
	var t_idx: int = int(c.get("tip_idx", 0))
	var line: String = wl.CITIZEN_CHAT_TIPS[t_idx % wl.CITIZEN_CHAT_TIPS.size()]
	c.tip_idx = (t_idx + 1) % wl.CITIZEN_CHAT_TIPS.size()
	c.bubble = line
	c.bubble_col = Color("84ffeb")
	c.bubble_time = 5.4
	return {"name": String(c.name), "text": line, "pos": cn.position, "first_tip": first_tip, "wary": float(c.wary_t) > 1.0}


static func resolve_citizen_collision(wl, xz: Vector2, alt: float, radius: float, is_car: bool, mover_speed := 0.0, fx_ref = null, sound_ref = null) -> Vector2:
	if not wl.visible:
		return xz
	var world = wl.world
	var rng: RandomNumberGenerator = wl.rng
	var out := xz
	var min_d := (radius + 0.55) if not is_car else (radius + 0.95)
	for c in wl.citizens:
		var cn: Node3D = c.node
		if not is_instance_valid(cn) or not cn.visible:
			continue
		if absf(alt - cn.position.y) > 2.2:
			continue
		var cp: Vector2 = c.pos
		var diff := out - cp
		var d := diff.length()
		if d < min_d:
			var nrm := diff / maxf(0.01, d)
			if is_car:
				var dodge_dir := -nrm
				var new_cp := out + dodge_dir * (min_d + 0.65)
				var new_h: float = world.height(new_cp)
				if new_h > world.SEA + 0.35 and not world.blocked(new_cp, new_h + 0.5, 0.35):
					c.pos = new_cp
					cn.position = Vector3(new_cp.x, new_h + 0.25, new_cp.y)
				if mover_speed >= 8.5 and int(c.state) != 5:
					knockdown_citizen(wl, c, dodge_dir, fx_ref, sound_ref)
					wl.last_car_knockdown = cn.position
				elif int(c.state) != 5:
					c.state = 1
					c.hit_stagger = 0.55
					c.hit_vel = dodge_dir * 4.5
					c.hit_lean = dodge_dir.rotated(cn.rotation.y)
					c.hop_y = 0.45
					c.react_timer = 2.8
					c.flee_dir = dodge_dir
					if float(c.bubble_time) <= 0.4:
						c.bubble = wl.REACT_CAR[rng.randi() % wl.REACT_CAR.size()]
						c.bubble_col = Color("ffd87a")
						c.bubble_time = 3.6
			else:
				out = cp + nrm * min_d
				if mover_speed >= 7.2 and float(c.hit_stagger) <= 0.05:
					var push_d := -nrm
					c.hit_stagger = 0.42
					c.hit_vel = push_d * clampf(mover_speed * 0.32, 2.4, 5.2)
					c.hit_lean = push_d.rotated(cn.rotation.y)
					c.state = 1
					c.pair_idx = -1
					c.react_timer = 2.0
					c.flee_dir = Vector2.ZERO
					if float(c.bubble_time) <= 0.4:
						c.bubble = wl.REACT_BUMP[rng.randi() % wl.REACT_BUMP.size()]
						c.bubble_col = Color("ffd88a")
						c.bubble_time = 2.8
	return out
