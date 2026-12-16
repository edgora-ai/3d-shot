extends "res://tests/session.gd"

const Arena = preload("res://arena.gd")
const TICK = 1./60.

func _initialize():
	playtest.call_deferred()

func marker_test(motion: InputEventMouseMotion):
	g.set_physics_process(false)
	await RenderingServer.frame_post_draw
	var redraws := [0,0]
	var fixed_draw := func(): redraws[0] += 1
	var marker_draw := func(): redraws[1] += 1
	g.hud.draw.connect(fixed_draw)
	g.hud.markers.draw.connect(marker_draw)
	root.push_input(motion,true)
	g.present_view(1.)
	await RenderingServer.frame_post_draw
	g.hud.draw.disconnect(fixed_draw)
	g.hud.markers.draw.disconnect(marker_draw)
	check(redraws==[0,1],"a pointer-only frame reprojects world labels without repainting the fixed HUD")
	g.set_physics_process(true)
	tap(KEY_H)
	await step(2)
	await RenderingServer.frame_post_draw
	check(not g.hud.markers.visible,"hiding the HUD also hides the projected label layer")
	tap(KEY_H)
	await step(2)

func camera_test():
	tap(KEY_G)
	var motion := InputEventMouseMotion.new()
	motion.screen_relative = Vector2(51.,-22.)
	var facing := g.yaw
	root.push_input(motion,true)
	check(g.yaw==facing,"ignore the first pointer warp on capture")
	await step(3)
	g.mouse_idle = 1.
	root.push_input(InputEventMouseMotion.new(),true)
	check(g.mouse_idle==1.,"zero motion leaves the free-look timeout alone")
	var start := g.pos
	var reach := g.boom
	root.push_input(motion,true)
	g.present_view(.4)
	check(g.yaw!=facing and is_equal_approx(g.camera.rotation.y,g.yaw) and is_equal_approx(g.camera.rotation.x,g.pitch),"present both look axes before the next physics tick")
	check(g.pos==start and g.boom==reach,"render-time look leaves movement and camera recovery untouched")
	await step(1)
	g.present_view(.1)
	check(is_equal_approx(g.camera.rotation.y,g.yaw),"interpolation does not rewind the latest pointer input")
	if DisplayServer.get_name()!="headless": await marker_test(motion)
	var cover: Vector2 = Arena.CENTER+Arena.COVER[3]
	g.relocate(cover-Vector2(Arena.HALF.x+.55,0.))
	g.present_view(.1)
	check(g.camera.transform.is_equal_approx(g.view_to) and is_zero_approx(g.camera.rotation.y),"a transfer discards the previous camera path")
	motion.screen_relative = Vector2(-PI*.5/g.sensitivity,0.)
	root.push_input(motion,true)
	g.present_view(.6)
	check(not g.hero.visible and not g.camera_blocked(g.camera.position),"a fast look into cover retracts the lens before the next tick")
	g.relocate(cover-Vector2(Arena.HALF.x+.55,0.))
	var offset := g.camera.position.x-g.pos.x
	check(offset>.26 and offset<.36 and g.boom>3.8,"use available shoulder clearance instead of snapping to centre")
	await capture("shoulder")
	g.pos.x -= 1.4
	g.camera_step(TICK)
	check(absf(g.camera.position.x-g.pos.x-offset)<.1,"shoulder eases back after passing a corner")
	g.relocate(cover-Vector2(0.,Arena.HALF.y+.36))
	var close := g.boom
	var eye := Vector2(g.camera.position.x,g.camera.position.z)
	check(not g.hero.visible and not g.world.blocked(eye,g.camera.position.y,.18),"keep the lens outside cover even with the player flush against it")
	g.pos.y -= 4.
	g.camera_step(TICK)
	check(g.boom>close and g.boom-close<.18,"limit the first frame of camera recovery")
	for frame in 60: g.camera_step(TICK)
	check(g.hero.visible and g.boom>3.8,"restore the third-person view after clearing cover")
	g.pos.y = cover.y-Arena.HALF.y-1.83
	g.camera_step(0.,true)
	var before := g.boom
	g.pos.y += .05
	g.camera_step(TICK)
	check(absf(before-g.boom-.05)<.015,"follow small wall movements without quantized zoom steps")
	g.relocate(Arena.START)
	tap(KEY_K)
	g.velocity = Vector2.UP*11.8
	g.shake = .2
	g.camera_step(0.,true)
	check(is_equal_approx(g.camera.fov,55.) and is_zero_approx(g.shake),"reduced motion removes sprint zoom and camera shake")
	g.gliding = true
	g.camera_step(0.,true)
	check(is_equal_approx(g.camera.fov,55.) and g.boom>5.,"reduced motion frames the wings without a field-of-view kick")
	g.gliding = false
	button(true,MOUSE_BUTTON_RIGHT)
	g.camera_step(0.,true)
	check(is_equal_approx(g.camera.fov,44.),"reduced motion keeps deliberate zoom")
	button(false,MOUSE_BUTTON_RIGHT)
	tap(KEY_K)
	g.camera_step(0.,true)
	var height := g.follow_height
	g.grounded = false
	g.altitude += .16
	g.camera_step(TICK)
	check(g.follow_height>height and g.follow_height-height<.10,"the first airborne frame eases into the jump")
	tap(KEY_TAB)

func action_test():
	g.relocate(Vector2(140.,-74.))
	tap(KEY_1)
	button(true)
	button(false)
	await step(17)
	check(g.duel.cooldown>0. and g.duel.cooldown<.12,"reach the last part of the first swing")
	button(true)
	button(false)
	await step(7)
	check(g.duel.combo==1 and g.duel.cooldown>.25,"quick tap during recovery links the next swing")
	var recovery := g.duel.cooldown
	tap(KEY_1)
	check(g.duel.cooldown==recovery and g.duel.attack>0.,"reselecting the active slot does not cancel recovery")
	await step(26)
	check(g.duel.cooldown==0.,"one buffered tap produces only one follow-up")
	button(true)
	button(false)
	await step(17)
	button(true)
	button(false)
	await step(1)
	tap(KEY_ESCAPE)
	tap(KEY_ESCAPE)
	await step(9)
	check(g.duel.cooldown==0.,"pause discards the queued follow-up")
	tap(KEY_2)
	button(true)
	await step(6)
	tap(KEY_ESCAPE)
	button(true)
	button(false)
	await step(2)
	check(g.duel.projectiles.is_empty() and g.duel.cooldown==0.,"clicking resume does not release a cancelled charge")
	button(true)
	button(false)
	await step(2)
	check(g.duel.projectiles.size()==1,"an intentional short click still works")
	g.relocate(Island.START)

func feedback_test():
	tap(KEY_J)
	g.set_process_input(false)
	await step(4)
	g.invulnerable = 0.
	g.duel.shoot(g.focus()+Vector3.RIGHT*1.5,Vector3.LEFT*15.,false,16.,"ff4a31",true)
	await step(5)
	check(g.hp==g.max_hp()-16. and g.damage_bearing().is_equal_approx(Vector2.RIGHT),"impact on the right gives a right-side cue")
	await capture("impact")
	g.yaw = PI*.5
	g.hurt(5.,Vector2.LEFT)
	check(g.hp==g.max_hp()-16. and g.damage_bearing().is_equal_approx(Vector2.DOWN),"cue follows camera rotation and ignores protected hits")
	await step(45)
	check(g.damage_bearing().is_zero_approx(),"impact cue fades without tracking the source")
	var boss := g.duel.foes.front() as Node3D
	g.relocate(Vector2(boss.position.x,boss.position.z)+Vector2.DOWN*2.)
	g.duel.bot_action(boss,"bash")
	check(g.damage_bearing().is_equal_approx(Vector2.UP),"nearby impact uses the robot's position")
	g.set_process_input(true)
	tap(KEY_TAB)
	check(g.damage_bearing().is_zero_approx(),"leaving the arena clears the impact cue")

func drive_test():
	g.travel(-1)
	tap(KEY_E)
	var start_heading := g.car.yaw
	g.car.speed = 60.
	key(KEY_D)
	await step(2)
	key(KEY_D,false)
	check(g.car.steering>.2 and g.car.steering<.35 and g.car.wheels[0].rotation.y<0.,"a quick high-speed correction starts gently and turns the front wheels")
	await step(2)
	check(g.car.steering==0. and rad_to_deg(absf(g.car.yaw-start_heading))<.6,"releasing a quick tap centres the wheels without a second swerve")
	key(KEY_D)
	await step(10)
	key(KEY_D,false)
	check(g.car.steering==1.,"holding the key still reaches full steering lock")
	key(KEY_A)
	await step(3)
	key(KEY_A,false)
	check(g.car.steering<0.,"countersteering crosses centre in three ticks")
	g.car.park(g.world,g.pos,start_heading)
	check(g.car.steering==0. and is_zero_approx(g.car.wheels[0].rotation.y),"parking resets both steering and wheel pose")
	g.car.speed = 25.
	g.yaw = g.car.yaw+2.
	g.mouse_idle = .84
	g.camera_step(TICK)
	var start_gap := absf(wrapf(g.yaw-g.car.yaw,-PI,PI))
	for frame in 24: g.camera_step(TICK)
	var gap := absf(wrapf(g.yaw-g.car.yaw,-PI,PI))
	check(start_gap>1.99 and gap<1.,"driving camera starts softly and catches up after free look")
	tap(KEY_R)
	check(g.clock_text(59.999)=="01:00.00" and g.clock_text(125.45)=="02:05.45","clock carries rounded centiseconds across minute boundaries")
	check(g.race_route.has(g.target()) and g.race_route[-1]!=g.target(),"radar previews the bend past the next gate")
	g.car.juice = .25
	key(KEY_W)
	key(KEY_SHIFT)
	var transitions := 0
	var last := false
	for frame in 60:
		await physics_frame
		if g.car.boosting!=last: transitions += 1
		last = g.car.boosting
	check(transitions<=2 and not g.car.boosting and g.car.juice>7.,"hold boost at empty without flickering on every few frames")
	await capture("recharge")
	await step(76)
	check(g.car.boosting,"held boost resumes after a useful recharge")
	key(KEY_SHIFT,false)
	key(KEY_W,false)
	key(KEY_SPACE)
	await step(3)
	check(g.car.braking and g.car.brake_light.visible and not g.car.boosting,"brake input lights the stop lamp and cancels boost")
	g.car.illumination(0.)
	check(g.car.flare.light_color==g.car.BRAKE_GLOW and g.car.flare.light_energy>0.,"night braking replaces the boost glow with a red reflection")
	key(KEY_SPACE,false)
	g.car.park(g.world,g.world.gates[0],0.)
	await step(2)
	check(g.car.flare.light_energy==0. and g.car.flare.light_color==g.car.BOOST_GLOW,"parking clears the brake reflection and restores boost color")
	check(g.gate==1 and not g.car.brake_light.visible and not g.wrong_way(),"pass the first gate and clear the brake indicator")
	var start: Vector2 = g.world.gates[0]
	var backward := start-g.world.gates[1]
	g.car.park(g.world,start,atan2(-backward.x,-backward.y))
	key(KEY_W)
	await step(20)
	check(not g.wrong_way(),"brief turn does not trigger the wrong-way hint")
	await step(52)
	key(KEY_W,false)
	check(g.wrong_way(),"moving away long enough prompts recovery")
	await capture("wrong-way")
	var elapsed := g.lap_time
	var fuel := g.car.juice
	var best := g.progress.best
	check(g.pos.distance_to(start)>8.,"move away from the route before recovery")
	tap(KEY_U)
	check(g.racing and not g.wrong_way() and g.gate==1 and g.pos.distance_to(start)<.05 and g.car.speed==0.,"U returns to the last passed gate without skipping a gate")
	check(g.lap_time==elapsed and g.car.juice==fuel and g.progress.best==best,"recovery preserves time, energy and personal best")
	check(Vector2.UP.rotated(-g.car.yaw).dot(start.direction_to(g.target()))>.7,"recovery faces along the route")
	await step(2)
	check(g.lap_time>elapsed and g.gate==1,"recovery leaves the race clock running")
	tap(KEY_ESCAPE)
	await capture("race-pause")
	tap(KEY_ESCAPE)
	tap(KEY_R)
	check(not g.racing and g.race_route.is_empty() and not g.checkpoint_ring.visible,"exiting a race clears navigation cues")

func open_game(path: String):
	g = Scene.instantiate()
	g.headless_test = true
	g.progress.path = path
	root.add_child(g)
	current_scene = g
	await step(4)

func preferences_test():
	var path := g.progress.path
	var saved := FileAccess.get_file_as_bytes(path) if FileAccess.file_exists(path) else PackedByteArray()
	g.sound.muted = false
	tap(KEY_ESCAPE)
	tap(KEY_N)
	tap(KEY_K)
	tap(KEY_L)
	tap(KEY_MINUS)
	var sensitivity := g.sensitivity
	check(g.reduced_motion and g.performance_mode and g.sound.muted,"change comfort preferences during pause")
	g.queue_free()
	await process_frame
	await open_game(path)
	check(g.reduced_motion and g.sound.muted and is_equal_approx(g.sensitivity,sensitivity),"reopening the scene restores motion, sound and sensitivity")
	check(g.performance_mode and is_equal_approx(root.scaling_3d_scale,.72) and g.world.sun.directional_shadow_max_distance==55.,"saved quality applies to the rebuilt world")
	var after := FileAccess.get_file_as_bytes(path) if FileAccess.file_exists(path) else PackedByteArray()
	check(saved==after,"preference changes do not write campaign progress")
	await capture("preferences")

func playtest():
	var args := OS.get_cmdline_user_args()
	if DisplayServer.get_name()!="headless" and not args.is_empty(): directory = args[0]
	AudioServer.set_bus_mute(0,true)
	await open_game("user://feel-%d-%d.cfg" % [OS.get_process_id(),Time.get_ticks_usec()])
	tap(KEY_ENTER)
	await camera_test()
	await action_test()
	await feedback_test()
	await drive_test()
	await preferences_test()
	print("FEEL ",checks-errors,"/",checks," checks passed; failures=",errors)
	quit(1 if errors else 0)
