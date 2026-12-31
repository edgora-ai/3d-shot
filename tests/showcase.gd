extends "res://tests/session.gd"

var frame := 0
var sample_frames := 180

func _initialize():
	showcase.call_deferred()

func take(count: int):
	for i in count:
		await RenderingServer.frame_post_draw
		var path := directory.path_join("frame-%04d.jpg" % frame)
		if FileAccess.file_exists(path) or root.get_texture().get_image().save_jpg(path,.94)!=OK:
			push_error("Cannot capture "+path)
			quit(1)
			return
		frame += 1

func record():
	await take(96)
	tap(KEY_ENTER)
	tap(KEY_H)
	await take(20)
	key(KEY_A)
	await take(21)
	key(KEY_SHIFT)
	await take(23)
	key(KEY_W)
	await take(15)
	key(KEY_A,false)
	await take(30)
	key(KEY_SPACE)
	await take(48)
	check(g.gliding and g.hero.wingspan>.87,"jump into glide")
	await take(89)
	key(KEY_SPACE,false)
	key(KEY_SHIFT,false)
	key(KEY_W,false)
	await take(70)
	check(g.grounded and g.hero.flight<.05,"land and settle")
	tap(KEY_G)
	await take(34)
	button(true)
	await take(51)
	button(false)
	tap(KEY_1)
	key(KEY_W)
	await take(35)
	button(true)
	await take(39)
	key(KEY_W,false)
	button(false)
	tap(KEY_TAB)
	tap(KEY_J)
	await take(29)
	key(KEY_W)
	await take(40)
	key(KEY_W,false)
	tap(KEY_F)
	await take(53)
	check(g.arena.visible and g.duel.foes.size()==1 and g.duel.foes[0].hp<g.duel.foes[0].max_hp,"wind burst connects in boss arena")
	print("CAPTURE ",frame," frames; failures=",errors)

func sample(label: String):
	g.set_process_input(false)
	for i in 35: await RenderingServer.frame_post_draw
	var intervals := PackedFloat64Array()
	var start := Time.get_ticks_usec()
	var prev := start
	for index in sample_frames:
		await RenderingServer.frame_post_draw
		var now := Time.get_ticks_usec()
		intervals.append((now-prev)*.001)
		prev = now
	intervals.sort()
	var fps := intervals.size()*1000000./(prev-start)
	var median := intervals[floori(sample_frames*.5)]
	var p95 := intervals[ceili(sample_frames*.95)-1]
	print("RENDER %s %s: %.1f fps / median %.2fms / p95 %.2fms / %d draws / %d primitives" % [label,root.size,fps,median,p95,Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)])
	check(g.mode==Game.Mode.PLAY,"sample finished during active play: "+label)
	g.set_process_input(true)

func showcase():
	if DisplayServer.get_name()=="headless":
		printerr("Native window required")
		quit(1)
		return
	AudioServer.set_bus_mute(0,true)
	g = Scene.instantiate()
	g.headless_test = true
	g.progress.path = "user://showcase-%d-%d.cfg" % [OS.get_process_id(),Time.get_ticks_usec()]
	root.add_child(g)
	current_scene = g
	await step(6)
	var args := OS.get_cmdline_user_args()
	if not args.is_empty() and args[0]!="--sustained":
		directory = args[0]
		await record()
	else:
		if "--sustained" in args: sample_frames = 720
		print("SAMPLE frames=",sample_frames)
		tap(KEY_ENTER)
		await sample("field/full")
		tap(KEY_L)
		await sample("field/fast")
		tap(KEY_L)
		check(not g.performance_mode,"graphics mode restored")
		tap(KEY_F3)
		tap(KEY_F3)
		tap(KEY_G)
		check(g.duel.foes.size()==10 and g.duel.allies.size()==9,"start a 10v10 arena sample")
		await sample("squad10/full")
		tap(KEY_L)
		await sample("squad10/fast")
		tap(KEY_L)
		tap(KEY_TAB)
	tap(KEY_ESCAPE)
	await step(13)
	if is_instance_valid(g):
		g.queue_free()
		g = null
		await process_frame
		await process_frame
	quit(1 if errors else 0)
