extends RefCounted

const Motor = preload("res://locomotion.gd")
const Avatar = preload("res://avatar.gd")
const Combat = preload("res://encounters.gd")
const RUN = 1
const GLIDE = 2
const AIM = 4
const FIRE = 8
const JUMP = 16
const DASH = 32
const WIND = 64
const PRESS = 128
const RELEASE = 256
const CANCEL = 512
const HELD = RUN|GLIDE|AIM|FIRE
const EDGES = JUMP|DASH|WIND|PRESS|RELEASE
const STRIDE = 26
const LIFE = 150.
var seat: int
var side: int
var actor: Avatar
var shadow: Node3D
var home: Vector2
var pos: Vector2
var altitude := 0.
var velocity := Vector2.ZERO
var vertical := 0.
var grounded := true
var swimming := false
var gliding := false
var exhausted := false
var stamina := 100.
var dodge := 0.
var dash_dir := Vector2.ZERO
var dodge_cooldown := 0.
var queued_dash := Vector2.ZERO
var queued_action := false
var aim := false
var yaw := 0.
var pitch := -.045
var look := 0.
var hp := LIFE
var max_hp := LIFE
var respawn := 0.
var protection := 0.
var recovery := 0.
var hit_from := Vector2.ZERO
var slot := Avatar.ORBIT
var cooldown := 0.
var bell := 0.
var wind := 100.
var charge := 0.
var swing := 0.
var combo := 0
var chain := 0.
var kills := 0
var substitute := false
var direction := Vector2.ZERO
var buttons := 0
var silent := 0.
var jump_buffer := 0.
var coyote := 0.

func flat() -> Vector2:
	return pos

func feet() -> Vector3:
	return Vector3(pos.x,altitude,pos.y)

func center() -> Vector3:
	return feet()+Vector3.UP*1.06

func place(world, point: Vector2):
	pos = point
	altitude = world.footing(point,Motor.RADIUS)
	velocity = Vector2.ZERO
	vertical = 0.
	grounded = true
	swimming = false
	gliding = false
	stamina = 100.
	dodge = 0.
	dodge_cooldown = 0.
	dash_dir = Vector2.ZERO
	exhausted = false
	protection = 1.6
	respawn = 0.
	coyote = 0.
	chain = 0.
	combo = 0
	swing = 0.
	hit_from = Vector2.ZERO
	look = yaw
	clear_input()

func clear_pending():
	queued_dash = Vector2.ZERO
	queued_action = false
	charge = 0.
	jump_buffer = 0.
	buttons &= HELD

func clear_input():
	clear_pending()
	aim = false
	buttons = 0
	direction = Vector2.ZERO
	silent = 0.

func merge_edges(gear: int, mask: int, dash_input := Vector2.ZERO):
	if mask & CANCEL: clear_pending()
	if mask & DASH and dash_input.is_finite() and dodge_cooldown<=Motor.DASH_BUFFER and stamina>=Motor.DASH_COST and not swimming:
		queued_dash = dash_input.normalized()
	if gear!=slot: mask &= ~(PRESS|RELEASE)
	buttons |= mask & EDGES

func control(stick: Vector2, view: Vector2, gear: int, mask: int, dash_input := Vector2.ZERO):
	if not stick.is_finite() or not view.is_finite() or gear<0 or gear>=Avatar.NAMES.size(): return
	if slot!=gear:
		buttons &= ~(PRESS|RELEASE)
		queued_action = false
		charge = 0.
		swing = 0.
	slot = gear
	yaw = wrapf(view.x,-PI,PI)
	pitch = clampf(view.y,-1.16,.71)
	direction = stick.limit_length()
	buttons = (buttons & EDGES) | (mask & HELD)
	if mask & DASH and dash_input==Vector2.ZERO:
		dash_input = direction if direction!=Vector2.ZERO else Vector2.UP.rotated(-yaw)
	merge_edges(gear,mask,dash_input)
	silent = 0.

func advance(dt: float, field):
	protection = maxf(0.,protection-dt)
	recovery = maxf(0.,recovery-dt)
	cooldown = maxf(0.,cooldown-dt)
	bell = maxf(0.,bell-dt)
	wind = minf(100.,wind+dt*3.7)
	swing = maxf(0.,swing-dt/Combat.DELAY[slot])
	chain = maxf(0.,chain-dt)
	if hp<=0.:
		respawn -= dt
		if respawn<=0.:
			place(field.game.world,home)
			hp = LIFE
		return
	if field.roaming and recovery<=0.: hp = minf(LIFE,hp+dt*3.45)
	silent += dt
	if silent>.4: clear_input()
	aim = bool(buttons & AIM)
	dodge = maxf(0.,dodge-dt)
	if swimming or stamina<Motor.DASH_COST: queued_dash = Vector2.ZERO
	dodge_cooldown = maxf(0.,dodge_cooldown-dt)
	if queued_dash!=Vector2.ZERO and dodge_cooldown<=0.:
		dash_dir = queued_dash
		queued_dash = Vector2.ZERO
		queued_action = false
		dodge = .242
		dodge_cooldown = Motor.DASH_COOLDOWN
		stamina -= Motor.DASH_COST
		protection = maxf(protection,.342)
	if buttons & JUMP: jump_buffer = Motor.JUMP_BUFFER
	Motor.try_jump(self,dt)
	if buttons & WIND and wind>=100. and not swimming:
		wind = 0.
		vertical = 16.8
		grounded = false
		protection = maxf(protection,1.15)
		field.cast(self,-1)
		if field.result>=0: return
	var run := bool(buttons & RUN) and not exhausted and not aim and direction.length_squared()>.1
	var extra_f := -INF
	if field.roaming and field.game and field.game.has_method("extra_floor_at"):
		extra_f = float(field.game.extra_floor_at(pos, altitude))
	Motor.advance(self,field.game.world,dt,direction,run,bool(buttons & GLIDE), 0.0, extra_f)
	if field.roaming and field.game:
		var w = field.game.world
		if w and w.has_method("slide_trees"):
			pos = w.slide_trees(pos, altitude, Motor.RADIUS)
		if field.game.interiors != null and field.game.interiors.visible:
			pos = field.game.interiors.slide_player(pos, altitude, Motor.RADIUS)
		if w and w.story != null and w.story.visible:
			var sp_r: Dictionary = w.story.resolve_prop_collision(pos, altitude, Motor.RADIUS)
			if bool(sp_r.get("hit", false)): pos = Vector2(sp_r.pos)
		if field.game.metropolis != null and field.game.metropolis.visible:
			pos = field.game.metropolis.slide_body(pos, altitude, Motor.RADIUS)
		if field.game.shrines != null and field.game.shrines.visible:
			pos = field.game.shrines.slide_body(pos, altitude, Motor.RADIUS)
	if not (buttons & (FIRE|RELEASE)): charge = 0.
	if gliding or swimming:
		queued_action = false
		charge = 0.
	elif buttons & PRESS:
		if slot in [0,2] and maxf(cooldown,dodge)<=Combat.MELEE_BUFFER: queued_action = true
		if slot==Avatar.BELL and dodge<=0. and maxf(cooldown,bell)<=Combat.WARD_BUFFER: queued_action = true
	if dodge>0.: charge = 0.
	elif not gliding and not swimming and cooldown<=0.:
		if slot==1 and buttons & FIRE: charge = minf(1.,charge+dt*1.28)
		var use := bool(buttons & (FIRE|PRESS)) or queued_action
		if slot==1: use = bool(buttons & RELEASE) and (charge>0. or bool(buttons & PRESS))
		if slot==Avatar.BELL: use = queued_action and bell<=0.
		if use:
			queued_action = false
			combo = (combo+1)%3 if chain>0. else 0
			chain = .86
			cooldown = Combat.DELAY[slot]
			swing = 1.
			if slot==Avatar.BELL: bell = Combat.WARD_RECHARGE
			field.cast(self,slot)
			charge = 0.
	if aim or swing>0.: look = yaw
	elif velocity.length_squared()>.16: look = atan2(-velocity.x,-velocity.y)
	buttons &= HELD

func pack(data: PackedFloat32Array):
	var flags := int(grounded) | int(gliding)<<1 | int(swimming)<<2 | int(aim)<<3 | int(exhausted)<<4 | int(substitute)<<5
	data.append_array([pos.x,pos.y,altitude,velocity.x,velocity.y,vertical,look,pitch,hp,respawn,slot,stamina,dodge,dodge_cooldown,wind,bell,cooldown,charge,swing,combo,kills,flags,protection,recovery,hit_from.x,hit_from.y])

func unpack(data: PackedFloat32Array, start: int):
	pos = Vector2(data[start],data[start+1])
	altitude = data[start+2]
	velocity = Vector2(data[start+3],data[start+4])
	vertical = data[start+5]
	look = data[start+6]
	pitch = data[start+7]
	hp = data[start+8]
	respawn = data[start+9]
	slot = int(data[start+10])
	stamina = data[start+11]
	dodge = data[start+12]
	dodge_cooldown = data[start+13]
	wind = data[start+14]
	bell = data[start+15]
	cooldown = data[start+16]
	charge = data[start+17]
	swing = data[start+18]
	combo = int(data[start+19])
	kills = int(data[start+20])
	var flags := int(data[start+21])
	grounded = bool(flags & 1)
	gliding = bool(flags & 2)
	swimming = bool(flags & 4)
	aim = bool(flags & 8)
	exhausted = bool(flags & 16)
	substitute = bool(flags & 32)
	protection = data[start+22]
	recovery = data[start+23]
	hit_from = Vector2(data[start+24],data[start+25])
