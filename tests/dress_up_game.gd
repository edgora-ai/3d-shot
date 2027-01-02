extends SceneTree

## Comprehensive Gate 1/2/3 Verification Suite for 《星梦换装乐园 · Starlight Dress-Up》
## Tests Layer 1 contracts, Layer 2 PlatformModeRegistry, 6-DOF sockets, 8-point grounding,
## live dress/hair-accessory/wing/prop switching, and running & jumping physics.

const DressUpScene := preload("res://games/dress_up/dress_up.tscn")
const DressUpMainScript := preload("res://games/dress_up/dress_up_main.gd")
const DressUpAvatarScript := preload("res://games/dress_up/dress_up_avatar.gd")
const DressUpWorldScript := preload("res://games/dress_up/dress_up_world.gd")
const DressUpUIScript := preload("res://games/dress_up/dress_up_ui.gd")
const DressUpAudioScript := preload("res://games/dress_up/dress_up_audio.gd")
const DressUpRhythmScript := preload("res://games/dress_up/dress_up_rhythm.gd")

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


func _run() -> void:
	# 1. Layer 1 Schema & State Matrix Validation
	var cat := DressUpCatalog.new()
	_check(cat.load_and_validate(), "DressUpCatalog validates asset_manifest.json, reaction_matrix.json, and wardrobe_catalog.json")
	_check(cat.manifest_ok and cat.reaction_ok, "Gate 4 strict manifest (0 PLACEHOLDER) and 25-cell reaction matrix pass")
	_check(cat.outfits.size() == 5, "Catalog defines 5 distinct 3D outfits (%d)" % cat.outfits.size())
	_check(cat.hair_accessories.size() >= 9, "Catalog defines bare + 8 3D hair accessories (%d)" % cat.hair_accessories.size())

	var sm := CoreStateMatrix.from_json_file(DressUpCatalog.STATE_MATRIX_PATH)
	_check(sm != null and bool(sm.audit_completeness().get("ok", false)), "state_matrix.json is 100% complete")

	# 2. Layer 1 CoreSocketContract on ALL Dress-Up GLBs
	for char_cfg in cat.characters:
		var ps := load(String(char_cfg.get("glb", ""))) as PackedScene
		_check(ps != null, "Character GLB loads: %s" % String(char_cfg.get("id", "")))
		if ps != null:
			var inst := ps.instantiate()
			var sv := CoreSocketContract.validate_required_sockets(inst, PackedStringArray(["Socket_HeadCrown", "Socket_HeadTempleL", "Socket_BackMount", "Socket_GripR"]))
			_check(bool(sv["ok"]), "Character %s exposes all 4 required 6-DOF sockets (missing=%s)" % [String(char_cfg.get("id", "")), str(sv["missing"])])
			inst.free()

	for acc in cat.hair_accessories:
		var gpath := String(acc.get("glb", ""))
		if gpath.is_empty():
			continue
		var ps := load(gpath) as PackedScene
		_check(ps != null, "Hair accessory loads: %s" % gpath.get_file())
		if ps != null:
			var inst := ps.instantiate()
			var sv := CoreSocketContract.validate_required_sockets(inst, PackedStringArray(["Socket_HeadMount"]))
			_check(bool(sv["ok"]), "Hair accessory %s exposes Socket_HeadMount" % gpath.get_file())
			inst.free()

	for wg in cat.back_wings:
		var gpath := String(wg.get("glb", ""))
		if gpath.is_empty():
			continue
		var ps := load(gpath) as PackedScene
		_check(ps != null, "Wing loads: %s" % gpath.get_file())
		if ps != null:
			var inst := ps.instantiate()
			var sv := CoreSocketContract.validate_required_sockets(inst, PackedStringArray(["Socket_BackMount"]))
			_check(bool(sv["ok"]), "Wing %s exposes Socket_BackMount" % gpath.get_file())
			inst.free()

	for pr in cat.hand_props:
		var gpath := String(pr.get("glb", ""))
		if gpath.is_empty():
			continue
		var ps := load(gpath) as PackedScene
		_check(ps != null, "Hand prop loads: %s" % gpath.get_file())
		if ps != null:
			var inst := ps.instantiate()
			var sv := CoreSocketContract.validate_required_sockets(inst, PackedStringArray(["Socket_GripR"]))
			_check(bool(sv["ok"]), "Hand prop %s exposes Socket_GripR" % gpath.get_file())
			inst.free()

	# 3. Layer 2 PlatformModeRegistry Adapter Check
	var reg := PlatformModeRegistry.new()
	var host_state := {"active": false}
	var pmode := DressUpMain.create_platform_mode({
		"is_active": func() -> bool: return bool(host_state["active"]),
		"enter": func(_o: Dictionary) -> void: host_state["active"] = true,
		"leave": func() -> void: host_state["active"] = false,
	})
	reg.register(pmode)
	_check(reg.switch_to("starlight_dressup") and reg.active_mode_id() == "starlight_dressup", "PlatformModeRegistry hosts starlight_dressup uniformly")
	_check(reg.leave_active() and reg.active_mode_id().is_empty(), "PlatformModeRegistry leaves starlight_dressup cleanly")

	# 4. Live Scene Integration: Dress-Up, Hair Accessories, Wings, Hand Props + Run & Jump!
	var game := DressUpScene.instantiate() as DressUpMain
	game.headless_test = true
	root.add_child(game)
	await process_frame
	await process_frame

	_check(game.contracts_verified, "DressUpMain boots with contracts_verified=true")
	_check(game.in_wardrobe and game.mode_ctrl.state() == "WARDROBE", "Starts cleanly in WARDROBE state")
	_check(game.audio.has_clip("du_sparkle") and game.audio.has_clip("du_chime") and game.audio.has_clip("du_jump"), "Synthesized cute SFX bank populated via PlatformSfxSynthesizer")

	# Test swapping characters, hairstyles, outfits, palettes, hair accessories, wings & hand props
	for ci in cat.characters.size():
		game.set_wardrobe_option("char_idx", ci)
		for hi in cat.hairstyles.size():
			game.set_wardrobe_option("hairstyle_idx", hi)
		for oi in cat.outfits.size():
			game.set_wardrobe_option("outfit_idx", oi)
			game.set_wardrobe_option("palette_idx", oi % cat.palettes.size())
		for ai in cat.hair_accessories.size():
			game.set_wardrobe_option("hair_acc_idx", ai)
			if ai > 0:
				_check(is_instance_valid(game.avatar._cur_hair_acc), "Hair accessory #%d mounted onto head BoneAttachment3D" % ai)
		for wi in cat.back_wings.size():
			game.set_wardrobe_option("wing_idx", wi)
		for pi in cat.hand_props.size():
			game.set_wardrobe_option("prop_idx", pi)
			await process_frame
			if pi > 0:
				var inv := game.avatar.check_prop_socket_invariant()
				_check(bool(inv.get("ok", false)), "6-DOF Hand Prop #%d invariant passes (%s)" % [pi, String(inv.get("detail", ""))])

	# Test 8-point Grounding Check on meadow slope
	var h_fn := func(x: float, z: float) -> float: return game.world.height_at(x, z)
	var gy := CoreGroundingPlacer.grounded_y(h_fn, Vector2(18.0, -14.0), 1.3, 0.10)
	var gap := CoreGroundingPlacer.max_overhang_gap(h_fn, Vector2(18.0, -14.0), gy, Vector2(0.8, 0.8))
	_check(gap <= 0.08, "CoreGroundingPlacer tree overhang gap <= 8cm on meadow slope (gap=%.4f)" % gap)

	# Switch back to Character 0 + Princess Gown + Tiara + Butterfly Wings + Star Wand, then go Run & Jump!
	game.set_wardrobe_option("char_idx", 0)
	game.set_wardrobe_option("outfit_idx", 0)
	game.set_wardrobe_option("hair_acc_idx", 1)
	game.set_wardrobe_option("wing_idx", 1)
	game.set_wardrobe_option("prop_idx", 1)

	game.exit_wardrobe_to_play()
	await process_frame
	_check(not game.in_wardrobe and game.mode_ctrl.state() == "IDLE", "exit_wardrobe transitions cleanly to IDLE")

	# Simulate Running North (-Z)
	game._keys[KEY_W] = true
	var start_pos := game.pos_xz
	for _f in 35:
		game._physics_process(1.0 / 60.0)
	var moved_dist := start_pos.distance_to(game.pos_xz)
	_check(moved_dist > 2.0, "Character runs forward smoothly after dressing up (moved=%.2fm)" % moved_dist)
	_check(game.mode_ctrl.state() == "RUN", "State machine transitions to RUN while moving (state=%s)" % game.mode_ctrl.state())

	# Simulate Jump + Double Jump!
	game.trigger_jump()
	_check(not game.grounded and game.vel_y > 6.0 and game.mode_ctrl.state() == "JUMP", "Jump launches character upward (vel_y=%.2f, state=%s)" % [game.vel_y, game.mode_ctrl.state()])
	for _f in 12:
		game._physics_process(1.0 / 60.0)
	var mid_alt := game.alt_y
	_check(mid_alt > 0.6, "Character rises cleanly into air (alt=%.2fm)" % mid_alt)

	game.trigger_jump() # Double jump!
	_check(game.mode_ctrl.state() == "DOUBLE_JUMP" and game.vel_y > 6.0, "Airborne double jump triggers DOUBLE_JUMP")
	game._keys.erase(KEY_W)
	for _f in 80:
		game._physics_process(1.0 / 60.0)
	_check(game.grounded and game.mode_ctrl.state() == "IDLE", "Character lands cleanly back to grounded IDLE (grounded=%s, state=%s)" % [str(game.grounded), game.mode_ctrl.state()])

	# Simulate Twirl unlock & repeated Twirl (P0-4 fix!)
	game._keys.erase(KEY_W)
	game.trigger_twirl_action()
	_check(game.mode_ctrl.state() == "TWIRL", "Twirl emote transitions cleanly")
	for _f in 55:
		game._physics_process(1.0 / 60.0)
	_check(game.mode_ctrl.state() == "IDLE", "Twirl automatically recovers back to IDLE (got=%s)" % game.mode_ctrl.state())
	game.trigger_twirl_action()
	_check(game.mode_ctrl.state() == "TWIRL", "Repeated twirl trigger succeeds cleanly")

	# Verify Virtual Joystick moves hero without keyboard input (P0-1 fix!)
	for _f in 50:
		game._physics_process(1.0 / 60.0)
	var j_start := game.pos_xz
	game.joy_vec = Vector2(0.0, -1.0)
	for _f in 25:
		game._physics_process(1.0 / 60.0)
	game.joy_vec = Vector2.ZERO
	_check(j_start.distance_to(game.pos_xz) > 0.8, "Virtual joystick steers hero cleanly without WASD (d=%.2fm)" % j_start.distance_to(game.pos_xz))

	# Verify Platform Standing top_y obstacle exemption (P0-3 fix!) & Bunnies/Stars reset
	var p0: Dictionary = game.world.platforms[0]
	var pc: Vector3 = p0["center"]
	game.pos_xz = Vector2(pc.x, pc.z)
	game.alt_y = pc.y
	game.vel_xz = Vector2.ZERO
	game.vel_y = 0.0
	game.grounded = true
	for _f in 10:
		game._physics_process(1.0 / 60.0)
	var p_drift := Vector2(pc.x, pc.z).distance_to(game.pos_xz)
	_check(p_drift < 0.25 and absf(game.alt_y - pc.y) < 0.15, "Hero stands stably on center of platform without pedestal push-out (drift=%.2fm)" % p_drift)

	# Verify Presets, Meadow Bunnies, and Star Hunt Reset
	_check(cat.presets.size() >= 4, "At least 4 curated one-click presets loaded")
	_check(game.world.bunnies.size() == 2 and game.world.stars.size() == 24, "Meadow has 2 interactive bunnies & 24 collectible stars")
	game.replay_star_hunt()
	_check(game.world.collected_star_count() == 0, "replay_star_hunt resets all collectible stars")

	game.enter_wardrobe()
	_check(game.in_wardrobe and game.mode_ctrl.state() == "WARDROBE", "Returns cleanly back to WARDROBE")
	game.apply_preset_look(1)
	_check(int(game.selection.get("outfit_idx", -1)) == 2 and not game.bubble_text.is_empty(), "Preset look applies outfit & triggers cute reaction bubble")

	# Mobile UX & Multi-Touch Regression Tests
	game.ui.size = Vector2(1440, 810)
	var yaw_before: float = game.preview_yaw
	var t0_down := InputEventScreenTouch.new()
	t0_down.index = 0
	t0_down.pressed = true
	t0_down.position = Vector2(960, 420)
	game._input(t0_down)
	var t0_up := InputEventScreenTouch.new()
	t0_up.index = 0
	t0_up.pressed = false
	t0_up.position = Vector2(960, 420)
	game._input(t0_up)
	_check(game.touch_ui_active and game._emu_touch_until_ms > 0, "ScreenTouch activates mobile touch_ui_active & dedup window")

	var emu_press := InputEventMouseButton.new()
	emu_press.device = -1
	emu_press.button_index = MOUSE_BUTTON_LEFT
	emu_press.pressed = true
	emu_press.position = Vector2(960, 420)
	game._input(emu_press)
	var emu_move := InputEventMouseMotion.new()
	emu_move.device = -1
	emu_move.position = Vector2(1080, 420)
	emu_move.relative = Vector2(120, 0)
	game._input(emu_move)
	var emu_rel := InputEventMouseButton.new()
	emu_rel.device = -1
	emu_rel.button_index = MOUSE_BUTTON_LEFT
	emu_rel.pressed = false
	emu_rel.position = Vector2(1080, 420)
	game._input(emu_rel)
	_check(game.touch_ui_active and is_equal_approx(game.preview_yaw, yaw_before), "Emulated mouse events from touch are deduplicated without clobbering touch UI")

	var zoom_before: float = game.wardrobe_zoom
	var pt0 := InputEventScreenTouch.new()
	pt0.index = 0
	pt0.pressed = true
	pt0.position = Vector2(920, 420)
	game._input(pt0)
	var pt1 := InputEventScreenTouch.new()
	pt1.index = 1
	pt1.pressed = true
	pt1.position = Vector2(980, 420)
	game._input(pt1)
	var pt1_drag := InputEventScreenDrag.new()
	pt1_drag.index = 1
	pt1_drag.position = Vector2(1160, 420)
	pt1_drag.relative = Vector2(180, 0)
	game._input(pt1_drag)
	var zoomed_in: float = game.wardrobe_zoom
	_check(zoomed_in < zoom_before - 0.05, "Wardrobe 2-finger pinch-out zooms camera closer smoothly")
	var pt1_in := InputEventScreenDrag.new()
	pt1_in.index = 1
	pt1_in.position = Vector2(990, 420)
	pt1_in.relative = Vector2(-170, 0)
	game._input(pt1_in)
	_check(game.wardrobe_zoom > zoomed_in + 0.05, "Wardrobe 2-finger pinch-in zooms camera out smoothly")
	pt0.pressed = false
	pt1.pressed = false
	game._input(pt0)
	game._input(pt1)

	game.exit_wardrobe_to_play()
	await process_frame
	var j0 := InputEventScreenTouch.new()
	j0.index = 0
	j0.pressed = true
	j0.position = Vector2(140, 620)
	game._input(j0)
	var j0_drag := InputEventScreenDrag.new()
	j0_drag.index = 0
	j0_drag.position = Vector2(200, 560)
	j0_drag.relative = Vector2(60, -60)
	game._input(j0_drag)
	_check(game._joy_touch_idx == 0 and game._joy_active and game.joy_anchor.is_equal_approx(Vector2(140, 620)) and game.joy_vec.length() > 0.5, "Playground lower-left touch spawns floating joystick & tracks thumb")

	var play_yaw_before: float = game.cam_yaw
	var o1 := InputEventScreenTouch.new()
	o1.index = 1
	o1.pressed = true
	o1.position = Vector2(1020, 380)
	game._input(o1)
	var o1_drag := InputEventScreenDrag.new()
	o1_drag.index = 1
	o1_drag.position = Vector2(1120, 380)
	o1_drag.relative = Vector2(100, 0)
	game._input(o1_drag)
	_check(game._joy_touch_idx == 0 and game._orbit_touch_idx == 1 and not is_equal_approx(game.cam_yaw, play_yaw_before), "Simultaneous multi-touch supports left thumb joystick + right thumb orbit")

	j0.pressed = false
	o1.pressed = false
	game._input(j0)
	game._input(o1)
	_check(game._joy_touch_idx == -1 and not game._joy_active and game._orbit_touch_idx == -1, "Releasing multi-touch fingers resets joystick & orbit owners cleanly")

	game.enter_wardrobe()
	var orig_ui_sz: Vector2 = game.ui.size
	game.ui.size = Vector2(450, 900)
	var port_pr: Rect2 = game.ui.wardrobe_panel_rect()
	var port_sr: Rect2 = game.ui.safe_insets()
	game.ui.scroll_panel(120.0)
	_check(game.ui.is_portrait() and game.ui.is_mobile_ui() and port_pr.position.y > 400.0 and port_pr.size.x > 400.0 and port_sr.size.x <= 450.0, "Portrait layout docks Wardrobe below 3D stage within safe-area insets")
	_check(game.ui.panel_scroll_y >= 0.0, "Mobile panel touch scroll updates and clamps panel_scroll_y")
	game.ui.size = orig_ui_sz

	# Interactive Toybox & Playfulness Verification (Mystery Box, Petting, Follow Pet, Piano Tiles, Bubbles, Gifts, Sticker Quests)
	_check(game.toys != null and game.toys.piano_tiles.size() == 7 and game.toys.bubbles.size() == 10 and game.toys.gifts.size() == 5 and game.toys.hoops.size() == 4, "DressUpToys spawns follow pet, 7 piano tiles, 10 bubbles, 5 gift boxes, and 4 sky hoops")
	_check(game.audio.has_clip("du_note_0") and game.audio.has_clip("du_bubble") and game.audio.has_clip("du_gift") and game.audio.has_clip("du_giggle") and game.audio.has_clip("du_transform"), "Extended playful SFX clips synthesized cleanly")
	var pre_changes: int = game.toys.outfit_changes
	game.open_mystery_box()
	_check(game.toys.outfit_changes == pre_changes + 1 and int(game.selection.get("hair_acc_idx", 0)) > 0 and not game.bubble_text.is_empty(), "Mystery Gift Box equips surprise outfit/accessories & triggers celebratory bubble")
	await process_frame
	var doll_sp: Vector2 = game.camera.unproject_position(game.avatar.position + Vector3.UP * 1.1)
	var pre_pets: int = game.toys.pet_taps
	_check(game._try_pet_avatar(doll_sp) and game.toys.pet_taps == pre_pets + 1, "Tapping doll on stage triggers giggle/heart reaction & increments pet taps")
	var companion_sp: Vector2 = game.camera.unproject_position(game.toys.pet_root.position + Vector3.UP * 0.3)
	_check(game._try_pet_avatar(companion_sp) and game.toys.pet_taps == pre_pets + 2, "Tapping follow pet companion triggers spin celebration & increments pet taps")

	game.exit_wardrobe_to_play()
	await process_frame
	# Walk onto first rainbow piano tile
	var tile0_xz: Vector2 = game.toys.piano_tiles[0]["xz"]
	game.pos_xz = tile0_xz
	game.alt_y = game.world.height_at(tile0_xz.x, tile0_xz.y)
	game.grounded = true
	game._physics_process(1.0 / 60.0)
	_check(game.toys.tiles_stepped >= 1, "Stepping on rainbow piano tile triggers musical note")

	# Touch a bubble & open a gift box
	var b0_pos: Vector3 = game.toys.bubbles[0]["base_pos"]
	game.pos_xz = Vector2(b0_pos.x, b0_pos.z)
	game.alt_y = b0_pos.y - 0.9
	game._physics_process(1.0 / 60.0)
	_check(game.toys.bubbles_popped >= 1, "Touching floating rainbow bubble pops it & increments bubbles_popped")

	var g0_pos: Vector3 = game.toys.gifts[0]["pos"]
	game.pos_xz = Vector2(g0_pos.x, g0_pos.z)
	game.alt_y = g0_pos.y - 0.9
	game._physics_process(1.0 / 60.0)
	_check(game.toys.gifts_opened >= 1 and game.toys.rainbow_trail_t > 0.0, "Touching surprise gift box opens gift & activates rainbow trail boost")

	# Complete remaining bubble requirement and check 3/3 sticker quest party
	var b1_pos: Vector3 = game.toys.bubbles[1]["base_pos"]
	game.pos_xz = Vector2(b1_pos.x, b1_pos.z)
	game.alt_y = b1_pos.y - 0.9
	game._physics_process(1.0 / 60.0)
	_check(game.toys.completed_quest_count() == 3 and game.toys.party_celebrated, "Completing all 3 sticker quests triggers grand party celebration")

	# Commercial Retention Loop: Star Bank, Locked Treasure Unlocking & Runway Showtime Rating
	game.session.wish_idx = 0
	game.set_wardrobe_option("hair_acc_idx", 0)
	game.catalog.reset_unlocks()
	game.set_wardrobe_option("outfit_idx", 0)
	_check(game.catalog.star_bank == 6 and not game.catalog.is_unlocked("outfit_idx", 4), "Catalog initializes 6 starter stars with rare items locked")
	game.enter_wardrobe()
	game._handle_ui_action({"action": "outfit", "idx": 4})
	_check(not game.catalog.is_unlocked("outfit_idx", 4) and int(game.selection.get("outfit_idx", 0)) != 4, "Locked 8-star outfit stays locked when player only has 6 stars")
	game._handle_ui_action({"action": "hair_acc", "idx": 8})
	_check(game.catalog.is_unlocked("hair_acc_idx", 8) and game.catalog.star_bank == 0 and int(game.selection.get("hair_acc_idx", 0)) == 8, "Clicking affordable 6-star accessory unlocks & equips it automatically")
	game.start_runway_show()
	_check(game.showtime_t > 2.0 and not game.showtime_rating.is_empty() and int(game.showtime_rating.get("score", 0)) >= 74, "Runway fashion show activates spotlight timer & style rating")

	# Persistent Custom Wardrobe Slots, Style Wish Orders, Follow Pets & Magic Wave Spell
	game.session.wish_idx = 0
	var pre_wish_stars: int = game.catalog.star_bank
	game.set_wardrobe_option("hair_acc_idx", 1)
	_check(game.catalog.star_bank == pre_wish_stars + 4 and game.session.wish_idx == 1, "Fulfilling active style wish rewards +4 stars and advances next wish")

	game.set_wardrobe_option("outfit_idx", 2)
	game.save_custom_slot(0)
	_check(game.session.has_slot(0), "Custom look saved into wardrobe slot #1")
	game.set_wardrobe_option("outfit_idx", 0)
	game.load_custom_slot(0)
	_check(int(game.selection.get("outfit_idx", 0)) == 2, "Loading wardrobe slot #1 restores saved outfit accurately")

	game._handle_ui_action({"action": "pet_select", "idx": 2})
	_check(game.toys.pet_type == 2 and game.toys._pet_variants[2].visible and not game.toys._pet_variants[0].visible, "Follow pet switcher cycles cleanly to Strawberry Kitty companion")

	game.exit_wardrobe_to_play()
	await process_frame
	var b2_pos: Vector3 = game.toys.bubbles[2]["base_pos"]
	var pre_pop_wave: int = game.toys.bubbles_popped
	game.pos_xz = Vector2(b2_pos.x, b2_pos.z) + Vector2(2.0, 0.0)
	game.alt_y = b2_pos.y - 0.9
	game.avatar.position = Vector3(game.pos_xz.x, game.alt_y, game.pos_xz.y)
	game.trigger_magic_burst()
	_check(game.toys.bubbles_popped > pre_pop_wave, "Playground Magic Burst wave pops nearby soap bubbles automatically")

	# Touch Scroll vs Card Tap Anti-Mistap, Pet Grounding & Anti-Clip, Stall Escape & Airborne Prop Carry
	game.enter_wardrobe()
	game.ui.size = Vector2(450, 900)
	game.ui.active_tab = 2
	game.ui.queue_redraw()
	await process_frame
	await process_frame
	var panel_pt: Vector2 = game.ui.wardrobe_panel_rect().get_center()
	var prev_acc: int = int(game.selection.get("hair_acc_idx", 0))
	var st_press := InputEventScreenTouch.new()
	st_press.index = 3; st_press.pressed = true; st_press.position = panel_pt
	game._input(st_press)
	var st_drag := InputEventScreenDrag.new()
	st_drag.index = 3; st_drag.position = panel_pt + Vector2(0.0, -34.0); st_drag.relative = Vector2(0.0, -34.0)
	game._input(st_drag)
	var st_rel := InputEventScreenTouch.new()
	st_rel.index = 3; st_rel.pressed = false; st_rel.position = panel_pt + Vector2(0.0, -34.0)
	game._input(st_rel)
	_check(game.ui.panel_scroll_y > 0.0 and int(game.selection.get("hair_acc_idx", 0)) == prev_acc, "Touch drag inside Wardrobe panel scrolls smoothly without accidentally triggering cards")
	game.ui.size = Vector2(1280, 720)

	# Grounded pet personal-space repulsion & airborne jump grounding check
	game._handle_ui_action({"action": "pet_select", "idx": 0})
	game.exit_wardrobe_to_play()
	game.set_wardrobe_option("prop_idx", 2)
	game.pos_xz = Vector2(0.0, -1.0)
	game.alt_y = 4.5
	game.grounded = false
	for _fi in 12:
		game._physics_process(1.0 / 60.0)
	await process_frame
	var pet_xz_d: float = Vector2(game.toys.pet_root.position.x - game.pos_xz.x, game.toys.pet_root.position.z - game.pos_xz.y).length()
	_check(pet_xz_d >= 0.90 and game.toys.pet_root.position.y < game.alt_y - 1.5, "Land follow pet stays grounded & clear of player body during jump (xz_d=%.2f, pet_y=%.2f)" % [pet_xz_d, game.toys.pet_root.position.y])
	var plush_air_inv: Dictionary = game.avatar.check_prop_socket_invariant()
	_check(bool(plush_air_inv.get("ok", false)), "Handheld plush keeps 6-DOF socket alignment smoothly during jump (%s)" % String(plush_air_inv.get("detail", "")))

	# Obstacle tap-to-walk stall guard
	var arch_obs_xz: Vector2 = Vector2(1.95, -7.8)
	game.pos_xz = arch_obs_xz + Vector2(0.0, 1.05)
	game.alt_y = 0.0
	game.grounded = true
	game._tap_target_xz = arch_obs_xz - Vector2(0.0, 2.0)
	game._has_tap_target = true
	game._tap_prev_dist = game.pos_xz.distance_to(game._tap_target_xz)
	game._tap_stall_t = 0.0
	for _fs in 50:
		game._physics_process(1.0 / 60.0)
	_check(not game._has_tap_target, "Tap-to-walk cancels automatically when stalled against obstacle instead of running in place")

	# Mobile Music & Dance Button Verification (Wardrobe + Mobile Playground + Auto-Unmute + Prop Grip)
	game.audio.toggle_mute()
	_check(game.audio.muted, "Audio toggles into mute cleanly before testing Music Dance unmute")
	game.enter_wardrobe()
	game._handle_ui_action({"action": "dance"})
	_check(game.dancing and game.avatar._dancing and game.toys.is_dancing and game.audio.dance_bgm and not game.audio.muted, "Wardrobe Music Dance button turns on dance mode, pet dance, and idol dance music track")
	for _fd in 20:
		game._physics_process(1.0 / 60.0)
	game.exit_wardrobe_to_play()
	game.ui.size = Vector2(450, 900)
	game.touch_ui_active = true
	await process_frame
	game._handle_ui_action({"action": "play_dance"})
	_check(game.dancing and game.avatar._dancing and game.audio.dance_bgm and game.rhythm != null and game.rhythm.active, "Mobile Portrait Playground Music Dance button activates idol dance + Starlight Concert 4-lane rhythm stage")
	_check(not game.avatar.clips["dance"].is_empty() and not game.avatar.clips["d_left"].is_empty() and not game.avatar.clips["d_up"].is_empty() and not game.avatar.clips["d_right"].is_empty() and not game.avatar.clips["d_down"].is_empty(), "Character GLB loads all 5 Blender-baked 3D dance clips cleanly")
	_check(game.rhythm.notes.size() >= 10, "Rhythm engine pre-schedules falling star notes aligned to 118 BPM bar")
	# Simulate freestyle tap between notes: must play gentle chime & dance WITHOUT harsh MISS popup!
	game._handle_ui_action({"action": "rhythm_lane", "idx": 2})
	_check(not game.rhythm.judge_text.contains("MISS") and game.avatar._rhythm_pulse > 0.3, "Freestyle tap triggers graceful dance pose without scolding MISS popup")
	# Simulate pressing the first scheduled note accurately on-beat via UI rhythm lane action + key input!
	var first_note: Dictionary = game.rhythm.notes[0]
	var tgt_t: float = float(first_note["time"])
	var tgt_lane: int = int(first_note["lane"])
	var wait_f := maxi(1, roundi((tgt_t - game.rhythm.song_t) * 60.0))
	for _fr in wait_f:
		game._physics_process(1.0 / 60.0)
	game._handle_ui_action({"action": "rhythm_lane", "idx": tgt_lane})
	_check(game.rhythm.score >= 150 and game.rhythm.combo == 1 and game.rhythm.fever > 0.10 and game.avatar._rhythm_clip_t > 0.1, "Hitting falling note scores combo points, builds SHOWTIME fever, and plays baked 3D dance clip")
	var pre_diff_cnt: int = game.rhythm.notes.size()
	game._handle_ui_action({"action": "rhythm_diff"})
	_check(game.rhythm.difficulty == 1 and game.rhythm.notes.size() >= pre_diff_cnt, "Difficulty toggle switches cleanly into Challenge chart mode")
	# Verify keyboard D/F/J/K lane hit works without accidentally triggering character walk!
	var next_n: Dictionary = {}
	for n_cand in game.rhythm.notes:
		if not bool(n_cand["hit"]) and not bool(n_cand["missed"]) and float(n_cand["time"]) > game.rhythm.song_t + 0.02:
			next_n = n_cand; break
	_check(not next_n.is_empty(), "Subsequent Challenge chart note exists for keyboard input test")
	if not next_n.is_empty():
		var w2 := maxi(1, roundi((float(next_n["time"]) - game.rhythm.song_t) * 60.0))
		for _fr2 in w2:
			game._physics_process(1.0 / 60.0)
		var lane_keys := [KEY_D, KEY_F, KEY_J, KEY_K]
		var kev := InputEventKey.new()
		kev.keycode = lane_keys[int(next_n["lane"])]
		kev.physical_keycode = kev.keycode
		kev.pressed = true
		game._input(kev)
		_check(game.rhythm.combo >= 2 and game.dancing, "Pressing D/F/J/K hits directional note cleanly without walking off or cancelling dance")
	# Verify explicit manual SHOWTIME trigger once fever crosses 0.30!
	game.rhythm.fever = 0.65
	var pre_st_score: int = game.rhythm.score
	game._handle_ui_action({"action": "rhythm_showtime"})
	_check(game.rhythm.score >= pre_st_score + 220 and game.rhythm.showtime_t > 2.0 and game.rhythm.judge_text.contains("SHOWTIME"), "Showtime button/action unleashes +220 bonus starburst & special dance clip")
	# Verify multi-song dance track switching (118 / 124 / 108 BPM) & rhythm sync + Audition moves!
	_check(game.audio.has_clip("du_clap") and game.audio.has_clip("du_showtime"), "Audio bank loads studio rhythm clap and SHOWTIME fanfare WAVs")
	_check(game.audio._bgm_tracks.size() == 3 and int(game.audio.current_song_bpm()) == 118, "Default dance track is 闪耀星梦曲 at 118 BPM with 3 studio MP3 tracks loaded")
	game._handle_ui_action({"action": "rhythm_song"})
	_check(game.audio.dance_track_idx == 1 and int(game.rhythm.bpm) == 124 and int(game.avatar.dance_bpm) == 124, "Song switch pill cycles cleanly to 彩虹草莓派对 124 BPM and syncs rhythm + avatar speed")
	var first_chord_n: Dictionary = {}
	for n_s1 in game.rhythm.notes:
		if not bool(n_s1["hit"]) and not bool(n_s1["missed"]) and float(n_s1["time"]) > game.rhythm.song_t + 0.02:
			first_chord_n = n_s1; break
	_check(not first_chord_n.is_empty(), "Song 1 emits active upcoming chart note after switch")
	if not first_chord_n.is_empty():
		var w_s1 := maxi(1, roundi((float(first_chord_n["time"]) - game.rhythm.song_t) * 60.0))
		for _fr_s1 in w_s1:
			game._physics_process(1.0 / 60.0)
		game._handle_ui_action({"action": "rhythm_lane", "idx": int(first_chord_n["lane"])})
		_check(game.rhythm.hit_ripples.size() >= 1 and game.rhythm.combo >= 3, "Hitting Candy Party note spawns expanding visual ripple ring and increments combo")
	game._handle_ui_action({"action": "rhythm_song"})
	_check(game.audio.dance_track_idx == 2 and int(game.rhythm.bpm) == 108 and game.rhythm.beats_per_bar == 3, "Second song switch moves cleanly to 108 BPM 3/4 月光仙子舞曲")
	var summary: Dictionary = game.rhythm.build_summary()
	_check(not summary.is_empty() and String(summary.get("msg", "")).contains("演唱会圆满落幕"), "Curtain-call summary computes score, trophy stars, and accuracy percentage cleanly")
	await process_frame
	var dance_prop_inv: Dictionary = game.avatar.check_prop_socket_invariant()
	_check(bool(dance_prop_inv.get("ok", false)), "Handheld prop keeps 6-DOF socket invariant across all dance phrases (%s)" % String(dance_prop_inv.get("detail", "")))
	var pre_end_stars: int = game.catalog.star_bank
	game._handle_ui_action({"action": "rhythm_exit"})
	_check(not game.dancing and not game.rhythm.active and game.catalog.star_bank >= pre_end_stars, "Rhythm Exit button exits Audition/O2Jam mode cleanly and grants curtain-call star bonus")
	game._handle_ui_action({"action": "play_dance"})
	game.trigger_jump()
	_check(not game.dancing and not game.avatar._dancing and not game.audio.dance_bgm and not game.rhythm.active, "Jumping cleanly exits music dance & rhythm stage back to normal playground music")

	# Multi-role optimization checks: Wish jump, Mood preset, Polaroid modal, 7-tile scale clear & lifecycle pause
	game.enter_wardrobe()
	game.session.wish_idx = 0
	game._handle_ui_action({"action": "wish_jump"})
	_check(game.ui.active_tab == 2, "Tapping Bunny Wish jumps straight to matching accessory tab")
	game._handle_ui_action({"action": "stage_mood", "idx": 2})
	_check(game.mood_preset == 2 and game.avatar.mood_preset == 2, "Stage Mood pill applies BrightEyes / smile preset to avatar")
	game._handle_ui_action({"action": "photo"})
	_check(game.polaroid_modal and game.polaroid_album.size() == 1, "Photo button captures portrait and opens Polaroid studio modal")
	game._handle_ui_action({"action": "photo_frame", "idx": 1})
	_check(game.polaroid_frame_idx == 1, "Polaroid frame selector updates active frame")
	game._handle_ui_action({"action": "photo_close"})
	_check(not game.polaroid_modal, "Closing Polaroid studio modal returns cleanly to wardrobe")
	game._notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	_check(AudioServer.is_bus_mute(AudioServer.get_bus_index("Master")) and game.audio.app_paused, "App pause cleanly mutes Master bus and marks audio paused")
	game._notification(Node.NOTIFICATION_APPLICATION_RESUMED)
	_check(not AudioServer.is_bus_mute(AudioServer.get_bus_index("Master")) and not game.audio.app_paused, "App resume restores Master bus cleanly")

	game.queue_free()
	await process_frame
	await process_frame

	print("DRESS_UP_GAME: %d passed, %d failed" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)
