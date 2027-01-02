extends SceneTree
## Layer 3 Live Battle Royale V2 QA Harness (games/battle_royale/qa_royale_slice.gd)
## Captures 4 deterministic 1280x720 scenes of Battle Royale V2:
##   1. Full VTOL Dropship + Player & NPC Skeletal Parafoil Squadron (zero top clipping, zero stick figures!)
##   2. Flat Open Sunlit Coastal Meadow Grounded Air-Drop & Elite Crate + Storm Wall (zero terrain cam clip!)
##   3. Mid-Close Firefight framing BOTH Hero & Grounded 6-DOF Rifle-Armed Rival + Clean Chest Sparks!
##   4. Volumetric Fresnel Smoke Screen + Layered Turbulent Frag Fireball/Soot Plume + Storm Wall!

const Scene = preload("res://main.tscn")
const Island = preload("res://island.gd")
const RoyaleActors = preload("res://games/battle_royale/royale_actors.gd")
const RoyaleLootFX = preload("res://games/battle_royale/royale_loot_fx.gd")
const RoyaleCombat = preload("res://games/battle_royale/royale_combat.gd")

var _out_dir := "/tmp/royale_slice"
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


func _freeze_br_vfx_time(br: Node, fixed_t := 4.0) -> void:
	if br == null:
		return
	if is_instance_valid(br.storm_wall) and br.storm_wall.material_override is ShaderMaterial:
		(br.storm_wall.material_override as ShaderMaterial).set_shader_parameter("qa_time_override", fixed_t)
	for child in br.find_children("*", "MeshInstance3D", true, false):
		var mi := child as MeshInstance3D
		if mi and mi.material_override is ShaderMaterial:
			(mi.material_override as ShaderMaterial).set_shader_parameter("qa_time_override", fixed_t)


func _capture_cam(filename: String, label: String, eye: Vector3, look: Vector3, fov := 44.0, hide_hud := false) -> void:
	if _g and _g.royale:
		_freeze_br_vfx_time(_g.royale, 4.0)
	if _g and _g.mode != _g.Mode.PLAY:
		_g.mode = _g.Mode.PLAY
	if _g:
		_g.set_physics_process(false)
		if _g.hud: _g.hud.visible = not hide_hud
	# Guarantee QA camera NEVER clips below terrain surface!
	var safe_eye := eye
	if _g and _g.world:
		var gh: float = _g.world.height(Vector2(eye.x, eye.z))
		safe_eye.y = maxf(safe_eye.y, gh + 1.65)
	_qa_cam.fov = fov
	_qa_cam.current = true
	_qa_cam.look_at_from_position(safe_eye, look, Vector3.UP)
	_qa_cam.reset_physics_interpolation()
	if _g and _g.hud and not hide_hud:
		_g.hud.queue_redraw()
	for _rf in 6:
		await process_frame
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	if img:
		img.save_png(_out_dir.path_join(filename))
	var draws := RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
	print("BR_SLICE SHOT [%s] -> %s | draws=%d" % [label, filename, draws])
	if _g:
		if _g.hud: _g.hud.visible = true
		if _g.camera: _g.camera.current = true
		_g.set_physics_process(true)


func _run() -> void:
	seed(20260401)
	DirAccess.make_dir_recursive_absolute(_out_dir)
	AudioServer.set_bus_mute(0, true)

	_g = Scene.instantiate()
	_g.headless_test = true
	_g.progress.path = "user://br-slice-%d.cfg" % OS.get_process_id()
	root.add_child(_g)
	if _g.fx: _g.fx.rng.seed = 20260401
	_g.set_process_input(false)
	_g.set_process_unhandled_input(false)
	current_scene = _g
	_qa_cam = Camera3D.new()
	_qa_cam.far = 2600.0
	root.add_child(_qa_cam)
	await _step(10)

	_g.start()
	await _step(4)
	if _g.hero.runner != 0:
		_g.change_runner()
		await _step(4)
	_g.world.set_weather(Island.Weather.CLEAR)
	_g.world.set_hour(10.0)
	if _g.world and _g.world.sky_mat:
		_g.world.sky_mat.set_shader_parameter("qa_time_override", 12.0)
	_g.royale.start(_g, 4242)
	var br = _g.royale
	await _step(4)

	# ── Shot 1: Complete VTOL Dropship (Unobstructed Open Sky Upper-Right!) + Player & NPC 9-Cell Skeletal Parafoils! ──
	var hp1: Vector3 = _g.hero.global_position
	_g.hero.hide_glider_wings = true
	if is_instance_valid(br.dropship_node):
		br.dropship_node.position = hp1 + Vector3(26.0, 29.0, -56.0)
		br.dropship_node.rotation.y = -0.45
	for i in mini(4, br.parachutists.size()):
		var offsets := [Vector3(-9.5, 1.8, -11.0), Vector3(11.8, -0.8, -15.5), Vector3(-4.2, 5.2, -23.0), Vector3(16.5, 3.8, -22.5)]
		var pn: Node3D = br.parachutists[i].node
		if is_instance_valid(pn):
			pn.position = hp1 + offsets[i]
			br.parachutists[i].pos = pn.position
	_g.notice_time = 0.0
	await _step(2)
	await _capture_cam(
		"01_br_skydrop_parafoils.png",
		"BR Sky-Drop VTOL & Parafoil Squadron",
		hp1 + Vector3(-5.8, 0.8, 15.2),
		hp1 + Vector3(4.5, 6.2, -16.0),
		54.0,
		false
	)

	# ── Shot 2: Clean Open Flat Boulevard Grounded Air-Drop (Intact Gold Beam + Red Signal Smoke!) + Purple Elite Crate + Storm Wall! ──
	br.dropping = false
	RoyaleActors.detach_player_parafoil(br)
	# Wide open flat Mirror City Boulevard plaza (0% terrain slope cliff, 0% awning poles!)
	var drop_xz := Island.CITY + Vector2(-4.2, 46.0)
	var drop_pos := RoyaleLootFX.grounded_loot_pos(_g.world, drop_xz, 1.1)
	var ad_e := RoyaleLootFX.create_crate(br, drop_pos, 2, true)
	ad_e["landed"] = true
	var elite_xz := drop_xz + Vector2(3.8, 0.6)
	RoyaleLootFX.create_crate(br, RoyaleLootFX.grounded_loot_pos(_g.world, elite_xz, 0.85), 1, false)
	# Keep player inside safe zone while placing purple storm wall + ground boundary ring cleanly behind crates!
	br.zone_center = drop_xz + Vector2(0.0, 56.0)
	br.zone_radius = 96.0
	br._sync_storm_wall(true)
	# Place Lingfeng 4.35m from drop_pos (> 3.2m auto-pickup radius!) wearing Lv3 Helmet/Vest/Backpack + AKM-47!
	br.inv.grant_crate_loot(2, br.rng, br.br_catalog)
	br.inv.pickup_weapon("ak47", br.br_catalog, "x4", "comp", true)
	br.inv.equip_slot(2 if String(br.inv.primary_2.get("id", "")) == "ak47" else 1)
	RoyaleCombat.sync_hero_loadout(br)
	_g.relocate(drop_xz + Vector2(-4.15, 1.30))
	_g.hero.rotation.y = -1.05
	_g.notice_time = 0.0
	await _step(4)
	await _capture_cam(
		"02_br_airdrop_grounded_loot.png",
		"BR Grounded Air-Drop & Elite Crate",
		drop_pos + Vector3(-0.35, 2.55, 9.6),
		drop_pos + Vector3(-0.15, 1.35, 0.0),
		48.0,
		false
	)

	# ── Shot 3: Side-3/4 Firefight Framing BOTH Hero & Grounded 6-DOF Rifle-Armed Rival! ──
	var duel_xz := Island.CITY + Vector2(-4.2, 18.0)
	br.zone_center = duel_xz
	br.zone_radius = 180.0
	br.storm_edge = 0.0
	br._sync_storm_wall(true)
	_g.relocate(duel_xz)
	br.inv.equip_slot(1)
	RoyaleCombat.sync_hero_loadout(br)
	_g.yaw = 0.0; _g.pitch = -0.04; _g.hero.rotation.y = 0.0; _g.aim = true
	var riv_xz := duel_xz + Vector2(0.0, -5.2)
	var foe: Node3D = _g.duel.spawn(-3, 0, riv_xz, false, false)
	foe.alert = true
	foe.position = Vector3(riv_xz.x, _g.world.height(riv_xz), riv_xz.y)
	foe.rotation.y = PI
	var riv_c: Dictionary = br.contenders[0]
	riv_c.pos = riv_xz; riv_c.foe = foe
	RoyaleActors.dress_rival_humanoid(br, foe, riv_c)
	# Keep grounded idle combat stance (no mid-sprint rear-leg kick!) & solve exact 6-DOF rifle grip
	var ap_r: AnimationPlayer = riv_c.get("ap", null) as AnimationPlayer
	if is_instance_valid(ap_r) and not String(riv_c.clips.get("idle", "")).is_empty():
		ap_r.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
		ap_r.play(String(riv_c.clips["idle"]))
		ap_r.advance(0.0)
	RoyaleActors.solve_rival_6dof_arms(foe, riv_c)
	_g.notice_time = 0.0
	await _step(2)
	if is_instance_valid(ap_r): ap_r.advance(0.0)
	RoyaleActors.solve_rival_6dof_arms(foe, riv_c)
	var mid3: Vector3 = _g.hero.global_position.lerp(foe.global_position, 0.5)
	# Side-3/4 wide framing showing BOTH Hero (left) & Rival (right) full bodies, boots & 6-DOF rifle grips unobstructed!
	await _capture_cam(
		"03_br_rival_6dof_firefight.png",
		"BR Hero & 6-DOF Rival Firefight",
		mid3 + Vector3(5.6, 1.48, 0.4),
		mid3 + Vector3(0.0, 1.02, 0.0),
		42.0,
		false
	)

	# ── Shot 4: Live Volumetric Smoke + Frag Plume + Persistent Molotov Fire Pool + Sticky C4 + Storm Wall! ──
	_g.aim = false
	# Keep rival cleanly out of smoke/fire overlap so character shading & VFX both read crisply
	if is_instance_valid(foe):
		var safe_r := duel_xz + Vector2(-12.5, -18.5)
		foe.position = Vector3(safe_r.x, _g.world.height(safe_r), safe_r.y)
		riv_c.pos = safe_r
	var sm_pos := Vector3(duel_xz.x - 3.6, _g.world.height(duel_xz + Vector2(-3.6, -7.8)), duel_xz.y - 7.8)
	RoyaleLootFX.detonate_nade(br, {"pos": sm_pos, "smoke": true, "node": null})
	await _step(20) # Allow genuine 0.33s volumetric smoke bloom-in before capturing peak frag blast!
	var blast_p := Vector3(duel_xz.x + 3.2, _g.world.height(duel_xz + Vector2(3.2, -6.8)), duel_xz.y - 6.8)
	var molo_p := Vector3(duel_xz.x - 0.2, _g.world.height(duel_xz + Vector2(-0.2, -4.4)), duel_xz.y - 4.4)
	_g.invulnerable = 2.0
	RoyaleLootFX.detonate_nade(br, {"pos": blast_p, "smoke": false, "node": null})
	RoyaleCombat.spawn_molotov_fire(br, molo_p)
	RoyaleCombat.stick_c4_charge(br, Vector3(duel_xz.x + 1.5, _g.world.height(duel_xz + Vector2(1.5, -3.2)) + 0.04, duel_xz.y - 3.2), Vector3.UP, false)
	br.zone_center = duel_xz + Vector2(0.0, 38.0)
	br.zone_radius = 68.0
	br._sync_storm_wall(true)
	await _step(2)
	await _capture_cam(
		"04_br_smoke_frag_storm.png",
		"BR Volumetric Smoke, Frag Plume & Storm Wall",
		_g.hero.global_position + Vector3(3.4, 2.45, 5.8),
		sm_pos.lerp(blast_p, 0.56) + Vector3(0.0, 1.35, 0.0),
		48.0,
		false
	)

	print("BR_SLICE DONE: out=%s" % _out_dir)
	if is_instance_valid(_qa_cam):
		_qa_cam.current = false
		_qa_cam.queue_free()
		_qa_cam = null
	if is_instance_valid(_g):
		_g.set_physics_process(false)
		if _g.hud: _g.hud.visible = false
		if _g.royale and _g.royale.active:
			_g.royale.cleanup_match()
		current_scene = null
		_g.queue_free()
		_g = null
	for _ef in 3:
		await process_frame
	await RenderingServer.frame_post_draw
	quit(0)
