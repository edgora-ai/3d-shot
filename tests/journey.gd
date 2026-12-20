extends SceneTree

const Game = preload("res://game.gd")
const Island = preload("res://island.gd")
const Scene = preload("res://main.tscn")
var g: Game
var failures := 0

func _initialize():
	journey.call_deferred()

func expect(condition: bool, label: String):
	if not condition:
		printerr("FAIL: ",label)
		failures += 1
	else: print("PASS: ",label)

func key(code: Key, down: bool):
	var e := InputEventKey.new()
	e.keycode = code
	e.pressed = down
	root.push_input(e)

func tap(code: Key):
	key(code,true)
	key(code,false)

func button(pressed: bool, id := MOUSE_BUTTON_LEFT):
	var e := InputEventMouseButton.new()
	e.button_index = id
	e.pressed = pressed
	root.push_input(e)

func aim_at(target: Vector3):
	var flat := Vector2(target.x,target.z)-g.pos
	var angle := atan2(-flat.x,-flat.y)
	var elevation := atan2(target.y-g.altitude-1.55,flat.length())
	var e := InputEventMouseMotion.new()
	e.screen_relative = Vector2(wrapf(g.yaw-angle,-PI,PI),g.pitch-elevation)/(g.sensitivity*.61)
	e.relative = e.screen_relative
	root.push_input(e,true)

func journey():
	g = Scene.instantiate()
	g.headless_test = true
	g.progress.path = "user://journey-%d-%d.cfg" % [OS.get_process_id(),Time.get_ticks_usec()]
	root.add_child(g)
	current_scene = g
	await physics_frame
	tap(KEY_ENTER)
	tap(KEY_E)
	tap(KEY_R)
	var track := g.world.track
	var length := track.get_baked_length()
	var min_height := INF
	var blockers := 0
	for i in ceili(length):
		var pt := track.sample_baked(i)
		min_height = minf(min_height,g.world.height(pt))
		if g.world.blocked(pt,g.world.height(pt)+.24,1.16): blockers += 1
	expect(blockers==0 and min_height>Island.SEA,"circuit clearance every metre: %d obstacles, %.2f m minimum" % [blockers,min_height])
	var travelled := 0.
	var error := 0.
	var prev := g.pos
	var idle := 0
	var wrong_way := false
	for i in 26000:
		if not g.racing: break
		var offset := track.get_closest_offset(g.pos)
		var ahead := track.sample_baked(fposmod(offset+18.,length))
		var v := ahead-g.pos
		var turn := wrapf(atan2(-v.x,-v.y)-g.car.yaw-g.car.slip,-PI,PI)
		key(KEY_W,g.car.speed<36.)
		key(KEY_A,turn>.017)
		key(KEY_D,turn<-.017)
		await physics_frame
		wrong_way = wrong_way or g.wrong_way()
		var delta := g.pos.distance_to(prev)
		travelled += delta
		prev = g.pos
		error = maxf(error,g.pos.distance_to(track.get_closest_point(g.pos)))
		idle = idle+1 if delta<.04 else 0
		if idle>90 or error>20. or g.mode!=Game.Mode.PLAY: break
	print("DRIVE distance=%.1f m, gate=%d, time=%.2f s, max lateral error=%.2f m, position=" % [travelled,g.gate,g.lap_time,error],g.pos)
	expect(not g.racing and g.gate==30 and travelled>length*.97 and g.progress.best>85.,"continuous circuit via steering keys only")
	expect(not wrong_way,"no false wrong-way prompts through the full circuit")
	for k in [KEY_W,KEY_A,KEY_D]: key(k,false)
	key(KEY_SPACE,true)
	for i in 67: await physics_frame
	key(KEY_SPACE,false)
	tap(KEY_E)
	expect(not g.driving,"exit after braking")
	var used := {}
	for id in Island.SITES.size():
		var attempts := 0
		while g.duel.remaining(id)>0 and attempts<14:
			var foe: Node3D
			for target in g.duel.foes:
				if target.site==id:
					foe = target
					break
			if not is_instance_valid(foe): break
			var loadout: int = [3,4,5,1,2,0][(id*3+attempts)%6]
			if attempts>=6: loadout = 5
			var melee := loadout in [0,2]
			var spot: Vector2 = foe.flat()+Vector2(0.,2. if melee else 8.)
			if g.world.blocked(spot,g.world.height(spot),.35): spot = foe.flat()+Vector2(0.,-4.)
			g.relocate(spot)
			tap(KEY_1+loadout)
			button(true,MOUSE_BUTTON_RIGHT)
			var prior: float = foe.hp
			for i in 12:
				aim_at(foe.center())
				await physics_frame
			if OS.get_cmdline_user_args().has("--report"):
				var ray: Vector3 = foe.center()-g.camera.global_position
				var dir := -g.camera.global_basis.z
				var stop := g.duel.terrain_hit(g.camera.global_position,dir,146.)
				print("FOE ",id," weapon=",g.hero.selected," hp=",prior," angle=",g.yaw," pitch=",g.pitch," depth=",ray.dot(dir)," stop=",stop," miss=",(ray-dir*ray.dot(dir)).length()," pos=",g.pos," to=",foe.flat()," wet=",g.swimming," mode=",g.mode)
			button(true)
			for i in (62 if loadout==1 else 108):
				if not is_instance_valid(foe) or g.mode==Game.Mode.DOWN: break
				aim_at(foe.center())
				await physics_frame
			button(false)
			button(false,MOUSE_BUTTON_RIGHT)
			for i in 19: await physics_frame
			if not is_instance_valid(foe) or foe.hp<prior: used[loadout] = prior
			if g.mode==Game.Mode.DOWN: tap(KEY_ENTER)
			attempts += 1
		g.relocate(Island.SITES[id])
		tap(KEY_E)
		expect(id in g.progress.lit,"attack and clear %s; attempts=%d" % [Island.NAMES[id],attempts])
	expect(used.size()==6,"damage confirmed via 6 input loadouts: "+str(used.keys()))
	expect(g.mode==Game.Mode.WIN,"reach finale without injected damage")
	print("TEST_SAVE=",ProjectSettings.globalize_path(g.progress.path))
	print("JOURNEY failures=",failures)
	quit(1 if failures else 0)
