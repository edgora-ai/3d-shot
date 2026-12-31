extends SceneTree
## Layer 3 Live NPC Interaction & Melee Combat Slice QA Harness (games/skywake/qa_npc_melee_slice.gd)
## Captures 4 live-world interaction/combat scenes (wide HUD-visible + HUD-free close-up contact/expression views)
## on flat sunlit Mirror City plazas & Windbell Café terrace for Independent Blind QA and Golden Baseline locking:
##   1. Lingfeng Live Melee SlashCombo vs Sentinel (exact blade contact + hit sparks + stagger + HUD)
##   2. Citizen Gun-Aim Surrender Reaction (distinct civilian model + level aim + frontal 3/4 hands-up close-up)
##   3. Coastal Café Story NPC Dialogue Interaction (warm bent-elbow barista wave + full grounded boots + high-contrast UI)
##   4. Live Police / Wanted Response (2-star twin-cruiser pincer + visible deployed officer beside cruiser + Wanted HUD)

const Scene = preload("res://main.tscn")
const Island = preload("res://island.gd")

var _out_dir := "/tmp/npc_melee_slice"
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


func _clear_bystanders(center_xz: Vector2, keep_idx: int, radius := 24.0) -> void:
	if not _g or not _g.world or not _g.world.life:
		return
	for ci in _g.world.life.citizens.size():
		if ci == keep_idx:
			continue
		var cd: Dictionary = _g.world.life.citizens[ci]
		var cn: Node3D = cd.get("node", null)
		if is_instance_valid(cn) and Vector2(cn.position.x, cn.position.z).distance_to(center_xz) < radius:
			var away := center_xz + Vector2(36.0 + float(ci % 5) * 4.0, 28.0)
			cd.pos = away
			cn.position = Vector3(away.x, _g.world.height(away), away.y)
			cn.reset_physics_interpolation()


func _capture_cam(filename: String, label: String, eye: Vector3, look: Vector3, fov := 38.0, hide_hud := false) -> void:
	if _g and _g.mode != _g.Mode.PLAY:
		_g.mode = _g.Mode.PLAY
	if _g:
		_g.set_physics_process(false)
		if hide_hud and _g.hud:
			_g.hud.visible = false
	_qa_cam.fov = fov
	_qa_cam.current = true
	_qa_cam.look_at_from_position(eye, look, Vector3.UP)
	_qa_cam.reset_physics_interpolation()
	if _g and _g.hud and not hide_hud:
		_g.hud.queue_redraw()
		if _g.hud.get("markers") != null:
			_g.hud.markers.queue_redraw()
	for _rf in 5:
		await process_frame
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	if img:
		img.save_png(_out_dir.path_join(filename))
	var draws := RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
	print("NPC_SLICE SHOT [%s] -> %s | draws=%d" % [label, filename, draws])
	if _g:
		if _g.hud:
			_g.hud.visible = true
		if _g.camera:
			_g.camera.current = true
		_g.set_physics_process(true)


func _run() -> void:
	seed(20260401)
	DirAccess.make_dir_recursive_absolute(_out_dir)
	AudioServer.set_bus_mute(0, true)

	_g = Scene.instantiate()
	_g.headless_test = true
	_g.progress.path = "user://npc-slice-%d.cfg" % OS.get_process_id()
	root.add_child(_g)
	if _g.fx:
		_g.fx.rng.seed = 20260401
	_g.set_process_input(false)
	_g.set_process_unhandled_input(false)
	current_scene = _g
	_qa_cam = Camera3D.new()
	_qa_cam.far = 2600.0
	root.add_child(_qa_cam)
	await _step(12)

	_g.start()
	await _step(6)
	if _g.hero.runner != 0:
		_g.change_runner()
		await _step(4)
	_g.hide_ui = false
	_g.world.set_weather(Island.Weather.CLEAR)
	_g.world.set_hour(10.0)
	await _step(6)

	# ── Shot 1: Lingfeng Live Melee SlashCombo vs Sentinel on FLUSH Mirror City Asphalt Boulevard (Exact F2 Blade-On-Target Contact!) ──
	var melee_p: Vector2 = Island.CITY + Vector2(-4.2, 22.0)
	_clear_bystanders(melee_p, -1, 26.0)
	_g.relocate(melee_p)
	_g.equip(0) # Plasma Katana (blade_plasma.glb)
	var foe_p: Vector2 = melee_p + Vector2(-0.10, -0.92)
	var foe = _g.duel.spawn(-1, 0, foe_p)
	foe.alert = true
	foe.rotation.y = PI
	foe.position = Vector3(foe_p.x, _g.world.height(foe_p), foe_p.y)
	foe.reset_physics_interpolation()
	for fm_n in foe.find_children("*", "MeshInstance3D", true, false):
		var fmi := fm_n as MeshInstance3D
		if fmi:
			fmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	_g.yaw = 0.0
	_g.pitch = -0.14
	_g.hero.rotation.y = 0.0
	_g.camera_step(0.0, true)
	if _g.world.story:
		_g.world.story.clear_ambient_line()
	await _step(3)
	# Drive exact F2 horizontal-diagonal cleave apex (combo=0, attack=0.58 -> p_act=0.42 -> slash_norm=0.14) where plasma blade cuts straight through Sentinel chest!
	_g.hero.action_active = true
	_g.hero.action_combo = 0
	_g.hero.action_dur = 0.55
	_g.hero.action_time = 0.231
	_g.duel.attack = 0.0
	_g.duel.combo = 0
	_g.duel.danger = true
	_g.hero.animate(0.008, 0.0, false, false, false, 0.58, 0, 0.0, 0.0)
	if is_instance_valid(foe):
		# Spawn cyan hit sparks DIRECTLY on the upper-chest blade contact point (y=1.32) where katana cleaves Sentinel armor!
		var hit_pt: Vector3 = foe.global_position + Vector3(-0.02, 1.32, 0.24)
		_g.duel.damage(foe, 28.0, "34f6ff", hit_pt, 0)
		if foe.get("flash") != null:
			foe.flash = 0.0
		_g.fx.burst_dir(hit_pt, Vector3(-0.35, 0.35, 0.85), "34f6ff", 36, 1.40, 0.95)
		_g.fx.pulse(hit_pt, "42f8ff", 1.25)
	if _g.world.story:
		_g.world.story.clear_ambient_line()
	await _step(1)
	# Re-assert exact F2 cleave contact pose (combo=0, attack=0.58 -> slash_norm=0.14!) right before frame capture!
	_g.hero.action_active = true
	_g.hero.action_combo = 0
	_g.hero.action_dur = 0.55
	_g.hero.action_time = 0.231
	_g.hero.animate(0.0, 0.0, false, false, false, 0.58, 0, 0.0, 0.0)
	var mp: Vector3 = _g.hero.global_position
	var fp: Vector3 = foe.global_position if is_instance_valid(foe) else (mp + Vector3(0.0, 0.0, -0.96))
	var mid_mf: Vector3 = (mp + fp) * 0.5
	print("SHOT1 melee_hp=%.1f/%.1f hero_pos=%s foe_pos=%s dist=%.2f" % [foe.hp if is_instance_valid(foe) else -1.0, foe.max_hp if is_instance_valid(foe) else -1.0, str(mp), str(fp), mp.distance_to(fp)])
	await _capture_cam(
		"01_live_melee_slash_hit.png",
		"Live Melee Slash Hit",
		mid_mf + Vector3(2.45, 1.44, 1.85),
		mid_mf + Vector3(0.0, 0.96, 0.0),
		42.0
	)
	await _capture_cam(
		"01b_melee_contact_close.png",
		"Melee Blade & Impact Close",
		mid_mf + Vector3(1.88, 1.34, 1.42),
		mid_mf + Vector3(-0.04, 0.96, -0.05),
		38.0,
		true
	)
	_g.hero.action_active = false
	_g.duel.danger = false
	_g.duel.reset_action()
	if is_instance_valid(foe):
		foe.hp = 0.0
		foe.queue_free()
	_g.duel.foes.clear()
	await _step(4)

	# ── Shot 2: Citizen Gun-Aim Surrender on FLAT Mirror City Boulevard (Distinct Civilian Model + Level Aim!) ──
	var cit_idx := -1
	var cit_node: Node3D = null
	if _g.world.life and _g.world.life.citizens.size() > 0:
		# Prefer a distinct Muyu-chassis civilian (inst.scale < 0.99) so surrendering civilian is visually distinct from Lingfeng!
		for pass_m in 2:
			for ci in _g.world.life.citizens.size():
				var cd: Dictionary = _g.world.life.citizens[ci]
				var cn: Node3D = cd.get("node", null)
				var inst_c: Node3D = cd.get("inst", null)
				if not is_instance_valid(cn) or not cn.visible:
					continue
				var is_distinct := is_instance_valid(inst_c) and inst_c.scale.x < 0.99
				if pass_m == 0 and not is_distinct:
					continue
				cit_idx = ci
				cit_node = cn
				break
			if cit_idx >= 0:
				break
	if cit_idx >= 0 and is_instance_valid(cit_node):
		# Stage on FLUSH Mirror City asphalt boulevard (height == road mesh to 0.0mm -> ZERO ankle burial!)
		var c_xz := Island.CITY + Vector2(-4.2, 58.0)
		_clear_bystanders(c_xz, cit_idx, 28.0)
		var cy: float = _g.world.height(c_xz)
		_g.world.life.citizens[cit_idx].pos = c_xz
		cit_node.position = Vector3(c_xz.x, cy, c_xz.y)
		cit_node.reset_physics_interpolation()
		for cm_n in cit_node.find_children("*", "MeshInstance3D", true, false):
			var cmi := cm_n as MeshInstance3D
			if cmi:
				cmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		var stand_xz := c_xz + Vector2(0.0, 3.25)
		_g.relocate(stand_xz)
		_g.equip(3) # Pulse Rifle
		var to_c := (c_xz - stand_xz).normalized()
		_g.yaw = atan2(-to_c.x, -to_c.y)
		_g.pitch = -0.02
		_g.hero.rotation.y = _g.yaw
		_g.aim = true
		cit_node.rotation.y = atan2(to_c.x, to_c.y)
		_g.camera_step(0.0, true)
		await _step(4)
		var aim_dir: Vector3 = (cit_node.position + Vector3.UP * 1.15 - _g.camera.global_position).normalized()
		var reacted: int = _g.world.life.react_to_aim(_g.camera.global_position, aim_dir, 14.0, null)
		await _step(6)
		_g.world.life.citizens[cit_idx].bubble_col = Color("ffd082")
		if _g.world.story:
			_g.world.story.clear_ambient_line()
		var cd_now: Dictionary = _g.world.life.citizens[cit_idx]
		var hp2: Vector3 = _g.hero.global_position
		var cp2: Vector3 = cit_node.global_position
		var mid2: Vector3 = (hp2 + cp2) * 0.5
		var fwd2: Vector3 = (cp2 - hp2).normalized()
		var right2: Vector3 = fwd2.cross(Vector3.UP).normalized()
		print("SHOT2 citizen='%s' reacted=%d state=%d dy=%.3f bubble='%s'" % [String(cd_now.name), reacted, int(cd_now.state), absf(hp2.y - cp2.y), String(cd_now.get("bubble", ""))])
		await _capture_cam(
			"02_citizen_aim_surrender.png",
			"Citizen Aim Surrender (Live OTS)",
			hp2 - fwd2 * 2.15 + right2 * 1.05 + Vector3.UP * 1.54,
			cp2 + Vector3.UP * 1.08,
			46.0
		)
		# Frontal-3/4 close-up framing BOTH full Lingfeng (head + level rifle) AND full surrendering civilian (both raised hands + grounded boots)!
		await _capture_cam(
			"02b_citizen_surrender_close.png",
			"Citizen Surrender Front 3/4 Close",
			mid2 + right2 * 3.55 - fwd2 * 1.45 + Vector3.UP * 1.42,
			mid2 + Vector3.UP * 1.04,
			46.0,
			true
		)
		_g.aim = false
		_g.world.life.calm_nearby_citizens(hp2, 30.0)
	await _step(4)

	# ── Shot 3: Coastal Café Story NPC Dialogue Interaction (Full Grounded Boots + Warm Barista Wave + Crisp UI!) ──
	if _g.world.story and _g.world.story.story_npcs.size() > 0:
		var sn: Dictionary = _g.world.story.story_npcs[0]
		var sn_pos: Vector3 = sn.pos
		var sn_xz := Vector2(sn_pos.x, sn_pos.z)
		var hero_cafe_xz := sn_xz + Vector2(1.40, 2.00)
		_g.relocate(hero_cafe_xz)
		_g.equip(0)
		_g.hero.safe_interior = true
		if _g.world.story:
			_g.world.story.clear_ambient_line()
		var to_sn := (sn_xz - hero_cafe_xz).normalized()
		_g.yaw = atan2(-to_sn.x, -to_sn.y)
		_g.pitch = -0.14
		_g.hero.rotation.y = _g.yaw
		_g.hero.trigger_wave()
		var talk_res: Dictionary = _g.world.story.talk_story_npc(0)
		# Set dialogue timer into full-opacity peak window (fade == 1.0) & barista at peak warm welcome wave!
		_g.world.story.line_timer = maxf(2.0, float(_g.world.story.line_duration) - 0.65)
		sn.greet_t = 0.82
		_g.fx.interact_ripple(sn_pos + Vector3.UP * 0.04, "7effef")
		_g.camera_step(0.0, true)
		await _step(4)
		_g.world.story.line_timer = maxf(2.0, float(_g.world.story.line_duration) - 0.65)
		if _g.world.story:
			_g.world.story.clear_ambient_line()
		_g.hero.safe_interior = true
		_g.hero.hand.visible = false
		var hp3: Vector3 = _g.hero.global_position
		var mid3: Vector3 = (hp3 + sn_pos) * 0.5
		print("SHOT3 story_npc='%s' line='%s'" % [String(sn.get("title", "")), String(talk_res.get("text", ""))])
		await _capture_cam(
			"03_cafe_story_npc_talk.png",
			"Cafe Story NPC Dialogue",
			mid3 + Vector3(3.65, 1.80, 3.05),
			mid3 + Vector3(0.0, 0.88, 0.0),
			44.0
		)
		await _capture_cam(
			"03b_npc_dialogue_close.png",
			"Cafe NPC Greeting Close",
			mid3 + Vector3(2.35, 1.48, 2.15),
			mid3 + Vector3(0.0, 1.02, 0.0),
			38.0,
			true
		)
		_g.hero.safe_interior = false
		_g.world.story.line_timer = 0.0
		_g.world.story.active_line = {}
		_g.world.story.clear_ambient_line()
	await _step(4)

	# ── Shot 4: Live 2-Star Police Pursuit on Open Mirror City Boulevard (Twin Cruisers + Visible Deployed Officer!) ──
	var city_p: Vector2 = Island.CITY + Vector2(0.0, 42.0)
	_clear_bystanders(city_p, -1, 30.0)
	_g.relocate(city_p)
	_g.equip(3)
	_g.yaw = 0.0
	_g.pitch = -0.14
	_g.hero.rotation.y = 0.0
	_g.camera_step(0.0, true)
	await _step(4)
	if _g.wanted:
		_g.wanted.report_crime("assault", _g.hero.position, 2)
		_g.wanted.report_crime("assault", _g.hero.position, 2)
		_g.wanted.seen_cd = 10.0
		_g.wanted.evading = false
		# Spawn twin cruisers matching "★★ 拦截指令 · 双车包抄执法" banner cleanly on open boulevard asphalt!
		_g.wanted._spawn_cruiser(_g.hero.position)
		_g.wanted._spawn_cruiser(_g.hero.position)
		if _g.world.story:
			_g.world.story.clear_ambient_line()
		var cr0_xz := city_p + Vector2(-4.0, -9.8)
		var cr1_xz := city_p + Vector2( 5.4, -12.6)
		if _g.wanted.cruisers.size() >= 1:
			var c0: Dictionary = _g.wanted.cruisers[0]
			var n0: Node3D = c0.node
			var y0: float = _g.wanted._cruiser_surface_y(cr0_xz, _g.altitude + 2.0)
			c0.pos = cr0_xz; c0.speed = 0.0; c0.yaw = PI * 0.18
			n0.position = Vector3(cr0_xz.x, y0 + 0.04, cr0_xz.y)
			n0.rotation.y = PI * 0.18
			n0.reset_physics_interpolation()
		if _g.wanted.cruisers.size() >= 2:
			var c1: Dictionary = _g.wanted.cruisers[1]
			var n1: Node3D = c1.node
			var y1: float = _g.wanted._cruiser_surface_y(cr1_xz, _g.altitude + 2.0)
			c1.pos = cr1_xz; c1.speed = 0.0; c1.yaw = -PI * 0.20
			n1.position = Vector3(cr1_xz.x, y1 + 0.04, cr1_xz.y)
			n1.rotation.y = -PI * 0.20
			n1.reset_physics_interpolation()
		# Deploy & stage active police officer cleanly on open asphalt 3.4m to starboard of Cruiser 0's passenger door (crisp separated silhouette!)
		var off_xz := cr0_xz + Vector2(3.45, 1.35)
		var officer = _g.duel.spawn(-1, 0, off_xz)
		officer.max_hp = 121.0
		officer.hp = 121.0
		officer.alert = true
		officer.set_meta("police_unit", true)
		officer.position = Vector3(off_xz.x, _g.world.height(off_xz), off_xz.y)
		officer.rotation.y = atan2(_g.hero.position.x - off_xz.x, _g.hero.position.z - off_xz.y)
		officer.reset_physics_interpolation()
		await _step(6)
		if _g.world.story:
			_g.world.story.clear_ambient_line()
			if not _g.world.story.active_line.is_empty():
				_g.world.story.line_timer = maxf(2.0, float(_g.world.story.line_duration) - 0.65)
		var hp4: Vector3 = _g.hero.global_position
		var cp4: Vector3 = (_g.wanted.cruisers[0].node as Node3D).global_position if _g.wanted.cruisers.size() > 0 else (hp4 + Vector3(0.0, 0.0, -9.8))
		var op4: Vector3 = officer.global_position if is_instance_valid(officer) else (cp4 + Vector3(3.45, 0.0, 1.35))
		var mid4: Vector3 = hp4.lerp(cp4, 0.48)
		print("SHOT4 wanted_stars=%d cruisers=%d officers=%d off_pos=%s" % [_g.wanted.stars, _g.wanted.cruisers.size(), _g.wanted._count_police_officers(), str(op4)])
		await _capture_cam(
			"04_police_wanted_pursuit.png",
			"Live Police Wanted Pursuit",
			hp4 + Vector3(3.4, 2.25, 4.4),
			mid4 + Vector3(0.0, 1.05, 0.0),
			48.0
		)
		await _step(2)
		# Crisp close-up framing BOTH Cruiser 0 (lightbar + side/front) AND deployed officer cleanly separated beside it!
		var close_mid := cp4.lerp(op4, 0.50)
		await _capture_cam(
			"04b_police_cruiser_close.png",
			"Police Cruiser & Officer Close",
			close_mid + Vector3(2.8, 1.72, 5.4),
			close_mid + Vector3(0.0, 0.96, 0.0),
			44.0,
			true
		)
		_g.wanted.clear_wanted()

	print("NPC_SLICE DONE: out=%s" % _out_dir)
	quit(0)
