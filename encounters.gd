extends RefCounted

const Foe = preload("res://games/skywake/sentinel.gd")
const Art = preload("res://platform/render/art.gd")
const Avatar = preload("res://avatar.gd")
const Arena = preload("res://arena.gd")
const Island = preload("res://island.gd")
const Effects = preload("res://effects.gd")
const Sound = preload("res://sound.gd")
const StrikeOps = preload("res://games/skywake/encounters_strike_ops.gd")
const ProjectileOps = preload("res://games/skywake/encounters_projectile_ops.gd")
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
var ragdolls: Array[Foe] = []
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
var arrow_fire := false
var arrow_volt := false
var _bow_full_notified := false
var parry_window := 0.0
var parry_cd := 0.0
var heavy_hold := 0.0
var dodge_attack_t := 0.0
var soft_lock: Foe = null
var boss_hazards: Array[Dictionary] = []

func prepare(owner: Node):
	game = owner
	world = game.world
	hero = game.hero
	fx = game.fx
	sound = game.sound
	art.outline = true
	if world.arena.visible or game.party.active or (game.royale and game.royale.active) or (game.cs_mode and game.cs_mode.active): return
	for i in Island.SITES.size():
		if game.progress.lit.has(i): continue
		if i==5:
			if game.progress.lit.size()==5: boss()
			continue
		var center: Vector2 = Island.SITES[i]
		for j in range(3+int(i>=2)):
			var offset: Vector2 = [Vector2(2,10),Vector2(-6,2),Vector2(5,-7),Vector2(-10,-5)][j]
			var is_drone := (j == 2 or (i == 4 and j == 3))
			var is_medic := (i >= 2 and j == 2)
			spawn(i, 1 if is_drone else 0, center + offset, false, is_medic)
	spawn(-2,0,Island.START+Vector2(24,-18))
	spawn(-2,1,Island.START+Vector2(32,-24))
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
	var b_foe := spawn(5,2,Island.SITES[5]+Vector2(0,8))
	b_foe.set_meta("boss_phase", 1)
	for s in [-1,1]: spawn(5,1,Island.SITES[5]+Vector2(s*11,-4))
	# Equip the Sky Temple Boss Arena with BotW Chemistry barrels & conductive relic cubes (deduped)!
	if game and game.chemistry and not world.arena.visible and not game.party.active:
		var has_near := func(pt2: Vector2) -> bool:
			for o_c in game.chemistry.objects:
				if bool(o_c.alive) and Vector2(o_c.pos.x, o_c.pos.z).distance_to(pt2) < 3.5:
					return true
			return false
		for off_e: Vector2 in [Vector2(-12.5, 11.5), Vector2(12.5, 11.5)]:
			var p_e: Vector2 = Island.SITES[5] + off_e
			if not has_near.call(p_e): game.chemistry._spawn_obj("explosive", p_e)
		for off_m: Vector2 in [Vector2(-6.5, -2.5), Vector2(6.5, -2.5)]:
			var p_m: Vector2 = Island.SITES[5] + off_m
			if not has_near.call(p_m): game.chemistry._spawn_obj("metal_crate", p_m)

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
	for p in projectiles:
		if is_instance_valid(p.node): p.node.queue_free()
	projectiles.clear()
	for ward in wards:
		if is_instance_valid(ward.node): ward.node.queue_free()
	wards.clear()
	for hz in boss_hazards:
		if String(hz.get("kind", "")) == "leap" and is_instance_valid(hz.get("bot")):
			var lbot: Node3D = hz.bot as Node3D
			lbot.set_meta("leaping", false)
			if hz.has("end"): lbot.position = Vector3(hz.end)
		var rn: Node3D = hz.get("ring")
		if is_instance_valid(rn): rn.queue_free()
		for rr in hz.get("rings", []):
			if is_instance_valid(rr): (rr as Node3D).queue_free()
	boss_hazards.clear()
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
	if not game.can_combat_action() or game.in_safe_interior() or tempest>0.: return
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
	if game.chemistry and not world.arena.visible and not game.party.active:
		game.chemistry.gust_wind(hero.position, Vector3(-sin(game.yaw), 0.0, -cos(game.yaw)), 13.0)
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
	else:
		var prev_w := wind
		wind = minf(100.,wind+dt*3.7)
		if prev_w < 100.0 and wind >= 100.0 and danger and sound:
			sound.play_voice("vo_ow_ult", -5.2, 12.0)
	cooldown = maxf(0.,cooldown-dt)
	chain = maxf(0.,chain-dt)
	streak_time = maxf(0.,streak_time-dt)
	style_flash = maxf(0.,style_flash-dt)
	if streak_time<=0.:
		streak = 0
		style_rank = 0
	hit_mark = maxf(0.,hit_mark-dt)
	headshot_mark = maxf(0.,headshot_mark-dt)
	parry_window = maxf(0., parry_window - dt)
	parry_cd = maxf(0., parry_cd - dt)
	dodge_attack_t = maxf(0., dodge_attack_t - dt)
	if is_instance_valid(soft_lock) and (soft_lock.hp <= 0.0 or not soft_lock.visible or game.pos.distance_to(soft_lock.flat()) > 26.0):
		soft_lock = null
	_tick_boss_hazards(dt * (0.18 if game.bullet_time > 0. else 1.0))
	swing_time = maxf(0.,swing_time-dt)
	attack = swing_time/float(DELAY[hero.selected])
	if not game.can_combat_action() or game.gliding or game.in_safe_interior(): reset_action()
	elif hero.selected in [0,2]:
		var lockout := cooldown if game.counter_ready > 0. else maxf(cooldown,game.dodge)
		if game.fire and game.keys.has(KEY_SHIFT): heavy_hold = minf(0.8, heavy_hold + dt)
		else: heavy_hold = 0.0
		if pressed and lockout<=MELEE_BUFFER: melee_queued = true
		if lockout<=0. and (game.fire or melee_queued):
			melee_queued = false
			if game.counter_ready > 0.: game.dodge = 0.
			var is_heavy_hold: bool = (game.keys.has(KEY_SHIFT) or heavy_hold >= 0.42) and not game.duo.active and not game.party.active
			heavy_hold = 0.0
			strike(is_heavy_hold)
	elif game.dodge>0.: reset_action()
	elif hero.selected==Avatar.BELL:
		if pressed and maxf(ward_cooldown,cooldown)<=WARD_BUFFER: ward_queued = true
		if ward_queued and ward_cooldown<=0. and cooldown<=0.:
			ward_queued = false
			strike()
	elif hero.selected==1:
		if game.fire and cooldown<=0.:
			if charge <= 0.001:
				_bow_full_notified = false
				sound.play("bow", -16.5, 0.78)
			charge = minf(1.,charge+dt*1.28)
			if charge >= 0.72 and not _bow_full_notified:
				_bow_full_notified = true
				sound.play("orb", -11.5, 1.72)
				var b_tip: Vector3 = hero.bow_glow.global_position if (hero.bow_glow and hero.bow_glow.is_inside_tree()) else hero.muzzle_global()
				fx.burst(b_tip, "ffe278", 6, 0.55)
		elif charge <= 0.001:
			_bow_full_notified = false
		# BotW Elemental Arrow Infusion: drawing Star Bow near ANY fire/brazier/campfire ignites arrow tip into Fire Arrow!
		var near_fire := false
		if not world.arena.visible and not game.party.active and not (game.royale and game.royale.active):
			if game.chemistry:
				if game.chemistry.thermal_updraft(hero.position) > 0.12:
					near_fire = true
				else:
					for fp in game.chemistry.fires:
						if (fp.pos as Vector3).distance_to(hero.position) <= 6.2:
							near_fire = true; break
			if not near_fire and world.ecology and world.ecology.has_method("nearest_campfire"):
				if world.ecology.nearest_campfire(hero.position, 5.8).is_finite():
					near_fire = true
			if not near_fire and game.survival:
				for sp_pot in game.survival.pots:
					if (sp_pot.pos as Vector3).distance_to(hero.position) <= 5.5:
						near_fire = true; break
		if near_fire and (game.aim or charge > 0.0 or game.aerial_focus):
			arrow_fire = true
			arrow_volt = false
		elif not (game.aim or charge > 0.0 or game.aerial_focus):
			arrow_fire = false
			arrow_volt = false
		elif world.is_raining() and charge >= 0.55 and not arrow_fire:
			arrow_volt = true
		if (arrow_fire or arrow_volt) and (game.aim or charge > 0.0 or game.aerial_focus) and Engine.get_physics_frames() % 3 == 0:
			var bow_tip: Vector3 = hero.bow_glow.global_position if (hero.bow_glow and hero.bow_glow.is_inside_tree()) else hero.muzzle_global()
			fx.burst_dir(bow_tip, Vector3.UP, "ff7a28" if arrow_fire else "64f8ff", 2, 0.72, 0.55)
		if (released or (not game.fire and charge > 0.)) and cooldown<=0. and (charge>0. or pressed): strike()
	elif (game.fire or pressed) and cooldown<=0.: strike()
	if hero.selected != 1:
		arrow_fire = false
		arrow_volt = false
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
	var open_attack_tokens := 0
	for foe_t: Foe in foes:
		if is_instance_valid(foe_t) and foe_t.hp > 0. and not foe_t.ally and foe_t.windup > 0. and foe_t.kind == 0:
			open_attack_tokens += 1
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
		elif foe.alert and not foe.ally and foe.visible:
			var origin_o := foe.flat()
			var sep_r := 2.4 * foe.scale.y
			var sep_sq := sep_r * sep_r
			for other_o: Foe in foes:
				if foe == other_o or other_o.hp <= 0. or not other_o.visible: continue
				var off_o := origin_o - other_o.flat()
				var d2_o := off_o.length_squared()
				if d2_o > 0.001 and d2_o < sep_sq:
					avoid += off_o.normalized() * (sep_r - sqrt(d2_o)) * 2.8
			if foe.kind == 0 and origin_o.distance_to(target) > 3.2 and origin_o.distance_to(target) < 14.0:
				var flank_sign := 1.0 if (int(absf(foe.home.x * 13.0 + foe.home.y * 7.0)) % 2 == 0) else -1.0
				avoid += origin_o.direction_to(target).orthogonal() * flank_sign * 1.45
		if world.arena.visible and world.arena.match_id==Arena.Match.TEAM:
			var patient = foe.special(bot_dt,bots,self)
			if patient: skill_effect(foe,patient.center())
		var phys_f := Engine.get_physics_frames()
		if game.royale and game.royale.active and foe.site == -3:
			var rival_t: Foe = null
			var prev_rt = foe.get_meta("rival_target") if foe.has_meta("rival_target") else null
			if is_instance_valid(prev_rt) and (prev_rt as Foe).hp > 0.0 and foe.flat().distance_squared_to((prev_rt as Foe).flat()) < 56.0 * 56.0:
				rival_t = prev_rt as Foe
			if rival_t == null or (phys_f + int(foe.get_instance_id())) % 15 == 0:
				var best_d := foe.flat().distance_squared_to(game.pos)
				rival_t = null
				for other_r: Foe in foes:
					if other_r == foe or other_r.hp <= 0.0 or other_r.site != -3: continue
					var rd := foe.flat().distance_squared_to(other_r.flat())
					if rd < 52.0 * 52.0 and rd < best_d * 0.92 and has_ai_vision(foe.center(), other_r.center()):
						best_d = rd
						rival_t = other_r
				foe.set_meta("rival_target", rival_t)
			if rival_t != null:
				target = rival_t.flat()
		if not foe.ally and foe.visible and not world.arena.visible and game.chemistry and not game.chemistry.fires.is_empty():
			var f_orig := foe.flat()
			for fp_a in game.chemistry.fires:
				var f2 := Vector2((fp_a.pos as Vector3).x, (fp_a.pos as Vector3).z)
				var fdiff := f_orig - f2
				var frad := maxf(3.6, float(fp_a.radius) + 0.8)
				if fdiff.length_squared() > 0.01 and fdiff.length_squared() < frad * frad:
					avoid += fdiff.normalized() * 4.8
		var stealth_mult := 1.0
		if not world.arena.visible and not game.party.active and not foe.ally:
			if game.stealth_hidden: stealth_mult = 0.34
			elif game.crouching: stealth_mult = 0.62
		var can_melee_token := world.arena.visible or foe.ally or foe.kind != 0 or foe.has_meta("royale_name") or foe.windup > 0.0 or open_attack_tokens < 2
		var prev_wu := foe.windup
		var los_end: Vector3 = game.focus()
		var rt_los = foe.get_meta("rival_target") if foe.has_meta("rival_target") else null
		if is_instance_valid(rt_los) and (rt_los as Foe).hp > 0.0:
			los_end = (rt_los as Foe).center()
		var dist_t_sq := foe.flat().distance_squared_to(target)
		var need_vis: bool = (not world.arena.visible) and (not foe.ally) and (foe.alert or dist_t_sq < 42.0 * 42.0)
		var vis_clear: bool = true
		if not (world.arena.visible or foe.ally):
			if not need_vis:
				vis_clear = false
				foe.set_meta("_vis_ok", false)
			else:
				var last_vf: int = int(foe.get_meta("_vis_f")) if foe.has_meta("_vis_f") else -999
				var due := (phys_f - last_vf >= 8) or (foe.windup > 0.0 and foe.windup <= 0.16 and phys_f - last_vf >= 2)
				if not foe.has_meta("_vis_ok") or (due and (phys_f + int(foe.get_instance_id())) % 4 == 0) or (phys_f - last_vf >= 12):
					vis_clear = has_ai_vision(foe.center(), los_end)
					foe.set_meta("_vis_ok", vis_clear)
					foe.set_meta("_vis_f", phys_f)
				else:
					vis_clear = bool(foe.get_meta("_vis_ok"))
		var has_los_f: bool = world.arena.visible or foe.ally or vis_clear
		var act := foe.tick(bot_dt, target, world, avoid, regroup, false, stealth_mult, can_melee_token, has_los_f)
		if prev_wu <= 0.0 and foe.windup > 0.0 and not foe.ally and foe.kind == 0:
			open_attack_tokens += 1
		if not foe.ally and prev_wu > 0.36 and foe.windup > 0.0 and foe.windup <= 0.36 and foe.visible:
			sound.play_3d("orb", foe.center(), -15.5, 1.82, 34.0)
		if not foe.visible: continue
		# Sniper Scout Crimson Laser Sightline Telegraph (LOS+Smoke guarded so lasers NEVER pierce solid walls or smoke!)
		if not foe.ally and foe.kind == 1 and foe.windup > 0.0 and foe.windup < 0.65 and Engine.get_physics_frames() % 3 == 0:
			if vis_clear:
				fx.trace(foe.center(), los_end, "ff2838", 0.018)
		danger = danger or foe.alert
		if game.driving and absf(game.car.speed)>10. and game.pos.distance_to(foe.flat())<2.55 and absf(game.car.position.y - foe.position.y) < 2.2 and foe.flash<=0.:
			damage(foe,absf(game.car.speed)*2.4,"ffbf68")
		# BotW Wildfire Reactivity: camp Sentinels standing inside active flames take periodic burn damage!
		if not foe.ally and foe.hp > 0.0 and not world.arena.visible and game.chemistry and not game.chemistry.fires.is_empty():
			var bcd: float = maxf(0.0, (float(foe.get_meta("burn_cd")) if foe.has_meta("burn_cd") else 0.0) - dt)
			foe.set_meta("burn_cd", bcd)
			if bcd <= 0.0:
				var fp3 := foe.position
				for fpatch in game.chemistry.fires:
					if (fpatch.pos as Vector3).distance_to(fp3) <= maxf(3.4, float(fpatch.radius) * 0.95):
						foe.set_meta("burn_cd", 0.90)
						fx.burst_dir(foe.center(), Vector3.UP, "ff7a2e", 8, 1.0, 0.75)
						var was_alert := foe.alert
						damage(foe, 14.0, "ff7a2e", Vector3.INF, -1)
						if not was_alert and game.pos.distance_to(foe.flat()) > 18.0:
							foe.alert = false
						break
		if not act.is_empty() and foe.hp>0.: bot_action(foe,act)
		if foe.ally and game.obscures_player(foe.center()): foe.visible = false
	update_shots(dt)
	if not ragdolls.is_empty():
		for ri in range(ragdolls.size() - 1, -1, -1):
			var rf: Foe = ragdolls[ri]
			if not is_instance_valid(rf) or rf.ragdoll_t <= 0.02:
				ragdolls.remove_at(ri)
			else:
				rf.tick(dt, game.pos, world)
	if world.arena.visible:
		if game.mode==game.Mode.PLAY: world.arena.tick(dt,game)
	elif game.progress.lit.size()==6 and not (game.royale and game.royale.active) and not game.party.active and (game.interiors == null or game.interiors.current_interior.is_empty()):
		next_wave -= dt
		if next_wave<=0. and foes.size()<9:
			next_wave = 24.
			var p: Vector2 = game.pos+Vector2.from_angle(world.time*2.)*68.
			if p.distance_to(game.pos) >= 58.0 and world.height(p)>Island.SEA and not world.blocked(p,world.height(p),1.): spawn(-1,randi()%2,p)

func skill_effect(bot: Foe, at: Vector3):
	if bot.role==Foe.Role.MEDIC:
		fx.trace(bot.center(),at,"82ffb5",.094)
		fx.pulse(at,"82ffb5",2.8)
	else: fx.pulse(at,"8befff" if bot.ally else "ffb67b",2.3)

func bot_action(bot: Foe, act: String):
	var origin := bot.center()
	var aim: Vector3 = game.focus() if (not bot.ally and bot.locked.distance_to(game.pos) < 3.5) else world.point(bot.locked,1.)
	var color := "44eeff" if bot.ally else "ff4a31"
	# Battle Royale 3.0: Real on-screen AI-vs-AI combat + smoke-respecting ranged engagement against player!
	if game.royale and game.royale.active and bot.site == -3:
		var rt = bot.get_meta("rival_target") if bot.has_meta("rival_target") else null
		if is_instance_valid(rt) and (rt as Foe).hp > 0.0 and has_ai_vision(origin, (rt as Foe).center()):
			var r_foe := rt as Foe
			fx.trace(origin, r_foe.center(), "ff9442", 0.055)
			fx.muzzle_flash(origin, origin.direction_to(r_foe.center()), "ff9442", 0.36)
			var r_name: String = String(bot.get_meta("royale_name")) if bot.has_meta("royale_name") else "对手"
			damage(r_foe, 24.0, "ff8c42", origin, 3, r_name)
			sound.play_3d("rapid", origin, -8., randf_range(0.9, 1.15), 180.0)
			return
		elif (act == "bash" or act == "bolt") and not has_ai_vision(origin, game.focus()):
			return
		elif act == "bash" and origin.distance_to(game.focus()) > 4.2:
			var bdir := origin.direction_to(game.focus())
			shoot(origin, bdir * 24.0, false, 10.0, "ff7a42", true)
			fx.muzzle_flash(origin, bdir, "ff9442", 0.34)
			sound.play_3d("rapid", origin, -9., 1.05, 160.0)
			return
	if act=="bomb":
		var launch_pos := origin + Vector3.UP * 0.72
		var to_t := aim - launch_pos
		var horiz := Vector2(to_t.x, to_t.z)
		var dist := horiz.length()
		var t_flight := clampf(dist / 13.5, 0.72, 1.48)
		var g_bomb := 16.0
		var vy := (to_t.y + 0.5 * g_bomb * t_flight * t_flight) / t_flight
		var bvel := Vector3(horiz.x / t_flight, vy, horiz.y / t_flight)
		shoot(launch_pos, bvel, bot.ally, 22.0, "ff5628", true, false, true, false, true)
		fx.pulse(Vector3(aim.x, world.height(Vector2(aim.x, aim.z)) + 0.14, aim.z), "ff4a2a", 8.2, Vector3.UP)
		fx.burst(launch_pos, "ff5c38", 12, 1.0)
		sound.play_3d("blast", origin, -10.5, 1.38, 135.0)
		return
	if act=="bash" or act=="nova":
		var radius := 3.16 if act=="bash" else 6.5
		var amount := 12. if act=="bash" else 24.
		fx.pulse(bot.position+Vector3.UP*.44,color,radius*2.)
		fx.burst_dir(bot.position + Vector3.UP * 0.28, Vector3.UP, color, 14 if act == "bash" else 24, 1.25 if act == "bash" else 1.55, 1.15)
		sound.play_3d("hit", origin, -10.5, 0.72 if act == "bash" else 0.58, 95.0)
		if not bot.ally and origin.distance_to(game.focus())<radius and unobstructed(origin,game.focus()):
			game.hurt(amount,bot.flat()-game.pos)
		var targets := foes if bot.ally else allies
		for other: Foe in targets.duplicate():
			if origin.distance_to(other.center())<radius and unobstructed(origin,other.center()): damage(other,amount,color,origin)
	if act=="boss_fan":
		var lead_dir := origin.direction_to(aim)
		for fi in range(-2, 3):
			var spread_dir := lead_dir.rotated(Vector3.UP, float(fi) * 0.16)
			shoot(origin + Vector3.UP * 0.4, spread_dir * 22.0, bot.ally, 16.0, "ffe078", true)
		fx.pulse(origin, "ffe078", 9.0)
		sound.play_3d("orbit", origin, -8.5, 0.78, 140.0)
		return
	if act=="boss_leap":
		# 0.58s Telegraphed Parabolic Jump Arc + Ground Impact Warning Ring (readable & dodgeable!)
		var to_p := Vector2(aim.x - bot.position.x, aim.z - bot.position.z)
		var leap_xz := bot.flat() + to_p.limit_length(minf(12.0, maxf(0.0, to_p.length() - 2.6)))
		var leap_safe := world.slide(bot.flat(), leap_xz - bot.flat(), bot.position.y + 0.5, 0.85)
		var land_y: float = world.footing(leap_safe, 0.85) if world.height(leap_safe) > Island.SEA else bot.position.y
		var end_p := Vector3(leap_safe.x, land_y, leap_safe.y)
		var ring := art.piece(fx, "ring", end_p + Vector3.UP * 0.22, Vector3(13.0, 0.16, 13.0), "ff4838", 3.4)
		ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		bot.set_meta("leaping", true)
		boss_hazards.append({"kind": "leap", "bot": bot, "start": bot.position, "end": end_p, "t": 0.58, "dur": 0.58, "ring": ring, "ally": bot.ally})
		sound.play_3d("leap", bot.position, -6.5, 0.62, 160.0)
		return
	if act=="boss_bolt_rain":
		# 0.60s Telegraphed Crimson Danger Circles before thunderbolts strike (respects solid roofs & LOS!)
		if not unobstructed(origin, aim): return
		var spots: Array[Vector3] = []
		var rings: Array[Node3D] = []
		for li in 3:
			var ang_l := float(li) * TAU / 3.0 + randf_range(-0.3, 0.3)
			var rad_l := 0.8 if li == 0 else randf_range(3.5, 6.2)
			var sp_xz := Vector2(aim.x, aim.z) + Vector2(cos(ang_l), sin(ang_l)) * rad_l
			var sp_y := maxf(world.height(sp_xz), world.deck_height(sp_xz, aim.y + 1.5))
			# Skip lightning strikes under solid ceilings / interiors / bridges!
			var ceil_s: float = world.deck_ceiling_y(sp_xz, sp_y + 0.5)
			if game.interiors and game.interiors.visible and game.interiors.has_method("ceiling_height"):
				ceil_s = minf(ceil_s, float(game.interiors.ceiling_height(sp_xz, sp_y + 0.5)))
			if ceil_s < INF: continue
			var sp3 := Vector3(sp_xz.x, sp_y + 0.18, sp_xz.y)
			spots.append(sp3)
			var rg := art.piece(fx, "ring", sp3, Vector3(7.2, 0.14, 7.2), "ff4448", 3.6)
			rg.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			rings.append(rg)
		if spots.is_empty(): return
		boss_hazards.append({"kind": "bolts", "bot": bot, "spots": spots, "rings": rings, "t": 0.60, "dur": 0.60, "ally": bot.ally})
		sound.play_3d("orb", aim, -8.0, 1.65, 160.0)
		return
	if act=="nova" or act=="bolt":
		if act == "bolt" and bot.has_meta("royale_name") and game.royale and game.royale.active:
			# Authentic BR ballistic rifle fire (replaces slow glowing RPG orbs!) + 3D gunfire + sound radar ping + Lv1-3 helmet threat!
			var muzzle := origin + Vector3.UP * 0.25
			var dist_b := muzzle.distance_to(aim)
			var b_dir := muzzle.direction_to(aim)
			var spread := clampf(0.028 + dist_b * 0.00055, 0.028, 0.085)
			var jitter := Vector3(randf_range(-spread, spread), randf_range(-spread * 0.65, spread * 0.65), randf_range(-spread, spread))
			var s_dir := (b_dir + jitter).normalized()
			var end_pt := muzzle + s_dir * minf(dist_b + 8.0, 95.0)
			fx.trace(muzzle, end_pt, "ffcf68", 0.055)
			fx.burst(muzzle, "ffbe58", 5, 0.45)
			sound.play_3d("cs_ak" if int(bot.kind) == 0 else "cs_m4", muzzle, -6.5, randf_range(0.95, 1.05), 140.0)
			game.royale.push_sound_ping(bot.flat(), "gun")
			var hit_p := clampf(0.56 - dist_b * 0.0045 - (0.14 if game.velocity.length() > 3.5 else 0.0), 0.14, 0.56)
			if not bot.ally and unobstructed(muzzle, aim) and randf() < hit_p:
				var inc2: Vector2 = bot.flat() - Vector2(game.pos)
				if randf() < 0.14:
					game.royale.hurt_player_headshot(28.0, inc2)
				else:
					game.hurt(16.0, inc2)
			return
		var count := 9 if act=="nova" else 1
		var bolt_aim := aim
		if act == "bolt" and not bot.ally and game.velocity.length() > 1.5:
			var lead_t := clampf(origin.distance_to(aim) / 18.0 * 0.55, 0.0, 0.62)
			bolt_aim += Vector3(game.velocity.x, 0.0, game.velocity.y) * lead_t
		for j in count:
			var dir := origin.direction_to(bolt_aim).rotated(Vector3.UP,TAU*j/count)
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

func _tick_boss_hazards(dt: float):
	if boss_hazards.is_empty(): return
	for i in range(boss_hazards.size() - 1, -1, -1):
		var hz: Dictionary = boss_hazards[i]
		hz.t = float(hz.t) - dt
		var prog := clampf(1.0 - float(hz.t) / maxf(0.05, float(hz.dur)), 0.0, 1.0)
		if String(hz.kind) == "leap":
			var bot: Foe = hz.bot if is_instance_valid(hz.bot) else null
			if bot and bot.hp > 0.0:
				var p3: Vector3 = (hz.start as Vector3).lerp(hz.end as Vector3, prog)
				p3.y += sin(prog * PI) * 7.2
				bot.position = p3
			var rg: Node3D = hz.ring
			if is_instance_valid(rg):
				rg.scale = Vector3(13.0 * (0.45 + 0.55 * prog), 0.16, 13.0 * (0.45 + 0.55 * prog))
			if float(hz.t) <= 0.0:
				if is_instance_valid(rg): rg.queue_free()
				var ep: Vector3 = hz.end
				if bot:
					bot.set_meta("leaping", false)
				if bot and bot.hp > 0.0:
					bot.position = ep
					fx.pulse(ep + Vector3.UP * 0.35, "ff8c38", 14.0, Vector3.UP)
					fx.burst_dir(ep + Vector3.UP * 0.4, Vector3.UP, "ffe078", 28, 1.7, 1.2)
					sound.play_3d("blast", ep, -6.5, 0.82, 160.0)
					if not bool(hz.ally) and ep.distance_to(game.focus()) < 7.2 and unobstructed(ep + Vector3.UP * 0.9, game.focus()):
						game.hurt(26.0, Vector2(ep.x, ep.z) - game.pos)
					if game.chemistry:
						game.chemistry.ignite(ep + Vector3(3.2, 0.1, 0.0), 3.6, false, false)
				boss_hazards.remove_at(i)
		elif String(hz.kind) == "bolts":
			var b_bot: Foe = hz.get("bot", null) as Foe if is_instance_valid(hz.get("bot", null)) else null
			if b_bot == null or b_bot.hp <= 0.0:
				for rg in hz.rings:
					if is_instance_valid(rg): (rg as Node3D).queue_free()
				boss_hazards.remove_at(i)
				continue
			for rg in hz.rings:
				if is_instance_valid(rg):
					var sc := 7.2 * (1.0 - prog * 0.25)
					(rg as Node3D).scale = Vector3(sc, 0.14, sc)
			if float(hz.t) <= 0.0:
				for rg in hz.rings:
					if is_instance_valid(rg): (rg as Node3D).queue_free()
				for sp3 in hz.spots:
					var p3: Vector3 = sp3
					fx.trace(p3 + Vector3.UP * 58.0, p3, "8ef8ff", 0.26)
					fx.pulse(p3, "64f4ff", 7.8, Vector3.UP)
					if not bool(hz.ally) and p3.distance_to(game.focus()) < 3.6 and unobstructed(p3 + Vector3.UP * 1.1, game.focus()):
						game.hurt(22.0, Vector2(p3.x, p3.z) - game.pos)
				if not (hz.spots as Array).is_empty():
					sound.play_3d("thunder", hz.spots[0], -7.0, 1.14, 180.0)
				boss_hazards.remove_at(i)

func trigger_parry() -> bool:
	if parry_cd > 0.0 or game.driving or game.boating or game.swimming or game.gliding or game.climbing: return false
	if not (hero.selected in [0, 2]): return false
	parry_window = 0.32
	parry_cd = 0.48
	hero.trigger_parry()
	fx.pulse(game.focus() + Vector3.UP * 0.1, "72f8ff", 2.8, Vector3(-sin(game.yaw), 0.0, -cos(game.yaw)))
	sound.play("blade", -14.0, 1.52)
	# Acquire soft lock-on to nearest frontal foe for crisp melee tracking!
	var fwd2 := Vector2(-sin(game.yaw), -cos(game.yaw))
	var best_d := 22.0
	for foe: Foe in foes:
		if not is_instance_valid(foe) or foe.hp <= 0.0 or not foe.visible: continue
		var d: float = game.pos.distance_to(foe.flat())
		if d < best_d and (d < 3.5 or game.pos.direction_to(foe.flat()).dot(fwd2) > 0.25):
			best_d = d; soft_lock = foe
	# Immediate proactive deflect in the crisp final 0.30s right before impact OR hostile bolt in front!
	var deflected := false
	for foe: Foe in foes.duplicate():
		if not is_instance_valid(foe) or foe.hp <= 0.0 or foe.ally: continue
		if foe.windup > 0.0 and foe.windup <= 0.30 and game.pos.distance_to(foe.flat()) < (6.8 if foe.kind == 2 else 4.6):
			_execute_perfect_parry(foe)
			deflected = true
			break
	if not deflected:
		var me: Vector3 = game.focus()
		for p in projectiles:
			if not p.friendly and is_instance_valid(p.node) and (p.node as Node3D).position.distance_to(me) < 4.5:
				p.friendly = true
				p.vel = -Vector3(p.vel) * 1.55
				p.color = "ffe278"
				parry_window = 0.0
				game.counter_ready = maxf(game.counter_ready, 2.0)
				game.bullet_time = maxf(game.bullet_time, 0.22)
				wind = minf(100.0, wind + 18.0)
				fx.pulse(me, "ffe278", 5.2)
				sound.play("gong", -7.0, 1.58)
				game.stunt_toast = "御风弹反 · 反射敌方光弹!"
				game.stunt_toast_time = 1.8
				game.stunt_toast_col = Color("ffe278")
				deflected = true
				break
	return true

func try_consume_parry(incoming: Vector2) -> bool:
	if parry_window <= 0.0 or game.driving or game.boating: return false
	parry_window = 0.0
	var attacker: Foe = null
	var has_dir := incoming.length_squared() > 0.01
	var inc_dir := incoming.normalized() if has_dir else Vector2.ZERO
	var best_d := 7.0
	for foe: Foe in foes:
		if not is_instance_valid(foe) or foe.hp <= 0.0 or foe.ally:
			continue
		var d: float = game.pos.distance_to(foe.flat())
		var max_melee_d := 6.8 if foe.kind == 2 else 4.8
		if d > max_melee_d or d >= best_d:
			continue
		# Only stun a foe that is actually threatening in melee along the incoming direction (never an idle bystander!)
		var aligned: bool = (not has_dir) or (d < 1.8) or (Vector2(game.pos).direction_to(foe.flat()).dot(inc_dir) > 0.35)
		var active_melee := foe.windup > 0.0 or foe.strike_anim > 0.05 or foe.cooldown > 0.35
		if aligned and active_melee:
			best_d = d; attacker = foe
	if attacker:
		_execute_perfect_parry(attacker)
	else:
		game.bullet_time = maxf(game.bullet_time, 0.28)
		game.counter_ready = maxf(game.counter_ready, 2.2)
		fx.pulse(game.focus(), "ffe278", 5.8, Vector3(-incoming.x, 0.1, -incoming.y).normalized() if incoming.length_squared() > 0.01 else Vector3.UP)
		sound.play("gong", -7.0, 1.52)
		game.stunt_toast = "极限弹反 · 化解来袭重击!"
		game.stunt_toast_time = 1.8
		game.stunt_toast_col = Color("ffe278")
	return true

func _execute_perfect_parry(foe: Foe):
	parry_window = 0.0
	foe.windup = 0.0
	foe.poise = maxf(0.0, foe.poise - (45.0 if foe.kind == 2 else 75.0))
	if foe.poise <= 0.0:
		foe.broken = maxf(foe.broken, 2.2)
		fx.poise_break(foe.center())
	foe.stagger = maxf(foe.stagger, 1.15 if foe.kind == 2 else 1.65)
	game.bullet_time = maxf(game.bullet_time, 0.28)
	game.counter_ready = maxf(game.counter_ready, 2.0)
	game.freeze = maxf(game.freeze, 0.082)
	game.shake = maxf(game.shake, 0.16)
	game.fov_punch = minf(game.fov_punch, -4.2)
	wind = minf(100.0, wind + 18.0)
	fx.pulse(foe.center(), "ffe278", 6.8)
	sound.play("parry_clang", -5.2, 1.02)
	sound.play("gong", -10.5, 1.52)
	sound.play_voice("vo_ow_parry", -4.5, 3.5)
	game.stunt_toast = "右键极限弹反 · 左键时空反击 ×2.2 就绪!"
	game.stunt_toast_time = 2.0
	game.stunt_toast_col = Color("ffe278")

func star_chain(first: Foe, origin: Vector3, power: float, color: String, max_links := 3):
	StrikeOps.star_chain(self, first, origin, power, color, max_links)

func strike(heavy_strike := false):
	StrikeOps.strike(self, heavy_strike)

func terrain_hit(a: Vector3, dir: Vector3, limit: float, stop_on_water := true, step := 0.24) -> float:
	if limit <= 0.001: return 0.0
	var d := minf(0.10, limit * 0.5)
	while true:
		var v := a + dir * d
		var p := Vector2(v.x, v.z)
		var floor_cut := maxf(world.height(p), Island.SEA) if stop_on_water else world.height(p)
		if v.y < floor_cut or world.blocked(p, v.y, .03) or world.tree_blocked(p, v.y, 0.04):
			return d
		if game and game.interiors and game.interiors.visible and game.interiors.camera_blocked(v):
			return d
		if not world.arena.visible:
			if world.ecology and world.ecology.visible and world.ecology.has_method("camera_blocked") and world.ecology.camera_blocked(v, 0.04):
				return d
			if world.story and world.story.visible:
				if world.story.camera_blocked(v, 0.04):
					return d
			if game and game.metropolis and game.metropolis.visible:
				if game.metropolis.slide_body(p, v.y, 0.04).distance_squared_to(p) > 0.0004:
					return d
			if game and game.shrines and game.shrines.visible:
				if game.shrines.slide_body(p, v.y, 0.04).distance_squared_to(p) > 0.0004:
					return d
		var dk: float = world.deck_height(p, v.y + 1.8)
		if dk > -1000.0 and v.y <= dk + 0.08 and v.y >= dk - 2.0:
			return d
		if d >= limit:
			break
		d = minf(limit, d + step)
	return limit

func unobstructed(a: Vector3, b: Vector3, step := 0.24) -> bool:
	## Pure physical geometry line-of-effect (solid terrain/walls only — smoke NEVER blocks player bullets, melee, grenades or boarding!)
	if world.arena.visible: return world.arena.sight_clear(a,b)
	var dist := a.distance_to(b)
	if dist <= 0.32: return true
	return terrain_hit(a, (b - a) / dist, dist, false, step) >= dist - .31

func has_ai_vision(a: Vector3, b: Vector3) -> bool:
	## AI visual sightline check: blocked by BOTH solid geometry AND active BR tactical smoke clouds!
	if game and game.royale and game.royale.active and game.royale.is_sight_blocked_by_smoke(a, b):
		return false
	var dist := a.distance_to(b)
	return unobstructed(a, b, clampf(dist * 0.045, 0.60, 1.35))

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

func _check_sky_boss_phase(foe: Foe):
	if foe.kind != 2 or foe.hp <= 0.0: return
	if game.duo.active or game.party.active: return
	var bname: String = String(foe.get_meta("outer_boss_name")) if foe.has_meta("outer_boss_name") else "垂星之主"
	var ph: int = int(foe.get_meta("boss_phase")) if foe.has_meta("boss_phase") else 1
	var ratio: float = foe.hp / maxf(1.0, foe.max_hp)
	var bpos := foe.position
	if ratio <= 0.66 and ph < 2:
		foe.set_meta("boss_phase", 2)
		if game.chemistry:
			for k in 3:
				var ang := float(k) * TAU / 3.0
				var rp := bpos + Vector3(cos(ang) * 6.0, 0.2, sin(ang) * 6.0)
				game.chemistry.ignite(rp, 4.2, false, false)
		fx.pulse(bpos + Vector3.UP * 1.2, "ff8832", 18.0)
		fx.burst_dir(bpos + Vector3.UP * 1.0, Vector3.UP, "ffe278", 32, 1.9, 1.3)
		sound.play("gong", -5.5, 0.84)
		game.shake = maxf(game.shake, 0.22)
		game.stunt_toast = "%s · 二阶段「苍穹热流」— 注意跃击红圈并乘热流坠击破防!" % bname
		game.stunt_toast_time = 3.2
		game.stunt_toast_col = Color("ff9e42")
	elif ratio <= 0.33 and ph < 3:
		foe.set_meta("boss_phase", 3)
		# Telegraphed Phase 3 lightning ring instead of unavoidable instant damage!
		bot_action(foe, "boss_bolt_rain")
		fx.pulse(foe.center(), "72f6ff", 22.0)
		sound.play("gong", -6.0, 1.15)
		game.shake = maxf(game.shake, 0.26)
		game.stunt_toast = "%s · 终阶段「雷暴超频」— 右键极限弹反终结领主!" % bname
		game.stunt_toast_time = 3.2
		game.stunt_toast_col = Color("72f6ff")

func damage(foe: Foe, power: float, color: String, bot_origin := Vector3.INF, source := -2, killer_tag := "", is_headshot := false, is_parry := false):
	if foe.hp<=0.: return
	var player_hit := not bot_origin.is_finite()
	var origin: Vector2 = game.pos if player_hit else Vector2(bot_origin.x,bot_origin.z)
	var slot_id := hero.selected if source == -2 else source
	var is_finisher := player_hit and slot_id in [0, 2] and combo == 2
	var poise_broken := false
	var br_shield_hit := false
	var br_shield_cracked := false
	var in_royale_d: bool = game.royale != null and game.royale.active
	if player_hit and not in_royale_d and game.progress.core_build == 2 and game.overdrive_timer > 0.0 and source != -9:
		power *= 1.18
	if game.duo.active:
		var slot := hero.selected if source==-2 else source
		var strength := (power/DAMAGE[1]-1.)/1.85 if slot==1 else float(combo==2)
		if not game.duo.hit(slot,strength,power): return
	else:
		var hp_power := power
		if in_royale_d and foe.has_meta("br_shield"):
			var sh_before := float(foe.get_meta("br_shield"))
			if sh_before > 0.0:
				br_shield_hit = true
				var sh_abs := minf(sh_before, power)
				var sh_after := maxf(0.0, sh_before - sh_abs)
				foe.set_meta("br_shield", sh_after)
				hp_power = maxf(0.0, power - sh_abs)
				br_shield_cracked = sh_after <= 0.0
		var poise_dmg := 0.
		if player_hit and not game.party.active:
			var mult := 1.45 if (is_finisher or slot_id == 2) else (1.35 if slot_id == 5 else 0.72)
			var t2_s: bool = game.royale.has_tier2(slot_id) if in_royale_d else game.progress.has_weapon_tier2(slot_id)
			if slot_id == 2 and t2_s: mult *= 1.35
			if slot_id == 4 and t2_s: mult *= 1.80
			poise_dmg = power * mult
		if hp_power > 0.0 or not br_shield_hit:
			poise_broken = foe.hit(hp_power,origin.direction_to(foe.flat()),poise_dmg)
			if foe.last_hit_actual > 0.0 and not br_shield_hit:
				power = foe.last_hit_actual
		else:
			foe.flash = 0.16
			foe.alert = true
			foe.kick += origin.direction_to(foe.flat()) * 2.2
		if br_shield_cracked:
			fx.burst(foe.center(), "5ef6ff", 24, 1.45)
			fx.pulse(foe.center(), "5ef6ff", 5.2)
			sound.play("br_shield_crack", -6.0, 1.0)
			if player_hit:
				game.freeze = maxf(game.freeze, 0.032)
				game.shake = maxf(game.shake, 0.095)
				game.fov_punch = minf(game.fov_punch, -2.4)
				game.royale.shield_crack_mark = 0.34
		elif br_shield_hit:
			fx.burst(foe.center(), "6cf8ff", 10, 0.85)
			if player_hit:
				sound.play("cs_kevlar_hit", -9.5, 1.18)
		if player_hit and foe.last_shield_shattered:
			fx.poise_break(foe.center())
			fx.burst(foe.center() + Vector3.UP * 0.25, "5ef6ff", 28, 1.55)
			sound.play("blade_crit", -6.0, 1.04)
			sound.play("break", -8.0, 0.92)
			game.freeze = maxf(game.freeze, 0.082)
			game.shake = maxf(game.shake, 0.15)
			game.fov_punch = minf(game.fov_punch, -3.8)
			game.stunt_toast = "破盾击碎 · 霜盾重卫防护瓦解!"
			game.stunt_toast_time = 1.8
			game.stunt_toast_col = Color("ffe278")
		elif player_hit and foe.last_shield_blocked:
			fx.burst(foe.center() + Vector3.UP * 0.25, "8ceeff", 12, 0.95)
			sound.play("parry_clang", -9.5, 1.38)
	var src_pos: Vector3 = game.focus() if player_hit else bot_origin
	var hit_pos3: Vector3 = foe.head_pos() if is_headshot else foe.center()
	var hit_dir3: Vector3 = (hit_pos3 - src_pos).normalized()
	fx.hit_impact(hit_pos3, hit_dir3, color, power, slot_id, is_finisher or poise_broken or is_headshot or is_parry, player_hit)
	if is_headshot and player_hit:
		headshot_mark = 0.28
		game.fov_punch = minf(game.fov_punch, -2.8)
		fx.burst(foe.head_pos(), "ff5242", 14, 1.15)
		fx.pulse(foe.head_pos(), "ffe278", 3.4)
		if in_royale_d:
			sound.play("cs_dink_helmet" if br_shield_hit else "cs_hs_flesh", -6.5, 1.04)
		else:
			sound.play("orb", -8., 1.85)
	if poise_broken and player_hit:
		fx.poise_break(foe.center())
		sound.play("poise", -7.5)
		sound.play("blade_crit", -7.2, 0.92)
		game.freeze = maxf(game.freeze, .078)
		game.shake = maxf(game.shake, .16)
		game.fov_punch = minf(game.fov_punch, -4.0)
		if not world.arena.visible and not game.party.active and not (game.royale and game.royale.active):
			game.award_credits(35, "破韧爆发  ·  伤害 ×1.55")
		else:
			game.notify("破韧爆发  ·  伤害 ×1.55!", 1.6)
	if player_hit:
		if game.royale and game.royale.active: game.royale.damage_dealt += power
		if tempest<=0.: wind = minf(100.,wind+minf(16.,power*.22))
		var num_pre := "破甲 " if br_shield_cracked else ("爆头 " if is_headshot else ("弹反 " if is_parry else ""))
		var num_col := "5ef6ff" if br_shield_hit else color
		fx.number(hit_pos3+Vector3.UP*.58,roundi(power),num_col,is_finisher or poise_broken or is_headshot or is_parry or br_shield_cracked or power>=50.,num_pre)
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
		if is_finisher: game.fov_punch = minf(game.fov_punch, -2.4)
		elif slot_id in [0, 2]: game.fov_punch = minf(game.fov_punch, -1.1)
		if not game.duo.active and slot_id in [0,2,5] and power>=35.:
			game.freeze = maxf(game.freeze, .064 if is_finisher else .036)
			if is_finisher:
				sound.play("blade_crit", -8.0, 1.04)
		var hit_pitches: Array[float] = [1.18, 1.34, 0.74, 1.08, 0.86, 1.42, 1.28, 1.50]
		var hit_pitch: float = 0.82 if is_finisher else (hit_pitches[clampi(slot_id, 0, 7)] * randf_range(0.95, 1.06))
		sound.play("hit", -10.5 if is_finisher else -12., hit_pitch)
		if OS.has_feature("mobile"):
			const _AimAssistEnc = preload("res://platform/input/mobile_aim_assist.gd")
			_AimAssistEnc.haptic("crit" if (is_finisher or poise_broken or is_headshot or is_parry or br_shield_cracked) else "hit")
		if not is_parry and not world.arena.visible and not foe.ally and foe.site >= 0:
			var f_xz := foe.flat()
			for mate: Foe in foes:
				if is_instance_valid(mate) and mate != foe and mate.hp > 0. and not mate.alert and mate.flat().distance_to(f_xz) < 16.0:
					mate.alert = true
					mate.sleeping = false
		# Resonance Core Build 0 (霜雷连锁) & Build 1 (破甲虹吸): disabled in fair Battle Royale & Duo matches!
		if not in_royale_d and not game.duo.active and game.progress.core_build == 0 and source != -9 and (is_headshot or is_finisher or is_parry):
			var c_hits := 0
			var c_src := foe.center()
			for other in foes.duplicate():
				if other == foe or other.hp <= 0.0 or c_hits >= 2: continue
				if c_src.distance_to(other.center()) <= 16.0 and unobstructed(c_src, other.center()):
					c_hits += 1
					fx.trace(c_src, other.center(), "64f4ff", 0.095)
					fx.pulse(other.center(), "64f4ff", 2.8)
					damage(other, power * 0.55, "64f4ff", Vector3.INF, -9)
			if c_hits > 0:
				game.core_proc_flash = 1.25
				sound.play_3d("orb", c_src, -7., 1.65, 110.0)
		elif not in_royale_d and not game.duo.active and game.progress.core_build == 1 and source != -9 and (is_parry or poise_broken):
			game.core_proc_flash = 1.25
			game.hp = minf(game.max_hp(), game.hp + 22.0)
			game.stamina = minf(100.0, game.stamina + 35.0)
			game.dodge_cooldown = 0.0
			fx.pulse(game.hero.position + Vector3.UP * 1.1, "5ef2a8", 3.6)
	if game.duo.active or foe.hp>0.:
		if foe.hp > 0.0 and foe.kind == 2:
			_check_sky_boss_phase(foe)
		return
	if player_hit:
		game.freeze = .048
		game.shake = .11
		var ko_heal := 22.0 if (not in_royale_d and not game.duo.active and game.progress.core_build == 1) else (0.0 if in_royale_d else 8.0)
		if ko_heal > 0.0:
			game.hp = minf(game.max_hp(),game.hp+ko_heal)
		if not in_royale_d and not game.duo.active and game.progress.core_build == 1:
			game.core_proc_flash = 1.25
			game.stamina = minf(100.0, game.stamina + 35.0)
			game.dodge_cooldown = 0.0
			fx.pulse(game.hero.position + Vector3.UP * 1.1, "5ef2a8", 3.4)
		if not world.arena.visible and not game.party.active and not (game.royale and game.royale.active):
			if foe.has_meta("sparring_host"):
				var host_name: String = String(foe.get_meta("sparring_host"))
				game.award_credits(80, "切磋胜利 · %s 嘉奖" % host_name, true, Color("ffe278"))
				fx.pulse(hero.position + Vector3.UP * 0.9, "ffe278", 7.8)
				sound.play("upgrade", -8.5, 1.18)
				if world.story:
					var celebrated := false
					for sn in world.story.story_npcs:
						if String(sn.title) == host_name:
							sn.greet_t = 2.0
							world.story.say(host_name, "切磋完胜", "ffe278", "漂亮！刚才那套连招干脆利落，这 80 风币奖励拿好！", 4.6, Vector3(sn.pos))
							celebrated = true
							break
					if not celebrated:
						game.notify("%s 拍手叫好：身手真帅！(+80 风币)" % host_name, 3.6)
			else:
				game.award_credits(25 if foe.kind < 2 else 160, "", false)
	sound.play_3d("break", foe.center(), -5., 1.0, 155.0)
	fx.ko_shatter(foe.center(),color)
	if foe.ally:
		allies.erase(foe)
		if world.arena.visible and world.arena.match_id == Arena.Match.TEAM:
			game.stunt_toast = "友军机甲阵亡 · 剩余友军 %d 台" % allies.size()
			game.stunt_toast_time = 2.0
			game.stunt_toast_col = Color("ff9e78")
	else:
		if marked==foe: marked = null
		defeated += 1
		foes.erase(foe)
		if game.royale and game.royale.active:
			game.royale.on_foe_eliminated(foe, killer_tag)
		elif game.events:
			game.events.on_foe_eliminated(foe)
		if game.wanted:
			game.wanted.on_police_defeated(foe)
	if not world.arena.visible and not game.party.active and not (game.royale and game.royale.active) and foe.kind < 2 and not foe.ally:
		var rag_dir := Vector3(hit_dir3.x, 0.25, hit_dir3.z).normalized() * (11.5 if power >= 60.0 else 7.5)
		foe.trigger_ragdoll(rag_dir)
		ragdolls.append(foe)
	else:
		foe.queue_free()
	if foe.site>=0 and remaining(foe.site)==0:
		if not world.arena.visible and not game.party.active and not game.duo.active:
			game.bullet_time = maxf(game.bullet_time, 0.40)
			fx.pulse(world.point(Island.SITES[foe.site], 1.2), "6ef8ff", 14.0)
			sound.play("gong", -10., 1.22)
			game.award_credits(50, "风塔守卫清场 · 共鸣就绪", true, Color("6ef8ff"))
		game.notify("守卫已清除  ·  靠近光环按 E 点亮风塔")

func plunge_impact(at: Vector3, drop_m: float):
	ProjectileOps.plunge_impact(self, at, drop_m)

func shoot(at: Vector3, velocity: Vector3, friendly: bool, power: float, col: String, bot := false, pierce := false, is_fire := false, is_volt := false, is_bomb := false):
	ProjectileOps.shoot(self, at, velocity, friendly, power, col, bot, pierce, is_fire, is_volt, is_bomb)

func update_shots(dt: float):
	ProjectileOps.update_shots(self, dt)
