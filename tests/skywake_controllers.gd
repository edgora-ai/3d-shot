extends SceneTree
## Layer 3 Skywake Controller Direct Verification Suite (tests/skywake_controllers.gd)
## Exercises all 7 Strangler-extracted controllers in games/skywake/ plus baked animations
## and all 5 socket-normalized hero weapons directly in headless Godot.

const Scene = preload("res://main.tscn")
const Island = preload("res://island.gd")
const Arena = preload("res://arena.gd")
const ShowroomController = preload("res://games/skywake/showroom_controller.gd")
const VehicleController = preload("res://games/skywake/vehicle_controller.gd")
const InteractController = preload("res://games/skywake/interact_controller.gd")
const ClimbController = preload("res://games/skywake/climb_controller.gd")
const InputRouter = preload("res://games/skywake/input_router.gd")
const LocomotionController = preload("res://games/skywake/locomotion_controller.gd")
const SessionController = preload("res://games/skywake/session_controller.gd")
const IslandMegaWorld = preload("res://games/skywake/island_mega_world.gd")
const Cosmetics = preload("res://platform/cosmetics/cosmetic_catalog.gd")
const SOCKET_CONTRACT = preload("res://core/contracts/socket_contract.gd")

var _passed := 0
var _failed := 0


func _check(cond: bool, label: String) -> void:
	if cond:
		_passed += 1
	else:
		_failed += 1
		printerr("FAIL: %s" % label)


func _initialize() -> void:
	_run.call_deferred()


func _step(n: int) -> void:
	for _i in n:
		await physics_frame


func _run() -> void:
	AudioServer.set_bus_mute(0, true)

	# 1. Verify all 5 production hero weapon GLBs have mandatory 6-DOF sockets
	var weapon_specs := [
		["res://assets/weapons/scatter_cannon.glb", PackedStringArray(["Socket_GripR", "Socket_GripL", "Socket_Muzzle"])],
		["res://assets/weapons/rifle_pulse.glb", PackedStringArray(["Socket_GripR", "Socket_GripL", "Socket_Muzzle"])],
		["res://assets/weapons/lance_rail.glb", PackedStringArray(["Socket_GripR", "Socket_GripL", "Socket_Muzzle"])],
		["res://assets/weapons/blade_plasma.glb", PackedStringArray(["Socket_GripR", "Socket_GripL", "Socket_Muzzle"])],
		["res://assets/weapons/bow_composite.glb", PackedStringArray(["Socket_GripL", "Socket_GripR", "Socket_ArrowRest", "Socket_StringNock", "Socket_Muzzle"])],
	]
	for spec in weapon_specs:
		var ps := load(String(spec[0])) as PackedScene
		_check(ps != null, "Load hero weapon %s" % String(spec[0]).get_file())
		if ps:
			var inst := ps.instantiate() as Node3D
			var chk := SOCKET_CONTRACT.validate_required_sockets(inst, spec[1] as PackedStringArray)
			_check(bool(chk["ok"]), "Sockets valid on %s (missing=%s)" % [String(spec[0]).get_file(), str(chk["missing"])])
			inst.free()

	# 2. Instantiate live Game via SessionController.ready_boot
	var g := Scene.instantiate()
	g.headless_test = true
	g.progress.path = "user://ctrl-test-%d.cfg" % OS.get_process_id()
	root.add_child(g)
	current_scene = g
	await _step(6)
	_check(g.world != null and g.hero != null and g.hud != null, "SessionController.ready_boot initialized world/hero/hud")
	_check(g.mode == g.Mode.TITLE, "Initial mode is TITLE")
	_check(g.mode_ctrl != null and g.mode_ctrl.is_valid() and g.contracts_verified, "Live CoreModeStateController + CoreDataSchemas verified at boot")
	g.aim = true
	var tr_swim: Dictionary = g.dispatch_mode_event("enter_water")
	_check(String(tr_swim.get("next", "")) == "SWIM" and not g.aim and (tr_swim.get("unhandled_cleanups", PackedStringArray()) as PackedStringArray).is_empty(), "Runtime enter_water transition fires cancel_aim/holster_weapon with 0 unhandled hooks")
	g.dispatch_mode_event("stop")
	_check(g.mode_ctrl.state() == "IDLE", "Runtime stop transition returns CoreModeStateController cleanly to IDLE")
	_check(g.progress.schema_version == g.progress.SCHEMA_VERSION and g.progress.save() == OK, "Progress saves with explicit schema_version")

	# 3. Verify Muyu pro baked clips (SwimBreaststroke, ClimbLoop, SlashCombo)
	if g.hero.runner != 1:
		g.change_runner()
		await _step(2)
	_check(g.hero.pro_anim != null, "Muyu pro_anim initialized")
	if g.hero.pro_anim:
		_check(g.hero.pro_anim.has_animation("SwimBreaststroke"), "muyu_pro has baked SwimBreaststroke")
		_check(g.hero.pro_anim.has_animation("ClimbLoop"), "muyu_pro has baked ClimbLoop")
		_check(g.hero.pro_anim.has_animation("SlashCombo"), "muyu_pro has baked SlashCombo")

	# 4. InputRouter: TITLE -> PLAY via confirm() & hotkey routing
	InputRouter.confirm(g)
	await _step(3)
	_check(g.mode == g.Mode.PLAY, "InputRouter.confirm enters PLAY from TITLE")

	var ev_tab := InputEventKey.new()
	ev_tab.pressed = true
	ev_tab.keycode = KEY_H
	ev_tab.physical_keycode = KEY_H
	var prev_hide: bool = g.hide_ui
	InputRouter.handle_input(g, ev_tab)
	_check(g.hide_ui != prev_hide, "InputRouter.handle_input toggles hide_ui on KEY_H")
	g.hide_ui = false

	var ev_esc := InputEventKey.new()
	ev_esc.pressed = true
	ev_esc.keycode = KEY_ESCAPE
	ev_esc.physical_keycode = KEY_ESCAPE
	InputRouter.handle_input(g, ev_esc)
	_check(g.mode == g.Mode.PAUSE, "InputRouter ESC enters PAUSE")
	InputRouter.confirm(g)
	_check(g.mode == g.Mode.PLAY, "InputRouter.confirm resumes PLAY from PAUSE")

	# 5. ShowroomController: Studio & Garage Showroom open/paint/close
	var cat := ShowroomController.garage_paint_catalog(g)
	_check(cat.size() >= 6, "ShowroomController returns paint catalog (%d paints)" % cat.size())
	ShowroomController.open_garage(g)
	await _step(2)
	_check(g.mode == g.Mode.GARAGE, "ShowroomController.open_garage switches to GARAGE")
	ShowroomController.select_garage_paint(g, 1)
	_check(not g.garage_paint_name.is_empty(), "ShowroomController.select_garage_paint updates paint label")
	SessionController.switch_mode(g, g.Mode.PLAY)
	_check(g.mode == g.Mode.PLAY, "SessionController.switch_mode returns to PLAY")

	ShowroomController.open_studio(g)
	_check(g.mode == g.Mode.STUDIO, "ShowroomController.open_studio switches to STUDIO")
	SessionController.switch_mode(g, g.Mode.PLAY)

	# 6. LocomotionController: safe_spot, relocate, begin_dash, walk, unstuck
	var spot := LocomotionController.safe_spot(g, Island.START, 1.2, 4.0)
	_check(spot.is_finite(), "LocomotionController.safe_spot finds valid level ground near START")
	LocomotionController.relocate(g, spot)
	_check(g.pos.distance_to(spot) < 0.05 and g.grounded, "LocomotionController.relocate places hero grounded")
	var pre_st: float = g.stamina
	LocomotionController.begin_dash(g, Vector2.UP)
	_check(g.dodge > 0.20 and g.stamina < pre_st, "LocomotionController.begin_dash activates dodge and consumes stamina")
	LocomotionController.walk(g, 1.0 / 60.0)
	_check(g.hero.position.is_finite(), "LocomotionController.walk keeps hero position finite")
	g.unstuck_cooldown = 0.0
	LocomotionController.unstuck(g)
	_check(g.unstuck_cooldown > 0.0, "LocomotionController.unstuck triggers recovery cooldown")

	# 7. VehicleController: call_car, enter_car, exit_car, clock_text
	LocomotionController.relocate(g, Island.START)
	VehicleController.call_car(g)
	_check(g.car.position.is_finite(), "VehicleController.call_car positions car cleanly")
	g.pos = g.car.flat() + Vector2(2.0, 0.0)
	g.altitude = g.car.position.y
	VehicleController.enter_car(g)
	_check(g.driving and not g.hero.visible, "VehicleController.enter_car boards supercar")
	VehicleController.exit_car_to(g, g.car.flat() + Vector2(3.0, 0.0), g.car.position.y)
	_check(not g.driving and g.hero.visible, "VehicleController.exit_car_to exits cleanly")
	_check(VehicleController.clock_text(65.43) == "01:05.43", "VehicleController.clock_text formats mm:ss.cc")

	# 8. InteractController: world_interact_hint & open_npc_menu
	var hint := InteractController.world_interact_hint(g)
	_check(typeof(hint) == TYPE_STRING, "InteractController.world_interact_hint returns String")
	InteractController.open_npc_menu(g, "story", 0, "TestNPC", g.hero.position + Vector3(1, 0, 0), ["Option 1"])
	_check(bool(g.npc_menu.active) and String(g.npc_menu.name) == "TestNPC", "InteractController.open_npc_menu activates menu")
	g.npc_menu.active = false

	# 9. ClimbController: start_tree_climb clears swimming & activates climbing, detach_climb restores free locomotion
	g.swimming = true
	g.hero.swimming = true
	g.hero.swim = 1.0
	var fake_tree := {"xz": g.pos + Vector2(0, -1.0), "center": g.pos + Vector2(0, -1.0), "radius": 0.55, "base_y": g.altitude - 0.5, "top_y": g.altitude + 5.5, "normal": Vector2(0, 1)}
	ClimbController.start_tree_climb(g, fake_tree)
	_check(g.climbing and not g.swimming and not g.hero.swimming and g.hero.swim == 0.0, "ClimbController.start_tree_climb resets swim flags cleanly")
	ClimbController.detach_climb(g, false)
	_check(not g.climbing and not g.hero.climbing, "ClimbController.detach_climb exits climb cleanly")

	# 10. SessionController: hurt, trigger_busted, finish_wasted_or_busted, battle/leave_battle, physics_tick
	LocomotionController.relocate(g, Island.START)
	g.invulnerable = 0.0
	var hp0: float = g.hp
	SessionController.hurt(g, 15.0, Vector2(0, 1), true)
	_check(g.hp < hp0, "SessionController.hurt applies damage")
	SessionController.trigger_busted(g)
	_check(g.mode == g.Mode.DOWN and g.busted_timer > 0.0, "SessionController.trigger_busted enters DOWN")
	SessionController.finish_wasted_or_busted(g, true)
	_check(g.mode == g.Mode.PLAY and g.hp == g.max_hp(), "SessionController.finish_wasted_or_busted restores PLAY & full HP")

	SessionController.battle(g, Arena.Match.TEAM)
	_check(g.arena.visible and g.exploration != null, "SessionController.battle enters instanced arena")
	SessionController.leave_battle(g)
	_check(not g.arena.visible and g.exploration == null and g.mode == g.Mode.PLAY, "SessionController.leave_battle restores solo exploration")

	SessionController.physics_tick(g, 1.0 / 60.0)
	_check(g.mode == g.Mode.PLAY and g.clock > 0.0, "SessionController.physics_tick advances simulation cleanly")

	var disc := IslandMegaWorld.make_sky_disc(g.world.art, 10.0, 12)
	var cone := IslandMegaWorld.make_sky_cone(g.world.art, 10.0, 6.0, 12)
	_check(disc != null and disc.get_surface_count() > 0 and cone != null and cone.get_surface_count() > 0, "IslandMegaWorld sky disc/cone meshes generated cleanly")

	# ── SkywakeCosmetics: 10 Character Skins + 12 Weapon Finishes + Studio 14-Weapon Preview ──
	_check(Cosmetics.skin_count() == 10 and g.hero.OUTFITS.size() == 10, "10 character skins registered consistently")
	_check(Cosmetics.finish_count() == 12 and g.hero.FINISHES.size() == 12, "12 weapon paint finishes registered consistently")
	Cosmetics.apply_character_skin(g.hero, 4)
	_check(g.hero.outfit == 4, "live character skin switch updates hero.outfit cleanly")
	g.hero.set_weapon_finish_live(4)
	_check(g.hero.finish == 4, "live weapon finish switch updates hero.finish cleanly")
	g.open_studio()
	g.preview_slot = 8 # AKM-47 real firearm preview in Studio
	ShowroomController._apply_studio_weapon(g)
	_check(g.hero.br_tactical_weapon == "ak47", "Studio previews real BR/CS firearms cleanly")
	Cosmetics.apply_character_skin(g.hero, 0)
	g.hero.set_weapon_finish_live(0)
	_check(g.hero.outfit == 0 and g.hero.finish == 0, "resetting skin & weapon finish to 0 restores defaults cleanly")

	print("SKYWAKE_CONTROLLERS %d/%d checks passed; failures=%d" % [_passed, _passed + _failed, _failed])
	g.queue_free()
	await process_frame
	quit(0 if _failed == 0 else 1)
