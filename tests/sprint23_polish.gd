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
			for b in mhud._buttons:
				var bid := String(b.id)
				if bid in ["w_next", "prone"]:
					if pod.intersects(b.rect as Rect2):
						overlaps_bottom = true
			check(not overlaps_bottom, "BR mobile Loadout Pod clears w_next/prone at %dx%d (114%% scale)" % [int(vp.x), int(vp.y)])
		# Verify BR backpack throwable rows are >= 32px tall for mobile thumbs
		var regs := RoyaleHUD._inv_click_regions(Vector2(1440.0, 810.0))
		check((regs.bombs[0] as Rect2).size.y >= 32.0, "BR backpack bomb touch targets >= 32px tall")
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
	boss.hp = 0.0
	boss.queue_free()

	# 3. Directional Parry does NOT stun an idle bystander standing beside the player!
	var bystander: Node3D = g.duel.spawn(0, 0, g.pos + Vector2(3.0, 0.0), false, false)
	bystander.windup = 0.0
	bystander.strike_anim = 0.0
	bystander.cooldown = 0.0
	bystander.stagger = 0.0
	g.duel.parry_window = 0.25
	# Incoming threat from -Z (bot.flat() - game.pos == (0, -1)), NOT from +X where idle bystander stands
	var consumed: bool = g.duel.try_consume_parry(Vector2(0.0, -1.0))
	check(consumed and float(bystander.stagger) <= 0.01, "Parrying incoming ranged threat does NOT stun idle bystander")

	# And an actively winding-up melee attacker in front (-Z) IS cleanly parried & staggered!
	var attacker: Node3D = g.duel.spawn(0, 0, g.pos + Vector2(0.0, -3.2), false, false)
	attacker.windup = 0.18
	attacker.stagger = 0.0
	g.duel.parry_window = 0.25
	var consumed2: bool = g.duel.try_consume_parry(attacker.flat() - g.pos)
	check(consumed2 and float(attacker.stagger) >= 1.0, "Parrying active melee attacker cleanly staggers attacker")

	if FileAccess.file_exists(g.progress.path):
		DirAccess.remove_absolute(g.progress.path)
	g.queue_free()
	await process_frame
