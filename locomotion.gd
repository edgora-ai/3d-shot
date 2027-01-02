extends RefCounted

const Island = preload("res://island.gd")
const RADIUS = .32
const DASH_COST = 19.
const DASH_COOLDOWN = .57
const DASH_BUFFER = .10
const JUMP_BUFFER = .15
const JUMP_SPEED = 9.43
const GRAVITY = 24.
const GLIDE_TURN = 5.4

static func try_jump(body, dt: float) -> bool:
	body.coyote = .122 if body.grounded else maxf(0.,body.coyote-dt)
	if body.jump_buffer<=0. or body.coyote<=0. or body.swimming:
		body.jump_buffer = maxf(0.,body.jump_buffer-dt)
		return false
	body.vertical = JUMP_SPEED
	body.grounded = false
	body.coyote = 0.
	body.jump_buffer = 0.
	return true

static func advance(body, world: Island, dt: float, input: Vector2, running: bool, held: bool, dive_input := 0., extra_floor := -INF) -> float:
	var can_keep: bool = body.gliding or body.vertical < 0.
	body.gliding = not body.grounded and held and can_keep and not body.swimming
	if body.gliding and body.jump_buffer>0.:
		var remaining: float = body.jump_buffer
		var drop: float = remaining*(.5*GRAVITY*remaining-body.vertical)
		var base_f := maxf(maxf(world.footing(body.pos,RADIUS),world.deck_height(body.pos,body.altitude)), extra_floor)
		body.gliding = body.altitude-base_f>drop
	var runner_id: int = int(body.hero.runner) if ("hero" in body and body.hero != null and "runner" in body.hero) else 0
	var br_drop: bool = ("royale" in body) and body.royale != null and body.royale.active and body.royale.dropping
	var lf_spd := 1.05 if (runner_id == 0 and not br_drop) else 1.0 # 凌风 passive: +5% wind-glide & swim speed, -10% sprint stamina drain
	var speed := 11.8 if running else (4.36 if body.aim else 6.76)
	if body.swimming: speed = (9.2 * lf_spd) if running else 5.6
	if body.gliding: speed = (21.2 * lf_spd if not br_drop else 18.2) if running else (14.68 * lf_spd)
	if body.gliding and input==Vector2.ZERO: input = Vector2.UP.rotated(-body.yaw)
	var motion: Vector2 = body.velocity
	if body.dodge>0.:
		body.velocity = body.dash_dir*(12.+body.dodge*41.)
	elif body.gliding and motion.length_squared()>.01:
		var turn := clampf(motion.angle_to(input),-GLIDE_TURN*dt,GLIDE_TURN*dt)
		body.velocity = motion.normalized().rotated(turn)*move_toward(motion.length(),speed*input.length(),dt*24.)
	else:
		var response := 24.
		if body.grounded:
			var over_fwd: bool = input != Vector2.ZERO and motion.length() > speed + 1.2 and motion.normalized().dot(input) > 0.65
			response = 18. if over_fwd else 68.
			if input==Vector2.ZERO: response = 100.
			elif motion.dot(input)<0.: response = 126.
			# Material surface grip modulation (ice/snow slides realistically, wet/sand slightly softer, road/grass crisp)
			if not world.arena.visible and extra_floor <= -1000.0:
				var sk: int = world.surface_kind(body.pos, body.altitude)
				if sk == 3: response *= 0.36
				elif sk == 2 or sk == 4: response *= 0.80
				elif world.is_raining() and sk == 0: response *= 0.78
		elif not body.swimming and input!=Vector2.ZERO:
			var takeoff := smoothstep(JUMP_SPEED-4.8,JUMP_SPEED,body.vertical)
			response = lerpf(24.,62.,takeoff)
			if motion.dot(input)<0.: response = maxf(response,44.)
		body.velocity = motion.move_toward(input*speed,response*dt)
	var previous: Vector2 = body.pos
	# Frame-rate independent steep-cliff uphill gravity limit (also caps dash uphill; disabled on bridges, sky decks & artificial floors!)
	if body.grounded and not body.swimming and extra_floor <= -1000.0 and world.deck_height(body.pos, body.altitude) <= -1000.0:
		var sn := world.slope(body.pos)
		if sn.y < 0.48:
			var downhill := Vector2(sn.x, sn.z)
			if downhill.length_squared() > 0.001:
				var dh_dir := downhill.normalized()
				var up_comp: float = float(body.velocity.dot(-dh_dir))
				if up_comp > 0.0:
					var damp := 1.0 - exp(-dt * 28.0)
					body.velocity += dh_dir * (up_comp * damp)
				if body.dodge <= 0.0:
					body.velocity += dh_dir * (10.5 * (0.48 - sn.y) * dt)
	var step_up := minf(.33,body.velocity.length()*dt*1.1+.002) if body.grounded else .035
	body.pos = world.slide(body.pos,body.velocity*dt,body.altitude+step_up,RADIUS)
	body.velocity = (body.pos-previous)/dt
	if body.gliding:
		# Gliding stays reliably active without exhausting stamina to 0 mid-air!
		if body.stamina > 25.: body.stamina = maxf(25., body.stamina - dt * 2.2)
	elif running and body.swimming and body.dodge <= 0. and body.velocity.length_squared() > 1.:
		body.stamina = maxf(0., body.stamina - dt * 7.5)
	elif running and body.grounded and not body.swimming and body.dodge<=0. and body.velocity.length_squared()>1.:
		body.stamina = maxf(0.,body.stamina-dt*(10.4 if runner_id == 0 else 11.6))
	elif body.dodge<=0.: body.stamina = minf(100.,body.stamina+dt*(20.4 if runner_id == 1 else 17.8)) # 沐雨 passive: +14% stamina recovery!
	if body.stamina<=0. or body.stamina>23.: body.exhausted = body.stamina<=0.
	var land := maxf(maxf(world.footing(body.pos,RADIUS),world.deck_height(body.pos,body.altitude)), extra_floor)
	var waterline := Island.SEA-1.36
	var submerged: bool = body.swimming and (dive_input<0. or body.altitude<waterline-.12) and land<Island.SEA-1.45
	if submerged:
		var climb := (5.8 if held else 0.) + dive_input*5.4
		body.vertical = lerpf(body.vertical,climb,1.-exp(-dt*9.))
		body.altitude = clampf(body.altitude+body.vertical*dt,land+.35,waterline)
		body.grounded = body.altitude>=waterline-.01
		if body.grounded or body.altitude <= land + 0.36: body.vertical = 0.
		body.gliding = false
		body.swimming = land<Island.SEA-.78 and body.altitude<Island.SEA-.55
		return land
	var support := maxf(land,waterline)
	body.vertical = maxf(-48.0, body.vertical - dt * GRAVITY)
	if body.gliding:
		if br_drop:
			body.vertical = maxf(body.vertical, -1.35 if running else -1.84)
		elif running:
			# Dive-to-lift aerodynamic energy curve: Shift dives fast to gain airspeed; releasing Shift converts excess speed into lift!
			body.vertical = maxf(body.vertical, -4.15)
		else:
			var excess_spd := maxf(0.0, body.velocity.length() - 16.8)
			var aero_lift := clampf(excess_spd * 0.42, 0.0, 1.85)
			var base_sink := -1.56 if runner_id == 1 else -1.84 # 沐雨 passive: gentler wind-glide float
			body.vertical = maxf(body.vertical, base_sink + aero_lift)
	body.altitude += body.vertical*dt
	# Prevent jumping/ascending up through bridge, sky-island, or interior ceilings!
	if body.vertical > 0.0:
		var ceil_y: float = world.deck_ceiling_y(body.pos, body.altitude)
		if world.has_meta("interiors_ref"):
			var intr_c = world.get_meta("interiors_ref")
			if intr_c and intr_c.visible and intr_c.has_method("ceiling_height"):
				ceil_y = minf(ceil_y, float(intr_c.ceiling_height(body.pos, body.altitude)))
		if ceil_y < INF and body.altitude + 1.82 > ceil_y:
			body.altitude = minf(body.altitude, ceil_y - 1.82)
			body.vertical = 0.0
	# High-speed cliff/sky dive into deep ocean plunges smoothly underwater instead of concrete-clamping at surface!
	if not body.grounded and land < Island.SEA - 1.65 and body.altitude <= waterline and body.vertical < -10.5:
		body.vertical = clampf(body.vertical * 0.32, -8.5, -2.8)
		body.altitude = maxf(land + 0.45, waterline - 0.16)
		body.grounded = false
		body.gliding = false
		body.swimming = true
		return land
	var on_floor: bool = body.altitude<=support or (body.grounded and body.altitude-support<.48)
	if on_floor:
		body.altitude = support
		body.vertical = 0.
		body.gliding = false
	body.grounded = on_floor
	if body.swimming:
		body.swimming = land < Island.SEA - 0.78 and body.altitude < Island.SEA - 0.55
	else:
		body.swimming = land < Island.SEA - 1.05 and body.altitude < Island.SEA - 0.78
	return land
