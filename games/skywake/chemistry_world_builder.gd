extends RefCounted
## Layer 3 Skywake Chemistry Sandbox World Builder (Tactical Props, Camp Chests & Environmental Puzzles).
## Extracted from chemistry.gd to enforce the <= 1,200 LOC module ceiling with zero API change.


static func rebuild(ch) -> void:
	for obj in ch.objects:
		if is_instance_valid(obj.get("node")):
			(obj.node as Node3D).queue_free()
	ch.objects.clear()
	for f in ch.fires:
		if is_instance_valid(f.get("node")):
			(f.node as Node3D).queue_free()
	ch.fires.clear()
	for pk in ch.pickups:
		if is_instance_valid(pk.get("node")):
			(pk.node as Node3D).queue_free()
	ch.pickups.clear()
	for gr in ch.active_grenades:
		if is_instance_valid(gr.get("node")):
			(gr.node as Node3D).queue_free()
	ch.active_grenades.clear()
	for cc in ch.camp_chests:
		if is_instance_valid(cc.get("node")):
			(cc.node as Node3D).queue_free()
	ch.camp_chests.clear()
	for fl in ch._fire_lights:
		fl.visible = false
		fl.light_energy = 0.0
	if is_instance_valid(ch.circuit_puzzle.get("root")):
		(ch.circuit_puzzle.root as Node3D).queue_free()
	if is_instance_valid(ch.brazier_puzzle.get("root")):
		(ch.brazier_puzzle.root as Node3D).queue_free()
	if is_instance_valid(ch._grab_ring):
		ch._grab_ring.queue_free()
	if is_instance_valid(ch._grab_ring_2):
		ch._grab_ring_2.queue_free()
	if is_instance_valid(ch._stasis_ring):
		ch._stasis_ring.queue_free()
	if is_instance_valid(ch._stasis_arrow_shaft):
		ch._stasis_arrow_shaft.queue_free()
	if is_instance_valid(ch._stasis_arrow_head):
		ch._stasis_arrow_head.queue_free()
	ch.grabbed_idx = -1
	ch.stasis_idx = -1
	ch.stasis_t = 0.0
	ch.stasis_hits = 0
	ch.circuit_puzzle = {}
	ch.brazier_puzzle = {}
	ch.world = ch.game.world
	if not ch.world:
		return
	var art = ch.art
	ch._grab_ring = art.piece(ch, "ring", Vector3.ZERO, Vector3(1.55, 0.12, 1.55), "5ef8ff", 3.6)
	ch._grab_ring_2 = art.piece(ch, "ring", Vector3.ZERO, Vector3(1.32, 0.10, 1.32), "ffe278", 3.2)
	ch._stasis_ring = art.piece(ch, "ring", Vector3.ZERO, Vector3(2.2, 0.16, 2.2), "ffe048", 4.4)
	ch._stasis_arrow_shaft = art.piece(ch, "box", Vector3.ZERO, Vector3(0.24, 0.24, 1.0), "ffe048", 4.0)
	ch._stasis_arrow_head = art.piece(ch, "cone", Vector3.ZERO, Vector3(0.62, 0.72, 0.62), "ffe048", 4.4)
	for gr in [ch._grab_ring, ch._grab_ring_2, ch._stasis_ring, ch._stasis_arrow_shaft, ch._stasis_arrow_head]:
		gr.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		gr.visible = false
	spawn_tactical_sandbox_props(ch)
	build_circuit_puzzle(ch)
	build_brazier_puzzle(ch)
	build_camp_chests(ch)
	if ch.game and ch.game.get("shrines") != null and ch.game.shrines.has_method("ensure_cube"):
		ch.game.shrines.ensure_cube()


static func attach_glb_prop(parent: Node3D, scene: PackedScene, vis_end := 280.0, scale_v := Vector3.ONE) -> Node3D:
	var inst := scene.instantiate() as Node3D
	inst.scale = scale_v
	for mi_n in inst.find_children("*", "MeshInstance3D", true, false):
		var mi := mi_n as MeshInstance3D
		if mi:
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mi.visibility_range_end = vis_end
	parent.add_child(inst)
	return inst


static func spawn_obj(ch, kind: String, xz: Vector2) -> int:
	var world = ch.world
	var art = ch.art
	var gy: float = world.height(xz)
	if gy < world.SEA + 0.4:
		return -1
	var pos3 := Vector3(xz.x, gy, xz.y)
	var root: Node3D = art.node(ch, pos3)
	var rad := 0.55
	var flam := false
	var cond := false
	var expl := false
	if kind == "explosive":
		attach_glb_prop(root, ch.BARREL_SCENE, 155.0, Vector3.ONE * 1.06)
		rad = 0.62; flam = true; cond = true; expl = true
	elif kind == "metal_crate":
		attach_glb_prop(root, ch.CUBE_SCENE, 165.0, Vector3.ONE * 1.04)
		rad = 0.78; cond = true
	elif kind == "wood_crate":
		attach_glb_prop(root, ch.WOOD_CRATE_SCENE, 135.0, Vector3.ONE)
		rad = 0.68; flam = true
	elif kind == "brazier":
		attach_glb_prop(root, ch.BRAZIER_SCENE, 175.0, Vector3.ONE)
		var bfoot: MeshInstance3D = art.piece(root, "tube", Vector3(0.0, -0.52, 0.0), Vector3(1.18, 1.08, 1.18), "48525c")
		bfoot.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		bfoot.visibility_range_end = 155.0
		rad = 0.85; flam = true
	elif kind == "boulder":
		var bm := attach_glb_prop(root, ch.BOULDER_SCENE, 165.0, Vector3.ONE * 1.15)
		bm.position.y = -0.05
		rad = 1.12
	var idx: int = ch.objects.size()
	ch.objects.append({
		"node": root, "kind": kind, "pos": pos3, "home": pos3,
		"vel": Vector3.ZERO, "rvel": Vector3.ZERO, "rot": Vector3.ZERO,
		"hp": 30.0 if kind == "explosive" else 60.0,
		"flammable": flam, "conductive": cond, "explosive": expl,
		"burning": false, "lit": false, "alive": true, "respawn_t": 0.0,
		"fuse_t": 0.0, "shock_t": 0.0, "radius": rad, "thrown": false, "pushed": false,
	})
	return idx


static func spawn_tactical_sandbox_props(ch) -> void:
	var world = ch.world
	var spots := [
		["explosive", world.SITES[0] + Vector2(-4.2, 6.2)],
		["explosive", world.SITES[0] + Vector2(5.4, 4.8)],
		["metal_crate", world.SITES[0] + Vector2(0.8, 7.6)],
		["wood_crate", world.SITES[0] + Vector2(-6.4, 2.5)],
		["explosive", world.START + Vector2(-9.5, -22.0)],
		["wood_crate", world.START + Vector2(-12.2, -23.4)],
		["metal_crate", world.START + Vector2(-6.5, -20.5)],
		["explosive", world.SITES[2] + Vector2(-6.5, 5.2)],
		["metal_crate", world.SITES[2] + Vector2(0.5, 8.2)],
		["explosive", world.SITES[3] + Vector2(-6.5, 5.2)],
		["explosive", world.SITES[3] + Vector2(7.0, 4.4)],
		["metal_crate", world.SITES[3] + Vector2(0.5, 8.2)],
		["explosive", world.SITES[1] + Vector2(4.8, 5.5)],
		["metal_crate", world.SITES[1] + Vector2(-4.5, 6.2)],
		["explosive", world.SITES[4] + Vector2(-5.2, 5.8)],
		["metal_crate", world.SITES[4] + Vector2(5.4, 5.0)],
		["boulder", world.SITES[0] + Vector2(10.5, 13.5)],
		["boulder", world.START + Vector2(-14.5, -16.5)],
		["boulder", world.SITES[1] + Vector2(11.0, 11.5)],
		["boulder", world.SITES[4] + Vector2(-10.5, 11.0)],
	]
	for sp in spots:
		spawn_obj(ch, String(sp[0]), sp[1] as Vector2)


static func build_camp_chests(ch) -> void:
	var world = ch.world
	var art = ch.art
	var game = ch.game
	var offsets: Array[Vector2] = [Vector2(-11.5, 9.5), Vector2(10.5, 8.5), Vector2(12.0, -10.5), Vector2(-10.5, 9.0), Vector2(10.5, -9.5)]
	for si in 5:
		var seed_xz: Vector2 = world.SITES[si] + offsets[si]
		var xz := seed_xz
		var best_span := 999.0
		for ri in 48:
			var ang := float(ri) * 2.39996
			var dist := 0.0 if ri == 0 else (2.4 + float(ri) * 0.9)
			var cand := seed_xz + Vector2(cos(ang), sin(ang)) * dist
			var ch_h: float = world.height(cand)
			if ch_h <= world.SEA + 1.0 or world.road_distance(cand) < 11.0 or world.slope(cand).y < 0.82:
				continue
			if world.blocked(cand, ch_h + 0.4, 2.0):
				continue
			var hmin := ch_h; var hmax := ch_h
			for ox_c: float in [-0.85, 0.85]:
				for oz_c: float in [-0.65, 0.65]:
					var kh: float = world.height(cand + Vector2(ox_c, oz_c))
					hmin = minf(hmin, kh); hmax = maxf(hmax, kh)
			var span := hmax - hmin
			if span < best_span:
				best_span = span
				xz = cand
			if span <= 0.35:
				break
		var gy: float = world.height(xz)
		if gy <= world.SEA + 0.5:
			continue
		var hmax_c := gy; var hmin_c := gy
		for ox_c: float in [-0.85, 0.85]:
			for oz_c: float in [-0.65, 0.65]:
				var kh: float = world.height(xz + Vector2(ox_c, oz_c))
				hmax_c = maxf(hmax_c, kh); hmin_c = minf(hmin_c, kh)
		var pos3 := Vector3(xz.x, hmax_c + 0.04, xz.y)
		var root: Node3D = art.node(ch, pos3)
		var plinth_h := maxf(0.55, (hmax_c - hmin_c) + 0.65)
		art.piece(root, "box", Vector3(0.0, -plinth_h * 0.5 + 0.02, 0.0), Vector3(1.88, plinth_h, 1.38), "4a525c")
		var chest_inst := ch.CHEST_SCENE.instantiate() as Node3D
		chest_inst.name = "CampChestPro"
		for cn in chest_inst.find_children("*", "MeshInstance3D", true, false):
			var cmi := cn as MeshInstance3D
			if cmi:
				cmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				cmi.visibility_range_end = 95.0
		root.add_child(chest_inst)
		var lid := chest_inst.find_child("Lid", true, false) as Node3D
		var seal: MeshInstance3D = art.piece(root, "ring", Vector3(0.0, 0.72, 0.0), Vector3(2.65, 0.16, 2.65), "ff3632", 4.2)
		var core: MeshInstance3D = art.piece(root, "gem", Vector3(0.0, 1.48, 0.0), Vector3(0.32, 0.48, 0.32), "ff4438", 4.2)
		for p in [seal, core]:
			p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			p.visibility_range_end = 95.0
		var was_opened: bool = game != null and game.progress != null and (si in game.progress.opened_chests)
		if was_opened:
			if is_instance_valid(lid):
				lid.rotation.x = -1.55
			seal.visible = false
			core.visible = false
		ch.camp_chests.append({"node": root, "chest": chest_inst, "lid": lid, "seal": seal, "core": core, "site": si, "pos": pos3, "unlocked": was_opened, "opened": was_opened})


static func build_circuit_puzzle(ch) -> void:
	var world = ch.world
	var art = ch.art
	var game = ch.game
	var center := Vector2(-34.0, 526.0)
	var gy: float = world.height(center)
	if gy < world.SEA + 1.5:
		return
	var root: Node3D = art.node(ch, Vector3.ZERO)
	var pa_xz := center + Vector2(-4.8, 0.0)
	var pb_xz := center + Vector2(4.8, 0.0)
	var pa := Vector3(pa_xz.x, world.height(pa_xz), pa_xz.y)
	var pb := Vector3(pb_xz.x, world.height(pb_xz), pb_xz.y)
	for pp: Vector3 in [pa, pb]:
		var p_node: Node3D = art.node(root, pp)
		var pyl := attach_glb_prop(p_node, ch.RUNE_PYLON_SCENE, 320.0, Vector3.ONE * 0.92)
		pyl.name = "RunePylonPro"
	var cube_idx := spawn_obj(ch, "metal_crate", center + Vector2(-1.6, 3.6))
	var v_pos := Vector3(center.x, world.height(center + Vector2(0.0, -3.6)), center.y - 3.6)
	var vault: Node3D = art.node(root, v_pos)
	var v_chest := attach_glb_prop(vault, ch.CHEST_SCENE, 320.0, Vector3.ONE * 1.12)
	v_chest.name = "CircuitVaultChest"
	var c_solved: bool = game != null and game.progress != null and (0 in game.progress.chem_puzzles)
	if c_solved:
		vault.visible = false
	ch.circuit_puzzle = {
		"root": root, "solved": c_solved, "center": Vector3(center.x, gy, center.y),
		"pylon_a": pa + Vector3.UP * 2.2, "pylon_b": pb + Vector3.UP * 2.2,
		"cube_idx": cube_idx, "vault": vault, "reward_pos": v_pos + Vector3.UP * 0.55,
	}


static func build_brazier_puzzle(ch) -> void:
	var world = ch.world
	var art = ch.art
	var game = ch.game
	var center := Vector2(36.0, 514.0)
	var gy: float = world.height(center)
	if gy < world.SEA + 1.5:
		return
	var root: Node3D = art.node(ch, Vector3.ZERO)
	var b_indices: Array[int] = []
	for i in 3:
		var ang := float(i) * TAU / 3.0
		var bp := center + Vector2(cos(ang), sin(ang)) * 4.4
		var bidx := spawn_obj(ch, "brazier", bp)
		if bidx >= 0:
			b_indices.append(bidx)
	spawn_obj(ch, "explosive", center + Vector2(2.2, 1.4))
	var cry_pos := Vector3(center.x, gy + 11.5, center.y)
	var cry: MeshInstance3D = art.piece(root, "gem", cry_pos, Vector3(0.92, 1.85, 0.92), "ffe278", 3.6)
	var halo: MeshInstance3D = art.piece(root, "ring", cry_pos, Vector3(2.8, 0.22, 2.8), "ff9848", 2.8)
	for m in [cry, halo]:
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		m.visibility_range_end = 420.0
	var b_solved: bool = game != null and game.progress != null and (1 in game.progress.chem_puzzles)
	if b_solved:
		cry.visible = false
		halo.visible = false
	ch.brazier_puzzle = {
		"root": root, "solved": b_solved, "brazier_indices": b_indices,
		"center": Vector3(center.x, gy, center.y), "crystal": cry, "halo": halo,
		"reward_pos": cry_pos,
	}
