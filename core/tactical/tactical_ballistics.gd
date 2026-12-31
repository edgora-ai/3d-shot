class_name CoreTacticalBallistics
extends RefCounted
## Layer 1 Reusable Tactical Shooter Ballistics, Spray Pattern, Counter-Strafe & Smoke Occlusion Engine.
## ZERO game-specific imports or symbols. Consumes data-driven weapon dictionaries (JSON).

const HIT_HEAD := "head"
const HIT_CHEST := "chest"
const HIT_STOMACH := "stomach"
const HIT_LIMB := "limb"

const COUNTER_STRAFE_SPEED_MPS := 1.35


static func spray_offset_deg(weapon_cfg: Dictionary, shot_index: int) -> Vector2:
	## Returns deterministic (yaw_deg, pitch_deg) spray kick for bullet index (0-based).
	var pattern: Array = weapon_cfg.get("spray", [])
	if pattern.is_empty():
		return Vector2.ZERO
	var idx := clampi(shot_index, 0, pattern.size() - 1)
	var pt: Variant = pattern[idx]
	if pt is Array and pt.size() >= 2:
		return Vector2(float(pt[0]), float(pt[1]))
	return Vector2.ZERO


static func is_counter_strafed(horiz_speed: float, grounded: bool, crouching := false) -> bool:
	if not grounded:
		return false
	if crouching and horiz_speed <= 2.75:
		return true
	return horiz_speed <= COUNTER_STRAFE_SPEED_MPS


static func compute_spread_rad(
	weapon_cfg: Dictionary,
	horiz_speed: float,
	grounded: bool,
	crouching: bool,
	scoped_level: int,
	recoil_heat: float,
	scope_settle_pen := 0.0
) -> float:
	## Computes live half-cone inaccuracy angle in radians (true CS counter-strafe + accurate crab-walk + weapon-tuned bloom & jump penalty!).
	var base := float(weapon_cfg.get("base_spread", 0.0025))
	if bool(weapon_cfg.get("scoped", false)) and scoped_level <= 0:
		base = float(weapon_cfg.get("unscoped_spread", 0.055))
	var move_max := float(weapon_cfg.get("move_spread", 0.045))
	var move_frac := 0.0
	if not is_counter_strafed(horiz_speed, grounded, crouching):
		var ref_spd := maxf(2.0, float(weapon_cfg.get("move_speed", 5.5)))
		move_frac = clampf((horiz_speed - COUNTER_STRAFE_SPEED_MPS) / maxf(1.0, ref_spd - COUNTER_STRAFE_SPEED_MPS), 0.0, 1.35)
	var air_pen := float(weapon_cfg.get("air_spread", 0.078)) if not grounded else 0.0
	var crouch_mul := 0.72 if (crouching and grounded) else 1.0
	var heat_max := float(weapon_cfg.get("heat_spread", 0.022))
	var heat_pen := clampf(recoil_heat, 0.0, 1.0) * heat_max
	return (base + move_max * move_frac * move_frac + heat_pen + maxf(0.0, scope_settle_pen)) * crouch_mul + air_pen


static func apply_ballistic_direction(
	forward: Vector3,
	right: Vector3,
	up: Vector3,
	weapon_cfg: Dictionary,
	shot_index: int,
	spread_rad: float,
	rng: RandomNumberGenerator
) -> Vector3:
	## Combines deterministic spray pattern kick + stochastic spread cone around forward aim ray.
	var kick_deg := spray_offset_deg(weapon_cfg, shot_index)
	var yaw_rad := deg_to_rad(kick_deg.x)
	var pitch_rad := deg_to_rad(kick_deg.y)
	var rand_a := rng.randf() * TAU
	var rand_r := sqrt(rng.randf()) * spread_rad
	var sx := sin(yaw_rad) + cos(rand_a) * rand_r
	var sy := sin(pitch_rad) + sin(rand_a) * rand_r
	return (forward + right * sx + up * sy).normalized()


static func classify_hitbox(hit_y: float, feet_y: float, actor_height := 1.72) -> String:
	var h := clampf((hit_y - feet_y) / maxf(0.4, actor_height), 0.0, 1.1)
	if h >= 0.80:
		return HIT_HEAD
	if h >= 0.56:
		return HIT_CHEST
	if h >= 0.40:
		return HIT_STOMACH
	return HIT_LIMB


static func compute_damage(
	weapon_cfg: Dictionary,
	zone: String,
	distance_m: float,
	target_armor: float,
	target_helmet: bool
) -> Dictionary:
	## Authentic CS damage equation: zone multiplier, range falloff, Kevlar/Helmet absorption & armor wear.
	var base := float(weapon_cfg.get("damage", 32.0))
	var falloff := float(weapon_cfg.get("falloff_per_10m", 0.03))
	var dist_mul := pow(clampf(1.0 - falloff, 0.5, 1.0), maxf(0.0, distance_m) / 10.0)
	var zone_mul := 1.0
	if zone == HIT_HEAD:
		zone_mul = float(weapon_cfg.get("head_mult", 4.0))
	elif zone == HIT_STOMACH:
		zone_mul = 1.25
	elif zone == HIT_LIMB:
		zone_mul = 0.75
	var raw := base * dist_mul * zone_mul
	var armored := false
	if target_armor > 0.0:
		if zone == HIT_HEAD:
			armored = target_helmet
		elif zone == HIT_CHEST or zone == HIT_STOMACH:
			armored = true
	var hp_dmg := raw
	var armor_dmg := 0.0
	if armored:
		var pen := clampf(float(weapon_cfg.get("armor_pen", 0.70)), 0.15, 1.0)
		hp_dmg = raw * pen
		armor_dmg = minf(target_armor, (raw - hp_dmg) * 0.50)
	return {
		"hp_damage": roundf(hp_dmg * 10.0) * 0.1,
		"armor_damage": roundf(armor_dmg * 10.0) * 0.1,
		"headshot": zone == HIT_HEAD,
		"armored": armored,
		"zone": zone,
	}


static func ray_blocked_by_smoke(
	seg_a: Vector3,
	seg_b: Vector3,
	smoke_clouds: Array,
	default_radius := 4.4
) -> bool:
	## Segment-vs-sphere test used by BOTH CS 5v5 bots and Battle Royale AI to enforce genuine smoke occlusion.
	var ab := seg_b - seg_a
	var ab_len_sq := ab.length_squared()
	if ab_len_sq < 0.0001:
		return false
	for sc in smoke_clouds:
		if not (sc is Dictionary):
			continue
		if float(sc.get("life", 0.0)) <= 0.15:
			continue
		var center: Vector3 = sc.get("pos", Vector3.ZERO) + Vector3.UP * 1.4
		var rad := float(sc.get("radius", default_radius))
		var t := clampf((center - seg_a).dot(ab) / ab_len_sq, 0.0, 1.0)
		var closest := seg_a + ab * t
		if closest.distance_squared_to(center) <= rad * rad:
			return true
	return false


static func flash_intensity(
	flash_pos: Vector3,
	viewer_eye: Vector3,
	viewer_fwd: Vector3,
	has_los: bool,
	max_range := 28.0
) -> float:
	## Returns 0.0..1.0 flashbang blind intensity based on LOS, distance, and facing dot product.
	if not has_los:
		return 0.0
	var to_flash := flash_pos - viewer_eye
	var dist := to_flash.length()
	if dist > max_range or dist < 0.05:
		return 0.0
	var dir := to_flash / dist
	var facing := viewer_fwd.normalized().dot(dir)
	var dist_f := clampf(1.0 - (dist / max_range) * 0.72, 0.18, 1.0)
	if facing >= 0.45:
		return clampf(dist_f * 1.0, 0.0, 1.0)
	if facing >= -0.10:
		return clampf(dist_f * 0.52, 0.0, 0.65)
	return clampf(dist_f * 0.18, 0.0, 0.25)
