class_name CSMapMirage
extends RefCounted
## Layer 3 Rebuilt Competitive Multi-Elevation Classic Map: de_mirage (荒漠迷城)
## Fixes ALL 3 dead ends: VIP Window East Wall now opens into Jungle, Underpass is roofed & connects
## straight up into B Apartments, Palace Balcony & B Apts Balcony have AStar3D one-way drop-down edges!
## Narrowed Mid (~16m), complete Market West Wall + Door, Sandwich/Under-Palace A Site cover, warm balanced
## travertine floor (ZERO white blowout & ZERO diagonal crack), ZERO floating cables/neon strips/modern SUVs!

const HALF_W := CSMapBuilder.HALF_W
const HALF_L := CSMapBuilder.HALF_L


static func build(parent: Node3D) -> Dictionary:
	var root := Node3D.new()
	root.name = "CSMap_de_mirage"
	root.position = CSMapBuilder.ORIGIN
	parent.add_child(root)

	var colliders: Array[AABB] = []
	var penetrable: Array[AABB] = []
	var cover_props: Array[Node3D] = []
	var ramps: Array = []
	var pits: Array = []

	# Warm Sun-Drenched Cream Travertine & Terracotta Moroccan Medina Palette (zero cool grey walls!)
	var m_floor := CSMapKit.arch_mat("mi_floor", Color(0.77, 0.71, 0.61), Color(0.67, 0.61, 0.52), Color(0.46, 0.42, 0.37), 0.48, 0.0, 0.84, 0.46, "concrete")
	var m_road  := CSMapKit.arch_mat("mi_road",  Color(0.56, 0.52, 0.46), Color(0.46, 0.43, 0.38), Color(0.32, 0.30, 0.28), 0.56, 0.0, 0.82, 0.50, "cliff")
	var m_wall  := CSMapKit.arch_mat("mi_wall",  Color(0.90, 0.85, 0.76), Color(0.81, 0.75, 0.66), Color(0.52, 0.48, 0.43), 0.44, 1.0, 0.82, 0.48, "concrete", Color(0.56, 0.47, 0.38), 1.35)
	var m_wall2 := CSMapKit.arch_mat("mi_wall2", Color(0.82, 0.54, 0.44), Color(0.72, 0.44, 0.35), Color(0.46, 0.28, 0.22), 0.46, 1.0, 0.84, 0.50, "concrete", Color(0.46, 0.36, 0.30), 1.20)
	var m_roof  := CSMapKit.arch_mat("mi_roof",  Color(0.74, 0.30, 0.18), Color(0.60, 0.22, 0.12), Color(0.36, 0.14, 0.08), 0.48, 2.0, 0.76, 0.46, "cliff")
	var m_wood  := CSMapKit.arch_mat("mi_wood",  Color(0.36, 0.24, 0.16), Color(0.28, 0.18, 0.12), Color(0.18, 0.12, 0.08), 0.65, 4.0, 0.80, 0.40, "teak")
	var m_dune  := CSMapKit.arch_mat("mi_dune",  Color(0.82, 0.72, 0.56), Color(0.70, 0.60, 0.45), Color(0.54, 0.45, 0.34), 0.24, 5.0, 0.90, 0.34, "sand")
	var m_trim  := CSMapKit.std_mat("mi_trim", Color(0.44, 0.39, 0.35), 0.78, 0.05)
	var m_shut  := CSMapKit.std_mat("mi_shut", Color(0.12, 0.46, 0.54), 0.64, 0.05)
	var m_awn_r := CSMapKit.std_mat("mi_awn_r", Color(0.66, 0.22, 0.22), 0.88, 0.02)
	var m_awn_t := CSMapKit.std_mat("mi_awn_t", Color(0.16, 0.48, 0.52), 0.88, 0.02)
	var m_awn_g := CSMapKit.std_mat("mi_awn_g", Color(0.76, 0.56, 0.22), 0.88, 0.02)
	var m_site_a := CSMapKit.std_mat("mi_site_a", Color(0.80, 0.22, 0.18), 0.94, 0.0)
	var m_site_b := CSMapKit.std_mat("mi_site_b", Color(0.82, 0.56, 0.16), 0.94, 0.0)

	# Crisp 48° High-Noon Moroccan Ivory Key Sun + Rich Sapphire Shadow Bounce
	CSMapKit.add_cs_lighting(root, Vector3(-48.0, 26.0, 0.0), Color(1.0, 0.98, 0.93), 2.12, Color(0.46, 0.64, 0.94))

	# 1. Ground Floor + Roofed Mid Underpass Trench (-0.85m, X=-13.5..-8.5, Z=-4..+10) framed by crisp curbs (ZERO diagonal seam!)
	CSMapKit.add_box(root, Vector3(0.0, -3.4, 0.0), Vector3(540.0, 2.0, 540.0), m_dune, null)
	CSMapKit.add_box(root, Vector3(19.0, -1.5, 0.0), Vector3(55.0, 3.0, HALF_L * 2.0 + 4.0), m_floor, null) # X=-8.5..+46.5
	CSMapKit.add_box(root, Vector3(-30.0, -1.5, 0.0), Vector3(33.0, 3.0, HALF_L * 2.0 + 4.0), m_floor, null) # X=-46.5..-13.5
	CSMapKit.add_box(root, Vector3(-11.0, -1.5, -25.0), Vector3(5.2, 3.0, 42.0), m_floor, null)
	CSMapKit.add_box(root, Vector3(-11.0, -1.5,  28.0), Vector3(5.2, 3.0, 36.0), m_floor, null)
	CSMapKit.add_box(root, Vector3(-11.0, -1.85,  3.0), Vector3(5.4, 2.0, 15.0), m_road, null)
	pits.append({"rect": Rect2(-13.5, -4.0, 5.0, 14.0), "y": -0.85})
	CSMapKit.add_ramp(root, -13.4, -8.6, 5.8, 10.2, -0.85, 0.0, "z", -1.9, m_road, m_wall2, ramps, colliders)
	CSMapKit.add_ramp(root, -13.4, -8.6, -4.2, -0.2, 0.0, -0.85, "z", -1.9, m_road, m_wall2, ramps, colliders)
	# Vaulted Underpass Roof (stops at Z=+4.8 -> 1.9m CLEAR of Mid-West cyan awning!) with terracotta tile roof, fascia & grounded pillars!
	CSMapKit.add_box(root, Vector3(-11.0, 3.55, 0.35), Vector3(5.6, 0.38, 8.9), m_wall, colliders)
	CSMapKit.add_box(root, Vector3(-11.0, 3.84, 0.35), Vector3(5.9, 0.22, 9.2), m_roof, null)
	CSMapKit.add_box(root, Vector3(-11.0, 3.34, 0.35), Vector3(5.85, 0.14, 9.15), m_trim, null)
	CSMapKit.add_box(root, Vector3(-8.55, 1.75, 4.45), Vector3(0.68, 3.50, 0.68), m_wall, colliders)
	CSMapKit.add_box(root, Vector3(-13.45, 1.75, 4.45), Vector3(0.68, 3.50, 0.68), m_wall, colliders)
	CSMapKit.add_wall(root, Vector3(-8.4, 0.0, 2.5), Vector3(0.55, 1.15, 12.0), m_wall2, m_trim, colliders)
	CSMapKit.add_interior_lamp(root, Vector3(-11.0, 3.25, 0.8), Color(1.0, 0.80, 0.48), 1.35, 9.0)
	# Underpass-to-B-Apartments Stair Connector (SOLID stepped stairs + north enclosure sealing B-Apts/Mid bypass!)
	CSMapKit.add_stairs(root, -36.5, -27.5, -4.8, -0.6, 1.8, 0.0, "x", 8, 0.0, m_road, m_trim, ramps, colliders)
	CSMapKit.add_wall(root, Vector3(-25.0, 0.0, -5.2), Vector3(23.0, 4.4, 0.9), m_wall2, m_trim, colliders)
	CSMapKit.add_box(root, Vector3(-25.0, 4.35, -2.7), Vector3(23.2, 0.40, 4.8), m_wall, colliders)
	CSMapKit.add_box(root, Vector3(-25.0, 4.66, -2.7), Vector3(23.6, 0.24, 5.1), m_roof, null)
	CSMapKit.add_box(root, Vector3(-25.0, 4.14, -2.7), Vector3(23.5, 0.14, 5.05), m_trim, null)
	CSMapKit.add_box(root, Vector3(-13.7, 2.15, -4.75), Vector3(0.75, 4.30, 0.75), m_wall, colliders)
	CSMapKit.add_box(root, Vector3(-13.7, 2.15, -0.65), Vector3(0.75, 4.30, 0.75), m_wall, colliders)
	CSMapKit.add_box(root, Vector3(-25.0, 2.15, -4.75), Vector3(0.75, 4.30, 0.75), m_wall, colliders)
	# Courtyard stone inlays (slightly recessed/flush cleanly)
	CSMapKit.add_box(root, Vector3(0.0, 0.015, 2.0), Vector3(9.5, 0.03, 64.0), m_road, null)
	CSMapKit.add_box(root, Vector3(28.0, 0.015, -21.0), Vector3(18.0, 0.03, 18.0), m_road, null)
	CSMapKit.add_box(root, Vector3(-28.0, 0.015, -21.0), Vector3(18.0, 0.03, 18.0), m_road, null)

	# 2. Outer Moroccan Medina Perimeter Walls
	CSMapKit.add_wall(root, Vector3(0.0, 0.0, -HALF_L), Vector3(HALF_W * 2.0 + 2.0, 6.0, 1.8), m_wall, m_trim, colliders)
	CSMapKit.add_wall(root, Vector3(0.0, 0.0,  HALF_L), Vector3(HALF_W * 2.0 + 2.0, 6.0, 1.8), m_wall, m_trim, colliders)
	CSMapKit.add_wall(root, Vector3(-HALF_W, 0.0, 0.0), Vector3(1.8, 5.8, HALF_L * 2.0 + 2.0), m_wall2, m_trim, colliders)
	CSMapKit.add_wall(root, Vector3( HALF_W, 0.0, 0.0), Vector3(1.8, 5.8, HALF_L * 2.0 + 2.0), m_wall, m_trim, colliders)

	# 3. ELEVATED VIP SNIPER'S NEST WINDOW (+1.5m) OPEN TO JUNGLE + CONNECTOR + A STAIRS (+1.5m)!
	CSMapKit.add_platform(root, -4.5, 14.5, -19.5, -11.5, 1.5, 0.0, m_floor, m_wall2, m_trim, colliders)
	CSMapKit.add_stairs(root, -3.5, 2.5, -25.5, -19.4, 0.0, 1.5, "z", 6, 0.0, m_road, m_trim, ramps, colliders)
	CSMapKit.add_stairs(root, 14.4, 19.4, -18.5, -12.5, 1.5, 0.0, "x", 6, 0.0, m_road, m_trim, ramps, colliders)
	CSMapKit.add_stairs(root, 4.5, 10.5, -11.6, -4.5, 1.5, 0.0, "z", 6, 0.0, m_road, m_trim, ramps, colliders)
	# VIP Window Walls: East wall 4.0m doorway into Jungle + Tight 2.8m VIP Window aperture (X=-1.6..+1.2)!
	CSMapKit.add_wall(root, Vector3(-4.2, 1.5, -15.5), Vector3(1.2, 3.6, 8.2), m_wall, m_trim, colliders)
	CSMapKit.add_wall(root, Vector3( 3.8, 1.5, -12.6), Vector3(1.2, 3.6, 2.4), m_wall, m_trim, colliders)
	CSMapKit.add_wall(root, Vector3( 3.8, 1.5, -18.7), Vector3(1.2, 3.6, 1.8), m_wall, m_trim, colliders)
	CSMapKit.add_box(root, Vector3(3.8, 1.5 + 3.25, -15.8), Vector3(1.3, 0.85, 4.2), m_trim, colliders) # Doorway lintel!
	CSMapKit.add_box(root, Vector3(-0.2, 1.5 + 0.48, -11.8), Vector3(8.2, 0.96, 0.9), m_wall, colliders)
	CSMapKit.add_box(root, Vector3(-2.9, 1.5 + 1.95, -11.8), Vector3(2.6, 2.15, 0.9), m_wall, colliders) # VIP left jam -> 2.8m aperture!
	CSMapKit.add_box(root, Vector3( 2.5, 1.5 + 1.95, -11.8), Vector3(2.6, 2.15, 0.9), m_wall, colliders) # VIP right jam -> 2.8m aperture!
	CSMapKit.add_box(root, Vector3(-0.2, 1.5 + 0.98, -11.8), Vector3(8.4, 0.14, 1.15), m_wood, null)
	CSMapKit.add_box(root, Vector3(-0.2, 1.5 + 3.25, -11.8), Vector3(8.4, 0.90, 1.10), m_wall, colliders)
	CSMapKit.add_box(root, Vector3(-0.2, 1.5 + 3.85, -15.5), Vector3(9.4, 0.48, 8.6), m_roof, colliders)
	CSMapKit.add_interior_lamp(root, Vector3(-0.2, 1.5 + 3.55, -15.5), Color(1.0, 0.84, 0.56), 1.4, 10.0)
	# Jungle North Shield Wall + Connector East Seal Wall (seals 7.0m Mid-East -> A-Site open bypass cleanly!)
	CSMapKit.add_wall(root, Vector3(9.2, 1.5, -19.2), Vector3(9.6, 3.6, 1.1), m_wall, m_trim, colliders)
	CSMapKit.add_wall(root, Vector3(3.8, 0.0, -7.8), Vector3(1.4, 5.2, 7.6), m_wall2, m_trim, colliders)
	CSMapKit.add_wall(root, Vector3(15.2, 0.0, -1.2), Vector3(8.4, 5.2, 7.8), m_wall2, m_trim, colliders)
	# Mid-East Building moved inward (west face at X=+8.5); skip east balconies where A-Ramp covered gallery joins!
	CSMapKit.add_building(root, Vector3(13.8, 0.0, 11.5), Vector3(10.6, 7.8, 18.0), m_wall, m_trim, m_roof, m_shut, colliders, false, m_awn_r, "-x", ["+x"])

	# 4. ELEVATED A PALACE (+2.2m) WITH DROP-DOWN BALCONY + A RAMP + SANDWICH COVER!
	CSMapKit.add_platform(root, 36.5, 44.5, -13.0, 16.0, 2.2, 0.0, m_floor, m_wall, m_trim, colliders)
	CSMapKit.add_stairs(root, 36.8, 44.0, 15.8, 24.0, 2.2, 0.0, "z", 8, 0.0, m_road, m_trim, ramps, colliders)
	CSMapKit.add_box(root, Vector3(40.5, 2.2 + 3.6, 4.0), Vector3(8.5, 0.50, 24.0), m_roof, colliders)
	for pz in [-6.0, 2.0, 10.0]:
		CSMapKit.add_box(root, Vector3(36.9, 2.2 + 1.8, pz), Vector3(0.95, 3.6, 0.95), m_wall, colliders)
	# Short Palace side rail leaving north end (Z=-13..-9.2) cleanly open for Palace drop-down onto A Site!
	CSMapKit.add_wall(root, Vector3(36.9, 2.2, -7.5), Vector3(0.55, 0.95, 2.4), m_wall2, m_trim, colliders)
	CSMapKit.add_interior_lamp(root, Vector3(40.5, 2.2 + 3.3, 4.0), Color(1.0, 0.80, 0.45), 1.5, 11.0)
	# A-Ramp Covered Gallery Roof finished with terracotta clay tiles, stone cornice & grounded masonry support columns!
	CSMapKit.add_box(root, Vector3(28.0, 4.85, 8.0), Vector3(17.5, 0.44, 12.5), m_wall, colliders)
	CSMapKit.add_box(root, Vector3(28.0, 5.18, 8.0), Vector3(17.9, 0.24, 12.9), m_roof, null)
	CSMapKit.add_box(root, Vector3(28.0, 4.60, 8.0), Vector3(17.8, 0.14, 12.8), m_trim, null)
	CSMapKit.add_box(root, Vector3(20.0, 2.40, 2.2), Vector3(0.85, 4.80, 0.85), m_wall, colliders)
	CSMapKit.add_box(root, Vector3(20.0, 2.40, 13.8), Vector3(0.85, 4.80, 0.85), m_wall, colliders)
	CSMapKit.add_box(root, Vector3(35.8, 2.40, 2.2), Vector3(0.85, 4.80, 0.85), m_wall, colliders)
	CSMapKit.add_interior_lamp(root, Vector3(28.0, 4.55, 8.0), Color(1.0, 0.82, 0.52), 1.4, 11.0)

	# 5. BOMBSITE A (Ticket, Triple, Default, Firebox, Tetris + Authentic Sandwich Cover!)
	CSMapKit.add_box(root, Vector3(19.8, 1.18, -33.2), Vector3(4.2, 2.36, 4.2), m_wall2, colliders)
	CSMapKit.add_box(root, Vector3(19.8, 2.48, -33.2), Vector3(4.8, 0.28, 4.8), m_roof, null)
	CSMapKit.add_crate_stack(root, Vector3(16.6, 0.0, -33.2), 0.0, 1.0, false, true, colliders, cover_props, penetrable)
	CSMapKit.add_crate_stack(root, Vector3(24.5, 0.0, -21.0), 0.04, 1.0, true, false, colliders, cover_props)
	CSMapKit.add_crate_stack(root, Vector3(26.3, 0.0, -21.0), 0.0,  1.0, false, false, colliders, cover_props)
	CSMapKit.add_crate_stack(root, Vector3(31.0, 0.0, -26.5), -0.10, 1.0, false, true, colliders, cover_props, penetrable)
	CSMapKit.add_crate_stack(root, Vector3(35.8, 0.0, -25.0), 0.08, 1.0, true, false, colliders, cover_props)
	# Tetris + Sandwich chest-high wall between Stairs & Tetris!
	CSMapKit.add_crate_stack(root, Vector3(25.2, 0.0, -8.5),  0.10, 0.96, false, true, colliders, cover_props, penetrable)
	CSMapKit.add_crate_stack(root, Vector3(27.0, 0.0, -8.2),  0.0,  1.0,  false, false, colliders, cover_props)
	CSMapKit.add_wall(root, Vector3(22.2, 0.0, -13.5), Vector3(1.2, 1.35, 4.2), m_wall2, m_trim, colliders) # Sandwich cover!
	CSMapKit.add_sandbags(root, Vector3(33.2, 0.0, -16.2), 0.12, colliders) # Under-Palace cover!
	CSMapKit.add_wall(root, Vector3(14.0, 0.0, -29.0), Vector3(1.8, 4.8, 8.0), m_wall, m_trim, colliders)

	# 6. ELEVATED B APARTMENTS (+1.8m) + B CARGO CART + COMPLETE MARKET/KITCHEN + B SITE!
	CSMapKit.add_platform(root, -44.5, -36.5, -12.5, 20.0, 1.8, 0.0, m_floor, m_wall2, m_trim, colliders)
	CSMapKit.add_stairs(root, -44.0, -36.8, 19.8, 28.0, 1.8, 0.0, "z", 8, 0.0, m_road, m_trim, ramps, colliders)
	CSMapKit.add_box(root, Vector3(-40.5, 1.8 + 3.4, 5.5), Vector3(8.5, 0.48, 29.0), m_roof, colliders)
	# East wall of B Apts now has opening at Z=-4.8..-0.6 for Underpass-to-Apts stairs!
	CSMapKit.add_wall(root, Vector3(-36.9, 1.8,  9.5), Vector3(0.95, 3.3, 19.5), m_wall, m_trim, colliders)
	CSMapKit.add_wall(root, Vector3(-36.9, 1.8, -7.2), Vector3(0.55, 0.92, 4.2), m_wall2, m_trim, colliders) # Balcony rail (north end open for drop!)
	CSMapKit.add_interior_lamp(root, Vector3(-40.5, 1.8 + 3.1, 10.0), Color(1.0, 0.80, 0.48), 1.45, 12.0)
	CSMapKit.add_interior_lamp(root, Vector3(-40.5, 1.8 + 3.1, -4.0), Color(1.0, 0.80, 0.48), 1.45, 12.0)
	# Authentic Moroccan Bazaar Cargo Cart at B Van (positioned with >1.8m capsule clearance for B_VAN_SIDE -> B_SITE!)
	CSMapKit.add_supply_cart_cover(root, Vector3(-33.8, 0.0, -15.4), 0.14, "bazaar", colliders, cover_props, penetrable)
	CSMapKit.add_crate_stack(root, Vector3(-33.6, 0.0, -12.6), 0.0, 0.92, false, true, colliders, cover_props, penetrable)

	# Complete Market / Kitchen Building WITH West Wall + Market Doorway + Tight 2.2m Market Window + East Exit!
	CSMapKit.add_wall(root, Vector3(-16.5, 0.0, -37.0), Vector3(9.5, 4.8, 1.4), m_wall2, m_trim, colliders)
	CSMapKit.add_wall(root, Vector3(-12.2, 0.0, -28.8), Vector3(1.4, 4.8, 5.2), m_wall, m_trim, colliders) # East exit open Z=-36..-31.5!
	CSMapKit.add_wall(root, Vector3(-21.0, 0.0, -28.2), Vector3(1.2, 4.8, 4.4), m_wall2, m_trim, colliders) # West wall south of door
	CSMapKit.add_wall(root, Vector3(-21.0, 0.0, -36.0), Vector3(1.2, 4.8, 2.2), m_wall2, m_trim, colliders) # West wall north -> clean 3.8m Market Door!
	CSMapKit.add_box(root, Vector3(-21.0, 4.25, -32.6), Vector3(1.4, 1.10, 4.4), m_trim, colliders) # Market Door lintel!
	CSMapKit.add_box(root, Vector3(-16.5, 0.48, -26.0), Vector3(8.2, 0.96, 1.2), m_wall2, colliders) # Market Window sill!
	CSMapKit.add_box(root, Vector3(-19.3, 2.40, -26.0), Vector3(3.4, 2.95, 1.2), m_wall2, colliders) # Market Window left wall -> 2.2m aperture!
	CSMapKit.add_box(root, Vector3(-13.8, 2.40, -26.0), Vector3(3.2, 2.95, 1.2), m_wall2, colliders) # Market Window right wall -> 2.2m aperture!
	CSMapKit.add_box(root, Vector3(-16.5, 4.30, -26.0), Vector3(9.2, 1.0, 1.4), m_trim, colliders)
	CSMapKit.add_box(root, Vector3(-16.5, 4.95, -31.5), Vector3(10.0, 0.48, 11.8), m_roof, colliders)
	CSMapKit.add_interior_lamp(root, Vector3(-16.5, 4.65, -31.5), Color(1.0, 0.85, 0.60), 1.4, 11.0)
	CSMapKit.add_arch_portal(root, Vector3(-14.5, 0.0, -15.5), 5.4, 3.8, 1.8, PI * 0.5, m_wall, m_trim, colliders)
	# Mid-West Building extended flush to B-Apts X=-36.5 (SEALS 10.1m west macro bypass leak!)
	CSMapKit.add_building(root, Vector3(-25.1, 0.0, 10.5), Vector3(22.4, 7.6, 16.5), m_wall2, m_trim, m_roof, m_shut, colliders, false, null, "none", ["-z", "-x"])

	# B Site Cover: Pillar, Default Crates, Bench & Barrels
	CSMapKit.add_box(root, Vector3(-27.5, 2.3, -24.5), Vector3(2.4, 4.6, 2.4), m_wall, colliders)
	CSMapKit.add_box(root, Vector3(-27.5, 4.72, -24.5), Vector3(2.8, 0.28, 2.8), m_trim, null)
	CSMapKit.add_crate_stack(root, Vector3(-31.5, 0.0, -23.5), 0.10, 1.0, true, false, colliders, cover_props)
	CSMapKit.add_prop(root, CSMapKit.BENCH_GLB, Vector3(-39.5, 0.0, -33.5), 0.15, Vector3.ONE * 1.15, colliders, Vector3(2.80, 1.0, 0.82), cover_props)
	CSMapKit.add_prop(root, CSMapKit.BARREL_GLB, Vector3(-23.0, 0.0, -15.0), 0.0, Vector3.ONE * 1.15, colliders, Vector3(0.88, 1.25, 0.88), cover_props)

	# Mid Top-Mid Tactical Cover
	CSMapKit.add_crate_stack(root, Vector3(-2.6, 0.0, 12.0), 0.12, 1.0, true, false, colliders, cover_props)
	CSMapKit.add_crate_stack(root, Vector3( 3.2, 0.0, 18.5), -0.18, 1.0, false, true, colliders, cover_props, penetrable)
	CSMapKit.add_barrier(root, Vector3( 0.0, 0.0, 29.0), 0.0, colliders, cover_props)
	CSMapKit.add_barrier(root, Vector3( 0.0, 0.0, -31.0), 0.0, colliders, cover_props)
	# T-Spawn Moroccan Bazaar market courtyard framing (eliminates empty spawn plaza!)
	CSMapKit.add_crate_stack(root, Vector3(-15.5, 0.0, 39.0), 0.18, 0.94, false, true, colliders, cover_props, penetrable)
	CSMapKit.add_crate_stack(root, Vector3( 15.5, 0.0, 39.0), -0.14, 0.94, false, true, colliders, cover_props, penetrable)

	var site_a := Vector2(28.0, -21.5)
	var site_b := Vector2(-28.5, -22.5)
	CSMapKit.add_site_paint(root, site_a, 0.0, 6.8, "A", m_site_a, m_trim, Vector3(28.0, 3.6, -43.0), 0.0)
	CSMapKit.add_site_paint(root, site_b, 0.0, 6.8, "B", m_site_b, m_trim, Vector3(-28.5, 3.6, -43.0), 0.0)

	# 7. MOROCCAN MEDINA SKYLINE, IRON LANTERN POSTS & GROUNDED STONE TREE BED (ZERO floating cables or neon planks!)
	var bldgs := [
		[Vector3(-56.0, 0.0, -22.0), Vector3(16.0, 13.5, 34.0), m_wall,  m_awn_g, "+x"],
		[Vector3(-56.0, 0.0,  22.0), Vector3(16.0, 11.5, 28.0), m_wall2, m_awn_t, "+x"],
		[Vector3( 56.0, 0.0, -20.0), Vector3(16.0, 14.0, 32.0), m_wall,  m_awn_r, "-x"],
		[Vector3( 56.0, 0.0,  22.0), Vector3(16.0, 12.5, 28.0), m_wall2, m_awn_g, "-x"],
		[Vector3(-22.0, 0.0, -56.0), Vector3(32.0, 15.0, 16.0), m_wall,  m_awn_t, "+z"],
		[Vector3( 24.0, 0.0, -56.0), Vector3(30.0, 16.0, 16.0), m_wall2, m_awn_r, "+z"],
		[Vector3(  0.0, 0.0,  56.0), Vector3(54.0, 13.0, 16.0), m_wall,  m_awn_g, "-z"],
	]
	for bd in bldgs:
		CSMapKit.add_building(root, bd[0], bd[1], bd[2], m_trim, m_roof, m_shut, null, false, bd[3], bd[4])
	for pp in [
		[Vector3(49.5, 0.0, -42.0), 0.5, 6.8], [Vector3(-49.5, 0.0, -42.0), 1.9, 6.5],
		[Vector3(49.0, 0.0,  38.0), 2.4, 6.2], [Vector3(-49.0, 0.0,  38.0), 0.8, 6.4],
		[Vector3( 0.0, 0.0, -48.5), 1.2, 6.0],
	]:
		CSMapKit.add_prop(root, CSMapKit.PALM_GLB, pp[0], float(pp[1]), Vector3.ONE * float(pp[2]))
	for lp in [Vector3(7.5, 0.0, 2.2), Vector3(-13.0, 0.0, -7.5), Vector3(22.0, 0.0, -37.5), Vector3(-24.0, 0.0, -37.5)]:
		CSMapKit.add_iron_lamppost(root, lp, 0.0)
	# Authentic open Mirage Mid courtyard (zero intrusive street-spanning pergolas!)
	CSMapKit.add_street_curb(root, Vector3(  8.0, 0.07, 11.5), 17.5, 0.0, m_trim)
	CSMapKit.add_street_curb(root, Vector3(-13.8, 0.07, 10.5), 16.0, 0.0, m_trim)
	CSMapKit.add_sandbags(root, Vector3(12.8, 1.5, -13.0), 0.0, colliders)
	CSMapKit.add_sandbags(root, Vector3(-22.2, 0.0, -28.4), 0.15, colliders)
	# Hanging tapestry on bare awning-free Jungle wall ONLY (ZERO overlap with Mid awnings or wall lanterns!)
	CSMapKit.add_hanging_rug(root, Vector3( 14.95, 2.8, -29.0), PI * 0.5, 2.6, 2.0, m_awn_t, m_trim)
	for acp in [
		[Vector3(8.4, 3.8, 16.0), -PI * 0.5], [Vector3(-13.9, 3.8, 15.0), PI * 0.5],
		[Vector3(-12.2, 3.6, -28.0), PI * 0.5], [Vector3(4.5, 3.6, -11.2), 0.0],
	]:
		CSMapKit.add_wall_ac(root, acp[0], float(acp[1]))
	for wl in [Vector3(8.2, 2.4, 4.5), Vector3(-13.6, 2.4, 4.5), Vector3(-13.0, 2.4, -14.5), Vector3(15.2, 2.4, -25.0)]:
		CSMapKit.add_wall_lantern(root, wl)
	CSMapKit.add_stone_tree_bed(root, Vector3(-6.2, 0.0, 22.5), CSMapKit.PALM_GLB, 3.5, m_trim, colliders, cover_props)
	# Period wooden merchant crate (replaces sci-fi blue-LED military box!)
	CSMapKit.add_crate_stack(root, Vector3(6.8, 0.0, 21.0), -0.18, 1.0, false, true, colliders, cover_props, penetrable)
	CSMapKit.add_prop(root, CSMapKit.CASK_GLB, Vector3(-9.5, 0.0, 23.0), 0.4, Vector3.ONE * 1.15)
	CSMapKit.add_prop(root, CSMapKit.CASK_GLB, Vector3( 9.5, 0.0, 23.0), 0.8, Vector3.ONE * 1.15)
	CSMapKit.add_landscape_surround(root, false, m_dune)

	# 8. True AStar3D Navigation Graph WITH VIP->Jungle, Underpass->B Apts, Market Door & One-Way Balcony Drops!
	var named := {
		"T_SPAWN":    Vector2(0.0, 36.5),
		"T_MID_E":    Vector2(6.5, 31.0),
		"T_MID_W":    Vector2(-6.5, 31.0),
		"T_EAST_M":   Vector2(14.0, 34.0),
		"T_EAST":     Vector2(29.5, 31.0),
		"T_WEST_M":   Vector2(-14.0, 34.0),
		"T_WEST":     Vector2(-32.0, 32.0),
		"PAL_BASE":   Vector2(40.5, 26.0),
		"PAL_TOP":    Vector2(40.5, 15.0),
		"PAL_MID":    Vector2(40.5, 4.0),
		"PAL_BALC":   Vector2(40.0, -11.0),
		"A_RAMP_S":   Vector2(29.5, 16.0),
		"A_RAMP_N":   Vector2(29.5, 0.0),
		"A_LONG_N":   Vector2(30.0, -11.0),
		"A_MID_SW":   Vector2(20.8, -19.5),
		"A_SITE":     Vector2(28.5, -24.0),
		"A_SITE_N":   Vector2(24.5, -29.5),
		"A_BACK":     Vector2(31.0, -32.5),
		"A_CT_N":     Vector2(26.5, -39.0),
		"A_STAIRS":   Vector2(16.5, -15.5),
		"A_CATWALK":  Vector2(9.0, -15.5),
		"VIP_ROOM":   Vector2(-0.2, -13.2),
		"CONN_BASE":  Vector2(7.0, -2.5),
		"VIP_BACK":   Vector2(-0.5, -26.5),
		"CT_MID_E":   Vector2(5.5, -31.5),
		"MID_SOUTH":  Vector2(1.0, 22.0),
		"MID_DOORS":  Vector2(0.0, 4.0),
		"MID_NORTH":  Vector2(-4.5, -6.5),
		"UNDER_S":    Vector2(-11.0, 12.0),
		"UNDER_N":    Vector2(-11.0, -2.7),
		"UNDER_STAIR":Vector2(-24.0, -2.7),
		"B_CONN":     Vector2(-14.5, -15.5),
		"B_SITE":     Vector2(-26.5, -20.0),
		"B_EAST":     Vector2(-24.8, -25.8),
		"B_NORTH":    Vector2(-27.5, -31.5),
		"B_BACK":     Vector2(-35.5, -30.0),
		"B_VAN_SIDE": Vector2(-30.0, -11.2),
		"APTS_BASE":  Vector2(-40.5, 29.0),
		"APTS_TOP":   Vector2(-40.5, 19.0),
		"APTS_MID":   Vector2(-40.5, -2.7),
		"APTS_BALC":  Vector2(-40.0, -10.5),
		"MARKET_DOOR":Vector2(-21.0, -32.6),
		"MARKET_IN":  Vector2(-16.0, -32.6),
		"MARKET_E":   Vector2(-10.5, -34.0),
		"CT_A":       Vector2(11.0, -39.0),
		"CT_SPAWN":   Vector2(0.0, -37.5),
		"CT_B":       Vector2(-8.5, -38.5),
	}
	var wp_y := {
		"PAL_TOP": 2.2, "PAL_MID": 2.2, "PAL_BALC": 2.2,
		"A_STAIRS": 0.75, "A_CATWALK": 1.5, "VIP_ROOM": 1.5,
		"APTS_TOP": 1.8, "APTS_MID": 1.8, "APTS_BALC": 1.8,
		"UNDER_N": -0.35, "UNDER_STAIR": 0.0,
	}
	var edges := [
		["T_SPAWN", "T_EAST_M"], ["T_EAST_M", "T_EAST"], ["T_EAST", "A_RAMP_S"],
		["A_RAMP_S", "A_RAMP_N"], ["A_RAMP_N", "A_LONG_N"], ["A_LONG_N", "A_SITE"],
		["T_EAST", "PAL_BASE"], ["PAL_BASE", "PAL_TOP"], ["PAL_TOP", "PAL_MID"], ["PAL_MID", "PAL_BALC"],
		["A_SITE", "A_SITE_N"], ["A_SITE_N", "A_BACK"], ["A_SITE_N", "A_MID_SW"], ["A_MID_SW", "A_STAIRS"], ["A_STAIRS", "A_CATWALK"],
		["A_CATWALK", "VIP_ROOM"], ["VIP_ROOM", "VIP_BACK"],
		["A_CATWALK", "CONN_BASE"], ["CONN_BASE", "MID_DOORS"], ["A_BACK", "A_CT_N"], ["A_CT_N", "CT_A"],
		["CT_A", "CT_SPAWN"], ["CT_SPAWN", "CT_MID_E"], ["CT_MID_E", "VIP_BACK"], ["CT_SPAWN", "CT_B"],
		["T_SPAWN", "T_MID_E"], ["T_MID_E", "MID_SOUTH"], ["T_SPAWN", "T_MID_W"], ["T_MID_W", "MID_SOUTH"],
		["MID_SOUTH", "MID_DOORS"], ["MID_DOORS", "MID_NORTH"],
		["MID_NORTH", "B_CONN"], ["B_CONN", "B_SITE"], ["B_SITE", "B_EAST"], ["B_EAST", "B_NORTH"], ["B_NORTH", "B_BACK"],
		["B_SITE", "B_VAN_SIDE"], ["B_NORTH", "MARKET_DOOR"], ["MARKET_DOOR", "MARKET_IN"], ["MARKET_IN", "MARKET_E"], ["MARKET_E", "CT_B"],
		["T_SPAWN", "T_WEST_M"], ["T_WEST_M", "UNDER_S"], ["UNDER_S", "UNDER_N"], ["UNDER_N", "MID_NORTH"],
		["UNDER_N", "UNDER_STAIR"], ["UNDER_STAIR", "APTS_MID"],
		["T_WEST_M", "T_WEST"], ["T_WEST", "APTS_BASE"], ["APTS_BASE", "APTS_TOP"], ["APTS_TOP", "APTS_MID"], ["APTS_MID", "APTS_BALC"],
	]
	var one_way := [
		["PAL_BALC", "A_LONG_N"],
		["APTS_BALC", "B_VAN_SIDE"],
	]
	var nav := CSMapKit.build_astar(named, edges, wp_y, one_way, ["PAL_BALC", "PAL_MID", "APTS_BALC", "APTS_MID"])
	CSMapKit.batch_static_boxes(root)

	return {
		"map_id": "de_mirage",
		"name_cn": "荒漠迷城",
		"short": "Mirage",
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
		"site_b_y": 0.0,
		"site_radius": 7.0,
		"ct_spawns": [Vector2(0.0, -37.5), Vector2(-4.5, -38.0), Vector2(4.5, -38.0), Vector2(-8.5, -37.0), Vector2(8.5, -37.0)],
		"t_spawns":  [Vector2(0.0, 36.5), Vector2(-4.5, 37.5), Vector2(4.5, 37.5), Vector2(-9.0, 36.0), Vector2(9.0, 36.0)],
		"callouts": [
			{"rect": Rect2(16.0, -35.0, 26.0, 24.0), "name": "A 包点 · 三箱 / 三明治"},
			{"rect": Rect2(36.0, -13.0, 9.0, 37.0),  "name": "A 二楼宫殿 · Palace (+2.2m)"},
			{"rect": Rect2(20.0, -10.0, 16.0, 26.0), "name": "A 斜坡 · 俄罗斯方块"},
			{"rect": Rect2(4.0, -20.0, 15.0, 15.0),  "name": "A 跳台 · 丛林 & 连接 (+1.5m)"},
			{"rect": Rect2(-5.0, -21.0, 9.5, 10.0),  "name": "中路 VIP 狙击窗 (+1.5m)"},
			{"rect": Rect2(-14.5, -5.0, 7.0, 16.0),  "name": "中路下水道 · 连通B二楼"},
			{"rect": Rect2(-44.0, -35.0, 27.0, 24.0),"name": "B 包点 · 货车位 & 柱子"},
			{"rect": Rect2(-45.0, -13.0, 9.0, 41.0), "name": "B 二楼公寓 · Apts (+1.8m)"},
			{"rect": Rect2(-22.0, -38.0, 11.0, 13.0),"name": "B 超市厨房 · Market"},
			{"rect": Rect2(-12.0, -43.0, 24.0, 12.0),"name": "CT 出生点 · 售票亭北"},
			{"rect": Rect2(-16.0, 30.0, 32.0, 13.0), "name": "T 出生点 · 摩洛哥集市"},
		],
	}
