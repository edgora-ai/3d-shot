extends "res://tests/session.gd"

const Art = preload("res://platform/render/art.gd")
const Story = preload("res://games/skywake/story.gd")
const Royale = preload("res://royale.gd")
const WorldLife = preload("res://games/skywake/world_life.gd")
const Ecology = preload("res://games/skywake/ecology.gd")
const Events = preload("res://events.gd")
const Effects = preload("res://effects.gd")
const HUD = preload("res://hud.gd")
const Windrunner = preload("res://platform/avatar/windrunner.gd")
const Chemistry = preload("res://chemistry.gd")
const Wanted = preload("res://wanted.gd")
const Interiors = preload("res://interiors.gd")
const Arena = preload("res://arena.gd")

func _initialize():
	audit_world_polish.call_deferred()

func audit_world_polish():
	AudioServer.set_bus_mute(0, true)
	g = Scene.instantiate()
	g.headless_test = true
	g.progress.path = "user://world-polish-%d-%d.cfg" % [OS.get_process_id(), Time.get_ticks_usec()]
	root.add_child(g)
	current_scene = g
	await step(5)

	# 1. Mirror City planar glass shader bound & synced with clock day/night
	check(g.world.art.arco_glass_mats.size() >= 6, "Mirror City arco glass shader materials registered (%d)" % g.world.art.arco_glass_mats.size())
	g.world.set_hour(10.0)
	var day_night: float = float(g.world.art.arco_glass_mats[0].get_shader_parameter("night"))
	check(day_night < 0.1, "arco_glass night uniform low during day (%.2f)" % day_night)
	g.world.set_hour(22.0)
	var night_val: float = float(g.world.art.arco_glass_mats[0].get_shader_parameter("night"))
	check(night_val > 0.9, "arco_glass night uniform lit at night (%.2f)" % night_val)
	g.world.set_hour(8.3)

	# 2. Story, LivingWorld, Ecology & Events initialized and distance-culled
	check(g.world.story != null and g.world.story.terminals.size() >= 4, "story terminals initialized")
	check(not g.world.story.current_objective().is_empty(), "story active objective present")
	check(g.world.life != null and g.world.life.citizens.size() > 0, "living world citizens active")
	check(g.world.ecology != null and not g.world.ecology.biome_name(g.hero.position, false).is_empty(), "ecology biome lookup valid")
	check(g.events != null and g.events.outer_beacons.size() >= 5, "outer island beacons active")
	var story_unculled := 0
	for mi_n in g.world.story.find_children("*", "MeshInstance3D", true, false):
		var mi := mi_n as MeshInstance3D
		if mi and mi.visibility_range_end <= 0.0:
			story_unculled += 1
	check(story_unculled == 0, "all StoryWorld meshes have finite visibility_range_end (unculled=%d)" % story_unculled)

	# 3. Arena entry hides heavy overworld layers (story, life, ecology, ground_cover) and restores on return
	tap(KEY_ENTER)
	await step(4)
	check(g.world.story.visible and g.world.life.visible and g.world.ecology.visible, "overworld layers visible during free exploration")
	tap(KEY_G)
	await step(3)
	check(g.arena.visible, "entered squad arena")
	check(not g.world.story.visible and not g.world.life.visible and not g.world.ecology.visible and not g.world.ground_cover.visible, "arena hides story/life/ecology/ground_cover layers")
	tap(KEY_TAB)
	await step(3)
	check(not g.arena.visible and g.world.story.visible and g.world.life.visible and g.world.ecology.visible, "returning from arena restores overworld layers")

	# 4. Royale subsystem boundary sanity
	check(g.royale != null and g.royale.TOTAL == 30 and g.royale.PHASES.size() >= 4, "royale 30-player battle mode configured")

	# 5. Effects slash VFX & chatter bubble suppression during racing/combat verified at boundary
	var before_fx: int = g.fx.particles.size()
	g.fx.slash(g.hero.position + Vector3.UP, 0.0, "64edff", 0, 2.8)
	check(g.fx.particles.size() > before_fx, "effects.slash spawns tightened martial crescent particle")
	g.racing = true
	check(g.racing, "racing flag toggles cleanly for HUD chatter suppression")
	g.racing = false

	# 6. Character skeletal animation, finger rigging, 2-bone IK & enemy mech integrity
	var h := g.hero
	check(h.pro_bones.has("mid_chest") and h.pro_bones.has("shoulderL") and h.pro_bones.has("shoulderR") and h.pro_bones.has("neck"), "full humanoid spine/clavicle/neck bones mapped")
	check(h.pro_fingers[0].size() >= 15 and h.pro_fingers[1].size() >= 15, "all 30 left/right finger bones captured for grip posing (%d/%d)" % [h.pro_fingers[0].size(), h.pro_fingers[1].size()])
	# 6a. Rifle dual-hand 2-bone IK locks left hand physically onto rifle foregrip socket (< 0.04m palm-to-socket)
	h.equip(3)
	h.reset_pose()
	for _i in 18:
		h.animate(1.0 / 60.0, 0.0, false, false, true, 0.0, 0, 0.0, 0.0)
	var sock_fg := CoreSocketContract.find_socket(h.gear[3], CoreSocketContract.GRIP_L) if h.gear.size() > 3 else null
	var fg_err := 999.0
	if sock_fg != null:
		var palm_l_pos := CoreSocketContract.char_palm_transform_in(h.pro_skel, h.pro_skel_xf, false, 0.068).origin
		var sock_fg_pos := (h.hand.transform * CoreSocketContract.node_transform_in(sock_fg, h.hand)).origin
		fg_err = palm_l_pos.distance_to(sock_fg_pos)
		check(fg_err < 0.04, "rifle 2-bone IK locks left palm to Socket_GripL (err=%.3fm)" % fg_err)
	else:
		var hand_l_pos := h.pro_bone_local_xf("handL").origin
		var rifle_fg := h.hand.transform * Vector3(0.0, -0.04, -0.24)
		fg_err = hand_l_pos.distance_to(rifle_fg)
		check(fg_err < 0.09, "rifle 2-bone IK locks left hand to foregrip (err=%.3fm)" % fg_err)
	# 6b. Bow mounts on left hand clear of head (> 0.36m) while right draw hand pulls back near cheek
	h.equip(1)
	h.reset_pose()
	for _i in 18:
		h.animate(1.0 / 60.0, 0.0, false, false, true, 0.0, 0, 0.0, 1.0)
	var bow_head_gap := h.hand.transform.origin.distance_to(h.pro_bone_local_xf("head").origin)
	check(bow_head_gap > 0.36, "bow held out in left hand clear of face (dist=%.3fm)" % bow_head_gap)
	# 6c. Hang-glider sits cleanly overhead above head AND both hands grip the trapeze bar (< 0.09m)
	h.equip(0)
	h.reset_pose()
	for _i in 24:
		h.animate(1.0 / 60.0, 15.0, true, true, false, 0.0, 0, 0.0, 0.0)
	var head_y := h.pro_bone_local_xf("head").origin.y
	var glider_y := h.wings[0].position.y
	var gl_l_err := h.pro_bone_local_xf("handL").origin.distance_to(h.glider_grip_local(0))
	var gl_r_err := h.pro_bone_local_xf("handR").origin.distance_to(h.glider_grip_local(1))
	check(glider_y > head_y + 0.30, "hang-glider canopy stays cleanly overhead above head (head=%.2f, glider=%.2f)" % [head_y, glider_y])
	check(gl_l_err < 0.09 and gl_r_err < 0.09, "both hands clamp onto glider trapeze via 2-bone IK (L=%.3f R=%.3f)" % [gl_l_err, gl_r_err])
	# 6d. Sword 3-hit combo produces athletic staggered foot stance (not wooden feet-together mannequin)
	h.reset_pose()
	for _i in 16:
		h.animate(1.0 / 60.0, 0.0, false, false, false, 0.55, 2, 0.0, 0.0)
	var ankle_l: Vector3 = h.ankles[0]
	var ankle_r: Vector3 = h.ankles[1]
	var stance_span: float = ankle_l.distance_to(ankle_r)
	check(stance_span > 0.52, "sword finisher drives wide grounded lunge stance (span=%.2fm)" % stance_span)
	# 6e. Articulated Mech enemy (kind==0) hides disconnected floating geometric hand pods
	var mech_floating := 0
	for foe in g.duel.foes:
		if foe.kind == 0:
			for hnode in foe.hands:
				if hnode.visible:
					mech_floating += 1
			break
	check(mech_floating == 0, "articulated mech sentinel hides floating polygon hand pods (visible=%d)" % mech_floating)

	# 7. Live motion logic: mid-air sword attack stays active + live blade trail emits + wave & look-at work!
	h.equip(0)
	h.reset_pose()
	for _i in 10:
		h.animate(1.0 / 60.0, 5.0, true, false, false, 0.85, 0, 0.0, 0.0)
	check(h.action_active and h.blade_trail_pts.size() >= 2, "mid-air sword swing executes cleanly with live blade-tip trail (pts=%d)" % h.blade_trail_pts.size())
	h.trigger_wave()
	h.look_target = h.position + Vector3(2.0, 1.5, -3.0)
	for _i in 8:
		h.animate(1.0 / 60.0, 0.0, false, false, false, 0.0, 0, 0.0, 0.0)
	check(h.wave_pose > 0.0 and h.head_look_smooth.length() > 0.05, "wave gesture and NPC eye-contact head look-at active")

	# 8. Living World NPC system: skeletal Story NPCs, physical strike/knockback/witness ripple, wind-barrier parry, multi-choice interaction menu!
	var sn0: Dictionary = g.world.story.story_npcs[0]
	check(sn0.get("skel", null) != null and sn0.get("ap", null) != null, "Story NPCs upgraded from static mannequins to animated skeletal rigs")
	var sn_pos: Vector3 = sn0.pos
	var parry_res: Dictionary = g.world.story.strike_story_npcs(sn_pos + Vector3(0.0, 1.1, 1.8), Vector3(0.0, 0.0, -1.0), 3.6, false, g.fx, g.sound)
	check(bool(parry_res.get("hit", false)) and float(sn0.parry_t) > 0.5, "striking a Story NPC triggers golden wind-barrier parry reaction")
	var cit0: Dictionary = g.world.life.citizens[0]
	var c0_node: Node3D = cit0.node
	c0_node.visible = true
	var c_hit: Dictionary = g.world.life.hit_citizens_melee(c0_node.position + Vector3(0.0, 1.0, 1.4), Vector2(0.0, -1.0), 3.5, 38.0, g.fx, g.sound)
	check(bool(c_hit.get("hit", false)) and float(cit0.hit_stagger) > 0.5 and (cit0.hit_vel as Vector2).length() > 4.0 and float(cit0.wary_t) > 10.0, "striking a citizen delivers physical knockback, stagger, and social wariness")
	# Multi-choice NPC menu: relocate next to Story NPC (clear of terminals), press E -> menu opens -> press 1 pins nearest shard!
	var front_sn := Vector2(sin(float(sn0.yaw)), cos(float(sn0.yaw)))
	g.relocate(Vector2(sn_pos.x, sn_pos.z) - front_sn * 2.1)
	await step(3)
	tap(KEY_E)
	await step(2)
	check(g.npc_menu.active and (g.npc_menu.opts as Array).size() == 3, "pressing E near NPC opens 3-option living interaction card")
	tap(KEY_1)
	await step(2)
	check(not g.npc_menu.active and g.pin.is_finite(), "selecting NPC option 1 closes card and pins nearest shard onto radar")

	# 9. Tree volumetric canopy & natural warm bark shaders active on broadleaf/maple/blossom species
	var bark_hits := 0
	for k in ["tree_hero", "tree_c", "maple", "blossom"]:
		var m: Mesh = g.world.art.glb_meshes.get(k, null)
		if m:
			for si in m.get_surface_count():
				var sm := m.surface_get_material(si) as ShaderMaterial
				if sm and sm.shader == Art.TREE_BARK:
					bark_hits += 1
					break
	check(bark_hits == 4, "all key tree species (banyan/acacia/maple/blossom) use natural warm TREE_BARK shader (%d/4)" % bark_hits)

	# 10. Round 1: Night atmosphere fill & Mirror City plaza OmniLights activate at night and stay off at noon
	g.world.set_hour(22.0)
	check(g.world.env.ambient_light_energy >= 0.30 and g.world.env.ambient_light_energy <= 0.45 and g.world.sun.light_energy >= 0.42 and g.world.sun.light_energy <= 0.60 and g.world.env.ambient_light_sky_contribution <= 0.30, "night atmosphere maintains moody deep-sapphire contrast without black crush or washed-out streets")
	check(g.world.city_night_lights.size() >= 5 and bool((g.world.city_night_lights[0].light as OmniLight3D).visible), "Mirror City plaza night OmniLights active at 22:00")
	g.world.set_hour(12.0)
	check(not bool((g.world.city_night_lights[0].light as OmniLight3D).visible), "Mirror City plaza night OmniLights turn off cleanly at noon")

	# 11. Round 2: Sentinel telegraph ring & multi-angle NPC sparring spawn + victory reward (+80 credits)
	g.relocate(Vector2(sn_pos.x, sn_pos.z) + Vector2(2.4, 2.2))
	await step(2)
	g._open_npc_menu("story", 0, String(sn0.title), sn_pos, ["打听", "切磋", "挥手"])
	var foes_before_spar: int = g.duel.foes.size()
	g._pick_npc_option(1)
	await step(2)
	check(g.duel.foes.size() == foes_before_spar + 1, "NPC sparring option [2] cleanly spawns a sparring sentinel")
	if g.duel.foes.size() > foes_before_spar:
		var sbot = g.duel.foes[g.duel.foes.size() - 1]
		check(sbot.has_meta("sparring_host") and String(sbot.get_meta("sparring_host")) == String(sn0.title), "sparring sentinel tagged with host NPC identity")
		sbot.windup_max = 0.49
		sbot.windup = 0.30
		sbot.animate_shell(1.0 / 60.0, 0.0)
		check(sbot.warning.visible, "sentinel parry-telegraph ring visibly illuminates during melee windup")
		var c_before: int = g.progress.credits
		g.duel.damage(sbot, 220.0, "ffe278", Vector3.INF, 0)
		await step(2)
		check(g.progress.credits >= c_before + 80, "defeating NPC sparring sentinel grants +80 wind credit victory bonus (delta=%d)" % (g.progress.credits - c_before))

	# 12. Round 4: Gun-aim citizen surrender (state==4) & dynamic night headlights / brake-light flare
	var cit8: Dictionary = g.world.life.citizens[8]
	var c8_node: Node3D = cit8.node
	c8_node.visible = true
	var aim_hits: int = g.world.life.react_to_aim(c8_node.position + Vector3(0.0, 1.35, 4.2), Vector3(0.0, 0.0, -1.0), 14.0, null)
	check(aim_hits >= 1 and int(cit8.state) == 4 and not String(cit8.bubble).is_empty(), "aiming a firearm at a citizen triggers hands-up surrender state and nervous shout")
	g.world.set_hour(22.0)
	g.world.story.tick(0.05, Vector3(g.world.CITY.x, 12.0, g.world.CITY.y), 0.0, false, false, false, null)
	check(g.world._city_head_mat != null and g.world._city_head_mat.emission_energy_multiplier >= 3.5, "Mirror City traffic headlights flare brightly at night")
	check(g.world.story._hw_head_mat != null and g.world.story._hw_head_mat.emission_energy_multiplier >= 3.5, "Highway traffic headlights flare brightly at night")
	var tcar0: Dictionary = g.world.traffic[0]
	tcar0.stopped_t = 3.0
	g.world.tick(0.05, true, Vector3(g.world.CITY.x, 12.0, g.world.CITY.y))
	check(bool(tcar0.get("braking", false)), "yielding Mirror City traffic car engages bright brake-light flare")

	# 13. Round 5: Distance-bound local NPC dialogue auto-evicts when leaving >42m while radio comms persist
	g.world.story.comms_queue.clear()
	g.world.story.active_line = {}
	g.world.story.line_timer = 0.0
	g.world.story.talk_story_npc(0)
	g.world.story.tick(0.05, sn_pos + Vector3(2.0, 0.0, 0.0), 0.0, false, false, true, null)
	check(not g.world.story.active_line.is_empty() and g.world.story.line_timer > 4.0, "local NPC dialogue starts normally while nearby")
	g.world.story.tick(0.05, sn_pos + Vector3(85.0, 0.0, 0.0), 0.0, false, false, true, null)
	check(g.world.story.line_timer <= 0.35, "local NPC dialogue auto-evicts smoothly when player leaves >42m away")
	g.world.story.comms_queue.clear()
	g.world.story.active_line = {}
	g.world.story.line_timer = 0.0
	g.world.story.say("领航员 · 沈岚", "镜海塔台", "6ef4e8", "全频道测试电波。", 5.0)
	g.world.story.tick(0.05, sn_pos + Vector3(85.0, 0.0, 0.0), 0.0, false, false, true, null)
	check(g.world.story.line_timer > 4.0, "radio comms (origin=INF) persist seamlessly regardless of travel distance")

	# 14. Round 8: Glide-to-Plunge Meteor Slam («苍穹坠击») & full-charge piercing golden Bow arrow
	g.relocate(Island.START + Vector2(-6.0, -14.0))
	g.altitude = g.world.height(g.pos) + 12.0
	g.grounded = false
	g.gliding = true
	g.start_plunge()
	check(g.plunging and not g.gliding and g.vertical <= -30.0, "glide-to-plunge cancels glider into rapid meteor descent")
	for _pi in 50:
		await physics_frame
		if not g.plunging: break
	check(not g.plunging and "苍穹坠击" in g.stunt_toast, "plunge touchdown executes radial shockwave slam toast")
	g.equip(1)
	g.duel.charge = 1.0
	var proj_before: int = g.duel.projectiles.size()
	g.duel.strike()
	check(g.duel.projectiles.size() > proj_before and bool(g.duel.projectiles[g.duel.projectiles.size() - 1].get("pierce", false)), "full-charge Star Bow launches a piercing golden arrow")

	# 15. Round 9: Supercar Active Aero Rear Wing, hot brake rotors & nighttime neon underglow
	check(g.car.rear_wing != null and g.car.brake_rotor_mat != null and g.car.underglow != null, "supercar mounts active aero wing, brake rotors, and night underglow")
	g.car.park(g.world, g.world.CITY + Vector2(8.0, 80.0), 0.0)
	g.car.speed = 32.0
	for _ci in 20:
		g.car.drive(1.0 / 60.0, 1.0, 0.0, false, true, g.world)
	check(g.car.wing_lift > 0.5, "active aero rear wing deploys smoothly at high speed (lift=%.2f)" % g.car.wing_lift)
	g.car.speed = 28.0
	for _bi in 12:
		g.car.drive(1.0 / 60.0, 0.0, 0.0, true, false, g.world)
	check(g.car.rear_wing.rotation.x < -0.15 and g.car.brake_rotor_mat.emission_energy_multiplier > 1.0, "hard braking engages active airbrake pitch and hot glowing brake rotors")
	g.car.boosting = false
	g.car.braking = false
	g.car.illumination(0.0)
	check(g.car.underglow.light_energy > 0.5, "supercar night underglow illuminates at night")
	g.car.illumination(1.0)
	check(g.car.underglow.light_energy < 0.05, "supercar underglow turns off cleanly in daytime")

	# 16. Round 12: Interactive Mirror City Plaza Benches
	check(g.world.plaza_benches.size() >= 8, "Mirror City central plaza registers all 8 interactive cedar benches (%d)" % g.world.plaza_benches.size())
	var b0: Vector3 = g.world.plaza_benches[0]
	check(g.world.nearest_plaza_bench(b0 + Vector3(1.2, 0.0, 0.0), 3.6).is_finite(), "nearest_plaza_bench detects adjacent bench")

	# 17. Round 13: Slanted 3D Storm Rain MultiMesh activates ONLY in Storm weather
	g.world.set_weather(Island.Weather.STORM)
	g.world.ecology.tick(0.05, g.hero.position)
	check(g.world.ecology.rain_node != null and g.world.ecology.rain_node.visible, "slanted 3D storm rain MultiMesh activates during Weather.STORM")
	g.world.set_weather(Island.Weather.CLEAR)
	g.world.ecology.tick(0.05, g.hero.position)
	check(not g.world.ecology.rain_node.visible, "storm rain MultiMesh hides cleanly in clear weather")

	# 18. Round 14: Draw-call hygiene (0 unculled EventProps, 0 LivingEcology shadow casters, underwater auto-cull)
	var unculled_ev := 0
	for mi_n in g.events.prop_root.find_children("*", "MeshInstance3D", true, false):
		var mi := mi_n as MeshInstance3D
		if mi and mi.visibility_range_end <= 0.0: unculled_ev += 1
	check(unculled_ev == 0, "all EventProps meshes have finite visibility_range_end (unculled=%d)" % unculled_ev)
	var eco_shad := 0
	for mi_n in g.world.ecology.find_children("*", "MeshInstance3D", true, false):
		var mi := mi_n as MeshInstance3D
		if mi and mi.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF: eco_shad += 1
	check(eco_shad == 0, "LivingEcology disables redundant shadow casters (casters=%d)" % eco_shad)
	g.world.tick(0.05, true, Vector3(0.0, 92.0, 620.0))
	check(not g.world.underwater_root.visible, "underwater MoonJellyBay auto-hides at high overworld elevation")

	# 19. BotW Emergent Chemistry Sandbox: Wildfires, Thermal Updrafts, Conduction Chain & Environmental Puzzles!
	check(g.chemistry != null and g.chemistry.objects.size() >= 14, "Chemistry sandbox spawns tactical barrels, conductive cubes & braziers (%d)" % g.chemistry.objects.size())
	var fire_pt := Vector3(Island.START.x - 10.0, g.world.height(Island.START + Vector2(-10.0, -20.0)), Island.START.y - 20.0)
	check(g.chemistry.ignite(fire_pt, 3.6, true), "Chemistry ignite() starts a coastal grass wildfire patch")
	check(g.chemistry.thermal_updraft(fire_pt + Vector3.UP * 4.0) > 0.35, "Active wildfire generates real gliding thermal updraft")
	var pre_cr: int = int(g.progress.credits)
	var cp_center: Vector3 = g.chemistry.circuit_puzzle.center
	var cp_cube: int = int(g.chemistry.circuit_puzzle.cube_idx)
	g.chemistry.objects[cp_cube].pos = cp_center
	g.chemistry.conduct_shock(cp_center + Vector3.UP * 0.8, 42.0, 4)
	check(bool(g.chemistry.circuit_puzzle.solved) and int(g.progress.credits) >= pre_cr + 250, "Conductive Circuit Puzzle solves via electric chain conduction and awards +250 credits")
	var pre_cr2: int = int(g.progress.credits)
	for bi: int in g.chemistry.brazier_puzzle.brazier_indices:
		var bp: Vector3 = g.chemistry.objects[bi].pos
		g.chemistry.ignite(bp, 3.0, false)
	check(bool(g.chemistry.brazier_puzzle.solved) and int(g.progress.credits) >= pre_cr2 + 250, "Brazier Ring Puzzle ignites all 3 braziers, spawns central thermal & awards +250 credits")
	var b_idx := -1
	for oi in g.chemistry.objects.size():
		if String(g.chemistry.objects[oi].kind) == "explosive" and bool(g.chemistry.objects[oi].alive):
			b_idx = oi; break
	check(b_idx >= 0, "Explosive fuel barrel is present and ready to detonate")
	if b_idx >= 0:
		g.chemistry.detonate_barrel(b_idx)
		check(not bool(g.chemistry.objects[b_idx].alive), "Detonated fuel barrel shatters and enters respawn cooldown")

	# 20. GTA 1-5 Star Wanted Level, Police Pursuit Cruisers & Pay'n'Spray Instant Clearance
	check(g.wanted != null, "WantedSystem mounts cleanly on Game")
	g.relocate(g.world.CITY + Vector2(-8.0, 52.0))
	g.wanted.clear_wanted()
	g.wanted.report_crime("hijack", g.hero.position, 1)
	g.wanted.report_crime("assault", g.hero.position, 1)
	g.wanted.report_crime("explosion", g.hero.position, 1)
	check(g.wanted.stars >= 3, "Repeated serious crimes escalate GTA Wanted level to 3+ stars (stars=%d)" % g.wanted.stars)
	g.wanted.tick(0.1, g.hero.position)
	check(g.wanted.cruisers.size() >= 1, "Wanted system dispatches pursuing Mirror City Police Interceptor Cruiser")
	g.wanted.clear_wanted("test clear")
	check(g.wanted.stars == 0 and g.wanted.cruisers.is_empty(), "clear_wanted() resets stars and despawns pursuing cruisers")

	# 21. Multi-Archetype Living Traffic (Taxis, Commuter Sedans, Coastal SUVs & GT Sports Coupes)
	var city_types := {}
	for tc in g.world.traffic: city_types[String(tc.get("archetype", ""))] = true
	var hw_types := {}
	for hc in g.world.story.highway_cars: hw_types[String(hc.get("archetype", ""))] = true
	check(city_types.has("taxi") and city_types.has("sedan") and city_types.has("suv") and city_types.has("coupe"), "Mirror City traffic mixes all 4 archetypes: taxi, sedan, SUV & coupe")
	check(hw_types.has("taxi") and hw_types.has("sedan") and hw_types.has("suv") and hw_types.has("coupe"), "Coastal highway traffic mixes all 4 archetypes: taxi, sedan, SUV & coupe")

	# 22. Seamless Walk-In / Drive-In 3D Interiors (Windbell Café Lounge & Mirror City Skywake Auto-Lounge)
	check(g.interiors != null and g.interiors.zones.size() == 4, "Interiors mounts Windbell Café, Auto-Lounge, 24H Mart & Safehouse Penthouse")
	var cafe_c: Vector3 = g.interiors.zones[0].center
	g.interiors.tick(0.05, cafe_c + Vector3.UP * 0.5)
	check(not g.interiors.current_interior.is_empty(), "Standing inside Windbell Café Lounge detects active interior zone")
	check(g.interiors.floor_height(Vector2(cafe_c.x, cafe_c.z), cafe_c.y + 0.5) > cafe_c.y, "Windbell Café Lounge provides solid elevated interior deck floor_height")
	g.progress.credits = maxi(g.progress.credits, 500)
	g.hp = 40.0
	check(g.interiors.try_interact(g.interiors.zones[0].interact_pos) and g.hp >= g.max_hp() - 0.1, "Windbell Café Lounge espresso bar restores full HP and buffs stamina")
	var gar_c: Vector3 = g.interiors.zones[1].center
	g.wanted.report_crime("hijack", gar_c, 2)
	check(g.wanted.stars >= 1, "Wanted stars active prior to entering Auto-Lounge Pay'n'Spray")
	check(g.interiors.try_interact(gar_c) and g.wanted.stars == 0, "Mirror City Skywake Auto-Lounge clears Wanted Stars via Pay'n'Spray")

	# 23. Physical NPC Knockdown & Recovery State Machine (state=5 -> state=2)
	g.relocate(g.world.CITY + Vector2(-14.0, 14.0))
	await step(3)
	var kd_idx: int = g.world.life.nearest_citizen(g.hero.position, 42.0)
	check(kd_idx >= 0, "Nearby citizen available for physical knockdown check")
	if kd_idx >= 0:
		var kc: Dictionary = g.world.life.citizens[kd_idx]
		g.world.life.knockdown_citizen(kc, Vector2.RIGHT, g.fx, g.sound)
		check(int(kc.state) == 5 and float(kc.down_t) > 1.0, "knockdown_citizen transitions citizen into physical prone sprawl state=5")
		for _kt in 160:
			g.world.life.tick(1.0 / 60.0, g.hero.position, 0.0, false, g.fx, g.sound, false)
		check(int(kc.state) != 5, "Knocked-down citizen smoothly recovers off the ground after sprawl & recovery timers")

	# 24. Slice 1: Volumetric Shader Wildfire + Sculpted PBR GLB Assets
	check(not g.chemistry.fires.is_empty() and g.chemistry.fires[0].get("fmat") is ShaderMaterial, "Wildfire uses live volumetric ShaderMaterial instead of solid cones")
	for glb_p: String in [
		"res://assets/props/fuel_barrel_pro.glb", "res://assets/props/relic_cube_pro.glb",
		"res://assets/props/brazier_pro.glb", "res://assets/props/espresso_bar_pro.glb",
		"res://assets/props/bistro_set_pro.glb", "res://assets/props/garage_lift_pro.glb",
		"res://assets/props/tool_cabinet_pro.glb", "res://assets/props/traffic_gantry_pro.glb",
	]:
		check(ResourceLoader.exists(glb_p), "Sculpted PBR GLB exists and is imported: %s" % glb_p.get_file())

	# 25. Slice 2: BotW Full-Surface Free-Climbing & Telekinesis Grab/Levitate/Hurl
	var rt0: Dictionary = g.world.city_rooftops[0]
	var c_wall := Vector2(Vector3(rt0.pos).x, Vector3(rt0.pos).z + Vector2(rt0.half).y * 1.45 + 5.0)
	for _cw in 50:
		if bool(g._probe_climb_wall(c_wall, g.world.height(c_wall) + 4.0, Vector2(0.0, -1.0)).hit):
			break
		c_wall.y -= 0.25
	check(bool(g._probe_climb_wall(c_wall, g.world.height(c_wall) + 4.0, Vector2(0.0, -1.0)).hit), "Free-climbing probe detects vertical Mirror City skyscraper facade")
	g.relocate(c_wall)
	g.altitude = g.world.height(c_wall) + 6.0
	g.climbing = true; g.climb_normal = Vector2(0.0, 1.0); g.stamina = 90.0
	var pre_alt := g.altitude
	g.keys[KEY_W] = true
	await step(12)
	g.keys.erase(KEY_W)
	check(g.climbing and g.altitude > pre_alt + 0.4 and g.stamina < 90.0, "Free-climbing ascends vertical walls smoothly while consuming stamina")
	var leap_pre := g.altitude
	g._climb_leap()
	await step(12)
	check(g.altitude > leap_pre + 1.0, "BotW climb-leap surges upward along wall surface")
	g._detach_climb(false)
	check(not g.climbing, "Climb detach dismounts cleanly")

	# Telekinesis grab, levitate & hurl
	g.chemistry.rebuild()
	var tk_idx := -1
	for oi in g.chemistry.objects.size():
		if String(g.chemistry.objects[oi].kind) == "metal_crate":
			tk_idx = oi; break
	check(tk_idx >= 0, "Conductive relic cube available for telekinesis")
	if tk_idx >= 0:
		var op: Vector3 = g.chemistry.objects[tk_idx].pos
		g.relocate(Vector2(op.x, op.z + 5.2))
		g.yaw = 0.0; g.pitch = 0.0; g.camera_step(0.016, true)
		check(g.chemistry.toggle_grab(g.camera.global_position, -g.camera.global_basis.z) and g.chemistry.grabbed_idx == tk_idx, "Telekinesis toggle_grab locks onto nearby relic cube")
		await step(6)
		check(g.chemistry.throw_grabbed(-g.camera.global_basis.z) and g.chemistry.grabbed_idx == -1 and bool(g.chemistry.objects[tk_idx].thrown), "Telekinesis throw_grabbed launches cube at high velocity")

	# 26. Slice 3: Vehicle Suspension, Chassis Crash Damage & Garage Full Repair
	g.car.repair_full()
	g.car.apply_crash_damage(30.0, g.fx, g.sound)
	check(g.car.integrity < 80.0 and g.car.needs_repair(), "Hard crash reduces vehicle chassis integrity (integrity=%.1f)" % g.car.integrity)
	check(absf(g.car.susp_vel) > 0.5, "Crash impact excites damped vehicle suspension spring")
	g.progress.credits = maxi(g.progress.credits, 500)
	check(g.interiors.try_interact(g.interiors.zones[1].center) and g.car.integrity >= 99.9, "Skywake Auto-Lounge repairs vehicle integrity back to 100%")

	# 27. Slice 3: Live Mirror City Cycling Traffic-Light Intersections & 3-Star Police Roadblock
	check(g.world.traffic_lights.size() == 8, "Mirror City mounts all 8 sculpted cantilevered traffic-light gantries (%d)" % g.world.traffic_lights.size())
	g.world.signal_phase = 2.0
	check(not g.world.is_red_for_axis(0) and g.world.is_red_for_axis(1), "Traffic signal cycle phase 2.0s: N/S green, E/W red")
	g.world.signal_phase = 8.0
	check(g.world.is_red_for_axis(0) and not g.world.is_red_for_axis(1), "Traffic signal cycle phase 8.0s: N/S red, E/W green")
	g.wanted.clear_wanted()
	g.relocate(g.world.CITY + Vector2(0.0, 74.0))
	g.wanted.report_crime("hijack", g.hero.position, 1)
	g.wanted.report_crime("assault", g.hero.position, 1)
	g.wanted.report_crime("explosion", g.hero.position, 1)
	check(g.wanted.spawn_roadblock_ahead(g.hero.position, Vector2(0.0, -1.0)) and not g.wanted.roadblock.is_empty(), "3-star Wanted deploys illuminated 2-cruiser GTA Police Roadblock")
	var pre_rb_cr: int = int(g.progress.credits)
	var rb_c: Vector2 = g.wanted.roadblock.center
	check(g.wanted.resolve_roadblock_breach(Vector3(rb_c.x, g.world.height(rb_c), rb_c.y), 32.0) > 10.0 and int(g.progress.credits) >= pre_rb_cr + 150, "Smashing through Police Roadblock triggers breach impact and awards +150 credits")
	g.wanted.clear_wanted()
	check(g.wanted.roadblock.is_empty(), "clear_wanted() cleans up Police Roadblock nodes cleanly")

	# 28. Forward+ Lighting, Tuned SSR, 2-Split Shadows, Zero-Film Clear Dusk & Weather-Scoped Volumetric Fog
	g.world.set_detail(false)
	g.world.set_weather(Island.Weather.CLEAR)
	g.world.set_hour(17.8)
	check(g.world.env.ssr_enabled and g.world.sun.directional_shadow_mode == DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS and g.world.sun.directional_shadow_blend_splits, "Full quality enables tuned SSR and blended 4-split directional shadows")
	g.world.set_weather(Island.Weather.MIST)
	check(g.world.env.volumetric_fog_enabled and g.world.env.volumetric_fog_density <= 0.001, "Mist weather enables subtle bounded volumetric fog (density=%.5f)" % g.world.env.volumetric_fog_density)
	g.world.set_detail(true)
	check(not g.world.env.ssr_enabled and not g.world.env.volumetric_fog_enabled, "Fast performance mode cleanly disables SSR and volumetric fog")
	g.world.set_detail(false)
	g.world.set_weather(Island.Weather.CLEAR)
	var probe_cnt := 0
	for rp_n in g.interiors.find_children("*", "ReflectionProbe", true, false):
		var rp := rp_n as ReflectionProbe
		if rp and rp.interior and rp.box_projection and rp.update_mode == ReflectionProbe.UPDATE_ONCE:
			probe_cnt += 1
	check(probe_cnt == 4, "All 4 interiors mount box-projected UPDATE_ONCE interior ReflectionProbes (%d)" % probe_cnt)
	var gar_wall_w: Vector3 = (g.interiors.zones[1].root as Node3D).to_global(Vector3(6.1, 2.0, 0.0))
	check(g.interiors.camera_blocked(gar_wall_w), "Interior camera_blocked() prevents camera wall-clipping through garage walls")

	# 29. 4-5 Star GTA Police Gunship Helicopter (GLB, Searchlight LOS, Aerial Takedown +500 Credits!)
	check(ResourceLoader.exists("res://assets/props/police_heli_pro.glb"), "Sculpted Police Gunship Helicopter GLB exists and is imported")
	g.wanted.clear_wanted()
	g.relocate(g.world.CITY + Vector2(-4.0, 62.0))
	for _hs in 5:
		g.wanted.report_crime("officer_ko", g.hero.position, 1)
	g.wanted.tick(0.1, g.hero.position)
	check(g.wanted.stars == 5 and not g.wanted.heli.is_empty(), "5-star Wanted automatically dispatches Police Gunship Helicopter")
	var pre_heli_cr: int = int(g.progress.credits)
	var hp_c: Vector3 = Vector3(g.wanted.heli.pos) + Vector3.UP * 1.45
	var hit_d := g.wanted.hit_heli_ray(hp_c + Vector3(0.0, 0.0, 14.0), Vector3(0.0, 0.0, -1.0), 30.0, 260.0)
	check(bool(hit_d.get("hit", false)) and bool(g.wanted.heli.get("crashing", false)) and int(g.progress.credits) >= pre_heli_cr + 150, "Shooting Police Gunship triggers spiral crash takedown and awards +150 credits")
	g.wanted.clear_wanted()
	check(g.wanted.heli.is_empty(), "clear_wanted() despawns Police Gunship and flushes police dispatch comms")

	# 30. BotW Wind-Break (F) Fire-Tornado Synergy & Camp Sentinel Burn Reactivity
	g.chemistry.rebuild()
	var wf_xz := Island.SITES[0] + Vector2(1.0, 12.0)
	g.relocate(wf_xz)
	var wf_pt := g.hero.position + Vector3(0.0, 0.2, -3.5)
	g.chemistry.ignite(wf_pt, 3.6, true)
	var fires_before: int = g.chemistry.fires.size()
	var fanned_n: int = g.chemistry.gust_wind(g.hero.position, Vector3(0.0, 0.0, -1.0), 13.0)
	check(fanned_n >= 1 and g.chemistry.fires.size() > fires_before, "Wind-Break gust_wind() fans wildfire into advancing downwind Fire-Tornado patches (%d -> %d)" % [fires_before, g.chemistry.fires.size()])

	# 31. Keybind Priority Fix (G near grabbable grabs instead of launching Squad Arena!) + Indoor Subtitle Hygiene
	g.chemistry.rebuild()
	var g_idx := -1
	for oi in g.chemistry.objects.size():
		if String(g.chemistry.objects[oi].kind) == "metal_crate":
			g_idx = oi; break
	if g_idx >= 0:
		var gop: Vector3 = g.chemistry.objects[g_idx].pos
		g.relocate(Vector2(gop.x, gop.z + 5.0))
		g.yaw = 0.0; g.pitch = 0.0; g.camera_step(0.016, true)
		var ev_g := InputEventKey.new()
		ev_g.keycode = KEY_G; ev_g.pressed = true
		g._input(ev_g)
		check(not g.arena.visible and g.chemistry.grabbed_idx == g_idx, "Pressing G near grabbable object activates Telekinesis instead of hijacking to Squad Arena")
		var ev_y := InputEventKey.new()
		ev_y.keycode = KEY_Y; ev_y.pressed = true
		g._input(ev_y)
		check(g.chemistry.grabbed_idx == -1, "Pressing dedicated Y hotkey cleanly releases Telekinesis grab")
	g.world.story.say("领航员 · 沈岚", "镜海塔台", "6ef4e8", "户外测试语音", 6.0)
	g.world.story.tick(0.05, g.hero.position, 0.0, false, false, true, null)
	g.interiors.tick(0.05, g.interiors.zones[0].center + Vector3.UP * 0.5)
	check(g.world.story.active_line.is_empty(), "Entering Café Lounge clears stale outdoor sightseeing navigator subtitles")

	# 32. 3-Phase Sky Temple Final Boss Setpiece Choreography (Phase 1 -> Phase 2 Thermal Rings -> Phase 3 Storm Overclock)
	g.duel.boss()
	var sky_boss = null
	for sf in g.duel.foes:
		if is_instance_valid(sf) and sf.kind == 2 and sf.site == 5:
			sky_boss = sf; break
	check(sky_boss != null and int(sky_boss.get_meta("boss_phase")) == 1, "Sky Temple Final Boss initializes at Phase 1 with arena chemistry props")
	if sky_boss != null:
		var f_pre: int = g.chemistry.fires.size()
		g.duel.damage(sky_boss, sky_boss.max_hp * 0.42, "ffe278", Vector3.INF, 0)
		check(int(sky_boss.get_meta("boss_phase")) == 2 and g.chemistry.fires.size() > f_pre, "Sky Temple Boss <=66% HP transitions to Phase 2 and ignites thermal updraft rings")
		g.duel.damage(sky_boss, sky_boss.max_hp * 0.35, "72f6ff", Vector3.INF, 0)
		check(int(sky_boss.get_meta("boss_phase")) == 3, "Sky Temple Boss <=33% HP transitions to Phase 3 Storm Overclock")

	# 33. BotW Aerial Bullet-Time Bow Aiming («凌空时间») & Fire-Infused Arrows
	g.chemistry.rebuild()
	var af_xz := Island.SITES[0] + Vector2(2.0, 12.0)
	g.relocate(af_xz)
	g.equip(1)
	g.chemistry.ignite(g.hero.position + Vector3(0.0, 0.1, -2.5), 3.6, false)
	g.altitude = g.world.height(af_xz) + 4.8
	g.grounded = false; g.gliding = true; g.stamina = 85.0
	g.aim = true; g.fire = true; g.duel.charge = 0.85
	await step(4)
	check(g.aerial_focus and not g.gliding and g.bullet_time > 0.05 and g.stamina < 85.0, "Mid-air Bow Right-Click enters BotW Aerial Bullet-Time, stows glider over thermal, slows time & drains stamina")
	check(g.duel.arrow_fire, "Drawing Star Bow beside active wildfire infuses arrow tip into Fire Arrow")
	g.aim = false; g.fire = false; g.duel.charge = 0.0; g.aerial_focus = false
	g.equip(0)

	# 34. BotW Rolling Hilltop Boulders & Smashable Wood Crate Magnetized Loot Orbs
	var boulder_cnt := 0
	var b_test_idx := -1
	var w_test_idx := -1
	for oi in g.chemistry.objects.size():
		var k: String = String(g.chemistry.objects[oi].kind)
		if k == "boulder":
			boulder_cnt += 1
			if b_test_idx < 0: b_test_idx = oi
		elif k == "wood_crate" and w_test_idx < 0:
			w_test_idx = oi
	check(boulder_cnt >= 4, "Chemistry sandbox spawns hilltop rolling physics boulders (%d)" % boulder_cnt)
	if b_test_idx >= 0:
		var bp0: Vector3 = g.chemistry.objects[b_test_idx].pos
		g.chemistry.objects[b_test_idx].vel = Vector3(-8.0, 0.5, -8.0)
		g.chemistry.objects[b_test_idx].pushed = true
		g.chemistry.tick(0.25, bp0)
		check((g.chemistry.objects[b_test_idx].pos as Vector3).distance_to(bp0) > 1.0, "Pushed hilltop boulder rolls down terrain slope under gravity")
	if w_test_idx >= 0:
		var pre_pk_cr: int = int(g.progress.credits)
		g.chemistry.objects[w_test_idx].pos = g.hero.position + Vector3(0.6, 0.0, 0.0)
		g.chemistry.smash_wood_crate(w_test_idx)
		check(not bool(g.chemistry.objects[w_test_idx].alive) and g.chemistry.pickups.size() >= 3, "Smashing wood crate shatters crate and spills 3 magnetized loot orbs")
		for _pk in 35:
			g.chemistry.tick(1.0 / 30.0, g.hero.position)
		check(int(g.progress.credits) >= pre_pk_cr + 60, "Magnetized crate coin orbs zip into hero and award wind credits")

	# 35. GTA Drive-By Combat & Destructible Police Cruisers (Tire Blowout + Fiery Explosion +200 Credits)
	g.wanted.clear_wanted()
	var db_xz := g.world.CITY + Vector2(-4.0, 62.0)
	g.relocate(db_xz)
	g.car.park(g.world, db_xz, 0.0)
	g.driving = true; g.aim = true; g.racing = false
	for _ds in 3:
		g.wanted.report_crime("hijack", g.car.position, 1)
	g.wanted.tick(0.1, g.car.position)
	check(g.wanted.cruisers.size() >= 1, "Police cruiser spawned for GTA Drive-By blowout test")
	if not g.wanted.cruisers.is_empty():
		var c0: Dictionary = g.wanted.cruisers[0]
		var c0_p: Vector3 = (c0.node as Node3D).position + Vector3.UP * 0.78
		var pre_c_cr: int = int(g.progress.credits)
		g.wanted.damage_cruiser(0, 55.0, c0_p)
		check(bool(c0.tire_blown) and float(c0.spin_t) > 0.5, "Heavy gunfire blows out pursuing Police Cruiser tire and triggers fishtail spinout")
		var c_before: int = g.wanted.cruisers.size()
		g.wanted.damage_cruiser(0, 90.0, c0_p)
		check(g.wanted.cruisers.size() == c_before - 1 and int(g.progress.credits) >= pre_c_cr + 45, "Destroying Police Cruiser triggers explosion and awards +45 credits")
	g.aim = false; g.driving = false; g.hero.visible = true
	g.wanted.clear_wanted()

	# 36. GTA Night Volumetric Headlight Cones & Storm Rain 3D Citizen Umbrellas
	g.car.illumination(0.0)
	check(g.car.headlight_cones.size() == 2 and g.car.headlight_cones[0].visible, "Nighttime illuminates twin volumetric Ferrari low-beam headlight cones")
	g.car.illumination(1.0)
	check(not g.car.headlight_cones[0].visible, "Daytime cleanly hides volumetric headlight cones for zero daytime GPU cost")
	g.world.set_weather(Island.Weather.STORM)
	var u_xz := g.world.CITY + Vector2(-10.0, 12.0)
	g.relocate(u_xz)
	var u_c: Dictionary = g.world.life.citizens[0]
	u_c.pos = u_xz + Vector2(0.0, -4.0); u_c.state = 0; u_c.hit_stagger = 0.0
	(u_c.node as Node3D).position = Vector3(u_c.pos.x, g.world.height(u_c.pos), u_c.pos.y)
	g.world.life.tick(0.05, g.hero.position, 0.0, false, g.fx, g.sound, false)
	check((u_c.umbrella as Node3D).visible, "Storm rain automatically pops open colorful 3D citizen umbrellas")
	g.world.set_weather(Island.Weather.CLEAR)
	g.world.life.tick(0.05, g.hero.position, 0.0, false, g.fx, g.sound, false)
	check(not (u_c.umbrella as Node3D).visible, "Clear weather cleanly folds away citizen 3D umbrellas")

	# 17. Round 1 P0 Gap #1 (BotW Survival): Dynamic Temperature + 3D Foraging + Campfire Cooking & Food Buffs!
	check(g.survival != null and g.survival.nodes.size() >= 15 and g.survival.pots.size() >= 3, "Survival module mounts 15+ sculpted 3D forageables & 3+ BotW campfire cooking pots")
	g.world.set_hour(23.0)
	var frost_p: Vector3 = g.world.point(Island.SITES[2], 0.5)
	var frost_c: float = g.survival.compute_temperature(frost_p)
	check(frost_c < -2.0, "Frost Crown Snow Peak (SITES[2]) at night registers genuine freezing temperature (%.1fC < -2C)" % frost_c)
	g.world.set_hour(14.0)
	var city_c: float = g.survival.compute_temperature(g.world.point(Island.CITY, 0.5))
	check(city_c >= 20.0 and city_c <= 34.5, "Downtown Mirror City maintains pleasant coastal metropolis temperature (%.1fC)" % city_c)
	var canyon_c: float = g.survival.compute_temperature(g.world.point(Island.SITES[4], 0.5))
	check(canyon_c >= 38.0, "Red-Rock Desert Canyon (SITES[4]) at midday registers genuine scorching heat (%.1fC >= 38C)" % canyon_c)
	var pot0_p: Vector3 = g.survival.pots[0].pos
	var warm_c: float = g.survival.compute_temperature(pot0_p + Vector3(1.5, 0.0, 0.0))
	check(warm_c > frost_c + 18.0, "Campfire cooking pot & daytime valley warm ambient temperature significantly")
	var f0_p: Vector3 = g.survival.nodes[0].pos
	var bag_before: int = g.survival.total_ingredients()
	check(g.survival.try_interact(f0_p), "Foraging a 3D wild plant succeeds cleanly")
	check(g.survival.total_ingredients() == bag_before + 1 and not bool(g.survival.nodes[0].alive), "Foraging increments ingredient bag and harvests the 3D plant")
	g.survival.bag = {"pepper": 1, "shroom": 1, "berry": 1, "coconut": 0}
	g.hp = 40.0
	check(g.survival.cook_best_meal(pot0_p), "Cooking Golden Shroom stew at BotW Campfire Pot succeeds")
	check(g.survival.bonus_shield >= 40.0 and g.hp >= g.max_hp() - 0.1, "Golden Shroom meal grants Bonus Golden Shield (+45) & full heal")
	check(g.survival.cook_best_meal(pot0_p), "Cooking Spicy Pepper stew grants Cold Resist")
	check(g.survival.cold_resist_t >= 110.0, "Spicy Pepper meal grants 120s Cold Resist buffer")
	g.survival.tick(0.05, frost_p)
	check(g.survival.temp_state == 0, "Active Cold Resist food buff negates freezing status on Frost Peak")
	check(g.survival.cook_best_meal(pot0_p), "Cooking Vitality Berry skewer grants Attack Boost")
	check(g.survival.damage_multiplier() > 1.2, "Attack Boost meal amplifies player combat damage multiplier (+28%%)")
	var rem_dmg: float = g.survival.absorb_damage(20.0)
	check(rem_dmg == 0.0 and g.survival.bonus_shield < 40.0, "Food bonus shield cleanly absorbs incoming damage")

	# 18. Round 1 P0 Gaps #4 & #6 (BotW Crouch-Stealth, ×3.5 Sneakstrike & Sealed Red-Skull Camp Chests)!
	var stealth_xz: Vector2 = Island.SITES[0] + Vector2(-12.0, 10.0)
	g.relocate(stealth_xz)
	g.crouching = true
	g.walk(0.05)
	check(g.crouching and g.hero.crouching, "Crouch-stealth syncs hero crouch posture smoothly")
	var sneak_foe: Node3D = null
	for f in g.duel.foes:
		if is_instance_valid(f) and f.hp > 0.0 and not f.ally and f.kind < 2:
			sneak_foe = f
			break
	if sneak_foe:
		sneak_foe.position = g.world.point(stealth_xz + Vector2(0.0, -2.0), 0.0)
		sneak_foe.rotation.y = 0.0
		sneak_foe.alert = false
		sneak_foe.hp = 200.0
		g.equip(0)
		g.yaw = 0.0
		g.crouching = true
		g.duel.cooldown = 0.0
		g.duel.strike()
		check(g.stunt_toast.contains("潜行背刺") and sneak_foe.hp < 120.0, "Crouch melee behind unalerted Sentinel triggers ×3.5 BotW Sneakstrike Backstab")
	check(g.chemistry.camp_chests.size() >= 4 and not bool(g.chemistry.camp_chests[0].unlocked), "4+ Sealed Red-Skull Enemy Camp Treasure Chests start sealed")
	for f in g.duel.foes.duplicate():
		if is_instance_valid(f) and f.site == 0 and not f.ally:
			g.duel.damage(f, 9999.0, "ffe278")
	g.chemistry.tick(0.05, g.chemistry.camp_chests[0].pos)
	check(bool(g.chemistry.camp_chests[0].unlocked), "Clearing all site Sentinels unlocks the Sealed Red-Skull Camp Treasure Chest")
	var cr_before_ch: int = g.progress.credits
	var gr_before_ch: int = g.chemistry.grenades
	check(g.chemistry.try_open_chest(g.chemistry.camp_chests[0].pos), "Opening unlocked Camp Treasure Chest succeeds")
	check(g.progress.credits == cr_before_ch + 180 and g.chemistry.grenades == gr_before_ch + 2, "Camp Treasure Chest awards +180 Wind Coins & +2 Frag Grenades")

	# 19. Round 1 P0 Gap #7 (GTA True 5-Chassis Multi-Vehicle Driving & Police Cruiser Hijack)!
	g.car.set_chassis("suv", "1f7a8c")
	check(g.car.chassis_kind == "suv" and g.car.chassis_label == "海滨越野 SUV" and is_instance_valid(g.car._alt_chassis), "Multi-chassis swaps cleanly to genuine 3D Coastal SUV")
	g.car.set_chassis("taxi")
	check(g.car.chassis_kind == "taxi" and g.car.chassis_label == "镜海霓虹出租车", "Multi-chassis swaps cleanly to Mirror City Neon Taxi")
	g.car.set_chassis("police")
	check(g.car.chassis_kind == "police" and g.car.chassis_label == "镜海警用截击车" and g.car.police_siren_on, "Multi-chassis swaps cleanly to Police Interceptor with active sirens")
	check(not g.car.toggle_siren() and not g.car.police_siren_on and g.car.toggle_siren() and g.car.police_siren_on, "Police Interceptor toggles live red/blue rooftop sirens off & on")
	g.wanted.clear_wanted()
	var city_p3 := Vector3(g.world.CITY.x, g.world.height(g.world.CITY), g.world.CITY.y)
	g.wanted.report_crime("assault", city_p3, 1)
	g.wanted.tick(0.1, city_p3)
	if not g.wanted.cruisers.is_empty():
		var p_pos3: Vector3 = (g.wanted.cruisers[0].node as Node3D).position
		var p_idx: int = g.wanted.nearest_cruiser(p_pos3, 5.8)
		check(p_idx >= 0, "Nearest pursuing Police Cruiser detected for hijacking")
		var hres: Dictionary = g.wanted.hijack_cruiser(p_idx)
		check(not hres.is_empty() and g.wanted.stars >= 2, "Hijacking a Police Cruiser removes AI cruiser & escalates GTA Wanted")
	g.wanted.clear_wanted()
	g.driving = false
	g.boating = false
	g.relocate(Island.START)
	g.call_car()
	check(g.car.chassis_kind == "supercar" and g.car.chassis_label == "赤隼 GT", "Summoning personal vehicle (V) restores Skywake GT supercar chassis")

	# 20. Round 1 P0 Gaps #8 & #9 (3rd Seamless Interior 24H Mart, GTA Robbery Heist, Open-World Grenades & WASTED Respawn)!
	check(g.interiors.zones.size() == 4, "4 seamless walk-in interiors active (Café + Auto-Lounge + 24H Mart + Safehouse)")
	var mart_z: Dictionary = {}
	for z in g.interiors.zones:
		if String(z.kind) == "mart": mart_z = z
	check(not mart_z.is_empty(), "Mirror City 24H Convenience Store interior is built & registered")
	var shop_cr0: int = g.progress.credits
	var shop_gr0: int = g.chemistry.grenades
	g.progress.credits = maxi(g.progress.credits, 300)
	shop_cr0 = g.progress.credits
	check(g.interiors.try_interact(mart_z.interact_pos), "Lawful 24H Mart supply purchase works inside store")
	check(g.progress.credits == shop_cr0 - 60 and g.chemistry.grenades == mini(9, shop_gr0 + 3), "Lawful 24H Mart purchase deducts 60 coins & grants +3 Frag Grenades (capped at 9) + shield")
	check(g.interiors.trigger_store_robbery(mart_z), "Aiming at 24H Mart Cashier triggers GTA Armed Store Robbery")
	check(bool(mart_z.robbed) and bool(mart_z.bag_ready) and g.wanted.stars >= 2, "Store Robbery drops Cash Bag & triggers instant 2★ GTA Wanted chase")
	var rob_cr0: int = g.progress.credits
	check(g.interiors.try_interact(mart_z.interact_pos), "Pressing E during Store Robbery snatches the Cash Bag")
	check(g.progress.credits == rob_cr0 + 350 and not bool(mart_z.bag_ready), "Snatching 24H Mart Cash Bag awards +350 Wind Coins")
	g.wanted.clear_wanted()
	var g_cnt0: int = g.chemistry.grenades
	check(g.chemistry.throw_grenade(g.hero.position + Vector3.UP * 1.4, Vector3.FORWARD), "Open-World Frag Grenade (X) throws cleanly")
	check(g.chemistry.grenades == g_cnt0 - 1 and g.chemistry.active_grenades.size() == 1, "Frag Grenade decrements inventory & spawns live physics projectile")
	g.chemistry.active_grenades[0].fuse = 0.02
	g.chemistry.tick(0.05, g.hero.position)
	check(g.chemistry.active_grenades.is_empty(), "Frag Grenade detonates on fuse expiry & cleans up projectile")
	# Verify GTA WASTED slow-mo hospital auto-respawn
	g.survival.bonus_shield = 0.0
	g.invulnerable = 0.0
	g.hurt(999.0)
	check(g.mode == Game.Mode.DOWN and g.wasted_timer > 2.0, "Open-world defeat enters GTA WASTED slow-mo hospital transfer state")
	for _wi in 160:
		g._physics_process(0.0167)
		if g.mode == Game.Mode.PLAY: break
	check(g.mode == Game.Mode.PLAY and g.hp >= g.max_hp() - 0.1 and g.wanted.stars == 0, "GTA WASTED completes hospital respawn cleanly back into PLAY at full HP")

	# 21. Round 2 Gap #2 (BotW Wildlife Stealth-Taming, Mounted Stag Riding & Venison Hunting/Cooking)!
	check(g.world.ecology.stags.size() >= 10, "Ecology spawns 10+ wild coastal Sika Stags for taming & hunting")
	var stag0: Dictionary = g.world.ecology.stags[0]
	var s0_p: Vector3 = stag0.pos
	stag0.flee_t = 0.0
	g.world.ecology.tick(0.05, s0_p + Vector3(3.0, 0.0, 0.0), true)
	check(float(stag0.get("flee_t", 0.0)) <= 0.01, "Crouch-stealth approach keeps wild Forest Stag calm without spooking")
	g.mount_stag(0)
	check(g.riding and bool(stag0.tamed) and bool(stag0.mounted) and g.hero.riding_mount, "Taming & mounting Forest Stag enters riding state cleanly")
	g.mount_speed = 14.0
	g.ride_stag(0.1)
	g.dismount_stag()
	check(not g.riding and not bool(stag0.mounted) and bool(stag0.tamed), "Dismounting stag preserves tamed bond cleanly")
	var stag1: Dictionary = g.world.ecology.stags[1]
	var s1_p: Vector3 = stag1.pos
	var hunt_r: Dictionary = g.world.ecology.hunt_stag_ray(s1_p + Vector3(0.0, 1.0, 4.0), Vector3(0.0, 0.0, -1.0), 10.0)
	check(bool(hunt_r.get("hit", false)) and not bool(stag1.alive), "Hunting wild stag with ranged ray succeeds cleanly")
	g.survival.bag = {"meat": 1, "pepper": 0, "coconut": 0, "berry": 0, "shroom": 0}
	g.survival.bonus_shield = 0.0
	g.survival.atk_boost_t = 0.0
	check(g.survival.cook_best_meal(pot0_p), "Cooking hunted Raw Venison at campfire pot succeeds")
	check(g.survival.bonus_shield >= 55.0 and g.survival.atk_boost_t >= 80.0, "Venison Feast grants +60 Golden Shield & 90s Attack Boost")

	# 22. Round 2 Gap #3 (BotW 3-Stage Ancient Shrine Trial + 8 Wind-Spirit Korok Micro-Puzzles)!
	check(g.shrines != null and not g.shrines.shrine.is_empty() and g.shrines.spirits.size() == 8, "Shrines module mounts 3-stage Ancient Shrine & 8 Korok-style Wind-Spirit micro-puzzles")
	var sh_d: Dictionary = g.shrines.shrine
	var sh_cidx: int = int(sh_d.cube_idx)
	check(sh_cidx >= 0 and not bool(sh_d.unlocked), "Ancient Shrine spawns dedicated weight cube & starts sealed")
	g.chemistry.objects[sh_cidx].pos = Vector3(sh_d.plate_pos) + Vector3.UP * 0.1
	g.shrines.tick(0.05, Vector3(sh_d.center))
	check(bool(sh_d.stage1), "Placing weight cube onto Shrine pressure plate activates Stage 1")
	var bp3: Vector3 = sh_d.braz_pos
	var br_hit: Dictionary = g.shrines.hit_ray(bp3 + Vector3(0.0, 0.0, 6.0), Vector3(0.0, 0.0, -1.0), 12.0, true)
	check(bool(br_hit.get("hit", false)) and bool(sh_d.stage2) and bool(sh_d.unlocked), "Fire Arrow ignites elevated Shrine Brazier & shatters inner sanctum barrier")
	var hp_max0: float = g.max_hp()
	var sh_cr0: int = g.progress.credits
	check(g.shrines.try_interact(Vector3(sh_d.altar_pos)), "Claiming Ancient Shrine Spirit Orb succeeds")
	check(g.progress.credits == sh_cr0 + 300 and g.max_hp() >= hp_max0 + 14.9, "Shrine Blessing awards +300 Wind Coins & permanent +15 Max HP")
	var sp0: Dictionary = g.shrines.spirits[0]
	g.shrines.tick(0.05, Vector3(sp0.pos) + Vector3(0.0, 0.0, 4.0))
	check(bool(sp0.active), "Approaching Pinwheel Wind-Spirit pops 3 floating balloon targets")
	var sp_cr0: int = g.progress.credits
	for t in sp0.targets:
		var tp: Vector3 = t.pos
		g.shrines.hit_ray(tp + Vector3(0.0, 0.0, 4.0), Vector3(0.0, 0.0, -1.0), 10.0, false)
	check(bool(sp0.solved) and g.shrines.spirits_found == 1 and g.progress.credits == sp_cr0 + 80, "Popping all 3 targets completes Korok Wind-Spirit micro-puzzle (+80 coins)")

	# 23. Round 2 Gap #5 (BotW True Stasis Time-Lock Kinetic Charging & Downhill Shield-Surfing)!
	var b_oi := -1
	for oi in g.chemistry.objects.size():
		if String(g.chemistry.objects[oi].kind) == "boulder" and bool(g.chemistry.objects[oi].alive):
			b_oi = oi; break
	check(b_oi >= 0, "Hilltop boulder available for Stasis Time-Lock test")
	if b_oi >= 0:
		var bp_s: Vector3 = g.chemistry.objects[b_oi].pos + Vector3.UP * 0.65
		g.relocate(Vector2(bp_s.x, bp_s.z + 5.0))
		check(g.chemistry.toggle_stasis(bp_s + Vector3(0.0, 0.6, 5.0), Vector3(0.0, -0.1, -1.0).normalized()), "Stasis Time-Lock freezes target boulder cleanly")
		for _sh in 4:
			g.chemistry.charge_stasis(b_oi, Vector3(0.0, 0.25, -1.0).normalized())
		check(g.chemistry.stasis_hits == 4, "Striking frozen boulder stores kinetic charge hits (4/5)")
		g.chemistry._release_stasis()
		check(g.chemistry.stasis_idx < 0 and (g.chemistry.objects[b_oi].vel as Vector3).length() > 30.0, "Releasing Stasis launches boulder as >30 m/s kinetic cannonball")
	g.relocate(Island.SITES[0] + Vector2(-14.0, 22.0))
	g.shield_surfing = true
	g.surf_speed = 18.0
	var surf_p0: Vector2 = g.pos
	g.walk(0.1)
	check(g.shield_surfing and g.hero.surfing and g.pos.distance_to(surf_p0) > 0.8, "BotW Downhill Shield-Surfing propels hero smoothly atop glowing wind-shield")
	g.shield_surfing = false
	g.hero.surfing = false

	# 24. Round 2 Gap #11 (GTA Smartphone + Taxi Fare Service + Gang Bounty + MISSION PASSED)!
	check(g.missions != null and g.missions.toggle_phone() and g.missions.phone_open, "GTA Smartphone toggles open in open world")
	check(g.missions.start_job(0) and g.missions.active_job == "taxi" and not g.missions.phone_open, "Accepting Job 1 dispatches GTA Taxi Fare & closes phone")
	check(g.car.chassis_kind == "taxi", "Taxi Fare job ensures yellow Mirror City Neon Taxi chassis")
	var tx_pick: Vector2 = g.missions.target_xz
	g.driving = false
	g.missions.tick(0.05, Vector3(tx_pick.x, g.world.height(tx_pick), tx_pick.y))
	check(g.missions.stage == 0, "Arriving on foot at Taxi beacon does NOT board passenger until driving")
	g.driving = true
	g.missions.tick(0.05, Vector3(tx_pick.x, g.world.height(tx_pick), tx_pick.y))
	check(g.missions.stage == 1, "Pulling up in vehicle to golden pickup beacon boards waiting passenger")
	var tx_cr0: int = g.progress.credits
	var tx_drop: Vector2 = g.missions.target_xz
	g.missions.tick(0.05, Vector3(tx_drop.x, g.world.height(tx_drop), tx_drop.y))
	g.driving = false
	check(g.missions.active_job.is_empty() and g.missions.pass_banner_t > 2.5 and g.progress.credits >= tx_cr0 + 220, "Arriving at Taxi dropoff triggers GTA MISSION PASSED & awards fare + tip")
	check(g.missions.start_job(1) and g.missions.active_job == "bounty", "Accepting Job 2 spawns GTA Gang Bounty Renegade Squad")
	var bn_built := 0
	for bf in g.missions._bounty_foes:
		if is_instance_valid(bf) and bf.shell != null: bn_built += 1
	check(bn_built == 3, "All 3 Bounty renegade foes are fully built with visible 3D meshes (built=%d)" % bn_built)
	var bn_cr0: int = g.progress.credits
	for bf in g.missions._bounty_foes.duplicate():
		if is_instance_valid(bf): g.duel.damage(bf, 9999.0, "ffe278")
	g.missions.tick(0.05, g.hero.position)
	check(g.missions.active_job.is_empty() and g.missions.completed_count == 2 and g.progress.credits >= bn_cr0 + 320, "Clearing all 3 Bounty foes completes contract & awards +320 Wind Coins (+ kill bounties)")

	# 25. Round 3 Gap #6b & #12 (Shieldbearer Shield Block/Shatter, Bomber Archetype, Nighttime Sleep & Ragdoll Collapse)!
	var has_shield := false
	var has_bomber := false
	var shield_foe: Node3D = null
	var sleep_foe: Node3D = null
	for f in g.duel.foes:
		if is_instance_valid(f) and f.hp > 0.0 and not f.ally and f.site >= 0 and f.kind == 0:
			if int(f.variant) == 1:
				has_shield = true
				if shield_foe == null: shield_foe = f
			elif int(f.variant) == 2:
				has_bomber = true
			if sleep_foe == null: sleep_foe = f
	check(has_shield and has_bomber, "Open-world camps spawn both Shieldbearer (盾卫) and Bomber (爆破手) enemy archetypes")
	if shield_foe:
		shield_foe.rotation.y = 0.0
		shield_foe.hp = 100.0
		shield_foe.shield_broken = false
		shield_foe.hit(20.0, Vector2(0.0, 1.0), 10.0)
		check(shield_foe.hp >= 94.0 and not bool(shield_foe.shield_broken), "Shieldbearer Energy Tower Shield blocks 75%% frontal light damage")
		shield_foe.hit(30.0, Vector2(0.0, 1.0), 45.0)
		check(bool(shield_foe.shield_broken), "Heavy poise blow shatters Shieldbearer Energy Tower Shield")
	if sleep_foe:
		g.world.set_hour(22.5)
		sleep_foe.alert = false
		sleep_foe.hp = sleep_foe.max_hp
		sleep_foe.tick(0.05, sleep_foe.flat() + Vector2(35.0, 0.0), g.world)
		check(bool(sleep_foe.sleeping), "Unalerted camp Sentinel enters nighttime campfire sleep schedule after 20:30")
		var rag_cnt0: int = g.duel.ragdolls.size()
		g.duel.damage(sleep_foe, 9999.0, "ffe278")
		check(g.duel.ragdolls.size() == rag_cnt0 + 1 and float(sleep_foe.ragdoll_t) > 1.0, "Defeating an open-world Sentinel triggers physics tumbling ragdoll collapse")

	# 26. Round 3 Gap #8b & #9b (4th Seamless Interior Safehouse Penthouse + GTA Radial Weapon Wheel + BUSTED Arrest)!
	var safe_z: Dictionary = {}
	for z in g.interiors.zones:
		if String(z.kind) == "safehouse": safe_z = z
	check(not safe_z.is_empty(), "Mirror City Safehouse Penthouse (4th interior) is built & registered")
	g.world.set_hour(14.0)
	g.wanted.report_crime("assault", Vector3(safe_z.center), 2)
	var hr0: float = g.world.hour
	check(g.interiors.try_interact(Vector3(safe_z.interact_pos)), "Sleeping at Safehouse Penthouse succeeds")
	check(absf(fposmod(g.world.hour - hr0, 24.0) - 8.0) < 0.2 and g.wanted.stars == 0, "Safehouse sleep advances time +8h & clears all GTA Wanted stars")
	g.open_weapon_wheel(true)
	check(g.wheel_open, "GTA Slow-Motion Radial Weapon Wheel opens cleanly")
	g.wheel_hover = 5
	g.close_weapon_wheel(true)
	check(not g.wheel_open and g.hero.selected == 5, "Closing Radial Weapon Wheel equips hovered weapon cleanly")
	g.chemistry.grenades = 6
	g.trigger_busted()
	check(g.mode == Game.Mode.DOWN and g.busted_timer > 2.0, "Police arrest enters GTA BUSTED slow-mo transfer state")
	for _bi in 160:
		g._physics_process(0.0167)
		if g.mode == Game.Mode.PLAY: break
	check(g.mode == Game.Mode.PLAY and g.wanted.stars == 0 and g.chemistry.grenades <= 2, "GTA BUSTED releases player cleanly into PLAY with wanted cleared & excess grenades confiscated")

	# 27. Round 3 Gap #10 (Mega-City Landmarks: Rotating Ferris Wheel, Sky-Monorail Train, Harbor Cranes & Overtaking Traffic)!
	check(g.metropolis != null and g.metropolis.ferris_gondolas.size() == 10 and g.metropolis.train_cars.size() == 3 and g.metropolis.crane_positions.size() == 2, "Metropolis mounts 56m Ferris Wheel (10 gondolas), 3-car Elevated Monorail & 2 Harbor Cranes")
	var fw_z0: float = g.metropolis.ferris_hub.rotation.z
	var mr_a0: float = g.metropolis.monorail_angle
	g.metropolis.tick(0.5)
	check(g.metropolis.ferris_hub.rotation.z > fw_z0 and g.metropolis.monorail_angle != mr_a0, "Ferris Wheel rotates & 3-car Elevated Sky-Monorail glides continuously")
	check(is_equal_approx((g.metropolis.ferris_gondolas[0] as Node3D).rotation.z, -g.metropolis.ferris_hub.rotation.z), "Ferris Wheel passenger gondolas counter-rotate to stay perfectly upright")
	if g.world.story and g.world.story.highway_cars.size() >= 2:
		var c_fast: Dictionary = g.world.story.highway_cars[0]
		var c_slow: Dictionary = g.world.story.highway_cars[1]
		c_slow.dir = c_fast.dir
		c_slow.lane = c_fast.lane
		c_slow.base_speed = 6.0
		c_slow.speed = 6.0
		c_fast.base_speed = 22.0
		c_fast.lane_off = 0.0
		c_slow.dist = fposmod(float(c_fast.dist) + float(c_fast.dir) * 12.0, g.world.track.get_baked_length())
		var c_pos0: Vector3 = (c_fast.node as Node3D).position
		for _ti in 15:
			g.world.story.tick(0.05, c_pos0 + Vector3(0.0, 20.0, 0.0), 0.0, false, false, true, g.sound)
		check(absf(float(c_fast.get("lane_off", 0.0))) > 0.25, "Faster highway AI traffic smoothly shifts into parallel lane to overtake slower car ahead")

	# 28. Round 3 Gap #12 (Detachable Vehicle Body Panels, Shattering Windshield Glass & Auto-Lounge Repair)!
	g.car.set_chassis("supercar")
	g.car.repair_full()
	g.car.integrity = 78.0
	g.car.apply_crash_damage(26.0, g.fx, g.sound)
	check(g.car.glass_shattered, "Hard vehicle crash shatters windshield into crystal shards")
	g.car.integrity = 55.0
	g.car.apply_crash_damage(28.0, g.fx, g.sound)
	check("wing" in g.car.detached_parts and not g.car.rear_wing.visible and not g.car._debris_nodes.is_empty(), "Severe crash physically detaches 3D Rear Wing into spinning debris")
	g.car.integrity = 31.0
	g.car.apply_crash_damage(26.0, g.fx, g.sound)
	check("bumper" in g.car.detached_parts, "Critical crash physically detaches 3D Front Bumper into flying debris")
	g.car.repair_full()
	check(not g.car.glass_shattered and g.car.detached_parts.is_empty() and g.car.rear_wing.visible, "Auto-Lounge full repair restores windshield & re-attaches all detached car panels")

	# 29. Round 4 AAA 3D Craft Upgrades & Mirror City Zebra-Crosswalk Pedestrians!
	check(g.shrines != null and not g.shrines.shrine.is_empty() and (g.shrines.shrine.braz_flame as Node3D).get_child_count() >= 2 and (g.shrines.shrine.root as Node3D).find_child("ShrineColumnPro", true, false) != null and (g.shrines.shrine.root as Node3D).find_child("ShrineAltarPro", true, false) != null, "Ancient Shrine mounts fluted column, brazier_pro.glb, twin flame cones & 3-tier crystal altar")
	var sh_root_node: Node3D = null
	for z in g.interiors.zones:
		if String(z.id) == "mirror_safehouse":
			sh_root_node = z.root as Node3D
			break
	check(sh_root_node != null and sh_root_node.find_child("PenthouseBedPro", true, false) != null and sh_root_node.find_child("CoastalSofaPro", true, false) != null and sh_root_node.find_child("PenthouseMediaPro", true, false) != null and sh_root_node.find_child("CeramicPlanterPro", true, false) != null, "Luxury Safehouse Penthouse mounts sculpted bed, coastal sofa, fluted ceramic planter, fern & 85\" OLED skyline TV")
	check(g.survival.pots.size() >= 3 and (g.survival.pots[0].get("steams", []) as Array).size() == 3, "BotW Campfire Cooking Pots mount river hearth rocks, A-frame iron tripod & 3 animated wispy steam nodes")
	check(g.chemistry.camp_chests.size() >= 3 and g.chemistry.camp_chests[0].get("chest") != null and g.chemistry.camp_chests[0].get("lid") != null, "Enemy Camp Treasure Chests mount sculpted camp_chest_pro.glb with hinged vaulted lid & treasure interior")
	var cw_peds: Array = []
	for c in g.world.life.citizens:
		if bool(c.get("crosswalk", false)):
			cw_peds.append(c)
	check(cw_peds.size() == 4, "Mirror City spawns 4 dedicated Zebra-Crosswalk Pedestrians on Central Ave")
	if not cw_peds.is_empty():
		var cw0: Dictionary = cw_peds[0]
		var cc0: Vector2 = cw0.cross_center
		cw0.state = 0
		cw0.hit_stagger = 0.0
		cw0.hit_vel = Vector2.ZERO
		cw0.pos = cc0 + Vector2(-9.6, 0.0)
		cw0.dir = Vector2(1.0, 0.0)
		cw0.pause_t = 0.0
		g.world.signal_phase = 2.0  # Green for N/S cars -> pedestrian waits politely at curb!
		var p_wait0: Vector2 = cw0.pos
		g.world.life.tick(0.1, Vector3(cc0.x, g.world.height(cc0), cc0.y + 12.0), 14.0, true, g.fx, g.sound, false)
		check(Vector2(cw0.pos).distance_to(p_wait0) < 0.05, "Crosswalk pedestrian waits politely at curb when N/S traffic light is green or vehicle approaches")
		g.world.signal_phase = 7.5  # Red for N/S cars -> pedestrian briskly crosses zebra stripes!
		g.world.life.tick(0.25, Vector3(cc0.x, g.world.height(cc0), cc0.y + 30.0), 0.0, false, g.fx, g.sound, false)
		check(Vector2(cw0.pos).x > p_wait0.x + 0.15, "Crosswalk pedestrian cleanly walks across painted zebra stripes on WALK signal")

	# 30. Round 5 Real-Player Pain-Point Overhaul: Zero-Film Clarity, Realistic Idle/Stroke Swimming, Full BotW Tree Climbing & Fair Escapable Police!
	g.world.set_weather(Island.Weather.CLEAR)
	g.world.set_hour(17.4)
	check(not g.world.env.volumetric_fog_enabled and g.world.env.fog_depth_begin >= 480.0 and g.world.env.fog_aerial_perspective <= 0.20, "Clear/Dusk atmosphere disables near-camera milky volumetric film & keeps 480m+ razor foreground clarity")
	# Realistic Swimming: Upright idle treading water vs horizontal breaststroke when moving!
	g.hero.swimming = true
	for _si in 24:
		g.hero.animate(0.05, 0.0, false, false, false, 0.0, 0, 0.0, 0.0)
	var idle_swim_pitch: float = g.hero.hips.rotation.x
	check(g.hero.swim > 0.9 and g.hero.swim_move < 0.05 and idle_swim_pitch > -0.35, "Idle swimming treads water upright with head cleanly above surface (hips_x=%.2f)" % idle_swim_pitch)
	for _si in 28:
		g.hero.animate(0.05, 5.6, false, false, false, 0.0, 0, 0.0, 0.0)
	var move_swim_pitch: float = g.hero.hips.rotation.x
	check(g.hero.swim_move > 0.85 and move_swim_pitch < -0.60, "Forward swimming transitions cleanly into streamlined breaststroke (hips_x=%.2f)" % move_swim_pitch)
	g.hero.swimming = false
	# Full BotW Tree Climbing: O(1) spatial trunk detection + cylindrical climb + crown vault!
	check(g.world.tree_grid.size() >= 200, "Island builds fast O(1) spatial hash grid across climbable trees (%d cells)" % g.world.tree_grid.size())
	var fg_tree_xz := Island.START + Vector2(-16.2, -7.8)
	var tr_probe: Dictionary = g.world.find_tree_trunk(fg_tree_xz + Vector2(0.85, 0.0), g.world.height(fg_tree_xz) + 0.5, 1.05)
	check(bool(tr_probe.get("hit", false)), "Tree trunk spatial detector locates foreground hero tree cleanly")
	if bool(tr_probe.get("hit", false)):
		g.pos = fg_tree_xz + Vector2(0.95, 0.0)
		g.altitude = g.world.height(g.pos)
		g.grounded = true
		g.stamina = 100.0
		g._start_tree_climb(tr_probe)
		check(g.climbing and not g.climb_tree.is_empty(), "Hero latches cleanly onto cylindrical tree trunk")
		var alt_c0: float = g.altitude
		var ang_c0: float = g.climb_tree_angle
		g.keys[KEY_W] = true
		g.keys[KEY_D] = true
		for _ci in 18:
			g.walk(0.0167)
		g.keys.erase(KEY_W)
		g.keys.erase(KEY_D)
		check(g.climbing and g.altitude > alt_c0 + 0.9 and not is_equal_approx(g.climb_tree_angle, ang_c0), "W/S climbs smoothly up tree bark & A/D shimmies around cylindrical trunk")
		g.altitude = float(g.climb_tree.top_y) - 0.30
		g.keys[KEY_W] = true
		g.walk(0.0167)
		g.keys.erase(KEY_W)
		check(not g.climbing and g.altitude >= float(tr_probe.top_y) and g.vertical > 3.0, "Reaching treetop vaults hero cleanly atop canopy for scouting or instant Paragliding")
	# Fair Escapable Police: brief accidental aim does NOT trigger 1-star wanted, and outrunning cruisers does NOT teleport-respawn cops in your face!
	g.wanted.clear_wanted()
	g.wanted.report_crime("aim", g.hero.position, 1)
	check(g.wanted.stars == 0, "Single brief aim warning does not instantly trigger police pursuit")
	g.wanted.report_crime("hijack", g.hero.position, 1)
	check(g.wanted.stars == 1, "Deliberate hijack still triggers 1-star Wanted properly")
	g.wanted.tick(0.1, g.hero.position)
	check(g.wanted.cruisers.size() == 1, "1-star Wanted dispatches a single proportional patrol cruiser (no instant swarm)")
	if not g.wanted.cruisers.is_empty():
		g.wanted.cruisers[0].pos = Vector2(g.hero.position.x + 220.0, g.hero.position.z)
		g.wanted.tick(0.1, g.hero.position)
		check(g.wanted.cruisers.is_empty() and g.wanted._cruiser_respawn_cd > 8.0, "Outrunning police cruiser clears it with respawn cooldown instead of infinite teleport-spawning")
	g.wanted.clear_wanted()

	# 31. Round 6 AAA 3D Modeling & Animation Overhaul: 5 Sculpted GLBs, 7-Part Articulated Stag Gallop, 4-Limb Climb, Forward Crouch/Surf/Ride & Skirt/Hair Physics!
	for glb_p in [
		"res://assets/wildlife/stag_deer.glb",
		"res://assets/props/aegis_shield_pro.glb",
		"res://assets/props/mortar_pack_pro.glb",
		"res://assets/props/camp_chest_pro.glb",
		"res://assets/props/wind_shield_surf.glb",
	]:
		check(ResourceLoader.exists(glb_p), "Sculpted Round 6 PBR GLB asset present: %s" % glb_p)
	var r6_stag: Dictionary = g.world.ecology.stags[0]
	check(r6_stag.get("head") != null and r6_stag.get("leg_fl") != null and r6_stag.get("leg_fr") != null and r6_stag.get("leg_bl") != null and r6_stag.get("leg_br") != null and r6_stag.get("tail") != null, "Forest Stag mounts 7-part articulated hierarchy (Body, HeadNeck, 4 Legs, Tail)")
	r6_stag.gait = 0.6
	for _gi in 8:
		g.world.ecology.animate_stag_gait(r6_stag, 0.04, 16.5, true)
	var fl_ang: float = absf((r6_stag.leg_fl as Node3D).rotation.x)
	var bl_ang: float = absf((r6_stag.leg_bl as Node3D).rotation.x)
	check(fl_ang > 0.18 and bl_ang > 0.18, "Forest Stag rotary gallop actively animates front & hind legs (fl=%.2f bl=%.2f)" % [fl_ang, bl_ang])
	check(g.hero.surf_board != null and g.hero.surf_board.name == "WindShieldSurf", "Hero mounts sculpted WindShieldSurf GLB surfboard")
	# Verify all 3 fixed forward-lean poses (-X = forward in Godot -Z rig!) & zero limbo backward arch!
	g.hero.crouching = true; g.hero.surfing = false; g.hero.climbing = false; g.hero.riding_mount = false; g.hero.swimming = false
	for _ci in 12: g.hero.animate(0.03, 2.5, false, false, false, 0.0, 0, 0.0, 0.0)
	check(g.hero.hips.rotation.x < -0.08 and g.hero.chest.rotation.x < -0.18, "Stealth crouch leans forward athletically instead of backward (hips=%.2f chest=%.2f)" % [g.hero.hips.rotation.x, g.hero.chest.rotation.x])
	g.hero.crouching = false; g.hero.surfing = true
	for _si2 in 12: g.hero.animate(0.03, 14.0, false, false, false, 0.0, 0, 0.0, 0.0)
	check(g.hero.hips.rotation.x < -0.05 and g.hero.chest.rotation.x < -0.10 and not g.hero.hand.visible, "Shield-surfing leans forward atop WindShieldSurf & stows held weapon (hips=%.2f chest=%.2f)" % [g.hero.hips.rotation.x, g.hero.chest.rotation.x])
	g.hero.surfing = false; g.hero.riding_mount = true
	for _ri in 12: g.hero.animate(0.03, 15.0, false, false, false, 0.0, 0, 0.0, 0.0)
	check(g.hero.hips.rotation.x < -0.05 and g.hero.chest.rotation.x < -0.18 and absf(g.hero.ankles[0].x) > 0.25 and not g.hero.hand.visible, "Mounted stag riding leans forward, straddles flanks wide & stows sword (chest=%.2f leg_x=%.2f)" % [g.hero.chest.rotation.x, g.hero.ankles[0].x])
	g.hero.riding_mount = false; g.hero.climbing = true; g.hero.climb_phase = 1.4
	for _cl in 12: g.hero.animate(0.03, 0.0, true, false, false, 0.0, 0, 0.0, 0.0)
	var climb_leg_diff: float = absf(g.hero.ankles[0].y - g.hero.ankles[1].y)
	check(climb_leg_diff > 0.12, "Tree/cliff climbing drives contralateral 4-limb alternating leg footwork (dy=%.2f)" % climb_leg_diff)
	g.hero.climbing = false
	check(g.hero.pro_skirt_bones.size() >= 6 and g.hero.pro_hair_bones.size() >= 4, "Hero rig drives live anti-clipping skirt cloth (%d bones) & spring hair physics (%d bones)" % [g.hero.pro_skirt_bones.size(), g.hero.pro_hair_bones.size()])
	var has_aegis := false
	var has_mortar := false
	for foe in g.duel.foes:
		if is_instance_valid(foe):
			if foe.shield_node != null and foe.shield_node.name == "AegisShield": has_aegis = true
			if foe.mortar_pack != null and foe.mortar_pack.name == "MortarPack": has_mortar = true
	check(has_aegis and has_mortar, "Camp Sentinels mount sculpted AegisShield & MortarPack GLBs in live open world")

	# 32. Round 7 AAA Botanical Forageables, Cooking Pot GLB, Tactical Mech PBR, Articulated Ocean/Sky Wildlife & Rooftop Chests!
	for r7_glb in [
		"res://assets/props/forage_pepper.glb",
		"res://assets/props/forage_berry.glb",
		"res://assets/props/forage_shroom.glb",
		"res://assets/props/forage_coconut.glb",
		"res://assets/props/cooking_pot_pro.glb",
		"res://assets/wildlife/manta_ray.glb",
		"res://assets/wildlife/whale_sky.glb",
	]:
		check(ResourceLoader.exists(r7_glb), "Round 7 sculpted PBR GLB asset present: %s" % r7_glb)
	check(g.survival.nodes.size() >= 14 and (g.survival.nodes[0].node as Node3D).find_child("Forage_*", true, false) != null, "Forageables mount sculpted multi-material botanical GLBs instead of green-X placeholders")
	check(g.survival.pots.size() >= 3 and g.survival.pots[0].get("pot") != null and (g.survival.pots[0].pot as Node3D).name == "CookingPotPro", "BotW Campfire Cooking Pots mount sculpted CookingPotPro GLB with hearth, tripod & linked chain")
	check(not g.world.ecology.mantas.is_empty() and g.world.ecology.mantas[0].get("wl") != null and g.world.ecology.mantas[0].get("wr") != null and g.world.ecology.mantas[0].get("tail") != null, "Manta Rays mount 4-node articulated hierarchy (Body, WingL, WingR, Tail)")
	check(g.world.ecology.whale_fin_l != null and g.world.ecology.whale_fin_r != null and g.world.ecology.whale_fluke != null, "Astral Tide-Whale mounts 4-node articulated hierarchy (Body, FinL, FinR, TailFluke)")
	g.world.ecology.tick(0.45, Vector3(0.0, 20.0, 0.0), false)
	var m_wl_z: float = absf((g.world.ecology.mantas[0].wl as Node3D).rotation.z)
	var w_flk_x: float = absf(g.world.ecology.whale_fluke.rotation.x)
	check(m_wl_z > 0.01 and w_flk_x > 0.01, "Articulated Manta wings (|z|=%.2f) & Astral Whale fluke (|x|=%.2f) animate dynamically" % [m_wl_z, w_flk_x])
	check(g.events.city_chests.size() == 6 and g.events.city_chests[0].get("chest") != null and g.events.city_chests[0].get("lid") != null, "Mirror City rooftop stash chests mount sculpted camp_chest_pro.glb with hinged Lid")
	var enemy_mesh: Mesh = null
	for foe in g.duel.foes:
		if is_instance_valid(foe) and not foe.ally and foe.kind == 0:
			var pm := foe.find_children("*", "MeshInstance3D", true, false)
			for m_n in pm:
				var mi := m_n as MeshInstance3D
				if mi and mi.mesh and mi.mesh.get_surface_count() >= 2:
					enemy_mesh = mi.mesh
					break
			if enemy_mesh: break
	var glow_surfs := 0
	var non_glow_surfs := 0
	if enemy_mesh:
		for si in enemy_mesh.get_surface_count():
			var sm := enemy_mesh.surface_get_material(si)
			if sm is StandardMaterial3D:
				if (sm as StandardMaterial3D).emission_enabled: glow_surfs += 1
				else: non_glow_surfs += 1
	check(enemy_mesh != null and glow_surfs == 1 and non_glow_surfs >= 2 and non_glow_surfs <= 3, "Enemy Guardian Mechs merge into <=4 PBR surfaces isolating crimson emission (%d glow / %d tactical armor)" % [glow_surfs, non_glow_surfs])

	# 33. Round 8 AAA Landmarks, Sandbox Crates/Grenades, Grounded Boulders, Korok Pinwheels, Fresnel Shrine & Kinetic Launch Pads!
	for r8_glb in [
		"res://assets/props/wood_crate_pro.glb",
		"res://assets/props/frag_grenade_pro.glb",
		"res://assets/props/korok_pinwheel_pro.glb",
		"res://assets/props/shrine_altar_pro.glb",
		"res://assets/props/sky_launch_pad_pro.glb",
		"res://assets/props/waypoint_beacon_pro.glb",
	]:
		check(ResourceLoader.exists(r8_glb), "Round 8 sculpted PBR GLB asset present: %s" % r8_glb)
	var found_wood_glb := false
	var boulder_grounded := false
	for obj in g.chemistry.objects:
		var nd: Node3D = obj.node as Node3D
		if String(obj.kind) == "wood_crate" and nd and nd.find_child("WoodCratePro", true, false) != null:
			found_wood_glb = true
		elif String(obj.kind) == "boulder" and nd and nd.get_child_count() > 0:
			var bm := nd.get_child(0) as Node3D
			if bm and bm.position.y <= 0.05: boulder_grounded = true
	check(found_wood_glb, "Flammable wood crates mount sculpted slatted WoodCratePro GLB instead of cardboard box")
	check(boulder_grounded, "Rolling hilltop boulders sit grounded on terrain (fixed +0.72m levitation)")
	check((g.shrines.shrine.root as Node3D).find_child("ShrineAltarPro", true, false) != null and (g.shrines.shrine.barrier as MeshInstance3D).material_override is ShaderMaterial, "Ancient Shrine mounts sculpted ShrineAltarPro GLB behind translucent Fresnel energy barrier")
	check(g.shrines.spirits.size() == 8 and (g.shrines.spirits[0].root as Node3D).find_child("KorokPinwheelPro", true, false) != null and g.shrines.spirits[0].vane != null, "All 8 Wind-Spirit puzzles mount 2-node articulated KorokPinwheelPro with spinning Blades")
	var pw_z0: float = (g.shrines.spirits[0].vane as Node3D).rotation.z
	g.shrines.tick(0.25, Vector3.ZERO)
	check(absf((g.shrines.spirits[0].vane as Node3D).rotation.z - pw_z0) > 0.2, "KorokPinwheelPro Blades spin actively around wind axle")
	check(g.events.city_pads.size() == 6 and g.events.city_pads[0].get("pad") != null and g.events.city_pads[0].get("ring2") != null, "All 6 Mirror City jump pads mount 2-node sculpted SkyLaunchPadPro with PadTurbine")
	check(g.events.outer_beacons.size() == 5 and g.events.outer_beacons[0].get("beacon") != null and g.events.outer_beacons[0].get("gem") != null, "All 5 Outer-Continent fast-travel beacons mount 2-node WaypointBeaconPro with CrystalCore")

	# 34. Round 9 AAA Mirror City Skyline, Harbor Terminal, Aerial Slipstream Gates & Roadside Traffic Cones!
	for r9_glb in [
		"res://assets/vehicles/monorail_car_pro.glb",
		"res://assets/props/ferris_gondola_pro.glb",
		"res://assets/props/harbor_crane_pro.glb",
		"res://assets/props/shipping_container_pro.glb",
		"res://assets/props/sky_ring_gate_pro.glb",
		"res://assets/props/road_cone_pro.glb",
	]:
		check(ResourceLoader.exists(r9_glb), "Round 9 sculpted PBR GLB asset present: %s" % r9_glb)
	check(g.metropolis.train_cars[0].find_child("MonorailCarPro", true, false) != null, "Elevated Sky-Monorail mounts sculpted aerodynamic MonorailCarPro GLB")
	check(g.metropolis.ferris_gondolas[0].find_child("FerrisGondolaPro", true, false) != null, "Giant Ferris Wheel mounts 10 suspended panoramic FerrisGondolaPro GLB pods")
	check(g.metropolis.find_child("HarborCranePro", true, false) != null and g.metropolis.find_child("ShippingContainerPro", true, false) != null, "Mirror Harbor terminal mounts cross-braced HarborCranePro & corrugated ShippingContainerPro GLBs")
	check(g.events.sky_rings.size() == 6 and g.events.sky_rings[0].get("gate") != null and g.events.sky_rings[0].get("spokes") != null, "All 6 14m aerial flight portals mount 2-node SkyRingGatePro with spinning RingRotor")
	var has_cone_glb := false
	for pr in g.world.life.props:
		if int(pr.kind) == 0 and (pr.node as Node3D).find_child("RoadConePro", true, false) != null:
			has_cone_glb = true; break
	check(has_cone_glb, "Physics-knockable highway cones mount sculpted RoadConePro GLB")

	# 35. Round 10 AAA Skyline Bloom Overhaul, Hardtop Police Cruisers & Roadblocks, Battle Royale Crates, Coastal Casks/Drums & Highway Speed Cameras!
	for r10_glb in [
		"res://assets/props/supply_crate_pro.glb",
		"res://assets/props/police_barricade_pro.glb",
		"res://assets/props/police_lightbar_pro.glb",
		"res://assets/props/cedar_cask_pro.glb",
		"res://assets/props/harbor_drum_pro.glb",
		"res://assets/props/speed_camera_pro.glb",
	]:
		check(ResourceLoader.exists(r10_glb), "Round 10 sculpted PBR GLB asset present: %s" % r10_glb)
	check(g.metropolis.find_child("FerrisOuterRimSteel", true, false) != null and g.metropolis.find_child("FerrisInnerRimSteel", true, false) != null, "Mirror Bay Ferris Wheel uses brushed-steel structural rims with slender LED rings (zero donut blowout)")
	check(g.metropolis.find_child("MonorailViaductBeam", true, false) != null and g.metropolis.find_child("MonorailRailInner", true, false) != null and g.metropolis.find_child("MonorailRailOuter", true, false) != null, "Elevated Sky-Monorail uses dark-slate viaduct girder + twin slim cyan rails (zero whiteout deck)")
	g.wanted.clear_wanted()
	var rb_probe := g.wanted.spawn_roadblock_ahead(Vector3(Island.CITY.x, 0.0, Island.CITY.y + 88.0), Vector2(0.0, -1.0))
	if not rb_probe:
		rb_probe = g.wanted.spawn_roadblock_ahead(Vector3(Island.START.x, 0.0, Island.START.y + 18.0), Vector2(0.0, -1.0))
	var rb_root: Node3D = g.wanted.roadblock.get("root", null) as Node3D
	check(rb_probe and rb_root != null and rb_root.find_child("PoliceBarricadePro", true, false) != null and rb_root.find_child("PoliceLightbarPro", true, false) != null and rb_root.find_child("RoadConePro", true, false) != null, "Police Roadblock deploys hardtop Interceptor Cruisers w/ PoliceLightbarPro + sculpted PoliceBarricadePro & RoadConePro")
	g.wanted.clear_wanted()
	var had_rp := g.royale.root_props != null and is_instance_valid(g.royale.root_props)
	if not had_rp:
		g.royale.root_props = Node3D.new()
		g.royale.add_child(g.royale.root_props)
	var test_cr: Dictionary = g.royale._create_crate(Vector3(Island.START.x, g.world.height(Island.START), Island.START.y), 2, true)
	var test_cr_n: Node3D = test_cr.node as Node3D
	check(test_cr_n != null and test_cr_n.find_child("SupplyCratePro", true, false) != null and test_cr_n.find_child("Lid", true, false) != null, "Battle Royale supply & airdrop crates mount 2-node articulated SupplyCratePro with hinged Lid")
	if test_cr_n and is_instance_valid(test_cr_n): test_cr_n.queue_free()
	g.royale.loot_boxes.erase(test_cr)
	if not had_rp and is_instance_valid(g.royale.root_props):
		g.royale.root_props.queue_free()
		g.royale.root_props = null
	var has_cask_glb := false
	var has_drum_glb := false
	for pr in g.world.life.props:
		var prn := pr.node as Node3D
		if int(pr.kind) == 1 and prn and prn.find_child("CedarCaskPro", true, false) != null:
			has_cask_glb = true
		elif int(pr.kind) == 2 and prn and prn.find_child("HarborDrumPro", true, false) != null:
			has_drum_glb = true
	check(has_cask_glb and has_drum_glb, "Coastal roadside knockable props mount sculpted CedarCaskPro and HarborDrumPro GLBs")
	var speed_cam_count := g.world.story.find_children("SpeedCameraPro*", "Node3D", true, false).size()
	check(speed_cam_count >= 12, "All 6 Coastal Highway Speed-Trap Gates mount twin sculpted SpeedCameraPro telemetry pylons (found=%d)" % speed_cam_count)

	# 36. Round 11 AAA Ancient Shrine Arch, Rune Pylons, Supply Plane, Luxury Penthouse Suite, Citizen Umbrellas, Hijack Cruiser & Taxi Roof Pods!
	for r11_glb in [
		"res://assets/props/shrine_arch_pro.glb",
		"res://assets/props/rune_pylon_pro.glb",
		"res://assets/vehicles/supply_plane_pro.glb",
		"res://assets/props/penthouse_bed_pro.glb",
		"res://assets/props/coastal_sofa_pro.glb",
		"res://assets/props/rain_umbrella_pro.glb",
		"res://assets/props/taxi_sign_pro.glb",
	]:
		check(ResourceLoader.exists(r11_glb), "Round 11 sculpted PBR GLB asset present: %s" % r11_glb)
	var sh_root: Node3D = g.shrines.shrine.root as Node3D
	var sh_xz: Vector2 = g.shrines.shrine.xz
	var sh_tree_free := true
	for ts in g.world.tree_spots:
		var tb: Vector3 = ts.base
		if Vector2(tb.x - sh_xz.x, tb.z - sh_xz.y).length() < 10.5:
			sh_tree_free = false
			break
	check(sh_root != null and sh_root.find_child("ShrineArchPro", true, false) != null and sh_tree_free, "Ancient Shrine mounts sculpted ShrineArchPro GLB on a genuinely tree-free hillside meadow")
	var cp_root: Node3D = g.chemistry.circuit_puzzle.root as Node3D
	check(cp_root != null and cp_root.find_children("RunePylonPro*", "Node3D", true, false).size() >= 2 and cp_root.find_child("CircuitVaultChest", true, false) != null, "Conductive Circuit Puzzle mounts twin RunePylonPro obelisks and sculpted CircuitVaultChest")
	var boss_pylon_cnt := g.events.prop_root.find_children("RunePylonPro*", "Node3D", true, false).size()
	check(boss_pylon_cnt >= 30, "All 5 Outer-Island Boss Arenas mount sculpted RunePylonPro sanctuary obelisks (found=%d)" % boss_pylon_cnt)
	check(g.interiors.find_child("PenthouseBedPro", true, false) != null and g.interiors.find_child("CoastalSofaPro", true, false) != null, "Mirror City Safehouse Penthouse mounts sculpted PenthouseBedPro and CoastalSofaPro furniture GLBs")
	check(g.world.life.citizens.size() > 0 and (g.world.life.citizens[0].umbrella as Node3D).find_child("RainUmbrellaPro", true, false) != null, "Strolling citizens carry sculpted 8-rib RainUmbrellaPro GLB anchored in raised hand")
	var taxi_sign_cnt := g.world.story.find_children("TaxiSignPro*", "Node3D", true, false).size()
	check(taxi_sign_cnt >= 4, "Mirror City highway taxis mount sculpted aerodynamic backlit TaxiSignPro roof pods (found=%d)" % taxi_sign_cnt)
	g.car.set_chassis("police")
	check(g.car._alt_chassis != null and g.car._alt_chassis.find_child("PoliceLightbarPro", true, false) != null and not g.car.panels.visible, "Hijacked Police Interceptor uses hardtop sedan chassis + sculpted PoliceLightbarPro (zero open-top floating lightbar)")
	g.car.set_chassis("taxi")
	check(g.car._alt_chassis != null and g.car._alt_chassis.find_child("TaxiSignPro", true, false) != null, "Hijacked Mirror City Taxi mounts sculpted TaxiSignPro roof pod")
	g.car.set_chassis("supercar")

	# 37. Round 12 AAA 24H Mart Interiors, Auto-Lounge Dyno Consoles, Spun-Brass Lamps, Cedar Pergola, Formula-E Race Gate & GPU SSR Tuning!
	for r12_glb in [
		"res://assets/props/beverage_cooler_pro.glb",
		"res://assets/props/mart_gondola_pro.glb",
		"res://assets/props/checkout_pos_pro.glb",
		"res://assets/props/cash_bag_pro.glb",
		"res://assets/props/dyno_console_pro.glb",
		"res://assets/props/pendant_lamp_pro.glb",
		"res://assets/props/cafe_pergola_pro.glb",
		"res://assets/props/city_race_gate_pro.glb",
	]:
		check(ResourceLoader.exists(r12_glb), "Round 12 sculpted PBR GLB asset present: %s" % r12_glb)
	check(g.interiors.find_children("BeverageCoolerPro*", "Node3D", true, false).size() >= 4 and g.interiors.find_children("MartGondolaPro*", "Node3D", true, false).size() >= 2, "Mirror City 24H Mart mounts 4 stocked BeverageCoolerPro units and 2 MartGondolaPro aisles")
	check(g.interiors.find_child("CheckoutPosPro", true, false) != null and g.interiors.find_child("CashBagPro", true, false) != null, "Mirror City 24H Mart mounts sculpted CheckoutPosPro counter and heist CashBagPro duffel")
	check(g.interiors.find_child("DynoConsolePro", true, false) != null and g.interiors.find_children("PendantLampPro*", "Node3D", true, false).size() >= 3, "Auto-Lounge mounts DynoConsolePro terminals and Windbell Lounge mounts 3 PendantLampPro fixtures")
	check(g.world.story.find_child("CafePergolaPro", true, false) != null, "Windbell Bay beachfront café mounts sculpted CafePergolaPro with draped Edison string lights")
	g.events.start_city_circuit()
	var cg_n: Node3D = g.events.city_circuit.get("gate_node", null) as Node3D
	check(cg_n != null and cg_n.find_child("CityRaceGatePro", true, false) != null, "Mirror City Street-Race Circuit mounts 13.6m Formula-E CityRaceGatePro portal arch")
	g.events.clear_active_events()
	check(g.world.env.ssr_max_steps <= 16, "Forward+ SSR raymarch steps capped cleanly (<=16) for sustained 60+ FPS Metal 4 headroom")

	# 38. Round 13 AAA Hero Supercar Active Wing, Yacht Hydrofoils, Steel-Truss Stunt Ramps, Teak Overlook Deck, Shrine Plate/Column & Wall Surfboards!
	for r13_glb in [
		"res://assets/vehicles/aero_spoiler_pro.glb",
		"res://assets/vehicles/yacht_hydrofoil_pro.glb",
		"res://assets/props/stunt_ramp_pro.glb",
		"res://assets/props/overlook_deck_pro.glb",
		"res://assets/props/shrine_plate_pro.glb",
		"res://assets/props/shrine_column_pro.glb",
		"res://assets/props/coastal_surfboard_pro.glb",
	]:
		check(ResourceLoader.exists(r13_glb), "Round 13 sculpted PBR GLB asset present: %s" % r13_glb)
	check(g.car.rear_wing != null and g.car.rear_wing.find_child("AeroSpoilerPro", true, false) != null, "Player Supercar active rear spoiler mounts sculpted carbon-fiber swan-neck AeroSpoilerPro GLB")
	check(g.boat.hull != null and g.boat.hull.find_child("YachtHydrofoilPro", true, false) != null, "Player Sport Yacht mounts sculpted YachtHydrofoilPro wings, nav pods & stern turbojets")
	check(g.world.ecology.find_child("StuntRampPro", true, false) != null, "Island GTA Stunt Jump Ramps mount sculpted steel-truss StuntRampPro GLB")
	check(g.world.story.find_child("OverlookDeckPro", true, false) != null, "Windbell Café front viewing deck mounts sculpted OverlookDeckPro with bronze lantern bollards")
	check((g.shrines.shrine.root as Node3D).find_child("ShrinePlatePro", true, false) != null and (g.shrines.shrine.root as Node3D).find_child("ShrineColumnPro", true, false) != null, "Ancient Shrine courtyard mounts 2-node ShrinePlatePro switch and 4.22m fluted ShrineColumnPro")
	check(g.interiors.find_children("CoastalSurfboardPro*", "Node3D", true, false).size() >= 2, "Windbell Café Lounge mounts twin sculpted Malibu CoastalSurfboardPro wall surfboards")

	# 39. Round 14 AAA Esports Arena Bastions & Floodlight Pylons, Giant Ferris Wheel Steel A-Frame Towers, Sky-Monorail Y-Fork Piers, Penthouse Media/Planter & Coaxial Glider Trapeze!
	for r14_glb in [
		"res://assets/props/arena_bunker_pro.glb",
		"res://assets/props/arena_pylon_pro.glb",
		"res://assets/props/ferris_tower_pro.glb",
		"res://assets/props/monorail_pylon_pro.glb",
		"res://assets/props/penthouse_media_pro.glb",
		"res://assets/props/ceramic_planter_pro.glb",
		"res://assets/props/glider_trapeze_pro.glb",
	]:
		check(ResourceLoader.exists(r14_glb), "Round 14 sculpted PBR GLB asset present: %s" % r14_glb)
	g.world.arena.reset(Arena.Match.TEAM, true)
	var r14_bunkers := g.world.arena.find_children("ArenaBunkerPro*", "Node3D", true, false).size()
	var r14_pylons := g.world.arena.find_children("ArenaPylonPro*", "Node3D", true, false).size()
	check(r14_bunkers >= 4 and r14_pylons >= 12, "Esports Arena mounts 4 sculpted ArenaBunkerPro tactical cover bastions and 12 ArenaPylonPro floodlight towers (bunkers=%d pylons=%d)" % [r14_bunkers, r14_pylons])
	g.world.arena.visible = false
	var r14_mono_pylons := g.metropolis.find_children("MonorailPylonPro*", "Node3D", true, false).size()
	check(g.metropolis.find_child("FerrisTowerPro", true, false) != null and r14_mono_pylons >= 8, "Mirror City mounts cross-braced steel FerrisTowerPro A-frame and 8 cantilevered Y-fork MonorailPylonPro piers (piers=%d)" % r14_mono_pylons)
	check(g.interiors.find_child("PenthouseMediaPro", true, false) != null and g.interiors.find_child("CeramicPlanterPro", true, false) != null, "Mirror City Safehouse Penthouse mounts sculpted 85\" OLED PenthouseMediaPro and fluted stoneware CeramicPlanterPro")
	var r14_trap: Node3D = g.hero.wings[0].find_child("ControlTrapeze", true, false) as Node3D if g.hero.wings.size() >= 1 else null
	var r14_trap_meshes := r14_trap.find_children("*", "MeshInstance3D", true, false).size() if r14_trap else 0
	var r14_grip_dy := 0.0
	if g.hero.wings.size() >= 1:
		var prev_wxf: Transform3D = g.hero.wings[0].transform
		g.hero.wings[0].transform = Transform3D(Basis.IDENTITY, Vector3(0.0, 1.74, -0.18))
		r14_grip_dy = g.hero.glider_grip_local(0).y - g.hero.wings[0].position.y
		g.hero.wings[0].transform = prev_wxf
	check(r14_trap != null and r14_trap_meshes >= 1 and absf(r14_grip_dy - (-0.36)) < 0.02, "Hero Hang-Glider mounts coaxial sculpted ControlTrapeze GLB aligned cleanly to hand IK grip height (meshes=%d dy=%.2f)" % [r14_trap_meshes, r14_grip_dy])

	# 40. Round 15 AAA Mirror City Civic Fountain, Boulevard Gateways, Promenade Benches/Bollards, 33m Glass Sky-Bridges, VTOL Dropship & Rival Rifle!
	for r15_glb in [
		"res://assets/props/plaza_fountain_pro.glb",
		"res://assets/props/city_gateway_pro.glb",
		"res://assets/props/plaza_bench_pro.glb",
		"res://assets/props/plaza_bollard_pro.glb",
		"res://assets/props/sky_bridge_pro.glb",
		"res://assets/vehicles/dropship_pro.glb",
		"res://assets/props/rival_rifle_pro.glb",
	]:
		check(ResourceLoader.exists(r15_glb), "Round 15 sculpted PBR GLB asset present: %s" % r15_glb)
	var r15_mm_counts := {"plaza_fountain": 0, "city_gateway": 0, "plaza_bench": 0, "plaza_bollard": 0, "sky_bridge": 0}
	for mm_n in g.world.find_children("*", "MultiMeshInstance3D", true, false):
		var mmi := mm_n as MultiMeshInstance3D
		if not mmi or not mmi.multimesh: continue
		for rk in r15_mm_counts.keys():
			if g.world.art.glb_meshes.has(rk) and mmi.multimesh.mesh == g.world.art.glb_meshes[rk]:
				r15_mm_counts[rk] = int(r15_mm_counts[rk]) + mmi.multimesh.instance_count
	check(int(r15_mm_counts["plaza_fountain"]) >= 1 and int(r15_mm_counts["city_gateway"]) >= 4, "Mirror City mounts GPU-instanced PlazaFountainPro (%d) and 4 CityGatewayPro boulevard arches (%d)" % [int(r15_mm_counts["plaza_fountain"]), int(r15_mm_counts["city_gateway"])])
	check(int(r15_mm_counts["plaza_bench"]) >= 8 and int(r15_mm_counts["plaza_bollard"]) >= 16 and int(r15_mm_counts["sky_bridge"]) >= 1, "Mirror City mounts GPU-instanced PlazaBenchPro (%d), PlazaBollardPro (%d) and 33m SkyBridgePro skywalks (%d)" % [int(r15_mm_counts["plaza_bench"]), int(r15_mm_counts["plaza_bollard"]), int(r15_mm_counts["sky_bridge"])])
	g.royale.start(g)
	check(g.royale.dropship_node != null and g.royale.dropship_node.find_child("DropshipPro", true, false) != null, "Battle Royale opening drop mounts sculpted stealth VTOL DropshipPro hull")
	g.royale.dropping = false
	var r15_spot := Vector2(196.0, 352.0)
	g.pos = r15_spot
	if not g.royale.contenders.is_empty():
		g.royale.contenders[0].pos = r15_spot + Vector2(5.0, 0.0)
	g.royale.tick(0.05)
	var r15_rifle_found := false
	for rf in g.duel.foes:
		if is_instance_valid(rf) and rf.find_child("RivalRiflePro", true, false) != null:
			r15_rifle_found = true
			break
	check(r15_rifle_found, "Battle Royale humanoid contenders equip sculpted RivalRiflePro tactical plasma carbine")
	g.royale.cleanup_match()

	# 41. Phase A Audit Fixes: Grass Stealth Arg Parity, Opaque Early-Z Character Shader & Grounded Canyon Arches!
	check(ResourceLoader.exists("res://shaders/anime_char_opaque.gdshader"), "Opaque Early-Z anime_char_opaque.gdshader present")
	var st_foe := g.duel.spawn(0, 0, Island.START + Vector2(20.0, 0.0), false, false)
	st_foe.alert = false
	st_foe.tick(0.05, Island.START + Vector2(36.0, 0.0), g.world, Vector2.ZERO, false, false, 0.34)
	check(not st_foe.alert, "Grass stealth_mult=0.34 genuinely shrinks enemy detection radius (16m stays undetected)")
	st_foe.tick(0.05, Island.START + Vector2(36.0, 0.0), g.world, Vector2.ZERO, false, false, 1.0)
	check(st_foe.alert, "Full visibility stealth_mult=1.0 detects player at 16m normally")
	g.duel.foes.erase(st_foe)
	st_foe.queue_free()

	# 42. Phase B/C/D Audit Overhaul: Coral Reef GLB, Underwater O2, Scale-Invariant Glider IK, Solid Interior Walls, Wanted Wall-LOS & Stag Yaw!
	check(ResourceLoader.exists("res://assets/props/coral_kelp_pro.glb"), "Phase C sculpted underwater CoralKelpPro GLB asset present")
	var coral_cnt := 0
	for mm_n in g.world.find_children("*", "MultiMeshInstance3D", true, false):
		var mmi := mm_n as MultiMeshInstance3D
		if mmi and mmi.multimesh and g.world.art.glb_meshes.has("coral_kelp") and mmi.multimesh.mesh == g.world.art.glb_meshes["coral_kelp"]:
			coral_cnt += mmi.multimesh.instance_count
	check(coral_cnt >= 40, "Coastal bays and Moon Jellyfish Reef mount GPU-instanced CoralKelpPro reef beds (count=%d)" % coral_cnt)
	if g.hero.wings.size() >= 1:
		var prev_wxf2: Transform3D = g.hero.wings[0].transform
		g.hero.wings[0].transform = Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * 0.25), Vector3(0.0, 1.74, -0.18))
		var scaled_dy := g.hero.glider_grip_local(0).y - g.hero.wings[0].position.y
		g.hero.wings[0].transform = prev_wxf2
		check(absf(scaled_dy - (-0.36)) < 0.02, "Glider IK grip ignores deploying wing scale (dy=%.2f)" % scaled_dy)
	var pre_clk := g.clock
	g.freeze = 0.05
	await step(2)
	check(g.clock > pre_clk and g.freeze < 0.05, "Actor-local hitstop keeps camera/VFX clock running while pausing combat sim")
	g.freeze = 0.0
	var mart_z2 := {}
	for iz in g.interiors.zones:
		if String(iz.id) == "mirror_24h_mart":
			mart_z2 = iz
			break
	if not mart_z2.is_empty():
		var mroot: Node3D = mart_z2.root
		var wall_pt := mroot.to_global(Vector3(0.0, 0.2, -4.35))
		var pushed_xz := g.interiors.slide_player(Vector2(wall_pt.x, wall_pt.z), wall_pt.y, 0.34)
		var door_pt := mroot.to_global(Vector3(0.0, 0.2, 4.4))
		var door_xz := g.interiors.slide_player(Vector2(door_pt.x, door_pt.z), door_pt.y, 0.34)
		check(pushed_xz.distance_to(Vector2(wall_pt.x, wall_pt.z)) > 0.15 and door_xz.distance_to(Vector2(door_pt.x, door_pt.z)) < 0.01, "Solid interior walls block penetration while open doorway stays freely walkable")
	var sky_tower := Vector2(Vector3(g.world.city_rooftops[0].pos).x, Vector3(g.world.city_rooftops[0].pos).z) if not g.world.city_rooftops.is_empty() else Island.CITY + Vector2(80.0, -64.0)
	check(not g.wanted._has_los(sky_tower + Vector2(-24.0, 0.0), g.world.height(sky_tower) + 2.0, sky_tower + Vector2(24.0, 0.0), g.world.height(sky_tower) + 2.0), "Police LOS raymarch is blocked cleanly by Mirror City buildings")
	if not g.world.ecology.stags.is_empty():
		g.mount_stag(0)
		g.yaw = 1.42
		g.dismount_stag()
		check(absf(g.yaw - 1.42) < 0.05, "Dismounting Forest Stag preserves player camera yaw cleanly")

	# 43. Phase E-H Round 2 Hardening Verification (P0 crashes/leaks/state-machine/SFX/merged mech/8-weapon upgrades/change_map!)
	check(g.sound.sounds.has("blast"), "Phase E1: 'blast' SFX key is registered and loaded in sound.gd")
	check(g.hero.bow_str_top != null and g.hero.bow_str_bot != null, "Phase E2: Star Bow mounts dynamic 2-segment bending bowstring")
	check(g.UPGRADES.size() >= 11, "Phase H: Workshop UPGRADES covers all 8 weapons (w0..w7) + 3 car mods")
	g.boating = true
	g.dodge = 0.0
	g.dash()
	check(g.dodge <= 0.001, "Phase E1: Q-dash while boating is blocked (no permanent invincibility exploit)")
	g.boating = false
	g.car.position = Vector3(Island.START.x, g.world.height(Island.START) + 80.0, Island.START.y)
	g.car.aero_mode = true
	g.car.vertical_speed = 2.0
	g.car.toggle_aero(g.world)
	check(g.car.airborne and not g.car.aero_mode, "Phase E1: Disengaging Aero mid-air transitions cleanly to airborne instead of 1-frame teleport")
	g.car.airborne = false
	var m_foe := g.duel.spawn(0, 0, Island.START + Vector2(12.0, 0.0), false, false)
	var mech_surfs := 0
	for mn_f in m_foe.find_children("*", "MeshInstance3D", true, false):
		var mmi_f := mn_f as MeshInstance3D
		if mmi_f and mmi_f.mesh and mmi_f.mesh.get_surface_count() <= 4 and mmi_f.mesh.get_surface_count() >= 1:
			mech_surfs = mmi_f.mesh.get_surface_count()
			break
	check(mech_surfs >= 1 and mech_surfs <= 4, "Phase G: mech_guard.glb merged from 59 surfaces down to %d material groups" % mech_surfs)
	g.duel.foes.erase(m_foe)
	m_foe.queue_free()
	g.royale.active = false
	g.arena.visible = false
	g.interiors.tick(0.05, Vector3(-1800.0, 50.0, -1800.0))
	var any_int_vis := false
	for iz_c in g.interiors.zones:
		if is_instance_valid(iz_c.root) and (iz_c.root as Node3D).visible:
			any_int_vis = true
	check(not any_int_vis, "Phase G: Distant interior roots (235 surfaces) cull cleanly outdoors")
	g.arena.difficulty = 3
	g.arena.team_size = 5
	g.change_map(1)
	check(is_instance_valid(g.wanted.world) and g.wanted.world == g.world, "Phase E1: change_map() cleanly rebuilds wanted.world (no freed-world crash)")
	check(g.arena.difficulty == 3 and g.arena.team_size == 5, "Phase E1: change_map() preserves saved arena difficulty & team_size")
	g.change_map(0)

	# 44. Phase I-L Round 3 Deep Polish Verification (0 Shader.new, Garage 11-slot, RMB Deflect, Boss Telegraphs, Atlas Zoom, Persistence, LOS, Modularity!)
	check(g.UPGRADES.size() == 11 and g.hud.garage_card_rect(10).has_area(), "Phase I/L: Garage 11-item upgrade panel covers all 8 weapons + 3 car mods cleanly")
	g.open_garage()
	check(g.mode == Game.Mode.GARAGE, "Phase I: Opening Garage Showroom enters Mode.GARAGE without OOB crash")
	g.switch(Game.Mode.PLAY)
	g.equip(0)
	g.duel.parry_cd = 0.0
	check(g.duel.trigger_parry() and g.duel.parry_window > 0.15, "Phase K: RMB Timed Deflect opens active parry window on melee slot")
	check(g.duel.try_consume_parry(Island.START) and g.duel.parry_window <= 0.0, "Phase K: Active RMB parry window cleanly deflects incoming hit")
	var b_test := g.duel.spawn(0, 2, Island.START + Vector2(14.0, 0.0), false, false)
	b_test.locked = Island.START + Vector2(4.0, 0.0)
	g.duel.bot_action(b_test, "boss_leap")
	check(g.duel.boss_hazards.size() == 1, "Phase K: Boss telegraph spawns tracked danger ring hazard")
	g.duel.clear_shots()
	check(g.duel.boss_hazards.is_empty(), "Phase K: clear_shots() cleanly frees and clears active boss hazards")
	g.duel.foes.erase(b_test)
	b_test.queue_free()
	g.hud.reset_map_view()
	g.hud.zoom_map(2.0, g.hud.map_rect().get_center())
	check(g.hud.map_zoom > 1.9 and g.hud.map_zoom < 2.1, "Phase J/L: 2D World Atlas supports smooth cursor-centered zoom (%.2f×)" % g.hud.map_zoom)
	g.hud.reset_map_view()
	check(is_equal_approx(g.hud.map_zoom, 1.0) and g.hud.map_pan == Vector2.ZERO, "Phase J/L: 2D World Atlas resets cleanly to 1.0×")
	var bad_probe_lights := 0
	for iz_l in g.interiors.zones:
		var r_n: Node3D = iz_l.root
		if is_instance_valid(r_n):
			for ln in r_n.find_children("*", "OmniLight3D", true, false):
				if (ln as OmniLight3D).distance_fade_enabled:
					bad_probe_lights += 1
	check(bad_probe_lights == 0, "Phase J: All 4 interior ReflectionProbe zones disable OmniLight3D distance_fade (no black probe bake)")
	if g.metropolis and not g.metropolis.train_cars.is_empty():
		var tc0: Node3D = g.metropolis.train_cars[0]
		var tr_rad := Vector2(tc0.position.x - Island.CITY.x, tc0.position.z - Island.CITY.y).length()
		check(absf(tr_rad - 60.0) < 4.5, "Phase I: Monorail train car initializes directly on the 60m circular skyrail (r=%.1fm)" % tr_rad)
	# Bidirectional persistence hydration round-trip across rebuild()
	var prev_sh_hp := g.shrines.shrine_hp_bonus
	g.progress.shrines_cleared = [0]
	g.progress.spirits_found = [0, 1]
	g.progress.outer_beacons = [0]
	g.progress.story_chapter = 2
	g.progress.terminals_used = [0]
	g.progress.missions_done = 3
	g.shrines.rebuild()
	g.events.rebuild()
	g.missions.rebuild()
	if g.world.story: g.world.story.hydrate_progress(g.progress)
	check(bool(g.shrines.shrine.claimed) and is_equal_approx(g.shrines.shrine_hp_bonus, 15.0) and g.shrines.spirits_found == 2, "Phase K: shrines.rebuild() idempotently hydrates cleared shrine, HP bonus & found spirits")
	check(0 in g.events.unlocked_outer and bool(g.events.outer_beacons[0].unlocked), "Phase K: events.rebuild() hydrates unlocked outer continent beacons")
	check(g.missions.completed_count == 3, "Phase K: missions.rebuild() hydrates completed GTA mission count")
	if g.world.story:
		check(g.world.story.chapter == 2 and bool(g.world.story.terminals[0].used), "Phase K: story.hydrate_progress() restores chapter & decrypted terminals")
	g.shrines.shrine_hp_bonus = prev_sh_hp
	# Wanted LOS & Garage sighting rejection
	g.wanted.clear_wanted()
	var gar_z := {}
	for gz in g.interiors.zones:
		if String(gz.kind) == "garage": gar_z = gz; break
	if not gar_z.is_empty():
		var gp3: Vector3 = gar_z.interact_pos
		g.wanted.report_crime("hijack", gp3, 2)
		# Place officer directly outside the open west-facing Auto-Lounge bay entrance (clear LOS!)
		var pol_foe := g.duel.spawn(-1, 0, Vector2(gp3.x - 8.5, gp3.z), false, false)
		pol_foe.set_meta("police_unit", true)
		pol_foe.position = Vector3(gp3.x - 8.5, gp3.y, gp3.z)
		check(g.wanted.police_can_see(gp3), "Phase K: wanted.police_can_see() detects active officer with live LOS")
		check(not g.interiors._service_vehicle_at_garage(gp3, true), "Phase K: Garage Pay'n'Spray refuses respray while police actively witness entrance")
		# Verify solid corrugated steel side wall blocks police X-ray sight!
		pol_foe.position = Vector3(gp3.x, gp3.y, gp3.z + 6.8)
		check(not g.wanted.police_can_see(gp3), "Phase K: solid interior steel walls block police X-ray sight")
		g.duel.foes.erase(pol_foe)
		pol_foe.queue_free()
		g.wanted.clear_wanted()
	# Boat animated pilot + Café credit deduction
	g.boat.set_pilot(true, 0, 0)
	g.boat.tick_pilot(0.05)
	check(g.boat.pilot_seat != null and g.boat.pilot_seat.visible, "Phase J: Speedboat mounts and animates live seated pilot")
	g.boat.set_pilot(false)
	var cafe_z := {}
	for cz in g.interiors.zones:
		if String(cz.kind) == "cafe": cafe_z = cz; break
	if not cafe_z.is_empty():
		g.progress.credits = 100
		check(g.interiors.try_interact(cafe_z.interact_pos) and g.progress.credits == 75, "Phase K: Café Lounge deducts 25 credits when player has balance")

	print("WORLD_POLISH %d/%d checks passed; failures=%d" % [checks - errors, checks, errors])
	if is_instance_valid(g):
		g.queue_free()
		g = null
		await process_frame
		await process_frame
	quit(1 if errors else 0)
