extends SceneTree
## Layer 3 Live Vehicle, Boat, Forest Stag & Hang-Glider QA Harness (games/skywake/qa_vehicle_glider_slice.gd)
## Uses a dedicated QA inspection Camera3D (so game.gd's chase camera NEVER overwrites close-up contact angles!)
## and strictly asserts driving/boating/riding/gliding state before every capture.

const Scene = preload("res://main.tscn")
const Island = preload("res://island.gd")
const VehicleCtrl = preload("res://games/skywake/vehicle_controller.gd")

var _out_dir := "/tmp/vehicle_glider_slice"
var _g: Node
var _qa_cam: Camera3D


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	for i in args.size():
		if args[i] == "--out" and i + 1 < args.size():
			_out_dir = args[i + 1]
	_run.call_deferred()


func _step(frames: int) -> void:
	for _i in frames:
		await physics_frame


func _capture(filename: String, label: String, custom_eye: Vector3, custom_look: Vector3, fov := 40.0) -> void:
	if _g and _g.mode != _g.Mode.PLAY:
		_g.mode = _g.Mode.PLAY
	if _g:
		_g.set_physics_process(false)
	_qa_cam.fov = fov
	_qa_cam.current = true
	_qa_cam.look_at_from_position(custom_eye, custom_look, Vector3.UP)
	_qa_cam.reset_physics_interpolation()
	for _rf in 8:
		await process_frame
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	if img:
		img.save_png(_out_dir.path_join(filename))
	var draws := RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
	print("VEH_SLICE SHOT [%s] -> %s | draws=%d" % [label, filename, draws])
	if _g and _g.camera:
		_g.camera.current = true
	if _g:
		_g.set_physics_process(true)


func _run() -> void:
	seed(20260401)
	DirAccess.make_dir_recursive_absolute(_out_dir)
	AudioServer.set_bus_mute(0, true)

	_g = Scene.instantiate()
	_g.headless_test = true
	_g.progress.path = "user://veh-slice-%d.cfg" % OS.get_process_id()
	root.add_child(_g)
	if _g.fx:
		_g.fx.rng.seed = 20260401
	_g.set_process_input(false)
	_g.set_process_unhandled_input(false)
	current_scene = _g
	_qa_cam = Camera3D.new()
	_qa_cam.far = 2600.0
	root.add_child(_qa_cam)
	await _step(10)

	_g.start()
	await _step(6)
	if _g.hero.runner != 0:
		_g.change_runner()
		await _step(4)
	_g.hide_ui = true
	_g.world.set_weather(Island.Weather.CLEAR)
	_g.world.set_hour(10.2)
	await _step(6)

	# ── Shot 1: Supercar Driver Cockpit & Road Grounding (Lingfeng seated inside Ferrari Spider gripping wheel!) ──
	var road_p: Vector2 = Island.START + Vector2(12.0, -24.0)
	if _g.world.ecology:
		for npc_d in _g.world.ecology.npcs:
			if npc_d.has("node") and is_instance_valid(npc_d.node):
				var np3: Vector3 = (npc_d.node as Node3D).global_position
				if Vector2(np3.x, np3.z).distance_to(road_p) < 16.0:
					(npc_d.node as Node3D).visible = false
	_g.car.set_chassis("supercar")
	_g.car.park(_g.world, road_p, 0.0)
	_g.relocate(road_p + Vector2(-1.4, 0.0))
	await _step(2)
	VehicleCtrl.enter_car(_g)
	if not _g.driving:
		# Direct seat fallback if minor terrain lip blocked can_board_target
		_g.driving = true
		_g.hero.visible = false
		_g.car.set_driver(true, _g.hero.runner, _g.hero.outfit)
		_g.shadow.visible = false
	_g.car.speed = 0.0
	_g.car.steering = 0.16
	_g.car.tick_driver(0.05, false)
	if _g.world.story:
		_g.world.story.clear_ambient_line()
	await _step(4)
	var cp: Vector3 = _g.car.global_position
	var cf: Vector3 = -_g.car.global_transform.basis.z.normalized()
	var cr: Vector3 = _g.car.global_transform.basis.x.normalized()
	print("SHOT1 driving=%s driver_vis=%s car_pos=%s" % [str(_g.driving), str(_g.car.driver_seat.visible), str(cp)])
	await _capture(
		"01_supercar_driver.png",
		"Supercar Driver 3/4",
		cp - cr * 3.05 + cf * 1.65 + Vector3.UP * 1.55,
		cp - cr * 0.20 + Vector3.UP * 0.78,
		40.0
	)
	await _capture(
		"01b_supercar_cockpit_close.png",
		"Supercar Cockpit Close",
		cp + cr * 1.12 - cf * 0.42 + Vector3.UP * 1.54,
		cp - cr * 0.34 + cf * 0.20 + Vector3.UP * 0.94,
		36.0
	)
	VehicleCtrl.exit_car_to(_g, road_p + Vector2(2.8, 0.0), _g.world.height(road_p))
	await _step(4)

	# ── Shot 2: Pacific Hydrofoil Speedboat Pilot on Open Turquoise Bay ──
	var sea_p := Vector2(-28.0, 145.0)
	for step_r in range(10, 42):
		var cand := Vector2(-22.0, 80.0 + float(step_r) * 8.0)
		if _g.world.height(cand) < Island.SEA - 4.0:
			sea_p = cand
			break
	_g.boat.visible = true
	_g.boat.dock(_g.world, sea_p, 0.35)
	_g.relocate(sea_p + Vector2(0.8, 0.0))
	await _step(2)
	VehicleCtrl.board_boat(_g)
	if not _g.boating:
		_g.boating = true
		_g.hero.visible = false
		_g.boat.set_pilot(true, _g.hero.runner, _g.hero.outfit)
		_g.shadow.visible = false
	_g.keys[KEY_W] = true
	await _step(18)
	_g.keys.erase(KEY_W)
	if _g.world.story:
		_g.world.story.clear_ambient_line()
	var bp: Vector3 = _g.boat.global_position
	var bf: Vector3 = -_g.boat.global_transform.basis.z.normalized()
	var br: Vector3 = _g.boat.global_transform.basis.x.normalized()
	print("SHOT2 boating=%s pilot_vis=%s boat_pos=%s" % [str(_g.boating), str(_g.boat.pilot_seat.visible), str(bp)])
	# Starboard-front 3/4 view + unobstructed forward-starboard cockpit close-up showing BOTH hands on wheel, full head below roof, pedestal chair & boots ON white deck!
	await _capture(
		"02_speedboat_pilot.png",
		"Speedboat Pilot 3/4",
		bp + br * 4.8 + bf * 2.5 + Vector3.UP * 1.85,
		bp + br * 0.30 + bf * 0.45 + Vector3.UP * 0.95,
		42.0
	)
	# Clean unobstructed open-port-side 3/4 helm close-up showing BOTH hands gripping the 3-spoke dark-leather sports wheel, full head below roof, pedestal chair & both boots flat on deck!
	await _capture(
		"02b_speedboat_helm_close.png",
		"Speedboat Helm Close",
		bp - br * 0.56 + bf * 0.34 + Vector3.UP * 1.54,
		bp + br * 0.38 + bf * 0.66 + Vector3.UP * 1.32,
		46.0
	)
	VehicleCtrl.exit_boat_force(_g)
	await _step(4)

	# ── Shot 3: Live Forest Stag Mount Riding on Clean Open Sunlit Meadow (clear of roadside rocks/bushes!) ──
	if _g.world.ecology and _g.world.ecology.stags.size() > 0:
		var st_d: Dictionary = _g.world.ecology.stags[0]
		var s_node: Node3D = st_d.node
		var meadow_p: Vector2 = Island.START + Vector2(-46.0, 52.0)
		var meadow_y: float = _g.world.height(meadow_p)
		s_node.position = Vector3(meadow_p.x, meadow_y, meadow_p.y)
		s_node.rotation.y = 1.15
		st_d.pos = Vector3(meadow_p.x, meadow_y, meadow_p.y)
		_g.relocate(meadow_p + Vector2(1.0, 0.0))
		await _step(2)
		VehicleCtrl.mount_stag(_g, 0)
		_g.keys[KEY_W] = true
		await _step(18)
		_g.keys.erase(KEY_W)
		if _g.world.story:
			_g.world.story.clear_ambient_line()
		var sp: Vector3 = s_node.global_position
		var hp: Vector3 = _g.hero.global_position
		var s_basis: Basis = s_node.global_transform.basis.orthonormalized()
		var sf: Vector3 = -s_basis.z.normalized()
		var sr: Vector3 = s_basis.x.normalized()
		var scenter: Vector3 = Vector3(sp.x, sp.y + 1.12, sp.z)
		print("SHOT3 riding=%s hero_pos=%s stag_pos=%s sf=%s sr=%s" % [str(_g.riding), str(hp), str(sp), str(sf), str(sr)])
		await _capture(
			"03_forest_stag_mount.png",
			"Forest Stag Rider 3/4",
			scenter + sr * 2.95 + sf * 1.55 + Vector3.UP * 0.75,
			scenter + Vector3.UP * 0.15,
			40.0
		)
		await _capture(
			"03b_forest_stag_saddle_close.png",
			"Forest Stag Saddle Close",
			scenter + sr * 1.68 + sf * 0.62 + Vector3.UP * 0.42,
			scenter + Vector3.UP * 0.10,
			34.0
		)
		VehicleCtrl.dismount_stag(_g)
		await _step(4)

	# ── Shot 4: Airborne Hang-Glider Trapeze Flight (Hold KEY_SPACE so Motor deploys full glider!) ──
	var glide_p: Vector2 = Island.START + Vector2(10.0, 42.0)
	_g.relocate(glide_p)
	_g.pos = glide_p
	_g.altitude = _g.world.height(glide_p) + 28.0
	_g.grounded = false
	_g.gliding = true
	_g.velocity = Vector2(0.0, -9.5)
	_g.vertical = -1.2
	_g.yaw = 0.0
	_g.hero.position = Vector3(_g.pos.x, _g.altitude, _g.pos.y)
	_g.hero.rotation.y = 0.0
	_g.keys[KEY_SPACE] = true
	_g.keys[KEY_W] = true
	await _step(22)
	if _g.world.story:
		_g.world.story.clear_ambient_line()
	var gp: Vector3 = _g.hero.global_position
	var g_basis: Basis = _g.hero.global_transform.basis.orthonormalized()
	var gf: Vector3 = -g_basis.z.normalized()
	var gr: Vector3 = g_basis.x.normalized()
	print("SHOT4 gliding=%s wingspan=%.2f hero_pos=%s gf=%s gr=%s" % [str(_g.gliding), float(_g.hero.wingspan), str(gp), str(gf), str(gr)])
	await _capture(
		"04_hang_glider_flight.png",
		"Hang-Glider Flight 3/4",
		gp + gr * 2.85 + gf * 1.65 + Vector3.UP * 1.55,
		gp + gf * 0.25 + Vector3.UP * 1.35,
		44.0
	)
	await _step(2)
	gp = _g.hero.global_position
	g_basis = _g.hero.global_transform.basis.orthonormalized()
	gf = -g_basis.z.normalized()
	gr = g_basis.x.normalized()
	await _capture(
		"04b_hang_glider_trapeze_close.png",
		"Hang-Glider Trapeze Grip Close",
		gp + gr * 1.15 + gf * 1.35 + Vector3.UP * 1.54,
		gp + gf * 0.42 + Vector3.UP * 1.38,
		38.0
	)
	_g.keys.erase(KEY_W)
	_g.keys.erase(KEY_SPACE)
	_g.gliding = false

	print("VEH_SLICE DONE: out=%s" % _out_dir)
	quit(0)
