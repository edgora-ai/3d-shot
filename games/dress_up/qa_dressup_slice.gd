extends SceneTree

## Gate 2 / Gate 4 QA Evidence Capture Script for Starlight Dress-Up.
## Captures full-resolution 1280x720 screenshots across Wardrobe outfits, hair accessories,
## close-up head checks, and live Run & Jump playground action.

const DressUpScene := preload("res://games/dress_up/dress_up.tscn")


func _initialize() -> void:
	_run.call_deferred()


func _snap(out_dir: String, fname: String) -> void:
	await process_frame
	await process_frame
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	img.save_png(out_dir.path_join(fname))


func _tick_wardrobe(game: DressUpMain, frames: int) -> void:
	for _i in frames:
		game._step_wardrobe(1.0 / 60.0)
		if game.toys != null and game.avatar != null:
			game.toys.tick(1.0 / 60.0, true, game.avatar.position, game.preview_yaw, true, 0.0)
		game.world.tick(1.0 / 60.0, Vector3.ZERO)


func _run() -> void:
	var out_dir := "/tmp/dressup_qa"
	var args := OS.get_cmdline_user_args()
	for i in args.size() - 1:
		if args[i] == "--out":
			out_dir = args[i + 1]
	DirAccess.make_dir_recursive_absolute(out_dir)

	var game := DressUpScene.instantiate() as DressUpMain
	game.headless_test = true
	root.add_child(game)
	await process_frame
	await process_frame
	await process_frame

	# 1. Wardrobe: Muyu + Princess Ballgown + Tiara + Butterfly Wings + Star Wand
	game.ui.active_tab = 1
	game.set_wardrobe_option("char_idx", 0)
	game.set_wardrobe_option("hairstyle_idx", 0)
	game.set_wardrobe_option("outfit_idx", 0)
	game.set_wardrobe_option("palette_idx", 0)
	game.set_wardrobe_option("hair_acc_idx", 1)
	game.set_wardrobe_option("wing_idx", 1)
	game.set_wardrobe_option("prop_idx", 1)
	game.preview_yaw = PI - 0.26
	game._snap_wardrobe_camera(0.0)
	_tick_wardrobe(game, 36)
	await _snap(out_dir, "01_wardrobe_princess_tiara.png")

	# 2. Wardrobe Head Close-up: TwinTails + Bunny Ears + Lavender
	game.ui.active_tab = 2
	game.set_wardrobe_option("hairstyle_idx", 1)
	game.set_wardrobe_option("palette_idx", 1)
	game.set_wardrobe_option("hair_acc_idx", 2)
	game.set_wardrobe_option("wing_idx", 0)
	game.set_wardrobe_option("prop_idx", 0)
	game.preview_yaw = PI - 0.28
	game._snap_wardrobe_camera(0.0)
	_tick_wardrobe(game, 45)
	await _snap(out_dir, "02_head_twintails_bunny.png")

	# 3. Wardrobe: Lingfeng + Idol Dress + Cat Ears + Sky Blue + Plush Bunny
	game.ui.active_tab = 1
	game.set_wardrobe_option("char_idx", 1)
	game.set_wardrobe_option("hairstyle_idx", 0)
	game.set_wardrobe_option("outfit_idx", 1)
	game.set_wardrobe_option("palette_idx", 2)
	game.set_wardrobe_option("hair_acc_idx", 4)
	game.set_wardrobe_option("wing_idx", 3)
	game.set_wardrobe_option("prop_idx", 2)
	game.preview_yaw = PI + 0.24
	game._snap_wardrobe_camera(0.0)
	_tick_wardrobe(game, 45)
	await _snap(out_dir, "03_wardrobe_lingfeng_idol_cat.png")

	# 4. Wardrobe: Muyu + Princess Long Hair + Fairy Petal + Flower Crown + Angel Wings + Parasol
	game.set_wardrobe_option("char_idx", 0)
	game.set_wardrobe_option("hairstyle_idx", 2)
	game.set_wardrobe_option("outfit_idx", 2)
	game.set_wardrobe_option("palette_idx", 3)
	game.set_wardrobe_option("hair_acc_idx", 5)
	game.set_wardrobe_option("wing_idx", 2)
	game.set_wardrobe_option("prop_idx", 3)
	game.preview_yaw = PI - 0.28
	game._snap_wardrobe_camera(0.0)
	_tick_wardrobe(game, 45)
	await _snap(out_dir, "04_wardrobe_fairy_flower.png")

	# 5. Wardrobe Head Close-up: Star Clips + Beret / Hoodie check
	game.ui.active_tab = 2
	game.set_wardrobe_option("hairstyle_idx", 0)
	game.set_wardrobe_option("outfit_idx", 3)
	game.set_wardrobe_option("palette_idx", 4)
	game.catalog.try_unlock("hair_acc_idx", 7, false)
	game.set_wardrobe_option("hair_acc_idx", 7) # Beret
	game.set_wardrobe_option("wing_idx", 0)
	game.set_wardrobe_option("prop_idx", 0)
	game.preview_yaw = PI - 0.32
	game._snap_wardrobe_camera(0.0)
	_tick_wardrobe(game, 45)
	await _snap(out_dir, "05_head_hoodie_beret.png")

	# 6. Wardrobe Head Close-up: Twin Star Clips (Clean +X Temple) + Sakura Hair
	game.set_wardrobe_option("hair_color_idx", 1) # Sakura pink hair
	game.catalog.try_unlock("hair_acc_idx", 6, false)
	game.set_wardrobe_option("hair_acc_idx", 6) # Star clips
	game.preview_yaw = PI + 0.54
	game._snap_wardrobe_camera(0.0)
	_tick_wardrobe(game, 45)
	await _snap(out_dir, "06_head_star_clips.png")

	# 7. Wardrobe Full Check: Lingfeng + BunnyHoodie + Big Bow (Tab 5 Wings/Props UI!)
	game.ui.active_tab = 5
	game.wardrobe_closeup_mode = 0
	game.set_wardrobe_option("char_idx", 1)
	game.set_wardrobe_option("hairstyle_idx", 1) # TwinTails on Lingfeng!
	game.set_wardrobe_option("outfit_idx", 3)    # BunnyHoodie
	game.set_wardrobe_option("palette_idx", 4)   # Candy Lemon
	game.set_wardrobe_option("hair_acc_idx", 3)  # Big Bow
	game.set_wardrobe_option("wing_idx", 0)
	game.set_wardrobe_option("prop_idx", 1)      # Star Wand
	game.preview_yaw = PI + 0.30
	game._snap_wardrobe_camera(0.0)
	_tick_wardrobe(game, 36)
	await _snap(out_dir, "07_wardrobe_hoodie_bow.png")

	# 8. Wardrobe Back/Side Angle: Muyu + Sailor Dress + Angel Halo + Butterfly Wings + Parasol! (Tab 4 Hair/Eye UI!)
	game.ui.active_tab = 4
	game.wardrobe_closeup_mode = 0
	game.set_wardrobe_option("char_idx", 0)
	game.set_wardrobe_option("hairstyle_idx", 2) # Princess Long
	game.catalog.try_unlock("outfit_idx", 4, false)
	game.catalog.try_unlock("hair_acc_idx", 8, false)
	game.set_wardrobe_option("outfit_idx", 4)    # Sailor
	game.set_wardrobe_option("palette_idx", 2)   # Sky Blue
	game.set_wardrobe_option("hair_acc_idx", 8)  # Angel Halo
	game.set_wardrobe_option("wing_idx", 1)      # Butterfly Wings
	game.set_wardrobe_option("prop_idx", 3)      # Lace Parasol
	game.preview_yaw = PI + 1.05                 # Side-back angle to inspect HairPrincess clearance, Sailor collar, Halo & Parasol
	game._snap_wardrobe_camera(0.0)
	_tick_wardrobe(game, 36)
	await _snap(out_dir, "08_wardrobe_sailor_halo_side.png")

	# 9. Playground Run: Muyu in Princess Dress + Tiara + Butterfly Wings + Star Wand running north!
	game.set_wardrobe_option("hair_color_idx", 0)
	game.set_wardrobe_option("hairstyle_idx", 0)
	game.set_wardrobe_option("outfit_idx", 0)
	game.set_wardrobe_option("palette_idx", 0)
	game.set_wardrobe_option("hair_acc_idx", 1)
	game.set_wardrobe_option("wing_idx", 1)
	game.set_wardrobe_option("prop_idx", 1)
	game.exit_wardrobe_to_play()
	game.pos_xz = Vector2(0.0, -4.0)
	game.cam_yaw = 0.0
	game._keys[KEY_W] = true
	game._keys[KEY_SHIFT] = true
	for _i in 22:
		game._physics_process(1.0 / 60.0)
	await _snap(out_dir, "09_playground_run.png")

	# 10. Playground Jump: Mid-air Jump with crisp foreground camera & visible landing shadow!
	game._keys.erase(KEY_W)
	game._keys.erase(KEY_SHIFT)
	game.pos_xz = Vector2(-2.8, -2.2)
	game.vel_xz = Vector2.ZERO
	game.alt_y = game.world.height_at(-2.8, -2.2)
	game.grounded = true
	game.hero_yaw = PI * 0.88
	game.cam_yaw = 0.20
	game.camera.position = Vector3(-2.8, game.alt_y + 2.1, 2.4)
	game.trigger_jump()
	for _i in 12:
		game._physics_process(1.0 / 60.0)
	game.trigger_jump() # Double jump spin + sparkles!
	for _i in 7:
		game._physics_process(1.0 / 60.0)
	await _snap(out_dir, "10_playground_jump.png")

	if "--portrait" in args:
		DisplayServer.window_set_size(Vector2i(450, 900))
		await process_frame
		await process_frame
		game.touch_ui_active = true
		game.enter_wardrobe()
		game.ui.active_tab = 1
		game._snap_wardrobe_camera(0.0)
		_tick_wardrobe(game, 18)
		await _snap(out_dir, "11_mobile_portrait_wardrobe.png")
		game.exit_wardrobe_to_play()
		for _i in 12:
			game._physics_process(1.0 / 60.0)
		await _snap(out_dir, "12_mobile_portrait_playground.png")
		game.set_dancing(true)
		game.cam_yaw = PI * 0.88
		game.cam_pitch = 0.14
		# Advance song_t so multiple falling O2Jam/Audition arrows fill the lanes & hit a clean beat!
		for _i in 45:
			game._physics_process(1.0 / 60.0)
		for hit_k in 2:
			for nc in game.rhythm.notes:
				if not bool(nc["hit"]) and not bool(nc["missed"]):
					var wait_f := maxi(1, roundi((float(nc["time"]) - game.rhythm.song_t) * 60.0))
					if wait_f <= 40:
						for _wf in wait_f:
							game._physics_process(1.0 / 60.0)
						game.rhythm.hit_lane(int(nc["lane"]), game.avatar, game.toys, game.world, game.audio, game.catalog, game.ui, game)
						break
		game.rhythm.fever = 0.72
		await _snap(out_dir, "13_mobile_portrait_dance.png")
		DisplayServer.window_set_size(Vector2i(1280, 720))
		await process_frame
		await process_frame
		game.touch_ui_active = false
		game._handle_ui_action({"action": "rhythm_diff"})
		for _dr in 36:
			game._physics_process(1.0 / 60.0)
		await _snap(out_dir, "14_desktop_rhythm_dance.png")

		# 15..18: Clear full-body 3D dance animation showcase across all baked clips (HUD hidden so limbs/joints/hem are 100% visible)
		game.ui.visible = false
		game.cam_yaw = PI * 0.88
		game.cam_pitch = 0.14
		for _g in 28:
			game._physics_process(1.0 / 60.0)
		await _snap(out_dir, "15_dance_pose_groove.png")
		game.avatar.trigger_rhythm_move(2, false, 4) # DanceMoveUp
		for _u in 20:
			game._physics_process(1.0 / 60.0)
		await _snap(out_dir, "16_dance_pose_up.png")
		game.avatar.trigger_rhythm_move(0, false, 5) # DanceMoveLeft
		for _l in 20:
			game._physics_process(1.0 / 60.0)
		await _snap(out_dir, "17_dance_pose_left.png")
		game.avatar.trigger_rhythm_move(3, true, 10) # DanceMoveRight pirouette -> Idol Curtsy Finale!
		for _r in 48:
			game._physics_process(1.0 / 60.0)
		await _snap(out_dir, "18_dance_pose_right_showtime.png")
		game.ui.visible = true

	game.queue_free()
	await process_frame
	await process_frame
	print("QA_DRESSUP_CAPTURE DONE:", out_dir)
	quit(0)
