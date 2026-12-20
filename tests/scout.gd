extends SceneTree

const Island = preload("res://island.gd")

func _initialize():
	scout.call_deferred()

func scout():
	var world := Island.new()
	root.add_child(world)
	var start := Time.get_ticks_msec()
	world.build()
	print("World built: ", Time.get_ticks_msec()-start, " ms, track: ",world.track.get_baked_length()," m. Spawn: ",world.point(Island.START))
	var cam := Camera3D.new()
	world.add_child(cam)
	cam.far = 3600.
	cam.near = .08
	cam.fov = 58.
	cam.position = world.point(Island.START)+Vector3(.64,2.32,4.29)
	cam.rotation.x = -.131
	var hero := preload("res://avatar.gd").new()
	world.add_child(hero)
	hero.position = world.point(Island.START)
	hero.animate(.15,0.,false,false,false,0.,0,0.,0.)
	var car := preload("res://vehicle.gd").new()
	world.add_child(car)
	car.park(world,Island.START+Vector2(5.68,-4.55),.24)
	for i in Island.SITES.size():
		print(Island.NAMES[i]," ",world.point(Island.SITES[i]))
	if DisplayServer.get_name()!="headless":
		for i in 14:
			world.tick(1./60.)
			await RenderingServer.frame_post_draw
		var args := OS.get_cmdline_user_args()
		if not args.is_empty():
			var image := root.get_texture().get_image()
			print("Snapshot: ", error_string(image.save_png(args[0])))
		print("Draws: ",Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)," tri: ",Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
	quit()
