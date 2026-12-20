extends "res://tests/journey.gd"

const Arena = preload("res://arena.gd")
var directory := ""
var checks := 0

func _initialize():
	run_matches.call_deferred()

func verify(ok: bool, label: String):
	checks += 1
	expect(ok,label)

func step(ticks: int):
	for i in ticks: await physics_frame

func picture(name: String):
	if directory.is_empty(): return
	await process_frame
	await RenderingServer.frame_post_draw
	var path := directory.path_join(name+".jpg")
	var image := root.get_texture().get_image()
	verify(not FileAccess.file_exists(path) and image.save_jpg(path,.94)==OK,"capture "+name)

func fight():
	tap(KEY_6)
	button(true,MOUSE_BUTTON_RIGHT)
	var intermissions := 0
	var between := false
	for i in 4200:
		if g.mode!=Game.Mode.PLAY: break
		var enemy: Node3D
		var best := INF
		for foe in g.duel.foes:
			var d: float = g.pos.distance_to(foe.flat())
			if d<best and g.duel.unobstructed(g.focus(),foe.center()):
				best = d
				enemy = foe
		if is_instance_valid(enemy):
			aim_at(enemy.center())
			if not g.fire: button(true)
			if best<3.5 and g.duel.wind>=100.: tap(KEY_F)
		elif g.fire: button(false)
		var before := g.hp
		await physics_frame
		if not between and g.arena.interval>0.:
			intermissions += 1
			verify(g.duel.projectiles.is_empty() and g.hp>=minf(g.max_hp(),before+32.),"clear projectiles and heal during countdown")
		between = g.arena.interval>0.
	button(false)
	button(false,MOUSE_BUTTON_RIGHT)
	if g.arena.match_id==Arena.Match.WAVES: verify(intermissions==2,"two intermissions")
	print("MATCH ",g.arena.match_id," wave=",g.arena.wave," defeats=",g.duel.defeated," time=",snappedf(g.arena.elapsed,.01)," state=",Game.Mode.keys()[g.mode])

func run_matches():
	var args := OS.get_cmdline_user_args()
	if DisplayServer.get_name()!="headless" and not args.is_empty(): directory = args[0]
	AudioServer.set_bus_mute(0,true)
	g = Scene.instantiate()
	g.headless_test = true
	g.progress.path = "user://matches-%d-%d.cfg" % [OS.get_process_id(),Time.get_ticks_usec()]
	g.progress.best = 155.75
	g.progress.shards.append(7)
	verify(g.progress.save()==OK,"seed isolated progress")
	var original := FileAccess.get_file_as_string(g.progress.path)
	root.add_child(g)
	current_scene = g
	await step(6)
	var old_duel := g.duel
	var count := g.duel.foes.size()
	verify(g.mode==Game.Mode.TITLE and old_duel.remaining(-2)==2 and count>30,"title and opening patrol")
	await picture("title")
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	click.position = g.hud.battle_rect(1).get_center()
	root.push_input(click,true)
	button(false)
	var recenter := InputEventMouseMotion.new()
	recenter.screen_relative = Vector2(455,540)
	root.push_input(recenter,true)
	await step(6)
	verify(is_zero_approx(g.yaw) and is_equal_approx(g.pitch,-.045),"camera faces opponents after mouse capture")
	verify(g.arena.visible and g.arena.match_id==Arena.Match.TEAM and g.duel.allies.size()==2 and g.duel.foes.size()==3,"select 3v3 by clicking title")
	if not g.arena.visible:
		quit(1)
		return
	await picture("squad")
	var start := Arena.CENTER+Vector2(7,10)
	var goal := Arena.CENTER+Vector2(7,0)
	var corner := g.arena.route(start,goal)
	verify(corner!=goal and g.arena.line_clear(start,corner) and not g.arena.line_clear(start,goal),"AI routes around solid cover")
	verify(not g.duel.unobstructed(g.world.point(start,1.),g.world.point(goal,1.)),"cover blocks projectiles")
	tap(KEY_M)
	tap(KEY_V)
	tap(KEY_E)
	verify(g.mode==Game.Mode.PLAY and not g.driving and not g.car.visible,"world interactions disabled during match")
	tap(KEY_ESCAPE)
	var elapsed := g.arena.elapsed
	await step(4)
	verify(g.mode==Game.Mode.PAUSE and g.arena.elapsed==elapsed,"pause freezes match clock")
	tap(KEY_ESCAPE)
	if directory.is_empty():
		await step(283)
		var hurt := 0
		for bot in g.duel.foes+g.duel.allies:
			if bot.hp<bot.max_hp: hurt += 1
		verify(hurt>0 or g.duel.foes.size()+g.duel.allies.size()<5,"robots fight each other without player attacks")
		await fight()
		verify(g.mode==Game.Mode.WIN,"team result via inputs")
	tap(KEY_TAB)
	verify(g.duel==old_duel and g.pos==Island.START and g.car.visible and not g.arena.visible,"return from team match to exploration")
	await step(4)
	await picture("field")
	tap(KEY_2)
	key(KEY_W,true)
	await step(16)
	key(KEY_W,false)
	if not directory.is_empty(): await picture("run")
	var position := g.pos
	var hp := g.hp
	var energy := g.duel.wind
	var hour := g.world.hour
	tap(KEY_B)
	await step(7)
	verify(g.arena.visible and g.arena.wave==1 and g.duel.foes.size()==3 and g.hero.selected==3,"B opens survival with immediate opponents")
	button(true)
	await step(10)
	button(false)
	verify(g.duel.foes.size()<3 or g.duel.foes[0].hp<g.duel.foes[0].max_hp,"opening target under crosshair")
	await picture("wave")
	if directory.is_empty():
		await fight()
		verify(g.mode==Game.Mode.WIN and g.arena.wave==3 and g.duel.defeated==11,"three waves and final guardian without injected damage")
		tap(KEY_ENTER)
		verify(g.mode==Game.Mode.PLAY and g.duel.defeated==0 and g.arena.wave==1 and g.hp==g.max_hp(),"victory restart resets the round")
	tap(KEY_TAB)
	verify(g.pos==position and g.hero.selected==1 and g.duel==old_duel and g.duel.foes.size()==count and is_equal_approx(g.hp,hp) and g.duel.wind==energy and g.world.hour==hour,"return restores location, equipment, HP, wind, time and foes")
	tap(KEY_J)
	await step(8)
	verify(g.arena.visible and g.duel.foes.size()==1 and g.duel.foes.front().kind==2,"J starts boss duel")
	await picture("boss")
	if directory.is_empty():
		for i in 2400:
			if g.mode==Game.Mode.DOWN: break
			await physics_frame
		verify(g.mode==Game.Mode.DOWN,"boss can defeat idle player")
		tap(KEY_ENTER)
		verify(g.hp==g.max_hp() and g.arena.visible and g.arena.match_id==Arena.Match.BOSS,"retry after defeat")
	await fight()
	verify(g.mode==Game.Mode.WIN,"boss duel won with mouse and keys")
	await step(3)
	verify(not g.sound.wind.playing and not g.sound.voices.any(func(v): return v.playing),"match ending stops loops and voices")
	await picture("results")
	tap(KEY_ESCAPE)
	verify(not g.arena.visible and g.mode==Game.Mode.PLAY,"Escape leaves the result screen")
	tap(KEY_G)
	verify(g.arena.visible and g.duel.allies.size()==2,"G opens team mode")
	var walker := g.duel.foes[0]
	walker.position = g.world.point(start)
	var near_wall := Arena.CENTER+Vector2(7,3.2)
	for i in 270: walker.tick(1./60.,near_wall,g.world)
	verify(walker.flat().distance_to(near_wall)<2.4 and g.arena.line_clear(walker.flat(),g.arena.approach(near_wall)),"robot rounds cover to reach a player hugging the wall")
	tap(KEY_ESCAPE)
	tap(KEY_TAB)
	await step(3)
	verify(not g.arena.visible and g.mode==Game.Mode.PLAY and not is_instance_valid(walker) and g.fx.particles.is_empty() and g.duel.allies.is_empty(),"exit while paused cleans up bots and effects")
	tap(KEY_E)
	tap(KEY_G)
	verify(g.driving and not g.arena.visible,"driving prevents arena entry")
	tap(KEY_E)
	tap(KEY_L)
	await step(4)
	verify(g.performance_mode and g.world.meadow[0].visible_instance_count==roundi(g.world.meadow[0].instance_count*.42) and g.world.meadow[1].visible_instance_count==roundi(g.world.meadow[1].instance_count*.42) and is_equal_approx(root.scaling_3d_scale,.72) and root.msaa_3d==Viewport.MSAA_DISABLED and g.world.sun.directional_shadow_max_distance==55.,"performance mode reduces grass, shadows and pixel load")
	await picture("fast")
	tap(KEY_L)
	await step(4)
	verify(not g.performance_mode and g.world.meadow[0].visible_instance_count==-1 and root.scaling_3d_scale==1. and root.msaa_3d==Viewport.MSAA_2X and g.world.sun.directional_shadow_max_distance==Island.SHADOW_FAR,"restore full detail")
	verify(original==FileAccess.get_file_as_string(g.progress.path) and g.progress.shards==[7] and g.progress.best==155.75,"match results leave campaign save unchanged")
	print("TEST_SAVE=",ProjectSettings.globalize_path(g.progress.path))
	tap(KEY_ESCAPE)
	await step(15)
	print("BATTLE ",checks-failures,"/",checks," checks passed; failures=",failures)
	quit(1 if failures else 0)
