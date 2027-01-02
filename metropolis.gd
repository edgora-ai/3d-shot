extends Node3D

# ==============================================================================
# 《风屿行者》GTA 级镜海大都会超级地标群 (Gap #10)
#   1. 「镜海之眼」56m 巨型旋转摩天轮：双 A 型钢塔 + 霓虹轮辐 + 10 座恒垂发光观景轿厢
#   2. 镜海高架磁浮单轨环线 + 实时巡航 3 节发光单轨列车（悬停于都会大道上方 22m！）
#   3. 镜海深水港集装箱龙门吊群（双门机 + 彩色堆叠集装箱码头）
#   - 全部无阴影 + 轻量化节点，几乎零 GPU 额外开销！
# ==============================================================================

const Art = preload("res://platform/render/art.gd")
const Island = preload("res://island.gd")
const MONORAIL_GLB = preload("res://assets/vehicles/monorail_car_pro.glb")
const GONDOLA_GLB = preload("res://assets/props/ferris_gondola_pro.glb")
const CRANE_GLB = preload("res://assets/props/harbor_crane_pro.glb")
const CONTAINER_GLB = preload("res://assets/props/shipping_container_pro.glb")
const FERRIS_TOWER_GLB = preload("res://assets/props/ferris_tower_pro.glb")
const MONORAIL_PYLON_GLB = preload("res://assets/props/monorail_pylon_pro.glb")
static var _gondola_trim_mats := {}
static var _container_paint_mats := {}
static var _struct_mats := {}

static func clear_caches():
	_gondola_trim_mats.clear()
	_container_paint_mats.clear()
	_struct_mats.clear()

static func _get_struct_mat(key: String, col_hex: String, metal: float, rough: float, glow := 0.0) -> StandardMaterial3D:
	if _struct_mats.has(key):
		return _struct_mats[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(col_hex)
	m.metallic = metal
	m.roughness = rough
	if glow > 0.0:
		m.emission_enabled = true
		m.emission = Color(col_hex)
		m.emission_energy_multiplier = glow
	_struct_mats[key] = m
	return m

func _add_torus(parent: Node3D, inner_r: float, outer_r: float, rings: int, segs: int, mat: Material, pos := Vector3.ZERO, rot := Vector3.ZERO, scl := Vector3.ONE, vis_end := 1600.0) -> MeshInstance3D:
	var tm := TorusMesh.new()
	tm.inner_radius = inner_r
	tm.outer_radius = outer_r
	tm.rings = rings
	tm.ring_segments = segs
	var mi := MeshInstance3D.new()
	mi.mesh = tm
	mi.material_override = mat
	mi.position = pos
	mi.rotation = rot
	mi.scale = scl
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visibility_range_end = vis_end
	parent.add_child(mi)
	return mi

var game: Node
var world: Island
var art := Art.new()
var time := 0.0

# Giant Ferris Wheel state
var ferris_wheel: Node3D = null
var ferris_hub: Node3D = null
var ferris_gondolas: Array[Node3D] = []
var ferris_pos := Vector3.ZERO

# Elevated Sky-Monorail state
var monorail_center := Vector3.ZERO
var monorail_radius := 60.0
var monorail_y := 22.0
var monorail_angle := 0.0
var train_cars: Array[Node3D] = []

# Harbor Container Cranes count + unified solid structure colliders (Ferris towers, monorail pylons, cranes, containers)
var crane_positions: Array[Vector3] = []
var struct_colliders: Array[Dictionary] = []

func _add_struct_box(xz: Vector2, half: Vector2, yaw: float, base_y: float, top_y: float, walkable := false):
	struct_colliders.append({
		"xz": xz, "half": half, "yaw": yaw,
		"base_y": base_y, "top_y": top_y,
		"bound": half.length(), "walkable": walkable,
	})

func slide_body(xz: Vector2, alt: float, radius: float) -> Vector2:
	if not visible: return xz
	var out := xz
	for col in struct_colliders:
		var c_xz: Vector2 = col.xz
		var max_r: float = float(col.bound) + radius + 0.4
		if out.distance_squared_to(c_xz) > max_r * max_r: continue
		var base_y: float = float(col.base_y)
		var top_y: float = float(col.top_y)
		if alt < base_y - 1.2 or alt >= top_y - 0.35: continue
		var d := out - c_xz
		var yv: float = float(col.yaw)
		var ca := cos(yv); var sa := sin(yv)
		var lx := d.x * ca - d.y * sa
		var lz := d.x * sa + d.y * ca
		var ex := (col.half as Vector2).x + radius
		var ez := (col.half as Vector2).y + radius
		if absf(lx) >= ex or absf(lz) >= ez: continue
		if ex - absf(lx) < ez - absf(lz):
			lx = ex if lx >= 0.0 else -ex
		else:
			lz = ez if lz >= 0.0 else -ez
		out = Vector2(c_xz.x + lx * ca + lz * sa, c_xz.y - lx * sa + lz * ca)
	# Elevated Sky-Monorail viaduct box-girder ring solid push-out (y = monorail_y - 1.1 .. monorail_y + 0.72)
	if alt >= monorail_y - 1.2 and alt < monorail_y + 0.72:
		var m_rel := out - Vector2(monorail_center.x, monorail_center.z)
		var mr := m_rel.length()
		var half_w := 1.42 + radius
		if mr > 0.1 and absf(mr - monorail_radius) < half_w:
			var target_r := monorail_radius + (half_w if mr >= monorail_radius else -half_w)
			out = Vector2(monorail_center.x, monorail_center.z) + (m_rel / mr) * target_r
	# Moving 3-car Sky-Monorail side OBB walls (solid to players & VTOL flying into train sides!)
	for car_n in train_cars:
		if not is_instance_valid(car_n): continue
		var cy := car_n.position.y
		if alt < cy - 0.4 or alt >= cy + 3.05: continue
		var c_xz := Vector2(car_n.position.x, car_n.position.z)
		if out.distance_squared_to(c_xz) > (6.1 + radius) * (6.1 + radius): continue
		var d := out - c_xz
		var yv := car_n.rotation.y
		var ca := cos(yv); var sa := sin(yv)
		var lx := d.x * ca - d.y * sa
		var lz := d.x * sa + d.y * ca
		var ex := 1.56 + radius
		var ez := 5.45 + radius
		if absf(lx) >= ex or absf(lz) >= ez: continue
		if ex - absf(lx) < ez - absf(lz):
			lx = ex if lx >= 0.0 else -ex
		else:
			lz = ez if lz >= 0.0 else -ez
		out = Vector2(c_xz.x + lx * ca + lz * sa, c_xz.y - lx * sa + lz * ca)
	return out

func setup(owner: Node):
	game = owner
	rebuild()

func rebuild():
	for c in get_children():
		c.queue_free()
	ferris_wheel = null
	ferris_hub = null
	ferris_gondolas.clear()
	train_cars.clear()
	crane_positions.clear()
	struct_colliders.clear()
	world = game.world if game else null
	if not world or world.map_id != Island.MapId.PACIFIC:
		visible = false
		return
	visible = true
	_build_ferris_wheel()
	_build_elevated_monorail()
	_build_harbor_cranes()

func _find_open_shore(seed_xz: Vector2, rad := 10.0) -> Vector2:
	for ri in 36:
		var ang := float(ri) * 2.39996
		var dist := 0.0 if ri == 0 else (8.0 + float(ri) * 4.5)
		var cand := seed_xz + Vector2(cos(ang), sin(ang)) * dist
		var gy: float = world.height(cand)
		if gy <= Island.SEA + 0.6: continue
		if world.road_distance(cand) < 12.0: continue
		if world.blocked(cand, gy + 2.0, rad): continue
		return cand
	return seed_xz

func _build_ferris_wheel():
	# Iconic 54m Mirror Bay Giant Ferris Wheel standing cleanly outside skyscraper grid on Mirror Harbor South Waterfront!
	var xz := _find_open_shore(Island.CITY + Vector2(58.0, 318.0), 14.0)
	var gy: float = maxf(Island.SEA + 1.0, world.height(xz))
	var min_gy := gy
	for ox_f: float in [-11.5, 0.0, 11.5]:
		for oz_f: float in [-10.0, 0.0, 10.0]:
			min_gy = minf(min_gy, float(world.height(xz + Vector2(ox_f, oz_f))))
	ferris_pos = Vector3(xz.x, gy, xz.y)
	var root := art.node(self, ferris_pos)
	ferris_wheel = root
	# Sculpted cross-braced steel A-frame Ferris Wheel towers, waterfront plaza plinth & boarding canopy!
	var tw_inst := FERRIS_TOWER_GLB.instantiate() as Node3D
	tw_inst.name = "FerrisTowerPro"
	for mn in tw_inst.find_children("*", "MeshInstance3D", true, false):
		var mi := mn as MeshInstance3D
		if mi:
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mi.visibility_range_end = 980.0
	root.add_child(tw_inst)
	# Deep waterproof granite retaining sub-plinth under FerrisTowerPro so ZERO downhill corner floats on sloping waterfront!
	var skirt_bot := minf(-2.6, (min_gy - gy) - 1.6)
	var skirt_h := maxf(1.2, 0.08 - skirt_bot)
	var plinth_skirt := art.piece(root, "box", Vector3(0.0, skirt_bot + skirt_h * 0.5, 0.0), Vector3(22.6, skirt_h, 13.8), "4a5662")
	plinth_skirt.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	plinth_skirt.visibility_range_end = 620.0
	# Register solid Ferris Wheel lower A-frame legs + flush walkable waterfront boarding deck (TowerDeck top = gy + 1.56m!) + front/back entry steps!
	_add_struct_box(xz, Vector2(11.2, 6.8), 0.0, gy + skirt_bot, gy + 1.56, true)
	for fdir: float in [-1.0, 1.0]:
		for st_i in 4:
			var st_top := 1.28 - float(st_i) * 0.34
			var st_bot := skirt_bot
			var st_h := maxf(0.45, st_top - st_bot)
			var st_z := fdir * (7.15 + float(st_i) * 0.65)
			var f_step := art.piece(root, "box", Vector3(0.0, st_bot + st_h * 0.5, st_z), Vector3(6.8, st_h, 0.72), "8d969e")
			f_step.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			f_step.visibility_range_end = 420.0
			_add_struct_box(xz + Vector2(0.0, st_z), Vector2(3.4, 0.36), 0.0, gy + st_bot, gy + st_top, true)
		for sx_c: float in [-3.52, 3.52]:
			var cheek_h := maxf(1.2, 1.38 - skirt_bot)
			var cheek := art.piece(root, "box", Vector3(sx_c, skirt_bot + cheek_h * 0.5, fdir * 8.15), Vector3(0.32, cheek_h, 2.75), "52606d")
			cheek.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			cheek.visibility_range_end = 420.0
	for sx_f: float in [-9.0, 9.0]:
		_add_struct_box(xz + Vector2(sx_f, 0.0), Vector2(1.45, 4.8), 0.0, gy - 0.5, gy + 7.5, false)
	for sx_m: float in [-5.8, 5.8]:
		_add_struct_box(xz + Vector2(sx_m, 0.0), Vector2(1.25, 3.2), 0.0, gy + 7.5, gy + 18.0, false)
	for sx_t: float in [-2.6, 2.6]:
		_add_struct_box(xz + Vector2(sx_t, 0.0), Vector2(1.15, 2.2), 0.0, gy + 18.0, gy + 30.2, false)
	# Rotating Wheel Hub (y = 28.0m, radius = 21.5m!) — brushed steel structural rims + slender crisp LED rings (ZERO donut bloom!)
	ferris_hub = art.node(root, Vector3(0.0, 28.0, 0.0))
	var steel_outer := _get_struct_mat("ferris_steel_out", "2d3b4c", 0.72, 0.30)
	var steel_inner := _get_struct_mat("ferris_steel_in", "3a4b5e", 0.68, 0.32)
	var led_cyan := _get_struct_mat("ferris_led_cyan", "5ef8ff", 0.12, 0.16, 1.55)
	var led_pink := _get_struct_mat("ferris_led_pink", "ff6ec8", 0.12, 0.16, 1.45)
	var rot_x := Vector3(PI * 0.5, 0.0, 0.0)
	var outer_rim := _add_torus(ferris_hub, 21.14, 21.86, 52, 10, steel_outer, Vector3.ZERO, rot_x, Vector3.ONE, 1020.0)
	var inner_rim := _add_torus(ferris_hub, 15.26, 15.74, 44, 8, steel_inner, Vector3.ZERO, rot_x, Vector3.ONE, 1020.0)
	outer_rim.name = "FerrisOuterRimSteel"
	inner_rim.name = "FerrisInnerRimSteel"
	for fz: float in [-0.36, 0.36]:
		_add_torus(ferris_hub, 21.40, 21.60, 48, 6, led_cyan, Vector3(0.0, 0.0, fz), rot_x, Vector3.ONE, 980.0)
		_add_torus(ferris_hub, 15.42, 15.58, 44, 6, led_pink, Vector3(0.0, 0.0, fz), rot_x, Vector3.ONE, 980.0)
	var axle := art.piece(ferris_hub, "tube", Vector3.ZERO, Vector3(2.4, 9.6, 2.4), "2a3846", 0.0, rot_x)
	var axle_cap := art.piece(ferris_hub, "tube", Vector3.ZERO, Vector3(1.5, 10.1, 1.5), "ffe068", 1.25, rot_x)
	for p in [axle, axle_cap]:
		p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		p.visibility_range_end = 1020.0
	for si in 5:
		var ang := float(si) * PI / 5.0
		var spoke := art.piece(ferris_hub, "box", Vector3.ZERO, Vector3(42.4, 0.24, 0.28), "b4c4d4", 0.0, Vector3(0.0, 0.0, ang))
		spoke.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		spoke.visibility_range_end = 960.0
	var gcols := ["5ef8ff", "ffe068", "ff6ec8", "68ffbe", "ff9442"]
	for gi in 10:
		var ang := float(gi) * TAU / 10.0
		var g_node := art.node(ferris_hub, Vector3(cos(ang) * 21.5, sin(ang) * 21.5, 0.0))
		var cab := GONDOLA_GLB.instantiate() as Node3D
		cab.name = "FerrisGondolaPro"
		var c_key: String = gcols[gi % gcols.size()]
		if not _gondola_trim_mats.has(c_key):
			var tm := StandardMaterial3D.new()
			tm.albedo_color = Color(c_key)
			tm.metallic = 0.14
			tm.roughness = 0.16
			tm.emission_enabled = true
			tm.emission = Color(c_key)
			tm.emission_energy_multiplier = 1.65
			_gondola_trim_mats[c_key] = tm
		var trim_mat: StandardMaterial3D = _gondola_trim_mats[c_key]
		for mn in cab.find_children("*", "MeshInstance3D", true, false):
			var mi := mn as MeshInstance3D
			if not mi or not mi.mesh: continue
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mi.visibility_range_end = 780.0
			for s in mi.mesh.get_surface_count():
				var sm := mi.mesh.surface_get_material(s)
				if sm is StandardMaterial3D and "trimcyan" in sm.resource_name.to_lower():
					mi.set_surface_override_material(s, trim_mat)
		g_node.add_child(cab)
		ferris_gondolas.append(g_node)

func _build_elevated_monorail():
	# Sleek Elevated Sky-Monorail Viaduct encircling Mirror City Central Plaza at y = +22m!
	var cy: float = world.height(Island.CITY)
	monorail_y = cy + 21.5
	monorail_center = Vector3(Island.CITY.x, monorail_y, Island.CITY.y)
	var root := art.node(self, monorail_center)
	# Architectural dark-slate box-girder viaduct + sunken maglev channel + twin razor-slim cyan edge guide rails (ZERO whiteout deck!)
	var deck_mat := _get_struct_mat("mono_deck", "273444", 0.36, 0.48)
	var bed_mat := _get_struct_mat("mono_bed", "141c26", 0.68, 0.30)
	var rail_mat := _get_struct_mat("mono_rail", "4ef2ff", 0.14, 0.16, 1.35)
	var track_ring := _add_torus(root, monorail_radius - 1.38, monorail_radius + 1.38, 56, 10, deck_mat, Vector3.ZERO, Vector3.ZERO, Vector3(1.0, 0.62, 1.0), 1100.0)
	track_ring.name = "MonorailViaductBeam"
	_add_torus(root, monorail_radius - 0.44, monorail_radius + 0.44, 56, 6, bed_mat, Vector3(0.0, 0.88, 0.0), Vector3.ZERO, Vector3(1.0, 0.14, 1.0), 950.0)
	var rail_in := _add_torus(root, monorail_radius - 1.24, monorail_radius - 1.08, 56, 6, rail_mat, Vector3(0.0, 0.48, 0.0), Vector3.ZERO, Vector3(1.0, 0.28, 1.0), 1050.0)
	var rail_out := _add_torus(root, monorail_radius + 1.08, monorail_radius + 1.24, 56, 6, rail_mat, Vector3(0.0, 0.48, 0.0), Vector3.ZERO, Vector3(1.0, 0.28, 1.0), 1050.0)
	rail_in.name = "MonorailRailInner"
	rail_out.name = "MonorailRailOuter"
	# 8 Sculpted Y-Fork Cantilevered Architectural Sky-Monorail Piers seated cleanly on Central Plaza travertine corners (ZERO road lane blocking!)
	var pylon_angles: Array[float] = [
		deg_to_rad(39.0), deg_to_rad(51.0),
		deg_to_rad(129.0), deg_to_rad(141.0),
		deg_to_rad(219.0), deg_to_rad(231.0),
		deg_to_rad(309.0), deg_to_rad(321.0),
	]
	for pi in pylon_angles.size():
		var ang: float = pylon_angles[pi]
		var px := cos(ang) * monorail_radius
		var pz := sin(ang) * monorail_radius
		var mp_inst := MONORAIL_PYLON_GLB.instantiate() as Node3D
		mp_inst.name = "MonorailPylonPro_%d" % pi
		mp_inst.position = Vector3(px, 0.0, pz)
		mp_inst.rotation.y = -ang
		for mn in mp_inst.find_children("*", "MeshInstance3D", true, false):
			var mi := mn as MeshInstance3D
			if mi:
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				mi.visibility_range_end = 860.0
		root.add_child(mp_inst)
		var py_world := Vector2(Island.CITY.x + px, Island.CITY.y + pz)
		_add_struct_box(py_world, Vector2(1.92, 1.52), -ang, world.height(py_world) - 1.2, monorail_y - 0.5, false)
	# Live Gliding 3-Car Double-Ended Maglev Sky-Monorail Train seated snug onto track channel (+0.18m, tail car reversed 180° + coupler skirts!)
	for ci in 3:
		var a := monorail_angle - float(ci) * 0.188
		var init_p := monorail_center + Vector3(cos(a) * monorail_radius, 0.18, sin(a) * monorail_radius)
		var car_root := art.node(self, init_p)
		var tang := Vector3(-sin(a), 0.0, cos(a))
		car_root.rotation.y = atan2(-tang.x, -tang.z)
		var m_inst := MONORAIL_GLB.instantiate() as Node3D
		m_inst.name = "MonorailCarPro"
		if ci == 2:
			m_inst.rotation.y = PI
		elif ci == 1:
			# Middle passenger coach: sleek bellows coupler caps & slightly shorter symmetric silhouette
			m_inst.scale = Vector3(1.0, 1.0, 0.88)
			art.piece(car_root, "box", Vector3(0.0, 1.82, -5.25), Vector3(2.35, 2.15, 0.95), "1c2634")
			art.piece(car_root, "box", Vector3(0.0, 1.82,  5.25), Vector3(2.35, 2.15, 0.95), "1c2634")
		for mn in m_inst.find_children("*", "MeshInstance3D", true, false):
			var mi := mn as MeshInstance3D
			if mi:
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				mi.visibility_range_end = 1200.0
		car_root.add_child(m_inst)
		train_cars.append(car_root)

func _build_harbor_cranes():
	# 2 Monumental Shipping Port Gantry Cranes + Corrugated ISO Stacked Containers along Mirror Harbor South Quay (clear of city streets & shops!)
	var seeds := [Island.CITY + Vector2(-92.0, 314.0), Island.CITY + Vector2(-34.0, 318.0)]
	var box_cols := ["d43e28", "1f6ea8", "d89e1c", "248c64"]
	var stack_offs := [Vector3(-9.2, 0.0, -4.2), Vector3(-12.2, 0.0, -4.2), Vector3(-10.7, 2.55, -4.2)]
	for idx in seeds.size():
		var xz := _find_open_shore(seeds[idx], 13.5)
		var gy: float = maxf(Island.SEA + 0.8, world.height(xz))
		var pos3 := Vector3(xz.x, gy, xz.y)
		crane_positions.append(pos3)
		var root := art.node(self, pos3)
		var cr_inst := CRANE_GLB.instantiate() as Node3D
		cr_inst.name = "HarborCranePro"
		for mn in cr_inst.find_children("*", "MeshInstance3D", true, false):
			var mi := mn as MeshInstance3D
			if mi:
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				mi.visibility_range_end = 920.0
		root.add_child(cr_inst)
		# Register Harbor Crane 4 portal legs + buried concrete crane-rail plinths (ZERO sloped-quay floating!) + 3 stacked shipping container colliders!
		for lx_c: float in [-5.6, 5.6]:
			for lz_c: float in [-6.0, 6.0]:
				var foot := art.piece(root, "box", Vector3(lx_c, -1.05, lz_c), Vector3(2.85, 2.35, 3.85), "444e58")
				foot.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				foot.visibility_range_end = 520.0
				_add_struct_box(xz + Vector2(lx_c, lz_c), Vector2(1.35, 1.85), 0.0, gy - 1.8, gy + 32.0, false)
		# Physically-supported 2+1 pyramid stack of corrugated ISO shipping containers seated individually on live terrain height!
		var base_c_y := maxf(Island.SEA + 0.8, world.height(xz + Vector2(-10.7, -4.2)))
		for ci in 3:
			var c_inst := CONTAINER_GLB.instantiate() as Node3D
			c_inst.name = "ShippingContainerPro"
			var coff: Vector3 = stack_offs[ci]
			c_inst.position = Vector3(coff.x, (base_c_y - gy) + coff.y, coff.z)
			_add_struct_box(xz + Vector2(coff.x, coff.z), Vector2(1.34, 3.76), 0.0, base_c_y + coff.y - 0.2, base_c_y + coff.y + 2.56, true)
			var ck: String = box_cols[(idx * 2 + ci) % box_cols.size()]
			if not _container_paint_mats.has(ck):
				var cm := StandardMaterial3D.new()
				cm.albedo_color = Color(ck)
				cm.metallic = 0.38
				cm.roughness = 0.52
				_container_paint_mats[ck] = cm
			var c_mat: StandardMaterial3D = _container_paint_mats[ck]
			for mn in c_inst.find_children("*", "MeshInstance3D", true, false):
				var mi := mn as MeshInstance3D
				if not mi or not mi.mesh: continue
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				mi.visibility_range_end = 520.0
				for s in mi.mesh.get_surface_count():
					var sm := mi.mesh.surface_get_material(s)
					if sm is StandardMaterial3D and "containerpaint" in sm.resource_name.to_lower():
						mi.set_surface_override_material(s, c_mat)
			root.add_child(c_inst)

func _on_car_roof(xz: Vector2, car_n: Node3D) -> bool:
	var dx := xz.x - car_n.position.x
	var dz := xz.y - car_n.position.z
	if dx * dx + dz * dz > 6.2 * 6.2: return false
	var yv := car_n.rotation.y
	var ca := cos(yv); var sa := sin(yv)
	var lx := dx * ca - dz * sa
	var lz := dx * sa + dz * ca
	return absf(lx) <= 1.56 and absf(lz) <= 5.45

func deck_height(xz: Vector2, alt: float) -> float:
	# Exact OBB Sky-Monorail Train Surfing atop the true car roof (cp.y + 3.37m) + viaduct beam + walkable Ferris plinth/stairs & shipping container roofs!
	if not visible: return -INF
	var best := -INF
	# Viaduct top walkway deck (y = monorail_y + 0.88)
	var m_dist := xz.distance_to(Vector2(monorail_center.x, monorail_center.z))
	if absf(m_dist - monorail_radius) <= 1.48 and alt >= monorail_y + 0.25 and alt <= monorail_y + 12.0:
		best = maxf(best, monorail_y + 0.88)
	for car_n in train_cars:
		if not is_instance_valid(car_n): continue
		var roof_y := car_n.position.y + 3.37
		if alt < roof_y - 0.65 or alt > roof_y + 12.0: continue
		if _on_car_roof(xz, car_n):
			best = maxf(best, roof_y)
	for col in struct_colliders:
		if not bool(col.walkable): continue
		var c_xz: Vector2 = col.xz
		var top_y: float = float(col.top_y)
		if alt < top_y - 0.55 or alt > top_y + 12.0: continue
		var max_r: float = float(col.bound) + 0.35
		if xz.distance_squared_to(c_xz) > max_r * max_r: continue
		var d := xz - c_xz
		var yv: float = float(col.yaw)
		var ca := cos(yv); var sa := sin(yv)
		var lx := d.x * ca - d.y * sa
		var lz := d.x * sa + d.y * ca
		if absf(lx) <= (col.half as Vector2).x + 0.15 and absf(lz) <= (col.half as Vector2).y + 0.15:
			best = maxf(best, top_y)
	return best

func tick(dt: float):
	if not game or not world: return
	visible = world.map_id == Island.MapId.PACIFIC and not game.arena.visible and not game.party.active and not (game.royale and game.royale.active)
	if not visible: return
	time += dt
	var cam_xz := Vector2(game.pos.x, game.pos.y)
	if cam_xz.distance_squared_to(Island.CITY) > 1180.0 * 1180.0:
		return
	# 1. Rotate Giant Ferris Wheel smoothly while keeping every passenger gondola upright!
	if is_instance_valid(ferris_hub):
		ferris_hub.rotation.z += dt * 0.16
		for g_node in ferris_gondolas:
			if is_instance_valid(g_node):
				g_node.rotation.z = -ferris_hub.rotation.z
	# 2. Glide 3-Car Elevated Sky-Monorail Train continuously around Mirror City & carry surfing players cleanly (including rigid-body rotational velocity ω×r!)
	var prev_pos: Array[Vector3] = []
	var prev_yaw: Array[float] = []
	for car_n in train_cars:
		prev_pos.append(car_n.position if is_instance_valid(car_n) else Vector3.ZERO)
		prev_yaw.append(car_n.rotation.y if is_instance_valid(car_n) else 0.0)
	monorail_angle = fposmod(monorail_angle + dt * 0.24, TAU)
	var surf_delta := Vector2.ZERO
	for ci in train_cars.size():
		var car_n: Node3D = train_cars[ci]
		if not is_instance_valid(car_n): continue
		var a := monorail_angle - float(ci) * 0.188
		var pos3 := monorail_center + Vector3(cos(a) * monorail_radius, 0.18, sin(a) * monorail_radius)
		var dp := pos3 - prev_pos[ci]
		var tang := Vector3(-sin(a), 0.0, cos(a))
		var new_yaw := atan2(-tang.x, -tang.z)
		if not game.driving and not game.boating and not game.climbing and game.grounded:
			var roof_y0 := prev_pos[ci].y + 3.37
			if absf(game.altitude - roof_y0) <= 0.85 and _on_car_roof(game.pos, car_n):
				var d_yaw := wrapf(new_yaw - prev_yaw[ci], -PI, PI)
				var rel: Vector2 = Vector2(game.pos) - Vector2(prev_pos[ci].x, prev_pos[ci].z)
				var rot_dp: Vector2 = rel.rotated(-d_yaw) - rel
				surf_delta = Vector2(dp.x, dp.z) + rot_dp
		car_n.position = pos3
		car_n.rotation.y = new_yaw
	if surf_delta.length_squared() > 0.000001:
		game.pos = world.slide(game.pos, surf_delta, game.altitude, 0.35)
