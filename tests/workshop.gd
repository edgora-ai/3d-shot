extends "res://tests/session.gd"

const Avatar = preload("res://avatar.gd")
const Foe = preload("res://games/skywake/sentinel.gd")
const Arena = preload("res://arena.gd")

func _initialize():
	exercise.call_deferred()

func click(rect: Rect2):
	button(true,MOUSE_BUTTON_LEFT,rect.get_center())
	button(false)

func exercise():
	var args := OS.get_cmdline_user_args()
	if DisplayServer.get_name()!="headless" and not args.is_empty(): directory = args[0]
	AudioServer.set_bus_mute(0,true)
	var path := "user://atelier-%d-%d.cfg" % [OS.get_process_id(),Time.get_ticks_usec()]
	g = Scene.instantiate()
	g.headless_test = true
	g.progress.path = path
	root.add_child(g)
	current_scene = g
	await step(5)
	await capture("title")
	click(g.hud.studio_rect())
	check(g.mode==Game.Mode.STUDIO and g.hero.hand.visible,"click opens a full-body preview")
	var pose := g.hero.rotation.y
	tap(KEY_D)
	await step(3)
	check(not is_equal_approx(pose,g.hero.rotation.y),"turn preview without moving the player")
	tap(KEY_A)
	for index in 3:
		if index>0:
			click(g.hud.studio_button(1))
			tap(KEY_R)
			tap(KEY_P)
		check(g.hero.outfit==index and g.hero.finish==index and g.hero.runner==index%2,"separate runner, cloth and relic selections")
		check(g.hero.fingers.all(func(hand): return hand.get_child_count()==4) and g.hero.rig.get_bone_count()==13,"finger articulation and shared rest skeleton")
		for gear in Avatar.NAMES.size():
			tap(KEY_1+gear)
			await step(2)
			check(g.hero.selected==gear and g.hero.gear[gear].visible and g.hero.hand.visible,"gear preview %d:%d" % [index,gear])
		tap(KEY_7 if index!=2 else KEY_8)
		await step(16)
		await capture("outfit-%d" % index)
	click(g.hud.studio_button(5))
	check(g.mode==Game.Mode.TITLE and g.hero.charm.visible and not g.arena.visible,"finish goes back to portrait, not play")
	g.queue_free()
	await process_frame
	g = Scene.instantiate()
	g.headless_test = true
	g.progress.path = path
	root.add_child(g)
	current_scene = g
	await step(4)
	check(g.hero.outfit==2 and g.hero.finish==2 and not FileAccess.file_exists(path),"cosmetics persist independently from the save")
	click(g.hud.online_rect())
	check(g.mode==Game.Mode.PARTY,"mouse opens multiplayer lobby")
	click(g.hud.party_rect(0))
	check(g.party.kind==1,"lobby mode cycles without entering a match")
	click(g.hud.party_rect(6))
	tap(KEY_F3)
	tap(KEY_G)
	await step(5)
	var guard: Foe = g.duel.allies[0]
	var wing: Foe = g.duel.allies[1]
	var medic: Foe = g.duel.allies[2]
	check(guard.role==Foe.Role.GUARD and wing.role==Foe.Role.SCOUT and medic.role==Foe.Role.MEDIC,"balanced roster includes three roles")
	guard.hp = 50.
	guard.skill = 0.
	guard.special(.1,g.duel.allies,g.duel)
	guard.hit(10.,Vector2.ZERO)
	check(guard.shield>0. and guard.hp>45. and guard.hp<50.,"guard mitigates rather than cancels damage")
	wing.skill = 0.
	wing.windup = 0.
	wing.juke = 0.
	wing.special(.1,g.duel.allies,g.duel)
	check(wing.juke>0. and wing.skill>4.,"scout performs a timed sidestep")
	var wall: Vector2 = Arena.CENTER+Arena.COVER[0]
	medic.position = g.world.point(wall+Vector2.DOWN*2.1)
	guard.position = g.world.point(wall+Vector2.UP*2.1)
	medic.skill = 0.
	check(not medic.special(.1,g.duel.allies,g.duel),"medic cannot reach through cover")
	guard.position = g.world.point(wall+Vector2.DOWN*4.)
	var initial := guard.hp
	var healed = medic.special(.4,g.duel.allies,g.duel)
	check(healed==guard and guard.hp==initial+23. and not medic.special(.1,g.duel.allies,g.duel),"medic restores a teammate and honors cooldown")
	await step(9)
	await capture("roles")
	print("WORKSHOP ",checks-errors,"/",checks)
	quit(1 if errors else 0)
