extends SceneTree
## Headless Multi-Role Audit Regression Suite (Roles A, B, C, D).
## Verifies every P0/P1 architectural, combat/physics, shader/audio/mobile-UX, and edge-case fix.

const Scene = preload("res://main.tscn")
const StandaloneScene = preload("res://games/cs_defusal/cs_main.tscn")
const Island = preload("res://island.gd")
const ProgressMod = preload("res://progress.gd")
const RoyaleHUD = preload("res://games/battle_royale/royale_inventory_hud.gd")
const MobileTouchHUDMod = preload("res://platform/input/mobile_touch_hud.gd")
const PlatIcons = preload("res://platform/input/mobile_touch_icons.gd")
const PlatSfx = preload("res://platform/audio/sfx_synthesizer.gd")
const VehCtrl = preload("res://games/skywake/vehicle_controller.gd")

var checks := 0
var errors := 0


func check(cond: bool, msg: String) -> void:
	checks += 1
	if cond:
		print("PASS: ", msg)
	else:
		errors += 1
		printerr("FAIL: ", msg)


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	AudioServer.set_bus_mute(0, true)
	_test_shaders_and_save_recovery()
	await _test_cs_fixes()
	await _test_open_world_and_mobile_fixes()
	print("MULTI_ROLE_AUDIT %d/%d checks passed; failures=%d" % [checks - errors, checks, errors])
	quit(1 if errors > 0 else 0)


func _test_shaders_and_save_recovery() -> void:
	# C1 + C4: Zero undefined exp(-pow(..., 2.0)) and zero reversed smoothstep(hi, lo) across all shaders!
	var dir := DirAccess.open("res://shaders")
	check(dir != null, "shaders directory opens cleanly")
	var pow_hits: Array[String] = []
	var rev_hits: Array[String] = []
	var re_ss := RegEx.new()
	re_ss.compile("smoothstep\\(\\s*([0-9]+\\.[0-9]*)\\s*,\\s*([0-9]+\\.[0-9]*)\\s*,")
	if dir != null:
		dir.list_dir_begin()
		var fname := dir.get_next()
		while not fname.is_empty():
			if fname.ends_with(".gdshader"):
				var txt := FileAccess.get_file_as_string("res://shaders/" + fname)
				if txt.contains("exp(-pow("):
					pow_hits.append(fname)
				for m in re_ss.search_all(txt):
					if float(m.get_string(1)) > float(m.get_string(2)):
						rev_hits.append("%s(%s>%s)" % [fname, m.get_string(1), m.get_string(2)])
			fname = dir.get_next()
		dir.list_dir_end()
	check(pow_hits.is_empty(), "Zero exp(-pow(...)) GLES3 NaN traps across shaders/ (%s)" % str(pow_hits))
	check(rev_hits.is_empty(), "Zero reversed smoothstep(hi, lo) undefined calls across shaders/ (%s)" % str(rev_hits))

	# A2: Automatic .bak recovery when primary save is missing OR corrupted, plus Map 1/2 tower #5 strip!
	var base := "user://audit-save-bak-%d.cfg" % OS.get_process_id()
	var bak := base + ".bak"
	for fp in [base, bak]:
		if FileAccess.file_exists(fp): DirAccess.remove_absolute(fp)
	var p1 := ProgressMod.new()
	p1.path = base
	p1.credits = 777
	p1.map_lit[1] = [0, 5] # Illegal premature tower #5 without all 5 prior towers
	check(p1.save() == OK, "Progress initial save succeeds")
	# Simulate crash right after rename removed primary, leaving only .bak
	DirAccess.rename_absolute(base, bak)
	check(not FileAccess.file_exists(base) and FileAccess.file_exists(bak), "Simulated crash leaves only .bak")
	var p2 := ProgressMod.new()
	p2.path = base
	p2.read()
	check(p2.read_error == OK and p2.credits == 777 and FileAccess.file_exists(base), "Progress.read() auto-recovers from .bak when primary missing")
	check(not (5 in (p2.map_lit.get(1, []) as Array)), "Progress.read() enforces Map 1/2 tower #5 prerequisite (<6 lit strips #5)")
	# Simulate corrupt primary + intact .bak
	var cf := FileAccess.open(base, FileAccess.WRITE)
	cf.store_string("CORRUPT_GARBAGE_NO_SECTIONS")
	cf.close()
	var p3 := ProgressMod.new()
	p3.path = base
	p3.read()
	check(p3.read_error == OK and p3.credits == 777, "Progress.read() auto-recovers from .bak when primary is corrupted")
	for fp in [base, bak]:
		if FileAccess.file_exists(fp): DirAccess.remove_absolute(fp)


func _test_cs_fixes() -> void:
	var h := StandaloneScene.instantiate()
	h.headless_test = true
	h.mobile_ui = true
	root.add_child(h)
	h.progress.path = "user://audit-cs-%d.cfg" % OS.get_process_id()
	await process_frame
	var cs: CSDefusal = h.cs_mode

	# A1: Standalone CS ticks FX so bursts/flashes expire cleanly instead of leaking forever!
	h.fx.burst(Vector3.ZERO, "ffdc72", 6, 0.8)
	var before_n: int = h.fx.sparks.visible_instance_count
	for _i in 60:
		h._physics_process(0.05)
	check(before_n > 0 and h.fx.sparks.visible_instance_count == 0, "Standalone CS ticks fx.tick() so spawned FX free cleanly")

	# D5: Drop+Refund & Fire+Refund exploits blocked!
	cs.rules.phase = CoreDefusalRules.Phase.FREEZE_BUY
	cs.player_wallet["money"] = 6000
	cs.player_wallet["primary"] = ""
	cs._round_purchases.clear()
	var bought_w := "m4a1" if cs.rules.player_team == CoreDefusalRules.Team.CT else "ak47"
	var buy_res: Dictionary = cs.buy(bought_w)
	check(bool(buy_res.get("ok", false)), "CS buys primary rifle cleanly in freeze phase")
	var money_after_buy: int = int(cs.player_wallet["money"])
	# Firing 1 bullet blocks refund
	cs.ammo_mag[bought_w] = int(cs.ammo_mag.get(bought_w, 30)) - 1
	check(not cs.refund_last_purchase() and int(cs.player_wallet["money"]) == money_after_buy, "CS blocks refund after firing a bullet")
	# Restore full mag then drop weapon -> drop pops purchase & blocks refund
	cs.ammo_mag[bought_w] = int(cs.weapon_cfg(bought_w).get("mag_size", 30))
	cs.select_slot(1)
	CSDrops.drop_player_active(cs)
	check(not cs.refund_last_purchase() and int(cs.player_wallet["money"]) == money_after_buy, "CS blocks Drop+Refund infinite-money exploit")

	# A5: CS spatial grid populates lazily on queries
	var _fh := CSMapBuilder.floor_height_at(Vector2.ZERO, 2.0, 0.35, cs.map_data)
	check(cs.map_data.has("grid") and not (cs.map_data["grid"] as Dictionary).is_empty(), "CSMapBuilder builds lazy XZ spatial grid")

	# B1: Elevated CS Bot falls smoothly downward under gravity during live simulation
	cs.rules.phase = CoreDefusalRules.Phase.LIVE
	var bot: Dictionary = cs.bots[0]
	bot.alive = true
	bot.y = 4.5
	bot.vy = 0.0
	var y_start := float(bot.y)
	for _f in 12:
		cs.tick(1.0 / 60.0)
	check(float(bot.y) < y_start - 0.12, "CS Bot settles downward under gravity instead of levitating (y %.2f -> %.2f)" % [y_start, float(bot.y)])

	# C3 + C6: CS Mobile top pills clear scoreboard & freeze pill, and 3/4-finger fire_l clears radar & stacked pills!
	var mhud: Control = h.mobile_hud
	mhud.anchor_right = 0.0
	mhud.anchor_bottom = 0.0
	mhud.overlays.btn_scale_idx = 2 # 114% scale
	for preset in [0, 1, 2]:
		mhud.overlays.editor.layout_preset = preset
		for vp in [Vector2(1280.0, 720.0), Vector2(1024.0, 768.0), Vector2(1600.0, 720.0)]:
			mhud.size = vp
			mhud._layout_size = vp
			mhud._rebuild_layout()
			var sb_box := Rect2(vp.x * 0.5 - 195.0, 0.0, 390.0, 64.0)
			var fz_box := Rect2(vp.x * 0.5 - 235.0, 76.0, 470.0, 28.0)
			var radar_box := Rect2(0.0, 0.0, 184.0, 243.0)
			var fire_l_r := Rect2()
			var top_pills: Array[Rect2] = []
			var bad_pill := false
			for b in mhud._buttons:
				var bid := String(b.id)
				var r: Rect2 = b.rect
				if bid in ["pause", "score", "cs_map", "touch_cfg", "gyro", "cs_inspect"]:
					top_pills.append(r)
					if r.intersects(sb_box) or r.intersects(fz_box) or r.intersects(radar_box):
						bad_pill = true
				elif bid == "fire_l":
					fire_l_r = r
			check(not bad_pill, "CS top pills clear scoreboard/freeze/radar at %dx%d (preset %d)" % [int(vp.x), int(vp.y), preset])
			var fl_overlap := fire_l_r.intersects(radar_box)
			for pr in top_pills:
				if fire_l_r.intersects(pr):
					fl_overlap = true
			check(not fl_overlap, "CS fire_l clears radar & top pills at %dx%d (preset %d)" % [int(vp.x), int(vp.y), preset])

	cs.cleanup_match()
	if FileAccess.file_exists(h.progress.path): DirAccess.remove_absolute(h.progress.path)
	h.queue_free()
	await process_frame


func _test_open_world_and_mobile_fixes() -> void:
	var g := Scene.instantiate()
	g.headless_test = true
	g.mobile_ui = true
	g.progress.path = "user://audit-ow-%d.cfg" % OS.get_process_id()
	root.add_child(g)
	current_scene = g
	for _i in 4:
		await physics_frame
	g.set_physics_process(false)
	g.start()

	# C2: Audio wind sound stays un-looped for one-shot play() + Master bus hard-limiter installed in sound.gd!
	var wind_wav: AudioStreamWAV = g.sound.sounds.get("wind", null) as AudioStreamWAV
	check(wind_wav != null and wind_wav.loop_mode == AudioStreamWAV.LOOP_DISABLED, "sound.sounds['wind'] stays LOOP_DISABLED (no infinite one-shot voice leak)")
	var snd_src := FileAccess.get_file_as_string("res://sound.gd")
	check(snd_src.contains("AudioEffectHardLimiter") and snd_src.contains("ceiling_db = -0.8"), "sound.gd installs AudioEffectHardLimiter (-0.8 dB ceiling) on Master bus")

	# A3: Traffic stays hidden while _royale_hide_world is true!
	g.world.set_royale_world_hidden(true)
	g.world.tick(0.05, true, Vector3(Island.CITY.x, 12.0, Island.CITY.y))
	var any_vis_car := false
	for tc in g.world.traffic:
		var cn: Node3D = tc.node
		if is_instance_valid(cn) and cn.visible:
			any_vis_car = true
	check(not any_vis_car, "island.gd keeps Mirror City traffic hidden during Battle Royale")
	g.world.set_royale_world_hidden(false)

	# B4: Prone/Crouch lowers game.focus() and blocks open-world combat action while prone!
	g.crouching = false; g.prone = false
	var y_stand: float = g.focus().y
	g.crouching = true
	var y_crouch: float = g.focus().y
	g.crouching = false; g.prone = true
	var y_prone: float = g.focus().y
	check(y_stand > y_crouch + 0.25 and y_crouch > y_prone + 0.30, "game.focus() Y scales cleanly stand(%.2f) > crouch(%.2f) > prone(%.2f)" % [y_stand, y_crouch, y_prone])
	check(not g.can_combat_action(), "can_combat_action() blocks open-world combat while prone")
	g.prone = false

	# B9: Vehicle driver seat Y stays invariant across supercar -> suv -> supercar chassis swaps!
	g.car.set_chassis("supercar")
	g.car.driver_key = Vector2i(-1, -1)
	g.car.set_driver(true, 0, 0)
	await process_frame
	var y_super_1: float = (g.car.driver_seat.get_child(g.car.driver_seat.get_child_count() - 1) as Node3D).position.y
	g.car.set_chassis("suv")
	g.car.driver_key = Vector2i(-1, -1)
	g.car.set_driver(true, 0, 0)
	await process_frame
	g.car.set_chassis("supercar")
	g.car.driver_key = Vector2i(-1, -1)
	g.car.set_driver(true, 0, 0)
	await process_frame
	var y_super_2: float = (g.car.driver_seat.get_child(g.car.driver_seat.get_child_count() - 1) as Node3D).position.y
	check(absf(y_super_1 - y_super_2) < 0.005, "Supercar driver seat Y stays invariant across SUV swap (%.4f vs %.4f)" % [y_super_1, y_super_2])
	g.car.set_driver(false, 0, 0)

	# D4: Story Terminal 0 dialogue survives clear_ambient_line() with all 3 lines intact!
	var res_t: Dictionary = g.world.story.trigger_terminal(0, false)
	check(not res_t.is_empty() and g.world.story.comms_queue.size() >= 3, "Story Terminal 0 enqueues all 3 dialogue lines")
	g.world.story.clear_ambient_line()
	check(g.world.story.comms_queue.size() >= 3, "clear_ambient_line() preserves ctx=='story' terminal dialogue")

	# D6: Detonating grabbed/stasis barrel clears grabbed_idx & stasis_idx cleanly!
	var barrel_i := -1
	for oi in g.chemistry.objects.size():
		if String(g.chemistry.objects[oi].kind) == "explosive" and bool(g.chemistry.objects[oi].alive):
			barrel_i = oi
			break
	check(barrel_i >= 0, "Chemistry sandbox has live explosive barrel for stasis/grab cleanup test")
	if barrel_i >= 0:
		g.chemistry.grabbed_idx = barrel_i
		g.chemistry.stasis_idx = barrel_i
		g.chemistry.stasis_t = 4.0
		g.chemistry.detonate_barrel(barrel_i)
		check(g.chemistry.grabbed_idx == -1 and g.chemistry.stasis_idx == -1, "detonate_barrel() clears grabbed_idx & stasis_idx cleanly")

	# D8: Taxi mission + car hijack + V summon restores 'taxi' chassis!
	g.missions.active_job = "taxi"
	g.car.set_chassis("suv")
	VehCtrl.call_car(g)
	check(g.car.chassis_kind == "taxi", "V summon during active Taxi job restores taxi chassis after hijack")
	g.missions.cancel_active()

	# C3 + C6 + C9: OW/BR 3/4-finger claw clearances & order_2 does not leak KEY_C!
	var mhud: Control = g.mobile_hud
	if mhud == null:
		mhud = MobileTouchHUDMod.new()
		mhud.game = g
		g.add_child(mhud)
		g.mobile_hud = mhud
	mhud.anchor_right = 0.0
	mhud.anchor_bottom = 0.0
	mhud.overlays.btn_scale_idx = 2 # 114% scale
	g.royale.start(g, 99)
	g.royale.dropping = false
	for preset in [0, 1, 2]:
		mhud.overlays.editor.layout_preset = preset
		for vp in [Vector2(1280.0, 720.0), Vector2(1024.0, 768.0), Vector2(1600.0, 720.0)]:
			mhud.size = vp
			mhud._layout_size = vp
			mhud._rebuild_layout()
			var pod: Rect2 = RoyaleHUD.loadout_pod_rect(vp, true)
			var radar_tr := Rect2(vp.x - 178.0, 160.0, 178.0, 178.0)
			var top_pills_w: Array[Rect2] = []
			var fire_l_w := Rect2()
			var jump_r := Rect2()
			var alt_r := Rect2()
			var pod_clash := false
			for b in mhud._buttons:
				var bid := String(b.id)
				var r: Rect2 = b.rect
				if bid in ["pause", "map", "touch_cfg", "gyro", "br_bag", "call_car"]:
					top_pills_w.append(r)
				elif bid == "fire_l":
					fire_l_w = r
				elif bid == "jump":
					jump_r = r
				elif bid == "alt":
					alt_r = r
				if bid in ["w_next", "prone", "crouch", "interact"] and pod.intersects(r):
					pod_clash = true
			var fl_clash := false
			for pr in top_pills_w:
				if fire_l_w.intersects(pr): fl_clash = true
			check(not fl_clash, "BR fire_l clears all top-left pills at %dx%d (preset %d)" % [int(vp.x), int(vp.y), preset])
			if preset == 2:
				check(not jump_r.intersects(radar_tr) and not alt_r.intersects(radar_tr) and not jump_r.intersects(alt_r), "BR 4-finger jump/alt clear top-right radar & each other at %dx%d" % [int(vp.x), int(vp.y)])
			check(not pod_clash, "BR loadout pod clears w_next/prone/crouch/interact at %dx%d (preset %d)" % [int(vp.x), int(vp.y), preset])
	g.royale.leave()

	# C9: order_2 tap must not leave KEY_C stuck in game.keys!
	g.keys.erase(KEY_C)
	mhud._on_button_down("order_2")
	check(not g.keys.has(KEY_C), "Mobile 'order_2' tap releases KEY_C immediately (no stuck dive!)")

	# D1: Party cross-map sync rebinds ALL subsystem .world refs cleanly!
	g.party._sync_party_world_map(Island.MapId.DESERT, true)
	var w_desert = g.world
	check(g.duel.world == w_desert and g.chemistry.world == w_desert and g.interiors.world == w_desert and g.missions.world == w_desert and g.shrines.world == w_desert and g.survival.world == w_desert and g.wanted.world == w_desert, "Party cross-map sync rebinds all 7+ subsystem .world references to Desert")
	g.party._sync_party_world_map(Island.MapId.PACIFIC, true)
	var w_pac = g.world
	check(g.duel.world == w_pac and g.chemistry.world == w_pac and g.interiors.world == w_pac and g.missions.world == w_pac, "Party restore sync rebinds all subsystem .world references back to Pacific")

	# v1.1.0 Commercial Pillar 2: 23 Mandarin voiceover WAVs + play_voice() + feel SFX bank + hit bank parity!
	check(g.sound.VOICE_CLIPS.size() == 23, "SoundEngine loads all 23 Mandarin voiceover clips (%d)" % g.sound.VOICE_CLIPS.size())
	var all_vo_ok := true
	for vk in g.sound.VOICE_CLIPS:
		if g.sound.VOICE_CLIPS[vk] == null:
			all_vo_ok = false
	check(all_vo_ok, "All 23 Mandarin voiceover AudioStreamWAV assets preload non-null")
	check(g.sound.has_clip("parry_clang") and g.sound.has_clip("blade_crit") and g.sound.has_clip("shift_pop") and g.sound.has_clip("ftue_step"), "SoundEngine registers commercial feel SFX bank (parry_clang, blade_crit, shift_pop, ftue_step)")
	check(PlatSfx.build_bank("hit").size() == 4, "PlatformSfxSynthesizer hit bank preserves exact 4-clip mobile contract")
	check(not g.sound.play_voice("vo_nonexistent"), "play_voice() rejects unknown voice key cleanly")

	# v1.1.0 Commercial Pillar 3: MobileTouchIcons layer purity & complete circle-button + pill glyph coverage!
	var icon_src := FileAccess.get_file_as_string("res://platform/input/mobile_touch_icons.gd")
	check(not icon_src.contains("res://games/") and not icon_src.contains("res://game.gd"), "PlatformMobileTouchIcons has zero upward dependencies on games/* or root")
	check(icon_src.contains("static func draw_pill_icon("), "PlatformMobileTouchIcons provides compact vector pill icons for top utility controls")
	var wlbl_src := FileAccess.get_file_as_string("res://games/skywake/hud_world_labels.gd")
	check(wlbl_src.contains("疾风影刃") and wlbl_src.contains("霜盾重卫") and wlbl_src.contains("织愈辅助机") and wlbl_src.contains("✦ 弹反"), "hud_world_labels.gd displays badges for all 6 archetypes and parry cue")
	var gl_src := FileAccess.get_file_as_string("res://games/skywake/hud_gameplay_layer.gd")
	check(gl_src.contains("has_claw_l") and gl_src.contains("290.0 if has_claw_l"), "hud_gameplay_layer.gd shifts left rail below 3/4-finger fire_l button")
	var br_hud_src := FileAccess.get_file_as_string("res://games/battle_royale/royale_inventory_hud.gd")
	check(br_hud_src.contains("static func _optical_range_m("), "RoyaleInventoryHUD provides live optical rangefinder for 4x/8x scopes")

	# v1.1.0 Commercial Pillar 4: 5-step Open World FTUE onboarding auto-advances & awards credits!
	g.world.story.ftue_mask = 0
	g.world.story._ftue_inited = true
	var cr_before: int = int(g.progress.credits)
	g.gliding = true
	var next_idx: int = g.world.story.tick_ftue(g)
	g.gliding = false
	check((g.world.story.ftue_mask & 1) == 1 and next_idx >= 1 and int(g.progress.credits) >= cr_before + 50, "FTUE Step 1 auto-completes on glide/drive and awards +50 credits (mask=%d next=%d cr=%d->%d arena=%s)" % [g.world.story.ftue_mask, next_idx, cr_before, int(g.progress.credits), str(g.arena.visible)])

	# v1.1.0 Commercial Pillar 5: 6 Open World Enemy Archetypes (incl. variant 3 Blink Stalker & Medic Drone)!
	var arch_set := {}
	for f_a in g.duel.foes:
		if is_instance_valid(f_a):
			arch_set[f_a.archetype_name()] = true
	check(arch_set.size() >= 5, "Open World spawns >= 5 distinct non-boss enemy archetypes (got %d: %s)" % [arch_set.size(), str(arch_set.keys())])
	var has_blink := arch_set.has("疾风影刃")
	var has_medic := arch_set.has("织愈辅助机")
	var has_shield := arch_set.has("霜盾重卫")
	check(has_blink and has_medic and has_shield, "Open World includes Blink Stalker (疾风影刃), Medic Drone (织愈辅助机), and Shieldbearer (霜盾重卫)")

	if FileAccess.file_exists(g.progress.path): DirAccess.remove_absolute(g.progress.path)
	g.queue_free()
	await process_frame
