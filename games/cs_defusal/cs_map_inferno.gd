class_name CSMapInferno
extends RefCounted
## Layer 3 Rebuilt Competitive Multi-Elevation Classic Map: de_inferno (炼狱小镇)
## Tightened 7.2m Cobblestone Banana + B-Entry Stone Archway Choke (1 smoke seals completely!),
## Relocated A Pit cleanly to NE back-flank (ZERO overlap with A Apts!), AStar3D one-way Apts drop +
## Arch->Library A-wrap, Secondary B Retake Ruins lane, grounded Cafe Patio, realistic fountain water,
## Tuscan Wine-Barrel Cart + iron lantern posts, ZERO floating cables / clipping lanterns / neon planks!

const HALF_W := CSMapBuilder.HALF_W
const HALF_L := CSMapBuilder.HALF_L


static func _tone_down_fountain_water(fountain_node: Node3D) -> void:
	## Replaces overly glossy neon-cyan fountain water mesh with realistic translucent dark-teal reflection!
	var wmat := StandardMaterial3D.new()
	wmat.albedo_color = Color(0.16, 0.34, 0.38, 0.86)
	wmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	wmat.roughness = 0.14
	wmat.metallic = 0.12
	for mn in fountain_node.find_children("*", "MeshInstance3D", true, false):
		var mi := mn as MeshInstance3D
		if not mi or not mi.mesh: continue
		for s in mi.mesh.get_surface_count():
			var sm := mi.mesh.surface_get_material(s)
			if sm is StandardMaterial3D:
				var c: Color = (sm as StandardMaterial3D).albedo_color
				var nm := sm.resource_name.to_lower()
				if "water" in nm or "aqua" in nm or "cyan" in nm or (c.b > 0.55 and c.g > 0.45 and c.r < 0.35):
					mi.set_surface_override_material(s, wmat)


static func build(parent: Node3D) -> Dictionary:
	var root := Node3D.new()
	root.name = "CSMap_de_inferno"
	root.position = CSMapBuilder.ORIGIN
	parent.add_child(root)

	var colliders: Array[AABB] = []
	var penetrable: Array[AABB] = []
	var cover_props: Array[Node3D] = []
	var ramps: Array = []
	var pits: Array = []

	var m_cobble := CSMapKit.arch_mat("in_cobble", Color(0.60, 0.54, 0.47), Color(0.47, 0.42, 0.37), Color(0.30, 0.27, 0.24), 0.58, 3.0, 0.74, 0.52, "concrete")
	var m_plaza  := CSMapKit.arch_mat("in_plaza",  Color(0.76, 0.78, 0.80), Color(0.66, 0.68, 0.71), Color(0.42, 0.44, 0.48), 0.46, 0.0, 0.78, 0.46, "concrete")
	var m_ochre  := CSMapKit.arch_mat("in_ochre",  Color(0.88, 0.84, 0.74), Color(0.78, 0.74, 0.64), Color(0.50, 0.48, 0.44), 0.46, 1.0, 0.82, 0.48, "concrete", Color(0.52, 0.53, 0.54), 1.25)
	var m_terra  := CSMapKit.arch_mat("in_terra",  Color(0.80, 0.48, 0.40), Color(0.68, 0.38, 0.31), Color(0.44, 0.27, 0.23), 0.48, 1.0, 0.84, 0.48, "concrete", Color(0.48, 0.47, 0.46), 1.25)
	var m_sage   := CSMapKit.arch_mat("in_sage",   Color(0.68, 0.76, 0.64), Color(0.56, 0.64, 0.52), Color(0.38, 0.43, 0.36), 0.48, 1.0, 0.84, 0.48, "concrete", Color(0.50, 0.52, 0.50), 1.25)
	var m_stone  := CSMapKit.arch_mat("in_stone",  Color(0.70, 0.72, 0.74), Color(0.58, 0.60, 0.63), Color(0.36, 0.38, 0.42), 0.50, 1.0, 0.86, 0.54, "cliff")
	var m_roof   := CSMapKit.arch_mat("in_roof",   Color(0.78, 0.26, 0.16), Color(0.62, 0.19, 0.11), Color(0.36, 0.12, 0.08), 0.52, 2.0, 0.74, 0.48, "cliff")
	var m_wood   := CSMapKit.arch_mat("in_wood",   Color(0.38, 0.25, 0.16), Color(0.29, 0.19, 0.12), Color(0.18, 0.12, 0.08), 0.62, 4.0, 0.82, 0.40, "teak")
	var m_hill   := CSMapKit.arch_mat("in_hill",   Color(0.34, 0.54, 0.24), Color(0.24, 0.42, 0.17), Color(0.18, 0.30, 0.14), 0.24, 5.0, 0.90, 0.42, "grass")
	var m_trim   := CSMapKit.std_mat("in_trim", Color(0.52, 0.52, 0.50), 0.76, 0.05)
	var m_shut   := CSMapKit.std_mat("in_shut", Color(0.18, 0.40, 0.24), 0.68, 0.04)
	var m_awn_r  := CSMapKit.std_mat("in_awn_r", Color(0.66, 0.22, 0.20), 0.88, 0.02)
	var m_awn_g  := CSMapKit.std_mat("in_awn_g", Color(0.20, 0.44, 0.28), 0.88, 0.02)
	var m_site_a := CSMapKit.std_mat("in_site_a", Color(0.78, 0.22, 0.18), 0.94, 0.0)
	var m_site_b := CSMapKit.std_mat("in_site_b", Color(0.82, 0.58, 0.16), 0.94, 0.0)

	# Warm 26° Tuscan Golden-Hour Sunset Key Sun + Cool Lavender-Alpine Shadow Bounce
	CSMapKit.add_cs_lighting(root, Vector3(-26.0, 48.0, 0.0), Color(1.0, 0.84, 0.64), 2.42, Color(0.52, 0.64, 0.92))

	# 1. Cobblestone Village Ground + Relocated NE Back-Flank A Pit (-0.9m, X=34.5..44.2, Z=-32.0..-21.5 — ZERO Apts overlap!)
	CSMapKit.add_box(root, Vector3(0.0, -3.4, 0.0), Vector3(560.0, 2.0, 560.0), m_hill, null)
	CSMapKit.add_box(root, Vector3(-5.75, -1.5, 0.0), Vector3(80.5, 3.0, HALF_L * 2.0 + 4.0), m_cobble, null) # X=-46..+34.5
	CSMapKit.add_box(root, Vector3(40.2, -1.5, -39.0), Vector3(11.6, 3.0, 14.0), m_cobble, null) # North of A Pit (Z=-46..-32)
	CSMapKit.add_box(root, Vector3(40.2, -1.5,  12.25), Vector3(11.6, 3.0, 67.5), m_cobble, null) # South of A Pit (Z=-21.5..+46)
	CSMapKit.add_box(root, Vector3(39.4, -1.9, -26.8), Vector3(10.5, 2.0, 11.2), m_plaza, null)  # Pit floor Y=-0.9m!
	CSMapKit.add_box(root, Vector3(45.35, -1.5, -26.8), Vector3(1.5, 3.0, 11.2), m_cobble, null) # East rim between A Pit & perimeter wall (seals open floor gap!)
	pits.append({"rect": Rect2(34.5, -32.0, 9.8, 10.5), "y": -0.9})
	CSMapKit.add_ramp(root, 34.6, 44.2, -22.0, -18.5, -0.9, 0.0, "z", -2.0, m_plaza, m_stone, ramps, colliders)
	CSMapKit.add_ramp(root, 34.6, 44.2, -35.2, -31.8, 0.0, -0.9, "z", -2.0, m_plaza, m_stone, ramps, colliders)
	# Graveyard chest-high headglitch parapet (top Y=+0.47m so standing Pit eye +0.70m sees cleanly over, crouch +0.26m hides!)
	CSMapKit.add_box(root, Vector3(34.4, -0.15, -26.5), Vector3(0.65, 1.24, 6.2), m_stone, colliders)
	CSMapKit.add_box(root, Vector3(34.4,  0.48, -26.5), Vector3(0.76, 0.08, 6.32), m_trim, null)

	# 2. Village Perimeter Walls
	CSMapKit.add_wall(root, Vector3(0.0, 0.0, -HALF_L), Vector3(HALF_W * 2.0 + 2.0, 5.8, 1.8), m_stone, m_trim, colliders)
	CSMapKit.add_wall(root, Vector3(0.0, 0.0,  HALF_L), Vector3(HALF_W * 2.0 + 2.0, 5.8, 1.8), m_ochre, m_trim, colliders)
	CSMapKit.add_wall(root, Vector3(-HALF_W, 0.0, 0.0), Vector3(1.8, 5.8, HALF_L * 2.0 + 2.0), m_terra, m_trim, colliders)
	CSMapKit.add_wall(root, Vector3( HALF_W, 0.0, 0.0), Vector3(1.8, 5.8, HALF_L * 2.0 + 2.0), m_ochre, m_trim, colliders)

	# 3. ELEVATED BOMBSITE B PLAZA (+1.5m) + TIGHT 7.4m BANANA + B-ENTRY STONE ARCHWAY CHOKE!
	CSMapKit.add_platform(root, -44.2, -15.0, -42.5, -11.5, 1.5, 0.0, m_plaza, m_stone, m_trim, colliders)
	CSMapKit.add_ramp(root, -33.6, -26.2, -11.7, 18.0, 1.5, 0.0, "z", 0.0, m_cobble, m_stone, ramps, colliders)
	# Flanking Banana Villas (8.2m tall so balconies sit >1.3m ABOVE awnings; skip +x Mid Skybridge attachment face!)
	CSMapKit.add_building(root, Vector3(-39.6, 0.0, 6.0), Vector3(12.0, 8.2, 28.0), m_sage, m_trim, m_roof, m_shut, colliders, true, m_awn_r, "+x")
	CSMapKit.add_building(root, Vector3(-19.2, 0.0, 5.5), Vector3(14.0, 8.2, 28.0), m_terra, m_trim, m_roof, m_shut, colliders, true, m_awn_g, "-x", ["+x"])
	# B-Entry Choke Stone Wall & 5.6m Archway (replaces 20.6m wide-open plaza lip!)
	CSMapKit.add_wall(root, Vector3(-39.0, 1.5, -11.8), Vector3(10.6, 4.6, 1.8), m_stone, m_trim, colliders)
	CSMapKit.add_wall(root, Vector3(-20.4, 1.5, -11.8), Vector3(11.4, 4.6, 1.8), m_stone, m_trim, colliders)
	CSMapKit.add_arch_portal(root, Vector3(-29.9, 1.5, -11.8), 5.6, 3.8, 1.8, 0.0, m_stone, m_trim, colliders)
	# Banana Half-Wall shifted 0.8m East for clean >1.8m capsule clearance + Tuscan Wine-Barrel Cart flush to Banana slope!
	CSMapKit.add_wall(root, Vector3(-27.4, 0.90, -2.5), Vector3(2.6, 1.15, 0.85), m_stone, m_trim, colliders)
	CSMapKit.add_supply_cart_cover(root, Vector3(-32.55, 0.78, 2.2), -0.14, "tuscan", colliders, cover_props, penetrable, -0.050)
	CSMapKit.add_prop(root, CSMapKit.CASK_GLB, Vector3(-27.2, 0.35, 11.0), 0.2, Vector3.ONE * 1.12, colliders, Vector3(1.0, 1.20, 1.0), cover_props)

	# SCULPTED B SITE FOUNTAIN CENTERPIECE (realistic dark-teal water!)
	var fnt := CSMapKit.add_prop(root, CSMapKit.FOUNTAIN_GLB, Vector3(-29.5, 1.50, -24.5), 0.0, Vector3.ONE * 0.50, colliders, Vector3(4.8, 2.7, 4.8), cover_props)
	_tone_down_fountain_water(fnt)
	CSMapKit.add_crate_stack(root, Vector3(-38.5, 1.5, -26.5), 0.06, 1.0, true, true, colliders, cover_props, penetrable)
	CSMapKit.add_crate_stack(root, Vector3(-39.5, 1.5, -20.0), -0.12, 1.0, false, false, colliders, cover_props)
	CSMapKit.add_crate_stack(root, Vector3(-35.2, 1.5, -31.5), 0.14, 0.96, false, true, colliders, cover_props, penetrable) # Second Oranges cover!
	CSMapKit.add_sandbags(root, Vector3(-33.5, 1.5, -33.5), 0.35, colliders)
	CSMapKit.add_prop(root, CSMapKit.CASK_GLB, Vector3(-18.2, 1.5, -21.0), 0.4, Vector3.ONE * 1.12, colliders, Vector3(0.95, 1.20, 0.95), cover_props)
	CSMapKit.add_prop(root, CSMapKit.CASK_GLB, Vector3(-17.8, 1.5, -22.2), 1.1, Vector3.ONE * 1.05, colliders, Vector3(0.90, 1.15, 0.90), cover_props)
	CSMapKit.add_prop(root, CSMapKit.BENCH_GLB, Vector3(-25.5, 1.5, -39.2), 0.0, Vector3.ONE * 1.15, colliders, Vector3(2.8, 1.0, 0.82), cover_props)
	CSMapKit.add_box(root, Vector3(-23.0, 1.5 + 0.72, -35.0), Vector3(3.6, 1.44, 1.6), m_stone, colliders)
	CSMapKit.add_box(root, Vector3(-23.0, 1.5 + 1.50, -35.0), Vector3(3.9, 0.16, 1.85), m_trim, null)
	# Church Arch + Secondary North Ruins Retake Stairs (SOLID stepped colliders!)
	CSMapKit.add_stairs(root, -15.2, -9.0, -34.5, -27.5, 1.5, 0.0, "x", 6, 0.0, m_cobble, m_trim, ramps, colliders)
	CSMapKit.add_arch_portal(root, Vector3(-14.5, 1.5, -31.0), 5.6, 3.8, 1.8, PI * 0.5, m_stone, m_trim, colliders)
	CSMapKit.add_stairs(root, -15.2, -9.0, -41.5, -37.2, 1.5, 0.0, "x", 6, 0.0, m_cobble, m_trim, ramps, colliders) # Secondary Ruins retake lane!
	CSMapKit.add_wall(root, Vector3(-15.0, 1.5, -19.5), Vector3(1.8, 4.6, 14.0), m_stone, m_trim, colliders)

	# 4. COBBLESTONE MID + ICONIC STONE ARCHWAY + BOILER + ALT-MID CAFE (skip -x face where Mid Skybridge attaches!)
	CSMapKit.add_building(root, Vector3(11.5, 0.0, 11.0), Vector3(10.0, 8.0, 18.0), m_ochre, m_trim, m_roof, m_shut, colliders, true, m_awn_r, "+x", ["-x"])
	CSMapKit.add_box(root, Vector3(-2.5, 5.65, 8.0), Vector3(19.5, 2.20, 3.8), m_ochre, null)
	CSMapKit.add_box(root, Vector3(-2.5, 4.52, 8.0), Vector3(19.5, 0.22, 4.05), m_trim, null)
	CSMapKit.add_box(root, Vector3(-2.5, 6.95, 8.0), Vector3(20.0, 0.42, 4.45), m_roof, null)
	for brx in [-5.8, -2.5, 0.8]:
		CSMapKit._add_window_unit(root, Vector3(brx, 5.65, 9.9), 0.0, m_trim, m_shut, false)
		CSMapKit._add_window_unit(root, Vector3(brx, 5.65, 6.1), PI, m_trim, m_shut, false)
	CSMapKit.add_box(root, Vector3(-11.4, 4.05, 8.0), Vector3(1.6, 0.85, 3.6), m_stone, null)
	CSMapKit.add_box(root, Vector3(  5.6, 4.05, 8.0), Vector3(1.6, 0.85, 3.6), m_stone, null)
	CSMapKit.add_arch_portal(root, Vector3(-2.5, 0.0, -18.5), 6.2, 4.2, 2.2, 0.0, m_stone, m_trim, colliders)
	CSMapKit.add_wall(root, Vector3(-10.5, 0.0, -18.5), Vector3(7.6, 5.4, 2.2), m_stone, m_trim, colliders)
	CSMapKit.add_building(root, Vector3(8.5, 0.0, -14.5), Vector3(8.0, 6.8, 7.0), m_terra, m_trim, m_roof, m_shut, colliders, true)
	# Grounded Alt-Mid Tuscan Outdoor Cafe (fixed floating Y=0.70 bug -> grounded at Y=0.0 with solid collider!)
	CSMapKit.add_prop(root, CSMapKit.BISTRO_GLB, Vector3(24.5, 0.0, 13.0), 0.25, Vector3.ONE * 1.15, colliders, Vector3(2.4, 1.15, 1.3), cover_props)
	CSMapKit.add_prop(root, CSMapKit.BISTRO_GLB, Vector3(24.5, 0.0, 7.5), -0.15, Vector3.ONE * 1.15, colliders, Vector3(2.4, 1.15, 1.3), cover_props)
	CSMapKit.add_prop(root, CSMapKit.CAFE_PATIO_GLB, Vector3(24.0, 0.0, 2.2), 0.2, Vector3.ONE * 0.92, colliders, Vector3(2.0, 1.1, 2.0), cover_props)
	CSMapKit.add_prop(root, CSMapKit.PLANTER_GLB, Vector3(19.0, 0.0, 19.0), 0.0, Vector3.ONE * 1.3, colliders, Vector3(0.95, 1.0, 0.95), cover_props)
	CSMapKit.add_prop(root, CSMapKit.CASK_GLB, Vector3(17.8, 0.0, 2.0), 0.0, Vector3.ONE * 1.15, colliders, Vector3(1.0, 1.25, 1.0), cover_props)

	# Mid Tuscan tactical cover (breaks up straight Mid bowling-alley sightline!)
	CSMapKit.add_supply_cart_cover(root, Vector3(-6.2, 0.0, 12.2), 0.16, "tuscan", colliders, cover_props, penetrable)
	# 5. ELEVATED A APARTMENTS BALCONY (+2.1m, Z=-16.0..+16.0 — 5.5m CLEAR of NE A Pit!) + BOMBSITE A + LIBRARY!
	CSMapKit.add_platform(root, 36.5, 44.5, -16.0, 16.0, 2.1, 0.0, m_wood, m_ochre, m_trim, colliders)
	CSMapKit.add_stairs(root, 36.8, 44.0, 15.8, 24.0, 2.1, 0.0, "z", 8, 0.0, m_cobble, m_trim, ramps, colliders)
	CSMapKit.add_box(root, Vector3(40.5, 2.1 + 3.4, 2.5), Vector3(8.5, 0.48, 28.0), m_roof, colliders)
	CSMapKit.add_wall(root, Vector3(36.9, 2.1, 4.5), Vector3(0.95, 3.3, 23.0), m_ochre, m_trim, colliders)
	# Balcony rail leaves north-west lip (Z=-16..-13.5) open for clean drop onto A Site/Pit!
	CSMapKit.add_wall(root, Vector3(36.9, 2.1, -10.0), Vector3(0.55, 0.95, 4.6), m_wood, m_trim, colliders)
	CSMapKit.add_interior_lamp(root, Vector3(40.5, 2.1 + 3.1, 4.0), Color(1.0, 0.80, 0.46), 1.45, 11.0)

	# Bombsite A Cover (Default Crates, Moto Library Colonnade, Safe Plant Cover!)
	CSMapKit.add_crate_stack(root, Vector3(25.5, 0.0, -22.5), 0.12, 1.0, true, true, colliders, cover_props, penetrable)
	CSMapKit.add_crate_stack(root, Vector3(27.2, 0.0, -22.2), -0.04, 1.0, false, false, colliders, cover_props)
	CSMapKit.add_crate_stack(root, Vector3(31.8, 0.0, -28.0), 0.20, 1.0, false, true, colliders, cover_props, penetrable)
	CSMapKit.add_wall(root, Vector3(14.5, 0.0, -29.5), Vector3(1.8, 4.8, 10.5), m_ochre, m_trim, colliders)
	CSMapKit.add_arch_portal(root, Vector3(15.5, 0.0, -38.5), 5.6, 3.8, 1.8, PI * 0.5, m_ochre, m_trim, colliders)
	CSMapKit.add_prop(root, CSMapKit.BENCH_GLB, Vector3(39.5, 0.0, -38.5), -0.10, Vector3.ONE * 1.15, colliders, Vector3(2.8, 1.0, 0.82), cover_props)
	CSMapKit.add_barrier(root, Vector3(0.0, 0.0, 29.0), 0.0, colliders, cover_props)
	CSMapKit.add_barrier(root, Vector3(0.0, 0.0, -31.0), 0.0, colliders, cover_props)

	var site_a := Vector2(26.0, -23.5)
	var site_b := Vector2(-29.5, -24.5)
	CSMapKit.add_site_paint(root, site_a, 0.0, 6.8, "A", m_site_a, m_trim, Vector3(26.0, 3.6, -43.0), 0.0)
	CSMapKit.add_site_paint(root, site_b, 1.5, 7.0, "B", m_site_b, m_trim, Vector3(-29.5, 4.6, -43.0), 0.0)

	# 6. TUSCAN VILLAS, BELL TOWER, CYPRESSES, IRON LANTERN POSTS (ZERO floating cables or clipping lanterns!)
	var bldgs := [
		[Vector3(-56.0, 0.0, -24.0), Vector3(16.0, 11.5, 32.0), m_ochre, m_awn_r, "+x"],
		[Vector3(-56.0, 0.0,  20.0), Vector3(16.0, 10.5, 30.0), m_sage,  m_awn_g, "+x"],
		[Vector3( 56.0, 0.0, -22.0), Vector3(16.0, 12.0, 32.0), m_terra, m_awn_g, "-x"],
		[Vector3( 56.0, 0.0,  20.0), Vector3(16.0, 11.0, 30.0), m_sage,  m_awn_r, "-x"],
		[Vector3(-22.0, 0.0, -56.0), Vector3(32.0, 13.0, 16.0), m_stone, null,    "none"],
		[Vector3( 24.0, 0.0, -56.0), Vector3(30.0, 12.5, 16.0), m_ochre, m_awn_r, "+z"],
		[Vector3(  0.0, 0.0,  56.0), Vector3(54.0, 11.5, 16.0), m_terra, m_awn_g, "-z"],
	]
	for bd in bldgs:
		CSMapKit.add_building(root, bd[0], bd[1], bd[2], m_trim, m_roof, m_shut, null, true, bd[3], bd[4])
	CSMapKit.add_building(root, Vector3(-40.0, 0.0, -56.0), Vector3(8.5, 21.0, 8.5), m_stone, m_trim, m_roof, m_shut, null, true)
	for cp in [
		[Vector3(-48.5, 0.0, -45.0), 0.3, Vector3(3.4, 7.8, 3.4)], [Vector3(-45.5, 0.0, -48.5), 1.2, Vector3(3.2, 6.8, 3.2)],
		[Vector3( 48.5, 0.0, -44.0), 2.1, Vector3(3.6, 8.2, 3.6)], [Vector3( 49.0, 0.0,  38.0), 0.8, Vector3(3.4, 7.4, 3.4)],
		[Vector3(-48.5, 0.0,  38.0), 1.5, Vector3(3.4, 7.2, 3.4)], [Vector3(  4.0, 0.0, -49.0), 2.6, Vector3(3.2, 7.0, 3.2)],
	]:
		CSMapKit.add_prop(root, CSMapKit.CYPRESS_GLB, cp[0], float(cp[1]), cp[2])
	# Grounded stone masonry planter box for B-Site Fountain Plaza cypress tree (zero tree-pasted-on-flagstones!)
	CSMapKit.add_stone_tree_bed(root, Vector3(-39.5, 1.5, -39.5), CSMapKit.CYPRESS_GLB, 3.4, m_trim, colliders, cover_props)
	for lp in [
		[Vector3(-7.5, 0.0, 14.0), 0.0],   [Vector3(5.0, 0.0, -6.0), PI],
		[Vector3(28.0, 0.0, 18.0), PI * 0.5], [Vector3(-22.0, 1.5, -14.0), 0.0],
		[Vector3( 2.0, 0.0, -37.0), 0.0],
	]:
		CSMapKit.add_iron_lamppost(root, lp[0], float(lp[1]))
	# Weathered Tuscan timber pergola over Alt-Mid Cafe ONLY (ZERO neon red/green overhead planks!)
	CSMapKit.add_shade_cloth(root, Vector3(26.5, 5.2, 10.5), Vector2(18.0, 4.0), 0.0, m_awn_g, m_trim, 0.0)
	CSMapKit.add_street_curb(root, Vector3(-11.8, 0.07, 10.0), 22.0, 0.0, m_trim)
	CSMapKit.add_street_curb(root, Vector3(  6.2, 0.07, 11.0), 18.0, 0.0, m_trim)
	CSMapKit.add_sandbags(root, Vector3(-22.2, 1.5, -14.2), 0.20, colliders)
	CSMapKit.add_prop(root, CSMapKit.SHRUB_GLB, Vector3(-41.5, 1.5, -34.0), PI * 0.5, Vector3(0.9, 1.1, 1.1))
	CSMapKit.add_prop(root, CSMapKit.SHRUB_GLB, Vector3( 36.5, 0.0, -40.5), 0.0, Vector3(1.1, 1.1, 1.1))
	CSMapKit.add_prop(root, CSMapKit.PLANTER_GLB, Vector3(-35.5, 1.5, -15.5), 0.0, Vector3.ONE * 1.35)
	CSMapKit.add_prop(root, CSMapKit.PLANTER_GLB, Vector3(-25.8, 1.5, -33.2), 0.2, Vector3.ONE * 1.35)
	# T-Spawn Tuscan courtyard planters & casks (rich visual framing in aerial & T spawn!)
	CSMapKit.add_prop(root, CSMapKit.PLANTER_GLB, Vector3(-11.5, 0.0, 41.5), 0.2, Vector3.ONE * 1.45)
	CSMapKit.add_prop(root, CSMapKit.PLANTER_GLB, Vector3( 11.5, 0.0, 41.5), -0.3, Vector3.ONE * 1.45)
	CSMapKit.add_prop(root, CSMapKit.CASK_GLB, Vector3(-16.5, 0.0, 42.0), 0.4, Vector3.ONE * 1.2)
	CSMapKit.add_prop(root, CSMapKit.CASK_GLB, Vector3( 16.5, 0.0, 42.0), 0.9, Vector3.ONE * 1.2)
	CSMapKit.add_hanging_rug(root, Vector3(-11.9, 3.0, 12.0), PI * 0.5, 2.4, 2.0, m_awn_r, m_trim)
	CSMapKit.add_hanging_rug(root, Vector3(  6.4, 3.0, 15.8), -PI * 0.5, 2.2, 1.9, m_awn_g, m_trim)
	# Wall lanterns placed strictly CLEAR of awnings (Y=2.30m or awning-free stone walls!)
	for wl in [Vector3(-26.0, 2.35, -6.0), Vector3(-33.5, 2.35, -6.0), Vector3(-11.8, 2.45, 4.0), Vector3(6.2, 2.45, 4.0), Vector3(-16.2, 4.0, -24.5), Vector3(15.6, 2.6, -29.0)]:
		CSMapKit.add_wall_lantern(root, wl, Color(1.0, 0.80, 0.44))
	CSMapKit.add_wall_ac(root, Vector3(16.6, 3.8, 14.0), PI * 0.5)
	CSMapKit.add_landscape_surround(root, true, m_hill)

	# 7. True AStar3D Navigation Graph WITH Arch->Library Wrap, Secondary B Ruins Lane & One-Way Apts Drop!
	var named := {
		"T_SPAWN":    Vector2(0.0, 36.5),
		"T_MID_W":    Vector2(-6.5, 30.0),
		"T_EAST_M":   Vector2(14.0, 34.0),
		"T_EAST":     Vector2(28.0, 31.0),
		"T_WEST_M":   Vector2(-14.0, 34.0),
		"T_WEST":     Vector2(-29.5, 26.0),
		"BANANA_S":   Vector2(-29.8, 14.0),
		"BANANA_M":   Vector2(-29.8, 2.5),
		"BANANA_N":   Vector2(-31.0, -7.5),
		"B_ENTRY":    Vector2(-29.9, -14.5),
		"B_SITE":     Vector2(-25.5, -20.2),
		"B_EAST":     Vector2(-23.8, -27.2),
		"B_BACK":     Vector2(-32.5, -35.0),
		"B_CONN":     Vector2(-14.5, -31.0),
		"B_RUINS":    Vector2(-14.5, -39.2),
		"MID_SOUTH":  Vector2(-2.5, 22.0),
		"MID_DOORS":  Vector2(-2.5, 4.0),
		"MID_NORTH":  Vector2(-2.5, -10.5),
		"ARCH_N":     Vector2(-2.5, -25.0),
		"ARCH_WRAP":  Vector2(6.5, -34.5),
		"A_CATWALK":  Vector2(14.5, -5.5),
		"ALT_MID":    Vector2(29.0, 14.0),
		"A_LONG_N":   Vector2(28.0, -4.0),
		"A_SITE":     Vector2(23.8, -19.5),
		"A_BACK":     Vector2(28.5, -35.0),
		"APTS_BASE":  Vector2(40.5, 26.0),
		"APTS_TOP":   Vector2(40.5, 15.0),
		"APTS_MID":   Vector2(40.5, 4.0),
		"APTS_BALC":  Vector2(40.5, -14.2),
		"CT_A":       Vector2(15.5, -38.5),
		"CT_SPAWN":   Vector2(0.0, -37.5),
		"CT_B":       Vector2(-8.0, -32.5),
		"CT_RUINS":   Vector2(-8.0, -39.2),
	}
	var wp_y := {
		"BANANA_S": 0.20, "BANANA_M": 0.78, "BANANA_N": 1.28,
		"B_ENTRY": 1.5, "B_SITE": 1.5, "B_EAST": 1.5, "B_BACK": 1.5, "B_CONN": 1.5, "B_RUINS": 1.5,
		"APTS_TOP": 2.1, "APTS_MID": 2.1, "APTS_BALC": 2.1,
	}
	var edges := [
		["T_SPAWN", "T_WEST_M"], ["T_WEST_M", "T_WEST"], ["T_WEST", "BANANA_S"],
		["BANANA_S", "BANANA_M"], ["BANANA_M", "BANANA_N"], ["BANANA_N", "B_ENTRY"],
		["B_ENTRY", "B_SITE"], ["B_SITE", "B_EAST"], ["B_EAST", "B_BACK"], ["B_SITE", "B_CONN"], ["B_BACK", "B_RUINS"],
		["B_CONN", "CT_B"], ["CT_B", "CT_SPAWN"], ["B_RUINS", "CT_RUINS"], ["CT_RUINS", "CT_SPAWN"],
		["T_SPAWN", "T_MID_W"], ["T_MID_W", "MID_SOUTH"], ["MID_SOUTH", "MID_DOORS"], ["MID_DOORS", "MID_NORTH"],
		["MID_NORTH", "ARCH_N"], ["ARCH_N", "CT_B"], ["ARCH_N", "ARCH_WRAP"], ["ARCH_WRAP", "CT_A"],
		["MID_NORTH", "A_CATWALK"], ["A_CATWALK", "A_SITE"],
		["T_SPAWN", "T_EAST_M"], ["T_EAST_M", "T_EAST"], ["T_EAST", "ALT_MID"],
		["ALT_MID", "A_LONG_N"], ["A_LONG_N", "A_CATWALK"], ["A_LONG_N", "A_SITE"],
		["T_EAST", "APTS_BASE"], ["APTS_BASE", "APTS_TOP"], ["APTS_TOP", "APTS_MID"], ["APTS_MID", "APTS_BALC"],
		["A_SITE", "A_BACK"], ["A_BACK", "CT_A"], ["CT_A", "CT_SPAWN"],
	]
	var one_way := [
		["APTS_BALC", "A_SITE"],
	]
	var nav := CSMapKit.build_astar(named, edges, wp_y, one_way, ["APTS_BALC", "APTS_MID"])
	CSMapKit.batch_static_boxes(root)

	return {
		"map_id": "de_inferno",
		"name_cn": "炼狱小镇",
		"short": "Inferno",
		"root": root,
		"origin": CSMapBuilder.ORIGIN,
		"colliders": colliders,
		"penetrable": penetrable,
		"cover_props": cover_props,
		"ramps": ramps,
		"pits": pits,
		"astar": nav.astar,
		"astar3d": nav.astar3d,
		"no_bomb_snap": nav.no_bomb_snap,
		"waypoints": nav.waypoints,
		"named_wps": nav.named_wps,
		"site_a": site_a,
		"site_a_y": 0.0,
		"site_b": site_b,
		"site_b_y": 1.5,
		"site_radius": 7.0,
		"ct_spawns": [Vector2(0.0, -37.5), Vector2(-4.5, -38.0), Vector2(4.5, -38.0), Vector2(-8.5, -37.0), Vector2(8.5, -37.0)],
		"t_spawns":  [Vector2(0.0, 36.5), Vector2(-4.5, 37.5), Vector2(4.5, 37.5), Vector2(-9.0, 36.0), Vector2(9.0, 36.0)],
		"callouts": [
			{"rect": Rect2(16.0, -34.0, 19.0, 22.0), "name": "A 包点 · 墓地 & 书房"},
			{"rect": Rect2(34.5, -33.0, 10.0, 12.0), "name": "A 大坑 · Pit (-0.9m)"},
			{"rect": Rect2(36.0, -16.5, 9.0, 36.0),  "name": "A 二楼公寓阳台 (+2.1m)"},
			{"rect": Rect2(16.0, -6.0, 20.0, 28.0),  "name": "侧道 · 托斯卡纳咖啡街"},
			{"rect": Rect2(6.0, -16.0, 12.0, 14.0),  "name": "锅炉房 · A1 短道"},
			{"rect": Rect2(-44.0, -42.0, 29.0, 30.0),"name": "B 包点喷泉广场 (+1.5m)"},
			{"rect": Rect2(-35.0, -12.0, 10.0, 32.0),"name": "香蕉道石板坡 · 半墙车位"},
			{"rect": Rect2(-16.0, -42.0, 10.0, 20.0),"name": "B 教堂石拱 · 废墟双道"},
			{"rect": Rect2(-11.0, -25.0, 16.0, 46.0),"name": "中路石板街 · 石拱门"},
			{"rect": Rect2(-12.0, -43.0, 26.0, 12.0),"name": "CT 出生点 · 教堂北街"},
			{"rect": Rect2(-16.0, 30.0, 32.0, 13.0), "name": "T 出生点 · 托斯卡纳南巷"},
		],
	}
