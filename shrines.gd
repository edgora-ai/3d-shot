extends Node3D

# ==============================================================================
# 《风屿行者》旷野之息多阶段古神庙试炼 & 8 处风铃精灵微谜题 (Gap #3)
#   1. 风纹古神庙「三阶联动试炼」：
#      - 阶段 1：念力搬运古神庙配重石压住重力机关石板（橙 -> 青）
#      - 阶段 2：远程火箭 / 破片手雷 / 雷电点燃 4.8m 高台圣火钵
#      - 阶段 3：双机关齐开，内殿封印屏障碎裂，领取「风纹祝福宝珠」（+300 币 + 永久生命上限 +15!）
#   2. 8 处旷野「风铃精灵微谜题」(Korok-style Micro-Puzzles)：
#      - 4 处旋转风车标靶（靠近弹出 3 只浮空光球，远程射爆全部即现身「呀哈哈!」）
#      - 4 处林间风铃踏板（踩上触发 14 秒限时金色风环，冲刺/滑翔穿越即现身「呀哈哈!」）
# ==============================================================================

const Art = preload("res://platform/render/art.gd")
const Island = preload("res://island.gd")
const BRAZIER_GLB = preload("res://assets/props/brazier_pro.glb")
const PINWHEEL_GLB = preload("res://assets/props/korok_pinwheel_pro.glb")
const ALTAR_GLB = preload("res://assets/props/shrine_altar_pro.glb")
const ARCH_GLB = preload("res://assets/props/shrine_arch_pro.glb")
const PLATE_GLB = preload("res://assets/props/shrine_plate_pro.glb")
const COLUMN_GLB = preload("res://assets/props/shrine_column_pro.glb")

var game: Node
var world: Island
var art := Art.new()
var time := 0.0

# 3-Stage Ancient Shrine Trial state
var shrine := {}
var shrine_hp_bonus := 0.0

# 8 Scattered Wind-Spirit Micro-Puzzles (4 pinwheel target puzzles + 4 timed ring sprints)
var spirits: Array[Dictionary] = []
var spirits_found := 0

func setup(owner: Node):
	game = owner
	rebuild()

func rebuild():
	for c in get_children():
		c.queue_free()
	shrine = {}
	spirits.clear()
	world = game.world if game else null
	if not world: return
	_build_ancient_shrine()
	_build_wind_spirits()
	_hydrate_progress()

func _hydrate_progress():
	if not game or not game.progress: return
	shrine_hp_bonus = 15.0 * float(game.progress.total_shrines_cleared() if game.progress.has_method("total_shrines_cleared") else game.progress.shrines_cleared.size())
	if not shrine.is_empty() and 0 in game.progress.shrines_cleared:
		shrine.stage1 = true
		shrine.stage2 = true
		shrine.unlocked = true
		shrine.claimed = true
		if is_instance_valid(shrine.plate_mesh):
			(shrine.plate_mesh as MeshInstance3D).material_override = art.paint("5ef8ff", 3.2)
			(shrine.plate_mesh as MeshInstance3D).position.y = -0.08
		if is_instance_valid(shrine.braz_flame): (shrine.braz_flame as Node3D).visible = true
		if is_instance_valid(shrine.barrier): (shrine.barrier as Node3D).visible = false
		if is_instance_valid(shrine.orb): (shrine.orb as Node3D).visible = false
		if is_instance_valid(shrine.orb_ring): (shrine.orb_ring as Node3D).visible = false
	spirits_found = 0
	for sp in spirits:
		var sp_id: int = int(sp.get("id", -1))
		if sp_id in game.progress.spirits_found:
			sp.solved = true
			sp.active = false
			spirits_found += 1
			if is_instance_valid(sp.ring_node): (sp.ring_node as Node3D).visible = false
			if is_instance_valid(sp.vane):
				var v_nd := sp.vane as Node3D
				if v_nd is MeshInstance3D:
					(v_nd as MeshInstance3D).material_override = art.paint("64f8ff", 3.6)
				else:
					for vn in v_nd.find_children("*", "MeshInstance3D", true, false):
						(vn as MeshInstance3D).material_override = art.paint("64f8ff", 3.6)

func _clear_spot(seed_xz: Vector2, rad := 3.6, flat_check := 0.0) -> Vector2:
	var allow_plaza: bool = flat_check <= 0.0 and world.in_city(seed_xz)
	for ri in 240:
		var ang := float(ri) * 2.39996
		var dist := 0.0 if ri == 0 else (4.0 + float(ri) * 1.9)
		var cand := seed_xz + Vector2(cos(ang), sin(ang)) * dist
		var gy: float = world.height(cand)
		if gy <= Island.SEA + 1.5: continue
		if world.slope(cand).y < (0.87 if flat_check > 0.0 else 0.85): continue
		if world.blocked(cand, gy + 0.5, rad): continue
		if allow_plaza:
			if world.road_distance(cand) < 10.5: continue
		else:
			if world.surface_kind(cand, gy) == 0: continue
		if flat_check > 0.0:
			# Ensure full 14x16m courtyard + front staircase (z=+10.5m) stay completely clear of highways, boulders & trees!
			if world.road_distance(cand) < 21.5 or world.road_distance(cand + Vector2(0.0, 10.8)) < 14.5: continue
			var foot_blocked := false
			for foff: Vector2 in [Vector2(-6.8, -7.4), Vector2(6.8, -7.4), Vector2(-6.8, 7.4), Vector2(6.8, 7.4), Vector2(0.0, 10.8)]:
				var fp := cand + foff
				var fgy: float = world.height(fp)
				if fgy <= Island.SEA + 1.2 or world.blocked(fp, fgy + 0.5, 4.4):
					foot_blocked = true
					break
			if foot_blocked: continue
			var tree_clear := true
			for ts in world.tree_spots:
				var tb: Vector3 = ts.base
				if Vector2(tb.x - cand.x, tb.z - cand.y).length() < 14.0:
					tree_clear = false
					break
			if not tree_clear: continue
			var min_h := gy
			var max_h := gy
			for ox: float in [-flat_check, flat_check]:
				for oz: float in [-flat_check, flat_check, flat_check + 5.0]:
					var ch: float = world.height(cand + Vector2(ox, oz))
					min_h = minf(min_h, ch)
					max_h = maxf(max_h, ch)
			if (max_h - min_h) > 2.6:
				continue
		return cand
	return seed_xz

func _build_ancient_shrine():
	# Scenic Ancient Wind-Rune Shrine Trial on genuinely flat, boulder-free, road-clear grassy hills west of Windbell Overlook!
	var center_xz := _clear_spot(Island.SITES[0] + Vector2(-46.0, 32.0), 12.2, 7.4)
	var gy: float = world.height(center_xz)
	if gy <= Island.SEA + 1.0: return
	# Match highest courtyard + stair landing corner so ALL 6 steps sit clearly above grass (zero buried stairs or protruding side sticks!)
	var top_gy := gy
	for ox: float in [-6.5, 0.0, 6.5]:
		for oz: float in [-7.2, 0.0, 7.2, 10.6]:
			top_gy = maxf(top_gy, float(world.height(center_xz + Vector2(ox, oz))))
	var origin := Vector3(center_xz.x, top_gy + 0.24, center_xz.y)
	var root := art.node(self, origin)

	# Monumental deep-skirt basalt stone courtyard plinth (4.4m deep so ZERO corner floating!) + front entry stairs + glowing trim
	var floor_p := art.piece(root, "box", Vector3(0.0, -2.02, 0.0), Vector3(13.8, 4.40, 15.4), "2d3a48")
	var floor_top := art.piece(root, "box", Vector3(0.0, 0.14, 0.0), Vector3(13.5, 0.14, 15.0), "3a4a5c")
	var trim_l := art.piece(root, "box", Vector3(-6.4, 0.28, 0.0), Vector3(0.55, 0.36, 14.6), "48e4ff", 1.2)
	var trim_r := art.piece(root, "box", Vector3(6.4, 0.28, 0.0), Vector3(0.55, 0.36, 14.6), "48e4ff", 1.2)
	# Grounded solid basalt entry staircase + matching STEPPED side curbs (ZERO flat chopsticks poking into grass!)
	for si in 6:
		var st_top := 0.12 - float(si) * 0.24
		var st_bot := -4.2
		var st_h := maxf(0.4, st_top - st_bot)
		var st_z := 7.9 + float(si) * 0.54
		var step_m := art.piece(root, "box", Vector3(0.0, st_bot + st_h * 0.5, st_z), Vector3(6.4, st_h, 0.60), "3f4f60")
		step_m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		step_m.visibility_range_end = 165.0
		for sx_st: float in [-3.34, 3.34]:
			var cb_h := maxf(0.4, (st_top + 0.10) - st_bot)
			var curb := art.piece(root, "box", Vector3(sx_st, st_bot + cb_h * 0.5, st_z), Vector3(0.32, cb_h, 0.62), "2b3846")
			curb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			curb.visibility_range_end = 165.0
	for p in [floor_p, floor_top, trim_l, trim_r]:
		p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		p.visibility_range_end = 185.0
	# Sculpted Monumental Carved Basalt & Bronze Ancient Wind-Rune Gateway Arch (replaces raw box Torii!)
	var arch_inst := ARCH_GLB.instantiate() as Node3D
	arch_inst.name = "ShrineArchPro"
	arch_inst.position = Vector3(0.0, 0.0, 6.2)
	for mn in arch_inst.find_children("*", "MeshInstance3D", true, false):
		var mi := mn as MeshInstance3D
		if mi:
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mi.visibility_range_end = 220.0
	root.add_child(arch_inst)

	# Stage 1: Sculpted 2-Node Carved Basalt & Bronze Weight Pressure Switch (Orange -> Cyan + physically depresses!)
	var plate_local := Vector3(-3.2, 0.22, 2.2)
	var plate_glb := PLATE_GLB.instantiate() as Node3D
	plate_glb.name = "ShrinePlatePro"
	plate_glb.position = plate_local
	for mn in plate_glb.find_children("*", "MeshInstance3D", true, false):
		var mi := mn as MeshInstance3D
		if mi:
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mi.visibility_range_end = 135.0
	root.add_child(plate_glb)
	var plate_mesh: MeshInstance3D = plate_glb.find_child("PlatePad", true, false) as MeshInstance3D
	var plate_ring: MeshInstance3D = plate_mesh

	# Spawn a dedicated telekinesis-grabbable Ancient Weight Cube inside chemistry.objects right across the courtyard!
	var cube_xz := center_xz + Vector2(3.6, 2.8)
	var cube_idx := -1
	if game and game.chemistry and game.chemistry.has_method("_spawn_obj"):
		cube_idx = game.chemistry._spawn_obj("metal_crate", cube_xz)
		if cube_idx >= 0 and cube_idx < game.chemistry.objects.size():
			var cobj: Dictionary = game.chemistry.objects[cube_idx]
			cobj["shrine_cube"] = true
			cobj.pos = Vector3(cube_xz.x, origin.y + 0.78, cube_xz.y)
			(cobj.node as Node3D).position = cobj.pos

	# Stage 2: Sculpted 4.22m Fluted Basalt & Bronze Temple Column + Artist-Modeled `brazier_pro.glb` Torch Brazier!
	var braz_local := Vector3(3.6, 4.35, -2.2)
	var col_glb := COLUMN_GLB.instantiate() as Node3D
	col_glb.name = "ShrineColumnPro"
	col_glb.position = Vector3(3.6, 0.14, -2.2)
	for mn in col_glb.find_children("*", "MeshInstance3D", true, false):
		var mi := mn as MeshInstance3D
		if mi:
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mi.visibility_range_end = 145.0
	root.add_child(col_glb)
	var braz_glb := BRAZIER_GLB.instantiate() as Node3D
	braz_glb.position = Vector3(3.6, 4.36, -2.2)
	braz_glb.scale = Vector3.ONE * 0.92
	for mi_n in braz_glb.find_children("*", "MeshInstance3D", true, false):
		var mi := mi_n as MeshInstance3D
		if mi:
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mi.visibility_range_end = 140.0
	root.add_child(braz_glb)
	var braz_flame := art.node(root, braz_local + Vector3.UP * 0.85)
	var bf_mat := ShaderMaterial.new()
	bf_mat.shader = preload("res://shaders/wildfire.gdshader")
	bf_mat.set_shader_parameter("intensity", 1.25)
	bf_mat.set_shader_parameter("seed_phase", 3.7)
	var bf_q := QuadMesh.new()
	bf_q.size = Vector2(1.05, 1.35)
	for ai in 3:
		var bmi := MeshInstance3D.new()
		bmi.mesh = bf_q
		bmi.material_override = bf_mat
		bmi.position = Vector3(0.0, 0.52, 0.0)
		bmi.rotation.y = float(ai) * PI / 3.0
		bmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		bmi.visibility_range_end = 135.0
		braz_flame.add_child(bmi)
	braz_flame.visible = false

	# Inner Sanctum Translucent Energy-Wave Fresnel Forcefield Barrier framed by Symmetrical Sculpted Basalt & Bronze Emitter Columns!
	for bsx: float in [-5.95, 5.95]:
		var bp_base := art.piece(root, "box", Vector3(bsx, 0.32, -3.6), Vector3(1.06, 0.44, 1.06), "2a3644")
		var bp_col := art.piece(root, "tube", Vector3(bsx, 2.25, -3.6), Vector3(0.76, 3.65, 0.76), "334252")
		var bp_collar := art.piece(root, "ring", Vector3(bsx, 3.88, -3.6), Vector3(0.92, 0.16, 0.92), "5ef8ff", 2.4)
		var bp_cap := art.piece(root, "box", Vector3(bsx, 4.18, -3.6), Vector3(0.94, 0.26, 0.94), "b68c48")
		var bp_orb := art.piece(root, "gem", Vector3(bsx, 4.56, -3.6), Vector3(0.34, 0.48, 0.34), "5ef8ff", 2.8)
		for bp_n in [bp_base, bp_col, bp_collar, bp_cap, bp_orb]:
			bp_n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			bp_n.visibility_range_end = 145.0
	var bar_mat := ShaderMaterial.new()
	bar_mat.shader = preload("res://shaders/shrine_barrier.gdshader")
	var barrier := art.mesh_node(root, art.shapes.box, bar_mat, Vector3(0.0, 2.1, -3.6))
	barrier.scale = Vector3(11.5, 4.0, 0.14)
	barrier.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	barrier.visibility_range_end = 130.0

	# Stage 3: Sculpted Ancient Zonai/Sheikah Blessing Altar GLB + Corner Runes + Twin Rotating Halo Spirit Orb!
	var altar_local := Vector3(0.0, 0.72, -5.6)
	var altar_glb := ALTAR_GLB.instantiate() as Node3D
	altar_glb.name = "ShrineAltarPro"
	altar_glb.position = Vector3(0.0, 0.0, -5.6)
	for mi_n in altar_glb.find_children("*", "MeshInstance3D", true, false):
		var mi := mi_n as MeshInstance3D
		if mi:
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mi.visibility_range_end = 135.0
	root.add_child(altar_glb)
	for cx: float in [-1.38, 1.38]:
		for cz: float in [-6.98, -4.22]:
			var cry := art.piece(root, "gem", Vector3(cx, 1.08, cz), Vector3(0.22, 0.54, 0.22), "5ef8ff", 2.8)
			cry.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			cry.visibility_range_end = 110.0
	var orb := art.piece(root, "orb", altar_local + Vector3.UP * 1.55, Vector3(0.76, 0.76, 0.76), "64f8ff", 4.6)
	var orb_ring := art.piece(root, "ring", altar_local + Vector3.UP * 1.55, Vector3(1.62, 0.12, 1.62), "ffe278", 3.8)
	for p in [orb, orb_ring]:
		p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		p.visibility_range_end = 135.0

	shrine = {
		"root": root, "center": origin, "xz": center_xz,
		"plate_pos": origin + plate_local, "plate_mesh": plate_mesh, "plate_ring": plate_ring,
		"cube_idx": cube_idx, "cube_xz": cube_xz, "gy": origin.y, "stage1": false,
		"braz_pos": origin + braz_local + Vector3.UP * 0.4, "braz_flame": braz_flame, "stage2": false,
		"barrier": barrier, "unlocked": false,
		"altar_pos": origin + altar_local + Vector3.UP * 1.2, "orb": orb, "orb_ring": orb_ring,
		"claimed": false,
	}

func ensure_cube() -> int:
	if shrine.is_empty() or not game or not game.chemistry: return -1
	var idx: int = int(shrine.get("cube_idx", -1))
	if idx >= 0 and idx < game.chemistry.objects.size() and bool(game.chemistry.objects[idx].get("shrine_cube", false)):
		return idx
	var cxz: Vector2 = shrine.cube_xz
	var nidx: int = game.chemistry._spawn_obj("metal_crate", cxz)
	if nidx >= 0 and nidx < game.chemistry.objects.size():
		var cobj: Dictionary = game.chemistry.objects[nidx]
		cobj["shrine_cube"] = true
		cobj.pos = Vector3(cxz.x, float(shrine.gy) + 0.78, cxz.y)
		(cobj.node as Node3D).position = cobj.pos
	shrine.cube_idx = nidx
	return nidx

func _build_wind_spirits():
	# 8 Korok-Style Wind-Spirit Micro-Puzzles scattered across iconic viewpoints!
	var specs := [
		["pinwheel", Island.START + Vector2(-18.0, 20.0), "风铃湾风车"],
		["ring", Island.SITES[0] + Vector2(-24.0, -18.0), "风铃坡疾风环"],
		["pinwheel", Island.SITES[1] + Vector2(22.0, -16.0), "枫谷风车"],
		["ring", Island.CITY + Vector2(-58.0, -48.0), "镜海滨水风环"],
		["pinwheel", Island.SITES[2] + Vector2(-24.0, -16.0), "霜冠雪峰风车"],
		["ring", Island.SITES[3] + Vector2(-36.0, 44.0), "镜海公园风环"],
		["pinwheel", Island.SITES[4] + Vector2(24.0, -22.0), "赤霞峡谷风车"],
		["ring", Island.SITES[5] + Vector2(28.0, 26.0), "垂星云海风环"],
	]
	for si in specs.size():
		var kind: String = String(specs[si][0])
		var xz := _clear_spot(specs[si][1] as Vector2, 2.2)
		var gy: float = world.height(xz)
		if gy <= Island.SEA + 0.6: continue
		var pos3 := Vector3(xz.x, gy, xz.y)
		var root := art.node(self, pos3)
		var pw_inst := PINWHEEL_GLB.instantiate() as Node3D
		pw_inst.name = "KorokPinwheelPro"
		for mi_n in pw_inst.find_children("*", "MeshInstance3D", true, false):
			var mi := mi_n as MeshInstance3D
			if mi:
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				mi.visibility_range_end = 74.0
		root.add_child(pw_inst)
		var vane := pw_inst.find_child("Blades", true, false) as Node3D
		var entry := {
			"id": si, "kind": kind, "name": String(specs[si][2]),
			"root": root, "vane": vane, "pos": pos3,
			"active": false, "solved": false, "timer": 0.0,
			"targets": [], "ring_node": null, "ring_pos": Vector3.ZERO,
		}
		if kind == "pinwheel":
			for ti in 3:
				var off := Vector3(cos(float(ti) * 1.15 - 1.15) * 9.5, 4.2 + float(ti % 2) * 1.6, -11.5 - float(ti) * 2.2)
				var b_xz := xz + Vector2(off.x, off.z)
				off.y = maxf(off.y, world.height(b_xz) - gy + 2.4)
				var b_pos := pos3 + off
				var b_n := art.piece(root, "orb", off, Vector3(1.15, 1.15, 1.15), "ff8e48", 3.4)
				b_n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				b_n.visibility_range_end = 78.0
				b_n.visible = false
				(entry.targets as Array).append({"node": b_n, "pos": b_pos, "base_off": off, "alive": true})
		else:
			var r_xz := xz + Vector2(0.0, -22.0)
			var r_y: float = maxf(gy + 1.8, world.height(r_xz) + 1.8)
			var r_off := Vector3(r_xz.x - pos3.x, r_y - pos3.y, r_xz.y - pos3.z)
			var r_n := art.piece(root, "ring", r_off, Vector3(4.2, 0.24, 4.2), "ffe268", 3.8, Vector3(PI * 0.5, 0.0, 0.0))
			r_n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			r_n.visibility_range_end = 82.0
			r_n.visible = false
			entry.ring_node = r_n
			entry.ring_pos = Vector3(r_xz.x, r_y, r_xz.y)
		spirits.append(entry)

func ignite_brazier_at(at: Vector3, radius := 4.2) -> bool:
	if shrine.is_empty() or bool(shrine.stage2): return false
	if (shrine.braz_pos as Vector3).distance_to(at) <= radius:
		_solve_shrine_stage2()
		return true
	return false

func _solve_shrine_stage1():
	if bool(shrine.stage1): return
	shrine.stage1 = true
	var pm: MeshInstance3D = shrine.plate_mesh
	var pr: MeshInstance3D = shrine.plate_ring
	if is_instance_valid(pm):
		pm.material_override = art.paint("5ef8ff", 3.2)
		pm.position.y = -0.08
	if is_instance_valid(pr) and pr != pm: pr.material_override = art.paint("64f8ff", 3.8)
	if game.fx: game.fx.pulse(shrine.plate_pos, "5ef8ff", 7.5, Vector3.UP)
	if game.sound: game.sound.play("gong", -9.5, 1.24)
	game.stunt_toast = "古神庙机关 1/2 已激活 · 重力石板共鸣! (点燃高台圣火钵解封内殿)"
	game.stunt_toast_time = 3.2
	game.stunt_toast_col = Color("64f8ff")
	_check_shrine_unlock()

func _solve_shrine_stage2():
	if bool(shrine.stage2): return
	shrine.stage2 = true
	var fl: Node3D = shrine.braz_flame
	if is_instance_valid(fl): fl.visible = true
	if game.fx:
		game.fx.burst_dir(shrine.braz_pos, Vector3.UP, "ff8832", 24, 1.4, 0.95)
		game.fx.pulse(shrine.braz_pos, "ffaa38", 7.8, Vector3.UP)
	if game.sound: game.sound.play("gong", -9.0, 1.38)
	game.stunt_toast = "古神庙机关 2/2 已激活 · 圣火高台重燃!"
	game.stunt_toast_time = 3.2
	game.stunt_toast_col = Color("ffbe58")
	_check_shrine_unlock()

func _check_shrine_unlock():
	if bool(shrine.unlocked) or not (bool(shrine.stage1) and bool(shrine.stage2)): return
	shrine.unlocked = true
	var bar_n: MeshInstance3D = shrine.barrier
	if is_instance_valid(bar_n): bar_n.visible = false
	if game.fx:
		game.fx.pulse(shrine.altar_pos, "ffe278", 12.0, Vector3.UP)
		game.fx.burst(shrine.altar_pos, "64f8ff", 36, 2.0)
	if game.sound:
		game.sound.play("upgrade", -6.5, 1.15)
		game.sound.play("harp", -10.0, 1.25)
	game.stunt_toast = "风纹古神庙封印解除!! 进入内殿按 E 领取「风纹祝福宝珠」!"
	game.stunt_toast_time = 4.0
	game.stunt_toast_col = Color("ffe278")

func hit_ray(origin: Vector3, dir: Vector3, max_dist: float, is_fire := false) -> Dictionary:
	if not visible: return {"hit": false}
	# 1. Check Shrine Stage 2 Elevated Torch Brazier (Fire Arrow / Railgun / Explosive Shot ignites it!)
	if not shrine.is_empty() and not bool(shrine.stage2) and is_fire:
		var bp: Vector3 = shrine.braz_pos
		var ray := bp - origin
		var depth := ray.dot(dir)
		if depth > 0.5 and depth <= max_dist and (ray - dir * depth).length() <= 1.35:
			_solve_shrine_stage2()
			return {"hit": true, "pos": bp}
	# 2. Check active Wind-Spirit Pinwheel Balloon Targets!
	for sp in spirits:
		if bool(sp.solved) or not bool(sp.active) or String(sp.kind) != "pinwheel": continue
		for t in sp.targets:
			if not bool(t.alive): continue
			var tp: Vector3 = t.pos
			var ray := tp - origin
			var depth := ray.dot(dir)
			if depth > 0.5 and depth <= max_dist and (ray - dir * depth).length() <= 1.25:
				t.alive = false
				if is_instance_valid(t.node): (t.node as Node3D).visible = false
				if game.fx:
					game.fx.burst(tp, "ffe278", 18, 1.35)
					game.fx.pulse(tp, "64f8ff", 4.4)
				if game.sound: game.sound.play("orb", -10.0, 1.48)
				var rem := 0
				for ot in sp.targets:
					if bool(ot.alive): rem += 1
				if rem == 0:
					_complete_spirit(sp)
				return {"hit": true, "pos": tp}
	return {"hit": false}

func _complete_spirit(sp: Dictionary):
	if bool(sp.solved): return
	sp.solved = true
	sp.active = false
	spirits_found += 1
	var sp_id: int = int(sp.get("id", -1))
	if sp_id >= 0 and game and game.progress and sp_id not in game.progress.spirits_found:
		game.progress.spirits_found.append(sp_id)
	if is_instance_valid(sp.ring_node): (sp.ring_node as Node3D).visible = false
	if is_instance_valid(sp.vane):
		var v_nd := sp.vane as Node3D
		if v_nd is MeshInstance3D:
			(v_nd as MeshInstance3D).material_override = art.paint("64f8ff", 3.6)
		else:
			for vn in v_nd.find_children("*", "MeshInstance3D", true, false):
				(vn as MeshInstance3D).material_override = art.paint("64f8ff", 3.6)
	if game.fx:
		game.fx.burst_dir(sp.pos + Vector3.UP * 1.4, Vector3.UP, "ffe278", 28, 1.6, 1.0)
		game.fx.pulse(sp.pos + Vector3.UP * 1.0, "5ef8c4", 8.5, Vector3.UP)
	if game.sound:
		game.sound.play("harp", -8.0, 1.35)
		game.sound.play("upgrade", -9.0, 1.28)
	# Atomically award credits AND save completion flag together so credits can never be lost on crash!
	game.award_credits(80, "呀哈哈!! 发现风铃精灵 (%d/8)" % spirits_found, true, Color("68ffbe"))
	if game and game.progress: game.progress.save()

func interact_hint(pos3: Vector3) -> String:
	if not visible or shrine.is_empty() or bool(shrine.claimed): return ""
	if (shrine.altar_pos as Vector3).distance_to(pos3) < 4.2:
		if bool(shrine.unlocked):
			return "E    领取「风纹古神庙祝福宝珠」(+300 币 · 永久生命上限 +15!)"
		return "神庙封印中 · 请用念力放上配重石并点燃高台圣火"
	return ""

func try_interact(pos3: Vector3) -> bool:
	if not visible or shrine.is_empty() or bool(shrine.claimed) or not bool(shrine.unlocked): return false
	if (shrine.altar_pos as Vector3).distance_to(pos3) > 4.2: return false
	shrine.claimed = true
	if game and game.progress and 0 not in game.progress.shrines_cleared:
		game.progress.shrines_cleared.append(0)
	var tot_cl: int = int(game.progress.total_shrines_cleared()) if (game and game.progress and game.progress.has_method("total_shrines_cleared")) else (game.progress.shrines_cleared.size() if (game and game.progress) else 1)
	shrine_hp_bonus = 15.0 * float(maxi(1, tot_cl))
	if is_instance_valid(shrine.orb): (shrine.orb as Node3D).visible = false
	if is_instance_valid(shrine.orb_ring): (shrine.orb_ring as Node3D).visible = false
	game.hero.trigger_interact()
	game.hp = game.max_hp()
	game.stamina = 100.0
	if game.fx:
		game.fx.burst_dir(shrine.altar_pos, Vector3.UP, "ffe278", 42, 2.2, 1.1)
		game.fx.pulse(shrine.altar_pos, "64f8ff", 14.0, Vector3.UP)
	if game.sound:
		game.sound.play("gong", -6.0, 1.18)
		game.sound.play("upgrade", -7.0, 1.12)
	# Atomically persist cleared flag + credits together!
	game.award_credits(300, "风纹古神庙通关 · 生命上限 +15!", true, Color("ffe278"))
	if game and game.progress: game.progress.save()
	return true

func floor_height(xz: Vector2, alt: float = 9999.0) -> float:
	if not visible or shrine.is_empty(): return -INF
	var c: Vector3 = shrine.center
	var lx := xz.x - c.x
	var lz := xz.y - c.z
	if absf(lx) <= 6.85 and absf(lz) <= 7.65:
		var top_y := c.y + 0.21
		if alt >= top_y - 0.65:
			return top_y
	# Walkable front basalt entry stair ramp (lz = 7.65..11.2, |lx| <= 3.3)
	if absf(lx) <= 3.3 and lz > 7.65 and lz <= 11.4:
		var st_t := clampf((lz - 7.65) / 3.55, 0.0, 1.0)
		var st_y := lerpf(c.y + 0.14, c.y - 1.55, st_t)
		if alt >= st_y - 0.65:
			return st_y
	return -INF

func slide_body(xz: Vector2, alt: float, radius := 0.45) -> Vector2:
	if not visible or shrine.is_empty(): return xz
	var c: Vector3 = shrine.center
	if alt < c.y - 3.0 or alt > c.y + 8.5: return xz
	var p := xz - Vector2(c.x, c.z)
	# Solid foundation plinth push-out if walking beneath the raised temple deck (prevents clipping inside plinth!)
	if alt < c.y - 0.18 and absf(p.x) < 6.85 + radius and absf(p.y) < 7.65 + radius:
		if not (absf(p.x) <= 3.3 and p.y > 7.2):
			var dx := (6.85 + radius) - absf(p.x)
			var dz := (7.65 + radius) - absf(p.y)
			if dx < dz:
				return Vector2(c.x + (6.85 + radius if p.x >= 0.0 else -(6.85 + radius)), xz.y)
			return Vector2(xz.x, c.z + (7.65 + radius if p.y >= 0.0 else -(7.65 + radius)))
	# Archway twin columns (±4.4, 6.2), Brazier column (3.6, -2.2), Barrier emitter posts (±5.95, -3.6), Altar (0, -5.6)
	var pillars := [
		[Vector2(-4.4, 6.2), 0.95, 7.2],
		[Vector2( 4.4, 6.2), 0.95, 7.2],
		[Vector2( 3.6, -2.2), 0.85, 5.2],
		[Vector2(-5.95, -3.6), 0.55, 4.4],
		[Vector2( 5.95, -3.6), 0.55, 4.4],
		[Vector2( 0.0, -5.6), 1.65, 2.2],
	]
	for pil in pillars:
		if alt > c.y + float(pil[2]): continue
		var d := p - Vector2(pil[0])
		var min_d := float(pil[1]) + radius
		if d.length_squared() < min_d * min_d:
			var n := d.normalized() if d.length_squared() > 0.0001 else Vector2(0.0, 1.0)
			p = Vector2(pil[0]) + n * min_d
	# Courtyard perimeter plinth walls when standing below floor level outside the front stairs
	if alt < c.y - 0.35:
		var on_stairs := absf(p.x) <= 3.25 and p.y > 7.4
		if not on_stairs and absf(p.x) < 6.9 + radius and absf(p.y) < 7.7 + radius:
			var ox := (6.9 + radius) - absf(p.x)
			var oz := (7.7 + radius) - absf(p.y)
			if ox < oz: p.x = (6.9 + radius) * (-1.0 if p.x < 0.0 else 1.0)
			else: p.y = (7.7 + radius) * (-1.0 if p.y < 0.0 else 1.0)
	return Vector2(c.x, c.z) + p

func active_ring_timer() -> Dictionary:
	for sp in spirits:
		if not bool(sp.solved) and bool(sp.active) and String(sp.kind) == "ring" and float(sp.timer) > 0.0:
			return {"hit": spirits_found, "total": spirits.size(), "left": float(sp.timer), "name": String(sp.name)}
	return {}

func tick(dt: float, eye: Vector3):
	if not game or not world: return
	visible = not game.arena.visible and not game.party.active and not (game.royale and game.royale.active)
	if not visible: return
	time += dt

	# 1. Tick 3-Stage Ancient Shrine Trial!
	if not shrine.is_empty():
		var orb: Node3D = shrine.orb
		var oring: Node3D = shrine.orb_ring
		if is_instance_valid(orb) and orb.visible:
			orb.position.y = 2.17 + sin(time * 2.4) * 0.22
			orb.rotation.y += dt * 1.4
		if is_instance_valid(oring) and oring.visible:
			oring.position.y = 2.17 + sin(time * 2.4) * 0.22
			oring.rotation.y -= dt * 2.2
		if not bool(shrine.stage1) and game.chemistry:
			var sc_pos: Vector3 = shrine.center
			if eye.distance_to(sc_pos) < 48.0:
				var cidx: int = int(shrine.get("cube_idx", -1))
				var need_reset: bool = cidx < 0 or cidx >= game.chemistry.objects.size() or not bool(game.chemistry.objects[cidx].get("shrine_cube", false))
				if not need_reset:
					var co: Dictionary = game.chemistry.objects[cidx]
					var grabbed: bool = int(game.chemistry.grabbed_idx) == cidx
					if not grabbed:
						var cop: Vector3 = co.pos
						if not bool(co.alive) or cop.y < Island.SEA + 0.1 or cop.distance_to(sc_pos) > 30.0:
							co.alive = true
							co.vel = Vector3.ZERO
							var cxz_r: Vector2 = shrine.cube_xz
							co.pos = Vector3(cxz_r.x, float(shrine.gy) + 0.78, cxz_r.y)
							if is_instance_valid(co.node):
								(co.node as Node3D).visible = true
								(co.node as Node3D).position = co.pos
							if game.fx: game.fx.pulse(co.pos, "5ef8ff", 4.2, Vector3.UP)
							game.notify("古神庙配重石已自动归位", 2.2)
				else:
					ensure_cube()
			var pp: Vector3 = shrine.plate_pos
			for obj in game.chemistry.objects:
				if not bool(obj.alive): continue
				var op: Vector3 = obj.pos
				if Vector2(op.x - pp.x, op.z - pp.z).length() < 1.65 and absf(op.y - pp.y) < 1.6:
					_solve_shrine_stage1()
					break
		if not bool(shrine.stage2) and game.chemistry:
			var bp: Vector3 = shrine.braz_pos
			for f in game.chemistry.fires:
				if (f.pos as Vector3).distance_to(bp) < 4.5:
					_solve_shrine_stage2()
					break
		# Block both on-foot players AND vehicles from clipping through the energy barrier before solving (push out on side entered!)
		if not bool(shrine.unlocked):
			var check_pt: Vector3 = game.car.position if (game.driving and game.car) else eye
			var loc: Vector3 = (shrine.root as Node3D).to_local(check_pt)
			if absf(loc.x) < 6.1 and loc.z < -2.9 and loc.z > -7.5 and loc.y > -0.6 and loc.y < 6.2:
				var out_z := -7.85 if loc.z < -5.8 else -2.55
				var pushed: Vector3 = (shrine.root as Node3D).to_global(Vector3(loc.x, loc.y, out_z))
				var p_rad := 1.1 if (game.driving and game.car) else 0.42
				var p_xz := world.slide(Vector2(pushed.x, pushed.z), Vector2.ZERO, pushed.y, p_rad)
				p_xz = slide_body(p_xz, pushed.y, p_rad)
				if game.driving and game.car:
					game.car.position.x = p_xz.x
					game.car.position.z = p_xz.y
					game.car.speed = -signf(game.car.speed) * minf(absf(game.car.speed) * 0.25, 2.5)
					game.pos = p_xz
				else:
					game.pos = p_xz
					game.hero.position.x = p_xz.x
					game.hero.position.z = p_xz.y

	# 2. Tick 8 Korok-Style Wind-Spirit Micro-Puzzles!
	for sp in spirits:
		var vane: Node3D = sp.vane
		if is_instance_valid(vane):
			vane.rotation.z += dt * (5.2 if bool(sp.active) else 2.1)
		if bool(sp.solved): continue
		var d: float = (sp.pos as Vector3).distance_to(eye)
		if String(sp.kind) == "pinwheel":
			if not bool(sp.active) and d < 14.0:
				sp.active = true
				for t in sp.targets:
					t.alive = true
					if is_instance_valid(t.node): (t.node as Node3D).visible = true
				if game.sound: game.sound.play("harp", -13.0, 1.32)
				game.notify("风车微谜题激活 · 射爆空中 3 只光球寻找风铃精灵!", 2.8)
			elif bool(sp.active):
				for ti in (sp.targets as Array).size():
					var t: Dictionary = sp.targets[ti]
					if not bool(t.alive) or not is_instance_valid(t.node): continue
					var bob := sin(time * 2.2 + float(ti) * 1.9) * 0.65
					var off: Vector3 = Vector3(t.base_off) + Vector3(cos(time * 1.4 + float(ti)) * 0.8, bob, 0.0)
					(t.node as Node3D).position = off
					t.pos = (sp.pos as Vector3) + off
		else:
			if not bool(sp.active) and d < 3.6:
				sp.active = true
				sp.timer = 14.0
				if is_instance_valid(sp.ring_node): (sp.ring_node as Node3D).visible = true
				if game.sound: game.sound.play("orb", -11.0, 1.36)
				game.notify("风铃限时环激活 (14s) · 冲刺穿越前方金环!", 2.6)
			elif bool(sp.active):
				sp.timer = maxf(0.0, float(sp.timer) - dt)
				if (sp.ring_pos as Vector3).distance_to(eye) < 4.4:
					_complete_spirit(sp)
				elif float(sp.timer) <= 0.0:
					sp.active = false
					if is_instance_valid(sp.ring_node): (sp.ring_node as Node3D).visible = false
					if game.sound: game.sound.play("click", -14.0, 0.72)
