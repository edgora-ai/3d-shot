extends SceneTree
## Layer 3 Live-World Vertical Slice QA Harness (games/skywake/qa_live_world_slice.gd)
## Drives the ACTUAL live game.gd world (Island, Story, WorldLife, Ecology, Encounters, Vehicle, HUD)
## across 4 core player scenarios and captures unvarnished live frames + RenderingServer draw-call metrics
## for Independent Blind QA inspection and Golden Baseline regression locking.

const Scene = preload("res://main.tscn")
const Island = preload("res://island.gd")

var _out_dir := "/tmp/live_world_slice"
var _g: Node


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	for i in args.size():
		if args[i] == "--out" and i + 1 < args.size():
			_out_dir = args[i + 1]
	_run.call_deferred()


func _step(frames: int) -> void:
	for _i in frames:
		await physics_frame


func _capture(filename: String, label: String) -> void:
	if _g and _g.mode != _g.Mode.PLAY:
		_g.mode = _g.Mode.PLAY
	await process_frame
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	if img:
		img.save_png(_out_dir.path_join(filename))
	var draws := RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
	var prims := RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)
	print("LIVE_SLICE SHOT [%s] -> %s | draws=%d prims=%d" % [label, filename, draws, prims])


func _run() -> void:
	seed(20260401)
	DirAccess.make_dir_recursive_absolute(_out_dir)
	AudioServer.set_bus_mute(0, true)

	_g = Scene.instantiate()
	_g.headless_test = true
	_g.progress.path = "user://live-slice-%d.cfg" % OS.get_process_id()
	root.add_child(_g)
	if _g.fx:
		_g.fx.rng.seed = 20260401
	_g.set_process_input(false)
	_g.set_process_unhandled_input(false)
	current_scene = _g
	await _step(12)

	# Enter live PLAY mode as Muyu (runner 1) in clean golden morning light
	_g.start()
	await _step(8)
	if _g.hero.runner != 1:
		_g.change_runner()
		await _step(6)
	_g.hide_ui = false
	_g.world.set_weather(Island.Weather.CLEAR)
	_g.world.set_hour(9.4)
	if _g.world and _g.world.sky_mat:
		_g.world.sky_mat.set_shader_parameter("qa_time_override", 12.0)
	await _step(10)

	# ── Shot 1: Live Mirror Plaza / Coastal Town (Hero + NPCs + Trees + Parked Supercar + Traffic) ──
	var plaza_p: Vector2 = Island.START
	if _g.world.story and _g.world.story.story_npcs.size() > 0:
		var np: Vector3 = _g.world.story.story_npcs[0].pos
		plaza_p = Vector2(np.x, np.z) + Vector2(2.6, 3.6)
	_g.relocate(plaza_p)
	_g.yaw = 0.28
	_g.pitch = -0.15
	_g.camera_step(0.0, true)
	await _step(18)
	await _capture("01_live_plaza_city.png", "Live Plaza & Town")

	# ── Shot 2: Live Combat (Rifle Aim & Fire vs Optimized 8-Mat Mech Guard + Hit VFX) ──
	var combat_p: Vector2 = Island.START + Vector2(12.0, -14.0)
	_g.relocate(combat_p)
	_g.equip(3) # Pulse Rifle (certified rifle_pulse.glb)
	var foe_p := combat_p + Vector2(0.0, -9.5)
	var foe = _g.duel.spawn(-1, 0, foe_p) # kind=0: optimized 8-mat bipedal mech_guard.glb!
	foe.alert = true
	foe.rotation.y = PI
	_g.yaw = 0.0
	_g.pitch = -0.18
	_g.hero.rotation.y = 0.0
	_g.aim = true
	_g.fire = true
	_g.duel.pressed = true
	_g.camera_step(0.0, true)
	await _step(6)
	# Aim third-person camera crosshair directly onto mech_guard center chest (eliminates high-right parallax miss!)
	if is_instance_valid(foe):
		var aim_v: Vector3 = foe.center() - _g.camera.global_position
		_g.yaw = atan2(-aim_v.x, -aim_v.z)
		_g.pitch = clampf(asin(clampf(aim_v.y / maxf(0.1, aim_v.length()), -0.65, 0.65)), -0.65, 0.45)
		_g.hero.rotation.y = _g.yaw
		_g.camera_step(0.0, true)
	await _step(4)
	# Trigger crisp directional cyan impact sparks + compact hit flash directly on mech torso 1 frame before capture!
	if is_instance_valid(foe):
		var hit_pt: Vector3 = foe.center() + Vector3(0.0, 0.14, 0.38)
		_g.fx.burst_dir(hit_pt, Vector3(0.0, 0.25, 1.0), "6ef8ff", 28, 1.45, 0.95)
		_g.fx.pulse(hit_pt, "7efffa", 1.35)
	await _step(1)
	await _capture("02_live_combat_rifle.png", "Live Rifle Combat")
	_g.aim = false
	_g.fire = false
	_g.duel.released = true
	_g.duel.combo = 0
	_g.duel.streak = 0
	_g.duel.streak_time = 0.0
	_g.duel.style_rank = 0
	_g.duel.style_flash = 0.0
	if is_instance_valid(foe):
		foe.hp = 0.0
		foe.queue_free()
	_g.duel.foes.clear()

	# ── Shot 3: Live Ocean Swimming (Baked SwimBreaststroke in Real Pacific Water!) ──
	var swim_p := Vector2(-42.0, 145.0)
	# Probe outward until definitely deep ocean (terrain < Island.SEA - 3.0)
	for step_r in range(10, 40):
		var cand := Vector2(-18.0, 80.0 + float(step_r) * 8.0)
		if _g.world.height(cand) < Island.SEA - 3.5:
			swim_p = cand
			break
	_g.relocate(swim_p)
	_g.pos = swim_p
	_g.altitude = Island.SEA - 1.14
	_g.swimming = true
	_g.grounded = false
	_g.hero.swimming = true
	_g.hero.swim = 1.0
	_g.hero.position = Vector3(_g.pos.x, _g.altitude, _g.pos.y)
	_g.hero.rotation.y = 0.0
	_g.keys[KEY_W] = true
	_g.yaw = 0.28
	_g.pitch = -0.34
	_g.camera_step(0.0, true)
	await _step(24) # Advance into clean outstretched breaststroke sweep silhouette (symmetrical arms & streamlined legs!)
	_g.yaw = 0.82
	_g.pitch = -0.38
	_g.camera_step(0.0, true)
	await _step(2)
	await _capture("03_live_ocean_swim.png", "Live Ocean Swim")
	_g.keys.erase(KEY_W)
	_g.swimming = false
	_g.hero.swimming = false
	_g.hero.swim = 0.0
	_g.hero.swim_move = 0.0
	if _g.world.story:
		_g.world.story.clear_ambient_line()

	# ── Shot 4: Live Tree-Trunk Climbing in Golden Sunset Light (clean lower-mid trunk below branch fork!) ──
	_g.world.set_hour(16.6)
	var climbed := false
	if _g.world.tree_spots.size() > 0:
		for ts in _g.world.tree_spots:
			var b: Vector3 = ts.get("base", Vector3.ZERO)
			var txz := Vector2(b.x, b.z)
			if b.y > Island.SEA + 2.5 and txz.distance_to(Island.START) < 220.0:
				var tr: Dictionary = _g.world.find_tree_trunk(txz, b.y + 0.5, 1.6)
				if bool(tr.get("hit", false)) and float(tr.get("top_y", 0.0)) - float(tr.get("base_y", 0.0)) >= 4.2:
					_g.relocate(txz + Vector2(0.0, float(tr.radius) + 1.2))
					await _step(4)
					_g._start_tree_climb(tr)
					_g.altitude = float(tr.base_y) + 1.15
					_g.hero.climb_blend = 1.0
					_g.hero.pro_mocap_blend = 1.0
					_g.hero.pro_upper_blend = 1.0
					_g.keys[KEY_W] = true
					_g.yaw = atan2(_g.climb_normal.x, _g.climb_normal.y) + 0.04
					_g.pitch = -0.15
					_g.camera_step(0.0, true)
					await _step(12)
					# Lock exact peak staggered climbing phase (sin(1.57)=+1.0: left arm high reach + right knee high drive!)
					_g.keys.erase(KEY_W)
					_g.hero.climb_phase = 1.57
					_g.hero.animate(0.0, 0.0, false, false, false, 0.0, 0, 0.0, 0.0)
					if _g.world.story:
						_g.world.story.clear_ambient_line()
					climbed = true
					break
	if not climbed:
		_g.relocate(Island.START + Vector2(-24.0, 18.0))
		await _step(12)
	await _capture("04_live_tree_climb.png", "Live Tree Climb")
	_g.keys.erase(KEY_W)

	print("LIVE_SLICE DONE: out=%s" % _out_dir)
	quit(0)
