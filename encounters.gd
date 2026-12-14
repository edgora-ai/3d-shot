extends RefCounted

const Foe = preload("res://sentinel.gd")
const Art = preload("res://art.gd")
const Avatar = preload("res://avatar.gd")
const Island = preload("res://island.gd")
const Effects = preload("res://effects.gd")
const Sound = preload("res://sound.gd")
const DELAY = [.351,.44,.214,.103,.595,1.04]
const DAMAGE = [38.,42.,23.,14.,52.,117.]
const CUES = ["blade","bow","fist","rapid","flare","lance"]
var game: Node
var world: Island
var hero: Avatar
var fx: Effects
var sound: Sound
var art := Art.new()
var foes: Array[Foe] = []
var allies: Array[Foe] = []
var projectiles: Array[Dictionary] = []
var danger := false
var cooldown := 0.
var combo := 0
var chain := 0.
var charge := 0.
var attack := 0.
var facing := 0.
var swing_time := 0.
var pressed := false
var released := false
var hit_mark := 0.
var streak := 0
var streak_time := 0.
var defeated := 0
var next_wave := 0.
var wind := 100.
var tempest := 0.
var origin_wind := Vector3.ZERO
var pulses := 0

func prepare(owner: Node):
	game = owner
	world = game.world
	hero = game.hero
	fx = game.fx
	sound = game.sound
	art.outline = true
	if world.arena.visible: return
	for i in Island.SITES.size():
		if game.progress.lit.has(i): continue
		if i==5:
			if game.progress.lit.size()==5: boss()
			continue
		var center: Vector2 = Island.SITES[i]
		for j in range(3+int(i>=2)):
			var offset: Vector2 = [Vector2(2,10),Vector2(-6,2),Vector2(5,-7),Vector2(-10,-5)][j]
			spawn(i,1 if j==2 or (i==4 and j==3) else 0,center+offset)
	spawn(-2,0,Island.START+Vector2(-6,-20))
	spawn(-2,1,Island.START+Vector2(2,-24))
	for i in 19:
		var p := world.track.sample_baked(156.+i*217.)
		for j in 2:
			var q := p+Vector2(19.+j*4.,16.-j*6.)
			if world.height(q)>Island.SEA and world.road_distance(q)>7. and not world.blocked(q,world.height(q),1.): spawn(-1,j,q)

func spawn(site: int, kind: int, home: Vector2, friendly := false):
	var foe := Foe.new()
	game.add_child(foe)
	foe.build(art,site,kind,home,world.point(home),friendly)
	foe.visible = home.distance_to(game.pos)<190.
	var to_player: Vector2 = game.pos-home
	if not friendly and not to_player.is_zero_approx(): foe.rotation.y = atan2(-to_player.x,-to_player.y)
	foe.reset_physics_interpolation()
	if friendly: allies.append(foe)
	else: foes.append(foe)

func boss():
	spawn(5,2,Island.SITES[5]+Vector2(0,8))
	for s in [-1,1]: spawn(5,1,Island.SITES[5]+Vector2(s*11,-4))

func remaining(id: int) -> int:
	var count := 0
	for foe in foes:
		if foe.site==id and foe.hp>0.: count += 1
	return count

func reset_action():
	charge = 0.
	attack = 0.
	swing_time = 0.
	pressed = false
	released = false

func clear_shots():
	tempest = 0.
	pulses = 0
	for p in projectiles: p.node.queue_free()
	projectiles.clear()
	reset_action()

func wind_break():
	if game.driving or game.swimming or tempest>0.: return
	if wind<100.:
		game.notify("风能不足  ·  连续命中敌人可加速恢复",1.68)
		return
	reset_action()
	tempest = .83
	game.dodge = 0.
	game.invulnerable = 1.15
	game.vertical = 16.8
	game.grounded = false
	game.stamina = 100.
	game.exhausted = false
	var center: Vector3 = game.focus()
	fx.tempest(center)
	origin_wind = center
	pulses = 3
	for foe in foes.duplicate():
		if foe.center().distance_to(center)<12. and unobstructed(center,foe.center()):
			damage(foe,98.+game.progress.shards.size()*1.9,"84ffff")
	wind = 0.
	game.shake = .19
	sound.play("gong",-8.,.71)
	sound.play("dash",-6.,.65)

func tick(dt: float):
	if tempest>0.:
		tempest = maxf(0.,tempest-dt)
		if pulses>0 and tempest<pulses*.204:
			pulses -= 1
			fx.pulse(origin_wind+Vector3.UP*(3.-pulses),"6bfff7",14.+3.*pulses)
			fx.burst(hero.position,"ffdb83",10,1.4)
	else: wind = minf(100.,wind+dt*3.7)
	cooldown = maxf(0.,cooldown-dt)
	chain = maxf(0.,chain-dt)
	streak_time = maxf(0.,streak_time-dt)
	if streak_time<=0.: streak = 0
	hit_mark = maxf(0.,hit_mark-dt)
	swing_time = maxf(0.,swing_time-dt)
	attack = swing_time/float(DELAY[hero.selected])
	if not game.driving and not game.gliding and game.dodge<=0. and not game.swimming:
		if hero.selected==1:
			if game.fire and cooldown<=0.: charge = minf(1.,charge+dt*1.28)
			if released and cooldown<=0.: strike()
		elif (game.fire or pressed) and cooldown<=0.: strike()
	else: reset_action()
	pressed = false
	released = false
	danger = false
	var bots := foes+allies
	for foe: Foe in bots:
		if foe.hp<=0. or game.mode!=game.Mode.PLAY: continue
		var target: Vector2 = game.pos
		var avoid := Vector2.ZERO
		if world.arena.visible:
			var nearest := INF if foe.ally else foe.flat().distance_squared_to(target)
			for other: Foe in bots:
				if foe==other or other.hp<=0.: continue
				var offset := foe.flat()-other.flat()
				var spacing := .88*(foe.scale.y+other.scale.y)
				if offset.length_squared()<spacing*spacing: avoid += offset.normalized()*(spacing-offset.length())*3.
				if foe.ally!=other.ally and offset.length_squared()<nearest:
					nearest = offset.length_squared()
					target = other.flat()
			if nearest==INF: continue
		var act := foe.tick(dt,target,world,avoid)
		if not foe.visible: continue
		danger = danger or foe.alert
		if game.driving and absf(game.car.speed)>10. and game.pos.distance_to(foe.flat())<2.55 and foe.flash<=0.:
			damage(foe,absf(game.car.speed)*2.4,"ffbf68")
		if not act.is_empty() and foe.hp>0.: bot_action(foe,act)
	update_shots(dt)
	if world.arena.visible:
		if game.mode==game.Mode.PLAY: world.arena.tick(dt,game)
	elif game.progress.lit.size()==6:
		next_wave -= dt
		if next_wave<=0. and foes.size()<9:
			next_wave = 21.
			var p: Vector2 = game.pos+Vector2.from_angle(world.time*2.)*29.
			if world.height(p)>Island.SEA and not world.blocked(p,world.height(p),1.): spawn(-1,randi()%2,p)

func bot_action(bot: Foe, act: String):
	var origin := bot.center()
	var aim := world.point(bot.locked,1.)
	var color := "44eeff" if bot.ally else "ff4a31"
	if act=="bash" or act=="nova":
		var radius := 3.16 if act=="bash" else 6.5
		var amount := 12. if act=="bash" else 24.
		fx.pulse(bot.position+Vector3.UP*.44,color,radius*2.)
		if not bot.ally and origin.distance_to(game.focus())<radius and unobstructed(origin,game.focus()): game.hurt(amount)
		var targets := foes if bot.ally else allies
		for other: Foe in targets.duplicate():
			if origin.distance_to(other.center())<radius and unobstructed(origin,other.center()): damage(other,amount,color,origin)
	if act=="nova" or act=="bolt":
		var count := 9 if act=="nova" else 1
		for j in count:
			var dir := origin.direction_to(aim).rotated(Vector3.UP,TAU*j/count)
			shoot(origin,dir*(12. if count>1 else 15.),bot.ally,16.,color,true)
		sound.play("buzz",-17.)

func strike():
	var id := hero.selected
	var col: String = Avatar.COLORS[id]
	var power: float = DAMAGE[id]*(1.+game.progress.shards.size()*.017)
	combo = (combo+1)%3 if chain>0. else 0
	chain = .86
	cooldown = DELAY[id]
	swing_time = cooldown
	attack = 1.
	sound.play(CUES[id],-10.,1.+combo*.055)
	if id==0 or id==2:
		var reach := 3.65 if id==0 else 2.78
		var dir := Vector2.UP.rotated(-hero.rotation.y)
		var nearest := reach+.92
		for foe in foes:
			var d: float = game.pos.distance_to(foe.flat())
			if d<nearest and absf(foe.position.y-hero.position.y)<2.4:
				nearest = d
				dir = game.pos.direction_to(foe.flat())
		if dir.length_squared()<.01: dir = Vector2.UP
		facing = atan2(-dir.x,-dir.y)
		game.velocity += dir*(4.6 if id==0 else 5.8)
		var here: Vector3 = hero.position+Vector3.UP*1.12
		if id==0: fx.slash(here,facing,col,combo,reach)
		else: fx.pulse(here,col,1.82,Vector3(dir.x,0,dir.y))
		for foe in foes.duplicate():
			var offset: Vector3 = foe.center()-here
			if offset.length()>reach+foe.scale.y*.59 or Vector2(offset.x,offset.z).normalized().dot(dir)<-.1: continue
			if unobstructed(here,foe.center()): damage(foe,power*(1.6 if combo==2 else 1.),col)
		return
	var origin := hero.position+Vector3.UP*1.39+Vector3(.24,0,-.51).rotated(Vector3.UP,game.yaw)
	var cam: Camera3D = game.camera
	var dir := -cam.global_basis.z
	var stop := terrain_hit(cam.global_position,dir,146.)
	var end := cam.global_position+dir*stop
	var locks: Array[Foe] = []
	var best := INF
	for foe in foes:
		var ray := foe.center()-cam.global_position
		var depth := ray.dot(dir)
		if depth<.3 or depth>stop+1.: continue
		var offset := (ray-dir*depth).length()
		var radius := .84*foe.scale.y+depth*(.025 if game.aim else .059)
		if id==4: radius = .96+depth*.241
		if offset>radius or not unobstructed(origin,foe.center()): continue
		var rank := offset/maxf(depth,1.)+depth*.00081
		if id==4 and depth<31.: locks.append(foe)
		elif id!=4 and rank<best:
			best = rank
			locks.assign([foe])
			end = foe.center()
	fx.burst(origin,col,4,.37)
	game.shake = maxf(game.shake,[0.,.05,0.,.042,.119,.16][id])
	if id==1:
		var speed := 42.+charge*63.
		var flight := origin.distance_to(end)/speed
		var velocity := origin.direction_to(end)*speed+Vector3.UP*flight*3.6
		shoot(origin,velocity,true,power*(1.+charge*1.85),col)
		charge = 0.
		return
	if id==4:
		for j in 8:
			var angle := TAU*j/8.
			var ray := (dir+.148*(cos(angle)*cam.global_basis.x+sin(angle)*cam.global_basis.y)).normalized()
			fx.trace(origin,origin+ray*terrain_hit(origin,ray,25.),col,.041)
	else: fx.trace(origin,end,col,.038 if id==3 else .129)
	for foe in locks:
		if id==4: fx.trace(origin,foe.center(),col,.066)
		damage(foe,power,col)
	if locks.is_empty() and stop<146. and id!=4: fx.burst(end,col,6,.64)
	if id==5: fx.pulse(end,col,4.9,dir)

func terrain_hit(a: Vector3, dir: Vector3, limit: float) -> float:
	var d := .61
	while d<limit:
		var v := a+dir*d
		var p := Vector2(v.x,v.z)
		if v.y<maxf(world.height(p),Island.SEA) or world.blocked(p,v.y,.03): break
		d += .76
	return minf(d,limit)

func unobstructed(a: Vector3, b: Vector3) -> bool:
	return terrain_hit(a,a.direction_to(b),a.distance_to(b))>=a.distance_to(b)-.31

func damage(foe: Foe, power: float, color: String, bot_origin := Vector3.INF):
	if foe.hp<=0.: return
	var player_hit := not bot_origin.is_finite()
	var origin: Vector2 = game.pos if player_hit else Vector2(bot_origin.x,bot_origin.z)
	foe.hit(power,origin.direction_to(foe.flat()))
	fx.burst(foe.center(),color,7 if power<30. else 13)
	if player_hit:
		if tempest<=0.: wind = minf(100.,wind+minf(16.,power*.22))
		fx.number(foe.center()+Vector3.UP*.64,roundi(power),color)
		streak_time = 2.75
		streak += 1
		hit_mark = .19
		game.shake = maxf(game.shake,.038)
		if hero.selected in [0,2,5] and power>=35.: game.freeze = .028
		sound.play("hit",-12.,randf_range(.86,1.23))
	if foe.hp>0.: return
	if player_hit:
		game.freeze = .043
		game.shake = .095
		game.hp = minf(game.max_hp(),game.hp+8.)
	sound.play("break",-9.)
	fx.burst(foe.center(),"ffb94e",32,1.73)
	fx.pulse(foe.center(),color,7.5)
	if foe.ally: allies.erase(foe)
	else:
		defeated += 1
		foes.erase(foe)
	foe.queue_free()
	if foe.site>=0 and remaining(foe.site)==0: game.notify("守卫已清除  ·  靠近光环按 E 点亮风塔")

func shoot(at: Vector3, velocity: Vector3, friendly: bool, power: float, col: String, bot := false):
	var node := fx.art.piece(fx,"orb" if bot else "gem",at,Vector3.ONE*.46 if bot else Vector3(.16,.16,.91),col,3.4)
	if not bot: node.look_at(at+velocity)
	projectiles.append({"node":node,"vel":velocity,"friendly":friendly,"damage":power,"age":0.,"color":col,"bot":bot})

func update_shots(dt: float):
	for i in range(projectiles.size()-1,-1,-1):
		var p := projectiles[i]
		var node: Node3D = p.node
		p.age += dt
		var previous := node.position
		if not p.bot: p.vel.y -= 7.2*dt
		node.position += p.vel*dt
		var pos := node.position
		var flat := Vector2(pos.x,pos.z)
		var done: bool = p.age>3.2 or pos.y<maxf(Island.SEA,world.height(flat)) or world.blocked(flat,pos.y,.04)
		if not p.bot: fx.trace(previous,pos,p.color,.062)
		if not done:
			var targets := foes if p.friendly else allies
			for foe in targets:
				var close := Geometry3D.get_closest_point_to_segment(foe.center(),previous,pos)
				if close.distance_to(foe.center())<.81*foe.scale.y:
					damage(foe,p.damage,p.color,previous if p.bot else Vector3.INF)
					done = true
					break
		if not done and not p.friendly and pos.distance_to(game.focus())<.86:
			game.hurt(p.damage)
			done = true
		if done:
			fx.burst(pos,p.color,6,.64)
			node.queue_free()
			projectiles.remove_at(i)
