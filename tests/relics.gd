extends "res://tests/session.gd"

const Avatar = preload("res://avatar.gd")
const Arena = preload("res://arena.gd")

func _initialize():
	play_relics.call_deferred()

func play_relics():
	var args := OS.get_cmdline_user_args()
	if DisplayServer.get_name()!="headless" and not args.is_empty(): directory = args[0]
	g = Scene.instantiate()
	g.headless_test = true
	g.progress.path = "user://relics-%d-%d.cfg" % [OS.get_process_id(),Time.get_ticks_usec()]
	root.add_child(g)
	current_scene = g
	await step(5)
	await capture("title")
	button(true,MOUSE_BUTTON_LEFT,g.hud.runner_rect().get_center())
	button(false)
	await step(10)
	check(g.mode==Game.Mode.TITLE and g.hero.runner==1 and g.duel.hero==g.hero,"title selector changes actor without starting play")
	await capture("moon")
	tap(KEY_P)
	check(g.hero.runner==0 and g.hero.tail!=null,"restore original ponytail with P")
	tap(KEY_P)
	var saved := ConfigFile.new()
	check(saved.load(g.preferences_path())==OK and saved.get_value("options","runner")==1,"persist runner independently")
	tap(KEY_ENTER)
	button(true,MOUSE_BUTTON_WHEEL_UP)
	check(g.hero.selected==Avatar.BELL,"scroll back from slot one to bell")
	button(true,MOUSE_BUTTON_WHEEL_DOWN)
	check(g.hero.selected==0,"scroll forward wraps to blade")
	tap(KEY_B)
	tap(KEY_7)
	await step(8)
	button(true)
	await step(2)
	button(false)
	check(g.duel.streak==3 and g.duel.foes.all(func(bot): return bot.hp<bot.max_hp),"one wheel cast reaches three distinct nearby targets")
	await capture("orbit")
	var wall: Vector2 = Arena.CENTER+Arena.COVER[0]
	var bots := g.duel.foes
	bots[0].position = g.world.point(wall+Vector2.DOWN*2.1)
	bots[1].position = g.world.point(wall+Vector2.UP*2.1)
	bots[2].position = g.world.point(Arena.START)
	var other_hp := bots[1].hp
	g.duel.star_chain(bots[0],g.focus(),1.,"ffffff")
	check(bots[1].hp==other_hp and g.duel.streak==4,"chain respects cover and distance")
	tap(KEY_8)
	button(true)
	button(false)
	await step(12)
	check(not g.duel.ward_queued and g.duel.ward_cooldown>8.8,"one tap immediately after switching queues the bell")
	g.invulnerable = 0.
	g.hurt(10.)
	check(g.duel.wards.size()==1 and g.hp==g.max_hp(),"a bell ward protects its caster")
	await capture("ward")
	tap(KEY_1)
	tap(KEY_8)
	await step(12)
	button(true)
	await step(2)
	button(false)
	check(g.duel.wards.size()==1 and g.duel.ward_cooldown<8.9,"switching cannot refresh a ward")
	g.pos.x += 5.
	g.place_hero(Arena.FLOOR)
	g.hurt(10.)
	check(g.hp==g.max_hp()-10.,"walking out ends protection")
	await step(149)
	check(g.duel.wards.is_empty() and g.duel.ward_cooldown>0.,"ward expires before recharge")
	tap(KEY_TAB)
	check(g.hero.runner==1 and g.duel.wards.is_empty(),"actor kept and arena effects removed")
	print("RELICS ",checks-errors,"/",checks)
	quit(1 if errors else 0)
