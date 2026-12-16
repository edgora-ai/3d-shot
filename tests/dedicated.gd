extends "res://tests/session.gd"

func _initialize():
	exercise.call_deferred()

func exercise():
	var start := Time.get_ticks_usec()
	g = Scene.instantiate()
	g.progress.path = "user://server-%d-%d.cfg" % [OS.get_process_id(),start]
	root.add_child(g)
	current_scene = g
	g.set_physics_process(false)
	var link := g.party
	if not link.dedicated or not link.peer:
		printerr("A free loopback port and --headless -- --match-server pvp|world are required")
		quit(1)
		return
	var ready := Time.get_ticks_usec()-start
	var roaming := link.kind==link.Field.Kind.WORLD
	var waiting := get_node_count()
	print("SERVER ",link.RULES[link.kind]," ready_us=",ready," nodes=",waiting," static_bytes=",Performance.get_monitor(Performance.MEMORY_STATIC))
	check(not g.hero and not g.car and not g.hud and not g.sound and not g.camera,"dedicated mode does not construct player-only nodes")
	check(roaming or g.world.heights.is_empty(),"arena-only matchmaking skips island terrain")
	for serial in range(1,4):
		link.add_player(10,Vector4i.ZERO)
		link.add_player(11,Vector4i.ONE)
		link.begin()
		var field := link.field
		var player := field.actors[0]
		check(link.active and link.serial==serial and not field.local and field.actors.size()==2,"dedicated seats for round %d" % serial)
		check(field.bots.all(func(bot): return not bot.shell),"server bots do not construct visual rigs")
		if roaming:
			check(g.world.footing(Island.START)>Island.SEA and g.world.blocked(Island.SITES[0]+Vector2(7,-4),0.,.32),"island height and tower obstacles are present")
			field.apply_towers(1)
			field.act(player,1)
			check(player.pos.distance_to(Island.SITES[0])<6.,"server accepts travel to a lit tower")
		else:
			check(g.arena.corners.size()==16 and g.world.footing(g.arena.CENTER+g.arena.COVER[0],.32)==g.arena.FLOOR+g.arena.TOP,"cover and pathfinding are present")
		field.cast(player,Game.Avatar.BELL)
		check(g.duel.ward_remaining(player.feet(),player.side)>2.,"server retains authoritative ward protection")
		var timings := PackedInt64Array()
		for tick in 360:
			var before := Time.get_ticks_usec()
			link.tick(1./60.)
			timings.append(Time.get_ticks_usec()-before)
		timings.sort()
		print("SIM round=",serial," median_us=",timings[180]," p95_us=",timings[341]," nodes=",get_node_count()," bytes=",field.snapshot().size()*4)
		check(g.duel.wards.is_empty() and field.elapsed>5.9,"simulation advances and wards expire without rendering")
		link.reset_queue()
		await process_frame
		await process_frame
		check(not link.active and link.profiles.is_empty() and get_node_count()==waiting,"all per-round nodes are freed before reuse")
	check(not FileAccess.file_exists(g.progress.path) and not FileAccess.file_exists(g.preferences_path()),"server does not write local player data")
	link.stop()
	print("DEDICATED ",checks-errors,"/",checks)
	quit(1 if errors else 0)
