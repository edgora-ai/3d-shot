extends RefCounted

const Arena = preload("res://arena.gd")
const Island = preload("res://island.gd")
const Pilot = preload("res://pilot.gd")
const Avatar = preload("res://avatar.gd")
const Foe = preload("res://games/skywake/sentinel.gd")
const Combat = preload("res://encounters.gd")
enum Kind { ALLIES, VERSUS, WORLD }
const LABELS = ["混编协作","阵营对抗","群岛共游"]
const LIMIT = 150.
const HEADER = 14
const BOT_STRIDE = 8
const REBIRTH = 3.
const DRAW = 2
var game: Node
var roaming := false
var versus := false
var actors: Array[Pilot] = []
var bots: Array[Foe] = []
var units := []
var revive := {}
var orders := [0,0]
var squad_bots := [false,false]
var captains := [0,1]
var anchors := [Vector2.ZERO,Vector2.ZERO]
var focus_ids := [-1,-1]
var scores := [0,0]
var limit := 0
var elapsed := 0.
var result := -1
var lit := 0
var local: Pilot
var bot_goals := PackedVector3Array()
var bot_angles := PackedFloat32Array()
var kill_feed: Array[Dictionary] = []

func build(owner_game: Node, kind: int, roster: Array, local_seat: int):
	game = owner_game
	roaming = kind==Kind.WORLD
	versus = kind==Kind.VERSUS
	limit = maxi(10,game.arena.team_size*3)
	var filled := [0,0]
	for profile: Vector4i in roster:
		var person := Pilot.new()
		person.seat = actors.size()
		person.side = person.seat%2 if versus else 0
		person.home = Island.START+Vector2(person.seat*1.7,0.) if roaming else spawn_point(person.side,filled[person.side])
		filled[person.side] += 1
		person.place(game.world,person.home)
		person.yaw = PI if person.side==1 else 0.
		person.look = person.yaw
		if person.seat==local_seat:
			local = person
			person.actor = game.hero
			person.shadow = game.shadow
			game.relocate(person.home)
			game.yaw = person.yaw
			game.pitch = person.pitch
			game.hero.equip(person.slot)
			game.hero.rotation.y = person.yaw
		elif not game.party.dedicated:
			person.actor = Avatar.new()
			person.actor.runner = profile.x
			person.actor.outfit = profile.y
			person.actor.finish = profile.z
			person.actor.terrain = game.world
			game.party.add_child(person.actor)
			person.actor.position = person.feet()
			person.actor.rotation.y = person.look
			person.actor.reset_physics_interpolation()
			person.shadow = game.world.art.blob(game.party,Vector2(1.28,1.1))
		actors.append(person)
		units.append(person)
	if roaming:
		for site in Island.SITES.size():
			for index in 3:
				var offset: Vector2 = [Vector2(1,9),Vector2(-5,3),Vector2(5,-6)][index]
				var role := 2 if site==5 and index==0 else int(index!=0)
				add_bot(1,site,role,Island.SITES[site]+offset,false)
	else:
		for side in 2:
			for index in range(filled[side],game.arena.team_size):
				var role: int = (index-filled[side])%3
				add_bot(side,-3,int(role!=0),spawn_point(side,index),role==2)
	if local: game.resume_after_transfer()

func spawn_point(side: int, index: int) -> Vector2:
	return Arena.CENTER+Arena.FORMATION[index]*(1. if side==0 else -1.)

func add_bot(side: int, site: int, kind: int, point: Vector2, medic: bool):
	if not roaming: squad_bots[side] = true
	var friendly := side==(local.side if local else 0)
	var bot: Foe = game.duel.spawn(site,kind,point,friendly,medic)
	bot.side = side
	bot.rotation.y = PI if side==1 else 0.
	bots.append(bot)
	units.append(bot)
	bot_goals.append(bot.position)
	bot_angles.append(bot.rotation.y)

func dispose():
	for person in actors:
		if person!=local and person.actor:
			person.actor.queue_free()
			person.shadow.queue_free()

func opponent(unit, other) -> bool:
	if other.side==unit.side or other.hp<=0.: return false
	return not (other is Foe and other.site==5 and lit!=31)

func closest(unit, visible := false):
	var best := INF
	var choice = null
	for other in units:
		if not opponent(unit,other): continue
		var distance: float = unit.flat().distance_squared_to(other.flat())
		if distance>=best: continue
		if visible and not game.duel.unobstructed(unit.center(),other.center()): continue
		best = distance
		choice = other
	return choice

func can_order(side: int) -> bool:
	return squad_bots[side]

func act(person: Pilot, action: int) -> bool:
	if person.hp<=0. or result>=0: return false
	if not roaming:
		if not can_order(person.side) or action<0 or action>=Combat.ORDER_NAMES.size(): return false
		orders[person.side] = action
		captains[person.side] = person.seat
		anchors[person.side] = person.pos
		return true
	if action>=0 and action<=Island.SITES.size():
		if action>0 and not (lit & (1<<(action-1))): return false
		if person.recovery>0.: return false
		person.place(game.world,Island.START if action==0 else Island.SITES[action-1]+Vector2(0.,5.))
		return true
	elif action==-1:
		for site in Island.SITES.size():
			if lit & (1<<site) or (site==5 and lit!=31): continue
			if person.pos.distance_to(Island.SITES[site])>=9. or game.duel.remaining(site)>0: continue
			apply_towers(lit | (1<<site))
			for mate in actors:
				mate.home = Island.SITES[site]+Vector2(0.,5.)
				if mate.hp>0.: mate.hp = Pilot.LIFE
			if lit==63: result = 0
			return true
	return false

func apply_towers(mask: int):
	if mask==lit: return
	lit = mask
	if game.party.dedicated: return
	for site in Island.SITES.size():
		if not (mask & (1<<site)) or site in game.progress.lit: continue
		game.progress.lit.append(site)
		game.mark_lit(site)
		game.next_goal()
		if game.pin==Island.SITES[site]: game.pin = Vector2.INF
		var site_label: String = game.world.site_name(site) if game.world.has_method("site_name") else Island.NAMES[site]
		game.notify(site_label+" 已点亮  ·  全队解锁传送")
		game.sound.play("gong",-10.)
	if mask == 31:
		game.stunt_toast = "五塔齐鸣 · 垂星之主终局决战已解锁!"
		game.stunt_toast_time = 3.2; game.stunt_toast_col = Color("ffdc86")

func cast(person: Pilot, slot: int):
	if result>=0 or person.hp<=0.: return
	var origin := person.center()
	if slot==Avatar.BELL:
		person.hp = minf(Pilot.LIFE, person.hp + 12.)
		game.party.effect(person.seat,slot,origin,game.duel.ward_origin(person.pos),0.)
		return
	var power: float = 98. if slot<0 else Combat.DAMAGE[slot]
	if slot==1: power *= 1.+person.charge*1.85
	if slot in [0,2] and person.combo==2: power *= 1.6
	var view := Basis.from_euler(Vector3(person.pitch,person.yaw,0.))
	var eye := person.feet()+Vector3.UP*1.59+view.x*.64
	var targets := []
	var ranked := []
	var best := INF
	for other in units:
		if not opponent(person,other): continue
		var at: Vector3 = other.center()
		var offset := at-eye
		var depth := offset.dot(-view.z)
		var distance := at.distance_to(origin)
		var rank := 0.
		if slot in [-1,0,2]:
			var reach := 12. if slot<0 else (4.24 if slot==0 else 3.37)
			if distance>reach or (slot>=0 and depth<-.6): continue
		else:
			if depth<.2 or depth>(22. if slot==4 else 146.): continue
			var miss := (offset+view.z*depth).length()
			if miss>.88+depth*(.145 if slot==4 else (.025 if person.aim else .059)): continue
			rank = miss/maxf(1.,depth)+depth*.00081
		if not game.duel.unobstructed(origin,at): continue
		if slot in [-1,0,2,4]: targets.append(other)
		elif slot == 5:
			ranked.append({"u": other, "d": depth})
		elif rank<best:
			best = rank
			targets = [other]
	if slot == 5 and not ranked.is_empty():
		ranked.sort_custom(func(a, b): return float(a.d) < float(b.d))
		for ri in mini(2, ranked.size()):
			targets.append(ranked[ri].u)
	if slot==Avatar.ORBIT and not targets.is_empty():
		while targets.size()<3:
			var start: Vector3 = targets.back().center()
			var candidate = null
			best = Combat.LINK_REACH
			for other in units:
				if not opponent(person,other) or other in targets: continue
				var distance: float = start.distance_to(other.center())
				if distance<best and game.duel.unobstructed(start,other.center()):
					candidate = other
					best = distance
			if not candidate: break
			targets.append(candidate)
	if targets.is_empty(): game.party.effect(person.seat,slot,origin,origin-view.z*(22. if slot==4 else 32.),0.)
	for other in targets:
		var eff_power := power
		if slot == 4:
			var d_sc := origin.distance_to(other.center())
			eff_power *= lerpf(1.0, 0.35, clampf((d_sc - 6.0) / 16.0, 0.0, 1.0))
		var amount := damage(person,other,eff_power)
		game.party.effect(person.seat,slot,origin,other.center(),amount)
		if result>=0: break
		if slot==Avatar.ORBIT:
			origin = other.center()
			power *= .72

func damage(source, target, power: float) -> float:
	if result>=0 or source.hp<=0. or not opponent(source,target): return 0.
	var feet: Vector3 = target.feet() if target is Pilot else target.position
	if game.duel.ward_remaining(feet,target.side)>0.: return 0.
	var before: float = target.hp
	if target is Pilot:
		if target.protection>0.: return 0.
		target.hp = maxf(0.,target.hp-power)
		target.hit_from = target.pos.direction_to(source.flat())
		target.recovery = 5.
		if target.hp<=0.:
			target.respawn = REBIRTH
			target.clear_input()
	else:
		target.hit(power,source.flat().direction_to(target.flat()))
		if target.hp<=0.:
			target.visible = false
			if not roaming: revive[target] = elapsed+REBIRTH
	if source is Pilot:
		source.wind = minf(100.,source.wind+minf(16.,power*.22))
		if target.hp<=0.: source.kills += 1
	if target.hp<=0. and not roaming:
		scores[source.side] += 1
		if scores[source.side]>=limit: result = source.side
	if target.hp <= 0.0:
		var k_lbl := ("行者 %02d" % (source.seat + 1)) if source is Pilot else "机甲守卫"
		var v_lbl := ("行者 %02d" % (target.seat + 1)) if target is Pilot else "敌方机甲"
		kill_feed.push_front({"text": "%s  击败  %s" % [k_lbl, v_lbl], "col": Color("6ef8ff") if (local != null and source.side == local.side) else Color("ff8066"), "t": 5.0})
		while kill_feed.size() > 3: kill_feed.pop_back()
	return before-target.hp

func assist(person: Pilot):
	var enemy = closest(person)
	if roaming and (not enemy or person.pos.distance_to(enemy.flat())>35.):
		var leader: Pilot
		for mate in actors:
			if mate.substitute or mate.hp<=0.: continue
			if not leader or person.pos.distance_squared_to(mate.pos)<person.pos.distance_squared_to(leader.pos): leader = mate
		var travel := Vector2.ZERO
		if leader and person.pos.distance_to(leader.pos)>4.: travel = person.pos.direction_to(leader.pos)
		person.control(travel,Vector2(person.look,0.),Avatar.ORBIT,Pilot.RUN)
		return
	if not enemy: return
	var point: Vector2 = enemy.flat()
	var distance := person.pos.distance_to(point)
	var clear: bool = game.duel.unobstructed(person.center(),enemy.center())
	var waypoint: Vector2 = point if roaming else game.arena.route(person.pos,game.arena.approach(point))
	var travel := person.pos.direction_to(waypoint) if not clear or distance>13. else Vector2.ZERO
	var delta := point-person.pos
	var view := Vector2(atan2(-delta.x,-delta.y),atan2(enemy.center().y-person.altitude-1.59,distance))
	person.control(travel,view,Avatar.ORBIT,Pilot.FIRE if clear and distance<28. else 0)

func advance(dt: float):
	if result>=0: return
	elapsed += dt
	if not roaming and elapsed>=LIMIT:
		result = DRAW if scores[0]==scores[1] else int(scores[1]>scores[0])
		return
	for person in actors:
		if person.substitute: assist(person)
		person.advance(dt,self)
		if result>=0: return
	for side in 2:
		focus_ids[side] = units.find(closest(actors[captains[side]],true)) if orders[side]==Combat.Order.FOCUS else -1
	for index in bots.size():
		var bot := bots[index]
		if bot.hp<=0.:
			if roaming or elapsed<revive[bot]: continue
			bot.respawn(game.world)
			revive.erase(bot)
		if roaming and bot.site==5 and lit!=31:
			bot.visible = false
			continue
		var enemy = units[focus_ids[bot.side]] if focus_ids[bot.side]>=0 else null
		if not enemy or enemy.hp<=0.: enemy = closest(bot)
		if not enemy: continue
		var goal: Vector2 = enemy.flat()
		var avoid := Vector2.ZERO
		var regroup := false
		if not roaming:
			for other in units:
				if other==bot or other.hp<=0.: continue
				var offset: Vector2 = bot.flat()-other.flat()
				if offset.length_squared()<3.24: avoid += offset.normalized()*(1.8-offset.length())*3.
			var order: int = orders[bot.side]
			if order in [Combat.Order.FOLLOW,Combat.Order.GUARD]:
				var anchor: Vector2 = anchors[bot.side] if order==Combat.Order.GUARD else actors[captains[bot.side]].pos
				if bot.flat().distance_to(anchor)>7. or goal.distance_to(anchor)>8.:
					goal = game.arena.approach(Arena.CENTER+(anchor-Arena.CENTER+Vector2.from_angle(index*2.4)*3.).limit_length(Arena.RADIUS-1.))
					regroup = true
			var patient = bot.special(dt,units,game.duel)
			if patient: game.party.effect(-index-1,-3,bot.center(),patient.center(),0.)
		var attack := bot.tick(dt,goal,game.world,avoid,regroup,versus)
		if attack.is_empty(): continue
		if attack == "boss_fan":
			var aim_p: Vector3 = game.world.point(bot.locked, 1.0)
			var lead_d: Vector3 = bot.center().direction_to(aim_p)
			for fi in range(-2, 3):
				var sp_d := lead_d.rotated(Vector3.UP, float(fi) * 0.16)
				var sp_end := bot.center() + sp_d * 18.0
				for other in units:
					if other.side == bot.side or other.hp <= 0.0: continue
					var rel: Vector3 = other.center() - bot.center()
					var proj := rel.dot(sp_d)
					if proj > 0.5 and proj < 18.5 and (rel - sp_d * proj).length() < 1.55 and game.duel.unobstructed(bot.center(), other.center()):
						damage(bot, other, 16.0)
						sp_end = other.center()
						break
				game.party.effect(-index - 1, -2, bot.center(), sp_end, 1.4)
				if result >= 0: return
			continue
		var radius := 3.16 if attack=="bash" else (6.5 if attack=="nova" else (4.2 if attack=="bomb" else 1.87))
		var point: Vector3 = game.world.point(bot.locked, 0.3 if attack=="bomb" else 1.) if attack in ["bolt", "bomb"] else bot.center()
		var bot_dmg := 24. if attack=="nova" else (22. if attack=="bomb" else 14.)
		for other in units:
			if other.side==bot.side or other.hp<=0. or point.distance_to(other.center())>radius: continue
			if game.duel.unobstructed(bot.center(),other.center()): damage(bot,other,bot_dmg)
			if result>=0: break
		game.party.effect(-index-1,-2,bot.center(),point,radius)
		if result>=0: return

func snapshot() -> PackedFloat32Array:
	var data := PackedFloat32Array([elapsed,scores[0],scores[1],lit,result,orders[0],orders[1],game.world.hour,
		anchors[0].x,anchors[0].y,anchors[1].x,anchors[1].y,focus_ids[0],focus_ids[1]])
	for person in actors: person.pack(data)
	for bot in bots:
		data.append_array([bot.position.x,bot.position.y,bot.position.z,bot.rotation.y,bot.hp,bot.windup,bot.flash,bot.shield])
	return data

func receive(data: PackedFloat32Array):
	if data.size()!=HEADER+actors.size()*Pilot.STRIDE+bots.size()*BOT_STRIDE or data[0]<elapsed or result>=0: return
	elapsed = data[0]
	scores = [int(data[1]),int(data[2])]
	if roaming: apply_towers(int(data[3]))
	result = int(data[4])
	orders = [int(data[5]),int(data[6])]
	if absf(game.world.hour-data[7])>.02: game.world.set_hour(data[7])
	for side in 2:
		anchors[side] = Vector2(data[8+side*2],data[9+side*2])
		focus_ids[side] = int(data[12+side])
	var offset := HEADER
	for person in actors:
		person.unpack(data,offset)
		offset += Pilot.STRIDE
	for index in bots.size():
		var bot := bots[index]
		bot_goals[index] = Vector3(data[offset],data[offset+1],data[offset+2])
		bot_angles[index] = data[offset+3]
		bot.hp = data[offset+4]
		bot.windup = data[offset+5]
		bot.flash = data[offset+6]
		bot.shield = data[offset+7]
		offset += BOT_STRIDE

func render(dt: float, server: bool):
	var blend := 1.-exp(-dt*28.)
	for person in actors:
		var actor := person.actor
		var mine := person==local
		var target := person.feet()
		var snap := actor.position.distance_squared_to(target)>16.
		actor.position = target if server or snap else actor.position.lerp(target,blend)
		actor.rotation.y = lerp_angle(actor.rotation.y,person.look,blend)
		actor.motion = person.velocity
		actor.rise = person.vertical
		actor.aim_pitch = person.pitch
		actor.swimming = person.swimming
		actor.underwater_dive = person.swimming and person.feet().y < Island.SEA - 1.75
		if not mine and actor.selected!=person.slot: actor.equip(person.slot)
		if snap:
			actor.reset_pose()
			actor.reset_physics_interpolation()
		if mine:
			game.pos = Vector2(actor.position.x,actor.position.z)
			game.altitude = actor.position.y
			game.velocity = person.velocity
			game.vertical = person.vertical
			game.grounded = person.grounded
			game.swimming = person.swimming
			game.gliding = person.gliding
			game.dodge = person.dodge
			game.dodge_cooldown = person.dodge_cooldown
			game.stamina = person.stamina
			game.exhausted = person.exhausted
			if game.hp>person.hp:
				if person.hp<=0.: game.release_controls()
				game.red_edge = .58
				game.hit_from = person.hit_from
				game.sound.play("hit",-10.,.63)
			game.hp = person.hp
			game.duel.cooldown = person.cooldown
			game.duel.ward_cooldown = person.bell
			game.duel.wind = person.wind
			game.duel.attack = person.swing
			game.duel.charge = person.charge
			game.duel.defeated = person.kills
			game.duel.order = orders[person.side]
			game.duel.guard = anchors[person.side]
			var marked: int = focus_ids[person.side]
			game.duel.marked = units[marked] if marked>=actors.size() and marked<units.size() else null
			game.duel.hit_mark = maxf(0.,game.duel.hit_mark-dt)
			game.place_hero(game.world.footing(game.pos,game.BODY_RADIUS))
			game.camera_step(dt,snap)
		else:
			actor.visible = not game.obscures_player(actor.position+Vector3.UP) and actor.position.distance_squared_to(game.hero.position)<40000.
			person.shadow.position = game.world.point(person.pos,.09)
			person.shadow.visible = actor.visible and absf(person.altitude-person.shadow.position.y)<4.
		if person.hp<=0.:
			actor.visible = false
			person.shadow.visible = false
		elif actor.visible: actor.animate(dt,person.velocity.length(),not person.grounded,person.gliding,person.aim,person.swing,person.combo,person.dodge*4.,person.charge)
	for index in bots.size():
		var bot := bots[index]
		bot.visible = bot.hp>0. and bot.flat().distance_squared_to(game.pos)<36000. and (bot.site!=5 or lit==31)
		if not server:
			var distance := bot.position.distance_to(bot_goals[index])
			bot.position = bot_goals[index] if distance>4. else bot.position.lerp(bot_goals[index],blend)
			bot.rotation.y = lerp_angle(bot.rotation.y,bot_angles[index],blend)
			if bot.visible:
				bot.clock += dt
				bot.animate_shell(dt,distance*blend)
		if bot.visible and bot.ally and game.obscures_player(bot.center()): bot.visible = false
	game.arena.elapsed = elapsed
	for ki in range(kill_feed.size() - 1, -1, -1):
		kill_feed[ki].t = float(kill_feed[ki].t) - dt
		if float(kill_feed[ki].t) <= 0.0: kill_feed.remove_at(ki)
	if roaming: game.update_navigation()
	if result>=0 and game.mode not in [game.Mode.WIN,game.Mode.DOWN]:
		game.switch(game.Mode.WIN if result==local.side else game.Mode.DOWN)

func show_effect(source: int, slot: int, origin: Vector3, at: Vector3, amount: float):
	if source<0:
		var bot := bots[-source-1]
		if slot==-3: game.duel.skill_effect(bot,at)
		else:
			var tint := "44eeff" if bot.ally else "ff7054"
			game.fx.trace(origin,at,tint,.066)
			game.fx.pulse(at,tint,amount*2.)
		return
	var person := actors[source]
	var color: String = "84ffff" if slot<0 else Avatar.COLORS[slot]
	if slot==Avatar.BELL:
		game.duel.place_ward(at,person.side)
		return
	if slot<0: game.fx.tempest(origin)
	elif slot in [0,2]: game.fx.slash(origin,person.look,color,person.combo,3.)
	elif slot == 4:
		var dir_s := (at - origin).normalized()
		var dist_s := maxf(2.0, origin.distance_to(at))
		for pi in 5:
			var sp_s := dir_s.rotated(Vector3.UP, (float(pi) - 2.0) * 0.055)
			game.fx.trace(origin, origin + sp_s * dist_s, color, 0.042)
	elif slot == 5 and game.fx.has_method("rail_beam"):
		game.fx.rail_beam(origin, at, color)
	else: game.fx.trace(origin,at,color,.073)
	if amount>0.:
		game.fx.burst(at,color,6)
		if person==local:
			game.duel.hit_mark = .19
			game.fx.number(at+Vector3.UP*.64,roundi(amount),color)
	if person==local: game.sound.play("gong" if slot<0 else Combat.CUES[slot],-12.)
