extends SceneTree

## Layer 2 Platform Layer Verification Suite (tests/platform_layer.gd)
## Verifies:
## 1. Static zero upward dependencies (platform/ NEVER imports games/* or root *.gd)
## 2. PlatformSfxSynthesizer lazy per-game bank isolation & PCM integrity
## 3. PlatformModeRegistry uniform multi-game lifecycle & modal delegation
## 4. PlatformTouchLayoutEditor claw presets, JSON persistence & 4-aspect-ratio non-overlap geometry
## 5. PlatformTouchSettingsDrawer 2-column layout & pref contract
## 6. PlatformWarmupOverlay multi-frame hold & fade contract
## 7. PlatformAppLifecycle Android PAUSED/RESUMED audio suspend & restore

const GameScene = preload("res://main.tscn")
const TouchOverlays = preload("res://platform/input/mobile_touch_overlays.gd")
const PlatGameMode = preload("res://platform/mode/game_mode.gd")
const PlatModeRegistry = preload("res://platform/mode/mode_registry.gd")
const PlatSfx = preload("res://platform/audio/sfx_synthesizer.gd")
const PlatEditor = preload("res://platform/input/touch_layout_editor.gd")
const PlatDrawer = preload("res://platform/input/touch_settings_drawer.gd")
const PlatWarmup = preload("res://platform/input/warmup_overlay.gd")
const PlatHubTitle = preload("res://platform/ui/game_hub_title.gd")
const PlatPerfGov = preload("res://platform/render/mobile_perf_governor.gd")
const PlatCosmetics = preload("res://platform/cosmetics/cosmetic_catalog.gd")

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


func _scan_gd_files(dir_path: String, out: Array[String]) -> void:
	var d := DirAccess.open(dir_path)
	if d == null:
		return
	d.list_dir_begin()
	var name := d.get_next()
	while not name.is_empty():
		if not name.begins_with("."):
			var full := dir_path.path_join(name)
			if d.current_is_dir():
				_scan_gd_files(full, out)
			elif name.ends_with(".gd"):
				out.append(full)
		name = d.get_next()
	d.list_dir_end()


func _run() -> void:
	# 1. Static Zero-Upward-Dependency Check on platform/ AND cs_defusal/ open-world isolation check
	var plat_files: Array[String] = []
	_scan_gd_files("res://platform", plat_files)
	_check(plat_files.size() >= 16, "platform/ contains at least 16 Layer 2 scripts (%d)" % plat_files.size())
	var bad_imports: Array[String] = []
	for p in plat_files:
		var txt := FileAccess.get_file_as_string(p)
		for line in txt.split("\n"):
			var trimmed := line.strip_edges()
			if trimmed.begins_with("#"):
				continue
			if trimmed.contains("preload(\"res://games/") or trimmed.contains("load(\"res://games/"):
				bad_imports.append("%s -> %s" % [p, trimmed])
			if trimmed.contains("preload(\"res://") and trimmed.contains(".gd\"") and not trimmed.contains("res://core/") and not trimmed.contains("res://platform/") and not trimmed.contains("res://shaders/"):
				bad_imports.append("%s -> %s" % [p, trimmed])
	_check(bad_imports.is_empty(), "platform/ has ZERO upward imports of games/* or root *.gd (%s)" % str(bad_imports))
	var cs_files: Array[String] = []
	_scan_gd_files("res://games/cs_defusal", cs_files)
	var cs_bad: Array[String] = []
	for p_cs in cs_files:
		var txt_cs := FileAccess.get_file_as_string(p_cs)
		for line_cs in txt_cs.split("\n"):
			var tr_cs := line_cs.strip_edges()
			if tr_cs.begins_with("#"):
				continue
			if tr_cs.contains("res://island.gd") or tr_cs.contains("res://encounters.gd") or tr_cs.contains("res://games/skywake/") or tr_cs.contains("res://games/battle_royale/"):
				cs_bad.append("%s -> %s" % [p_cs, tr_cs])
	_check(cs_bad.is_empty(), "games/cs_defusal/ has ZERO imports of open_world or battle_royale (%s)" % str(cs_bad))

	# 2. PlatformSfxSynthesizer lazy bank isolation
	_check(PlatSfx.bank_for_clip("cs_ak") == "cs", "cs_ak maps to cs bank")
	_check(PlatSfx.bank_for_clip("br_shield_crack") == "br", "br_shield_crack maps to br bank")
	_check(PlatSfx.bank_for_clip("step") == "", "core open-world clip maps to empty bank")
	var cs_bank := PlatSfx.build_bank("cs")
	var br_bank := PlatSfx.build_bank("br")
	_check(cs_bank.size() == PlatSfx.CS_CLIPS.size() and cs_bank.size() == 27, "CS SFX bank synthesizes all 27 clips")
	_check(br_bank.size() == PlatSfx.BR_CLIPS.size() and br_bank.size() == 2, "BR SFX bank synthesizes all 2 clips")
	var ak_wav: AudioStreamWAV = cs_bank["cs_ak"]
	_check(ak_wav != null and ak_wav.mix_rate == 44100 and ak_wav.data.size() > 10000, "Synthesized CS AK clip has valid 44.1kHz PCM data")
	var bank_dict := {}
	var added1 := PlatSfx.populate_bank(bank_dict, "br")
	var added2 := PlatSfx.populate_bank(bank_dict, "br")
	_check(added1 == 2 and added2 == 0, "populate_bank is idempotent (added1=%d added2=%d)" % [added1, added2])

	# 3. PlatformModeRegistry unit contract (isolated from game scene)
	var reg := PlatModeRegistry.new()
	var state := {"cur": "open_world", "modal": false, "left": []}
	var close_mock := func() -> bool:
		if bool(state.modal):
			state.modal = false
			return true
		return false
	reg.register(PlatGameMode.new("cs_defusal", "CS", "cs").bind_callbacks({
		"is_active": func() -> bool: return state.cur == "cs_defusal",
		"enter": func(_o: Dictionary) -> void: state.cur = "cs_defusal",
		"leave": func() -> void: state.left.append("cs_defusal"); state.cur = "open_world",
		"has_modal": func() -> bool: return bool(state.modal),
		"close_modal": close_mock,
		"wants_cursor": func() -> bool: return bool(state.modal),
	}))
	reg.register(PlatGameMode.new("battle_royale", "BR", "br").bind_callbacks({
		"is_active": func() -> bool: return state.cur == "battle_royale",
		"enter": func(_o: Dictionary) -> void: state.cur = "battle_royale",
		"leave": func() -> void: state.left.append("battle_royale"); state.cur = "open_world",
	}))
	reg.register(PlatGameMode.new("open_world", "World", "").bind_callbacks({
		"is_active": func() -> bool: return state.cur == "open_world",
		"enter": func(_o: Dictionary) -> void: state.cur = "open_world",
		"leave": func() -> void: pass,
	}))
	_check(reg.active_mode_id() == "open_world", "Registry reports open_world initially")
	_check(reg.switch_to("cs_defusal") and reg.active_mode_id() == "cs_defusal", "Registry switches to cs_defusal")
	state.modal = true
	_check(reg.has_open_modal() and reg.wants_visible_cursor(), "Registry forwards active modal & cursor query")
	_check(reg.close_active_modal() and not reg.has_open_modal(), "Registry closes active game modal uniformly")
	_check(reg.switch_to("battle_royale") and reg.active_mode_id() == "battle_royale" and state.left.has("cs_defusal"), "Switching games cleanly leaves previous game first")
	_check(reg.leave_active() and reg.active_mode_id() == "open_world", "leave_active returns cleanly to open_world")
	_check(not reg.switch_to("nonexistent_game"), "Unknown game id returns false cleanly")

	# 4. PlatformTouchLayoutEditor claw presets, JSON round-trip & 4-aspect-ratio non-overlap check
	var ed := PlatEditor.new()
	ed.custom_offsets["fire"] = Vector2(-0.08, -0.05)
	ed.custom_offsets["joy"] = Vector2(0.03, -0.02)
	var raw_json := ed.serialize_offsets()
	_check(not raw_json.is_empty(), "Layout editor serializes non-empty JSON")
	var ed2 := PlatEditor.new()
	ed2.deserialize_offsets(raw_json)
	_check(ed2.custom_offsets.has("fire") and ed2.custom_offsets.has("joy"), "Layout editor deserializes offsets cleanly")
	_check(ed2.joy_offset(Vector2(1000.0, 500.0)).is_equal_approx(Vector2(30.0, -10.0)), "joy_offset scales normalized delta by viewport")

	var radar_box := Rect2(0.0, 0.0, 224.0, 243.0)
	var viewports := [Vector2(1280.0, 720.0), Vector2(1440.0, 810.0), Vector2(1600.0, 720.0), Vector2(1024.0, 768.0)]
	var overlap_errors: Array[String] = []
	for vp: Vector2 in viewports:
		var s := clampf(minf(vp.y / 720.0, vp.x / 1280.0), 0.72, 1.45)
		var mx := roundf(22.0 * s)
		var my := roundf(18.0 * s)
		for sc_mul in [1.00, 1.14]:
			var bs := s * float(sc_mul)
			for preset in [1, 2]:
				ed.reset_defaults()
				ed.layout_preset = preset
				var btns: Array[Dictionary] = [
					{"id": "fire_l", "kind": "circle", "center": Vector2(mx + 64.0 * s, vp.y - my - 304.0 * s), "radius": 34.0 * bs, "sub": "", "rect": Rect2()},
					{"id": "alt", "kind": "circle", "center": Vector2(vp.x - mx - 44.0 * s, vp.y - my - 280.0 * s), "radius": 35.0 * bs, "sub": "", "rect": Rect2()},
					{"id": "jump", "kind": "circle", "center": Vector2(vp.x - mx - 42.0 * s, vp.y - my - 186.0 * s), "radius": 33.0 * bs, "sub": "", "rect": Rect2()},
				]
				ed.apply_overrides(btns, vp, s, bs, mx, my, true, false)
				var r_fl: Rect2 = btns[0].rect
				if r_fl.intersects(radar_box):
					overlap_errors.append("fire_l overlaps CS radar at vp=%s scale=%.2f preset=%d rect=%s" % [str(vp), sc_mul, preset, str(r_fl)])
				if preset == 2:
					var r_alt: Rect2 = btns[1].rect
					var r_jmp: Rect2 = btns[2].rect
					if r_alt.intersects(r_jmp):
						overlap_errors.append("alt/jump overlap at vp=%s scale=%.2f" % [str(vp), sc_mul])
					if not Rect2(Vector2.ZERO, vp).encloses(r_alt) or not Rect2(Vector2.ZERO, vp).encloses(r_jmp):
						overlap_errors.append("4-finger claw exits viewport at vp=%s scale=%.2f" % [str(vp), sc_mul])
	_check(overlap_errors.is_empty(), "CS 3/4-finger claw geometry has ZERO overlap with top-left radar across 4 aspect ratios & 114%% scale (%s)" % str(overlap_errors))

	# 5. PlatformTouchSettingsDrawer contract
	_check(PlatDrawer.MOBILE_PREF_KEYS.size() == 13, "MOBILE_PREF_KEYS exposes all 13 canonical settings keys")
	var drw := PlatDrawer.new()
	drw.open = true
	drw.rebuild_rects(Vector2(1440.0, 810.0), 1.125)
	_check(drw.rects.size() == 15, "Settings drawer builds all 15 action rects (%d)" % drw.rects.size())
	var drawer_overlap := false
	for i in drw.rects.size():
		for j in range(i + 1, drw.rects.size()):
			if (drw.rects[i].rect as Rect2).intersects(drw.rects[j].rect as Rect2):
				drawer_overlap = true
	_check(not drawer_overlap, "Settings drawer 2-column action rects have ZERO pairwise overlap")

	# 6. PlatformWarmupOverlay multi-frame hold & fade
	var wu := PlatWarmup.new()
	wu.trigger("测试平台层预热...", 0.40)
	_check(wu.is_active(), "Warmup becomes active on trigger")
	wu.tick(0.05)
	_check(is_equal_approx(wu.remaining, 0.40) and wu.frames == 1, "Warmup holds remaining time on frame 1 shader-compile spike")
	for _i in 12:
		wu.tick(0.05)
	_check(not wu.is_active(), "Warmup drains smoothly to inactive after hold frames")

	# 6b. PlatformGameHubTitle 4-Game Launcher Rect Non-Overlap Matrix across 4 aspect ratios
	var hub_overlap := []
	for vp_h: Vector2 in viewports:
		var hub_rects: Array[Rect2] = [
			PlatHubTitle.start_rect(vp_h), PlatHubTitle.duo_rect(vp_h),
			PlatHubTitle.battle_rect(vp_h, 0), PlatHubTitle.battle_rect(vp_h, 1), PlatHubTitle.battle_rect(vp_h, 2),
			PlatHubTitle.bot_rect(vp_h, 0), PlatHubTitle.bot_rect(vp_h, 1),
			PlatHubTitle.royale_rect(vp_h), PlatHubTitle.map_selector_rect(vp_h),
			PlatHubTitle.cs_team_chip_rect(vp_h), PlatHubTitle.cs_diff_chip_rect(vp_h), PlatHubTitle.cs_fmt_chip_rect(vp_h),
			PlatHubTitle.cs_map_chip_rect(vp_h, 0), PlatHubTitle.cs_map_chip_rect(vp_h, 1), PlatHubTitle.cs_map_chip_rect(vp_h, 2), PlatHubTitle.cs_map_chip_rect(vp_h, 3),
			PlatHubTitle.cs_rect(vp_h), PlatHubTitle.online_rect(vp_h), PlatHubTitle.studio_rect(vp_h), PlatHubTitle.runner_rect(vp_h),
			PlatHubTitle.title_settings_rect(vp_h),
		]
		var bounds := Rect2(Vector2.ZERO, vp_h)
		for hi in hub_rects.size():
			if not bounds.encloses(hub_rects[hi]):
				hub_overlap.append("out_of_bounds vp=%s idx=%d rect=%s" % [str(vp_h), hi, str(hub_rects[hi])])
			for hj in range(hi + 1, hub_rects.size()):
				if hub_rects[hi].intersects(hub_rects[hj]):
					hub_overlap.append("overlap vp=%s i=%d j=%d" % [str(vp_h), hi, hj])
	_check(hub_overlap.is_empty(), "4-Game Title Hub has ZERO overlap & stays in-bounds across 4 aspect ratios (%s)" % str(hub_overlap))

	# 6c. Cosmetic weapon-finish paywall bypass fix verification
	var mock_prog := {"unlocked_finishes": []}
	var c0 := PlatCosmetics.next_unlocked_finish(mock_prog, 3, 1)
	_check(c0 == 0, "Cycling finish past #3 wraps to #0 when paid finishes #4..11 are locked (got %d)" % c0)
	mock_prog.unlocked_finishes.append(5)
	_check(PlatCosmetics.next_unlocked_finish(mock_prog, 3, 1) == 5, "Unlocked paid finish #5 is included when cycling forward")
	_check(PlatCosmetics.next_unlocked_finish(mock_prog, 0, -1) == 5, "Unlocked paid finish #5 is included when cycling backward")

	# 7. Real Game integration: PlatformModeRegistry + Sound banks + PlatformAppLifecycle
	var g := GameScene.instantiate()
	g.headless_test = true
	root.add_child(g)
	await process_frame
	await process_frame
	var ov := TouchOverlays.new()

	var live_reg: PlatModeRegistry = g.mode_registry()
	var ids: Array[String] = live_reg.list_ids()
	_check(ids == ["cs_defusal", "battle_royale", "arena_coop", "open_world"], "Game registers all 4 isolated games on PlatformModeRegistry (%s)" % str(ids))
	g.start()
	await process_frame
	_check(live_reg.active_mode_id() == "open_world", "After g.start(), PlatformModeRegistry reports open_world")
	_check(g.sound.has_bank("cs") and g.sound.has_bank("br"), "Desktop/headless boot ensures CS & BR banks are ready")
	_check(g.sound.has_clip("cs_ak") and g.sound.has_clip("br_shield_crack"), "Sound.has_clip reports procedural tactical clips cleanly")

	# Switch open_world -> cs_defusal -> modal close -> battle_royale -> leave back to open_world
	_check(live_reg.switch_to("cs_defusal", {"seed": 42}), "PlatformModeRegistry launches cs_defusal")
	await process_frame
	_check(live_reg.active_mode_id() == "cs_defusal" and g.cs_mode.active, "cs_defusal is active via PlatformModeRegistry")
	g.cs_mode._set_buy_menu(true)
	_check(live_reg.has_open_modal() and ov.is_modal_close_needed(g), "PlatformModeRegistry & MobileTouchOverlays detect CS buy modal")
	ov.close_active_modal(g)
	_check(not g.cs_mode.buy_menu_open and not live_reg.has_open_modal(), "Universal modal close closes CS buy menu cleanly via PlatformModeRegistry")

	_check(live_reg.switch_to("battle_royale", {"seed": 42}), "PlatformModeRegistry switches cs_defusal -> battle_royale")
	await process_frame
	_check(live_reg.active_mode_id() == "battle_royale" and g.royale.active and not g.cs_mode.active, "cs_defusal cleanly exited when switching to battle_royale")
	_check(live_reg.leave_active(), "PlatformModeRegistry leaves battle_royale cleanly")
	await process_frame
	_check(not g.royale.active and live_reg.active_mode_id() == "open_world", "After leaving battle_royale, registry returns cleanly to open_world")

	# Test PlatformAppLifecycle Android PAUSED / RESUMED audio suspend & restore
	g.headless_test = false
	var bus_idx := AudioServer.get_bus_index("Master")
	var orig_mute := AudioServer.is_bus_mute(bus_idx) if bus_idx >= 0 else false
	g.lifecycle.handle_notification(g, Node.NOTIFICATION_APPLICATION_PAUSED)
	_check(g.mode == g.Mode.PAUSE, "NOTIFICATION_APPLICATION_PAUSED pauses active PLAY session")
	if bus_idx >= 0:
		_check(AudioServer.is_bus_mute(bus_idx), "NOTIFICATION_APPLICATION_PAUSED mutes Master audio bus")
	g.lifecycle.handle_notification(g, Node.NOTIFICATION_APPLICATION_RESUMED)
	if bus_idx >= 0:
		_check(AudioServer.is_bus_mute(bus_idx) == orig_mute, "NOTIFICATION_APPLICATION_RESUMED restores prior Master audio bus mute state")
	g.headless_test = true

	# 8. Real-Device Adaptive Mobile Dynamic Resolution Governor (PlatformMobilePerfGovernor)
	var gov := PlatPerfGov.new()
	gov.reset(true)
	var init_sc := gov.current_scale()
	_check(is_equal_approx(init_sc, 0.82), "Mobile Perf Governor starts mobile auto-scale at crisp 0.82x (got %.2f)" % init_sc)
	var vp_g := root
	gov.tick(0.016, vp_g, true, 60) # initial apply
	# Simulate 2 consecutive 1.6s low-FPS windows (25 FPS -> dt=0.04s)
	for _w in 2:
		for _f in 42:
			gov.tick(0.04, vp_g, true, 60)
	_check(gov.current_scale() < init_sc, "Mobile Perf Governor steps down render scale under sustained low FPS (%.2f -> %.2f)" % [init_sc, gov.current_scale()])
	var down_sc := gov.current_scale()
	# Simulate 3 full consecutive 1.6s high-FPS windows after draining partial window (60 FPS -> dt=0.0167s)
	for _w2 in 4:
		for _f2 in 100:
			gov.tick(0.0167, vp_g, true, 60)
	_check(gov.current_scale() > down_sc, "Mobile Perf Governor smoothly recovers render scale when FPS headroom returns (%.2f -> %.2f)" % [down_sc, gov.current_scale()])
	vp_g.scaling_3d_scale = 1.0

	g.queue_free()
	await process_frame
	await process_frame

	print("PLATFORM_LAYER: %d passed, %d failed" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)
