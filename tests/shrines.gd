extends SceneTree
## Direct Verification Suite for shrines.gd (3-Stage Ancient Shrine Trial + 8 Wind-Spirit Micro-Puzzles)

const Scene = preload("res://main.tscn")
const ShrinesScript = preload("res://shrines.gd")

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
	_check(ShrinesScript != null, "Preload res://shrines.gd cleanly")

	var g := Scene.instantiate()
	g.headless_test = true
	g.progress.path = "user://shrines-test-%d.cfg" % OS.get_process_id()
	root.add_child(g)
	current_scene = g
	await _step(6)

	g.start()
	await _step(4)
	var sh: Node = g.shrines
	_check(sh != null and sh is Node3D, "Game initialized shrines node")
	_check(not sh.shrine.is_empty(), "Ancient 3-stage shrine built on Pacific archipelago")
	_check(sh.spirits.size() == 8, "Built all 8 wind-spirit micro-puzzles (got %d)" % sh.spirits.size())

	# 1. Floor height & solid pillar / plinth collision invariants
	var c: Vector3 = sh.shrine.center
	var deck_h: float = sh.floor_height(Vector2(c.x, c.z), c.y + 1.0)
	_check(absf(deck_h - (c.y + 0.21)) < 0.05, "Shrine courtyard floor_height matches deck (%.2f)" % deck_h)
	var stair_h: float = sh.floor_height(Vector2(c.x, c.z + 9.0), c.y + 1.0)
	_check(stair_h > c.y - 2.0 and stair_h < c.y + 0.2, "Shrine front stair ramp floor_height valid (%.2f)" % stair_h)
	var far_h: float = sh.floor_height(Vector2(c.x + 80.0, c.z + 80.0), c.y + 1.0)
	_check(far_h == -INF, "Outside shrine returns -INF floor_height")

	var pil_test := Vector2(c.x - 4.4, c.z + 6.2)
	var slid: Vector2 = sh.slide_body(pil_test + Vector2(0.1, 0.0), c.y + 1.0, 0.45)
	_check(slid.distance_to(pil_test) >= 1.35, "Shrine archway column pushes body clear (d=%.2f)" % slid.distance_to(pil_test))

	# 2. Ensure shrine cube exists in chemistry.objects
	var cube_idx: int = sh.ensure_cube()
	_check(cube_idx >= 0 and cube_idx < g.chemistry.objects.size(), "ensure_cube spawns/validates metal_crate (%d)" % cube_idx)

	# 3. Sealed interact hint & blocked try_interact before solving
	var altar_p: Vector3 = sh.shrine.altar_pos
	var sealed_hint: String = sh.interact_hint(altar_p)
	_check("封印" in sealed_hint, "Altar hint shows sealed state before solving")
	_check(not sh.try_interact(altar_p), "try_interact blocked while shrine is sealed")

	# 4. Stage 1: place cube onto gravity pressure plate & tick
	var pp: Vector3 = sh.shrine.plate_pos
	g.chemistry.objects[cube_idx].pos = pp
	sh.tick(0.016, pp + Vector3.UP * 1.4)
	_check(bool(sh.shrine.stage1), "Stage 1 gravity plate solved by metal cube")
	_check(not bool(sh.shrine.unlocked), "Barrier stays locked until Stage 2 is also solved")

	# 5. Stage 2: ignite elevated brazier via fire ray -> unlocks barrier!
	var bp: Vector3 = sh.shrine.braz_pos
	var ray_o := bp + Vector3(0.0, 0.0, 6.0)
	var ray_hit: Dictionary = sh.hit_ray(ray_o, Vector3(0.0, 0.0, -1.0), 12.0, true)
	_check(bool(ray_hit.get("hit", false)), "Fire hit_ray ignites Stage 2 elevated brazier")
	_check(bool(sh.shrine.stage2), "Stage 2 elevated brazier marked solved")
	_check(bool(sh.shrine.unlocked), "Stage 1 + Stage 2 unlocks inner sanctum barrier")
	_check(not (sh.shrine.barrier as Node3D).visible, "Energy barrier hidden on unlock")

	# 6. Stage 3: claim blessing orb (+300 credits, +15 max HP, persisted!)
	var open_hint: String = sh.interact_hint(altar_p)
	_check("领取" in open_hint, "Altar hint invites claiming blessing orb after unlock")
	var credits_before: int = g.progress.credits
	var hp_before: float = g.max_hp()
	_check(sh.try_interact(altar_p), "try_interact claims Ancient Shrine Blessing Orb")
	_check(bool(sh.shrine.claimed), "Shrine marked claimed")
	_check(g.progress.credits >= credits_before + 300, "Shrine reward grants >=300 credits")
	_check(g.max_hp() >= hp_before + 14.9, "Shrine reward permanently raises max HP by +15")
	_check(0 in g.progress.shrines_cleared, "Shrine clear persisted in progress.shrines_cleared")

	# 7. Korok-Style Wind-Spirit Micro-Puzzles (1 pinwheel + 1 timed ring)
	var pw_sp := {}
	var rg_sp := {}
	for sp in sh.spirits:
		if String(sp.kind) == "pinwheel" and pw_sp.is_empty():
			pw_sp = sp
		elif String(sp.kind) == "ring" and rg_sp.is_empty():
			rg_sp = sp
	_check(not pw_sp.is_empty() and not rg_sp.is_empty(), "Found both pinwheel and timed-ring spirit puzzles")

	if not pw_sp.is_empty():
		var pwp: Vector3 = pw_sp.pos
		sh.tick(0.016, pwp + Vector3(0.0, 1.5, 4.0))
		_check(bool(pw_sp.active), "Pinwheel spirit activates when player approaches within 14m")
		for t in pw_sp.targets:
			var tp: Vector3 = t.pos
			var thit: Dictionary = sh.hit_ray(tp + Vector3(0.0, 0.0, 5.0), Vector3(0.0, 0.0, -1.0), 10.0, false)
			_check(bool(thit.get("hit", false)), "Pinwheel target shot cleanly via hit_ray")
		_check(bool(pw_sp.solved), "Pinwheel spirit solved after popping all 3 balloon targets")

	if not rg_sp.is_empty():
		var rgp: Vector3 = rg_sp.pos
		sh.tick(0.016, rgp + Vector3(0.0, 1.2, 1.0))
		_check(bool(rg_sp.active), "Timed-ring spirit activates when stepping onto pinwheel pad")
		sh.tick(0.016, rg_sp.ring_pos as Vector3)
		_check(bool(rg_sp.solved), "Timed-ring spirit solved upon dashing through golden ring")

	_check(sh.spirits_found == 2, "spirits_found tracks 2/8 cleared (got %d)" % sh.spirits_found)

	# 8. Rebuild + progress hydration preserves cleared shrine & spirits
	sh.rebuild()
	await _step(2)
	_check(bool(sh.shrine.claimed) and bool(sh.shrine.unlocked), "Shrine hydration restores claimed state after rebuild")
	_check(sh.spirits_found == 2, "Spirit hydration restores 2/8 solved count after rebuild")

	var save_path: String = g.progress.path
	g.queue_free()
	await _step(2)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(save_path))
	print("SHRINES_TESTS_DONE passed=%d failed=%d" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)
