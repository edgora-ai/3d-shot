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

static func advance(body, world: Island, dt: float, input: Vector2, running: bool, held: bool, dive_input := 0.) -> float:
	var can_keep: bool = body.gliding or body.vertical < 0.
	body.gliding = not body.grounded and held and can_keep and not body.swimming
	if body.gliding and body.jump_buffer>0.:
		var remaining: float = body.jump_buffer
		var drop: float = remaining*(.5*GRAVITY*remaining-body.vertical)
		body.gliding = body.altitude-maxf(world.footing(body.pos,RADIUS),world.deck_height(body.pos,body.altitude))>drop
	var speed := 11.8 if running else (4.36 if body.aim else 6.76)
	if body.swimming: speed = 9.2 if running else 5.6
	if body.gliding: speed = 18.2 if running else 14.68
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
			response = 68.
			if input==Vector2.ZERO: response = 100.
			elif motion.dot(input)<0.: response = 126.
		elif not body.swimming and input!=Vector2.ZERO:
			var takeoff := smoothstep(JUMP_SPEED-4.8,JUMP_SPEED,body.vertical)
			response = lerpf(24.,62.,takeoff)
			if motion.dot(input)<0.: response = maxf(response,44.)
		body.velocity = motion.move_toward(input*speed,response*dt)
	var previous: Vector2 = body.pos
	var step_up := minf(.33,body.velocity.length()*dt*1.1+.002) if body.grounded else .035
	body.pos = world.slide(body.pos,body.velocity*dt,body.altitude+step_up,RADIUS)
	body.velocity = (body.pos-previous)/dt
	if body.gliding:
		# Gliding stays reliably active without exhausting stamina to 0 mid-air!
		if body.stamina > 25.: body.stamina = maxf(25., body.stamina - dt * 2.2)
	elif running and body.grounded and not body.swimming and body.dodge<=0. and body.velocity.length_squared()>1.:
		body.stamina = maxf(0.,body.stamina-dt*11.6)
	elif body.dodge<=0.: body.stamina = minf(100.,body.stamina+dt*17.8)
	if body.stamina<=0. or body.stamina>23.: body.exhausted = body.stamina<=0.
	var land := maxf(world.footing(body.pos,RADIUS),world.deck_height(body.pos,body.altitude))
	var waterline := Island.SEA-.81
	var submerged: bool = body.swimming and (dive_input<0. or body.altitude<waterline-.12) and land<Island.SEA-1.25
	if submerged:
		var climb := (5.8 if held else 0.) + dive_input*5.4
		body.vertical = lerpf(body.vertical,climb,1.-exp(-dt*9.))
		body.altitude = clampf(body.altitude+body.vertical*dt,land+.35,waterline)
		body.grounded = body.altitude>=waterline-.01
		if body.grounded: body.vertical = 0.
		body.gliding = false
		body.swimming = land<Island.SEA-.57 and body.altitude<Island.SEA-.42
		return land
	var support := maxf(land,waterline)
	body.vertical -= dt*GRAVITY
	if body.gliding: body.vertical = maxf(body.vertical, -1.35 if running else -1.84)
	body.altitude += body.vertical*dt
	var on_floor: bool = body.altitude<=support or (body.grounded and body.altitude-support<.48)
	if on_floor:
		body.altitude = support
		body.vertical = 0.
		body.gliding = false
	body.grounded = on_floor
	body.swimming = land<Island.SEA-.57 and body.altitude<Island.SEA-.42
	return land
