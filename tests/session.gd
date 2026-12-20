extends SceneTree

const Game = preload("res://game.gd")
const Island = preload("res://island.gd")
const Progress = preload("res://progress.gd")
const Scene = preload("res://main.tscn")
var g: Game
var errors := 0
var directory := ""
var checks := 0

func _initialize():
	run.call_deferred()

func check(condition: bool, message: String):
	checks += 1
	if not condition:
		errors += 1
		printerr("FAIL: ",message)
	else: print("PASS: ",message)

func key(code: Key, down := true):
	var ev := InputEventKey.new()
	ev.physical_keycode = code
	ev.keycode = code
	ev.pressed = down
	root.push_input(ev)

func tap(code: Key):
	key(code)
	key(code,false)

func button(down: bool, mouse := MOUSE_BUTTON_LEFT, at := Vector2(720,405)):
	var ev := InputEventMouseButton.new()
	ev.button_index = mouse
	ev.position = at
	ev.pressed = down
	root.push_input(ev,true)

func step(frames: int):
	for i in frames: await physics_frame

func capture(title: String):
	if directory.is_empty(): return
	await process_frame
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	var path := directory.path_join(title+".png")
	check(not FileAccess.file_exists(path) and image.save_png(path)==OK,"render "+title)

func run():
	var args := OS.get_cmdline_user_args()
	AudioServer.set_bus_mute(0,true)
	if DisplayServer.get_name()!="headless" and not args.is_empty(): directory = args[0]
	g = Scene.instantiate()
	g.headless_test = true
	g.progress.path = "user://session-%d-%d.cfg" % [OS.get_process_id(),Time.get_ticks_usec()]
	root.add_child(g)
	current_scene = g
	await step(4)
	check(g.mode==Game.Mode.TITLE and g.hero.visible,"title and terrain initialized")
	await capture("title")
	tap(KEY_ENTER)
	await step(9)
	check(g.mode==Game.Mode.PLAY,"enter the world by keyboard")
	await capture("field")
	tap(KEY_M)
	await step(2)
	check(g.mode==Game.Mode.MAP,"map pauses play")
	await capture("map")
	button(true,MOUSE_BUTTON_LEFT,g.hud.on_map(Island.SITES[2]))
	button(false)
	check(g.pin==Island.SITES[2] and g.mode==Game.Mode.PLAY,"select a locked tower as a waypoint")
	tap(KEY_M)
	button(true,MOUSE_BUTTON_LEFT,g.hud.on_map(Island.SITES[0]))
	button(false)
	check(g.pin==Island.SITES[0],"separate nearby tower and start map targets")
	tap(KEY_F1)
	await capture("controls")
	tap(KEY_ESCAPE)
	key(KEY_SHIFT)
	key(KEY_W)
	await step(34)
	check(g.pos.y<Island.START.y-4. and g.stamina<100.,"sprint and stamina")
	tap(KEY_Q)
	await step(5)
	check(g.dodge>0. and g.invulnerable>0.,"dash and evade")
	key(KEY_SPACE)
	await step(33)
	check(g.gliding and g.hero.wings[0].visible,"jump and deploy wings")
	await capture("glide")
	tap(KEY_H)
	await capture("horizon")
	tap(KEY_H)
	key(KEY_SPACE,false)
	key(KEY_W,false)
	key(KEY_SHIFT,false)
	await step(55)
	check(g.grounded,"land on hillside")
	for i in Game.Avatar.NAMES.size():
		tap(KEY_1+i)
		check(g.hero.selected==i and g.hero.gear[i].visible,"equip slot %d" % (i+1))
	tap(KEY_2)
	button(true,MOUSE_BUTTON_RIGHT)
	button(true)
	await step(50)
	check(g.duel.charge>.92 and g.camera.fov<46.,"draw bow and narrow field of view")
	button(false)
	await step(2)
	check(g.duel.projectiles.size()>0 and g.duel.charge==0.,"release luminous arrow")
	button(false,MOUSE_BUTTON_RIGHT)
	g.travel(-1)
	tap(KEY_V)
	tap(KEY_E)
	await step(3)
	check(g.driving and not g.hero.visible,"summon and enter sports car")
	tap(KEY_C)
	check(g.car.color_index==1,"repaint sports car")
	tap(KEY_R)
	key(KEY_W)
	key(KEY_SHIFT)
	await step(48)
	check(g.racing and g.car.speed>23. and g.pos.y<Island.START.y-8. and g.car.juice<90.,"start race and accelerate through actual inputs")
	await capture("rally")
	key(KEY_SHIFT,false)
	key(KEY_SPACE)
	key(KEY_A)
	await step(6)
	check(g.car.drifting and absf(g.car.slip)>.04,"brake drift")
	key(KEY_A,false)
	key(KEY_W,false)
	await step(60)
	key(KEY_SPACE,false)
	for i in g.world.gates.size():
		g.car.park(g.world,g.world.gates[i],0.)
		await step(2)
	check(not g.racing and g.gate==30 and g.progress.best>0.,"30 sequential gate triggers and best time")
	g.car.park(g.world,Vector2(560.,-360.),0.)
	g.world.set_hour(19.3)
	key(KEY_W)
	await step(26)
	tap(KEY_H)
	await capture("city")
	key(KEY_W,false)
	key(KEY_SPACE)
	await step(20)
	await capture("braking")
	tap(KEY_H)
	key(KEY_SPACE,false)
	tap(KEY_E)
	check(not g.driving and g.hero.visible,"stop and exit car")
	var hour := g.world.hour
	tap(KEY_T)
	check(absf(g.world.hour-hour)>3.,"advance day/night lighting")
	g.world.set_hour(8.4)
	g.relocate(Vector2(g.shards[0].position.x,g.shards[0].position.z))
	await step(4)
	check(g.progress.shards.has(0) and not g.shards[0].visible,"collect wind crystal")
	g.relocate(g.duel.foes.front().flat()+Vector2(0,2.1))
	var initial := g.duel.remaining(0)
	tap(KEY_1)
	button(true)
	await step(12)
	await capture("duel")
	await step(68)
	button(false)
	check(g.duel.remaining(0)<initial and g.duel.defeated>0,"defeat a tower guard with melee inputs")
	g.relocate(Island.SITES[0]+Vector2(0,3.))
	tap(KEY_F)
	await step(14)
	check(g.duel.tempest>0. and g.duel.wind<1. and g.vertical>0.,"wind burst, knock-up and recharge")
	tap(KEY_H)
	await capture("tempest")
	tap(KEY_H)
	await step(82)
	g.hurt(999.)
	check(g.mode==Game.Mode.DOWN,"defeat state")
	tap(KEY_ENTER)
	check(g.hp==g.max_hp() and g.pos==Island.START,"respawn at origin")
	for site in Island.SITES.size():
		var enemies := g.duel.foes.duplicate()
		for enemy in enemies:
			if enemy.site==site: g.duel.damage(enemy,777.,"fe9353")
		g.relocate(Island.SITES[site])
		tap(KEY_E)
		check(site in g.progress.lit,"clear and activate "+Island.NAMES[site])
		if site==4: check(g.duel.remaining(5)==3,"final boss and guards unlocked")
	check(g.mode==Game.Mode.WIN,"conclude main quest")
	tap(KEY_ENTER)
	tap(KEY_M)
	button(true,MOUSE_BUTTON_LEFT,g.hud.on_map(Island.SITES[2]))
	button(false)
	check(g.mode==Game.Mode.PLAY and g.pos.distance_to(Island.SITES[2])<6.,"fast travel to an unlocked summit")
	var saved := Progress.new()
	saved.path = g.progress.path
	saved.read()
	var raw := FileAccess.get_file_as_string(saved.path)
	check(saved.lit.size()==6 and saved.checkpoint==5 and saved.shards==g.progress.shards and is_equal_approx(g.progress.best,saved.best) and raw.contains("[rally]") and raw.contains("[island]"),"parse stored file, reopen and match progress")
	print("TEST_SAVE=",ProjectSettings.globalize_path(saved.path))
	check(g.sound.sounds.harp.data.size()>40000 and g.sound.sounds.motor.loop_end>0,"procedural audio samples and motor loop generated")
	tap(KEY_ESCAPE)
	await step(15)
	check(not g.sound.wind.playing and not g.sound.motor.playing and not g.sound.voices.any(func(voice): return voice.playing),"pause stops music, ambience and engine")
	print("SESSION ",checks-errors,"/",checks," checks passed; failures=",errors)
	quit(1 if errors else 0)
