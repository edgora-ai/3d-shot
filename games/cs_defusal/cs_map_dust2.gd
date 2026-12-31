class_name CSMapDust2
extends RefCounted
## Layer 3 Rebuilt Competitive Multi-Elevation Classic Map: de_dust2 (炙热沙城 II)
## Tightened Mid Alley (~15m) + crisp 1.5m Mid Double Doors slit (0 wall crack, wallbangable wood!),
## narrow 3m Catwalk stair + meaningful X-Box shortcut, A-Site SW shielding rim, fast CT-to-A ramp,
## depressed A Long Pit (-1.1m) with headglitch lip, tight 2.2m B Window, AStar3D (CT_UNDER Y=0 vs CAT Y=2.3),
## ZERO floating cables, ZERO modern cars/sci-fi lamps, period-accurate desert military cover & stone tree bed!

const HALF_W := CSMapBuilder.HALF_W
const HALF_L := CSMapBuilder.HALF_L


static func build(parent: Node3D) -> Dictionary:
	var root := Node3D.new()
	root.name = "CSMap_de_dust2"
	root.position = CSMapBuilder.ORIGIN
	parent.add_child(root)

	var colliders: Array[AABB] = []
	var penetrable: Array[AABB] = []
	var cover_props: Array[Node3D] = []
	var ramps: Array = []
	var pits: Array = []

	var m_floor := CSMapKit.arch_mat("d2_floor", Color(0.86, 0.77, 0.60), Color(0.76, 0.66, 0.50), Color(0.54, 0.46, 0.36), 0.44, 0.0, 0.86, 0.48, "sand")
	var m_road  := CSMapKit.arch_mat("d2_road",  Color(0.38, 0.38, 0.40), Color(0.28, 0.29, 0.31), Color(0.68, 0.60, 0.48), 0.52, 6.0, 0.84, 0.55, "asphalt")
	var m_wall  := CSMapKit.arch_mat("d2_wall",  Color(0.90, 0.82, 0.66), Color(0.80, 0.71, 0.55), Color(0.52, 0.46, 0.38), 0.44, 1.0, 0.84, 0.52, "concrete", Color(0.64, 0.58, 0.50), 1.05)
	var m_wall2 := CSMapKit.arch_mat("d2_wall2", Color(0.78, 0.72, 0.61), Color(0.66, 0.60, 0.50), Color(0.44, 0.41, 0.36), 0.46, 1.0, 0.86, 0.54, "cliff",    Color(0.62, 0.55, 0.46), 0.95)
	var m_tun   := CSMapKit.arch_mat("d2_tun",   Color(0.44, 0.46, 0.50), Color(0.34, 0.36, 0.40), Color(0.22, 0.24, 0.28), 0.52, 4.0, 0.90, 0.55, "cliff")
	var m_dune  := CSMapKit.arch_mat("d2_dune",  Color(0.86, 0.75, 0.54), Color(0.74, 0.62, 0.42), Color(0.58, 0.48, 0.32), 0.22, 5.0, 0.92, 0.38, "sand")
	var m_roof  := CSMapKit.arch_mat("d2_roof",  Color(0.42, 0.45, 0.48), Color(0.32, 0.35, 0.39), Color(0.22, 0.24, 0.27), 0.50, 2.0, 0.72, 0.45, "asphalt")
	var m_trim  := CSMapKit.std_mat("d2_trim", Color(0.48, 0.45, 0.40), 0.80, 0.05)
	var m_shut  := CSMapKit.std_mat("d2_shut", Color(0.16, 0.40, 0.56), 0.68, 0.05)
	var m_awn_r := CSMapKit.std_mat("d2_awn_r", Color(0.64, 0.26, 0.20), 0.88, 0.02)
	var m_awn_b := CSMapKit.std_mat("d2_awn_b", Color(0.18, 0.42, 0.52), 0.88, 0.02)
	var m_site_a := CSMapKit.std_mat("d2_site_a", Color(0.80, 0.22, 0.16), 0.94, 0.0)
	var m_site_b := CSMapKit.std_mat("d2_site_b", Color(0.82, 0.56, 0.16), 0.94, 0.0)

	# Low 32° Sahara Desert Amber Key Sun + Steel-Blue Sky Bounce
	CSMapKit.add_cs_lighting(root, Vector3(-32.0, 38.0, 0.0), Color(1.0, 0.91, 0.76), 2.35, Color(0.52, 0.70, 0.92))

	# 1. Ground Base, Desert Surround & Depressed A Long Pit (-1.1m)
	CSMapKit.add_box(root, Vector3(0.0, -3.4, 0.0), Vector3(540.0, 2.0, 540.0), m_dune, null)
	CSMapKit.add_box(root, Vector3(-6.0, -1.5, 0.0), Vector3(82.0, 3.0, HALF_L * 2.0 + 4.0), m_floor, null)
	CSMapKit.add_box(root, Vector3(41.0, -1.5, -23.5), Vector3(12.0, 3.0, 45.0), m_floor, null)
	CSMapKit.add_box(root, Vector3(41.0, -1.5,  28.5), Vector3(12.0, 3.0, 35.0), m_floor, null)
	CSMapKit.add_box(root, Vector3(40.0, -2.1,   5.0), Vector3(12.0, 2.0, 14.0), m_road, null)
	pits.append({"rect": Rect2(35.0, -1.0, 10.5, 12.0), "y": -1.1})
	CSMapKit.add_ramp(root, 35.2, 44.5, 5.5, 11.2, -1.1, 0.0, "z", -2.2, m_road, m_wall2, ramps, colliders)
	CSMapKit.add_ramp(root, 35.2, 44.5, -1.2, 2.2, 0.0, -1.1, "z", -2.2, m_road, m_wall2, ramps, colliders)
	# A Long Pit retaining headglitch lip (top Y=+0.29m so standing eye +0.50m sees cleanly over, crouch +0.06m hides safely!)
	CSMapKit.add_box(root, Vector3(39.8, -0.35, -1.6), Vector3(7.6, 1.28, 0.65), m_wall2, colliders)
	CSMapKit.add_box(root, Vector3(39.8,  0.30, -1.6), Vector3(7.72, 0.08, 0.74), m_trim, null)
	CSMapKit.add_street_curb(root, Vector3(34.8, 0.09, 5.0), 12.8, 0.0, m_trim)
	# Framed road tracks with raised stone curbs (eliminates knife-edge asphalt paste look!)
	CSMapKit.add_box(root, Vector3(0.0, 0.015, -4.0), Vector3(8.4, 0.03, 64.0), m_road, null)
	CSMapKit.add_street_curb(root, Vector3(-4.35, 0.07, 10.0), 22.0, 0.0, m_trim)
	CSMapKit.add_street_curb(root, Vector3( 4.35, 0.07, 10.0), 22.0, 0.0, m_trim)
	CSMapKit.add_box(root, Vector3(30.0, 0.015, 2.0), Vector3(9.0, 0.03, 34.0), m_road, null)
	CSMapKit.add_street_curb(root, Vector3(25.3, 0.07, -3.5), 14.0, 0.0, m_trim)
	CSMapKit.add_box(root, Vector3(0.0, 0.015, -33.0), Vector3(42.0, 0.03, 10.0), m_road, null)

	# 2. Outer Fortress Perimeter Walls
	CSMapKit.add_wall(root, Vector3(0.0, 0.0, -HALF_L), Vector3(HALF_W * 2.0 + 2.0, 6.2, 1.8), m_wall, m_trim, colliders)
	CSMapKit.add_wall(root, Vector3(0.0, 0.0,  HALF_L), Vector3(HALF_W * 2.0 + 2.0, 6.4, 1.8), m_wall, m_trim, colliders)
	CSMapKit.add_wall(root, Vector3(-HALF_W, 0.0, 0.0), Vector3(1.8, 5.8, HALF_L * 2.0 + 2.0), m_wall2, m_trim, colliders)
	CSMapKit.add_wall(root, Vector3( HALF_W, 0.0, 0.0), Vector3(1.8, 5.8, HALF_L * 2.0 + 2.0), m_wall, m_trim, colliders)

	# 3. ELEVATED T-SPAWN DESERT RIDGE (+2.2m) + CS2 Mid Sightline Blocker + Suicide Ramp + Solid East/West Stairs
	CSMapKit.add_platform(root, -22.0, 22.0, 31.0, 43.0, 2.2, 0.0, m_floor, m_wall, m_trim, colliders)
	CSMapKit.add_ramp(root, -4.6, 4.6, 21.0, 31.2, 0.0, 2.2, "z", 0.0, m_road, m_wall2, ramps, colliders)
	# Authentic CS2 T-Spawn Mid Sightline Blocker (blocks 0s T-spawn snipe onto CT Mid crossing; forces Suicide drop!)
	CSMapKit.add_wall(root, Vector3(0.0, 2.2, 31.5), Vector3(4.8, 2.55, 0.85), m_wall, m_trim, colliders)
	CSMapKit.add_wall(root, Vector3(-13.8, 2.2, 31.5), Vector3(15.2, 1.15, 0.8), m_wall2, m_trim, colliders)
	CSMapKit.add_wall(root, Vector3( 13.8, 2.2, 31.5), Vector3(15.2, 1.15, 0.8), m_wall2, m_trim, colliders)
	CSMapKit.add_stairs(root, 22.0, 29.0, 32.5, 41.0, 2.2, 0.0, "x", 9, 0.0, m_road, m_trim, ramps, colliders)
	CSMapKit.add_stairs(root, -29.0, -22.0, 32.5, 41.0, 0.0, 2.2, "x", 9, 0.0, m_road, m_trim, ramps, colliders)
	CSMapKit.add_arch_portal(root, Vector3(0.0, 2.2, 36.5), 11.0, 3.8, 1.6, 0.0, m_wall, m_trim, colliders)
	# T-Spawn desert tactical courtyard framing crates (eliminates empty rectangular spawn slab!)
	CSMapKit.add_crate_stack(root, Vector3(-14.5, 2.2, 36.8), 0.14, 0.92, false, true, colliders, cover_props, penetrable)
	CSMapKit.add_crate_stack(root, Vector3( 14.5, 2.2, 36.8), -0.18, 0.92, false, true, colliders, cover_props, penetrable)

	# 4. ELEVATED BOMBSITE A PLATFORM (+2.85m) + A Long Ramp + Fast CT-to-A Ramp + SW Shield Rim (2.53m underpass clearance!)
	CSMapKit.add_platform(root, 22.0, 44.5, -42.5, -19.0, 2.85, 0.0, m_floor, m_wall, m_trim, colliders)
	CSMapKit.add_ramp(root, 31.0, 44.2, -19.2, -9.5, 2.85, 0.0, "z", 0.0, m_road, m_wall2, ramps, colliders)
	CSMapKit.add_ramp(root, 13.5, 22.2, -39.0, -29.0, 0.0, 2.85, "x", 0.0, m_road, m_wall2, ramps, colliders)
	# High SW shielding parapet along A Site south edge (blocks Catwalk from sniping straight onto A Long Car & CT Spawn!)
	CSMapKit.add_wall(root, Vector3(27.0, 2.85, -19.4), Vector3(8.0, 1.85, 0.75), m_wall, m_trim, colliders)
	CSMapKit.add_wall(root, Vector3(36.0, 2.85, -38.5), Vector3(2.0, 3.8, 6.5), m_wall2, m_trim, colliders)

	# 5. ELEVATED A SHORT CATWALK (+2.85m, 2.53m tall clear CT Underpass headroom!) + Narrow 3m Solid Stair + X-Box
	CSMapKit.add_stairs(root, 11.0, 14.0, -2.5, 6.0, 2.85, 0.0, "z", 12, 0.0, m_road, m_trim, ramps, colliders)
	CSMapKit.add_platform(root, 7.6, 14.4, -18.5, -2.5, 2.85, 0.0, m_floor, m_wall2, m_trim, colliders)
	CSMapKit.add_bridge(root, 14.2, 22.4, -26.5, -18.5, 2.85, 0.32, m_floor, m_wall2, m_trim, colliders)
	CSMapKit.add_bridge(root, 7.6, 14.4, -26.5, -18.5, 2.85, 0.32, m_floor, m_wall2, m_trim, colliders)
	CSMapKit.add_wall(root, Vector3(7.95, 2.85, -13.5), Vector3(0.65, 1.10, 19.0), m_wall, m_trim, colliders)
	CSMapKit.add_box(root, Vector3(8.2, 1.425, -26.8), Vector3(1.2, 2.85, 1.2), m_wall2, colliders)
	# Mid-East Building moved inward so Mid Corridor is authentic ~15m tactical alley (8.0m height clears balconies over awning!)
	CSMapKit.add_building(root, Vector3(18.8, 0.0, 14.5), Vector3(9.6, 8.0, 18.0), m_wall, m_trim, m_roof, m_shut, colliders, false, m_awn_b, "-x")

	# 6. A LONG DOUBLE DOORS HOUSE (X=24..44, Z=+12..+24)
	CSMapKit.add_wall(root, Vector3(26.5, 0.0, 24.0), Vector3(5.5, 4.8, 1.6), m_wall, m_trim, colliders)
	CSMapKit.add_wall(root, Vector3(40.5, 0.0, 24.0), Vector3(9.5, 4.8, 1.6), m_wall, m_trim, colliders)
	CSMapKit.add_wall(root, Vector3(26.0, 0.0, 12.0), Vector3(4.5, 4.8, 1.6), m_wall, m_trim, colliders)
	CSMapKit.add_wall(root, Vector3(39.8, 0.0, 12.0), Vector3(10.8, 4.8, 1.6), m_wall, m_trim, colliders)
	CSMapKit.add_box(root, Vector3(34.0, 5.05, 18.0), Vector3(20.5, 0.55, 13.5), m_wall2, colliders)
	CSMapKit.add_door_leaf(root, Vector3(28.5, 0.0, 10.9), 0.16, colliders, penetrable)
	CSMapKit.add_door_leaf(root, Vector3(34.2, 0.0, 13.1), -0.16, colliders, penetrable)
	CSMapKit.add_interior_lamp(root, Vector3(32.5, 4.78, 18.0), Color(1.0, 0.82, 0.52), 1.6, 13.0)

	# 7. TIGHT MID DOUBLE DOORS (Z=-6.0, ZERO 80cm crack, crisp ~1.6m AWP slit, wallbangable wood!) + X-Box!
	CSMapKit.add_wall(root, Vector3(-5.8, 0.0, -6.0), Vector3(7.4, 4.6, 1.5), m_wall, m_trim, colliders) # Joins B Tunnel East Wall cleanly at X=-9.5!
	CSMapKit.add_wall(root, Vector3( 4.9, 0.0, -6.0), Vector3(5.6, 4.6, 1.5), m_wall, m_trim, colliders)
	CSMapKit.add_box(root, Vector3(0.0, 4.25, -6.0), Vector3(5.4, 0.65, 1.7), m_trim, colliders)
	CSMapKit.add_door_leaf(root, Vector3(-1.52, 0.0, -4.95), 0.12, colliders, penetrable)
	CSMapKit.add_door_leaf(root, Vector3( 1.52, 0.0, -7.05), -0.12, colliders, penetrable)
	# Iconic climbable X-Box (1.42m) FLUSH against Catwalk platform corner (true jump-up shortcut onto Catwalk!)
	CSMapKit.add_prop(root, CSMapKit.CRATE_GLB, Vector3(6.6, 0.0, -3.2), 0.0, Vector3(0.95, 0.88, 0.95), colliders, Vector3(1.58, 1.42, 1.58), cover_props)

	# 8. VAULTED DARK UPPER & LOWER B TUNNELS (West, X=-44..-9.5)
	CSMapKit.add_wall(root, Vector3(-9.5, 0.0, 15.0), Vector3(2.2, 5.2, 22.0), m_wall2, m_trim, colliders)
	CSMapKit.add_wall(root, Vector3(-9.5, 0.0, -10.5), Vector3(2.2, 5.2, 11.0), m_wall2, m_trim, colliders)
	CSMapKit.add_box(root, Vector3(-16.0, 4.85, 0.0), Vector3(15.5, 0.55, 10.5), m_tun, colliders)
	CSMapKit.add_interior_lamp(root, Vector3(-15.5, 4.55, 0.0), Color(1.0, 0.78, 0.46), 1.35, 11.0)
	CSMapKit.add_wall(root, Vector3(-22.5, 0.0, 14.5), Vector3(2.0, 4.8, 19.0), m_tun, m_trim, colliders)
	# Tight 3.8m Upper B Tunnel choke (1 smoke completely seals tunnel exit!)
	CSMapKit.add_wall(root, Vector3(-38.6, 0.0, -10.0), Vector3(13.6, 4.8, 1.8), m_wall2, m_trim, colliders)
	CSMapKit.add_wall(root, Vector3(-22.0, 0.0, -10.0), Vector3(12.0, 4.8, 1.8), m_wall2, m_trim, colliders)
	CSMapKit.add_box(root, Vector3(-33.5, 5.05, 7.0), Vector3(24.0, 0.55, 34.0), m_tun, colliders)
	# Rooftop parapet & desert rooftop AC/hatch detailing on B-Tunnels slab (breaks up flat aerial rectangle!)
	CSMapKit.add_box(root, Vector3(-33.5, 5.45, -9.8), Vector3(24.2, 0.42, 0.55), m_trim, null)
	CSMapKit.add_box(root, Vector3(-33.5, 5.45, 23.8), Vector3(24.2, 0.42, 0.55), m_trim, null)
	CSMapKit.add_box(root, Vector3(-21.7, 5.45,  7.0), Vector3(0.55, 0.42, 34.0), m_trim, null)
	CSMapKit.add_box(root, Vector3(-35.5, 5.75, 12.0), Vector3(3.4, 1.0, 4.2), m_wall, null)
	CSMapKit.add_box(root, Vector3(-35.5, 6.32, 12.0), Vector3(3.7, 0.16, 4.5), m_trim, null)
	CSMapKit.add_box(root, Vector3(-28.0, 5.65, -2.0), Vector3(2.2, 0.85, 2.2), m_wall2, null)
	for rz in [-6.0, 2.0, 10.0, 18.0]:
		CSMapKit.add_box(root, Vector3(-33.5, 4.62, rz), Vector3(23.5, 0.34, 0.65), m_trim, null)
	CSMapKit.add_interior_lamp(root, Vector3(-30.0, 4.75, 15.0), Color(1.0, 0.80, 0.48), 1.5, 12.0)
	CSMapKit.add_interior_lamp(root, Vector3(-30.0, 4.75, 0.0), Color(1.0, 0.80, 0.48), 1.5, 12.0)

	# 9. BOMBSITE B (+1.15m Back Platform + Tight 3.8m B Doors + Tight 2.2m B Window!)
	CSMapKit.add_platform(root, -44.2, -25.0, -42.5, -31.5, 1.15, 0.0, m_floor, m_wall2, m_trim, colliders)
	CSMapKit.add_stairs(root, -34.0, -26.5, -31.6, -27.2, 1.15, 0.0, "z", 6, 0.0, m_road, m_trim, ramps, colliders)
	CSMapKit.add_wall(root, Vector3(-16.5, 0.0, -12.8), Vector3(1.8, 5.0, 7.6), m_wall2, m_trim, colliders)
	CSMapKit.add_wall(root, Vector3(-16.5, 0.0, -23.9), Vector3(1.8, 5.0, 7.0), m_wall2, m_trim, colliders)
	CSMapKit.add_wall(root, Vector3(-16.5, 0.0, -37.0), Vector3(1.8, 5.0, 14.8), m_wall2, m_trim, colliders)
	CSMapKit.add_box(root, Vector3(-16.5, 0.52, -28.5), Vector3(1.8, 1.04, 2.2), m_wall2, colliders) # Tight 2.2m B Window sill!
	CSMapKit.add_box(root, Vector3(-16.5, 4.25, -28.5), Vector3(2.0, 1.50, 2.6), m_trim, colliders)  # B Window lintel!
	CSMapKit.add_box(root, Vector3(-16.5, 4.45, -18.5), Vector3(2.0, 1.10, 5.4), m_trim, colliders)
	CSMapKit.add_door_leaf(root, Vector3(-15.5, 0.0, -16.8), PI * 0.5 - 0.14, colliders, penetrable)
	CSMapKit.add_door_leaf(root, Vector3(-17.5, 0.0, -20.2), PI * 0.5 + 0.14, colliders, penetrable)

	# 10. PERIOD-AUTHENTIC DESERT TACTICAL COVER (ZERO modern white LED sedans or sci-fi lamps!)
	CSMapKit.add_supply_cart_cover(root, Vector3(41.2, 0.0, -5.8), 0.20, "desert", colliders, cover_props, penetrable)
	CSMapKit.add_supply_cart_cover(root, Vector3(-40.5, 0.0, -18.5), -0.32, "desert", colliders, cover_props, penetrable)
	# Bombsite A rich layered cover (Y=+2.85m!)
	CSMapKit.add_crate_stack(root, Vector3(31.0, 2.85, -25.8), 0.06, 1.0, true, false, colliders, cover_props)
	CSMapKit.add_crate_stack(root, Vector3(32.8, 2.85, -25.6), 0.0,  0.96, false, true, colliders, cover_props, penetrable)
	CSMapKit.add_crate_stack(root, Vector3(38.5, 2.85, -31.5), -0.22, 1.0, false, false, colliders, cover_props)
	CSMapKit.add_crate_stack(root, Vector3(25.2, 2.85, -33.5), 0.18, 0.95, false, true, colliders, cover_props, penetrable)
	CSMapKit.add_prop(root, CSMapKit.BARREL_GLB, Vector3(39.2, 2.85, -21.0), 0.0, Vector3.ONE * 1.15, colliders, Vector3(0.88, 1.25, 0.88), cover_props)
	CSMapKit.add_prop(root, CSMapKit.BARREL_GLB, Vector3(40.2, 2.85, -21.6), 0.5, Vector3.ONE * 1.10, colliders, Vector3(0.84, 1.20, 0.84), cover_props)
	# Bombsite B cover + B Window boost crates
	CSMapKit.add_crate_stack(root, Vector3(-28.5, 0.0, -20.5), 0.10, 1.0, true, false, colliders, cover_props)
	CSMapKit.add_crate_stack(root, Vector3(-30.4, 0.0, -20.2), -0.05, 1.0, false, true, colliders, cover_props, penetrable)
	CSMapKit.add_crate_stack(root, Vector3(-35.5, 0.0, -25.5), 0.28, 1.0, false, false, colliders, cover_props)
	CSMapKit.add_crate_stack(root, Vector3(-38.0, 1.15, -36.5), 0.12, 1.0, false, true, colliders, cover_props, penetrable)
	CSMapKit.add_crate_stack(root, Vector3(-19.2, 0.0, -28.5), 0.0, 1.05, false, true, colliders, cover_props, penetrable)
	CSMapKit.add_crate_stack(root, Vector3(-13.8, 0.0, -28.5), 0.0, 1.05, false, true, colliders, cover_props, penetrable)
	# A Long Corner, Pit Crate, Mid & CT barriers
	CSMapKit.add_crate_stack(root, Vector3(23.5, 0.0, 2.5), 0.08, 1.05, true, false, colliders, cover_props)
	CSMapKit.add_crate_stack(root, Vector3(38.0, -1.1, 3.8), 0.16, 0.92, false, true, colliders, cover_props, penetrable) # Pit cover crate!
	CSMapKit.add_prop(root, CSMapKit.BARREL_GLB, Vector3(25.2, 0.0, 3.2), 0.0, Vector3.ONE * 1.15, colliders, Vector3(0.88, 1.25, 0.88), cover_props)
	CSMapKit.add_barrier(root, Vector3( 6.0, 0.0, -30.5), 0.12, colliders, cover_props)
	CSMapKit.add_barrier(root, Vector3(-7.0, 0.0, -26.5), -0.22, colliders, cover_props)
	CSMapKit.add_crate_stack(root, Vector3(-5.2, 0.0, 13.5), 0.24, 1.0, false, true, colliders, cover_props, penetrable)
	CSMapKit.add_prop(root, CSMapKit.DRUM_GLB, Vector3(36.0, 0.0, 18.0), 0.0, Vector3.ONE * 1.15, colliders, Vector3(0.76, 1.10, 0.76), cover_props)

	var site_a := Vector2(31.5, -26.5)
	var site_b := Vector2(-31.0, -22.0)
	CSMapKit.add_site_paint(root, site_a, 2.85, 6.8, "A", m_site_a, m_trim, Vector3(31.5, 6.3, -43.0), 0.0)
	CSMapKit.add_site_paint(root, site_b, 0.0, 7.0, "B", m_site_b, m_trim, Vector3(-31.0, 3.8, -43.0), 0.0)

	# 11. MOROCCAN KASBAH SKYLINE, PALMS, IRON LANTERN POSTS & GROUNDED STONE TREE BED (ZERO floating cables!)
	var bldgs := [
		[Vector3(-56.0, 0.0, -30.0), Vector3(16.0, 13.0, 26.0), m_wall,  m_awn_r, "+x"],
		[Vector3(-56.0, 0.0,  14.0), Vector3(16.0, 11.0, 32.0), m_wall2, null,    "none"],
		[Vector3( 56.0, 0.0, -24.0), Vector3(16.0, 14.5, 28.0), m_wall,  m_awn_b, "-x"],
		[Vector3( 56.0, 0.0,  18.0), Vector3(16.0, 12.0, 30.0), m_wall2, null,    "none"],
		[Vector3(-24.0, 0.0, -56.0), Vector3(28.0, 15.0, 16.0), m_wall,  null,    "none"],
		[Vector3( 22.0, 0.0, -56.0), Vector3(28.0, 16.5, 16.0), m_wall2, m_awn_r, "+z"],
		[Vector3(-24.0, 0.0,  55.0), Vector3(26.0, 12.0, 16.0), m_wall2, null,    "none"],
		[Vector3( 24.0, 0.0,  55.0), Vector3(26.0, 13.5, 16.0), m_wall,  null,    "none"],
	]
	for bd in bldgs:
		CSMapKit.add_building(root, bd[0], bd[1], bd[2], m_trim, m_roof, m_shut, null, false, bd[3], bd[4])
	CSMapKit.add_box(root, Vector3(44.0, 12.0, -56.0), Vector3(6.5, 24.0, 6.5), m_wall, null)
	CSMapKit.add_box(root, Vector3(44.0, 24.8, -56.0), Vector3(7.4, 1.4, 7.4), m_trim, null)
	# Minaret architectural bands & upper recessed belfry windows!
	CSMapKit.add_box(root, Vector3(44.0, 17.5, -56.0), Vector3(7.0, 0.35, 7.0), m_trim, null)
	CSMapKit._add_window_unit(root, Vector3(44.0, 20.6, -52.75), 0.0, m_trim, m_shut, true)
	CSMapKit._add_window_unit(root, Vector3(40.75, 20.6, -56.0), -PI * 0.5, m_trim, m_shut, false)
	var dome := MeshInstance3D.new()
	var dsm := SphereMesh.new(); dsm.radius = 5.4; dsm.height = 7.2
	dome.mesh = dsm; dome.material_override = m_wall; dome.position = Vector3(-18.0, 15.8, -56.0)
	root.add_child(dome)
	for pp in [
		[Vector3(-49.0, 0.0, 38.0), 0.4, 6.2], [Vector3(49.5, 0.0, 34.0), 1.8, 6.8],
		[Vector3(49.0, 0.0, -44.0), 2.5, 7.2], [Vector3(-49.0, 0.0, -46.0), 0.9, 6.5],
		[Vector3(16.0, 0.0, 48.0), 1.1, 5.8],  [Vector3(-4.0, 0.0, -49.0), 2.2, 6.0],
		[Vector3(-19.0, 2.2, 41.2), 0.6, 4.4],
	]:
		CSMapKit.add_prop(root, CSMapKit.PALM_GLB, pp[0], float(pp[1]), Vector3.ONE * float(pp[2]))
	for lp in [
		[Vector3(24.0, 0.0, -6.0), PI * 0.5], [Vector3(-7.8, 0.0, 2.0), -PI * 0.5],
		[Vector3( 4.0, 0.0, -37.0), 0.0],    [Vector3(-23.0, 0.0, -31.0), PI],
	]:
		CSMapKit.add_iron_lamppost(root, lp[0], float(lp[1]))
	# Clean open Moroccan desert lanes (no cluttered mid-street pergolas overlapping storefronts or lampposts!)
	# Sandbag fortifications + Grounded stone courtyard tree bed for Mid Palm (9.2m clear of lamppost!)
	CSMapKit.add_sandbags(root, Vector3(26.5, 2.85, -21.0), 0.0, colliders)
	CSMapKit.add_sandbags(root, Vector3(-36.5, 1.15, -32.2), 0.08, colliders)
	CSMapKit.add_sandbags(root, Vector3(-9.0, 2.2, 33.0), -0.18, colliders)
	CSMapKit.add_stone_tree_bed(root, Vector3(-6.8, 0.0, 11.2), CSMapKit.PALM_GLB, 3.8, m_trim, colliders, cover_props)
	CSMapKit.add_hanging_rug(root, Vector3(-8.35, 2.8, 12.0), PI * 0.5, 2.6, 2.1, m_awn_r, m_trim)
	CSMapKit.add_hanging_rug(root, Vector3( 45.05, 2.8, -14.0), -PI * 0.5, 2.6, 2.0, m_awn_r, m_trim)
	for acp in [
		[Vector3(14.0, 3.6, 9.5), -PI * 0.5], [Vector3(-8.4, 3.5, 18.0), PI * 0.5],
		[Vector3(45.0, 4.0, -25.0), -PI * 0.5], [Vector3(-15.5, 3.6, -24.0), PI * 0.5],
	]:
		CSMapKit.add_wall_ac(root, acp[0], float(acp[1]))
	for wl in [Vector3(-8.2, 2.4, 4.5), Vector3(13.8, 2.4, 6.0), Vector3(24.5, 2.4, 8.0), Vector3(-22.0, 2.4, -11.0)]:
		CSMapKit.add_wall_lantern(root, wl)
	CSMapKit.add_prop(root, CSMapKit.CASK_GLB, Vector3(-7.4, 0.0, 17.5), 0.2, Vector3.ONE * 1.15)
	CSMapKit.add_prop(root, CSMapKit.CASK_GLB, Vector3(-7.2, 0.0, 18.8), 0.9, Vector3.ONE * 1.10)
	# Period wooden supply crate (replaces sci-fi blue-LED military box!)
	CSMapKit.add_crate_stack(root, Vector3(8.2, 0.0, 18.0), 0.14, 1.0, false, true, colliders, cover_props, penetrable)
	CSMapKit.add_landscape_surround(root, false, m_dune)

	# 12. True AStar3D Navigation Graph (CT_UNDER at Y=0.0 vs CAT_CORNER at Y=2.3 — 100% separated!)
	var named := {
		"T_SPAWN":    Vector2(0.0, 38.0),
		"T_MID_S":    Vector2(3.8, 31.8),
		"T_SUICIDE":  Vector2(2.6, 21.0),
		"T_EAST_TOP": Vector2(18.0, 36.5),
		"T_EAST":     Vector2(32.0, 36.0),
		"T_WEST_TOP": Vector2(-18.0, 36.5),
		"T_WEST":     Vector2(-31.0, 34.0),
		"MID_SOUTH":  Vector2(0.0, 12.0),
		"MID_CENTER": Vector2(0.0, 3.0),
		"MID_DOORS":  Vector2(0.0, -6.0),
		"MID_NORTH":  Vector2(0.0, -16.5),
		"CT_UNDER":   Vector2(10.5, -22.5),
		"CT_SPAWN":   Vector2(4.0, -35.5),
		"CT_A_LOW":   Vector2(12.5, -34.0),
		"CT_A_TOP":   Vector2(23.0, -34.0),
		"CT_B":       Vector2(-10.5, -34.0),
		"A_LONG_S":   Vector2(32.5, 25.0),
		"A_DOORS":    Vector2(31.5, 12.0),
		"A_LONG_M":   Vector2(31.5, 0.0),
		"A_LONG_N":   Vector2(35.5, -9.5),
		"A_RAMP_TOP": Vector2(36.0, -20.0),
		"A_SITE":     Vector2(29.0, -24.5),
		"A_SITE_N":   Vector2(27.5, -31.0),
		"A_BACK":     Vector2(34.5, -32.0),
		"CAT_BASE":   Vector2(12.5, 6.5),
		"A_CATWALK":  Vector2(12.0, -6.5),
		"CAT_CORNER": Vector2(12.0, -22.5),
		"CAT_ENTRY":  Vector2(22.5, -22.5),
		"B_TUNNEL_S": Vector2(-30.0, 21.0),
		"B_TUNNEL_M": Vector2(-30.0, 4.0),
		"B_LOWER":    Vector2(-16.0, 0.5),
		"B_LOWER_M":  Vector2(-5.5, 1.0),
		"B_TUNNEL_N": Vector2(-29.5, -10.0),
		"B_CONN":     Vector2(-10.5, -18.5),
		"B_DOORS":    Vector2(-19.5, -18.5),
		"B_SITE":     Vector2(-32.8, -18.5),
		"B_BACK":     Vector2(-30.5, -33.5),
	}
	var wp_y := {
		"T_SPAWN": 2.2, "T_MID_S": 2.2, "T_EAST_TOP": 2.2, "T_WEST_TOP": 2.2,
		"CT_A_TOP": 2.85, "A_RAMP_TOP": 2.85, "A_SITE": 2.85, "A_SITE_N": 2.85, "A_BACK": 2.85,
		"A_CATWALK": 2.85, "CAT_CORNER": 2.85, "CAT_ENTRY": 2.85, "B_BACK": 1.15, "CT_UNDER": 0.0,
	}
	var edges := [
		["T_SPAWN", "T_MID_S"], ["T_MID_S", "T_SUICIDE"], ["T_SUICIDE", "MID_SOUTH"],
		["T_SPAWN", "T_EAST_TOP"], ["T_EAST_TOP", "T_EAST"], ["T_EAST", "A_LONG_S"],
		["A_LONG_S", "A_DOORS"], ["A_DOORS", "A_LONG_M"], ["A_LONG_M", "A_LONG_N"],
		["A_LONG_N", "A_RAMP_TOP"], ["A_RAMP_TOP", "A_SITE"], ["A_RAMP_TOP", "A_BACK"],
		["A_SITE", "A_SITE_N"], ["A_SITE_N", "A_BACK"], ["A_SITE_N", "CT_A_TOP"], ["A_BACK", "CT_A_TOP"],
		["CT_A_TOP", "CT_A_LOW"], ["CT_A_LOW", "CT_SPAWN"],
		["MID_SOUTH", "MID_CENTER"], ["MID_CENTER", "MID_DOORS"], ["MID_DOORS", "MID_NORTH"],
		["MID_NORTH", "CT_UNDER"], ["CT_UNDER", "CT_A_LOW"], ["MID_NORTH", "CT_SPAWN"],
		["MID_SOUTH", "CAT_BASE"], ["CAT_BASE", "A_CATWALK"], ["A_CATWALK", "CAT_CORNER"],
		["CAT_CORNER", "CAT_ENTRY"], ["CAT_ENTRY", "A_SITE"],
		["T_SPAWN", "T_WEST_TOP"], ["T_WEST_TOP", "T_WEST"], ["T_WEST", "B_TUNNEL_S"],
		["B_TUNNEL_S", "B_TUNNEL_M"], ["B_TUNNEL_M", "B_TUNNEL_N"], ["B_TUNNEL_N", "B_SITE"],
		["B_TUNNEL_M", "B_LOWER"], ["B_LOWER", "B_LOWER_M"], ["B_LOWER_M", "MID_CENTER"],
		["MID_NORTH", "B_CONN"], ["B_CONN", "B_DOORS"], ["B_DOORS", "B_SITE"],
		["B_SITE", "B_BACK"], ["B_CONN", "CT_B"], ["CT_B", "CT_SPAWN"],
	]
	var nav := CSMapKit.build_astar(named, edges, wp_y)
	CSMapKit.batch_static_boxes(root)

	return {
		"map_id": "de_dust2",
		"name_cn": "炙热沙城 II",
		"short": "Dust2",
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
		"site_a_y": 2.85,
		"site_b": site_b,
		"site_b_y": 0.0,
		"site_radius": 7.0,
		"ct_spawns": [Vector2(5.5, -35.5), Vector2(0.5, -36.5), Vector2(10.0, -35.0), Vector2(-5.5, -36.0), Vector2(12.0, -33.5)],
		"t_spawns":  [Vector2(0.0, 38.5), Vector2(-5.0, 39.0), Vector2(5.0, 39.0), Vector2(-10.0, 38.0), Vector2(10.0, 38.0)],
		"callouts": [
			{"rect": Rect2(22.0, -42.0, 23.0, 23.0), "name": "A 包点高台 · 鹅位 (+2.85m)"},
			{"rect": Rect2(35.0, -1.0, 10.5, 13.0),  "name": "A 大道深坑 · Pit (-1.1m)"},
			{"rect": Rect2(23.0, -19.0, 22.0, 32.0), "name": "A 大斜坡 · 军需车位"},
			{"rect": Rect2(22.0, 12.0, 23.0, 14.0),  "name": "A 门大厅 · Long Doors"},
			{"rect": Rect2(7.5, -26.5, 15.0, 31.0),  "name": "A 小道高架 · Catwalk"},
			{"rect": Rect2(-44.0, -42.0, 27.0, 31.0),"name": "B 包点 · 后高台 & 车位"},
			{"rect": Rect2(-44.0, -10.0, 35.0, 35.0),"name": "B 暗道 · 上下层拱廊"},
			{"rect": Rect2(-22.0, 31.0, 44.0, 13.0), "name": "T 出生点高地 · 沙丘 (+2.2m)"},
			{"rect": Rect2(-5.0, 20.0, 10.0, 11.0),  "name": "中路自杀坡 · Suicide"},
			{"rect": Rect2(-12.0, -42.0, 26.0, 14.0),"name": "CT 出生点 · 桥下通道"},
			{"rect": Rect2(-9.5, -19.0, 17.5, 39.0), "name": "中门狙击走廊 · X-Box"},
		],
	}
