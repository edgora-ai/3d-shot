extends RefCounted

const Foe = preload("res://sentinel.gd")
const Art = preload("res://art.gd")
const Avatar = preload("res://avatar.gd")
const Arena = preload("res://arena.gd")
const Island = preload("res://island.gd")
const Effects = preload("res://effects.gd")
const Sound = preload("res://sound.gd")
const DELAY = [.351,.44,.214,.103,.595,1.04,.56,.62]
const MELEE_BUFFER = .12
const DAMAGE = [38.,42.,23.,14.,52.,117.,48.,0.]
const CUES = ["blade","bow","fist","rapid","flare","lance","orbit","bell"]
const WARD_RADIUS = 4.
const WARD_DURATION = 2.6
const WARD_RECHARGE = 9.
const WARD_BUFFER = .15
const WARD_LIFT = .12
const LINK_REACH = 9.
enum Order { AUTO, FOLLOW, FOCUS, GUARD }
const ORDER_KEYS = [KEY_V,KEY_Z,KEY_X,KEY_C]
const ORDER_NAMES = ["自主作战","跟随集合","集中攻击","防守此处"]
var order := Order.AUTO
var guard := Vector2.ZERO
var marked: Foe
var wards: Array[Dictionary] = []
var ward_cooldown := 0.
var ward_queued := false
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
var melee_queued := false
var hit_mark := 0.
var headshot_mark := 0.
var streak := 0
var streak_time := 0.
var style_rank := 0
var style_flash := 0.
var peak_style_rank := 0
var peak_streak := 0
var total_damage := 0.0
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
	if world.arena.visible or game.party.active or (game.royale and game.royale.active): return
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

func spawn(site: int, kind: int, home: Vector2, friendly := false, medic := false) -> Foe:
	var foe := Foe.new()
	game.add_child(foe)
	foe.build(null if game.party.dedicated else art,site,kind,home,world.point(home),friendly,medic)
	foe.visible = home.distance_to(game.pos)<190.
	var to_player: Vector2 = game.pos-home
	if not friendly and not to_player.is_zero_approx(): foe.rotation.y = atan2(-to_player.x,-to_player.y)
	foe.reset_physics_interpolation()
	if friendly: allies.append(foe)
	else: foes.append(foe)
	return foe

func boss():
	spawn(5,2,Island.SITES[5]+Vector2(0,8))
	for s in [-1,1]: spawn(5,1,Island.SITES[5]+Vector2(s*11,-4))

func remaining(id: int) -> int:
	var count := 0
	for foe in foes:
		if foe.site==id and foe.hp>0.: count += 1
	return count

func reset_action():
	melee_queued = false
	ward_queued = false
	charge = 0.
	attack = 0.
	swing_time = 0.
	pressed = false
	released = false

func show_effects(enabled: bool):
	for shot in projectiles: shot.node.visible = enabled
	for ward in wards: ward.node.visible = enabled

func clear_shots():
	tempest = 0.
	pulses = 0
	for p in projectiles: p.node.queue_free()
	projectiles.clear()
	for ward in wards: ward.node.queue_free()
	wards.clear()
	reset_action()

func command(next: Order):
	if allies.is_empty():
		game.notify("已无可指挥的队友",1.5)
		return
	order = next
	guard = game.pos
	marked = null
	for mate in allies: mate.reroute = 0.
	game.notify("小队指令  ·  "+ORDER_NAMES[order],1.5)
	sound.play("click",-14.)

func mark_nearest():
	var best := INF
	for foe in foes:
		var distance: float = game.pos.distance_to(foe.flat())
		if not world.arena.line_clear(game.pos,foe.flat()): distance += Arena.RADIUS*2.
		if distance<best:
			best = distance
			marked = foe

func formation_spot(mate: Foe, anchor: Vector2) -> Vector2:
	var direction := Vector2.from_angle(TAU*allies.find(mate)/allies.size())
	var offset := anchor-Arena.CENTER+direction*(3.6 if allies.size()>5 else 2.5)
	return world.arena.approach(Arena.CENTER+offset.limit_length(Arena.RADIUS-.7))

func wind_break():
	if game.driving or game.swimming or tempest>0.: return
	if wind<100.:
		game.notify("风能不足  ·  连续命中敌人可加速恢复",1.68)
		return
	reset_action()
	tempest = .83
	game.dodge = 0.
	game.queued_dash = Vector2.ZERO
	game.invulnerable = maxf(game.invulnerable,1.15)
	game.vertical = 16.8
	game.grounded = false
	game.stamina = 100.
	game.exhausted = false
	var center: Vector3 = game.focus()
	fx.tempest(center)
	if world.life and not world.arena.visible:
		world.life.disturb(center, 52.0, "blast", fx, sound)
	origin_wind = center
	pulses = 3
	for foe in foes.duplicate():
		if foe.center().distance_to(center)<12. and unobstructed(center,foe.center()):
			damage(foe,98. if game.duo.active else 98.+game.progress.shards.size()*1.9,"84ffff",Vector3.INF,-1)
	wind = 0.
	game.shake = .19
	sound.play("gong",-8.,.71)
	sound.play("dash",-6.,.65)

func tick(dt: float):
	update_wards(dt)
	tick_combat(dt)

func update_wards(dt: float):
	ward_cooldown = maxf(0.,ward_cooldown-dt)
	for index in range(wards.size()-1,-1,-1):
		var ward := wards[index]
		ward.time -= dt
		if not game.party.dedicated: ward.node.rotation.y += dt*1.24
		if ward.time<=0.:
			ward.node.queue_free()
			wards.remove_at(index)

func tick_combat(dt: float):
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
	style_flash = maxf(0.,style_flash-dt)
	if streak_time<=0.:
		streak = 0
		style_rank = 0
	hit_mark = maxf(0.,hit_mark-dt)
	headshot_mark = maxf(0.,headshot_mark-dt)
	swing_time = maxf(0.,swing_time-dt)
	attack = swing_time/float(DELAY[hero.selected])
	if game.driving or game.gliding or game.swimming: reset_action()
	elif hero.selected in [0,2]:
		var lockout := cooldown if game.counter_ready > 0. else maxf(cooldown,game.dodge)
		if pressed and lockout<=MELEE_BUFFER: melee_queued = true
		if lockout<=0. and (game.fire or melee_queued):
			melee_queued = false
			if game.counter_ready > 0.: game.dodge = 0.
			strike()
	elif game.dodge>0.: reset_action()
	elif hero.selected==Avatar.BELL:
		if pressed and maxf(ward_cooldown,cooldown)<=WARD_BUFFER: ward_queued = true
		if ward_queued and ward_cooldown<=0. and cooldown<=0.:
			ward_queued = false
			strike()
	elif hero.selected==1:
		if game.fire and cooldown<=0.: charge = minf(1.,charge+dt*1.28)
		if released and cooldown<=0. and (charge>0. or pressed): strike()
	elif (game.fire or pressed) and cooldown<=0.: strike()
	pressed = false
	released = false
	if game.duo.active:
		danger = true
		update_shots(dt)
		return
	var enemy_dt := dt * (0.18 if game.bullet_time > 0. else 1.0)
	danger = false
	var bots := foes+allies
	if order==Order.FOCUS and not marked: mark_nearest()
	for foe: Foe in bots:
		if foe.hp<=0. or game.mode!=game.Mode.PLAY: continue
		var bot_dt := dt if foe.ally else enemy_dt
		var target: Vector2 = game.pos
		var avoid := Vector2.ZERO
		var regroup := false
		if world.arena.visible:
			var origin := foe.flat()
			var size_y := foe.scale.y
			if foe.ally:
				var separation: Vector2 = origin-game.pos
				avoid += separation.normalized()*maxf(0.,1.65-separation.length())*4.
			var nearest := INF if foe.ally else origin.distance_squared_to(target)
			for other: Foe in bots:
				if foe==other or other.hp<=0.: continue
				var point := other.flat()
				var offset := origin-point
				var distance_sq := offset.length_squared()
				var spacing := .88*(size_y+other.scale.y)
				if distance_sq<spacing*spacing: avoid += offset.normalized()*(spacing-sqrt(distance_sq))*3.
				if foe.ally!=other.ally and distance_sq<nearest:
					nearest = distance_sq
					target = point
			if nearest==INF: continue
			if foe.ally and marked: target = marked.flat()
			elif foe.ally and order in [Order.FOLLOW,Order.GUARD]:
				var anchor: Vector2 = game.pos if order==Order.FOLLOW else guard
				var leash := 8. if order==Order.FOLLOW else 6.
				if foe.flat().distance_to(anchor)>leash or target.distance_to(anchor)>leash+1.:
					target = formation_spot(foe,anchor)
					regroup = true
		if world.arena.visible and world.arena.match_id==Arena.Match.TEAM:
			var patient = foe.special(bot_dt,bots,self)
			if patient: skill_effect(foe,patient.center())
		if game.royale and game.royale.active and foe.site == -3:
			# Battle Royale 3.0: Real on-screen AI-vs-AI gunfights (players can watch & third-party/劝架!)
			var best_d := foe.flat().distance_squared_to(game.pos)
			var rival_t: Foe = null
			for other_r: Foe in foes:
				if other_r == foe or other_r.hp <= 0.0 or other_r.site != -3: continue
				var rd := foe.flat().distance_squared_to(other_r.flat())
				if rd < 52.0 * 52.0 and rd < best_d * 0.92:
					best_d = rd
					rival_t = other_r
					target = other_r.flat()
			foe.set_meta("rival_target", rival_t)
		var act := foe.tick(bot_dt,target,world,avoid,regroup)
		if not foe.visible: continue
		# Sniper Scout Crimson Laser Sightline Telegraph!
		if not foe.ally and foe.kind == 1 and foe.windup > 0.0 and foe.windup < 0.65 and Engine.get_physics_frames() % 3 == 0:
			var l_end: Vector3 = game.focus()
			var rt = foe.get_meta("rival_target") if foe.has_meta("rival_target") else null
			if is_instance_valid(rt): l_end = (rt as Foe).center()
			fx.trace(foe.center(), l_end, "ff2838", 0.018)
		danger = danger or foe.alert
		if game.driving and absf(game.car.speed)>10. and game.pos.distance_to(foe.flat())<2.55 and foe.flash<=0.:
			damage(foe,absf(game.car.speed)*2.4,"ffbf68")
		if not act.is_empty() and foe.hp>0.: bot_action(foe,act)
		if foe.ally and game.obscures_player(foe.center()): foe.visible = false
	update_shots(dt)
	if world.arena.visible:
		if game.mode==game.Mode.PLAY: world.arena.tick(dt,game)
	elif game.progress.lit.size()==6:
		next_wave -= dt
		if next_wave<=0. and foes.size()<9:
			next_wave = 21.
			var p: Vector2 = game.pos+Vector2.from_angle(world.time*2.)*29.
			if world.height(p)>Island.SEA and not world.blocked(p,world.height(p),1.): spawn(-1,randi()%2,p)

func skill_effect(bot: Foe, at: Vector3):
	if bot.role==Foe.Role.MEDIC:
		fx.trace(bot.center(),at,"82ffb5",.094)
		fx.pulse(at,"82ffb5",2.8)
	else: fx.pulse(at,"8befff" if bot.ally else "ffb67b",2.3)

func bot_action(bot: Foe, act: String):
	var origin := bot.center()
	var aim := world.point(bot.locked,1.)
	var color := "44eeff" if bot.ally else "ff4a31"
	# Battle Royale 3.0: Real on-screen AI-vs-AI combat!
	if game.royale and game.royale.active and bot.site == -3:
		var rt = bot.get_meta("rival_target") if bot.has_meta("rival_target") else null
		if is_instance_valid(rt) and (rt as Foe).hp > 0.0:
			var r_foe := rt as Foe
			fx.trace(origin, r_foe.center(), "ff9442", 0.055)
			fx.muzzle_flash(origin, origin.direction_to(r_foe.center()), "ff9442", 0.36)
			var r_name: String = String(bot.get_meta("royale_name")) if bot.has_meta("royale_name") else "对手"
			damage(r_foe, 24.0, "ff8c42", origin, 3, r_name)
			sound.play_3d("rapid", origin, -8., randf_range(0.9, 1.15), 180.0)
			return
	if act=="bash" or act=="nova":
		var radius := 3.16 if act=="bash" else 6.5
		var amount := 12. if act=="bash" else 24.
		fx.pulse(bot.position+Vector3.UP*.44,color,radius*2.)
		if not bot.ally and origin.distance_to(game.focus())<radius and unobstructed(origin,game.focus()):
			game.hurt(amount,bot.flat()-game.pos)
		var targets := foes if bot.ally else allies
		for other: Foe in targets.duplicate():
			if origin.distance_to(other.center())<radius and unobstructed(origin,other.center()): damage(other,amount,color,origin)
	if act=="nova" or act=="bolt":
		var count := 9 if act=="nova" else 1
		for j in count:
			var dir := origin.direction_to(aim).rotated(Vector3.UP,TAU*j/count)
			shoot(origin,dir*(12. if count>1 else 15.),bot.ally,16.,color,true)
		sound.play("buzz",-17.)

func ward_origin(at: Vector2) -> Vector3:
	return Vector3(at.x,world.footing(at,game.BODY_RADIUS)+WARD_LIFT,at.y)

func ward_remaining(at: Vector3, side := -1) -> float:
	var left := 0.
	if side<0 and game.party.active and game.party.field.local: side = game.party.field.local.side
	for ward in wards:
		if side>=0 and side!=ward.side: continue
		if (at+Vector3.UP*WARD_LIFT).distance_to(ward.node.position)<=WARD_RADIUS: left = maxf(left,ward.time)
	return left

func place_ward(at: Vector3, side := -1):
	var ward := art.node(game if game.party.dedicated else fx,at)
	wards.append({"node":ward,"time":WARD_DURATION,"side":side})
	if game.party.dedicated: return
	var color: String = Avatar.COLORS[Avatar.BELL]
	if side>=0 and game.party.field.local and side!=game.party.field.local.side: color = "ff7456"
	art.piece(ward,"ring",Vector3.ZERO,Vector3(WARD_RADIUS*2.,1.6,WARD_RADIUS*2.),color,1.21)
	for index in 12:
		var direction := Vector3.FORWARD.rotated(Vector3.UP,index*TAU/12.)
		art.piece(ward,"gem",direction*(WARD_RADIUS-.14)+Vector3.UP*.42,Vector3(.13,.64,.13),color,1.21)
	art.fuse(ward)
	fx.pulse(at,color,WARD_RADIUS*2.)

func star_chain(first: Foe, origin: Vector3, power: float, color: String):
	var visited: Array[Foe] = []
	var target := first
	for link in 3:
		var end := target.center()
		fx.trace(origin,end,color,.075)
		fx.pulse(end,color,1.6)
		visited.append(target)
		damage(target,power,color)
		origin = end
		power *= .72
		var nearest := LINK_REACH
		target = null
		for other in foes:
			if other in visited: continue
			var distance := origin.distance_to(other.center())
			if distance<nearest and unobstructed(origin,other.center()):
				nearest = distance
				target = other
		if target==null: break

func strike():
	var id := hero.selected
	var col: String = Avatar.COLORS[id]
	var in_royale: bool = game.royale != null and game.royale.active
	var tier2: bool = not game.duo.active and not game.party.active and (game.royale.has_tier2(id) if in_royale else game.progress.has_weapon_tier2(id))
	var is_counter: bool = game.counter_ready > 0. and not game.duo.active and not game.party.active
	var power: float = DAMAGE[id]*(1. if game.duo.active else 1.+game.progress.shards.size()*.017)
	if tier2: power *= 1.22
	if is_counter and id != Avatar.BELL:
		power *= 2.15
		col = "ffe278"
		game.counter_ready = 0.
		game.bullet_time = minf(game.bullet_time, 0.16)
		fx.pulse(game.focus(), "ffe278", 4.4, Vector3.UP)
		sound.play("orb", -9., 1.42)
		game.notify("时空反击  ·  ×2.2 暴击!", 1.45)
	combo = (combo+1)%3 if chain>0. else 0
	chain = .86
	cooldown = DELAY[id] * (0.76 if (id == 3 and tier2) else 1.0)
	swing_time = cooldown
	attack = 1.
	sound.play(CUES[id],-10.,1.+combo*.055)
	if id==Avatar.BELL:
		ward_cooldown = WARD_RECHARGE
		var center := ward_origin(game.pos)
		place_ward(center)
		if game.duo.active: game.duo.share_ward(center)
		return
	if id==0 or id==2:
		if world.life and not world.arena.visible:
			world.life.disturb(hero.position, 26.0, "blast" if combo == 2 else "gun", fx, sound)
			world.life.hit_props_with_mover(hero.position + Vector3(-sin(hero.rotation.y), 0., -cos(hero.rotation.y)) * 1.6, Vector3(-sin(hero.rotation.y), 0., -cos(hero.rotation.y)) * 12.0, 2.4, fx, sound)
			world.life.shake_trees(hero.position + Vector3(-sin(hero.rotation.y), 0., -cos(hero.rotation.y)) * 2.5, 9.5, fx, sound)
		var reach := (4.35 if tier2 else 3.65) if id==0 else (3.35 if tier2 else 2.78)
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
		else: fx.gauntlet_strike(here,Vector3(dir.x,0.,dir.y),col,combo)
		var is_fin := combo==2
		# Tier II 流岚刀「居合残月」: releases a slicing coastal wind-wave forward on finisher or counter!
		if id==0 and tier2 and (is_fin or is_counter):
			fx.crescent_wave(here, facing, col)
			var wdir := Vector3(-sin(facing), 0.0, -cos(facing))
			for foe: Foe in foes.duplicate():
				var off: Vector3 = foe.center() - here
				var proj: float = off.dot(wdir)
				if proj > reach * 0.6 and proj < 15.5 and (off - wdir * proj).length() < 2.6:
					if unobstructed(here, foe.center()):
						damage(foe, power * 0.92, "ffe278", Vector3.INF, id)
		for foe: Foe in foes.duplicate():
			var offset: Vector3 = foe.center()-here
			if offset.length()>reach+foe.scale.y*.59 or Vector2(offset.x,offset.z).normalized().dot(dir)<-.1: continue
			if unobstructed(here,foe.center()):
				# Melee Red-Flash Counter-Parry («极限弹反»): striking during enemy attack telegraph shatters poise & triggers Bullet-Time!
				var parried: bool = not foe.ally and foe.windup > 0.0 and foe.windup <= 0.45 and not game.duo.active and not game.party.active
				if parried:
					foe.windup = 0.0
					foe.poise = 0.0
					foe.broken = 3.0
					foe.stagger = 3.0
					game.bullet_time = maxf(game.bullet_time, 0.28)
					game.freeze = maxf(game.freeze, 0.058)
					game.shake = maxf(game.shake, 0.16)
					fx.poise_break(foe.center())
					fx.pulse(foe.center(), "ffe278", 7.2)
					sound.play("gong", -7., 1.48)
					game.stunt_toast = "极限弹反 · 破防重击 ×1.95!!"
					game.stunt_toast_time = 2.0
					game.stunt_toast_col = Color("ffe278")
				var hit_pow := power * (1.95 if parried else (1.6 if is_fin else 1.0))
				damage(foe, hit_pow, "ffe278" if parried else col, Vector3.INF, id, "", false, parried)
				# Volt Water / Storm Synergy ("涉水感电") + Tier II 惊雷拳「雷暴连击」chain lightning!
				if id==2 and not game.duo.active and not game.party.active:
					var wet := world.height(foe.flat()) <= Island.SEA + 1.35 or world.weather == Island.Weather.STORM
					if wet or (tier2 and is_fin):
						volt_chain(foe, power * (0.58 if wet else 0.48), wet)
		return
	var origin := hero.position+Vector3.UP*1.39+Vector3(.24,0,-.51).rotated(Vector3.UP,game.yaw)
	var cam: Camera3D = game.camera
	var dir := -cam.global_basis.z
	var stop := terrain_hit(cam.global_position,dir,146.)
	var end := cam.global_position+dir*stop
	var locks: Array[Foe] = []
	var headshots := {}
	var best := INF
	for foe in foes:
		var ray := foe.center()-cam.global_position
		var depth := ray.dot(dir)
		if depth<.3 or depth>stop+1.: continue
		var offset := (ray-dir*depth).length()
		var h_ray := foe.head_pos() - cam.global_position
		var h_depth := h_ray.dot(dir)
		var h_off := (h_ray - dir * h_depth).length()
		var is_hs := id in [3, 5, 6] and h_depth > 0.3 and h_off <= (0.36 * foe.scale.y + h_depth * 0.012)
		var radius := .84*foe.scale.y+depth*(.025 if game.aim else .059)
		if id==4: radius = .96+depth*.241
		if not is_hs and offset>radius: continue
		if not unobstructed(origin,foe.center()): continue
		var rank := offset/maxf(depth,1.)+depth*.00081
		if id==4 and depth<31.: locks.append(foe)
		elif id!=4 and rank<best:
			best = rank
			locks.assign([foe])
			headshots.clear()
			if is_hs: headshots[foe] = true
			end = foe.head_pos() if is_hs else foe.center()
	hero.kick_recoil([0., 0.35, 0., 0.24, 0.72, 0.95, 0.32, 0.][id])
	if id in [3, 4, 5]:
		game.kick_camera_recoil([0., 0., 0., 0.012, 0.036, 0.048][id])
	if id==Avatar.ORBIT:
		fx.muzzle_flash(origin, dir, col, 0.38)
		if locks.is_empty(): fx.trace(origin,end,col,.055)
		else: star_chain(locks[0],origin,power,col)
		return
	game.shake = maxf(game.shake,[0.,.05,0.,.042,.119,.16][id])
	if id==1:
		var speed := 42.+charge*63.
		var flight := origin.distance_to(end)/speed
		var velocity := origin.direction_to(end)*speed+Vector3.UP*flight*3.6
		fx.muzzle_flash(origin, velocity.normalized(), col, 0.34 + charge * 0.26)
		shoot(origin,velocity,true,power*(1.+charge*1.85),col)
		# Tier II 星弦弓「三矢追风」: fires twin flanking arrows on every draw!
		if tier2:
			for ang in [-0.075, 0.075]:
				var v_side := velocity.rotated(Vector3.UP, ang)
				shoot(origin, v_side, true, power * (0.58 + charge * 0.95), "ffe278")
		charge = 0.
		return
	var hero_vel3 := Vector3(game.velocity.x, 0., game.velocity.y)
	var right_dir := cam.global_basis.x
	if id in [3, 4, 5]:
		# Eject physical 3D spinning brass / 12-gauge / thermal shell casing out the right breach port!
		fx.eject_casing(origin, right_dir, hero_vel3, id - 3)
		if world.life and not world.arena.visible:
			world.life.disturb(origin, 54.0 if id >= 4 else 44.0, "gun", fx, sound)
	if id==4:
		fx.muzzle_flash(origin, dir, col, 0.68)
		for j in 8:
			var angle := TAU*j/8.
			var ray := (dir+.148*(cos(angle)*cam.global_basis.x+sin(angle)*cam.global_basis.y)).normalized()
			var p_hit := terrain_hit(origin,ray,25.)
			var p_end := origin + ray * p_hit
			fx.trace(origin,p_end,col,.048)
			if p_hit < 24.5 and j % 2 == 0:
				var psurf := world.surface_kind(Vector2(p_end.x, p_end.z), p_end.y)
				fx.bullet_impact(p_end, world.slope(Vector2(p_end.x, p_end.z)) if psurf != 4 else Vector3.UP, psurf, sound if j == 0 else null)
				if world.life and not world.arena.visible:
					world.life.disturb(p_end, 4.0, "gun", fx, sound)
					world.life.shake_trees(p_end, 6.5, fx, sound)
	elif id==5:
		fx.muzzle_flash(origin, dir, col, 0.76)
		fx.rail_beam(origin, end, col)
	else:
		fx.muzzle_flash(origin, dir, col, 0.34)
		fx.trace(origin,end,"ffe278" if (id == 3 and tier2) else col,.062 if (id == 3 and tier2) else .044)
	for foe in locks:
		if id==4: fx.trace(origin,foe.center(),col,.072)
		var hs: bool = headshots.get(foe, false)
		damage(foe, power * (1.8 if hs else 1.0), "ff4e42" if hs else col, Vector3.INF, id, "", hs, false)
	if locks.is_empty() and stop<146. and id!=4:
		var esurf := world.surface_kind(Vector2(end.x, end.z), end.y)
		fx.bullet_impact(end, world.slope(Vector2(end.x, end.z)) if esurf != 4 else Vector3.UP, esurf, sound)
		if world.life and not world.arena.visible:
			world.life.disturb(end, 4.0, "gun", fx, sound)
			world.life.shake_trees(end, 7.0, fx, sound)
	if id==5: fx.pulse(end,col,5.2,dir)

func terrain_hit(a: Vector3, dir: Vector3, limit: float) -> float:
	var d := .61
	while d<limit:
		var v := a+dir*d
		var p := Vector2(v.x,v.z)
		if v.y<maxf(world.height(p),Island.SEA) or world.blocked(p,v.y,.03): break
		d += .76
	return minf(d,limit)

func unobstructed(a: Vector3, b: Vector3) -> bool:
	if world.arena.visible: return world.arena.sight_clear(a,b)
	return terrain_hit(a,a.direction_to(b),a.distance_to(b))>=a.distance_to(b)-.31

func volt_chain(source_foe: Foe, power: float, wet: bool):
	var origin := source_foe.center()
	var chained := 0
	for other in foes.duplicate():
		if other == source_foe or other.hp <= 0. or chained >= 2: continue
		if origin.distance_to(other.center()) < 9.5 and unobstructed(origin, other.center()):
			chained += 1
			fx.trace(origin, other.center(), "6cf8ff", 0.088)
			fx.pulse(other.center(), "6cf8ff", 2.2)
			damage(other, power, "6cf8ff", Vector3.INF, 2)
	if chained > 0 and wet:
		game.notify("涉水感电连锁  ·  雷弧扩散!", 1.4)

func damage(foe: Foe, power: float, color: String, bot_origin := Vector3.INF, source := -2, killer_tag := "", is_headshot := false, is_parry := false):
	if foe.hp<=0.: return
	var player_hit := not bot_origin.is_finite()
	var origin: Vector2 = game.pos if player_hit else Vector2(bot_origin.x,bot_origin.z)
	var slot_id := hero.selected if source == -2 else source
	var is_finisher := player_hit and slot_id in [0, 2] and combo == 2
	var poise_broken := false
	if player_hit and game.progress.core_build == 2 and game.overdrive_timer > 0.0 and source != -9:
		power *= 1.18
	if game.duo.active:
		var slot := hero.selected if source==-2 else source
		var strength := (power/DAMAGE[1]-1.)/1.85 if slot==1 else float(combo==2)
		if not game.duo.hit(slot,strength,power): return
	else:
		var poise_dmg := 0.
		if player_hit and not game.party.active:
			var mult := 1.45 if (is_finisher or slot_id == 2) else (1.35 if slot_id == 5 else 0.72)
			if slot_id == 2 and game.progress.has_weapon_tier2(2): mult *= 1.35
			poise_dmg = power * mult
		poise_broken = foe.hit(power,origin.direction_to(foe.flat()),poise_dmg)
	var src_pos: Vector3 = game.focus() if player_hit else bot_origin
	var hit_pos3: Vector3 = foe.head_pos() if is_headshot else foe.center()
	var hit_dir3: Vector3 = (hit_pos3 - src_pos).normalized()
	fx.hit_impact(hit_pos3, hit_dir3, color, power, slot_id, is_finisher or poise_broken or is_headshot or is_parry, player_hit)
	if is_headshot and player_hit:
		headshot_mark = 0.28
		fx.burst(foe.head_pos(), "ff5242", 14, 1.15)
		fx.pulse(foe.head_pos(), "ffe278", 3.4)
		sound.play("orb", -8., 1.85)
	if poise_broken and player_hit:
		fx.poise_break(foe.center())
		sound.play("poise", -7.5)
		game.freeze = maxf(game.freeze, .055)
		game.shake = maxf(game.shake, .14)
		if not world.arena.visible and not game.party.active:
			game.award_credits(35, "破韧爆发  ·  伤害 ×1.55")
		else:
			game.notify("破韧爆发  ·  伤害 ×1.55!", 1.6)
	if player_hit:
		if game.royale and game.royale.active: game.royale.damage_dealt += power
		if tempest<=0.: wind = minf(100.,wind+minf(16.,power*.22))
		var num_pre := "爆头 " if is_headshot else ("弹反 " if is_parry else "")
		fx.number(hit_pos3+Vector3.UP*.58,roundi(power),color,is_finisher or poise_broken or is_headshot or is_parry or power>=50.,num_pre)
		streak_time = 3.2
		streak += 1
		peak_streak = maxi(peak_streak, streak)
		total_damage += power
		var new_rank := 5 if streak >= 22 else (4 if streak >= 15 else (3 if streak >= 10 else (2 if streak >= 6 else (1 if streak >= 3 else 0))))
		peak_style_rank = maxi(peak_style_rank, new_rank)
		if new_rank > style_rank:
			style_rank = new_rank
			style_flash = 1.0
			wind = minf(100., wind + 10.0)
			sound.play("orb", -11., 1.12 + float(style_rank) * 0.14)
		hit_mark = .24 if (is_finisher or poise_broken or is_headshot or is_parry or power>=50.) else .16
		game.shake = maxf(game.shake,.072 if is_finisher else .038)
		if not game.duo.active and slot_id in [0,2,5] and power>=35.: game.freeze = maxf(game.freeze,.036 if is_finisher else .026)
		sound.play("hit",-11. if is_finisher else -12.,0.82 if is_finisher else randf_range(.90,1.22))
		# Resonance Core Build 0 (霜雷连锁): Headshot / Finisher / Parry arcs chain lightning to up to 2 foes within 16m!
		if game.progress.core_build == 0 and source != -9 and (is_headshot or is_finisher or is_parry):
			var c_hits := 0
			var c_src := foe.center()
			for other in foes.duplicate():
				if other == foe or other.hp <= 0.0 or c_hits >= 2: continue
				if c_src.distance_to(other.center()) <= 16.0:
					c_hits += 1
					fx.trace(c_src, other.center(), "64f4ff", 0.095)
					fx.pulse(other.center(), "64f4ff", 2.8)
					damage(other, power * 0.55, "64f4ff", Vector3.INF, -9)
			if c_hits > 0:
				game.core_proc_flash = 1.25
				sound.play_3d("orb", c_src, -7., 1.65, 110.0)
		# Resonance Core Build 1 (破甲虹吸): Parry or Poise Break siphons +22 HP & +35 Stamina + resets Dash CD!
		elif game.progress.core_build == 1 and source != -9 and (is_parry or poise_broken):
			game.core_proc_flash = 1.25
			game.hp = minf(game.max_hp(), game.hp + 22.0)
			game.stamina = minf(100.0, game.stamina + 35.0)
			game.dodge_cooldown = 0.0
			fx.pulse(game.hero.position + Vector3.UP * 1.1, "5ef2a8", 3.6)
	if game.duo.active or foe.hp>0.: return
	if player_hit:
		game.freeze = .048
		game.shake = .11
		var ko_heal := 22.0 if game.progress.core_build == 1 else 8.0
		game.hp = minf(game.max_hp(),game.hp+ko_heal)
		if game.progress.core_build == 1:
			game.core_proc_flash = 1.25
			game.stamina = minf(100.0, game.stamina + 35.0)
			game.dodge_cooldown = 0.0
			fx.pulse(game.hero.position + Vector3.UP * 1.1, "5ef2a8", 3.4)
		if not world.arena.visible and not game.party.active:
			game.award_credits(25 if foe.kind < 2 else 160, "", false)
	sound.play_3d("break", foe.center(), -5., 1.0, 155.0)
	fx.ko_shatter(foe.center(),color)
	if foe.ally: allies.erase(foe)
	else:
		if marked==foe: marked = null
		defeated += 1
		foes.erase(foe)
		if game.royale and game.royale.active:
			game.royale.on_foe_eliminated(foe, killer_tag)
		elif game.events:
			game.events.on_foe_eliminated(foe)
	foe.queue_free()
	if foe.site>=0 and remaining(foe.site)==0:
		if not world.arena.visible and not game.party.active and not game.duo.active:
			game.bullet_time = maxf(game.bullet_time, 0.40)
			fx.pulse(world.point(Island.SITES[foe.site], 1.2), "6ef8ff", 14.0)
			sound.play("gong", -10., 1.22)
			game.award_credits(50, "风塔守卫清场 · 共鸣就绪", true, Color("6ef8ff"))
		game.notify("守卫已清除  ·  靠近光环按 E 点亮风塔")

func shoot(at: Vector3, velocity: Vector3, friendly: bool, power: float, col: String, bot := false):
	var node := fx.art.piece(fx,"orb" if bot else "gem",at,Vector3.ONE*.46 if bot else Vector3(.16,.16,.91),col,3.4)
	if not bot: node.look_at(at+velocity)
	projectiles.append({"node":node,"vel":velocity,"friendly":friendly,"damage":power,"age":0.,"color":col,"bot":bot})

func update_shots(dt: float):
	for i in range(projectiles.size()-1,-1,-1):
		var p := projectiles[i]
		var node: Node3D = p.node
		var step_dt := dt * (0.18 if (not p.friendly and game.bullet_time > 0.) else 1.0)
		p.age += step_dt
		var previous := node.position
		if not p.bot: p.vel.y -= 7.2*step_dt
		node.position += p.vel*step_dt
		var pos := node.position
		var flat := Vector2(pos.x,pos.z)
		var done: bool = p.age>3.2 or pos.y<maxf(Island.SEA,world.height(flat)) or world.blocked(flat,pos.y,.04)
		if not p.bot: fx.trace(previous,pos,p.color,.062)
		if not done:
			var targets := foes if p.friendly else allies
			for foe in targets:
				var close := Geometry3D.get_closest_point_to_segment(foe.center(),previous,pos)
				if close.distance_to(foe.center())<.81*foe.scale.y:
					damage(foe,p.damage,p.color,previous if p.bot else Vector3.INF,1)
					done = true
					break
		if not done and not p.friendly and pos.distance_to(game.focus())<.86:
			game.hurt(p.damage,-Vector2(p.vel.x,p.vel.z))
			done = true
		if done:
			if p.age <= 3.15:
				var bsurf := world.surface_kind(flat, pos.y)
				if bsurf == 4: fx.bullet_impact(Vector3(pos.x, Island.SEA, pos.z), Vector3.UP, 4, sound)
				else: fx.burst(pos,p.color,6,.64)
			else: fx.burst(pos,p.color,6,.64)
			node.queue_free()
			projectiles.remove_at(i)
