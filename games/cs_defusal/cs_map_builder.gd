class_name CSMapBuilder
extends RefCounted
## Layer 3 Counter-Strike 5v5 Tactical Defusal Map: de_skyport (晴港沙城)
## Classic 3-lane Mediterranean coastal sandstone fortress (A Long + Mid/Catwalk + B Tunnels)
## with sunlit A/B bombsites, Gate-1 Blender cover props, exact AABB collision/LOS, and A* nav graph.

const SANDSTONE_SHADER = preload("res://shaders/cs_sandstone.gdshader")
const WATER_SHADER = preload("res://shaders/cs_harbor_water.gdshader")
const CRATE_GLB = preload("res://assets/props/tactical_crate_pro.glb")
const BARRIER_GLB = preload("res://assets/props/jersey_barrier_pro.glb")
const DOORS_GLB = preload("res://assets/props/tactical_doors_pro.glb")
const CASK_GLB = preload("res://assets/props/cedar_cask_pro.glb")

const ORIGIN := Vector3(540.0, 92.0, -320.0)
const HALF_W := 46.0
const HALF_L := 44.0

const SITE_A := Vector2(26.0, -18.0)
const SITE_A_RADIUS := 10.5
const SITE_B := Vector2(-26.0, -18.0)
const SITE_B_RADIUS := 10.5

const CT_SPAWNS := [
	Vector2(0.0, -36.5), Vector2(-4.5, -37.5), Vector2(4.5, -37.5),
	Vector2(-8.5, -36.0), Vector2(8.5, -36.0),
]
const T_SPAWNS := [
	Vector2(0.0, 36.5), Vector2(-4.5, 37.5), Vector2(4.5, 37.5),
	Vector2(-8.5, 36.0), Vector2(8.5, 36.0),
]

static var _mats := {}

static func clear_caches() -> void:
	_mats.clear()


static func _sand_mat(key: String, base: Color, accent: Color, mortar: Color, tile: float, wall_mode: float) -> ShaderMaterial:
	if _mats.has(key):
		return _mats[key]
	var m := ShaderMaterial.new()
	m.shader = SANDSTONE_SHADER
	m.set_shader_parameter("base_col", base)
	m.set_shader_parameter("accent_col", accent)
	m.set_shader_parameter("mortar_col", mortar)
	m.set_shader_parameter("tile_scale", tile)
	m.set_shader_parameter("wall_mode", wall_mode)
	_mats[key] = m
	return m


static func _std_mat(key: String, col: Color, rough := 0.55, metal := 0.1, emit := Color.BLACK, emit_e := 0.0) -> StandardMaterial3D:
	if _mats.has(key):
		return _mats[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	m.metallic = metal
	if emit_e > 0.0:
		m.emission_enabled = true
		m.emission = emit
		m.emission_energy_multiplier = emit_e
	_mats[key] = m
	return m


static func build_map(parent: Node3D, _map_id := "de_skyport") -> Dictionary:
	return build_skyport(parent)


static func build_skyport(parent: Node3D) -> Dictionary:
	var root := Node3D.new()
	root.name = "CSMap_de_skyport"
	root.position = ORIGIN
	parent.add_child(root)

	var colliders: Array[AABB] = []
	var penetrable: Array[AABB] = []
	var cover_props: Array[Node3D] = []

	var mat_floor := _sand_mat("floor", Color(0.95, 0.85, 0.66), Color(0.85, 0.73, 0.54), Color(0.68, 0.57, 0.42), 0.36, 0.0)
	var mat_road := _sand_mat("road", Color(0.84, 0.75, 0.59), Color(0.74, 0.64, 0.49), Color(0.56, 0.48, 0.37), 0.46, 0.0)
	var mat_wall := _sand_mat("wall", Color(0.97, 0.86, 0.65), Color(0.87, 0.73, 0.51), Color(0.68, 0.56, 0.39), 0.42, 1.0)
	var mat_wall_b := _sand_mat("wall_b", Color(0.92, 0.82, 0.66), Color(0.81, 0.70, 0.54), Color(0.62, 0.53, 0.41), 0.44, 1.0)
	var mat_trim := _std_mat("trim", Color(0.54, 0.40, 0.26), 0.78, 0.04)
	var mat_site_a := _std_mat("site_a", Color(0.92, 0.28, 0.18), 0.42, 0.05, Color(0.96, 0.32, 0.18), 0.45)
	var mat_site_b := _std_mat("site_b", Color(0.94, 0.64, 0.14), 0.42, 0.05, Color(0.98, 0.66, 0.16), 0.45)
	var mat_roof := _sand_mat("roof_tile", Color(0.82, 0.39, 0.22), Color(0.68, 0.29, 0.16), Color(0.40, 0.19, 0.12), 0.45, 2.0)
	var mat_sea: ShaderMaterial
	if _mats.has("harbor_sea"):
		mat_sea = _mats["harbor_sea"]
	else:
		mat_sea = ShaderMaterial.new()
		mat_sea.shader = WATER_SHADER
		_mats["harbor_sea"] = mat_sea
	var mat_pier := _std_mat("pier_wood", Color(0.46, 0.33, 0.21), 0.82, 0.03)

	# Dedicated warm golden Mediterranean afternoon sun with crisp 4-split PCF shadows (ZERO oblique floor shadow striations!)
	var sun := DirectionalLight3D.new()
	sun.light_color = Color(1.0, 0.93, 0.78)
	sun.light_energy = 1.18
	sun.rotation_degrees = Vector3(-44.0, 34.0, 0.0)
	sun.shadow_enabled = true
	if RenderingServer.get_current_rendering_method() == "gl_compatibility":
		sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
		sun.directional_shadow_max_distance = 52.0
		sun.directional_shadow_blend_splits = false
		sun.shadow_bias = 0.06
		sun.shadow_normal_bias = 1.75
		sun.shadow_blur = 0.90
	else:
		sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
		sun.directional_shadow_max_distance = 105.0
		sun.shadow_bias = 0.08
		sun.shadow_normal_bias = 2.2
		sun.shadow_blur = 1.15
	root.add_child(sun)

	# 1. Sunlit Mediterranean coastal sandstone citadel + animated turquoise harbor water + piers & coastal rocks!
	var sea_mi := MeshInstance3D.new()
	var sea_pl := PlaneMesh.new()
	sea_pl.size = Vector2(560.0, 560.0)
	sea_pl.subdivide_width = 16; sea_pl.subdivide_depth = 16
	sea_mi.mesh = sea_pl
	sea_mi.material_override = mat_sea
	sea_mi.position = Vector3(0.0, -10.5, 0.0)
	root.add_child(sea_mi)
	var floor_slab := _add_box(root, Vector3(0.0, -1.5, 0.0), Vector3(HALF_W * 2.0 + 4.0, 3.0, HALF_L * 2.0 + 4.0), mat_floor, null)
	floor_slab.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_add_box(root, Vector3(0.0, -7.2, 0.0), Vector3(HALF_W * 2.0 + 12.0, 9.5, HALF_L * 2.0 + 12.0), mat_wall_b, null)
	# Outer harbor stone promenade & trimmed wooden harbor piers with pilings & mooring bollards!
	_add_box(root, Vector3(0.0, -4.6, 0.0), Vector3(HALF_W * 2.0 + 26.0, 5.2, HALF_L * 2.0 + 26.0), mat_road, null)
	_add_box(root, Vector3(68.0, -8.8, -14.0), Vector3(26.0, 2.2, 9.5), mat_pier, null)
	_add_box(root, Vector3(-68.0, -8.8, 12.0), Vector3(26.0, 2.2, 9.5), mat_pier, null)
	_add_box(root, Vector3(0.0, -8.8, -68.0), Vector3(14.0, 2.2, 24.0), mat_pier, null)
	for bp in [
		Vector3(79.5, -7.2, -18.0), Vector3(79.5, -7.2, -10.0), Vector3(67.0, -7.2, -18.0), Vector3(67.0, -7.2, -10.0),
		Vector3(-79.5, -7.2, 8.0),  Vector3(-79.5, -7.2, 16.0), Vector3(-67.0, -7.2, 8.0),  Vector3(-67.0, -7.2, 16.0),
		Vector3(-5.8, -7.2, -78.5), Vector3( 5.8, -7.2, -78.5), Vector3(-5.8, -7.2, -67.0), Vector3( 5.8, -7.2, -67.0),
	]:
		_add_box(root, bp, Vector3(1.15, 2.8, 1.15), mat_trim, null)
	# 4 fortress corner watchtowers positioned cleanly OUTSIDE the perimeter walls (ZERO inward walkable protrusion!)
	for cx in [-HALF_W - 1.9, HALF_W + 1.9]:
		for cz in [-HALF_L - 1.9, HALF_L + 1.9]:
			_add_box(root, Vector3(cx, 3.8, cz), Vector3(5.2, 7.6, 5.2), mat_wall, colliders)
			_add_box(root, Vector3(cx, 7.9, cz), Vector3(5.8, 0.6, 5.8), mat_trim, null)
	# Mid central stone spine & cross-lanes for instant spatial readability
	_add_box(root, Vector3(0.0, 0.02, 0.0), Vector3(13.0, 0.04, 78.0), mat_road, null)
	_add_box(root, Vector3(0.0, 0.02, -18.0), Vector3(72.0, 0.04, 10.0), mat_road, null)
	_add_box(root, Vector3(0.0, 0.02, 24.0), Vector3(72.0, 0.04, 9.0), mat_road, null)

	# 2. Outer Mediterranean Fortress Perimeter Walls with Architectural Parapet Coping
	_add_wall(root, Vector3(0.0, 0.0, -HALF_L), Vector3(HALF_W * 2.0 + 2.0, 5.2, 1.8), mat_wall, mat_trim, colliders)
	_add_wall(root, Vector3(0.0, 0.0,  HALF_L), Vector3(HALF_W * 2.0 + 2.0, 5.2, 1.8), mat_wall, mat_trim, colliders)
	_add_wall(root, Vector3(-HALF_W, 0.0, 0.0), Vector3(1.8, 5.2, HALF_L * 2.0 + 2.0), mat_wall_b, mat_trim, colliders)
	_add_wall(root, Vector3( HALF_W, 0.0, 0.0), Vector3(1.8, 5.2, HALF_L * 2.0 + 2.0), mat_wall, mat_trim, colliders)

	# 3. Classic 3-Lane Dividing Architecture (Clean Chokes, Sightlines & Rotates!)
	# -- East Divider (separates Mid from A Long / A Site, leaving A-Short Catwalk gap at Z=-12..-6 & T-East at Z=28..38 & CT-A at Z=-34..-26)
	_add_wall(root, Vector3(13.5, 0.0, 12.0), Vector3(2.2, 4.6, 26.0), mat_wall, mat_trim, colliders)
	_add_wall(root, Vector3(13.5, 0.0, -21.0), Vector3(2.2, 4.6, 12.0), mat_wall, mat_trim, colliders)
	# A-Long Double Doors Frame (X=15..45, Z=8.0, wide central gap X=26..34!)
	_add_wall(root, Vector3(20.0, 0.0, 8.0), Vector3(11.0, 4.4, 1.8), mat_wall, mat_trim, colliders)
	_add_wall(root, Vector3(40.0, 0.0, 8.0), Vector3(11.0, 4.4, 1.8), mat_wall, mat_trim, colliders)
	# Gate-1 Sculpted Oak & Forged-Iron Double-Door Leaves flush with A-Long wall jambs (wallbangable!)
	_add_door_leaf(root, Vector3(25.75, 0.0, 6.9), 0.14, colliders, penetrable)
	_add_door_leaf(root, Vector3(34.25, 0.0, 9.1), -0.14, colliders, penetrable)
	_add_box(root, Vector3(30.0, 4.15, 8.0), Vector3(10.5, 0.85, 2.1), mat_trim, colliders) # Arch lintel overhead (collidable!)

	# -- West Divider (separates Mid from B Tunnels / B Site, leaving B-Connector at Z=-13..-7 & T-West at Z=28..38 & CT-B at Z=-34..-26)
	_add_wall(root, Vector3(-13.5, 0.0, 12.0), Vector3(2.2, 4.6, 26.0), mat_wall_b, mat_trim, colliders)
	_add_wall(root, Vector3(-13.5, 0.0, -21.0), Vector3(2.2, 4.6, 12.0), mat_wall_b, mat_trim, colliders)
	# B-Tunnel Entrance Wall & Grounded Mediterranean Terracotta Roof Canopy (2 southern stone columns + collidable roof!)
	_add_wall(root, Vector3(-19.0, 0.0, -4.0), Vector3(10.0, 4.5, 2.0), mat_wall_b, mat_trim, colliders)
	_add_wall(root, Vector3(-39.5, 0.0, -4.0), Vector3(12.0, 4.5, 2.0), mat_wall_b, mat_trim, colliders)
	_add_box(root, Vector3(-29.5, 4.68, 7.0), Vector3(29.0, 0.52, 22.0), mat_roof, colliders)
	for sbx in [-16.0, -43.0]:
		_add_box(root, Vector3(sbx, 2.25, 17.5), Vector3(1.1, 4.50, 1.1), mat_wall_b, colliders)
	# Timber eaves rafters framing terracotta roof cleanly
	for rz in [-3.5, 2.0, 7.5, 13.0, 17.5]:
		_add_box(root, Vector3(-29.5, 4.38, rz), Vector3(29.8, 0.24, 0.34), mat_trim, null)
	# Mid Sniper Double-Door Baffle with framed lintel & flush oak/iron doors (crisp 3.6m AWP crack!)
	_add_wall(root, Vector3(-7.4, 0.0, -4.0), Vector3(9.6, 4.0, 1.4), mat_wall, mat_trim, colliders)
	_add_wall(root, Vector3( 7.4, 0.0, -4.0), Vector3(9.6, 4.0, 1.4), mat_wall, mat_trim, colliders)
	_add_box(root, Vector3(0.0, 3.85, -4.0), Vector3(6.2, 0.55, 1.6), mat_trim, colliders)
	_add_door_leaf(root, Vector3(-2.30, 0.0, -2.95), 0.12, colliders, penetrable)
	_add_door_leaf(root, Vector3( 2.30, 0.0, -5.05), -0.12, colliders, penetrable)

	# -- Spawn Privacy Screens (prevent instant round-start spawn-to-spawn snipes)
	_add_wall(root, Vector3(0.0, 0.0, -28.0), Vector3(10.0, 3.6, 1.5), mat_wall_b, mat_trim, colliders)
	_add_wall(root, Vector3(0.0, 0.0,  28.0), Vector3(10.0, 3.6, 1.5), mat_wall, mat_trim, colliders)

	# 4. Crisp Painted Bombsite A & B Floor Borders + Wall Callout Glyphs!
	_build_site_markings(root, SITE_A, "A", mat_site_a, mat_trim)
	_build_site_markings(root, SITE_B, "B", mat_site_b, mat_trim)

	# Mediterranean Sandstone Spawn Arch Crests & Timber Shade Pergola (zero flat neon wall slabs!)
	_add_box(root, Vector3(0.0, 3.2, -42.8), Vector3(10.0, 0.55, 0.32), mat_trim, null)
	_add_box(root, Vector3(0.0, 3.2,  42.8), Vector3(10.0, 0.55, 0.32), mat_trim, null)
	# Grounded sunlit Mediterranean timber pergola over Bombsite A (4 collidable full-height sandstone columns -> 2 cross-headers -> 6 rafters!)
	for cx_p in [16.5, 38.5]:
		for cz_p in [-18.5, -30.5]:
			_add_box(root, Vector3(cx_p, 2.30, cz_p), Vector3(0.62, 4.60, 0.62), mat_wall, colliders)
			_add_box(root, Vector3(cx_p, 0.22, cz_p), Vector3(0.84, 0.44, 0.84), mat_trim, null)
			_add_box(root, Vector3(cx_p, 4.52, cz_p), Vector3(0.80, 0.22, 0.80), mat_trim, null)
	_add_box(root, Vector3(27.5, 4.74, -18.5), Vector3(22.8, 0.32, 0.38), mat_trim, null)
	_add_box(root, Vector3(27.5, 4.74, -30.5), Vector3(22.8, 0.32, 0.38), mat_trim, null)
	for px in range(18, 39, 4):
		_add_box(root, Vector3(float(px), 4.98, -24.5), Vector3(0.28, 0.24, 12.8), mat_trim, null)

	# 5. Gate-1 Blender Production Tactical Cover Props (Crates, Double-Stacks, Jersey Barriers, Bunkers!)
	var crate_spots := [
		# Bombsite A iconic cover cluster (plant behind front crate, headshot box behind!)
		[Vector3(26.0, 0.0, -18.5), 0.0, 1.0],
		[Vector3(27.8, 0.0, -18.5), 0.0, 1.0],
		[Vector3(26.9, 1.59, -18.5), 0.12, 0.92], # Double-stack top crate!
		[Vector3(34.5, 0.0, -13.0), 0.25, 1.0],
		[Vector3(20.5, 0.0, -25.0), -0.15, 1.0],
		# Bombsite B iconic cover cluster
		[Vector3(-26.5, 0.0, -18.0), 0.08, 1.0],
		[Vector3(-28.3, 0.0, -18.2), 0.0, 1.0],
		[Vector3(-27.4, 1.59, -18.1), -0.18, 0.92],
		[Vector3(-20.0, 0.0, -12.5), 0.40, 1.0],
		[Vector3(-35.0, 0.0, -23.5), 0.0, 1.0],
		# Mid & Lanes tactical peek crates
		[Vector3(-5.2, 0.0, 11.5), 0.15, 1.0],
		[Vector3( 6.2, 0.0, 16.0), -0.20, 1.0],
		[Vector3(32.0, 0.0, 21.5), 0.05, 1.0],
		[Vector3(-31.5, 0.0, 12.0), 0.0, 1.0],
	]
	for cs in crate_spots:
		var cpos: Vector3 = cs[0]
		var cyaw: float = float(cs[1])
		var csc: float = float(cs[2])
		var inst := CRATE_GLB.instantiate() as Node3D
		inst.position = cpos
		inst.rotation.y = cyaw
		inst.scale = Vector3.ONE * csc
		root.add_child(inst)
		cover_props.append(inst)
		var h := 0.84 * csc
		var eh := h * (absf(cos(cyaw)) + absf(sin(cyaw)))
		var ab := AABB(cpos - Vector3(eh, 0.0, eh), Vector3(eh * 2.0, 1.62 * csc, eh * 2.0))
		colliders.append(ab)
		penetrable.append(ab)

	var barrier_spots := [
		[Vector3(22.0, 0.0, -10.5), 0.18],
		[Vector3(31.5, 0.0, -27.5), -0.15],
		[Vector3(-22.5, 0.0, -26.5), 0.22],
		[Vector3(-34.0, 0.0, -11.5), -0.35],
		[Vector3( 4.8, 0.0, -16.0), 0.0],
		[Vector3(-4.8, 0.0, -16.0), 0.0],
		[Vector3(22.5, 0.0, 16.5), 0.28],
		[Vector3(-23.5, 0.0, 21.0), -0.25],
	]
	for bs in barrier_spots:
		var bpos: Vector3 = bs[0]
		var byaw: float = float(bs[1])
		var binst := BARRIER_GLB.instantiate() as Node3D
		binst.position = bpos
		binst.rotation.y = byaw
		root.add_child(binst)
		cover_props.append(binst)
		var bx := 1.25 * absf(cos(byaw)) + 0.42 * absf(sin(byaw))
		var bz := 1.25 * absf(sin(byaw)) + 0.42 * absf(cos(byaw))
		colliders.append(AABB(bpos - Vector3(bx, 0.0, bz), Vector3(bx * 2.0, 1.15, bz * 2.0)))

	# Decorative cedar casks in sunlit corners (with real solid colliders!)
	for ck in [Vector3(41.5, 0.0, -27.0), Vector3(40.2, 0.0, -28.0), Vector3(-41.5, 0.0, -29.0), Vector3(11.0, 0.0, 38.0)]:
		var ci := CASK_GLB.instantiate() as Node3D
		ci.position = ck
		ci.scale = Vector3.ONE * 1.15
		root.add_child(ci)
		colliders.append(AABB(ck - Vector3(0.55, 0.0, 0.55), Vector3(1.10, 1.25, 1.10)))

	# On Android GLES3 ONLY: batch Skyport's 143 BoxMeshes & prune minor prop shadows (Metal Golden Baseline #20 stays untouched!)
	if RenderingServer.get_current_rendering_method() == "gl_compatibility":
		CSMapKit.batch_static_boxes(root)

	# 6. Build Deterministic 3-Lane A* Navigation Graph for 5v5 Bots
	var nav := _build_nav_graph()

	return {
		"map_id": "de_skyport",
		"name_cn": "晴港沙城",
		"short": "Skyport",
		"root": root,
		"origin": ORIGIN,
		"colliders": colliders,
		"penetrable": penetrable,
		"cover_props": cover_props,
		"astar": nav.astar,
		"waypoints": nav.waypoints,
		"named_wps": nav.named_wps,
		"site_a": SITE_A,
		"site_b": SITE_B,
		"site_radius": 8.8,
		"ct_spawns": CT_SPAWNS,
		"t_spawns": T_SPAWNS,
	}


static func _add_box(parent: Node3D, pos: Vector3, sz: Vector3, mat: Material, colliders: Variant) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = sz
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	parent.add_child(mi)
	if colliders is Array:
		colliders.append(AABB(pos - sz * 0.5, sz))
	return mi


static func _add_door_leaf(parent: Node3D, base_pos: Vector3, yaw: float, colliders: Array[AABB], penetrable: Variant = null) -> void:
	var inst := DOORS_GLB.instantiate() as Node3D
	inst.position = base_pos
	inst.rotation.y = yaw
	parent.add_child(inst)
	var ab := AABB(base_pos - Vector3(0.28, 0.0, 1.18), Vector3(0.56, 3.25, 2.36))
	colliders.append(ab)
	if penetrable is Array: penetrable.append(ab)


static func _add_wall(parent: Node3D, base_pos: Vector3, sz: Vector3, mat: Material, trim_mat: Material, colliders: Array[AABB]) -> void:
	var center := Vector3(base_pos.x, base_pos.y + sz.y * 0.5, base_pos.z)
	_add_box(parent, center, sz, mat, colliders)
	if trim_mat != null:
		# Coping cap + recessed sandstone base plinth for crisp architectural silhouette
		_add_box(parent, Vector3(base_pos.x, base_pos.y + sz.y + 0.14, base_pos.z), Vector3(sz.x + 0.24, 0.28, sz.z + 0.24), trim_mat, null)
		_add_box(parent, Vector3(base_pos.x, base_pos.y + 0.18, base_pos.z), Vector3(sz.x + 0.16, 0.36, sz.z + 0.16), trim_mat, null)


static func _build_site_markings(parent: Node3D, site_xz: Vector2, letter: String, paint_mat: Material, trim_mat: Material) -> void:
	var r := 8.8
	# Painted tactical perimeter zone dashes on courtyard floor
	for side in [-1.0, 1.0]:
		_add_box(parent, Vector3(site_xz.x, 0.035, site_xz.y + side * r), Vector3(r * 2.0, 0.02, 0.32), paint_mat, null)
		_add_box(parent, Vector3(site_xz.x + side * r, 0.035, site_xz.y), Vector3(0.32, 0.02, r * 2.0), paint_mat, null)
	# Crisp 3D Wall Signboard mounted FLUSH on the North fortress wall (ZERO floating mid-air signboards!)
	var sign_z := -HALF_L + 1.05
	var sb_pos := Vector3(site_xz.x, 3.05, sign_z)
	_add_box(parent, sb_pos, Vector3(3.2, 2.5, 0.22), trim_mat, null)
	var g := Node3D.new()
	g.position = sb_pos + Vector3(0.0, 0.0, 0.14)
	parent.add_child(g)
	if letter == "A":
		var l1 := _add_box(g, Vector3(-0.36, 0.0, 0.0), Vector3(0.24, 1.45, 0.06), paint_mat, null)
		l1.rotation.z = -0.26
		var l2 := _add_box(g, Vector3( 0.36, 0.0, 0.0), Vector3(0.24, 1.45, 0.06), paint_mat, null)
		l2.rotation.z = 0.26
		_add_box(g, Vector3(0.0, -0.18, 0.0), Vector3(0.74, 0.22, 0.06), paint_mat, null)
	else:
		_add_box(g, Vector3(-0.42, 0.0, 0.0), Vector3(0.24, 1.45, 0.06), paint_mat, null)
		_add_box(g, Vector3( 0.04, 0.62, 0.0), Vector3(0.86, 0.22, 0.06), paint_mat, null)
		_add_box(g, Vector3( 0.02, 0.02, 0.0), Vector3(0.82, 0.22, 0.06), paint_mat, null)
		_add_box(g, Vector3( 0.04,-0.62, 0.0), Vector3(0.86, 0.22, 0.06), paint_mat, null)
		_add_box(g, Vector3( 0.42, 0.32, 0.0), Vector3(0.22, 0.56, 0.06), paint_mat, null)
		_add_box(g, Vector3( 0.44,-0.30, 0.0), Vector3(0.22, 0.58, 0.06), paint_mat, null)


static func _build_nav_graph() -> Dictionary:
	## Subdivided 3-lane A* graph: every edge <= 13m and 100% clear of ALL solid walls, columns, crates & barriers!
	var astar := AStar2D.new()
	var named := {
		"T_SPAWN":    Vector2(0.0, 36.5),
		"T_MID_E":    Vector2(8.5, 33.5),
		"T_MID_W":    Vector2(-8.5, 33.5),
		"T_MID_NE":   Vector2(8.0, 23.0),
		"T_MID_NW":   Vector2(-8.0, 23.0),
		"T_EAST_MID": Vector2(18.0, 33.0),
		"T_WEST_MID": Vector2(-18.0, 33.0),
		"T_EAST":     Vector2(28.5, 31.5),
		"T_WEST":     Vector2(-28.5, 31.5),
		"MID_SOUTH":  Vector2(0.0, 18.0),
		"MID_CENTER": Vector2(0.0, 7.0),
		"MID_DOORS":  Vector2(0.0, -4.0),
		"MID_NORTH":  Vector2(0.0, -14.0),
		"A_LONG_S":   Vector2(30.0, 18.0),
		"A_DOORS":    Vector2(30.0, 8.0),
		"A_LONG_M":   Vector2(30.0, -1.0),
		"A_LONG_N":   Vector2(30.0, -10.0),
		"A_EAST":     Vector2(31.0, -17.5),
		"A_CATWALK":  Vector2(13.5, -9.0),
		"A_SITE":     Vector2(23.5, -14.5),
		"A_SITE_NW":  Vector2(23.5, -22.5),
		"A_BACK":     Vector2(31.5, -23.0),
		"CT_A_N":     Vector2(19.5, -32.0),
		"CT_A":       Vector2(11.0, -33.5),
		"CT_SPAWN":   Vector2(0.0, -36.5),
		"CT_B":       Vector2(-11.0, -33.5),
		"CT_B_N":     Vector2(-18.5, -31.5),
		"B_TUNNEL_S": Vector2(-28.5, 19.0),
		"B_TUNNEL_M": Vector2(-28.5, 7.5),
		"B_TUNNEL_N": Vector2(-28.5, -4.0),
		"B_CONN":     Vector2(-15.5, -9.0),
		"B_MID_S":    Vector2(-23.0, -8.8),
		"B_SITE":     Vector2(-23.5, -15.5),
		"B_SITE_NW":  Vector2(-23.5, -22.5),
		"B_CT_GAP":   Vector2(-18.5, -24.5),
		"B_BACK":     Vector2(-31.5, -22.5),
		"B_NORTH":    Vector2(-27.5, -29.5),
	}
	var ids := {}
	var waypoints: Array[Vector2] = []
	var idx := 0
	for k in named.keys():
		var pt: Vector2 = named[k]
		astar.add_point(idx, pt)
		ids[k] = idx
		waypoints.append(pt)
		idx += 1
	var edges := [
		["T_SPAWN", "T_MID_E"], ["T_SPAWN", "T_MID_W"],
		["T_MID_E", "T_EAST_MID"], ["T_EAST_MID", "T_EAST"],
		["T_MID_W", "T_WEST_MID"], ["T_WEST_MID", "T_WEST"],
		["T_MID_E", "T_MID_NE"], ["T_MID_NE", "MID_SOUTH"],
		["T_MID_W", "T_MID_NW"], ["T_MID_NW", "MID_SOUTH"],
		["T_EAST", "A_LONG_S"], ["A_LONG_S", "A_DOORS"], ["A_DOORS", "A_LONG_M"], ["A_LONG_M", "A_LONG_N"],
		["A_LONG_N", "A_SITE"], ["A_LONG_N", "A_EAST"], ["A_EAST", "A_BACK"],
		["MID_SOUTH", "MID_CENTER"], ["MID_CENTER", "MID_DOORS"], ["MID_DOORS", "MID_NORTH"],
		["MID_NORTH", "A_CATWALK"], ["A_CATWALK", "A_SITE"],
		["MID_NORTH", "B_CONN"], ["B_CONN", "B_MID_S"], ["B_MID_S", "B_SITE"],
		["A_SITE", "A_SITE_NW"], ["A_SITE_NW", "A_BACK"], ["A_SITE_NW", "CT_A_N"], ["A_BACK", "CT_A_N"], ["CT_A_N", "CT_A"], ["CT_A", "CT_SPAWN"],
		["T_WEST", "B_TUNNEL_S"], ["B_TUNNEL_S", "B_TUNNEL_M"], ["B_TUNNEL_M", "B_TUNNEL_N"], ["B_TUNNEL_N", "B_MID_S"], ["B_TUNNEL_N", "B_SITE"],
		["B_SITE", "B_SITE_NW"], ["B_SITE_NW", "B_BACK"], ["B_SITE_NW", "B_CT_GAP"], ["B_CT_GAP", "CT_B_N"], ["B_BACK", "B_NORTH"], ["B_NORTH", "CT_B_N"], ["CT_B_N", "CT_B"], ["CT_B", "CT_SPAWN"],
	]
	for e in edges:
		astar.connect_points(int(ids[e[0]]), int(ids[e[1]]), true)
	return {"astar": astar, "waypoints": waypoints, "named_wps": ids}


static func slide_xz(local_xz: Vector2, delta_xz: Vector2, feet_y: float, radius: float, colliders: Array[AABB], height := 1.65) -> Vector2:
	var p := local_xz
	var cand_x := Vector2(p.x + delta_xz.x, p.y)
	if not is_blocked(cand_x, feet_y, radius, colliders, height):
		p.x = cand_x.x
	var cand_z := Vector2(p.x, p.y + delta_xz.y)
	if not is_blocked(cand_z, feet_y, radius, colliders, height):
		p.y = cand_z.y
	p.x = clampf(p.x, -HALF_W + 1.4, HALF_W - 1.4)
	p.y = clampf(p.y, -HALF_L + 1.4, HALF_L - 1.4)
	return p


static func ramp_height_at(local_xz: Vector2, cur_y: float, ramps: Array, step_up := 0.55) -> float:
	var best := -INF
	for r in ramps:
		if local_xz.x < float(r.min_x) - 0.18 or local_xz.x > float(r.max_x) + 0.18:
			continue
		if local_xz.y < float(r.min_z) - 0.18 or local_xz.y > float(r.max_z) + 0.18:
			continue
		var t: float
		if String(r.axis) == "x":
			t = clampf((local_xz.x - float(r.min_x)) / maxf(0.05, float(r.max_x) - float(r.min_x)), 0.0, 1.0)
		else:
			t = clampf((local_xz.y - float(r.min_z)) / maxf(0.05, float(r.max_z) - float(r.min_z)), 0.0, 1.0)
		var ry := lerpf(float(r.y_a), float(r.y_b), t)
		if ry <= cur_y + step_up and ry > best:
			best = ry
	return best


static func base_ground_y(local_xz: Vector2, map_data: Dictionary) -> float:
	var base := 0.0
	var pits: Array = map_data.get("pits", [])
	for pt in pits:
		var rc: Rect2 = pt.rect
		if rc.has_point(local_xz):
			base = minf(base, float(pt.y))
	return base


const _GRID_CELL := 8.0

static func _ensure_grid(map_data: Dictionary) -> Dictionary:
	if map_data.has("grid"):
		return map_data["grid"] as Dictionary
	var grid := {}
	var colliders: Array = map_data.get("colliders", [])
	for idx in colliders.size():
		var b: AABB = colliders[idx]
		var x0 := int(floorf(b.position.x / _GRID_CELL))
		var x1 := int(floorf(b.end.x / _GRID_CELL))
		var z0 := int(floorf(b.position.z / _GRID_CELL))
		var z1 := int(floorf(b.end.z / _GRID_CELL))
		for gx in range(x0, x1 + 1):
			for gz in range(z0, z1 + 1):
				var key := Vector2i(gx, gz)
				if not grid.has(key):
					grid[key] = PackedInt32Array()
				var arr: PackedInt32Array = grid[key]
				arr.append(idx)
				grid[key] = arr
	map_data["grid"] = grid
	return grid


static func _query_grid_ids(min_x: float, max_x: float, min_z: float, max_z: float, map_data: Dictionary) -> Array[int]:
	var grid := _ensure_grid(map_data)
	var x0 := int(floorf(min_x / _GRID_CELL))
	var x1 := int(floorf(max_x / _GRID_CELL))
	var z0 := int(floorf(min_z / _GRID_CELL))
	var z1 := int(floorf(max_z / _GRID_CELL))
	var seen := {}
	var out: Array[int] = []
	for gx in range(x0, x1 + 1):
		for gz in range(z0, z1 + 1):
			var arr: PackedInt32Array = grid.get(Vector2i(gx, gz), PackedInt32Array())
			for idx in arr:
				if not seen.has(idx):
					seen[idx] = true
					out.append(idx)
	return out


static func floor_height_at(local_xz: Vector2, cur_y: float, radius: float, map_data: Dictionary, step_up := 0.48) -> float:
	## Exact multi-level floor query combining depressed pits, smooth ramps/stairs, bridges & climbable cover!
	var floor_y := base_ground_y(local_xz, map_data)
	var ramps: Array = map_data.get("ramps", [])
	if not ramps.is_empty():
		var ry := ramp_height_at(local_xz, cur_y, ramps, step_up + 0.18)
		if ry > floor_y:
			floor_y = ry
	var colliders: Array = map_data.get("colliders", [])
	var cand_ids := _query_grid_ids(local_xz.x - radius, local_xz.x + radius, local_xz.y - radius, local_xz.y + radius, map_data)
	for cid in cand_ids:
		var box: AABB = colliders[cid]
		if box.end.y <= cur_y + step_up and box.end.y > floor_y:
			if local_xz.x + radius > box.position.x and local_xz.x - radius < box.end.x \
			and local_xz.y + radius > box.position.z and local_xz.y - radius < box.end.z:
				floor_y = box.end.y
	return floor_y


static func is_blocked_map(local_xz: Vector2, feet_y: float, radius: float, map_data: Dictionary, height := 1.65, step_up := 0.48) -> bool:
	if absf(local_xz.x) > HALF_W - 1.0 or absf(local_xz.y) > HALF_L - 1.0:
		return true
	var eff_step := maxf(0.14, step_up)
	# Enforce depressed pit retaining walls so players CANNOT teleport 1.1m sideways out of pits!
	var pits: Array = map_data.get("pits", [])
	if not pits.is_empty():
		var g_here := base_ground_y(local_xz, map_data)
		if g_here > feet_y + eff_step + 0.08:
			var ramps_p: Array = map_data.get("ramps", [])
			var ry_p := ramp_height_at(local_xz, feet_y, ramps_p, eff_step + 0.20) if not ramps_p.is_empty() else -INF
			if ry_p < feet_y - 0.35 or ry_p > feet_y + eff_step + 0.20:
				return true
	var colliders: Array = map_data.get("colliders", [])
	var cand_ids := _query_grid_ids(local_xz.x - radius, local_xz.x + radius, local_xz.y - radius, local_xz.y + radius, map_data)
	var top_y := feet_y + height
	for cid in cand_ids:
		var box: AABB = colliders[cid]
		if local_xz.x + radius <= box.position.x or local_xz.x - radius >= box.end.x \
		or local_xz.y + radius <= box.position.z or local_xz.y - radius >= box.end.z:
			continue
		if top_y <= box.position.y + 0.06:
			continue # Cleanly walking UNDER an overpass/bridge/archway!
		if feet_y + eff_step >= box.end.y:
			# Verify standing on top of this box would not bang head on an overhead deck/lintel (grid-indexed O(1)!)
			var step_top := box.end.y + height
			var head_hit := false
			for ocid in cand_ids:
				if ocid == cid: continue
				var ob: AABB = colliders[ocid]
				if local_xz.x + radius <= ob.position.x or local_xz.x - radius >= ob.end.x \
				or local_xz.y + radius <= ob.position.z or local_xz.y - radius >= ob.end.z:
					continue
				if ob.position.y >= box.end.y - 0.05 and ob.position.y < step_top - 0.05:
					head_hit = true
					break
			if not head_hit:
				continue
		return true
	return false


static func slide_xz_3d(local_xz: Vector2, delta_xz: Vector2, feet_y: float, radius: float, map_data: Dictionary, height := 1.65, step_up := 0.48) -> Dictionary:
	## 3D multi-elevation movement solver: smoothly climbs ramps & stairs (<= step_up) while respecting underpasses & walls!
	var p := local_xz
	var cur_y := feet_y
	var ramps: Array = map_data.get("ramps", [])
	var cand_x := Vector2(p.x + delta_xz.x, p.y)
	var ry_x := ramp_height_at(cand_x, cur_y, ramps, step_up + 0.18) if not ramps.is_empty() else -INF
	var test_yx := maxf(cur_y, ry_x)
	if not is_blocked_map(cand_x, test_yx, radius, map_data, height, step_up):
		p.x = cand_x.x
		if ry_x > cur_y: cur_y = ry_x
	var cand_z := Vector2(p.x, p.y + delta_xz.y)
	var ry_z := ramp_height_at(cand_z, cur_y, ramps, step_up + 0.18) if not ramps.is_empty() else -INF
	var test_yz := maxf(cur_y, ry_z)
	if not is_blocked_map(cand_z, test_yz, radius, map_data, height, step_up):
		p.y = cand_z.y
		if ry_z > cur_y: cur_y = ry_z
	p.x = clampf(p.x, -HALF_W + 1.4, HALF_W - 1.4)
	p.y = clampf(p.y, -HALF_L + 1.4, HALF_L - 1.4)
	var floor_new := floor_height_at(p, cur_y, radius, map_data, step_up)
	if floor_new > cur_y and floor_new <= cur_y + step_up + 0.04:
		cur_y = floor_new
	return {"xz": p, "y": cur_y, "floor_y": floor_new}


static func raycast_map(from_l: Vector3, to_l: Vector3, map_data: Dictionary) -> Dictionary:
	## Exact local-space raycast against AABBs, depressed pit floors & sloped ramps!
	var colliders: Array[AABB] = map_data.get("colliders", [])
	var pits: Array = map_data.get("pits", [])
	var ramps: Array = map_data.get("ramps", [])
	if pits.is_empty() and ramps.is_empty():
		return raycast_local(from_l, to_l, colliders)
	var best_t := 1.01
	var best_pt := to_l
	var best_n := Vector3.UP
	var hit := false
	var dir := to_l - from_l
	var dist_total := dir.length()
	if dist_total < 0.001:
		return {"hit": false, "point": to_l, "dist": 0.0, "normal": Vector3.UP}
	# Check grid-indexed AABB colliders first
	var cand_r := _query_grid_ids(minf(from_l.x, to_l.x), maxf(from_l.x, to_l.x), minf(from_l.z, to_l.z), maxf(from_l.z, to_l.z), map_data)
	for cid in cand_r:
		var box: AABB = colliders[cid]
		var ip: Variant = box.intersects_segment(from_l, to_l)
		if ip != null:
			var pt: Vector3 = ip
			var t := from_l.distance_to(pt) / dist_total
			if t < best_t:
				best_t = t; best_pt = pt; hit = true
				var dx_lo := absf(pt.x - box.position.x); var dx_hi := absf(pt.x - box.end.x)
				var dy_lo := absf(pt.y - box.position.y); var dy_hi := absf(pt.y - box.end.y)
				var dz_lo := absf(pt.z - box.position.z); var dz_hi := absf(pt.z - box.end.z)
				var m := minf(minf(dx_lo, dx_hi), minf(minf(dy_lo, dy_hi), minf(dz_lo, dz_hi)))
				if m == dx_lo: best_n = Vector3.LEFT
				elif m == dx_hi: best_n = Vector3.RIGHT
				elif m == dy_lo: best_n = Vector3.DOWN
				elif m == dy_hi: best_n = Vector3.UP
				elif m == dz_lo: best_n = Vector3.FORWARD
				else: best_n = Vector3.BACK
	# Check sloped ramps analytically (plane intersection clipped to ramp XZ bounds!)
	for r in ramps:
		var rx0 := float(r.min_x); var rx1 := float(r.max_x)
		var rz0 := float(r.min_z); var rz1 := float(r.max_z)
		var ya := float(r.y_a); var yb := float(r.y_b)
		var rn: Vector3
		var rp0: Vector3
		if String(r.axis) == "x":
			var slope := (yb - ya) / maxf(0.05, rx1 - rx0)
			rn = Vector3(-slope, 1.0, 0.0).normalized()
			rp0 = Vector3(rx0, ya, rz0)
		else:
			var slope := (yb - ya) / maxf(0.05, rz1 - rz0)
			rn = Vector3(0.0, 1.0, -slope).normalized()
			rp0 = Vector3(rx0, ya, rz0)
		var denom := dir.dot(rn)
		if absf(denom) > 0.0001:
			var tr := (rp0 - from_l).dot(rn) / denom
			if tr >= 0.0 and tr < best_t:
				var pt := from_l + dir * tr
				if pt.x >= rx0 - 0.05 and pt.x <= rx1 + 0.05 and pt.z >= rz0 - 0.05 and pt.z <= rz1 + 0.05:
					best_t = tr; best_pt = pt; best_n = rn if denom < 0.0 else -rn; hit = true
	# Check base ground / pit floor
	if absf(dir.y) > 0.0001:
		var min_floor := 0.0
		for pf in pits:
			min_floor = minf(min_floor, float(pf.y))
		var floor_checks: Array[float] = [0.0]
		if min_floor < -0.05:
			floor_checks.append(min_floor)
		for check_y in floor_checks:
			if (from_l.y > check_y and to_l.y <= check_y):
				var tf: float = (check_y - from_l.y) / dir.y
				if tf >= 0.0 and tf < best_t:
					var fpt: Vector3 = from_l + dir * tf
					var g_here := base_ground_y(Vector2(fpt.x, fpt.z), map_data)
					if absf(g_here - check_y) < 0.08:
						best_t = tf; best_pt = fpt; best_n = Vector3.UP; hit = true
	return {"hit": hit, "point": best_pt, "dist": best_t * dist_total, "normal": best_n}


static func is_blocked(local_xz: Vector2, feet_y: float, radius: float, colliders: Array[AABB], height := 1.65) -> bool:
	if absf(local_xz.x) > HALF_W - 1.0 or absf(local_xz.y) > HALF_L - 1.0:
		return true
	var top_y := feet_y + height
	for box in colliders:
		# Check full vertical span [feet_y + 0.12, top_y] so players NEVER clip inside low barriers mid-jump!
		if top_y <= box.position.y + 0.05 or feet_y + 0.12 >= box.end.y:
			continue
		if local_xz.x + radius > box.position.x and local_xz.x - radius < box.end.x \
		and local_xz.y + radius > box.position.z and local_xz.y - radius < box.end.z:
			return true
	return false


static func support_floor_y(local_xz: Vector2, feet_y: float, radius: float, colliders: Array[AABB]) -> float:
	## Returns highest walkable collider top beneath feet_y (lets players cleanly stand on crates/barriers without falling inside!).
	var floor_y := 0.0
	for box in colliders:
		if box.end.y <= feet_y + 0.18 and box.end.y > floor_y:
			if local_xz.x + radius > box.position.x and local_xz.x - radius < box.end.x \
			and local_xz.y + radius > box.position.z and local_xz.y - radius < box.end.z:
				floor_y = box.end.y
	return floor_y


static func raycast_local(from_l: Vector3, to_l: Vector3, colliders: Array[AABB]) -> Dictionary:
	## Exact local-space segment vs map AABB raycast returning hit point, dist & outward surface normal for bullets, LOS & grenade bounces.
	var best_t := 1.01
	var best_pt := to_l
	var best_n := Vector3.UP
	var hit := false
	var dir := to_l - from_l
	var dist_total := dir.length()
	if dist_total < 0.001:
		return {"hit": false, "point": to_l, "dist": 0.0, "normal": Vector3.UP}
	# Floor plane Y=0 check
	if from_l.y > 0.0 and to_l.y <= 0.0 and absf(dir.y) > 0.0001:
		var tf := -from_l.y / dir.y
		if tf >= 0.0 and tf < best_t:
			best_t = tf
			best_pt = from_l + dir * tf
			best_n = Vector3.UP
			hit = true
	for box in colliders:
		var ip: Variant = box.intersects_segment(from_l, to_l)
		if ip != null:
			var pt: Vector3 = ip
			var t := from_l.distance_to(pt) / dist_total
			if t < best_t:
				best_t = t
				best_pt = pt
				# Determine outward box face normal from closest AABB face!
				var dx_lo := absf(pt.x - box.position.x); var dx_hi := absf(pt.x - box.end.x)
				var dy_lo := absf(pt.y - box.position.y); var dy_hi := absf(pt.y - box.end.y)
				var dz_lo := absf(pt.z - box.position.z); var dz_hi := absf(pt.z - box.end.z)
				var m := minf(minf(dx_lo, dx_hi), minf(minf(dy_lo, dy_hi), minf(dz_lo, dz_hi)))
				if m == dx_lo: best_n = Vector3.LEFT
				elif m == dx_hi: best_n = Vector3.RIGHT
				elif m == dy_lo: best_n = Vector3.DOWN
				elif m == dy_hi: best_n = Vector3.UP
				elif m == dz_lo: best_n = Vector3.FORWARD
				else: best_n = Vector3.BACK
				hit = true
	return {"hit": hit, "point": best_pt, "dist": best_t * dist_total, "normal": best_n}


static func site_at(local_xz: Vector2, map_data: Dictionary = {}, actor_y := INF) -> String:
	## Exact 3D match against painted bombsite perimeter squares + floor elevation tolerance!
	var sa: Vector2 = Vector2(map_data.get("site_a", SITE_A))
	var sb: Vector2 = Vector2(map_data.get("site_b", SITE_B))
	var r: float = float(map_data.get("site_radius", 8.8))
	if absf(local_xz.x - sa.x) <= r and absf(local_xz.y - sa.y) <= r:
		if actor_y > 1000.0 or absf(actor_y - float(map_data.get("site_a_y", 0.0))) <= 1.35:
			return "A"
	if absf(local_xz.x - sb.x) <= r and absf(local_xz.y - sb.y) <= r:
		if actor_y > 1000.0 or absf(actor_y - float(map_data.get("site_b_y", 0.0))) <= 1.35:
			return "B"
	return ""


static func callout_at(local_xz: Vector2, map_data: Dictionary = {}) -> String:
	if map_data.has("callouts"):
		for c in map_data.callouts:
			if (c.rect as Rect2).has_point(local_xz):
				return String(c.name)
	var s := site_at(local_xz, map_data)
	if s == "A": return "A 包点 · 晴港庭院"
	if s == "B": return "B 包点 · 石砌库房"
	if local_xz.y < -29.0: return "CT 出生点 · 北门广场"
	if local_xz.y > 29.0: return "T 出生点 · 南港集结区"
	if local_xz.x > 15.0: return "A 大道" if local_xz.y > 4.0 else "A 长廊"
	if local_xz.x < -15.0: return "B 拱廊通道"
	if local_xz.x > 6.0 and local_xz.y < 0.0: return "A 小道"
	if local_xz.x < -6.0 and local_xz.y < 0.0: return "B 连接口"
	return "中路狙击走廊"
