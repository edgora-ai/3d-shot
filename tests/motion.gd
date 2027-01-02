extends "res://tests/session.gd"

const Terrain = preload("res://games/skywake/terrain.gd")
const R = Game.BODY_RADIUS

func _initialize():
	test_motion.call_deferred()

func find_rock(low: float, high: float) -> Terrain.Obstacle:
	var seen := {}
	for cell in g.world.obstacles.values():
		for rock: Terrain.Obstacle in cell:
			if rock.rise<low or rock.rise>high or seen.has(rock): continue
			seen[rock] = rock
			if g.world.slope(rock.at).y<.995 or g.world.height(rock.at)<Island.SEA+5.: continue
			var clear := true
			for near in g.world.obstacles.get(Vector2i((rock.at/32.).floor()),[]):
				if near!=rock and near.at.distance_to(rock.at)<9.+near.half_size.length(): clear = false
			for foe in g.duel.foes:
				if foe.flat().distance_to(rock.at)<48.: clear = false
			if clear: return rock
	return null

func drop_and_walk(rock: Terrain.Obstacle, angle: float, offset: float):
	var dir := Vector2.UP.rotated(-angle)
	var p := rock.at+dir*offset
	g.relocate(p)
	g.altitude = rock.top+4.
	g.vertical = -3.
	g.grounded = false
	g.yaw = angle
	var highest_landing := 0.
	for frame in 48:
		await physics_frame
		highest_landing = maxf(highest_landing,g.hero.settle)
	var from_center := maxf(0.,offset-R)/rock.half_size.x
	var expected := rock.top-rock.rise*(1.-sqrt(1.-from_center*from_center))
	check(g.grounded and highest_landing>.35 and absf(g.altitude-expected)<.004,"land on %.2fm boulder at %.0f° (offset %.2fm)" % [rock.rise,rad_to_deg(angle),offset])
	key(KEY_W)
	var clearance := INF
	for frame in 65:
		await physics_frame
		clearance = minf(clearance,g.altitude-g.world.footing(g.pos,R))
	key(KEY_W,false)
	await step(21)
	check(clearance>-.002 and g.grounded and (g.pos-p).dot(dir)>6.4 and absf(g.altitude-g.world.height(g.pos))<.002,"walk off without clipping, jumping or teleporting")

func wall_test(p: Vector2, label: String):
	g.relocate(p)
	key(KEY_SHIFT)
	key(KEY_W)
	await step(60)
	var contact := g.pos
	var stamina := g.stamina
	var phase := g.hero.phase
	await step(20)
	key(KEY_W,false)
	key(KEY_SHIFT,false)
	check(contact.distance_to(p)>.6 and contact==g.pos and absf(g.altitude-g.world.height(g.pos))<.01,label+" blocks forward motion without lifting the player")
	check(g.hero.motion.is_zero_approx() and g.hero.pace<.01 and g.hero.phase==phase and g.stamina>=stamina,label+" stops the gait and stamina drain")
	key(KEY_D)
	await step(19)
	key(KEY_D,false)
	check(g.pos.x>contact.x+1.,label+" allows moving sideways")

func stride_test(sprint: bool):
	g.relocate(Island.START)
	g.yaw = PI
	key(KEY_SHIFT,sprint)
	key(KEY_W)
	await step(28)
	var last := [Vector3.INF,Vector3.INF]
	var slip := 0.
	var samples := 0
	var max_lift := 0.
	for frame in 64:
		await physics_frame
		for i in 2:
			var ankle := g.hero.feet[i].global_position
			var flat := Vector2(ankle.x,ankle.z)
			max_lift = maxf(max_lift,ankle.y-g.world.height(flat)-g.hero.SOLE)
			if g.hero.anchors[i].is_finite():
				if last[i].is_finite():
					slip = maxf(slip,ankle.distance_to(last[i]))
					samples += 1
				last[i] = ankle
			else: last[i] = Vector3.INF
	key(KEY_W,false)
	key(KEY_SHIFT,false)
	print("GAIT sprint=",sprint," samples=",samples," maximum stance slip=",snappedf(slip,.001),"m lift=",snappedf(max_lift,.001),"m")
	check(samples>=10 and slip<.045 and max_lift>.15,"foot stays planted through stance, sprint="+str(sprint))
	await step(38)
	check(g.hero.pace<.02 and g.hero.anchors[0]==Vector2.INF and g.hero.anchors[1]==Vector2.INF,"blend out to idle")

func glide_return():
	g.relocate(Island.START)
	key(KEY_SPACE)
	await step(46)
	check(g.gliding and g.hero.wingspan>.9,"start match mid-glide")
	check(g.fx.wake.get_surface_count()==2 and g.fx.wing_path.size()==2*g.fx.WAKE_SAMPLES,"glide ribbons use a bounded pair of wing-tip paths")
	tap(KEY_K)
	check(g.fx.wing_path.is_empty() and g.fx.wake.get_surface_count()==0,"reduced motion removes both ribbons immediately")
	await step(3)
	check(g.fx.wing_path.is_empty(),"reduced motion does not keep building hidden ribbons")
	tap(KEY_K)
	await step(3)
	check(g.fx.wake.get_surface_count()==2 and g.fx.wing_path.size()==6,"resuming the effect samples only new wing positions")
	var height := g.altitude
	var stamina := g.stamina
	tap(KEY_G)
	check(g.fx.wing_path.is_empty() and g.fx.wake.get_surface_count()==0,"entering a match clears the flight path before rendering")
	await step(12)
	check(g.arena.visible and not g.gliding and not g.hero.wings[0].visible,"no wings on the arena floor")
	tap(KEY_TAB)
	check(g.gliding and g.altitude==height and g.stamina==stamina and g.hero.wingspan>.9 and g.hero.wings[0].visible,"return in flight with wings already open")
	await step(5)
	check(g.gliding and g.vertical>=-1.85 and g.altitude>height-.17,"holding space through a match maintains glide")
	tap(KEY_J)
	key(KEY_SPACE,false)
	await step(6)
	tap(KEY_TAB)
	await step(4)
	check(not g.gliding and g.vertical< -2.,"releasing space in a match does not leave glide stuck on")

func response_test():
	g.relocate(Island.START)
	key(KEY_W)
	key(KEY_SPACE)
	await step(6)
	key(KEY_SPACE,false)
	key(KEY_W,false)
	check(-g.velocity.y>5.3 and g.pos.distance_to(Island.START)>.3 and is_equal_approx(g.vertical,7.03),"starting to run and jump together keeps horizontal drive without changing jump height")
	key(KEY_S)
	await step(9)
	key(KEY_S,false)
	check(g.velocity.y>0. and not g.grounded,"an airborne reversal can correct a jump before landing")
	g.relocate(Island.START)
	key(KEY_SHIFT)
	key(KEY_W)
	await step(16)
	var sprint := -g.velocity.y
	var turn_at := g.pos
	key(KEY_W,false)
	key(KEY_S)
	await step(6)
	var overshoot := turn_at.y-g.pos.y
	check(g.velocity.y>0. and overshoot<.56,"reverse a sprint in six ticks without sliding half a stride")
	await step(28)
	check(sprint>11.7 and g.velocity.y>11.7,"start both reversal and release at full sprint speed")
	var stop_at := g.pos
	key(KEY_S,false)
	key(KEY_SHIFT,false)
	await step(8)
	var coast := stop_at.distance_to(g.pos)
	check(g.velocity.is_zero_approx() and coast<.65,"release a full sprint and stop within 65 cm")
	g.relocate(Island.START)
	g.altitude += .72
	g.grounded = false
	g.vertical = -8.
	key(KEY_SPACE)
	await step(7)
	check(g.vertical>7. and not g.gliding and g.jump_buffer==0.,"holding a fresh jump just before landing rebounds instead of deploying wings")
	g.relocate(Island.START)
	g.grounded = false
	g.altitude += 6.
	g.vertical = -1.84
	g.velocity = Vector2.UP*14.68
	key(KEY_D)
	var slowest := INF
	for tick in 18:
		await physics_frame
		slowest = minf(slowest,g.velocity.length())
	print("RESPONSE reverse_m=",overshoot," coast_m=",coast," turn_min_speed=",slowest," heading=",g.velocity.normalized())
	check(g.gliding and slowest>14.5 and g.velocity.normalized().dot(Vector2.RIGHT)>.99,"bank through a right angle in 0.3 seconds without stalling")
	key(KEY_D,false)
	key(KEY_SPACE,false)
	g.relocate(Island.START)

func input_test():
	g.relocate(Island.START)
	key(KEY_W)
	key(KEY_SHIFT)
	tap(KEY_ESCAPE)
	key(KEY_SHIFT,false)
	tap(KEY_ESCAPE)
	check(g.wish()==Vector2.UP and not g.keys.has(KEY_SHIFT),"resume held movement but respect releases during pause")
	tap(KEY_M)
	key(KEY_W,false)
	tap(KEY_M)
	check(g.wish()==Vector2.ZERO,"release movement while reading map")
	g.invulnerable = 2.
	key(KEY_SHIFT)
	key(KEY_D)
	tap(KEY_Q)
	check(g.invulnerable==2. and g.dash_dir==Vector2.RIGHT,"dash preserves longer protection")
	await step(6)
	check(g.stamina==100.-Game.DASH_COST,"sprinting during dash does not charge twice")
	key(KEY_SHIFT,false)
	key(KEY_D,false)
	tap(KEY_Q)
	check(g.queued_dash==Vector2.ZERO,"early dash input does not queue")
	await step(24)
	key(KEY_A)
	tap(KEY_Q)
	key(KEY_A,false)
	check(g.dodge==0. and g.queued_dash==Vector2.LEFT,"late input buffers direction without starting early")
	await step(7)
	check(g.dodge>0. and g.dash_dir==Vector2.LEFT and g.queued_dash==Vector2.ZERO,"buffered dash fires once in the requested direction")
	await step(28)
	tap(KEY_Q)
	check(g.queued_dash!=Vector2.ZERO,"second cooldown accepts a new input")
	tap(KEY_ESCAPE)
	tap(KEY_ESCAPE)
	await step(9)
	check(g.dodge==0. and g.queued_dash==Vector2.ZERO,"pause cancels pending dash")
	g.stamina = Game.DASH_COST-1.
	tap(KEY_Q)
	check(g.dodge==0. and g.stamina==Game.DASH_COST-1.,"insufficient stamina rejects dash without spending")

func test_motion():
	AudioServer.set_bus_mute(0,true)
	g = Scene.instantiate()
	g.headless_test = true
	g.progress.path = "user://motion-%d-%d.cfg" % [OS.get_process_id(),Time.get_ticks_usec()]
	root.add_child(g)
	current_scene = g
	await step(3)
	tap(KEY_ENTER)
	await response_test()
	await input_test()
	var large := find_rock(2.4,3.2)
	for rock in [find_rock(.45,.8),find_rock(1.3,1.8),large]:
		check(rock!=null,"locate generated boulder")
		if rock==null: continue
		print("BOULDER ",rock.at," rise=",rock.rise," radius=",rock.half_size.x)
		for i in 4: await drop_and_walk(rock,PI*.5*i+.27*i,0. if i%2==0 else rock.half_size.x*.64)
	if large!=null:
		var rim := large.half_size.x+R
		g.relocate(large.at+Vector2(0,rim+.68))
		key(KEY_W)
		await step(30)
		var contact := g.pos
		key(KEY_D)
		await step(60)
		key(KEY_D,false)
		key(KEY_W,false)
		print("DEFLECT contact=",contact-large.at," final=",g.pos-large.at," height above terrain=",g.altitude-g.world.height(g.pos))
		check(contact.distance_to(large.at)>=rim-.1 and g.pos.x>contact.x+3. and g.pos.y<contact.y-2.,"slide around the curved side without snagging")
		g.relocate(large.at)
		g.altitude = g.world.height(g.pos)
		await step(2)
		check(absf(g.altitude-large.top)<.002,"recover a position inside a boulder")
		tap(KEY_U)
		check(g.pos.distance_to(large.at)<12. and g.grounded and not g.world.blocked(g.pos,g.altitude,.6) and g.altitude>Island.SEA,"U moves to nearby dry, open ground")
	await wall_test(Island.START+Vector2(-12.8,-3.1),"tree")
	await wall_test(Island.CITY+Vector2(80.,-64.),"city tower")
	await stride_test(false)
	await stride_test(true)
	await glide_return()
	var wet := Vector2.ZERO
	for z in range(-2100,2100,16):
		var p := Vector2(-1520,z)
		if g.world.height(p)<Island.SEA-2.:
			wet = p
			break
	g.relocate(wet)
	key(KEY_W)
	await step(37)
	key(KEY_W,false)
	check(g.swimming and g.hero.swim>.9 and g.pos.distance_to(wet)>2.,"swim over deep water without snapping to the seabed")
	var waterline := g.altitude
	var spot := g.pos
	tap(KEY_B)
	await step(12)
	check(g.arena.visible and not g.swimming and g.hero.swim<.1,"leave swim pose on arena entry")
	tap(KEY_TAB)
	check(g.swimming and g.hero.swim>.9 and g.pos==spot and g.altitude==waterline and not g.shadow.visible,"return in swim pose at the waterline")
	await step(4)
	check(g.swimming and g.hero.swim>.9 and is_equal_approx(g.altitude,waterline),"stay afloat after returning from the arena")
	tap(KEY_ESCAPE)
	await step(4)
	print("MOTION ",checks-errors,"/",checks," checks passed; failures=",errors)
	quit(1 if errors else 0)
