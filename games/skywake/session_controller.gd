class_name SkywakeSessionController
extends RefCounted
## Layer 3 Game Content Module (games/skywake/session_controller.gd)
## Extracted from game.gd (Strangler Decomposition): owns scene boot (_ready),
## companion spirit drone, map switching, mode switching (Arena/Party/Solo),
## damage/busted/wasted recovery, and main physics tick orchestration.

const Island = preload("res://island.gd")
const Arena = preload("res://arena.gd")
const Duo = preload("res://duo.gd")
const Pilot = preload("res://pilot.gd")
const Avatar = preload("res://avatar.gd")
const Vehicle = preload("res://vehicle.gd")
const Boat = preload("res://boat.gd")
const Encounters = preload("res://encounters.gd")
const Effects = preload("res://effects.gd")
const Sound = preload("res://sound.gd")
const Progress = preload("res://progress.gd")
const Royale = preload("res://royale.gd")
const Events = preload("res://events.gd")
const Chemistry = preload("res://chemistry.gd")
const Wanted = preload("res://wanted.gd")
const Interiors = preload("res://interiors.gd")
const Survival = preload("res://survival.gd")
const Shrines = preload("res://shrines.gd")
const Missions = preload("res://missions.gd")
const Metropolis = preload("res://metropolis.gd")
const HUD = preload("res://hud.gd")


static func ready_boot(g: Node) -> void:
	g.add_child(g.world)
	g.party.name = "Party"
	var args := OS.get_cmdline_user_args()
	if DisplayServer.get_name() == "headless" and "--match-server" in args:
		g.headless_test = true
		g.add_child(g.party)
		g.party.serve(args)
		return
	g.duo = Duo.new()
	g.hero = Avatar.new()
	g.car = Vehicle.new()
	g.fx = Effects.new()
	g.sound = Sound.new()
	g.camera = Camera3D.new()
	g.hud = HUD.new()
	g.progress.read()
	g.world.map_id = g.progress.current_map
	g.world.build()
	g.world.set_meta("interiors_ref", g.interiors)
	g.world.set_meta("shrines_ref", g.shrines)
	g.world.set_meta("metropolis_ref", g.metropolis)
	if g.world.story: g.world.story.hydrate_progress(g.progress)
	g.add_child(g.fx)
	g.add_child(g.car)
	g.boat = Boat.new()
	g.add_child(g.boat)
	g.sync_mods()
	g.add_child(g.sound)
	g.load_preferences()
	g.add_child(g.hero)
	g.hero.terrain = g.world
	g.shadow = g.world.art.blob(g, Vector2(1.11, 0.98))
	g.add_child(g.camera)
	for offset: Vector2 in Arena.COVER:
		var extent: Vector2 = Arena.HALF + Vector2.ONE * g.CAMERA_RADIUS
		var low: Vector2 = Arena.CENTER + offset - extent
		g.camera_boxes.append(AABB(Vector3(low.x, Arena.FLOOR, low.y), Vector3(extent.x * 2.0, Arena.TOP + 0.12, extent.y * 2.0)))
	g.get_viewport().size_changed.connect(g._on_viewport_resized)
	g.sync_render_scale()
	g.camera.current = true
	g.camera.near = 0.18
	g.camera.far = 9600.0
	g.camera.fov = 58.0
	g.duel.prepare(g)
	for i in g.progress.lit: g.mark_lit(i)
	g.make_shards()
	g.checkpoint_ring = g.world.art.node(g)
	g.checkpoint_ring.add_child(preload("res://assets/scifi/checkpoint_gate.glb").instantiate())
	g.checkpoint_ring.visible = false
	g.car.color_index = g.progress.car_paint % Vehicle.PAINTS.size()
	if not g.progress.car_custom_paint.is_empty():
		g.car.apply_custom_paint(g.progress.car_custom_paint)
	else:
		g.car.apply_paint()
	g.car.park(g.world, Island.START + Vector2(5.68, -4.55), 0.24)
	g.boat.dock(g.world, Vector2(-45.0, 625.0), -0.55)
	g.relocate(Island.START)
	build_spirit(g)
	g.portrait()
	g.frame_title()
	g.reset_physics_interpolation()
	var layer := CanvasLayer.new()
	g.add_child(layer)
	g.hud.game = g
	layer.add_child(g.hud)
	g.hud.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	g.duo.name = "Duo"
	g.add_child(g.duo)
	g.add_child(g.party)
	g.royale = Royale.new()
	g.royale.name = "Royale"
	g.add_child(g.royale)
	g.cs_mode = CSDefusal.new()
	g.cs_mode.name = "CSDefusal"
	g.add_child(g.cs_mode)
	g.events = Events.new()
	g.add_child(g.events)
	g.events.setup(g)
	g.chemistry = Chemistry.new()
	g.add_child(g.chemistry)
	g.chemistry.setup(g)
	g.wanted = Wanted.new()
	g.add_child(g.wanted)
	g.wanted.setup(g)
	g.interiors = Interiors.new()
	g.add_child(g.interiors)
	g.interiors.setup(g)
	g.survival = Survival.new()
	g.add_child(g.survival)
	g.survival.setup(g)
	g.shrines = Shrines.new()
	g.add_child(g.shrines)
	g.shrines.setup(g)
	g.missions = Missions.new()
	g.add_child(g.missions)
	g.missions.setup(g)
	g.metropolis = Metropolis.new()
	g.add_child(g.metropolis)
	g.metropolis.setup(g)
	g.world.set_meta("interiors_ref", g.interiors)
	g.world.set_meta("shrines_ref", g.shrines)
	g.world.set_meta("metropolis_ref", g.metropolis)
	g.world.set_meta("ecology_ref", g.world.ecology)
	g.world.set_meta("chemistry_ref", g.chemistry)
	g._hydrate_sky_relics()
	g._sync_saved_paint_label()
	g.hp = g.max_hp()
	init_mode_controller(g)
	g.next_goal()
	if g.progress.read_error != OK: g.notify("原存档无法读取，本次不覆盖存档", 6.0)
	elif g.preferences_error != OK: g.notify("原设置无法读取，更改仅本次有效", 6.0)
	print("Skywake | ready · terrain ", Island.EDGE * 2.0, "m · circuit ", roundi(g.world.track.get_baked_length()), "m · ", g.duel.foes.size(), " guardians")


static func init_mode_controller(g: Node) -> void:
	var ctrl := CoreModeStateController.from_json_file("res://data/skywake/state_matrix.json")
	ctrl.register_cleanup("cancel_aim", func():
		g.aim = false
		g.aerial_focus = false
	)
	ctrl.register_cleanup("holster_weapon", func():
		g.aim = false
		if g.duel: g.duel.reset_action()
	)
	ctrl.register_cleanup("clear_attack_hitbox", func():
		if g.duel: g.duel.reset_action()
	)
	ctrl.register_cleanup("stow_glider", func():
		g.gliding = false
	)
	ctrl.register_cleanup("exit_water_pose", func():
		g.swimming = false
	)
	ctrl.register_cleanup("release_climb_grip", func():
		if g.climbing: g._detach_climb(false)
	)
	ctrl.register_cleanup("unbind_vehicle_sockets", func():
		if g.driving:
			g.driving = false
			if g.car: g.car.set_driver(false)
	)
	ctrl.register_cleanup("reset_hand_ik", func():
		if is_instance_valid(g.hero): g.hero.climbing = false
	)
	ctrl.register_cleanup("reset_fov", func(): g.fov_punch = 0.0)
	ctrl.register_cleanup("clear_stagger_timer", func(): g.freeze = 0.0)
	for noop_hook in [
		"reset_foot_ik", "draw_weapon", "bind_vehicle_sockets", "play_land_impact",
		"deploy_glider", "bind_glider_sockets", "reset_swim_pitch", "restore_foot_collision",
		"apply_vehicle_shake", "advance_combo_step", "trigger_hitstop", "refresh_stagger_timer",
	]:
		ctrl.register_cleanup(noop_hook, func(): pass)
	g.mode_ctrl = ctrl
	var manifest_v: Variant = CoreDataSchemas.load_json("res://data/skywake/asset_manifest.json")
	var react_v: Variant = CoreDataSchemas.load_json("res://data/skywake/reaction_matrix.json")
	var m_ok := manifest_v is Dictionary and bool(CoreDataSchemas.validate_asset_manifest(manifest_v as Dictionary, false).get("ok", false))
	var r_ok := react_v is Dictionary and bool(CoreDataSchemas.validate_reaction_matrix(react_v as Dictionary).get("ok", false))
	g.contracts_verified = ctrl.is_valid() and m_ok and r_ok
	if not g.contracts_verified:
		push_warning("Skywake boot contract verification failed (matrix=%s manifest=%s reaction=%s)" % [str(ctrl.is_valid()), str(m_ok), str(r_ok)])


static func dispatch_mode_event(g: Node, event_name: String) -> Dictionary:
	if g.mode_ctrl == null:
		return {"changed": false, "prev": "", "next": "", "fired_cleanups": PackedStringArray(), "unhandled_cleanups": PackedStringArray()}
	return g.mode_ctrl.dispatch(event_name)


static func build_spirit(g: Node) -> void:
	g.spirit = g.world.art.node(g)
	g.spirit.name = "WindSpirit"
	g.spirit.scale = Vector3.ONE * 0.36
	var drone: Node3D = preload("res://assets/props/recon_drone.glb").instantiate()
	var shell_m := StandardMaterial3D.new()
	shell_m.albedo_color = Color(0.14, 0.20, 0.28)
	shell_m.metallic = 0.78
	shell_m.roughness = 0.24
	shell_m.clearcoat_enabled = true
	shell_m.clearcoat = 0.90
	var glow_m := StandardMaterial3D.new()
	glow_m.albedo_color = Color("5ef8ff")
	glow_m.emission_enabled = true
	glow_m.emission = Color("5ef8ff")
	glow_m.emission_energy_multiplier = 3.2
	for mi_n in drone.find_children("*", "MeshInstance3D", true, false):
		var mi := mi_n as MeshInstance3D
		if not mi or not mi.mesh: continue
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		for s in mi.mesh.get_surface_count():
			var sm := mi.mesh.surface_get_material(s)
			var sn := sm.resource_name.to_lower() if sm else ""
			if "glow" in sn or "eye" in sn or "lens" in sn or "light" in sn:
				mi.set_surface_override_material(s, glow_m)
			else:
				mi.set_surface_override_material(s, shell_m)
	var eye_orb: MeshInstance3D = g.world.art.piece(g.spirit, "orb", Vector3(0.0, 0.08, -0.45), Vector3(0.24, 0.24, 0.14), "68f8ff", 3.6)
	var halo_ring: MeshInstance3D = g.world.art.piece(g.spirit, "ring", Vector3(0.0, 0.06, 0.0), Vector3(1.15, 0.10, 1.15), "5ef4eb", 2.2)
	eye_orb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	halo_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	g.spirit.add_child(drone)
	g.spirit_ring = halo_ring
	g.spirit_pos = g.hero.position + Vector3(1.05, 1.55, 0.42)
	g.spirit.position = g.spirit_pos


static func tick_spirit(g: Node, dt: float) -> void:
	if not g.spirit: return
	var active_vis: bool = g.mode == g.Mode.PLAY and not g.arena.visible and not g.party.active and not g.swimming and (g.driving or g.boating or g.hero.visible)
	g.spirit.visible = active_vis
	if not active_vis: return
	var t: float = g.world.time
	var goal_pos: Vector3 = g.hero.position + Vector3(0.82, 1.68, 0.38)
	var face_yaw: float = g.hero.rotation.y
	if g.mode == g.Mode.TITLE:
		goal_pos = g.hero.position + Vector3(1.12, 1.82 + sin(t * 2.1) * 0.09, -0.65)
		face_yaw = 0.18
	elif g.driving:
		var right: Vector3 = g.car.basis.x
		var back: Vector3 = g.car.basis.z
		var hover := 2.75 if g.car.aero_mode else 2.55
		goal_pos = g.car.position - right * 3.65 + Vector3.UP * (hover + sin(t * 3.2) * 0.20) - back * 0.75
		face_yaw = g.car.yaw
	elif g.gliding:
		goal_pos = g.hero.wing_tip(1) + Vector3(0.75, 0.38 + sin(t * 3.8) * 0.16, -0.35)
		face_yaw = g.hero.rotation.y
	else:
		var right := Vector3(cos(g.hero.rotation.y), 0.0, -sin(g.hero.rotation.y))
		var fwd := Vector3(-sin(g.hero.rotation.y), 0.0, -cos(g.hero.rotation.y))
		if g.aim:
			goal_pos = g.hero.position - right * 1.12 - fwd * 0.72 + Vector3.UP * (1.92 + sin(t * 2.6) * 0.10)
		else:
			goal_pos = g.hero.position + right * 1.18 + fwd * 0.45 + Vector3.UP * (1.76 + sin(t * 2.6) * 0.14)
	var lag := 1.0 if dt <= 0.0 else 1.0 - exp(-dt * (11.0 if g.driving or g.gliding else 6.5))
	g.spirit_pos = g.spirit_pos.lerp(goal_pos, lag)
	g.spirit.position = g.spirit_pos
	g.spirit.rotation.y = lerp_angle(g.spirit.rotation.y, face_yaw, lag)
	g.spirit.rotation.z = sin(t * 2.4) * 0.11
	if g.spirit_ring: g.spirit_ring.rotation.y += dt * 1.85
	var flap := sin(t * (11.0 if g.gliding or g.driving else 6.2)) * (0.34 if g.gliding or g.driving else 0.22)
	for i in g.spirit_wings.size():
		var side: float = float(i) * 2.0 - 1.0
		g.spirit_wings[i].rotation.z = side * (0.14 + flap)
		g.spirit_wings[i].rotation.y = -side * 0.24


static func change_map(g: Node, next_id: int) -> void:
	var target_id := posmod(next_id, Island.MAP_NAMES.size())
	if g.world and g.world.map_id == target_id: return
	g.reset_locomotion_state()
	g.npc_menu.active = false
	g.oxygen = 100.0
	if g.wanted: g.wanted.clear_wanted()
	if g.events: g.events.clear_active_events()
	if g.missions: g.missions.cancel_active()
	if g.interiors: g.interiors.current_interior = ""
	if g.duel:
		g.duel.clear_shots()
		for rf in g.duel.ragdolls:
			if is_instance_valid(rf): rf.queue_free()
		g.duel.ragdolls.clear()
	var old_diff: int = g.arena.difficulty if is_instance_valid(g.arena) else 1
	var old_size: int = g.arena.team_size if is_instance_valid(g.arena) else 3
	var old_world: Node = g.world
	if old_world:
		g.remove_child(old_world)
		old_world.queue_free()
	g.clear_battle()
	for s in g.shards:
		if is_instance_valid(s): s.queue_free()
	g.shards.clear()
	g.world = Island.new()
	g.world.map_id = target_id
	g.arena = g.world.arena
	g.arena.difficulty = old_diff
	g.arena.team_size = old_size
	g.add_child(g.world)
	g.move_child(g.world, 0)
	g.world.build()
	g.world.set_meta("interiors_ref", g.interiors)
	g.world.set_meta("shrines_ref", g.shrines)
	g.world.set_meta("metropolis_ref", g.metropolis)
	g.world.set_meta("ecology_ref", g.world.ecology)
	g.world.set_meta("chemistry_ref", g.chemistry)
	g.progress.switch_map(target_id)
	if g.world.story: g.world.story.hydrate_progress(g.progress)
	if target_id == Island.MapId.DESERT:
		g.world.set_weather(Island.Weather.CLEAR)
		g.world.set_hour(15.65)
	elif target_id == Island.MapId.FROST:
		g.world.set_weather(Island.Weather.AURORA)
		g.world.set_hour(20.55)
	else:
		g.world.set_weather(Island.Weather.CLEAR)
		g.world.set_hour(8.35)
	g.world.set_detail(g.performance_mode)
	g.sync_render_scale()
	g.hero.terrain = g.world
	g.duel = Encounters.new()
	g.duel.prepare(g)
	for i in g.progress.lit: g.mark_lit(i)
	g.make_shards()
	g.car.park(g.world, Island.START + Vector2(5.68, -4.55), 0.24)
	if g.boat: g.boat.dock(g.world, Vector2(-45.0, 625.0), -0.55)
	if g.events: g.events.rebuild()
	if g.chemistry: g.chemistry.rebuild()
	if g.wanted: g.wanted.rebuild()
	if g.interiors: g.interiors.rebuild()
	if g.survival: g.survival.rebuild()
	if g.shrines: g.shrines.rebuild()
	if g.missions: g.missions.rebuild()
	if g.metropolis: g.metropolis.rebuild()
	g._hydrate_sky_relics()
	if g.car:
		if not g.progress.car_custom_paint.is_empty(): g.car.apply_custom_paint(g.progress.car_custom_paint)
		else: g.car.apply_paint()
	g._sync_saved_paint_label()
	g.hp = g.max_hp()
	g.world.set_underwater(0.0)
	g.relocate(Island.START)
	g.save()
	g.warp_title = Island.MAP_NAMES[target_id]
	g.warp_tip = g.WARP_TIPS[target_id % g.WARP_TIPS.size()]
	g.warp_alpha = 1.35
	g.portrait()
	g.frame_title()
	g.camera.reset_physics_interpolation()
	g.next_goal()
	g.sound.play("orb", -11.0, 1.08)
	g.notify("已切换世界  ·  " + Island.MAP_NAMES[target_id], 2.8)
	g.hud.queue_redraw()


static func switch_mode(g: Node, to: int) -> void:
	if g.mode != to and g.notice_mode != g.Mode.PLAY: g.notice_time = 0.0
	if g.mode == g.Mode.MAP and to != g.Mode.MAP: g.party.pending_travel = 0
	if g.mode != g.Mode.PLAY and to == g.Mode.PLAY: g.look_ready_tick = Engine.get_physics_frames() + 2
	if g.mode not in [g.Mode.PAUSE, g.Mode.MAP] and to not in [g.Mode.PAUSE, g.Mode.MAP]: g.keys.clear()
	if g.mode in [g.Mode.LOBBY, g.Mode.PARTY]: g.hud.address_drafts[g.mode] = g.hud.address.text
	if to != g.Mode.DOWN:
		g.wasted_timer = 0.0
		g.busted_timer = 0.0
	if g.photo_mode and to != g.Mode.PLAY:
		g.toggle_photo_mode()
	g.npc_menu.active = false
	if g.missions: g.missions.phone_open = false
	g.wheel_open = false
	if to == g.Mode.PAUSE and g.cs_mode and g.cs_mode.active:
		if g.cs_mode.buy_menu_open: g.cs_mode._set_buy_menu(false)
		if g.cs_mode.map_picker_open: g.cs_mode._set_map_picker(false)
		g.cs_mode._ads_held = false
	g.mode = to
	g.camera.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF if to == g.Mode.PLAY else Node.PHYSICS_INTERPOLATION_MODE_INHERIT
	g.hud.address.visible = (g.mode == g.Mode.LOBBY and not g.duo.peer) or (g.mode == g.Mode.PARTY and not g.party.peer)
	if g.hud.address.visible:
		g.hud.address.max_length = 21 if g.mode == g.Mode.PARTY else 15
		g.hud.address.text = g.hud.address_drafts.get(g.mode, "")
		g.hud.address.placeholder_text = "房主或匹配服 IPv4[:端口]" if g.mode == g.Mode.PARTY else "房主的局域网 IPv4 地址"
		g.hud.position_address()
		g.hud.edit_address()
	g.cancel_actions()
	if g.party.active and g.mode != g.Mode.PLAY: g.party.edges = Pilot.CANCEL
	if g.mode == g.Mode.PLAY and g.gliding and g.space_held: g.keys[KEY_SPACE] = true
	if not g.headless_test:
		var cs_ui_up: bool = g.cs_mode != null and g.cs_mode.active and g.cs_mode.wants_visible_cursor()
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if (g.mode == g.Mode.PLAY and not cs_ui_up) else Input.MOUSE_MODE_VISIBLE
	if g.mode != g.Mode.PLAY: g.sound.silence()
	g.hud.queue_redraw()


static func battle(g: Node, id: Arena.Match) -> void:
	if g.driving:
		g.notify("停稳后按 E 下车，再进入机器人对战")
		return
	park_solo(g)
	g.on_enter_instanced_mode()
	g.arena.reset(id)
	g.world.set_hour(16.9)
	g.duel = Encounters.new()
	g.duel.prepare(g)
	g.relocate(g.duo.spawn_at(g.duo.leads()) if id == Arena.Match.DUO else Arena.START)
	g.pitch = -0.045
	g.hero.equip(Avatar.ORBIT if id == Arena.Match.DUO else 3)
	g.hp = g.max_hp()
	g.recovery = 0.0
	g.invulnerable = 1.5
	g.hide_ui = false
	g.notice_time = 0.0
	g.region_time = 0.0
	if id != Arena.Match.DUO: g.arena.spawn_wave(g)
	g.resume_after_transfer()


static func park_solo(g: Node) -> void:
	if g.mode == g.Mode.TITLE: g.start()
	if g.exploration:
		g.clear_battle()
		return
	g.return_state = {"pos": g.pos, "altitude": g.altitude, "vertical": g.vertical, "grounded": g.grounded, "hp": g.hp,
		"stamina": g.stamina, "yaw": g.yaw, "pitch": g.pitch, "look": g.hero.rotation.y, "slot": g.hero.selected, "phase": g.hero.phase,
		"hour": g.world.hour, "hide_ui": g.hide_ui, "recovery": g.recovery, "clock": g.clock, "pin": g.pin, "progress": g.progress,
		"velocity": g.velocity, "swimming": g.swimming, "gliding": g.gliding, "exhausted": g.exhausted,
		"dodge": g.dodge, "dash_dir": g.dash_dir, "coyote": g.coyote, "dodge_cooldown": g.dodge_cooldown, "invulnerable": g.invulnerable}
	g.exploration = g.duel
	g.exploration.reset_action()
	g.exploration.show_effects(false)
	for bot in g.exploration.foes: bot.visible = false
	for shard in g.shards: shard.visible = false
	g.car.visible = false
	g.fx.clear()


static func enter_party(g: Node, roaming: bool) -> void:
	if g.party.dedicated:
		if not roaming: g.arena.reset(Arena.Match.TEAM, false)
		g.world.hour = 9.4 if roaming else 16.9
		g.duel = Encounters.new()
		g.duel.prepare(g)
		g.mode = g.Mode.PLAY
		return
	if not g.exploration: g.switch(g.before_lobby)
	park_solo(g)
	g.on_enter_instanced_mode()
	if roaming:
		if not g.return_state.has("beacons"):
			g.return_state.beacons = []
			for beacon in g.world.beacons:
				for child in beacon.get_children():
					if child.name == "SkyBeam" and child.material_override is ShaderMaterial:
						g.return_state.beacons.append((child.material_override as ShaderMaterial).get_shader_parameter("beam_col"))
					else:
						g.return_state.beacons.append(child.material_override)
		for beacon in g.world.beacons:
			for index in beacon.get_child_count():
				var ch: Node = beacon.get_child(index)
				if ch.name == "SkyBeam" and ch.material_override is ShaderMaterial:
					(ch.material_override as ShaderMaterial).set_shader_parameter("beam_col", Vector3(1.0, 0.45, 0.30))
				else:
					ch.material_override = g.world.art.paint(["e7b968", "ff734c", "ffab67"][mini(index, 2)], [0.36, 2.3, 1.7][mini(index, 2)])
		g.progress = Progress.new()
		g.progress.path = g.return_state.progress.path
		g.pin = Vector2.INF
		g.next_goal()
	else: g.arena.reset(Arena.Match.TEAM)
	g.duel = Encounters.new()
	g.duel.prepare(g)
	g.world.set_hour(9.4 if roaming else 16.9)
	g.hp = Pilot.LIFE
	g.hide_ui = false
	g.region_time = 0.0
	g.notice_time = 0.0
	g.switch(g.Mode.PLAY)


static func leave_battle(g: Node) -> void:
	if g.duo.active: g.duo.stop()
	if g.party.active: g.party.stop()
	g.clear_battle()
	g.arena.visible = false
	g.progress = g.return_state.progress
	g.sync_mods()
	g.pin = g.return_state.pin
	if g.return_state.has("beacons"):
		for beacon in g.world.beacons:
			for child in beacon.get_children():
				var saved_b: Variant = g.return_state.beacons.pop_front()
				if child.name == "SkyBeam" and child.material_override is ShaderMaterial and saved_b is Vector3:
					(child.material_override as ShaderMaterial).set_shader_parameter("beam_col", saved_b)
				elif saved_b == null or saved_b is Material:
					child.material_override = saved_b
	g.world.set_hour(g.return_state.hour)
	g.car.visible = true
	for i in g.shards.size(): g.shards[i].visible = i not in g.progress.shards
	g.relocate(g.return_state.pos)
	g.duel = g.exploration
	g.exploration = null
	g.duel.show_effects(true)
	g.altitude = g.return_state.altitude
	g.vertical = g.return_state.vertical
	g.grounded = g.return_state.grounded
	g.hp = g.return_state.hp
	g.stamina = g.return_state.stamina
	g.yaw = g.return_state.yaw
	g.pitch = g.return_state.pitch
	g.hero.rotation.y = g.return_state.look
	g.hero.phase = g.return_state.phase
	g.hero.equip(g.return_state.slot)
	if g.hero.has_method("set_tier2") and g.progress:
		g.hero.set_tier2(g.progress.has_weapon_tier2(g.hero.selected))
	g.hide_ui = g.return_state.hide_ui
	g.recovery = g.return_state.recovery
	g.clock = g.return_state.clock
	g.velocity = g.return_state.velocity
	g.swimming = g.return_state.swimming
	g.gliding = g.return_state.gliding and g.space_held
	g.exhausted = g.return_state.exhausted
	g.dodge = g.return_state.dodge
	g.dash_dir = g.return_state.dash_dir
	g.coyote = g.return_state.coyote
	g.dodge_cooldown = g.return_state.dodge_cooldown
	g.invulnerable = maxf(1.25, g.return_state.invulnerable)
	for bot in g.duel.foes: bot.visible = bot.flat().distance_to(g.pos) < 190.0
	g.next_goal()
	g.return_state.clear()
	g.resume_after_transfer()
	g.notify("已返回自由探索")


static func trigger_busted(g: Node) -> void:
	if g.mode != g.Mode.PLAY: return
	g.busted_timer = 2.4
	var st_n: int = maxi(1, g.wanted.stars) if g.wanted else 1
	g.busted_fine = mini(150 * st_n, g.progress.credits)
	g.wasted_timer = 0.0
	g.wheel_open = false
	if g.missions and not String(g.missions.active_job).is_empty(): g.missions.cancel_active()
	if g.events: g.events.clear_active_events()
	g.oxygen = 100.0
	g.sound.play("gong", -8.0, 0.52)
	g.switch(g.Mode.DOWN)


static func finish_wasted_or_busted(g: Node, is_bust: bool) -> void:
	var fee: int = g.busted_fine if is_bust else g.wasted_fee
	g.progress.credits = maxi(0, g.progress.credits - fee)
	if is_bust and g.chemistry: g.chemistry.grenades = mini(2, int(g.chemistry.grenades))
	if g.wanted: g.wanted.clear_wanted()
	if g.events: g.events.clear_active_events()
	g.reset_locomotion_state()
	g.oxygen = 100.0
	g.hp = g.max_hp()
	g.stamina = 100.0
	g.exhausted = false
	if is_instance_valid(g.hero): g.hero.visible = true
	if is_instance_valid(g.shadow): g.shadow.visible = true
	var respawn_xz: Vector2 = (Island.CITY + Vector2(-42.0, -30.0)) if (is_bust or g.wasted_at_city) else Island.START
	g.relocate(respawn_xz)
	var park_r: Vector2 = g.safe_spot(g.pos + Vector2(5.6, -4.4), 1.84, 4.2)
	if park_r.is_finite(): g.car.park(g.world, park_r, g.yaw)
	else: g.car.park(g.world, g.pos + Vector2(5.6, -4.4), g.yaw)
	g.save()
	g.invulnerable = 4.0
	g.wasted_timer = 0.0
	g.busted_timer = 0.0
	g.switch(g.Mode.PLAY)
	var precinct := "赤沙治安哨站" if g.world.map_id == Island.MapId.DESERT else ("霜镜治安指挥所" if g.world.map_id == Island.MapId.FROST else "镜海治安分局")
	var clinic := "赤沙医疗前哨" if g.world.map_id == Island.MapId.DESERT else ("霜镜极地医疗站" if g.world.map_id == Island.MapId.FROST else "镜海医疗中心")
	g.stunt_toast = ("%s保释释放 · 罚金 -%d 风币 · 违禁手雷已没收" % [precinct, fee]) if is_bust else ("%s救治完成 · 医疗费 -%d 风币" % [clinic, fee])
	g.stunt_toast_time = 3.2
	g.stunt_toast_col = Color("64b4ff") if is_bust else Color("ff7868")


static func hurt(g: Node, amount: float, incoming := Vector2.ZERO, bypass_invuln := false) -> void:
	if g.mode != g.Mode.PLAY: return
	if not bypass_invuln:
		if g.duel and g.duel.try_consume_parry(incoming): return
		if g.dodge > 0.02 and not g.driving:
			g.trigger_perfect_dodge()
			return
		if g.duel.ward_remaining(g.hero.position) > 0.0:
			g.fx.pulse(g.focus(), "73ffbd", 2.6, Vector3(-incoming.x, 0.2, -incoming.y).normalized() if incoming.length_squared() > 0.01 else Vector3.UP)
			g.sound.play("bell", -16.0, 1.35)
			return
		if g.invulnerable > 0.0: return
	if g.royale and g.royale.active:
		g.royale.heal_cast = 0.0
	if g.npc_menu.active: g.npc_menu.active = false
	if g.royale and g.royale.active and g.driving and not g.royale.car_wrecked:
		g.royale.damage_vehicle(amount * 1.45)
		g.invulnerable = 0.35
		return
	var eff := amount * (0.4 if g.driving else 1.0)
	if g.progress.core_build == 3 and not g.driving and not (g.royale and g.royale.active):
		eff *= 0.75
		if g.hp - eff < g.max_hp() * 0.45 and g.aegis_cd <= 0.0:
			g.aegis_cd = 12.0
			g.core_proc_flash = 1.35
			g.fx.pulse(g.hero.position + Vector3.UP * 1.1, "c88aff", 12.0)
			g.sound.play_3d("poise", g.hero.position, -6.0, 0.82, 120.0)
			for f in g.duel.foes.duplicate():
				if is_instance_valid(f) and f.hp > 0.0 and f.flat().distance_to(g.pos) < 12.5:
					f.poise = maxf(0.0, f.poise - 42.0)
					g.duel.damage(f, 18.0, "c88aff", Vector3.INF, -9)
			g.notify("苍穹铁壁触发 · 抗击退脉冲波!", 1.8)
	if incoming.length_squared() > 0.001:
		g.damage_arcs.append({"dir": incoming.normalized(), "t": 1.35})
		if g.damage_arcs.size() > 6: g.damage_arcs.pop_front()
	if g.royale and g.royale.active: eff = g.royale.absorb_damage(eff)
	elif g.survival and not g.arena.visible and not g.party.active and not g.duo.active: eff = g.survival.absorb_damage(eff)
	g.hp = maxf(0.0, g.hp - eff)
	g.invulnerable = 0.71
	g.recovery = 6.0
	g.red_edge = 0.7
	g.hit_from = incoming.normalized()
	g.shake = 0.21
	if not g.driving:
		g.hero.flinch()
		if not g.climbing and not g.riding and g.hit_from.length_squared() > 0.01:
			g.velocity -= g.hit_from * 4.8
		g.fx.burst_dir(g.focus(), Vector3(-g.hit_from.x, 0.25, -g.hit_from.y), "ff5e48", 10, 0.85)
	g.sound.play("hit", -8.0, 0.63)
	if g.hp <= 0.0:
		if g.royale and g.royale.active: g.royale.on_player_down()
		else:
			if not g.arena.visible and not g.party.active and not g.duo.active:
				g.wasted_timer = 2.4
				g.wasted_fee = mini(100, g.progress.credits)
				g.wasted_at_city = g.world.in_city(g.pos) or (g.wanted != null and g.wanted.stars > 0)
				if g.missions and not String(g.missions.active_job).is_empty(): g.missions.cancel_active()
				if g.events: g.events.clear_active_events()
				g.oxygen = 100.0
				g.sound.play("gong", -8.0, 0.48)
			g.switch(g.Mode.DOWN)


static func physics_tick(g: Node, dt: float) -> void:
	if g.party.dedicated:
		g.party.tick(dt)
		if g.party.active and g.party.field.result < 0: g.world.tick(dt, false)
		return
	if g.warp_alpha > 0.0:
		g.warp_alpha = maxf(0.0, g.warp_alpha - dt * 1.15)
	if g.notice_mode != g.Mode.PLAY and g.notice_time > 0.0:
		g.notice_time = maxf(0.0, g.notice_time - dt)
		g.hud.queue_redraw()
	if g.duo.reconnecting > 0.0 or g.duo.closing > 0.0:
		g.hud.queue_redraw()
		return
	if g.cs_mode and g.cs_mode.active:
		if g.mode == g.Mode.PLAY:
			g.clock += dt
			g.cs_mode.tick(dt)
			var cs_floor_y := float((g.cs_mode.map_data.get("origin", Vector3.ZERO) as Vector3).y)
			g.fx.tick(dt, null, null, g.sound, cs_floor_y)
			g.red_edge = maxf(0.0, g.red_edge - dt * 1.8)
			if Engine.get_physics_frames() % 2 == 0 or g.cs_mode.consume_hud_dirty():
				g.hud.queue_redraw()
		else:
			g.hud.queue_redraw()
		return
	if g.party.peer or g.party.active:
		var was_active: bool = g.party.active
		g.party.tick(dt)
		if was_active and not g.party.active: return
		if g.party.active:
			if g.party.field.result >= 0: return
			g.clock += dt
			g.world.tick(dt, true, g.hero.position)
			g.fx.tick(dt, g.hero if g.gliding and not g.reduced_motion else null)
			g.red_edge = maxf(0.0, g.red_edge - dt)
			if g.notice_mode == g.Mode.PLAY: g.notice_time = maxf(0.0, g.notice_time - dt)
			if g.mode == g.Mode.PLAY: g.sound.tick(dt, g.velocity.length(), false, g.arena.visible)
			g.hud.queue_redraw()
			return
	if g.mode != g.Mode.PLAY:
		if g.mode == g.Mode.STUDIO:
			if g.spirit: g.spirit.visible = false
			g.hero.rotation.y = g.preview_yaw
			g.hero.animate(dt, 0.0, false, false, true, 0.0, 0, 0.0, 0.0)
			g.frame_studio(dt)
		elif g.mode == g.Mode.GARAGE:
			g.world.tick(dt * 0.25, true, g.car.position if g.car else g.hero.position)
			g.fx.tick(dt, null, g.world, g.sound)
			g.frame_garage(dt)
		elif g.mode == g.Mode.TITLE:
			g.world.tick(dt * 0.5)
			if g.world.story: g.world.story.tick(dt * 0.5, g.hero.position, 0.0, false, false, false, null)
			g.hero.animate(dt, 0.0, false, false, false, 0.0, 0, 0.0, 0.0)
			g.frame_title(dt)
		elif g.mode == g.Mode.DOWN and (g.wasted_timer > 0.0 or g.busted_timer > 0.0):
			g.world.tick(dt * 0.22, true, g.hero.position)
			var is_bust: bool = g.busted_timer > 0.0
			if is_bust: g.busted_timer = maxf(0.0, g.busted_timer - dt)
			else: g.wasted_timer = maxf(0.0, g.wasted_timer - dt)
			if (is_bust and g.busted_timer <= 0.0) or (not is_bust and g.wasted_timer <= 0.0):
				finish_wasted_or_busted(g, is_bust)
		g.hud.queue_redraw()
		return
	if g.photo_mode:
		g._tick_photo_mode(dt)
		return
	if g.freeze > 0.0:
		g.freeze = maxf(0.0, g.freeze - dt)
		g.clock += dt
		g.camera_step(dt)
		g.fx.tick(dt * 0.25, null, g.world, g.sound)
		if not g.hide_ui: g.hud.markers.queue_redraw()
		return
	g.clock += dt
	var eye_pos: Vector3 = g.car.position if g.driving else (g.boat.position if g.boating else g.hero.position)
	var in_int_now: bool = g.interiors != null and not g.interiors.current_interior.is_empty()
	if not g.driving and g.car and g.car.visible:
		g.world.set_meta("parked_car_pos", g.car.position)
	elif g.world.has_meta("parked_car_pos"):
		g.world.remove_meta("parked_car_pos")
	g.world.tick(dt, true, eye_pos, g.crouching or g.stealth_hidden, in_int_now)
	if g.world.sea_mat:
		var sw_on := 1.0 if (g.swimming and g.altitude > Island.SEA - 2.2) else 0.0
		g.world.sea_mat.set_shader_parameter("swimmer_active", sw_on)
		if sw_on > 0.01:
			var sw_dir: Vector2 = g.velocity.normalized() if g.velocity.length_squared() > 0.04 else Vector2(-sin(g.hero.rotation.y), -cos(g.hero.rotation.y))
			g.world.sea_mat.set_shader_parameter("swimmer_pos", Vector3(g.hero.position.x, Island.SEA, g.hero.position.z))
			g.world.sea_mat.set_shader_parameter("swimmer_dir", sw_dir)
	if g.world.story and not (g.royale and g.royale.active):
		g.world.story.tick(dt, eye_pos, absf(g.car.speed) if g.driving else (absf(g.boat.speed) if g.boating else g.velocity.length()), g.driving, g.gliding, g.mode == g.Mode.PLAY and not g.arena.visible and not g.party.active, g.sound)
	if g.world.lightning_struck and not g.arena.visible:
		g.sound.play("thunder", -4.0, 0.92)
		if g.world.life: g.world.life.disturb(eye_pos, 95.0, "blast", g.fx, g.sound)
	g.horn_cd = maxf(0.0, g.horn_cd - dt)
	g.invulnerable = maxf(0.0, g.invulnerable - dt)
	g.evade_cooldown = maxf(0.0, g.evade_cooldown - dt)
	g.bullet_time = maxf(0.0, g.bullet_time - dt)
	g.counter_ready = maxf(0.0, g.counter_ready - dt)
	g.overdrive_timer = maxf(0.0, g.overdrive_timer - dt)
	g.aegis_cd = maxf(0.0, g.aegis_cd - dt)
	g.core_proc_flash = maxf(0.0, g.core_proc_flash - dt)
	g.boss_intro_timer = maxf(0.0, g.boss_intro_timer - dt)
	g.ach_toast_timer = maxf(0.0, g.ach_toast_timer - dt)
	g._check_achievements(dt)
	for dai in range(g.damage_arcs.size() - 1, -1, -1):
		g.damage_arcs[dai].t = float(g.damage_arcs[dai].t) - dt
		if float(g.damage_arcs[dai].t) <= 0.0: g.damage_arcs.remove_at(dai)
	if (g.gliding or g.dodge > 0.02) and not (g.royale and g.royale.active):
		if g.progress.core_build == 2 and g.overdrive_timer < 1.0: g.core_proc_flash = 1.1
		g.overdrive_timer = maxf(g.overdrive_timer, 4.0)
	if g.progress.core_build == 2 and g.overdrive_timer > 0.0 and g.duel.cooldown > 0.0 and not (g.royale and g.royale.active):
		g.duel.cooldown = maxf(0.0, g.duel.cooldown - dt * 0.32)
	g.stunt_toast_time = maxf(0.0, g.stunt_toast_time - dt)
	g.recovery = maxf(0.0, g.recovery - dt)
	g.red_edge = maxf(0.0, g.red_edge - dt)
	g.notice_time = maxf(0.0, g.notice_time - dt)
	g.region_time = maxf(0.0, g.region_time - dt)
	g.dodge_cooldown = maxf(0.0, g.dodge_cooldown - dt)
	g.dodge = maxf(0.0, g.dodge - dt)
	if g.driving: g.ride(dt)
	elif g.boating: g.steer_boat(dt)
	elif g.riding: g.ride_stag(dt)
	else: g.walk(dt)
	if g.boat:
		g.boat.visible = not g.arena.visible and not g.party.active
		if g.boat.visible and not g.boating: g.boat.idle_bob(dt)
	g.car.illumination(g.world.light_level, g.driving or g.mode == g.Mode.GARAGE)
	g.camera_step(dt)
	if g.royale and g.royale.active:
		g.royale.tick(dt)
		if g.mode != g.Mode.PLAY:
			g.sound.silence()
			return
	g.duel.tick(dt)
	if g.events: g.events.tick(dt)
	if g.chemistry: g.chemistry.tick(dt, eye_pos)
	if g.wanted: g.wanted.tick(dt, eye_pos)
	if g.interiors: g.interiors.tick(dt, eye_pos)
	if g.survival: g.survival.tick(dt, eye_pos)
	if g.wheel_open:
		g.wheel_open_t += dt
		if g.wheel_open_t < 4.0:
			g.bullet_time = maxf(g.bullet_time, 0.16)
	if g.shrines: g.shrines.tick(dt, eye_pos)
	if g.missions: g.missions.tick(dt, eye_pos)
	if g.metropolis: g.metropolis.tick(dt)
	if g.aim and not g.driving and not g.boating and not g.riding and g.interiors and not g.arena.visible and not g.party.active:
		g.interiors.check_store_robbery(g.camera.global_position, -g.camera.global_basis.z)
	if g.mode != g.Mode.PLAY:
		g.sound.silence()
		return
	if g.npc_menu.active:
		g.npc_menu.timer = maxf(0.0, float(g.npc_menu.timer) - dt)
		if float(g.npc_menu.timer) <= 0.0 or g.driving or g.boating or g.hero.position.distance_to(Vector3(g.npc_menu.pos)) > 7.5:
			g.npc_menu.active = false
	if not g.driving and not g.boating:
		_tick_hero_look_and_anim(g, dt)
	tick_spirit(g, dt)
	if not g.arena.visible and not (g.royale and g.royale.active):
		g.collect(dt)
		if g.world.life:
			g.world.life.tick(dt, eye_pos, absf(g.car.speed) if g.driving else g.velocity.length(), g.driving, g.fx, g.sound, g.gliding)
			g.aim_crime_cd = maxf(0.0, g.aim_crime_cd - dt)
			if g.aim and not g.driving and not g.boating and g.hero.selected in [1, 3, 4, 5]:
				var aimed_cnt: int = g.world.life.react_to_aim(g.camera.global_position, -g.camera.global_basis.z, 14.0, g.sound, Callable(g.duel, "unobstructed"))
				if aimed_cnt > 0 and g.wanted and g.aim_crime_cd <= 0.0:
					g.aim_crime_cd = 3.5
					g.wanted.report_crime("aim", eye_pos, 1)
		if not g.driving and g.world.ecology and g.notice_time <= 0.0:
			var whisper: String = g.world.ecology.check_npc_whisper(g.hero.position, dt)
			if not whisper.is_empty():
				g.sound.play("harp", -18.0, 1.05)
				g.notify(whisper, 4.4)
	var wake_r := 3.9 if g.driving else (7.8 if g.duel.tempest > 0.0 else 1.75)
	var wake_s := clampf(absf(g.car.speed) / 14.0, 0.65, 1.55) if g.driving else (2.1 if g.duel.tempest > 0.0 else clampf(g.velocity.length() / 5.5 + 0.35, 0.35, 1.25))
	g.world.set_grass_wake(eye_pos, wake_r, wake_s if not g.arena.visible else 0.0)
	g.fx.tick(dt, g.hero if g.gliding and not g.reduced_motion else null, g.world, g.sound)
	var r_idx: int = g.world.story.radio_index if (g.world.story and not g.arena.visible and not g.party.active and not (g.royale and g.royale.active)) else 3
	var br_alive: int = g.royale.alive_count() if (g.royale and g.royale.active) else 30
	var br_tens: bool = g.royale != null and g.royale.active and (br_alive <= 5 or g.royale.storm_edge > 0.05)
	var cur_spd: float = absf(g.car.speed) if g.driving else (absf(g.boat.speed) if g.boating else g.velocity.length())
	var in_int_audio: bool = g.interiors != null and not g.interiors.current_interior.is_empty()
	var raining_audio: bool = g.world.is_raining() if g.world.has_method("is_raining") else (g.world.weather == Island.Weather.STORM and g.world.map_id == Island.MapId.PACIFIC)
	var thr_ax: float = float(g.axis(KEY_S, KEY_W)) if g.driving else 0.0
	var throttle_load := (1.28 if thr_ax > 0.1 else (0.72 if thr_ax < -0.1 else 0.88)) if g.driving else 1.0
	var br_diving: bool = g.royale != null and g.royale.active and g.royale.dropping and g.keys.has(KEY_SHIFT)
	g.sound.tick(dt, cur_spd, g.driving, g.duel.danger, g.world.underwater_active, raining_audio, g.car.drifting, g.car.boosting or g.boat.boosting, r_idx, g.altitude, g.world.map_id, g.world.in_city(g.pos), g.gliding, g.boating, br_tens, br_alive, in_int_audio, throttle_load, br_diving)
	if g.arena.visible or (g.royale and g.royale.active):
		if Engine.get_physics_frames() % 2 == 0: g.hud.queue_redraw()
		elif not g.hide_ui: g.hud.markers.queue_redraw()
		return
	g.unstuck_cooldown = maxf(0.0, g.unstuck_cooldown - dt)
	var env_hazard: bool = g.survival != null and g.survival.temp_state != 0
	if not g.duel.danger and g.recovery <= 0.0 and not env_hazard: g.hp = minf(g.max_hp(), g.hp + dt * 3.45)
	g.update_navigation()
	var place: String = g.world.region(g.pos, g.altitude)
	if place != g.region and g.region_time <= 0.0:
		g.region = place
		g.region_time = 3.6
	if Engine.get_physics_frames() % 2 == 0:
		g.hud.queue_redraw()
	elif not g.hide_ui:
		g.hud.markers.queue_redraw()


static func _tick_hero_look_and_anim(g: Node, dt: float) -> void:
	var lk := Vector3.INF
	if g.duel.danger:
		var best_fd := 20.0
		for foe in g.duel.foes:
			if foe.hp <= 0.0 or not foe.visible: continue
			var fd: float = g.hero.position.distance_to(foe.position)
			if fd < best_fd:
				best_fd = fd; lk = foe.head_pos()
	elif not g.arena.visible and not g.party.active:
		var best_nd := 9.0
		if g.world.story:
			var sni: int = g.world.story.nearest_story_npc(g.hero.position, best_nd)
			if sni >= 0:
				best_nd = g.hero.position.distance_to(g.world.story.story_npcs[sni].pos)
				lk = Vector3(g.world.story.story_npcs[sni].pos) + Vector3.UP * 1.48
		if g.world.life:
			var ci: int = g.world.life.nearest_citizen(g.hero.position, best_nd)
			if ci >= 0:
				var cp: Vector3 = (g.world.life.citizens[ci].node as Node3D).position
				best_nd = g.hero.position.distance_to(cp)
				lk = cp + Vector3.UP * 1.48
		if g.world.ecology:
			var ei: int = g.world.ecology.nearest_npc(g.hero.position, best_nd)
			if ei >= 0:
				lk = Vector3(g.world.ecology.npcs[ei].pos) + Vector3.UP * 1.48
	g.hero.look_target = lk
	g.hero.plunging = g.plunging
	g.hero.telekinesis_active = g.chemistry != null and g.chemistry.grabbed_idx >= 0
	g.hero.underwater_dive = g.world.underwater_active or (g.swimming and g.altitude < Island.SEA - 1.55)
	g.hero.safe_interior = g.interiors != null and not g.interiors.current_interior.is_empty() and not g.aim and g.duel.attack <= 0.01
	var br_drop_glide: bool = g.royale != null and g.royale.active and g.royale.dropping
	g.hero.animate(dt, g.hero.motion.length(), not g.grounded, g.gliding or br_drop_glide, g.aim, g.duel.attack, g.duel.combo, g.dodge * 4.0, g.duel.charge)
