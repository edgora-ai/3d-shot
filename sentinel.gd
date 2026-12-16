extends Node3D

const Art = preload("res://art.gd")
const Island = preload("res://island.gd")
enum Role { GUARD, SCOUT, MEDIC, TITAN }
const ROLES = ["重卫","飞翼","织愈","垂星之主"]
const MEND_RANGE = 9.
var role := Role.GUARD
var side := 1
var skill := 0.
var shield := 0.
var halo: Node3D
var art: Art
var shell: Node3D
var gem: Node3D
var hands: Array[Node3D] = []
var home: Vector2
var site: int
var kind: int
var hp: float
var max_hp: float
var flash := 0.
var stagger := 0.
var cooldown := 0.
var windup := 0.
var clock := 0.
var kick := Vector2.ZERO
var locked := Vector2.ZERO
var alert := false
var shadow: Node3D
var warning: Node3D
var ally := false
var legs: Array[Node3D] = []
var rotor: Node3D
var gait := 0.
var stride := 0.
var detour := Vector2.ZERO
var reroute := 0.
var juke := 0.

func build(shared: Art, idx: int, type: int, spawn: Vector2, ground: Vector3, friendly := false, medic := false):
	ally = friendly
	side = 0 if friendly else 1
	role = Role.MEDIC if medic else [Role.GUARD,Role.SCOUT,Role.TITAN][type]
	art = shared
	site = idx
	kind = type
	home = spawn
	position = ground
	max_hp = [96.,74.,540.][kind]
	hp = max_hp
	clock = spawn.length()
	cooldown = 1.+fposmod(clock,1.3)
	if kind==2: scale = Vector3.ONE*2.05
	if not art: return
	var metal := "46284d" if kind==0 else "362d61"
	var plate := "a34042" if kind==0 else "8051ad"
	if kind==2: plate = "d75831"
	if ally:
		metal = "163657"
		plate = "209dc6"
	var light := "60fcff" if ally else "ff3f36"
	var model := str("sentinel/",kind,"/",role,"/",ally,"/",idx==-3)
	shell = art.node(self)
	if role==Role.MEDIC:
		plate = "278577" if ally else "b44d68"
		for sign_side in [-1.,1.]:
			var panel := Vector3(sign_side*.73,1.74,0.)
			art.piece(shell,"orb",panel,Vector3(.47,.47,.22),metal)
			for axis in [Vector3(.32,.086,.245),Vector3(.086,.32,.245)]: art.piece(shell,"box",panel,axis,"9dffd1",1.4)
	elif role==Role.GUARD and idx==-3:
		halo = art.node(self)
		for layer in 3: art.piece(halo,"ring",Vector3.UP*(.68+layer*.36),Vector3(2.,1.4,2.),light,1.36)
		art.fuse(halo,model+"/halo")
		halo.visible = false
		for sign_side in [-1.,1.]:
			art.piece(shell,"hex",Vector3(.51*sign_side,1.42,0),Vector3(.48,.38,.63),metal,0.,Vector3(0,0,-sign_side*.32))
			art.piece(shell,"hex",Vector3(.51*sign_side,1.46,0),Vector3(.49,.056,.65),light,.87,Vector3(0,0,-sign_side*.32))
	art.loft(shell,[[.55,.16,.13],[.69,.266,.241],[1.,.353,.252],[1.31,.4,.256],[1.49,.156,.12]],metal,8)
	if kind!=0:
		rotor = art.node(shell,Vector3(0,1.32,.32))
		art.piece(rotor,"ring",Vector3.ZERO,Vector3(1.82,.9,1.82),light,1.8,Vector3(PI*.5,0,0))
		for i in 6:
			var a := TAU*i/6.
			art.piece(rotor,"gem",Vector3(sin(a),cos(a),0)*.91,Vector3(.18,.51,.12),plate,0.,Vector3(0,0,-a))
		art.fuse(rotor,model+"/rotor")
	else:
		for s in [-1.,1.]:
			var leg := art.node(self,Vector3(s*.185,.77,0))
			legs.append(leg)
			art.piece(leg,"hex",Vector3(0,-.18,0),Vector3(.21,.37,.23),metal)
			art.piece(leg,"box",Vector3(0,-.45,.01),Vector3(.199,.37,.21),plate)
			art.piece(leg,"gem",Vector3(0,-.35,-.128),Vector3(.271,.39,.19),"f8cb83")
			art.piece(leg,"box",Vector3(0,-.65,-.075),Vector3(.29,.18,.43),metal)
			art.piece(leg,"box",Vector3(0,-.69,-.078),Vector3(.304,.033,.45),light,1.3)
			art.fuse(leg,model+"/leg")
	art.piece(shell,"gem",Vector3(0,1.19,-.244),Vector3(.338,.52,.158),plate,.32)
	gem = art.piece(art.node(shell),"gem",Vector3(0,1.19,-.328),Vector3(.17,.302,.104),light,2.6)
	art.piece(shell,"orb",Vector3(0,1.645,0),Vector3(.643,.606,.58),metal)
	art.piece(shell,"gem",Vector3(0,1.643,-.212),Vector3(.632,.611,.284),"ffe3b4")
	art.piece(shell,"box",Vector3(0,1.657,-.347),Vector3(.475,.123,.058),"201635")
	art.piece(shell,"box",Vector3(0,1.657,-.382),Vector3(.342,.055,.023),light,3.2)
	art.piece(shell,"box",Vector3(0,1.678,.284),Vector3(.301,.053,.038),light,1.7)
	art.piece(shell,"hex",Vector3(0,.86,0),Vector3(.61,.10,.56),plate)
	for s in [-1.,1.]:
		art.line(shell,Vector3(.21*s,1.792,-.038),Vector3(.407*s,2.286,-.076),.21,plate,0.,"cone")
		art.piece(shell,"gem",Vector3(s*.414,1.338,0),Vector3(.532,.514,.568),plate)
		var hand := art.node(shell,Vector3(s*.542,1.06,-.1))
		hands.append(hand)
		art.piece(hand,"hex",Vector3.ZERO,Vector3(.314,.512,.361),metal)
		art.piece(hand,"hex",Vector3.UP*.125,Vector3(.329,.094,.371),"ffa246",.44)
		art.piece(hand,"gem",Vector3(0,-.3,0),Vector3(.48,.494,.468),plate)
		art.piece(hand,"orb",Vector3(0,-.293,-.21),Vector3.ONE*.134,light,2.)
		art.fuse(hand,model+"/hand")
		art.piece(shell,"box",Vector3(s*.508,1.387,0),Vector3(.38,.26,.47),plate,0.,Vector3(0,0,-s*.24))
		art.piece(shell,"box",Vector3(s*.508,1.37,-.242),Vector3(.27,.044,.023),light,1.7,Vector3(0,0,-s*.24))
		if kind!=0:
			for i in 3:
				art.line(shell,Vector3(s*.23,1.15,.29),Vector3(s*(1.27-.19*i),1.886-i*.377,.51),.22,light,.42,"gem")
	art.piece(shell,"ring",Vector3(0,.63,0),Vector3(.844,.98,.844),light,.61)
	art.fuse(shell,model+"/shell")
	shadow = art.blob(self,Vector2(1.8,1.51))
	shadow.position.y = .11
	warning = art.piece(self,"ring",Vector3.UP*.144,Vector3(4.9,1.,4.9),light,2.)
	warning.visible = false

func flat() -> Vector2:
	return Vector2(position.x,position.z)

func center() -> Vector3:
	return position+Vector3.UP*1.24*scale.y

func respawn(world: Island):
	position = world.point(home)
	rotation.y = PI if side==1 else 0.
	hp = max_hp
	skill = 0.
	shield = 0.
	flash = 0.
	stagger = 0.
	windup = 0.
	cooldown = .85
	kick = Vector2.ZERO
	locked = Vector2.ZERO
	alert = false
	stride = 0.
	gait = 0.
	juke = 0.
	reroute = 0.
	detour = home
	animate_shell(1./Engine.physics_ticks_per_second,0.)
	reset_physics_interpolation()

func hit(power: float, dir: Vector2):
	if shield>0.: power *= .48
	hp = maxf(0.,hp-power)
	flash = .124
	kick = dir*(2.1 if kind==2 else 8.)
	if kind!=2 and power>20.:
		stagger = .21
		windup = 0.
	if kind==1 and juke<=0.: juke = .46
	alert = hp>0.

func special(dt: float, squad: Array, encounter) -> Variant:
	skill = maxf(0.,skill-dt)
	shield = maxf(0.,shield-dt)
	if skill>0. or stagger>0. or hp<=0.: return null
	if role==Role.GUARD and hp<max_hp*.75:
		shield = 1.6
		skill = 8.
		return self
	if role==Role.SCOUT and alert and windup<=0. and juke<=0.:
		juke = .32
		skill = 4.8
		return self
	if role!=Role.MEDIC: return null
	var patient = null
	var ratio := .86
	for mate in squad:
		if mate==self or mate.side!=side or mate.hp<=0. or mate.hp>=mate.max_hp*ratio: continue
		if center().distance_to(mate.center())>MEND_RANGE or not encounter.unobstructed(center(),mate.center()): continue
		ratio = mate.hp/mate.max_hp
		patient = mate
	if patient:
		patient.hp = minf(patient.max_hp,patient.hp+23.)
		skill = 5.6
	else: skill = .28
	return patient

func tick(dt: float, target: Vector2, world: Island, avoid := Vector2.ZERO, regroup := false, even := false) -> String:
	clock += dt
	var p := flat()
	var dist := p.distance_to(target)
	visible = hp>0. and dist<190.
	if not visible: return ""
	var action := ""
	var dir := p.direction_to(target)
	var step := Vector2.ZERO
	var arena := world.arena
	var tempo: float = arena.TEMPOS[arena.difficulty] if arena.visible and (not ally or even) else 1.
	cooldown = maxf(0.,cooldown-dt*tempo)
	stagger = maxf(0.,stagger-dt)
	flash = maxf(0.,flash-dt)
	juke = maxf(0.,juke-dt)
	reroute -= dt
	if dist<(14. if site==-2 else 27.+kind*5.): alert = hp>0.
	if dist>54. or target.distance_to(home)>70.: alert = false
	var approach := target
	if arena.visible:
		alert = true
		approach = arena.approach(target)
		if reroute<=0. or p.distance_to(detour)<.25:
			detour = arena.route(p,approach)
			reroute = .23
	if not alert:
		var patrol := home+Vector2.from_angle(clock*.56)*2.7
		step = p.direction_to(patrol)*minf(3.,p.distance_to(patrol))
		dir = step.normalized()
		windup = 0.
	elif stagger<=0.:
		if regroup:
			windup = 0.
			dir = p.direction_to(detour)
			if p.distance_to(approach)>.42: step = dir*6.3
		elif windup>0.:
			windup = maxf(0.,windup-dt*tempo)
			if windup<=0.:
				if kind==2: action = "nova"
				elif kind==1: action = "bolt"
				else: action = "bash"
				cooldown = [1.26,2.34,1.85][kind]
		elif arena.visible and not arena.line_clear(p,approach):
			dir = p.direction_to(detour)
			step = dir*4.8
		elif arena.visible and juke>0.:
			step = dir.orthogonal()*signf(sin(clock*.64))*5.5
		elif (dist<2.38 or (kind>0 and dist<25.)) and cooldown<=0.:
			windup = .78 if kind!=0 else .49
			locked = target
		elif dist>(11. if kind>0 else 1.74): step = dir*(3.71+kind*.53)
		elif kind==1: step = dir.orthogonal()*sin(clock)*2.55
	var next := world.slide(p,(step*lerpf(1.,tempo,.5)+kick+avoid)*dt,position.y+.35,.48)
	if world.height(next)>Island.SEA-.5: position = Vector3(next.x,world.footing(next,.48),next.y)
	kick = kick.move_toward(Vector2.ZERO,dt*29.)
	if dir.length_squared()>.01: rotation.y = lerp_angle(rotation.y,atan2(-dir.x,-dir.y),1.-exp(-dt*8.))
	var moved := flat().distance_to(p)
	animate_shell(dt,moved)
	return action

func animate_shell(dt: float, moved: float):
	if not shell: return
	if halo: halo.visible = shield>0.
	gait += moved*3.9
	stride = lerpf(stride,clampf(moved/(dt*3.7),0.,1.),1.-exp(-dt*13.))
	for i in legs.size(): legs[i].rotation.x = stride*.71*sin(gait+i*PI)
	if rotor: rotor.rotation.z += dt*(1.1+windup*5.)
	shell.position.y = .04*sin(clock*3.56)+(.27 if kind==1 else .05)+stride*.046*absf(sin(gait))
	shell.rotation.x = .26*windup-.32*stagger
	shell.rotation.z = flash*1.7
	gem.scale = Vector3(.19,.304,.124)*(1.+windup+flash*5.)
	for i in 2:
		hands[i].position.z = -.17+.19*sin(clock*3.+i*PI)-windup*.29
		hands[i].rotation.x = .39+windup*2.+.25*sin(clock*4.+i*PI)
	warning.visible = windup>0.
