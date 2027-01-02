extends "res://tests/session.gd"

const Arena = preload("res://arena.gd")
const Encounters = preload("res://encounters.gd")
const Trial = preload("res://games/arena_coop/resonance.gd")

func _initialize():
	play_bots.call_deferred()

func click_at(rect: Rect2):
	button(true,MOUSE_BUTTON_LEFT,rect.get_center())
	button(false)

func test_squads():
	check(g.arena.difficulty==1 and g.arena.team_size==3,"normal 3v3 defaults")
	click_at(g.hud.bot_rect(0))
	click_at(g.hud.bot_rect(1))
	check(g.mode==Game.Mode.TITLE and g.arena.team_size==5 and g.arena.difficulty==2,"mouse changes both options without entering play")
	var path := g.progress.path
	g.queue_free()
	await process_frame
	g = Scene.instantiate()
	g.headless_test = true
	g.progress.path = path
	root.add_child(g)
	current_scene = g
	await step(3)
	check(g.arena.team_size==5 and g.arena.difficulty==2,"bot preferences survive a scene reload")
	await capture("bot-title")
	tap(KEY_G)
	check(g.duel.allies.size()==4 and g.duel.foes.size()==5,"5v5 includes the player")
	tap(KEY_C)
	var anchor := g.pos
	key(KEY_S)
	await step(78)
	key(KEY_S,false)
	var gathered := true
	for mate in g.duel.allies:
		if mate.flat().distance_to(anchor)>6.: gathered = false
	check(g.duel.order==Encounters.Order.GUARD and anchor==g.duel.guard and g.pos.distance_to(anchor)>6. and gathered,"defenders gather at the original point as the player leaves")
	tap(KEY_Z)
	await step(100)
	var followed := true
	for mate in g.duel.allies:
		if mate.flat().distance_to(g.pos)>6.: followed = false
	check(followed and g.duel.order==Encounters.Order.FOLLOW,"followers regroup around the moving player")
	tap(KEY_X)
	await step(3)
	check(g.duel.order==Encounters.Order.FOCUS and g.duel.marked in g.duel.foes,"focus marks a live opponent")
	tap(KEY_V)
	check(g.duel.order==Encounters.Order.AUTO and not g.duel.marked and not g.driving,"autonomy clears marking without summoning the car")
	tap(KEY_TAB)
	tap(KEY_F3)
	tap(KEY_G)
	var deployed := true
	var starts: Array[Vector2] = [g.pos]
	for robot in g.duel.allies+g.duel.foes:
		if robot.flat() in starts or g.world.blocked(robot.flat(),Arena.FLOOR+.2,.48): deployed = false
		starts.append(robot.flat())
	check(g.duel.allies.size()==9 and g.duel.foes.size()==10 and starts.size()==20 and deployed,"10v10 has twenty distinct, unobstructed starting positions")
	tap(KEY_X)
	await step(40)
	await capture("squad")
	tap(KEY_6)
	for frame in 2400:
		if g.mode!=Game.Mode.PLAY: break
		var target := g.duel.marked
		if target:
			face(target.center())
			if not g.fire: button(true)
		await physics_frame
	button(false)
	check(g.mode==Game.Mode.WIN and g.duel.defeated==10,"10v10 focus retargets through the last defeat")
	if g.mode==Game.Mode.WIN:
		tap(KEY_ENTER)
		check(g.duel.order==Encounters.Order.AUTO and g.duel.foes.size()==10,"rematch retains scale and resets orders")
	tap(KEY_TAB)
	tap(KEY_F3)
	check(g.arena.team_size==3,"squad size wraps back to 3v3")
	var recovery: Array[float] = []
	for index in 4:
		tap(KEY_J)
		var boss := g.duel.foes[0]
		var initial := boss.cooldown
		await step(12)
		recovery.append((initial-boss.cooldown)/g.arena.elapsed)
		tap(KEY_TAB)
		tap(KEY_F2)
	check(recovery[2]<recovery[3] and recovery[3]<recovery[0] and recovery[0]<recovery[1],"all four difficulty levels change enemy timing in play")

func face(target: Vector3):
	var offset := Vector2(target.x,target.z)-g.pos
	g.yaw = atan2(-offset.x,-offset.y)
	g.pitch = atan2(target.y-g.altitude-1.59,offset.length())

func play_trial():
	var trial := g.duo.trial
	var breaks := 0
	var walked := true
	var assisted := false
	var visible_storm := false
	var direction := 1
	tap(KEY_6)
	for frame in 3600:
		if g.mode!=Game.Mode.PLAY: break
		var mate := g.duo.partner.position
		if g.world.blocked(Vector2(mate.x,mate.z),mate.y+.35,g.BODY_RADIUS): walked = false
		if not trial.targets.is_empty() and not visible_storm:
			visible_storm = true
			await capture("thunder")
		if trial.open:
			if g.keys.has(KEY_W): key(KEY_W,false)
			if breaks<=trial.stage:
				breaks += 1
				check(trial.pad_for(g.hero.position)==1<<direction and g.duo.bot.seal==1-direction,"complementary seals at stage %d" % breaks)
			if trial.boss.hp<trial.boss.max_hp: assisted = true
			face(trial.boss.center())
			if assisted and not g.fire: button(true)
		else:
			if g.fire: button(false)
			direction = 1-trial.stage%2
			var pad := trial.pad_at(direction)
			var waypoint := g.arena.route(g.pos,pad)
			face(g.world.point(waypoint,1.59))
			var walk := g.pos.distance_to(pad)>.5
			if walk!=g.keys.has(KEY_W): key(KEY_W,walk)
		await physics_frame
		if g.duo.partner.position.distance_to(mate)>.14: walked = false
	key(KEY_W,false)
	button(false)
	check(walked and visible_storm and assisted,"partner walks around cover, faces the boss and lands the first hit")
	check(breaks==3 and g.mode==Game.Mode.WIN and trial.boss.hp==0.,"three real cooperative breaks and a win without injecting damage")
	print("AI TRIAL elapsed=",g.arena.elapsed," hp=",g.hp," stage=",trial.stage," player=",g.pos," partner=",g.duo.partner.position)
	await capture("bot-result")

func test_partner():
	var initial := g.pos
	var prior := g.duel
	tap(KEY_O)
	click_at(g.hud.lobby_button(4))
	check(g.arena.difficulty==3 and g.mode==Game.Mode.LOBBY,"lobby offers expert solo challenge")
	await capture("bot-lobby")
	click_at(g.hud.lobby_button(3))
	var link := g.duo
	check(link.active and link.bot!=null and not link.hosting and not link.peer and link.partner.runner!=g.hero.runner,"offline AI uses the other runner and no network peer")
	if not link.bot: return
	var trial := link.trial
	check(trial.countdown<4.2 and not g.hud.address.visible,"expert storm arrives earlier and address loses focus")
	await step(78)
	check(trial.occupied==2 and trial.fill==0. and g.target()==trial.pad_at(0),"AI chooses the other seal and cannot break the shield alone")
	await capture("partner")
	tap(KEY_ESCAPE)
	var frozen := g.arena.elapsed
	var partner := link.partner.position
	await step(20)
	check(g.mode==Game.Mode.PAUSE and g.arena.elapsed==frozen and partner==link.partner.position,"pause freezes bot and trial together")
	tap(KEY_ESCAPE)
	await step(145)
	check(g.hp==Trial.HEALTH-16. and not trial.open and trial.boss.hp==trial.boss.max_hp,"AI dodges locked thunder while an idle player takes damage")
	tap(KEY_8)
	button(true)
	await step(3)
	button(false)
	check(g.duel.wards.size()==1,"offline ward is placed only once")
	g.arena.elapsed = Trial.LIMIT-.01
	await step(2)
	check(g.mode==Game.Mode.DOWN,"offline timeout ends play")
	tap(KEY_ENTER)
	check(link.trial!=trial and link.trial.stage==0 and g.hp==Trial.HEALTH and g.duel.wards.is_empty(),"retry rebuilds the trial with fresh AI state")
	await play_trial()
	tap(KEY_TAB)
	check(not link.active and not link.bot and not link.peer and not g.arena.visible and g.duel==prior and g.pos==initial,"exit releases the AI and restores the original campaign")
	tap(KEY_O)
	tap(KEY_H)
	check(link.peer!=null and link.hosting and not link.bot,"a local host can still open a room")
	tap(KEY_A)
	check(link.bot!=null and link.active and not link.peer and not link.hosting,"waiting host can switch to offline play by keyboard")
	tap(KEY_TAB)
	tap(KEY_O)
	tap(KEY_A)
	check(link.bot!=null and g.mode==Game.Mode.PLAY,"O then A starts directly without a lobby wait")
	tap(KEY_TAB)

func play_bots():
	var args := OS.get_cmdline_user_args()
	if DisplayServer.get_name()!="headless" and not args.is_empty(): directory = args[0]
	AudioServer.set_bus_mute(0,true)
	g = Scene.instantiate()
	g.headless_test = true
	g.progress.path = "user://bots-%d-%d.cfg" % [OS.get_process_id(),Time.get_ticks_usec()]
	check(g.progress.save()==OK,"seed isolated campaign")
	var original := FileAccess.get_file_as_bytes(g.progress.path)
	root.add_child(g)
	current_scene = g
	await step(4)
	await test_squads()
	await test_partner()
	check(original==FileAccess.get_file_as_bytes(g.progress.path),"bot options and trial results leave campaign progress unchanged")
	print("BOTS ",checks-errors,"/",checks," checks passed; failures=",errors)
	quit(1 if errors else 0)
