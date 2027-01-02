class_name SkywakeTacticalPosture
extends RefCounted
## Layer 3 PUBG-Grade Tactical Posture Controller (Prone Crawling, Q/E Lean Peek & Obstacle Vaulting).
## Strictly zero-impact when inactive so all existing Open World / CS Golden Baselines remain 0.000% unchanged.

const VAULT_DURATION := 0.40


static func clear_posture(g: Node, clear_crouch := false) -> void:
	g.prone = false
	g.lean_dir = 0
	g.vault_t = 0.0
	if clear_crouch:
		g.crouching = false
		g.stealth_hidden = false
	if is_instance_valid(g.hero):
		g.hero.prone = false
		g.hero.lean_dir = 0.0
		g.hero.vault_blend = 0.0


static func toggle_prone(g: Node) -> bool:
	if g.driving or g.boating or g.swimming or g.climbing or g.riding or g.gliding or g.shield_surfing:
		return false
	if g.arena.visible or g.party.active or (g.royale != null and g.royale.active and g.royale.dropping):
		return false
	if not g.grounded:
		return false
	g.prone = not g.prone
	if g.prone:
		g.crouching = false
		g.vault_t = 0.0
		if g.sound: g.sound.play("step", -14.0, 0.58)
	else:
		if g.sound: g.sound.play("step", -16.0, 1.05)
	return true


static func toggle_lean(g: Node, dir: int) -> bool:
	if g.driving or g.boating or g.swimming or g.climbing or g.riding or g.gliding or g.shield_surfing:
		return false
	if g.arena.visible or g.party.active or (g.royale != null and g.royale.active and g.royale.dropping):
		return false
	var target := 0 if int(g.lean_dir) == dir else clampi(dir, -1, 1)
	g.lean_dir = target
	if g.sound: g.sound.play("click", -22.0, 1.15 if target != 0 else 0.85)
	return true


static func try_vault(g: Node) -> bool:
	## Detects waist/chest-high cover (0.45m..1.55m) directly ahead with clear top & landing zone and vaults over smoothly!
	if g.vault_t > 0.0 or g.driving or g.boating or g.swimming or g.climbing or g.riding or g.gliding or g.shield_surfing or g.prone:
		return false
	if not g.grounded or g.arena.visible or g.party.active or g.in_safe_interior():
		return false
	var fwd := Vector2(-sin(g.yaw), -cos(g.yaw)).normalized()
	var p0: Vector2 = g.pos
	var alt0: float = g.altitude
	var p_mid := p0 + fwd * 0.78
	var p_far := p0 + fwd * 1.72
	var mid_terrain: float = g.world.height(p_mid)
	var mid_deck: float = g.world.deck_height(p_mid, alt0 + 1.65)
	var mid_h: float = maxf(mid_terrain, mid_deck)
	var far_h: float = maxf(g.world.height(p_far), g.world.deck_height(p_far, alt0 + 1.65))
	var hit_low_wall: bool = g.world.blocked(p_mid, alt0 + 0.55, 0.34)
	if not hit_low_wall and g.world.story and g.world.story.visible:
		hit_low_wall = bool(g.world.story.resolve_prop_collision(p_mid, alt0 + 0.55, 0.34).hit)
	var steep_step: bool = float(g.world.slope(p_mid).y) < 0.65 or mid_deck > mid_terrain + 0.25
	var low_ledge := (mid_h - alt0) >= 0.45 and (mid_h - alt0) <= 1.55 and steep_step
	if not hit_low_wall and not low_ledge:
		return false
	# Verify clearance ABOVE obstacle (1.68m) so player never vaults through full-height building walls!
	if g.world.blocked(p_mid, alt0 + 1.68, 0.34):
		return false
	if g.world.story and g.world.story.visible and bool(g.world.story.resolve_prop_collision(p_mid, alt0 + 1.68, 0.34).hit):
		return false
	if g.interiors and g.interiors.visible and g.interiors.ray_blocked(Vector3(p0.x, alt0 + 1.15, p0.y), Vector3(p_far.x, alt0 + 1.15, p_far.y)):
		return false
	var far_y := maxf(g.world.footing(p_far, g.BODY_RADIUS), g.world.deck_height(p_far, alt0 + 1.65))
	var end_xz := p_far
	var end_y := far_y
	if g.has_method("is_spot_clear"):
		if not g.is_spot_clear(p_far, maxf(alt0, far_y) + 0.45, g.BODY_RADIUS):
			var mid_y := maxf(g.world.footing(p_mid, g.BODY_RADIUS), mid_deck)
			if g.is_spot_clear(p_mid, maxf(alt0, mid_y) + 0.45, g.BODY_RADIUS):
				end_xz = p_mid; end_y = mid_y
			else:
				return false
	elif g.world.blocked(p_far, maxf(alt0, far_h) + 0.55, 0.36):
		return false
	var sea_level: float = float(g.world.SEA) if g.world != null else 3.5
	if end_y <= sea_level + 0.05 or end_y > alt0 + 1.60:
		return false
	var apex_y := maxf(maxf(alt0, end_y) + 0.82, mid_h + 0.25)
	if g.world.blocked(p_mid, apex_y + 0.85, 0.34):
		return false
	g.vault_t = VAULT_DURATION
	g.vault_start = Vector3(p0.x, alt0, p0.y)
	g.vault_apex = Vector3(p_mid.x, apex_y, p_mid.y)
	g.vault_end = Vector3(end_xz.x, end_y, end_xz.y)
	g.crouching = false
	g.prone = false
	g.lean_dir = 0
	g.grounded = false
	g.vertical = 0.0
	if g.fx:
		g.fx.burst_dir(Vector3(p0.x, alt0 + 0.15, p0.y), Vector3.UP, "e2dcc8", 8, 0.9, 0.7)
	if g.sound:
		g.sound.play("step", -10.0, 0.82)
		g.sound.play("dash", -15.0, 1.25)
	return true


static func tick_vault(g: Node, dt: float) -> bool:
	if g.vault_t <= 0.0:
		if is_instance_valid(g.hero):
			g.hero.vault_blend = lerpf(g.hero.vault_blend, 0.0, minf(1.0, dt * 14.0))
		return false
	g.vault_t = maxf(0.0, float(g.vault_t) - dt)
	var u := 1.0 - clampf(float(g.vault_t) / VAULT_DURATION, 0.0, 1.0)
	# Quadratic Bezier vault arc from takeoff -> obstacle apex -> clean landing
	var omt := 1.0 - u
	var pos3: Vector3 = (omt * omt) * Vector3(g.vault_start) + (2.0 * omt * u) * Vector3(g.vault_apex) + (u * u) * Vector3(g.vault_end)
	g.pos = Vector2(pos3.x, pos3.z)
	g.altitude = pos3.y
	var dir2 := Vector2(g.vault_end.x - g.vault_start.x, g.vault_end.z - g.vault_start.z)
	if dir2.length_squared() > 0.01:
		g.hero.rotation.y = lerp_angle(g.hero.rotation.y, atan2(-dir2.x, -dir2.y), minf(1.0, dt * 18.0))
	if g.has_method("place_hero"):
		g.place_hero(maxf(g.world.footing(g.pos, g.BODY_RADIUS), g.world.deck_height(g.pos, g.altitude)))
	else:
		g.hero.position = pos3
	g.hero.vault_blend = sin(u * PI)
	if g.vault_t <= 0.0:
		g.grounded = true
		g.vertical = 0.0
		g.hero.landing = maxf(g.hero.landing, 0.55)
		g.hero.vault_blend = 0.0
		if g.sound: g.sound.play("step", -12.0, 0.78)
		if g.fx: g.fx.burst_dir(pos3 + Vector3.UP * 0.1, Vector3.UP, "e2dcc8", 8, 0.85, 0.75)
	return true


static func tick_posture(g: Node, dt: float) -> void:
	# Auto-exit prone/lean on incompatible locomotion states (strict state_matrix cleanup!)
	if g.driving or g.boating or g.swimming or g.climbing or g.riding or g.gliding or g.shield_surfing or not g.grounded or g.dodge > 0.02:
		if g.prone or int(g.lean_dir) != 0:
			g.prone = false
			g.lean_dir = 0
	# Pressing Shift+Move (or Mobile Sprint) while prone stands straight up into sprint (PUBG flow!)
	var sprint_in: bool = g.keys.has(KEY_SHIFT) or bool(g.touch_sprint)
	if g.prone and sprint_in and g.wish().length_squared() > 0.15:
		g.prone = false
		g.crouching = false
		if g.sound: g.sound.play("step", -16.0, 1.08)
	# Smooth lean blend & auto-release on fast sprinting
	var sprinting: bool = sprint_in and not g.aim and not g.crouching and not g.prone and g.velocity.length() > 4.2
	if sprinting and int(g.lean_dir) != 0:
		g.lean_dir = 0
	g.lean_blend = lerpf(float(g.lean_blend), float(g.lean_dir), 1.0 - exp(-dt * 14.0))
	if absf(float(g.lean_blend)) < 0.002 and int(g.lean_dir) == 0:
		g.lean_blend = 0.0

	if not is_instance_valid(g.hero):
		return
	g.hero.prone = g.prone
	g.hero.lean_dir = float(g.lean_blend)
	if g.prone:
		# Align prone body flush to local terrain slope!
		var sn: Vector3 = g.world.slope(g.pos)
		var fwd3 := Vector3(-sin(g.hero.rotation.y), 0.0, -cos(g.hero.rotation.y)).normalized()
		var right3 := fwd3.cross(Vector3.UP).normalized()
		var tp := clampf(asin(clampf(sn.dot(fwd3), -0.48, 0.48)), -0.46, 0.46)
		var tr := clampf(-asin(clampf(sn.dot(right3), -0.42, 0.42)), -0.40, 0.40)
		g.hero.prone_pitch = lerpf(g.hero.prone_pitch, tp, 1.0 - exp(-dt * 12.0))
		g.hero.prone_roll = lerpf(g.hero.prone_roll, tr, 1.0 - exp(-dt * 12.0))
		var crawl_spd: float = g.velocity.length()
		if crawl_spd > 0.18:
			g.hero.prone_phase = fposmod(g.hero.prone_phase + crawl_spd * dt * 4.2, TAU)
			g._prone_step_acc = float(g._prone_step_acc) + crawl_spd * dt
			if float(g._prone_step_acc) >= 0.95:
				g._prone_step_acc = 0.0
				if g.sound: g.sound.play("step", -22.0, randf_range(0.55, 0.68))
		# Prone stealth bonus in grass, sand, snow, or foliage cover!
		var sf: int = g.world.surface_kind(g.pos, g.altitude)
		if sf in [1, 2, 3]:
			g.stealth_hidden = true
	else:
		g.hero.prone_pitch = lerpf(g.hero.prone_pitch, 0.0, 1.0 - exp(-dt * 12.0))
		g.hero.prone_roll = lerpf(g.hero.prone_roll, 0.0, 1.0 - exp(-dt * 12.0))
		g._prone_step_acc = 0.0
