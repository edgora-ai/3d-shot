extends Node3D

const Arena = preload("res://arena.gd")
const Avatar = preload("res://avatar.gd")
const Foe = preload("res://games/skywake/sentinel.gd")
const Art = preload("res://platform/render/art.gd")
const SEALS = [[Vector2(-3.4,5.),Vector2(3.4,5.)],[Vector2(-11.,0.),Vector2(11.,0.)],[Vector2(-3.6,-8.),Vector2(3.6,-8.)]]
const COLORS = ["65ffec","ffda74"]
const LABELS = ["风印","星印"]
const RADIUS = 2.15
const BLAST_RADIUS = 3.25
const HOLD = 1.
const LIMIT = 120.
const SEGMENT = 480.
const HEALTH = 120.
const WARNING = 1.45
var game: Node
var art := Art.new()
var boss: Foe
var barrier: Node3D
var pads: Array[Node3D] = []
var blasts: Array[Node3D] = []
var stage := 0
var difficulty := 1
var open := false
var fill := 0.
var occupied := 0
var countdown := 4.2
var targets := PackedVector2Array()
var deflection := 0.
var _tether_acc := 0.
var _charge_chime_acc := 0.
var _orb_cd := 2.8
var _orbit_a := 0.0

func setup(owner_game: Node):
	game = owner_game
	if game.duo.bot: difficulty = game.arena.difficulty
	countdown = storm_interval()
	game.duel.spawn(-3,2,Arena.CENTER)
	boss = game.duel.foes[0]
	boss.max_hp = SEGMENT*SEALS.size()
	boss.hp = boss.max_hp
	boss.rotation.y = PI
	barrier = art.node(self,boss.center())
	for index in 3:
		art.piece(barrier,"ring",Vector3.ZERO,Vector3(6.4,.97,6.4),"98caff",1.15,Vector3(.52,index*TAU/3.,0))
	art.fuse(barrier)
	for index in 2:
		var pad := art.node(self)
		var color: String = COLORS[index]
		art.piece(pad,"ring",Vector3.ZERO,Vector3(RADIUS*2.,1.72,RADIUS*2.),color,1.26)
		for mark in 8:
			var ray := Vector3.FORWARD.rotated(Vector3.UP,mark*TAU/8.)
			art.piece(pad,"gem",ray*1.95+Vector3.UP*.24,Vector3(.157,.49,.157),color,1.26)
		art.fuse(pad)
		pads.append(pad)
		var blast := art.node(self)
		art.piece(blast,"ring",Vector3.ZERO,Vector3(BLAST_RADIUS*2.,1.52,BLAST_RADIUS*2.),"ff3224",1.66)
		art.piece(blast,"ring",Vector3.UP*.035,Vector3.ONE,"ffa33b",1.3)
		blasts.append(blast)
	show_state(0.)

func pad_at(index: int) -> Vector2:
	return Arena.CENTER+SEALS[stage][index]

func pad_for(at: Vector3) -> int:
	if absf(at.y-Arena.FLOOR)>.54: return 0
	for index in 2:
		if Vector2(at.x,at.z).distance_to(pad_at(index))<=RADIUS: return 1<<index
	return 0

func destination() -> Vector2:
	if open: return Arena.CENTER
	var here := pad_for(game.hero.position)
	if here!=0: return Vector2.INF
	if game.duo.bot: return pad_at(1-game.duo.bot.seal)
	if occupied==1: return pad_at(1)
	if occupied==2: return pad_at(0)
	return pad_at(0 if game.pos.x<Arena.CENTER.x else 1)

func register_hit(amount: float):
	if not open: return
	var floor_hp := (SEALS.size()-1-stage)*SEGMENT
	boss.hp = maxf(floor_hp,boss.hp-amount)
	if boss.hp<=floor_hp and floor_hp>0.:
		stage += 1
		open = false
		fill = 0.
		occupied = 0

func storm_interval() -> float:
	var period := 4.2-.51*stage
	return WARNING+(period-WARNING)/Arena.TEMPOS[difficulty]

func advance(dt: float, partner: Vector3, safe: bool):
	if boss.hp<=0.: return
	game.arena.elapsed += dt
	if not open:
		occupied = pad_for(game.hero.position) | pad_for(partner)
		fill = minf(1.,fill+dt/HOLD) if occupied==3 else 0.
		if fill>=1.: open = true
	countdown -= dt
	if countdown<=WARNING and targets.is_empty():
		targets = PackedVector2Array([game.pos,Vector2(partner.x,partner.z)])
	# Active Boss motion & pressure: orbits center while shielded, stalks & fires telegraphed plasma fans when exposed!
	if is_instance_valid(boss):
		_orbit_a += dt * (0.95 if open else 0.55)
		var b_rad := 4.4 if open else 2.6
		var goal_xz := Arena.CENTER + Vector2(cos(_orbit_a), sin(_orbit_a)) * b_rad
		var cur_xz := Vector2(boss.position.x, boss.position.z)
		var next_xz := cur_xz.lerp(goal_xz, 1.0 - exp(-dt * 2.8))
		boss.position = Vector3(next_xz.x, Arena.FLOOR, next_xz.y)
		if is_instance_valid(barrier):
			barrier.position = boss.center()
		if open:
			_orb_cd -= dt
			if _orb_cd <= 0.0:
				_orb_cd = maxf(2.0, 3.4 - float(stage) * 0.45)
				var b_orig := boss.center()
				var aim_dir := b_orig.direction_to(game.focus())
				for k_ang in [-0.22, 0.0, 0.22]:
					game.duel.shoot(b_orig, aim_dir.rotated(Vector3.UP, float(k_ang)) * 14.5, false, 12.0, "ff8c42", true)
				game.sound.play("buzz", -14.0, 0.88)
	if countdown<=0.:
		var hits := 0
		if exposed_to_blast(game.hero.position) and game.invulnerable<=0.:
			hits += 1
			game.shake = .17
			game.red_edge = .52
		if exposed_to_blast(partner) and not safe: hits += 1
		game.hp = maxf(0.,game.hp-hits*16.)
		countdown = storm_interval()
		targets.clear()

func exposed_to_blast(at: Vector3) -> bool:
	return game.duel.ward_remaining(at)<=0. and in_blast(Vector2(at.x,at.z))

func in_blast(at: Vector2) -> bool:
	for target in targets:
		if at.distance_to(target)<BLAST_RADIUS: return true
	return false

func show_state(dt: float):
	deflection = maxf(0.,deflection-dt)
	if open and barrier.visible:
		game.fx.pulse(boss.center(),"87ffe4",9.)
		game.sound.play("gong",-10.)
		game.stunt_toast = "双印共鸣 · 屏障击碎! 全力输出垂星之主!"
		game.stunt_toast_time = 2.4; game.stunt_toast_col = Color("65ffec")
	elif not open and not barrier.visible:
		game.fx.pulse(boss.center(),"98caff",7.)
		game.sound.play("bell",-12.,.77)
		game.stunt_toast = "第 %d / 3 阶段 · 屏障重聚，前往新双印!" % (stage + 1)
		game.stunt_toast_time = 2.4; game.stunt_toast_col = Color("ffda74")
	barrier.visible = not open
	barrier.rotation.y += dt*.94
	if not open and dt > 0.0 and fill > 0.02:
		_tether_acc += dt
		_charge_chime_acc += dt
		if _tether_acc >= 0.09:
			_tether_acc = 0.0
			for idx_t in 2:
				if occupied & (1 << idx_t):
					game.fx.trace(pads[idx_t].position + Vector3.UP * 0.45, boss.center(), COLORS[idx_t], 0.065)
		if _charge_chime_acc >= 0.28:
			_charge_chime_acc = 0.0
			game.sound.play("orb", -15.5, 1.0 + fill * 0.68)
	else:
		_tether_acc = 0.0
		_charge_chime_acc = 0.0
	if dt>0.:
		var partner: Vector3 = game.duo.partner.position
		var other := Vector2(partner.x,partner.z)
		var facing: Vector2 = (game.pos+other)*.5-Arena.CENTER
		if facing.length_squared()<.25:
			facing = (game.pos if game.duo.leads() else other)-Arena.CENTER
		if not facing.is_zero_approx():
			boss.rotation.y = lerp_angle(boss.rotation.y,atan2(-facing.x,-facing.y),1.-exp(-dt*4.))
	boss.clock += dt
	boss.flash = maxf(0.,boss.flash-dt)
	boss.windup = 0. if targets.is_empty() else .74*(1.-countdown/WARNING)
	if dt>0.: boss.animate_shell(dt, 3.4 if open else 1.8)
	boss.warning.visible = false
	for index in 2:
		var pad := pads[index]
		pad.visible = not open
		pad.position = game.world.point(pad_at(index),.12)
		pad.rotation.y += dt*(2. if occupied & (1<<index) else .42)
		var blast := blasts[index]
		if blast.visible and targets.is_empty() and dt>0.:
			game.fx.burst(blast.position,"ff582d",19,1.5)
			game.fx.pulse(blast.position,"ff492e",BLAST_RADIUS*2.)
			if index==0: game.sound.play("break",-11.)
		blast.visible = not targets.is_empty()
		if blast.visible:
			blast.position = game.world.point(targets[index],.165)
			var span := maxf(.03,countdown/WARNING)*BLAST_RADIUS*2.
			blast.get_child(1).scale = Vector3(span,1.41,span)
