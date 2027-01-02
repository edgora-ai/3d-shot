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
	for index in 16:
		var point := here+Vector2.from_angle(index*TAU/16.)*(Trial.BLAST_RADIUS+.55)
		if point.distance_to(Arena.CENTER)<2.4 or not trial.game.arena.line_clear(here,point): continue
		var safe := true
		for target in trial.targets:
			if point.distance_to(target)<Trial.BLAST_RADIUS+.25: safe = false
		if not safe: continue
		var cost := point.distance_to(goal)+absf(point.distance_to(Arena.CENTER)-8.)*.12
		if cost<score:
			score = cost
			best = point
	return best

func tick(dt: float, trial: Trial, mate: Avatar):
	var game := trial.game
	var here := Vector2(mate.position.x,mate.position.z)
	if not trial.open:
		var player: Vector2 = game.pos
		if player.distance_to(trial.pad_at(seal))+.9<player.distance_to(trial.pad_at(1-seal)):
			seal = 1-seal
	var goal := trial.pad_at(seal)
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
	aiming = trial.open and absf(angle_difference(mate.rotation.y,yaw))<.24
