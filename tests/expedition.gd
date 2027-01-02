extends "res://tests/session.gd"

const Arena = preload("res://arena.gd")
const Field = preload("res://games/arena_coop/expedition.gd")
const Pilot = preload("res://pilot.gd")

func _initialize():
	exercise.call_deferred()

func start_round(rule: int, size: int) -> Field:
	g.arena.team_size = size
	g.open_lobby(true)
	g.party.kind = rule
	g.party.host()
	for index in range(1,mini(4,g.party.capacity())):
		g.party.add_player(index+1,Vector4i(index%2,index%3,0,0))
	g.party.begin()
	return g.party.field

func exercise():
	g = Scene.instantiate()
	g.headless_test = true
	g.progress.path = "user://expedition-%d-%d.cfg" % [OS.get_process_id(),Time.get_ticks_usec()]
	root.add_child(g)
	current_scene = g
	await step(3)
	g.set_physics_process(false)
	tap(KEY_ENTER)
	var original := g.progress
	for size in Arena.SIZES:
		for rule in [Field.Kind.ALLIES,Field.Kind.VERSUS]:
			var field := start_round(rule,size)
			var count := field.units.filter(func(member): return member.side==0).size()
			check(count==size and field.units.size()==2*size and field.actors.size()==g.party.capacity(),"balanced %s %dv%d" % [Field.LABELS[rule],size,size])
			var copy := Pilot.new()
			var state := field.snapshot()
			copy.unpack(state,Field.HEADER)
			check(copy.feet().distance_to(field.local.feet())<.001 and state.size()*4<1100,"bounded snapshot with matching pilot state")
			if size==5 and rule==Field.Kind.VERSUS: test_combat(field)
			if size==10 and rule==Field.Kind.ALLIES:
				field.elapsed = Field.LIMIT-.01
				field.advance(.02)
				check(field.result==Field.DRAW,"a tie at the time limit ends the match")
			if size==3 and rule==Field.Kind.VERSUS:
				field.scores[1] = 2
				field.elapsed = Field.LIMIT-.01
				field.advance(.02)
				check(field.result==1,"higher score wins at the time limit")
			g.party.leave("test end")
			await process_frame
	var world := start_round(Field.Kind.WORLD,3)
	test_world(world)
	g.party.leave("test end")
	check(g.progress==original and not FileAccess.file_exists(original.path) and not g.party.peer,"all sessions close without creating a campaign save")
	print("EXPEDITION ",checks-errors,"/",checks)
	quit(1 if errors else 0)

func test_combat(field: Field):
	var player := field.local
	var rival := field.actors[1]
	var friend := field.actors[2]
	friend.protection = 0.
	check(field.damage(player,friend,50.)==0. and friend.hp==Pilot.LIFE,"friendly fire is ignored")
	check(field.damage(player,rival,50.)==0.,"initial spawn protection")
	rival.protection = 0.
	g.duel.place_ward(rival.feet(),player.side)
	check(field.damage(player,rival,20.)==20.,"enemy cannot borrow the opposing ward")
	g.duel.place_ward(rival.feet(),rival.side)
	check(field.damage(player,rival,20.)==0.,"the same side is protected")
	g.duel.update_wards(3.)
	field.damage(player,rival,300.)
	field.damage(player,rival,300.)
	check(field.scores==[1,0] and player.kills==1 and rival.respawn==Field.REBIRTH,"one elimination, one point, one respawn")
	rival.advance(2.97,field)
	check(rival.hp==0.,"no early respawn")
	rival.advance(.04,field)
	check(rival.hp==Pilot.LIFE and rival.pos==rival.home and rival.protection>0.,"respawn protected at team start")
	field.act(player,g.duel.Order.FOCUS)
	field.advance(1./60.)
	var marked: int = field.focus_ids[player.side]
	check(marked>=0 and field.units[marked].side!=player.side,"focus selects an opponent")
	var enemy = field.bots.back()
	field.damage(player,enemy,1000.)
	field.elapsed += Field.REBIRTH
	field.advance(1./60.)
	check(enemy.hp==enemy.max_hp and not field.revive.has(enemy),"the bot respawn queue drains")
	field.scores[0] = field.limit-1
	field.damage(player,enemy,1000.)
	check(field.result==0 and field.damage(rival,player,1000.)==0.,"first to target locks the final score")

func test_world(field: Field):
	var player := field.local
	var mate := field.actors[1]
	var guard := field.bots[0]
	field.act(player,1)
	check(player.pos==Island.START,"cannot fast travel to a locked site")
	player.place(g.world,Island.SITES[0]+Vector2.DOWN*4.)
	field.act(player,-1)
	check(field.lit==0,"tower needs all guardians defeated")
	player.protection = 0.
	field.damage(guard,player,14.)
	tap(KEY_M)
	tap(KEY_HOME)
	check(g.mode==Game.Mode.MAP and player.recovery==5.,"blocked travel leaves the map open")
	field.act(player,0)
	check(player.pos!=Island.START,"authority enforces the travel recovery window")
	player.recovery = 0.
	tap(KEY_HOME)
	check(g.mode==Game.Mode.PLAY and player.pos==Island.START,"fast travel resumes after recovery")
	mate.place(g.world,Island.START+Vector2.RIGHT*12.)
	mate.substitute = true
	field.assist(mate)
	check(mate.direction.x<0.,"a roaming substitute stays with nearby players instead of wandering to a distant island")
	player.protection = 0.
	field.damage(guard,player,500.)
	check(field.scores==[0,0] and player.respawn>0.,"co-op deaths do not award arena points")
