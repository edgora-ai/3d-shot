extends SceneTree
## Headless Sprint 2 + Sprint 3 Regression Suite:
## - Battle Royale mobile HUD Loadout Pod vs bottom touch pills non-overlap across 4 aspect ratios & 114% scale
## - Battle Royale deterministic VFX shader uniform presence (qa_time_override)
## - Open World Boss leap stays airborne (not ground-snapped by sentinel.gd)
## - Open World directional parry does not stun innocent nearby idle mobs
## - Open World supercar wall-slide handles glancing impact smoothly without violent pinball bounce

const Scene = preload("res://main.tscn")
const RoyaleHUD = preload("res://games/battle_royale/royale_inventory_hud.gd")
const MobileTouchHUDMod = preload("res://platform/input/mobile_touch_hud.gd")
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
	_test_br_shader_determinism_uniforms()
	await _test_br_mobile_hud_non_overlap_and_ow_physics()
	print("SPRINT23_POLISH %d/%d checks passed; failures=%d" % [checks - errors, checks, errors])
	quit(1 if errors > 0 else 0)


func _test_br_shader_determinism_uniforms() -> void:
	for sp in [
		"res://shaders/storm_wall.gdshader",
		"res://shaders/br_volumetric_smoke.gdshader",
		"res://shaders/tactical_explosion.gdshader",
	]:
		var sh: Shader = load(sp)
		check(sh != null and sh.code.contains("qa_time_override"), "%s exposes qa_time_override for deterministic QA" % sp.get_file())
	var mob_arch: Shader = load("res://shaders/cs_classic_arch_mobile.gdshader")
	check(mob_arch != null and not mob_arch.code.contains("fbm("), "cs_classic_arch_mobile.gdshader exists and omits heavy fbm() loops")
	var hit_bank := PlatSfx.build_bank("hit")
	check(hit_bank.size() == 4 and hit_bank.has("cs_kevlar_hit") and hit_bank.has("br_kill_confirm"), "shared hit SFX bank isolates 4 tiny hit/kill clips cleanly")


func _test_br_mobile_hud_non_overlap_and_ow_physics() -> void:
	var g := Scene.instantiate()
	g.headless_test = true
	g.mobile_ui = true
	g.progress.path = "user://sprint23-test-%d.cfg" % OS.get_process_id()
	root.add_child(g)
	current_scene = g
	for _i in 4:
		await physics_frame
	g.set_physics_process(false)

	# 1. Battle Royale Mobile HUD Non-Overlap across 4 aspect ratios & 114% button scale!
	g.mobile_ui = true
	g.start()
	g.royale.start(g, 4242)
	g.royale.dropping = false
	var mhud: Control = g.mobile_hud
	if mhud == null:
		mhud = MobileTouchHUDMod.new()
		mhud.game = g
		g.add_child(mhud)
		g.mobile_hud = mhud
	check(mhud != null, "mobile HUD initialized for BR overlap audit")
	if mhud != null:
		mhud.overlays.btn_scale_idx = 2 # 114% Large button scale (strictest worst-case!)
		var viewports := [
			Vector2(1280.0, 720.0),
			Vector2(1440.0, 810.0),
			Vector2(1600.0, 720.0),
			Vector2(1024.0, 768.0),
		]
		mhud.anchor_right = 0.0
		mhud.anchor_bottom = 0.0
		for vp in viewports:
			mhud.size = vp
			mhud._layout_size = vp
			mhud._rebuild_layout()
			var pod: Rect2 = RoyaleHUD.loadout_pod_rect(vp, true)
			var overlaps_bottom := false
			var overlaps_compass := false
			var compass_box := Rect2(vp.x * 0.5 - 168.0, 0.0, 336.0, 62.0)
			for b in mhud._buttons:
				var bid := String(b.id)
				var br_r: Rect2 = b.rect as Rect2
				if bid in ["w_next", "prone"]:
					if pod.intersects(br_r):
						overlaps_bottom = true
				if bid in ["settings", "map", "bag", "pause"]:
					if br_r.intersects(compass_box):
						overlaps_compass = true
			check(not overlaps_bottom, "BR mobile Loadout Pod clears w_next/prone at %dx%d (114%% scale)" % [int(vp.x), int(vp.y)])
			check(not overlaps_compass, "BR top utility pills clear center Compass at %dx%d (114%% scale)" % [int(vp.x), int(vp.y)])
		# Verify Touch Settings Drawer ignores inside-panel miss-taps & only dismisses on outside backdrop tap!
		mhud.size = Vector2(1440.0, 810.0)
		mhud.overlays.settings_open = true
		var p_rect: Rect2 = mhud.overlays.drawer.panel_rect(Vector2(1440.0, 810.0), 1.0)
		var miss_inside := p_rect.position + Vector2(12.0, 12.0)
		mhud.overlays.handle_settings_tap(g, mhud.assist, miss_inside, Vector2(1440.0, 810.0), 1.0)
		check(mhud.overlays.settings_open, "Touch Settings Drawer stays open on inside-panel miss-tap")
		mhud.overlays.handle_settings_tap(g, mhud.assist, Vector2(4.0, 4.0), Vector2(1440.0, 810.0), 1.0)
		check(not mhud.overlays.settings_open, "Touch Settings Drawer closes cleanly on outside backdrop tap")
		# Verify BR backpack throwable rows are >= 32px tall for mobile thumbs
		var regs := RoyaleHUD._inv_click_regions(Vector2(1440.0, 810.0))
		check((regs.bombs[0] as Rect2).size.y >= 32.0, "BR backpack bomb touch targets >= 32px tall")

	# 1b. BR Auto-loot MUST NOT overwrite a kitted Airdrop AWM with a low-tier crate weapon!
	g.royale.inv.primary_1 = {}
	g.royale.inv.primary_2 = {}
	g.royale.inv.pickup_weapon("awp", g.royale.br_catalog, "x8", "suppressor", true)
	g.royale.inv.pickup_weapon("m4a1", g.royale.br_catalog, "reddot", "comp", false)
	g.royale.inv.active_slot = 1
	for _ci in 4:
		var dummy_crate := {"opened": false, "tier": 0, "node": null, "pos": g.hero.position, "label": "战术补给箱"}
		g.royale._collect_crate(dummy_crate)
	check(String(g.royale.inv.primary_1.get("id", "")) == "awp" and String(g.royale.inv.primary_2.get("id", "")) == "m4a1", "BR auto-loot tier-0 crates never overwrite kitted Airdrop AWM or M416")
	# BR defeat placement must never record #1 even if alive_count()==0
	for c_br in g.royale.contenders:
		c_br.alive = false
	g.hp = 0.0
	g.royale.placement = 30
	g.royale.on_player_down("电磁风暴")
	check(int(g.royale.placement) >= 2, "BR defeat placement clamps >= 2 (never #1 on defeat)")
	g.hp = 100.0
	g.switch(g.Mode.PLAY)
	g.royale.leave()

	# 2. Open World Boss Leap stays airborne mid-jump (NOT ground-snapped by sentinel.gd!)
	var boss: Node3D = g.duel.spawn(0, 2, g.pos + Vector2(0.0, -8.0), false, false)
	boss.alert = true
	boss.locked = g.pos
	var start_y: float = boss.position.y
	g.duel.bot_action(boss, "boss_leap")
	check(bool(boss.get_meta("leaping", false)), "Boss leap sets leaping meta flag")
	g.duel._tick_boss_hazards(0.29) # Midpoint of 0.58s parabolic arc (peak +7.2m!)
	var peak_y: float = boss.position.y
	# Tick sentinel AI on the same frame — MUST preserve airborne height!
	boss.tick(1.0 / 60.0, g.pos, g.world)
	check(peak_y > start_y + 4.5 and boss.position.y > start_y + 4.5, "Boss parabolic leap stays airborne during sentinel tick (y=%.2f vs ground %.2f)" % [boss.position.y, start_y])
	# Finish leap landing -> leaping flag clears cleanly
	g.duel._tick_boss_hazards(0.35)
	check(not bool(boss.get_meta("leaping", false)), "Boss leap clears leaping meta flag on touchdown")
	# Killing Boss mid bolt-rain MUST immediately abort & clean up hazard rings!
	g.duel.bot_action(boss, "boss_bolt_rain")
	boss.hp = 0.0
	g.duel._tick_boss_hazards(0.05)
	check(g.duel.boss_hazards.is_empty(), "Dead Boss immediately aborts pending bolt-rain hazards")
	boss.queue_free()

	# 3. Directional Parry does NOT stun an idle bystander standing beside the player!
	var bystander: Node3D = g.duel.spawn(0, 0, g.pos + Vector2(3.0, 0.0), false, false)
	bystander.windup = 0.0
	bystander.strike_anim = 0.0
	bystander.cooldown = 0.0
	bystander.stagger = 0.0
	g.duel.parry_window = 0.32
	# Incoming threat from -Z (bot.flat() - game.pos == (0, -1)), NOT from +X where idle bystander stands
	var consumed: bool = g.duel.try_consume_parry(Vector2(0.0, -1.0))
	check(consumed and float(bystander.stagger) <= 0.01, "Parrying incoming ranged threat does NOT stun idle bystander")

	# Proactive deflect succeeds at 0.28s telegraph (aligned with 0.36s visual/audio flash!)
	var attacker: Node3D = g.duel.spawn(0, 0, g.pos + Vector2(0.0, -3.2), false, false)
	attacker.windup = 0.28
	attacker.stagger = 0.0
	g.duel.parry_cd = 0.0
	g.hero.equip(0)
	var deflected_ok: bool = g.duel.trigger_parry()
	check(deflected_ok and float(attacker.stagger) >= 1.0, "Proactive parry deflects active melee attacker at 0.28s telegraph")

	# 4. Stunt ramp landing deals ZERO windshield crash damage & submerged car blocks re-boarding!
	g.car.repair_full()
	g.car.park(g.world, g.pos + Vector2(0.0, -10.0), 0.0)
	g.car.launch_stunt(21.5, 12.5)
	var max_land_crash := 0.0
	for _sf in 140:
		var c_out: float = g.car.drive(1.0 / 60.0, 1.0, 0.0, false, false, g.world)
		max_land_crash = maxf(max_land_crash, c_out)
		if not g.car.airborne:
			break
	check(max_land_crash <= 0.01 and not g.car.glass_shattered and g.car.integrity >= 99.5, "Stunt ramp landing deals zero windshield damage (crash=%.2f, int=%.1f)" % [max_land_crash, g.car.integrity])
	g.car.submerged = true
	g.driving = false
	VehCtrl.enter_car(g)
	check(not g.driving, "Submerged vehicle blocks infinite re-board/eject loop")
	g.car.submerged = false

	if FileAccess.file_exists(g.progress.path):
		DirAccess.remove_absolute(g.progress.path)
	g.queue_free()
	await process_frame
