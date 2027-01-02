extends RefCounted

const Arena = preload("res://arena.gd")
const Avatar = preload("res://avatar.gd")
const Trial = preload("res://games/arena_coop/resonance.gd")
const SPEED = 7.6
var seal := 1
var escape := Vector2.INF
var aiming := false

func safe_point(trial: Trial, here: Vector2, goal: Vector2) -> Vector2:
	var best := here
	var score := INF
	for ring_off: float in [0.55, 1.65]:
		for index in 16:
			var point := here+Vector2.from_angle(index*TAU/16.)*(Trial.BLAST_RADIUS+ring_off)
			var r_c := point.distance_to(Arena.CENTER)
			if r_c < 2.4 or r_c > Arena.RADIUS - 1.0 or not trial.game.arena.line_clear(here,point): continue
			var safe := true
			for target in trial.targets:
				if point.distance_to(target)<Trial.BLAST_RADIUS+.25: safe = false
			if not safe: continue
			var cost := point.distance_to(goal)+absf(r_c-8.)*.12
			if cost<score:
				score = cost
				best = point
		if score < INF:
			break
	return best

func _open_los_spot(trial: Trial, here: Vector2) -> Vector2:
	var boss_c := trial.boss.center()
	var best := here
	var best_d := INF
	for k in 12:
		var cand := Arena.CENTER + Vector2.from_angle(float(k) * TAU / 12.0) * 8.2
		if trial.in_blast(cand): continue
		var c3 := Vector3(cand.x, Arena.FLOOR + 1.2, cand.y)
		if trial.game.duel.unobstructed(c3, boss_c):
			var d := here.distance_to(cand)
			if d < best_d:
				best_d = d
				best = cand
	return best

func tick(dt: float, trial: Trial, mate: Avatar):
	var game := trial.game
	var here := Vector2(mate.position.x,mate.position.z)
	if not trial.open:
		var player: Vector2 = game.pos
		var p_mask := trial.pad_for(game.hero.position)
		if p_mask == (1 << seal):
			seal = 1 - seal
		elif p_mask == 0 and player.distance_to(trial.pad_at(seal))+.9<player.distance_to(trial.pad_at(1-seal)):
			seal = 1-seal
	var goal := trial.pad_at(seal)
	if trial.open and not game.duel.unobstructed(mate.position + Vector3.UP * 1.2, trial.boss.center()):
		goal = _open_los_spot(trial, here)
	if trial.targets.is_empty():
		escape = Vector2.INF
	elif game.duel.ward_remaining(mate.position)>trial.countdown:
		escape = here
	elif not escape.is_finite() and trial.countdown<=.94:
		escape = safe_point(trial,here,goal) if trial.in_blast(here) else here
	if escape.is_finite(): goal = escape
	var waypoint: Vector2 = game.arena.route(here,goal)
	var closest := Geometry2D.get_closest_point_to_segment(Arena.CENTER,here,waypoint)
	if closest.distance_to(Arena.CENTER)<2.1:
		var side := here.direction_to(waypoint).orthogonal()
		if side.dot(here-Arena.CENTER)<0.: side = -side
		waypoint = Arena.CENTER+side*2.9
	var step := (waypoint-here).limit_length(SPEED*dt)
	var next: Vector2 = game.world.slide(here,step,Arena.FLOOR+.35,game.BODY_RADIUS)
	mate.position = game.world.point(next)
	mate.motion = (next-here)/dt
	var facing := Arena.CENTER-next if trial.open or mate.motion.is_zero_approx() else mate.motion
	var yaw := atan2(-facing.x,-facing.y)
	mate.rotation.y = lerp_angle(mate.rotation.y,yaw,1.-exp(-dt*12.))
	mate.aim_pitch = atan2(trial.boss.center().y-mate.position.y-1.2,next.distance_to(Arena.CENTER))
	var los_clear: bool = (not trial.open) or game.duel.unobstructed(mate.position + Vector3.UP * 1.2, trial.boss.center())
	aiming = trial.open and los_clear and absf(angle_difference(mate.rotation.y,yaw))<.24
