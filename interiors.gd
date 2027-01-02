extends Node3D

# ==============================================================================
# 《风屿行者》无缝可进入立体室内空间系统 (High-Craft PBR 3D Interiors)
#   1. 风铃湾海边咖啡厅室内大厅 (Windbell Café Lounge) — Poly Haven teak wood flooring,
#      ceramic wall tiles, sculpted PBR marble/oak espresso bar w/ dual-group copper machine &
#      glass pastry dome, carved walnut/velvet bistro seating, Edison pendant lamps & indoor GI fill!
#   2. 镜海都会「赤隼」霓虹改装车库室内大厅 (Mirror City Skywake Auto-Lounge) — Corrugated steel
#      walls, dark speckled epoxy floor, heavy H-beam 4-post hydraulic lift w/ diamond-plate ramps,
#      rolling mechanics tool cabinets + racing tire stacks, holographic Pay'n'Spray console & repair!
# ==============================================================================

const Art = preload("res://platform/render/art.gd")
const Island = preload("res://island.gd")

const ESPRESSO_BAR_SCENE = preload("res://assets/props/espresso_bar_pro.glb")
const BISTRO_SET_SCENE = preload("res://assets/props/bistro_set_pro.glb")
const GARAGE_LIFT_SCENE = preload("res://assets/props/garage_lift_pro.glb")
const TOOL_CABINET_SCENE = preload("res://assets/props/tool_cabinet_pro.glb")
const PENTHOUSE_BED_SCENE = preload("res://assets/props/penthouse_bed_pro.glb")
const COASTAL_SOFA_SCENE = preload("res://assets/props/coastal_sofa_pro.glb")
const COOLER_SCENE = preload("res://assets/props/beverage_cooler_pro.glb")
const GONDOLA_SCENE = preload("res://assets/props/mart_gondola_pro.glb")
const CHECKOUT_SCENE = preload("res://assets/props/checkout_pos_pro.glb")
const CASH_BAG_SCENE = preload("res://assets/props/cash_bag_pro.glb")
const DYNO_SCENE = preload("res://assets/props/dyno_console_pro.glb")
const PENDANT_SCENE = preload("res://assets/props/pendant_lamp_pro.glb")
const SURFBOARD_SCENE = preload("res://assets/props/coastal_surfboard_pro.glb")
const MEDIA_SCENE = preload("res://assets/props/penthouse_media_pro.glb")
const PLANTER_SCENE = preload("res://assets/props/ceramic_planter_pro.glb")
static var _cooler_header_mats := {}
static var _board_paint_mats := {}
const CASHIER_SCENE = preload("res://assets/chars/muyu_pro.glb")
const FERN_SCENE = preload("res://assets/nature/fern.glb")
const ANIME_SHADER = preload("res://shaders/anime_char.gdshader")

# Genuine Poly Haven CC0 1K Photographic PBR Surface Maps already in project assets!
const TEX_TEAK_D = preload("res://assets/world/bus_shelter_teak_deck_diff.webp")
const TEX_TEAK_N = preload("res://assets/world/bus_shelter_teak_deck_nor.webp")
const TEX_CONC_D = preload("res://assets/world/bus_shelter_concrete_diff.webp")
const TEX_CONC_N = preload("res://assets/world/bus_shelter_concrete_nor.webp")
const TEX_CORR_D = preload("res://assets/world/bus_shelter_corrugated_diff.webp")
const TEX_CORR_N = preload("res://assets/world/bus_shelter_corrugated_nor.webp")

var game: Node
var world: Island
var art := Art.new()
var time := 0.0

var zones: Array[Dictionary] = []
var current_interior := ""
var current_interior_sub := ""

var _mat_teak: StandardMaterial3D
var _mat_plinth: StandardMaterial3D
var _mat_tile_wall: StandardMaterial3D
var _mat_mart_floor: StandardMaterial3D
var _mat_epoxy_floor: StandardMaterial3D
var _mat_corr_wall: StandardMaterial3D

func setup(owner: Node):
	game = owner
	world = game.world
	name = "EnterableInteriors"
	_init_pbr_materials()
	rebuild()

func _make_triplanar_pbr(diff: Texture2D, nor: Texture2D, tint: Color, rough: float, metal: float, tile_scale: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_texture = diff
	m.albedo_color = tint
	m.normal_enabled = true
	m.normal_texture = nor
	m.normal_scale = 0.85
	m.roughness = rough
	m.metallic = metal
	m.uv1_triplanar = true
	m.uv1_world_triplanar = false
	m.uv1_scale = Vector3.ONE * tile_scale
	return m

func _init_pbr_materials():
	_mat_teak = _make_triplanar_pbr(TEX_TEAK_D, TEX_TEAK_N, Color(1.06, 0.96, 0.86), 0.56, 0.04, 0.36)
	_mat_plinth = _make_triplanar_pbr(TEX_CONC_D, TEX_CONC_N, Color(0.74, 0.78, 0.82), 0.84, 0.02, 0.32)
	# Warm clean architectural plaster/ceramic interior wall (replaces rough castle stone block pattern!)
	_mat_tile_wall = StandardMaterial3D.new()
	_mat_tile_wall.albedo_color = Color(0.86, 0.84, 0.80)
	_mat_tile_wall.roughness = 0.72
	_mat_tile_wall.metallic = 0.02
	_mat_mart_floor = _make_triplanar_pbr(TEX_CONC_D, TEX_CONC_N, Color(0.68, 0.72, 0.76), 0.42, 0.06, 0.34)
	_mat_epoxy_floor = _make_triplanar_pbr(TEX_CONC_D, TEX_CONC_N, Color(0.46, 0.52, 0.58), 0.26, 0.14, 0.28)
	_mat_corr_wall = _make_triplanar_pbr(TEX_CORR_D, TEX_CORR_N, Color(0.44, 0.52, 0.60), 0.60, 0.18, 0.42)

func rebuild():
	for c in get_children(): c.queue_free()
	zones.clear()
	current_interior = ""
	current_interior_sub = ""
	world = game.world
	if not world: return
	# Multi-Map Biome Isolation: Pacific Windbell Café Lounge & Mirror City interiors only exist on Map 0 (PACIFIC)!
	if world.map_id != Island.MapId.PACIFIC:
		visible = false
		return
	visible = true
	_build_windbell_cafe_lounge()
	_build_mirror_auto_lounge()
	_build_mirror_convenience_store()
	_build_mirror_safehouse_penthouse()
	var start_eye := world.point(Island.START)
	for z in zones:
		var zr: Node3D = z.get("root")
		if is_instance_valid(zr):
			zr.visible = start_eye.distance_squared_to(Vector3(z.center)) < 165.0 * 165.0

func _add_piece(parent: Node3D, shape: String, at: Vector3, sz: Vector3, col, glow := 0.0, rot := Vector3.ZERO, vis_end := 260.0) -> MeshInstance3D:
	var m := art.piece(parent, shape, at, sz, col, glow, rot)
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	m.visibility_range_end = vis_end
	return m

func _add_pbr_box(parent: Node3D, at: Vector3, sz: Vector3, mat: Material, vis_end := 340.0, shadow := false) -> MeshInstance3D:
	var m := art.mesh_node(parent, art.shapes.box, mat, at)
	m.scale = sz
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	m.visibility_range_end = vis_end
	return m

func _add_glb(parent: Node3D, scene: PackedScene, at: Vector3, yaw := 0.0, scale_v := Vector3.ONE, vis_end := 280.0) -> Node3D:
	var inst := scene.instantiate() as Node3D
	inst.position = at
	inst.rotation.y = yaw
	inst.scale = scale_v
	for mi_n in inst.find_children("*", "MeshInstance3D", true, false):
		var mi := mi_n as MeshInstance3D
		if mi:
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mi.visibility_range_end = vis_end
	parent.add_child(inst)
	return inst

func _build_windbell_cafe_lounge():
	# Seamless Walk-In Coastal Glass & Teak Café Lounge positioned cleanly west of Windbell Café terrace!
	var center_xz := Vector2(-32.5, 560.5)
	var base_gy: float = world.height(center_xz)
	if base_gy < Island.SEA + 2.0: return
	var yaw := 0.70  # Wide open +Z doorway faces SE directly toward Windbell Café patio & coastal overlook!
	var max_gy := base_gy
	var ca := cos(yaw); var sa := sin(yaw)
	for lx: float in [-4.5, 0.0, 4.5]:
		for lz: float in [-3.5, 0.0, 3.5]:
			var wx := center_xz.x + lx * ca + lz * sa
			var wz := center_xz.y - lx * sa + lz * ca
			max_gy = maxf(max_gy, float(world.height(Vector2(wx, wz))))
	var floor_y := max_gy + 0.28
	var root := art.node(self, Vector3(center_xz.x, floor_y, center_xz.y))
	root.rotation.y = yaw

	# Deep Poly Haven concrete foundation plinth (4.2m deep -> ZERO hillside floating!) + teak floor + 6 grounded stairs w/ cheek walls!
	_add_pbr_box(root, Vector3(0., -2.10, 0.), Vector3(8.9, 4.20, 6.9), _mat_plinth, 360.0)
	_add_pbr_box(root, Vector3(0., 0.04, 0.), Vector3(8.4, 0.14, 6.4), _mat_teak, 360.0)
	for si in 6:
		var sf := float(si + 1)
		var step_top := -0.22 * sf + 0.14
		var step_h := maxf(0.45, step_top - (-2.35))
		_add_pbr_box(root, Vector3(0.0, step_top - step_h * 0.5, 3.03 + 0.42 * sf), Vector3(5.6, step_h, 0.50), _mat_teak, 280.0)
	for cside: float in [-2.92, 2.92]:
		for si_c in 3:
			var ctop := 0.06 - float(si_c) * 0.44
			var ch_w := maxf(0.6, ctop - (-2.40))
			_add_pbr_box(root, Vector3(cside, ctop - ch_w * 0.5, 3.72 + float(si_c) * 0.92), Vector3(0.26, ch_w, 0.96), _mat_plinth, 280.0)

	# Structural brushed-steel corner columns + Poly Haven ceramic tiled back/side walls w/ teak wainscoting!
	for cx: float in [-4.05, 4.05]:
		for cz: float in [-3.05, 3.05]:
			_add_piece(root, "box", Vector3(cx, 1.75, cz), Vector3(0.24, 3.5, 0.24), "283644")
	_add_pbr_box(root, Vector3(0., 1.72, -3.05), Vector3(8.2, 3.4, 0.20), _mat_tile_wall, 320.0)
	_add_pbr_box(root, Vector3(0., 0.56, -2.92), Vector3(8.0, 1.06, 0.08), _mat_teak, 280.0)
	_add_pbr_box(root, Vector3(-4.05, 1.72, 0.), Vector3(0.20, 3.4, 6.2), _mat_tile_wall, 320.0)
	_add_pbr_box(root, Vector3(-3.92, 0.56, 0.), Vector3(0.08, 1.06, 6.0), _mat_teak, 280.0)

	# Architectural cantilevered dark roof + warm teak ceiling soffit + glowing gold fascia trim
	_add_piece(root, "box", Vector3(0., 3.56, 0.15), Vector3(9.4, 0.26, 7.6), "263340", 0.0, Vector3.ZERO, 380.0)
	_add_pbr_box(root, Vector3(0., 3.38, 0.15), Vector3(8.8, 0.08, 7.0), _mat_teak, 320.0)
	_add_piece(root, "box", Vector3(0., 3.58, 3.92), Vector3(8.2, 0.14, 0.12), "ffd484", 2.4)

	# Sculpted PBR Espresso Counter GLB (tight 48m indoor cull so START overlook doesn't draw 76 interior café surfaces!)
	_add_glb(root, ESPRESSO_BAR_SCENE, Vector3(0.55, 0.10, -1.78), 0.0, Vector3.ONE, 48.0)
	# Twin Sculpted Malibu Longboard Wall Surfboards flanking the chalkboard espresso menu (clear of pastry dome!)
	for sb_cfg in [[-3.12, 0.24, "36e4de"], [3.48, -0.24, "ff724c"]]:
		var sb_col := String(sb_cfg[2])
		if not _board_paint_mats.has(sb_col):
			var bm := StandardMaterial3D.new()
			bm.albedo_color = Color(sb_col)
			bm.metallic = 0.10; bm.roughness = 0.16; bm.clearcoat_enabled = true; bm.clearcoat = 0.90
			_board_paint_mats[sb_col] = bm
		var sb_mat: StandardMaterial3D = _board_paint_mats[sb_col]
		var sb := _add_glb(root, SURFBOARD_SCENE, Vector3(float(sb_cfg[0]), 2.18, -2.84), 0.0, Vector3.ONE, 48.0)
		sb.name = "CoastalSurfboardPro"
		sb.rotation.z = float(sb_cfg[1])
		for mn in sb.find_children("*", "MeshInstance3D", true, false):
			var mi := mn as MeshInstance3D
			if not mi or not mi.mesh: continue
			for s in mi.mesh.get_surface_count():
				var sm := mi.mesh.surface_get_material(s)
				if sm is StandardMaterial3D and "boardpaint" in sm.resource_name.to_lower():
					mi.set_surface_override_material(s, sb_mat)
	# Two Sculpted PBR Coastal Bistro Table + Teal Velvet Chair Sets!
	_add_glb(root, BISTRO_SET_SCENE, Vector3(-2.25, 0.10, -0.10), 0.18, Vector3.ONE, 48.0)
	_add_glb(root, BISTRO_SET_SCENE, Vector3(-2.15, 0.10,  1.65), -0.14, Vector3.ONE, 48.0)
	# 3 Hanging Sculpted Spun-Brass & Filament Edison Pendant Lamps!
	for px: float in [-2.1, 0.55, 2.6]:
		var lamp_i := _add_glb(root, PENDANT_SCENE, Vector3(px, 3.36, -0.6), 0.0, Vector3.ONE, 48.0)
		lamp_i.name = "PendantLampPro"

	var in_light := OmniLight3D.new()
	in_light.position = Vector3(0., 2.45, 0.)
	in_light.light_color = Color("ffd28a")
	in_light.light_energy = 3.2
	in_light.omni_range = 15.0
	in_light.omni_attenuation = 1.1
	in_light.shadow_enabled = false
	root.add_child(in_light)

	# Box-projected interior ReflectionProbe (UPDATE_ONCE, 0 runtime cost!) isolates cozy amber café mood from outdoor blue sky bleed!
	var cafe_probe := ReflectionProbe.new()
	cafe_probe.position = Vector3(0.0, 1.85, 0.0)
	cafe_probe.size = Vector3(8.6, 3.7, 6.8)
	cafe_probe.interior = true
	cafe_probe.box_projection = true
	cafe_probe.update_mode = ReflectionProbe.UPDATE_ONCE
	cafe_probe.intensity = 0.95
	cafe_probe.ambient_mode = ReflectionProbe.AMBIENT_COLOR
	cafe_probe.ambient_color = Color("b88854")
	cafe_probe.ambient_color_energy = 0.62
	root.add_child(cafe_probe)

	var interact_w := root.to_global(Vector3(0.55, 0.0, -0.5))
	zones.append({
		"id": "windbell_lounge", "name": "风铃湾海边咖啡厅 · 室内",
		"sub": "温暖手冲吧台 · 随时小憩补满状态",
		"root": root, "center": Vector3(center_xz.x, floor_y, center_xz.y),
		"half": Vector2(4.2, 3.2), "yaw": yaw,
		"interact_pos": interact_w,
		"interact_hint": "E    室内手冲海盐拿铁 (-25 币) · 满状态 + 满氮气 + 90s 疾风",
		"kind": "cafe",
	})

func _build_mirror_auto_lounge():
	# Seamless Walk-In / Drive-In Mirror City Skywake Auto-Lounge (Pay'n'Spray + Full Repair + High-Craft PBR Garage!)
	var center_xz := Island.CITY + Vector2(30.0, 80.0)
	var gy: float = world.height(center_xz)
	if gy < Island.SEA + 1.0: return
	var yaw := -PI * 0.5  # Local +Z open drive-in bay faces WEST (-X) directly onto Central Avenue!
	var root := art.node(self, Vector3(center_xz.x, gy + 0.08, center_xz.y))
	root.rotation.y = yaw

	# Polished dark Poly Haven concrete-epoxy floor + illuminated cyan service bay runner!
	_add_pbr_box(root, Vector3(0., 0.04, 0.), Vector3(12.4, 0.16, 10.6), _mat_epoxy_floor, 420.0)
	for sx: float in [-2.15, 2.15]:
		_add_piece(root, "box", Vector3(sx, 0.14, 0.0), Vector3(0.14, 0.02, 8.6), "52f4ff", 2.6)

	# Corrugated industrial steel walls (real Poly Haven PBR normal/albedo!) + warm amber & cyan architectural neon rails!
	_add_pbr_box(root, Vector3(0., 2.6, -5.2), Vector3(12.4, 5.2, 0.28), _mat_corr_wall, 420.0)
	_add_piece(root, "box", Vector3(0., 3.18, -5.02), Vector3(11.4, 0.08, 0.06), "52f4ff", 2.8)
	for sx: float in [-6.1, 6.1]:
		_add_pbr_box(root, Vector3(sx, 2.6, 0.), Vector3(0.28, 5.2, 10.12), _mat_corr_wall, 420.0)
		_add_piece(root, "box", Vector3(sx - signf(sx) * 0.18, 3.18, 0.), Vector3(0.06, 0.08, 9.6), "ffbe58", 2.4)

	# Front doorway portal pillars (inset 0.02m cleanly inside fascia/sidewalls -> ZERO coplanar Z-fighting!)
	for sx: float in [-5.08, 5.08]:
		_add_pbr_box(root, Vector3(sx, 2.6, 5.2), Vector3(2.16, 5.2, 0.34), _mat_corr_wall, 420.0)
	_add_piece(root, "box", Vector3(0., 4.75, 5.2), Vector3(12.48, 1.05, 0.42), "18222e", 0.0, Vector3.ZERO, 420.0)
	_add_piece(root, "box", Vector3(0., 4.28, 5.44), Vector3(8.6, 0.18, 0.12), "52f4ff", 3.4, Vector3.ZERO, 420.0)
	_add_piece(root, "box", Vector3(0., 5.02, 5.44), Vector3(6.2, 0.22, 0.12), "ffbe58", 3.0, Vector3.ZERO, 420.0)

	# Roof slab + exposed ceiling trusses + 3 twin neon overhead garage light fixtures
	var g_roof := _add_piece(root, "box", Vector3(0., 5.32, 0.), Vector3(12.8, 0.32, 11.0), "2c3948", 0.0, Vector3.ZERO, 420.0)
	g_roof.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	for lz: float in [-2.8, 0.0, 2.8]:
		_add_piece(root, "box", Vector3(0., 5.12, lz), Vector3(11.8, 0.16, 0.20), "324254")
		_add_piece(root, "box", Vector3(0., 5.00, lz), Vector3(7.6, 0.09, 0.22), "a8faff", 3.6)

	# Sculpted PBR 4-Post Heavy Hydraulic Lift GLB (H-beam columns, chrome hydraulic pistons & diamond-plate drive-on runways!)
	_add_glb(root, GARAGE_LIFT_SCENE, Vector3(0.0, 0.12, 0.0), 0.0, Vector3.ONE, 320.0)
	# Sculpted Rolling Red Mechanics Tool Cabinets + Treaded Racing Tire Stacks w/ 5-Spoke Bronze Rims on BOTH flanks (clear of Dyno Console!)
	_add_glb(root, TOOL_CABINET_SCENE, Vector3(-5.15, 0.12, -1.65), PI * 0.5, Vector3.ONE, 260.0)
	_add_glb(root, TOOL_CABINET_SCENE, Vector3( 5.15, 0.12, -1.25), -PI * 0.5, Vector3.ONE, 260.0)
	# Sculpted Holographic Dyno Wall Rig (right bay) + Rear Pay'n'Spray Customization Console!
	var dyno_side := _add_glb(root, DYNO_SCENE, Vector3(5.32, 0.12, 2.05), -PI * 0.5, Vector3.ONE * 0.96, 95.0)
	dyno_side.name = "DynoConsoleSide"
	var dyno_main := _add_glb(root, DYNO_SCENE, Vector3(0.0, 0.12, -4.34), 0.0, Vector3.ONE * 1.05, 110.0)
	dyno_main.name = "DynoConsolePro"
	# Paint rich live telemetry bar-graphs flush ON both Dyno monitor faces + tame blown-out monitor emissive!
	for d_nd in [dyno_main, dyno_side]:
		for mn_d in d_nd.find_children("*", "MeshInstance3D", true, false):
			var dmi := mn_d as MeshInstance3D
			if not dmi or not dmi.mesh: continue
			for ds in dmi.mesh.get_surface_count():
				var dsm := dmi.mesh.surface_get_material(ds)
				if dsm is StandardMaterial3D and (dsm as StandardMaterial3D).emission_enabled and (dsm as StandardMaterial3D).emission_energy_multiplier > 1.2:
					var dm_copy := (dsm as StandardMaterial3D).duplicate() as StandardMaterial3D
					dm_copy.emission_energy_multiplier = 0.65
					dm_copy.albedo_color = Color("1e364c")
					dmi.set_surface_override_material(ds, dm_copy)
		for bi in 7:
			var bh := 0.08 + 0.26 * (0.35 + 0.65 * absf(sin(float(bi) * 0.85 + 0.5)))
			var bcol := "52f4ff" if bi < 4 else ("ffbe48" if bi < 6 else "ff5848")
			_add_piece(d_nd, "box", Vector3(-0.34 + float(bi) * 0.11, 1.35 + bh * 0.5, -0.012), Vector3(0.065, bh, 0.012), bcol, 1.4, Vector3.ZERO, 95.0)
		_add_piece(d_nd, "box", Vector3(0.0, 1.335, -0.014), Vector3(0.86, 0.022, 0.012), "1a364c", 0.5, Vector3.ZERO, 95.0)
	var holo_ring := _add_piece(root, "ring", Vector3(0.0, 2.55, -4.25), Vector3(1.25, 0.12, 1.25), "ffbe58", 2.8)

	var glight := OmniLight3D.new()
	glight.position = Vector3(0., 3.8, 0.6)
	glight.light_color = Color("d8f4ff")
	glight.light_energy = 6.6
	glight.omni_range = 21.0
	glight.omni_attenuation = 0.90
	glight.shadow_enabled = false
	root.add_child(glight)

	var glight_warm := OmniLight3D.new()
	glight_warm.position = Vector3(-1.4, 2.8, -3.1)
	glight_warm.light_color = Color("ffd494")
	glight_warm.light_energy = 3.8
	glight_warm.omni_range = 15.0
	glight_warm.omni_attenuation = 1.05
	glight_warm.shadow_enabled = false
	root.add_child(glight_warm)

	# Low showroom floor-bounce fill light prevents crushed-black underbody/wall shadows (clipB < 0.8%)!
	var glight_fill := OmniLight3D.new()
	glight_fill.position = Vector3(0.0, 1.45, 2.4)
	glight_fill.light_color = Color("b6dff2")
	glight_fill.light_energy = 2.4
	glight_fill.omni_range = 14.0
	glight_fill.omni_attenuation = 1.0
	glight_fill.shadow_enabled = false
	root.add_child(glight_fill)

	# Box-projected interior ReflectionProbe (UPDATE_ONCE; lights stay full-energy whenever zone root is visible <165m!)
	var gar_probe := ReflectionProbe.new()
	gar_probe.position = Vector3(0.0, 2.75, 0.0)
	gar_probe.size = Vector3(12.6, 5.4, 10.8)
	gar_probe.interior = true
	gar_probe.box_projection = true
	gar_probe.update_mode = ReflectionProbe.UPDATE_ONCE
	gar_probe.intensity = 1.25
	gar_probe.ambient_mode = ReflectionProbe.AMBIENT_COLOR
	gar_probe.ambient_color = Color("6284a2")
	gar_probe.ambient_color_energy = 1.18
	root.add_child(gar_probe)

	var interact_w := root.to_global(Vector3(0.0, 0.0, -2.4))
	zones.append({
		"id": "mirror_auto_lounge", "name": "镜海赤隼改装车间 · 室内",
		"sub": "车辆全车修复 · 紧急换漆瞬间清除通缉星级",
		"root": root, "center": Vector3(center_xz.x, gy + 0.08, center_xz.y),
		"half": Vector2(6.0, 5.2), "yaw": yaw,
		"interact_pos": interact_w,
		"interact_hint": "E    赤隼车间改装 / 全车修复与换漆消星",
		"kind": "garage",
		"holo": holo_ring,
	})

func _build_mirror_convenience_store():
	# 3rd Seamless Walk-In Interior: Mirror City "星潮 24H 便利店" directly across Central Avenue from Auto-Lounge!
	# Supports BOTH lawful shopping (Medkit/Armor/Grenades/Food) AND GTA Armed Store Robbery (Aim at Cashier -> Hands Up + Cash Bag + 2★ Chase)!
	var center_xz := Island.CITY + Vector2(-30.0, 80.0)
	var gy: float = world.height(center_xz)
	if gy < Island.SEA + 1.0: return
	var yaw := PI * 0.5  # Local +Z open storefront faces EAST (+X) directly onto Central Avenue!
	var root := art.node(self, Vector3(center_xz.x, gy + 0.08, center_xz.y))
	root.rotation.y = yaw

	# Terrazzo concrete store floor + clean ceramic tiled walls (side walls tucked cleanly between front/back walls -> ZERO corner Z-fighting!)
	_add_pbr_box(root, Vector3(0., 0.04, 0.), Vector3(10.6, 0.14, 8.8), _mat_mart_floor, 380.0)
	_add_pbr_box(root, Vector3(0., 2.05, -4.3), Vector3(10.64, 4.1, 0.24), _mat_tile_wall, 380.0)
	for sx: float in [-5.2, 5.2]:
		_add_pbr_box(root, Vector3(sx, 2.05, 0.), Vector3(0.24, 4.1, 8.36), _mat_tile_wall, 380.0)
	_add_piece(root, "box", Vector3(0., 0.19, -4.16), Vector3(10.2, 0.16, 0.04), "2a3846")
	for sx_b: float in [-5.06, 5.06]:
		_add_piece(root, "box", Vector3(sx_b, 0.19, 0.), Vector3(0.04, 0.16, 8.32), "2a3846")
	# Front storefront flanking glass piers (flush to ±5.32 outer corners, wide open central entry abs(x) < 2.3) + glowing 24H emerald/orange fascia!
	for sx: float in [-3.81, 3.81]:
		_add_pbr_box(root, Vector3(sx, 2.05, 4.3), Vector3(3.02, 4.1, 0.24), _mat_plinth, 380.0)
		_add_piece(root, "box", Vector3(sx, 1.95, 4.44), Vector3(2.4, 2.3, 0.06), "64f4ff", 0.35)
	_add_piece(root, "box", Vector3(0., 3.85, 4.35), Vector3(10.96, 0.78, 0.42), "1a2634", 0.0, Vector3.ZERO, 400.0)
	_add_piece(root, "box", Vector3(0., 4.02, 4.58), Vector3(9.4, 0.16, 0.08), "38f0a8", 3.6, Vector3.ZERO, 400.0)
	_add_piece(root, "box", Vector3(0., 3.68, 4.58), Vector3(7.2, 0.14, 0.08), "ff9438", 3.2, Vector3.ZERO, 400.0)
	_add_piece(root, "box", Vector3(0., 4.22, 0.), Vector3(11.08, 0.26, 9.24), "222e3c", 0.0, Vector3.ZERO, 400.0)
	for lz: float in [-2.2, 0.6, 2.8]:
		_add_piece(root, "box", Vector3(0., 4.06, lz), Vector3(8.2, 0.08, 0.26), "eef8ff", 2.2)

	# 4 Sculpted Stocked Glass-Door Beverage Coolers along rear wall (culled beyond 58m!)
	var cooler_cols := ["58e8ff", "5ef2a8", "ffbe58", "ff7898"]
	for ci in 4:
		var cx := -3.3 + float(ci) * 2.2
		var c_key: String = cooler_cols[ci]
		if not _cooler_header_mats.has(c_key):
			var hm := StandardMaterial3D.new()
			hm.albedo_color = Color(c_key)
			hm.roughness = 0.16
			hm.emission_enabled = true
			hm.emission = Color(c_key)
			hm.emission_energy_multiplier = 1.65
			_cooler_header_mats[c_key] = hm
		var hdr_mat: StandardMaterial3D = _cooler_header_mats[c_key]
		var cl_inst := _add_glb(root, COOLER_SCENE, Vector3(cx, 0.11, -3.72), 0.0, Vector3.ONE, 58.0)
		cl_inst.name = "BeverageCoolerPro"
		for mn in cl_inst.find_children("*", "MeshInstance3D", true, false):
			var mi := mn as MeshInstance3D
			if not mi or not mi.mesh: continue
			for s in mi.mesh.get_surface_count():
				var sm := mi.mesh.surface_get_material(s)
				if sm is StandardMaterial3D and "coolerheader" in sm.resource_name.to_lower():
					mi.set_surface_override_material(s, hdr_mat)
	# Two Sculpted Stocked Konbini Snack/Drink Shelving Gondolas on Left Flank (culled past 50m!)
	for ai in 2:
		var ax := -3.55 if ai == 0 else -1.55
		var gon := _add_glb(root, GONDOLA_SCENE, Vector3(ax, 0.11, 0.65), 0.0, Vector3.ONE, 50.0)
		gon.name = "MartGondolaPro"

	# Sculpted Quartz Checkout Counter + Touchscreen POS + Heist Canvas Cash Duffel Bag on Right Flank!
	var pos_inst := _add_glb(root, CHECKOUT_SCENE, Vector3(3.15, 0.11, -0.55), 0.0, Vector3.ONE, 58.0)
	pos_inst.name = "CheckoutPosPro"
	var cash_bag := _add_glb(root, CASH_BAG_SCENE, Vector3(2.92, 1.19, 0.18), 0.0, Vector3.ONE, 50.0)
	cash_bag.name = "CashBagPro"
	cash_bag.visible = false

	# Ergonomic raised cashier platform (+0.18m) + true Muyu parity scale (0.965) so cashier torso & shoulders read naturally above POS counter!
	_add_piece(root, "box", Vector3(4.15, 0.20, -0.55), Vector3(1.15, 0.18, 2.45), "26323e")
	var cashier_root := art.node(root, Vector3(4.15, 0.29, -0.55))
	cashier_root.rotation.y = PI * 0.5  # Faces WEST toward checkout aisle & entering customer!
	var c_inst := CASHIER_SCENE.instantiate() as Node3D
	c_inst.scale = Vector3.ONE * 0.965
	cashier_root.add_child(c_inst)
	var c_skel: Skeleton3D = null
	var skels := c_inst.find_children("*", "Skeleton3D", true, false)
	if not skels.is_empty():
		c_skel = skels[0] as Skeleton3D
		# Immediately apply natural relaxed arms-down counter stance at spawn (ZERO T-pose on frame 0!)
		var cal := c_skel.find_bone("J_Bip_L_UpperArm")
		var car := c_skel.find_bone("J_Bip_R_UpperArm")
		var cfl := c_skel.find_bone("J_Bip_L_LowerArm")
		var cfr := c_skel.find_bone("J_Bip_R_LowerArm")
		if cal >= 0: c_skel.set_bone_pose_rotation(cal, c_skel.get_bone_rest(cal).basis.get_rotation_quaternion() * Quaternion.from_euler(Vector3(0.0, 0.0, 1.12)))
		if car >= 0: c_skel.set_bone_pose_rotation(car, c_skel.get_bone_rest(car).basis.get_rotation_quaternion() * Quaternion.from_euler(Vector3(0.0, 0.0, -1.12)))
		if cfl >= 0: c_skel.set_bone_pose_rotation(cfl, c_skel.get_bone_rest(cfl).basis.get_rotation_quaternion() * Quaternion.from_euler(Vector3(0.0, -0.32, 0.12)))
		if cfr >= 0: c_skel.set_bone_pose_rotation(cfr, c_skel.get_bone_rest(cfr).basis.get_rotation_quaternion() * Quaternion.from_euler(Vector3(0.0, 0.32, -0.12)))
	var anime_opaque_sh: Shader = preload("res://shaders/anime_char_opaque.gdshader")
	for mi_n in c_inst.find_children("*", "MeshInstance3D", true, false):
		var mi := mi_n as MeshInstance3D
		if not mi or not mi.mesh: continue
		var mln := mi.name.to_lower()
		if "skywake" in mln or "aero" in mln:
			mi.visible = false
			continue
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.visibility_range_end = 22.0 if "face" in mln else 55.0
		for s in mi.mesh.get_surface_count():
			var m := mi.mesh.surface_get_material(s)
			if not m is StandardMaterial3D: continue
			var sm := ShaderMaterial.new()
			var src_m := m as StandardMaterial3D
			var mlow := src_m.resource_name.to_lower()
			var use_a := src_m.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED or "lash" in mlow or "brow" in mlow or "hair" in mlow
			sm.shader = ANIME_SHADER if use_a else anime_opaque_sh
			sm.set_shader_parameter("has_tex", src_m.albedo_texture != null)
			if src_m.albedo_texture: sm.set_shader_parameter("albedo_tex", src_m.albedo_texture)
			if use_a: sm.set_shader_parameter("use_alpha", true)
			var mtype := 3 if ("eye" in mlow or "highlight" in mlow) else (2 if "hair" in mlow else (1 if ("skin" in mlow or "face" in mlow) else 0))
			sm.set_shader_parameter("albedo_tint", src_m.albedo_color * (Color(0.55, 1.05, 0.88) if mtype == 0 else Color.WHITE))
			sm.set_shader_parameter("mat_type", mtype)
			mi.set_surface_override_material(s, sm)

	var mlight := OmniLight3D.new()
	mlight.position = Vector3(0.0, 3.25, 0.0)
	mlight.light_color = Color("f0f9ff")
	mlight.light_energy = 3.6
	mlight.omni_range = 16.0
	mlight.shadow_enabled = false
	root.add_child(mlight)

	var mprobe := ReflectionProbe.new()
	mprobe.position = Vector3(0.0, 2.15, 0.0)
	mprobe.size = Vector3(10.8, 4.3, 9.0)
	mprobe.interior = true
	mprobe.box_projection = true
	mprobe.update_mode = ReflectionProbe.UPDATE_ONCE
	mprobe.intensity = 1.05
	mprobe.ambient_mode = ReflectionProbe.AMBIENT_COLOR
	mprobe.ambient_color = Color("a6c2d4")
	mprobe.ambient_color_energy = 0.78
	root.add_child(mprobe)

	var interact_w := root.to_global(Vector3(1.95, 0.0, -0.55))
	var cashier_w := root.to_global(Vector3(4.15, 1.25, -0.55))
	zones.append({
		"id": "mirror_24h_mart", "name": "镜海星潮 24H 便利店 · 室内",
		"sub": "E 补给护甲/手雷/食材 · 举枪瞄准店员可触发便利店突袭",
		"root": root, "center": Vector3(center_xz.x, gy + 0.08, center_xz.y),
		"half": Vector2(5.1, 4.2), "yaw": yaw,
		"interact_pos": interact_w,
		"interact_hint": "E    购买战术补给包 (-60 币：+45 护盾 / +3 手雷 / 食材)",
		"kind": "mart",
		"cashier_pos": cashier_w, "cashier_skel": c_skel,
		"cash_bag": cash_bag, "robbed": false, "rob_cd": 0.0, "bag_ready": false,
	})

func _build_mirror_safehouse_penthouse():
	# 4th Seamless Walk-In Interior: GTA Player Safehouse Loft ("镜海海景安全屋公寓") at CITY+(30,-80)!
	# Sleep 8 hours, clear ALL Wanted stars, full heal + golden shield, and save campaign progress!
	var center_xz := Island.CITY + Vector2(30.0, -80.0)
	var gy: float = world.height(center_xz)
	if gy < Island.SEA + 1.0: return
	var yaw := -PI * 0.5  # Local +Z open glass entrance faces WEST (-X) directly onto Central Avenue North!
	var root := art.node(self, Vector3(center_xz.x, gy + 0.08, center_xz.y))
	root.rotation.y = yaw

	# Warm Teak Hardwood Floor + Clean Plaster Walls (sealed full-span back/front walls + rear-right corner column -> ZERO 4.2m corner sky gaps!)
	_add_pbr_box(root, Vector3(0., 0.05, 0.), Vector3(11.0, 0.16, 9.2), _mat_teak, 380.0)
	_add_pbr_box(root, Vector3(0., 2.1, -4.5), Vector3(11.04, 4.2, 0.24), _mat_tile_wall, 380.0)
	_add_pbr_box(root, Vector3(-5.4, 2.1, 0.), Vector3(0.24, 4.2, 8.76), _mat_tile_wall, 380.0)
	_add_pbr_box(root, Vector3(5.4, 2.1, -4.44), Vector3(0.24, 4.2, 0.24), _mat_plinth, 380.0)
	# Panoramic Skyline Window Wall on +X (mullions + low wainscot + translucent glass overlooking Mirror City skyline!)
	_add_pbr_box(root, Vector3(5.4, 0.42, 0.), Vector3(0.24, 0.84, 8.76), _mat_plinth, 380.0)
	_add_piece(root, "box", Vector3(5.4, 3.92, 0.), Vector3(0.24, 0.56, 9.2), "222c38", 0.0, Vector3.ZERO, 380.0)
	for wz: float in [-4.4, -1.45, 1.45, 4.4]:
		_add_piece(root, "box", Vector3(5.4, 2.24, wz), Vector3(0.16, 2.84, 0.14), "1e2834", 0.0, Vector3.ZERO, 280.0)
	var pan_glass := StandardMaterial3D.new()
	pan_glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	pan_glass.albedo_color = Color(0.62, 0.86, 1.0, 0.14)
	pan_glass.roughness = 0.08
	pan_glass.metallic = 0.15
	var pan_mi := MeshInstance3D.new()
	var pan_box := BoxMesh.new()
	pan_box.size = Vector3(0.04, 2.80, 8.7)
	pan_mi.mesh = pan_box
	pan_mi.material_override = pan_glass
	pan_mi.position = Vector3(5.4, 2.24, 0.0)
	pan_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	pan_mi.visibility_range_end = 180.0
	root.add_child(pan_mi)
	for sx: float in [-3.91, 3.91]:
		_add_pbr_box(root, Vector3(sx, 2.1, 4.5), Vector3(3.22, 4.2, 0.24), _mat_plinth, 380.0)
		_add_piece(root, "box", Vector3(sx, 2.0, 4.64), Vector3(2.6, 2.4, 0.06), "ffe4b0", 0.30, Vector3.ZERO, 240.0)
	_add_piece(root, "box", Vector3(0., 3.95, 4.55), Vector3(11.4, 0.72, 0.42), "222c38", 0.0, Vector3.ZERO, 380.0)
	_add_piece(root, "box", Vector3(0., 3.95, 4.78), Vector3(8.8, 0.16, 0.08), "d698ff", 3.4, Vector3.ZERO, 380.0)
	_add_piece(root, "box", Vector3(0., 4.30, 0.), Vector3(11.4, 0.26, 9.6), "24303e", 0.0, Vector3.ZERO, 380.0)

	# Sculpted Luxury Fluted-Walnut Penthouse Bed, Draped Duvet, Plump Pillows & Brass Nightstand Lamp (replaces 9 raw boxes!)
	var bed_inst := _add_glb(root, PENTHOUSE_BED_SCENE, Vector3(-3.0, 0.13, -2.55), 0.0, Vector3.ONE, 58.0)
	bed_inst.name = "PenthouseBedPro"
	# Framed Multi-Layer Sunset Mirror Bay Artwork above Bed Headboard
	_add_piece(root, "box", Vector3(-3.0, 2.55, -4.34), Vector3(2.18, 1.18, 0.08), "2a221c", 0.0, Vector3.ZERO, 52.0)
	_add_piece(root, "box", Vector3(-3.0, 2.74, -4.28), Vector3(1.94, 0.56, 0.03), "3a5a8a", 0.25, Vector3.ZERO, 52.0)
	_add_piece(root, "box", Vector3(-3.0, 2.34, -4.27), Vector3(1.94, 0.34, 0.03), "ff9862", 0.45, Vector3.ZERO, 52.0)
	_add_piece(root, "orb", Vector3(-2.65, 2.56, -4.24), Vector3(0.32, 0.32, 0.04), "ffe286", 1.85, Vector3.ZERO, 52.0)
	_add_piece(root, "box", Vector3(-3.0, 2.16, -4.25), Vector3(1.94, 0.16, 0.03), "1e3e5a", 0.15, Vector3.ZERO, 52.0)

	# Designer Coastal Living Area: Woven Area Rug + Sculpted Mid-Century Teal Sofa, Throw Pillows & Smoked-Glass Coffee Table!
	_add_piece(root, "box", Vector3(2.15, 0.14, -0.55), Vector3(3.85, 0.03, 4.15), "d8cfc0", 0.0, Vector3.ZERO, 52.0)
	_add_piece(root, "box", Vector3(2.15, 0.15, -0.55), Vector3(3.35, 0.03, 3.65), "346c7c", 0.0, Vector3.ZERO, 52.0)
	var sofa_inst := _add_glb(root, COASTAL_SOFA_SCENE, Vector3(3.22, 0.14, -0.55), 0.0, Vector3.ONE, 58.0)
	sofa_inst.name = "CoastalSofaPro"
	# Sculpted Mid-Century Fluted Stoneware Planter on Walnut Stand + Lush Potted Tropical Fern!
	var pl_inst := _add_glb(root, PLANTER_SCENE, Vector3(4.42, 0.13, -3.72), 0.0, Vector3.ONE, 56.0)
	pl_inst.name = "CeramicPlanterPro"
	var p_fern := FERN_SCENE.instantiate() as Node3D
	p_fern.position = Vector3(4.42, 0.80, -3.72)
	# Normalize 4.63m fern GLB strictly inside 0.75m ceramic planter (ZERO exterior wall poke or TV clipping!)
	p_fern.scale = Vector3(0.18, 0.42, 0.18)
	for mi_n in p_fern.find_children("*", "MeshInstance3D", true, false):
		var mi := mi_n as MeshInstance3D
		if mi:
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mi.visibility_range_end = 52.0
	root.add_child(p_fern)
	# Sculpted 85" Wall-Mounted OLED TV, Ambient Backlight, Dolby Soundbar & Floating Walnut Credenza!
	var md_inst := _add_glb(root, MEDIA_SCENE, Vector3(2.15, 0.13, -4.08), 0.0, Vector3.ONE, 58.0)
	md_inst.name = "PenthouseMediaPro"

	var slight := OmniLight3D.new()
	slight.position = Vector3(0.0, 3.25, -0.4)
	slight.light_color = Color("ffdfb8")
	slight.light_energy = 5.4
	slight.omni_range = 17.5
	slight.shadow_enabled = false
	root.add_child(slight)

	var sprobe := ReflectionProbe.new()
	sprobe.position = Vector3(0.0, 2.15, 0.0)
	sprobe.size = Vector3(11.2, 4.4, 9.4)
	sprobe.interior = true
	sprobe.box_projection = true
	sprobe.update_mode = ReflectionProbe.UPDATE_ONCE
	sprobe.intensity = 1.10
	sprobe.ambient_mode = ReflectionProbe.AMBIENT_COLOR
	sprobe.ambient_color = Color("b89e86")
	sprobe.ambient_color_energy = 0.82
	root.add_child(sprobe)

	var bed_w := root.to_global(Vector3(-1.4, 0.0, -1.6))
	zones.append({
		"id": "mirror_safehouse", "name": "镜海海景安全屋公寓 · 室内",
		"sub": "E 小睡 8 小时推进昼夜 · 自动存档 · 清除全部通缉星级",
		"root": root, "center": Vector3(center_xz.x, gy + 0.08, center_xz.y),
		"half": Vector2(5.3, 4.4), "yaw": yaw,
		"interact_pos": bed_w,
		"interact_hint": "E    安全屋小睡 8 小时 · 自动存档 / 清除通缉 / 全状态回满",
		"kind": "safehouse",
	})

static func clear_caches():
	_board_paint_mats.clear()
	_cooler_header_mats.clear()

func _exit_tree():
	clear_caches()
	_mat_teak = null
	_mat_plinth = null
	_mat_tile_wall = null
	_mat_mart_floor = null
	_mat_epoxy_floor = null
	_mat_corr_wall = null
	for rp in find_children("*", "ReflectionProbe", true, false):
		if is_instance_valid(rp): rp.queue_free()

func floor_height(xz: Vector2, alt: float) -> float:
	if not visible: return -INF
	var best := -INF
	for z in zones:
		var c: Vector3 = z.center
		var half: Vector2 = z.half
		var rel := Vector2(xz.x - c.x, xz.y - c.z)
		var yaw: float = float(z.yaw)
		var ca := cos(yaw); var sa := sin(yaw)
		var lx := rel.x * ca - rel.y * sa
		var lz := rel.x * sa + rel.y * ca
		var k: String = String(z.kind)
		var roof_h: float = 3.69 if k == "cafe" else (5.48 if k == "garage" else (4.43 if k == "safehouse" else 4.35))
		var roof_y := c.y + roof_h
		# Solid walkable rooftop slabs on all 4 enterable buildings (generous +14m upper capture so VTOL never sinks through solid roofs!)
		if absf(lx) <= half.x + 0.45 and absf(lz) <= half.y + 0.45 and alt >= roof_y - 0.55 and alt <= roof_y + 14.0:
			best = maxf(best, roof_y)
		if absf(lx) <= half.x + 0.25 and absf(lz) <= half.y + 0.25 and alt >= c.y - 0.65 and alt <= c.y + roof_h - 0.5:
			var fh := c.y + (0.13 if k == "safehouse" else 0.11)
			if k == "garage" and absf(lx) <= 1.58:
				if absf(lz) <= 2.15:
					fh = c.y + 0.24
				elif lz > 2.15 and lz <= 2.65:
					fh = lerpf(c.y + 0.24, c.y + 0.11, clampf((lz - 2.15) / 0.50, 0.0, 1.0))
			best = maxf(best, fh)
		elif k == "cafe" and absf(lx) <= 2.9 and lz > half.y and lz <= half.y + 2.75 and alt >= c.y - 1.8 and alt <= c.y + 2.2:
			var t := clampf((lz - half.y) / 2.65, 0.0, 1.0)
			best = maxf(best, lerpf(c.y + 0.11, float(world.height(xz)), t))
	return best

func ceiling_height(xz: Vector2, alt: float) -> float:
	if not visible: return INF
	var low := INF
	for z in zones:
		var c: Vector3 = z.center
		var half: Vector2 = z.half
		var rel := Vector2(xz.x - c.x, xz.y - c.z)
		var yaw: float = float(z.yaw)
		var ca := cos(yaw); var sa := sin(yaw)
		var lx := rel.x * ca - rel.y * sa
		var lz := rel.x * sa + rel.y * ca
		var k: String = String(z.kind)
		var soffit_h: float = 3.28 if k == "cafe" else (4.96 if k == "garage" else (4.06 if k == "safehouse" else 3.96))
		var soffit_y := c.y + soffit_h
		if absf(lx) <= half.x + 0.35 and absf(lz) <= half.y + 0.35 and alt < soffit_y - 0.05 and alt >= c.y - 1.5:
			low = minf(low, soffit_y)
	return low

func in_zone_kind(pos3: Vector3, kind_want: String) -> bool:
	if not visible: return false
	for z in zones:
		if String(z.kind) == kind_want and _point_in_zone(pos3, z):
			return true
	return false

func _push_box_2d(lx: float, lz: float, bx0: float, bx1: float, bz0: float, bz1: float, rad: float) -> Vector2:
	var cx := clampf(lx, bx0, bx1)
	var cz := clampf(lz, bz0, bz1)
	var dx := lx - cx
	var dz := lz - cz
	var d2 := dx * dx + dz * dz
	if d2 >= rad * rad: return Vector2(lx, lz)
	if d2 > 0.0001:
		var d := sqrt(d2)
		return Vector2(cx + dx / d * rad, cz + dz / d * rad)
	# Inside box: eject along shallowest axis
	var pen_l := absf(lx - bx0); var pen_r := absf(bx1 - lx)
	var pen_b := absf(lz - bz0); var pen_f := absf(bz1 - lz)
	var m := minf(minf(pen_l, pen_r), minf(pen_b, pen_f))
	if m == pen_l: return Vector2(bx0 - rad, lz)
	if m == pen_r: return Vector2(bx1 + rad, lz)
	if m == pen_b: return Vector2(lx, bz0 - rad)
	return Vector2(lx, bz1 + rad)

func slide_player(xz: Vector2, alt: float, radius := 0.34) -> Vector2:
	if not visible: return xz
	var out := xz
	for z in zones:
		var root: Node3D = z.root
		if not is_instance_valid(root): continue
		var c: Vector3 = z.center
		var k: String = String(z.kind)
		var roof_h: float = 3.72 if k == "cafe" else (5.52 if k == "garage" else (4.48 if k == "safehouse" else 4.40))
		var min_alt_h: float = c.y - (4.25 if k == "cafe" else 2.2)
		if alt < min_alt_h or alt > c.y + roof_h - 0.15: continue
		if Vector2(out.x - c.x, out.y - c.z).length_squared() > 12.5 * 12.5: continue
		var loc := root.to_local(Vector3(out.x, alt, out.y))
		var p2 := Vector2(loc.x, loc.z)
		if k == "cafe":
			if alt < c.y - 0.15:
				# Solid concrete foundation plinth underneath Windbell Café Lounge, cleanly exempting front stair corridor!
				if not (absf(p2.x) <= 2.85 and p2.y > 3.05):
					p2 = _push_box_2d(p2.x, p2.y, -4.45, 4.45, -3.45, 3.45, radius)
				else:
					p2 = _push_box_2d(p2.x, p2.y, -4.45, -2.85, 3.05, 5.75, radius)
					p2 = _push_box_2d(p2.x, p2.y,  2.85,  4.45, 3.05, 5.75, radius)
			else:
				p2 = _push_box_2d(p2.x, p2.y, -4.3, 4.3, -3.22, -2.86, radius)    # Back wall
				p2 = _push_box_2d(p2.x, p2.y, -4.22, -3.86, -3.2, 3.2, radius)    # Left wall
				p2 = _push_box_2d(p2.x, p2.y, 3.90, 4.22, -3.20, -2.88, radius)   # Right back steel column
				p2 = _push_box_2d(p2.x, p2.y, 3.90, 4.22,  2.88,  3.20, radius)   # Right front steel column
				p2 = _push_box_2d(p2.x, p2.y, -1.66, 2.76, -2.88, -1.21, radius)  # Exact EspressoBarPro GLB counter bounds!
				p2 = _push_box_2d(p2.x, p2.y, -3.32, -1.18, -0.66,  0.46, radius) # Rear Bistro table+chairs
				p2 = _push_box_2d(p2.x, p2.y, -3.22, -1.08,  1.09,  2.21, radius) # Front Bistro table+chairs
		elif k == "garage":
			p2 = _push_box_2d(p2.x, p2.y, -6.3, 6.3, -5.42, -4.96, radius)    # Back wall
			p2 = _push_box_2d(p2.x, p2.y, -6.32, -5.88, -5.4, 5.4, radius)    # Left wall
			p2 = _push_box_2d(p2.x, p2.y, 5.88, 6.32, -5.4, 5.4, radius)      # Right wall
			p2 = _push_box_2d(p2.x, p2.y, -6.3, -3.95, 4.96, 5.45, radius)    # Front left pillar
			p2 = _push_box_2d(p2.x, p2.y, 3.95, 6.3, 4.96, 5.45, radius)      # Front right pillar
			# 4-Post Hydraulic Lift steel columns + side tool cabinets + dyno consoles
			for lx_p: float in [-2.82, 2.82]:
				for lz_p: float in [-2.35, 2.35]:
					p2 = _push_box_2d(p2.x, p2.y, lx_p - 0.24, lx_p + 0.24, lz_p - 0.24, lz_p + 0.24, radius)
			p2 = _push_box_2d(p2.x, p2.y, -5.60, -4.70, -3.51, -0.91, radius) # Exact Left Tool Cabinet + tires
			p2 = _push_box_2d(p2.x, p2.y,  4.70,  5.60, -1.99,  0.61, radius) # Exact Right Tool Cabinet + tires
			p2 = _push_box_2d(p2.x, p2.y, -1.15,  1.15, -4.85, -3.85, radius) # Rear Dyno Console
			p2 = _push_box_2d(p2.x, p2.y,  4.85,  5.80,  0.98,  3.12, radius) # Side Dyno Console
		elif k == "mart":
			p2 = _push_box_2d(p2.x, p2.y, -5.5, 5.5, -4.55, -4.16, radius)    # Back wall
			p2 = _push_box_2d(p2.x, p2.y, -5.45, -5.06, -4.55, 4.55, radius)  # Left wall
			p2 = _push_box_2d(p2.x, p2.y, 5.06, 5.45, -4.55, 4.55, radius)    # Right wall
			p2 = _push_box_2d(p2.x, p2.y, -5.5, -2.30, 4.16, 4.55, radius)    # Front left window wall
			p2 = _push_box_2d(p2.x, p2.y, 2.30, 5.5, 4.16, 4.55, radius)      # Front right window wall
			p2 = _push_box_2d(p2.x, p2.y, -4.30, 4.30, -4.18, -3.22, radius)  # 4 Rear Beverage Coolers
			p2 = _push_box_2d(p2.x, p2.y, 2.55, 3.78, -2.21, 1.11, radius)    # Exact full CheckoutPosPro counter!
			p2 = _push_box_2d(p2.x, p2.y, -4.02, -3.08, -0.88, 2.18, radius)  # Left snack gondola
			p2 = _push_box_2d(p2.x, p2.y, -2.02, -1.08, -0.88, 2.18, radius)  # Inner snack gondola
		elif k == "safehouse":
			p2 = _push_box_2d(p2.x, p2.y, -5.6, 5.6, -4.72, -4.34, radius)    # Exact Safehouse ±4.5 back wall
			p2 = _push_box_2d(p2.x, p2.y, -5.62, -5.24, -4.7, 4.7, radius)    # Exact Safehouse ±5.4 left wall
			p2 = _push_box_2d(p2.x, p2.y, 5.24, 5.62, -4.7, 4.7, radius)      # Exact Safehouse ±5.4 right wall
			p2 = _push_box_2d(p2.x, p2.y, -5.6, -2.35, 4.34, 4.72, radius)    # Front left wall
			p2 = _push_box_2d(p2.x, p2.y, 2.35, 5.6, 4.34, 4.72, radius)      # Front right wall
			p2 = _push_box_2d(p2.x, p2.y, -4.59, -0.74, -4.20, -0.99, radius) # Full Penthouse Bed + Nightstand
			p2 = _push_box_2d(p2.x, p2.y,  0.98,  3.80, -2.20,  1.10, radius) # Full Coastal Sofa + Coffee Table
			p2 = _push_box_2d(p2.x, p2.y,  0.42,  3.88, -4.40, -3.72, radius) # 85" OLED Media Credenza
			p2 = _push_box_2d(p2.x, p2.y,  4.02,  4.82, -4.12, -3.32, radius) # Ceramic Planter
		if p2.distance_squared_to(Vector2(loc.x, loc.z)) > 0.00001:
			var wg := root.to_global(Vector3(p2.x, loc.y, p2.y))
			out = Vector2(wg.x, wg.z)
	return out

func camera_blocked(eye: Vector3) -> bool:
	if not visible: return false
	for z in zones:
		var root: Node3D = z.root
		if not is_instance_valid(root): continue
		var c: Vector3 = z.center
		if eye.distance_squared_to(c) > 13.5 * 13.5: continue
		var loc := root.to_local(eye)
		var k: String = String(z.kind)
		if k == "cafe":
			if loc.y >= -4.25 and loc.y < -0.15 and not (absf(loc.x) <= 2.85 and loc.z > 3.05):
				if absf(loc.x) <= 4.55 and absf(loc.z) <= 3.55: return true
			if loc.y >= -0.2 and loc.y <= 3.7:
				if absf(loc.x) <= 4.35 and absf(loc.z + 3.05) <= 0.42: return true
				if absf(loc.x + 4.05) <= 0.42 and absf(loc.z) <= 3.35: return true
				if loc.y <= 3.15 and loc.x >= -1.72 and loc.x <= 2.82 and loc.z >= -2.95 and loc.z <= -1.14: return true
				if loc.y <= 1.15 and loc.x >= -3.35 and loc.x <= -1.15 and ((loc.z >= -0.70 and loc.z <= 0.50) or (loc.z >= 1.05 and loc.z <= 2.25)): return true
			if absf(loc.x) <= 4.8 and absf(loc.z - 0.15) <= 3.9 and loc.y >= 3.15 and loc.y <= 3.95: return true
		elif k == "garage":
			if loc.y >= -0.2 and loc.y <= 5.55:
				if absf(loc.x) <= 6.45 and absf(loc.z + 5.2) <= 0.50: return true
				if (absf(loc.x - 6.1) <= 0.50 or absf(loc.x + 6.1) <= 0.50) and absf(loc.z) <= 5.5: return true
				if absf(loc.z - 5.2) <= 0.52 and absf(loc.x) >= 3.75 and absf(loc.x) <= 6.45: return true
				if absf(loc.z - 5.2) <= 0.52 and absf(loc.x) <= 4.15 and loc.y >= 3.95: return true
				if loc.y <= 2.10 and loc.x >= -1.20 and loc.x <= 1.20 and loc.z >= -4.90 and loc.z <= -3.80: return true
				if loc.y <= 2.10 and loc.x >= 4.80 and loc.x <= 5.85 and loc.z >= 0.92 and loc.z <= 3.18: return true
				if loc.y <= 1.55 and ((loc.x >= -5.65 and loc.x <= -4.65 and loc.z >= -3.56 and loc.z <= -0.86) or (loc.x >= 4.65 and loc.x <= 5.65 and loc.z >= -2.04 and loc.z <= 0.66)): return true
				if loc.y <= 4.10 and absf(absf(loc.x) - 2.82) <= 0.30 and absf(absf(loc.z) - 2.35) <= 0.30: return true
			if absf(loc.x) <= 6.5 and absf(loc.z) <= 5.6 and loc.y >= 4.85 and loc.y <= 5.7: return true
		elif k == "mart":
			if loc.y >= -0.2 and loc.y <= 4.4:
				if absf(loc.x) <= 5.5 and absf(loc.z + 4.35) <= 0.45: return true
				if (absf(loc.x - 5.25) <= 0.45 or absf(loc.x + 5.25) <= 0.45) and absf(loc.z) <= 4.6: return true
				if absf(loc.z - 4.35) <= 0.48 and absf(loc.x) >= 2.25 and absf(loc.x) <= 5.5: return true
				if absf(loc.z - 4.35) <= 0.48 and absf(loc.x) <= 2.40 and loc.y >= 3.45: return true
				if loc.y <= 2.55 and absf(loc.x) <= 4.35 and loc.z >= -4.22 and loc.z <= -3.18: return true
				if loc.y <= 1.35 and loc.x >= 2.48 and loc.x <= 3.85 and loc.z >= -2.28 and loc.z <= 1.18: return true
				if loc.y <= 1.85 and ((loc.x >= -4.10 and loc.x <= -3.00) or (loc.x >= -2.10 and loc.x <= -1.00)) and loc.z >= -0.82 and loc.z <= 2.12: return true
			if absf(loc.x) <= 5.6 and absf(loc.z) <= 4.7 and loc.y >= 3.9 and loc.y <= 4.6: return true
		elif k == "safehouse":
			if loc.y >= -0.2 and loc.y <= 4.5:
				if absf(loc.x) <= 5.65 and absf(loc.z + 4.5) <= 0.45: return true
				if (absf(loc.x - 5.42) <= 0.45 or absf(loc.x + 5.42) <= 0.45) and absf(loc.z) <= 4.7: return true
				if absf(loc.z - 4.5) <= 0.48 and absf(loc.x) >= 2.28 and absf(loc.x) <= 5.65: return true
				if absf(loc.z - 4.5) <= 0.48 and absf(loc.x) <= 2.40 and loc.y >= 3.55: return true
				if loc.y <= 1.18 and loc.x >= -4.65 and loc.x <= -0.70 and loc.z >= -4.25 and loc.z <= -0.95: return true
				if loc.y <= 1.15 and loc.x >= 0.92 and loc.x <= 3.86 and loc.z >= -2.26 and loc.z <= 1.16: return true
				if loc.y <= 2.95 and loc.x >= 0.38 and loc.x <= 3.92 and loc.z >= -4.45 and loc.z <= -3.68: return true
			if absf(loc.x) <= 5.8 and absf(loc.z) <= 4.9 and loc.y >= 4.0 and loc.y <= 4.7: return true
	return false

func ray_blocked(a: Vector3, b: Vector3) -> bool:
	if not visible or zones.is_empty(): return false
	var diff := b - a
	var dist := diff.length()
	if dist < 0.05: return camera_blocked(a)
	var mid := (a + b) * 0.5
	var any_near := false
	for z in zones:
		if mid.distance_squared_to(Vector3(z.center)) <= pow(dist * 0.5 + 14.0, 2.0):
			any_near = true
			break
	if not any_near: return false
	var steps := clampi(int(ceilf(dist / 0.28)), 2, 160)
	for i in range(1, steps + 1):
		if camera_blocked(a.lerp(b, float(i) / float(steps))):
			return true
	return false

func _point_in_zone(pos3: Vector3, z: Dictionary) -> bool:
	var c: Vector3 = z.center
	var k: String = String(z.kind)
	var roof_h: float = 3.69 if k == "cafe" else (5.48 if k == "garage" else (4.43 if k == "safehouse" else 4.35))
	# Strictly beneath interior roof soffit (so standing outdoors on Windbell Café open-air roof is NEVER misclassified as indoors!)
	if pos3.y < c.y - 0.50 or pos3.y > c.y + roof_h - 0.35: return false
	var rel := Vector2(pos3.x - c.x, pos3.z - c.z)
	var yaw: float = float(z.yaw)
	var ca := cos(yaw); var sa := sin(yaw)
	var lx := rel.x * ca - rel.y * sa
	var lz := rel.x * sa + rel.y * ca
	var half: Vector2 = z.half
	return absf(lx) <= half.x and absf(lz) <= half.y

func is_inside_any(pos3: Vector3) -> bool:
	if not visible: return false
	for z in zones:
		if _point_in_zone(pos3, z): return true
	return false

func interact_hint(pos3: Vector3) -> String:
	if not visible: return ""
	for z in zones:
		var ip: Vector3 = z.interact_pos
		if pos3.distance_to(ip) < 4.5 or (String(z.kind) == "garage" and _point_in_zone(pos3, z)):
			if String(z.kind) == "garage" and game and game.wanted and game.wanted.stars > 0:
				return "E    紧急换漆修复 · 瞬间清除 %d★ 通缉!" % int(game.wanted.stars)
			if String(z.kind) == "mart" and bool(z.get("bag_ready", false)):
				return "E    抓走便利店现金袋 (+350 风币!!)"
			return String(z.interact_hint)
	return ""

func _service_vehicle_at_garage(at: Vector3, silent_toast := false):
	if game.wanted and game.wanted.stars > 0 and game.wanted.has_method("police_can_see") and game.wanted.police_can_see(at):
		if not silent_toast:
			game.stunt_toast = "警方正目击车库入口！先甩开追兵视线再进库换漆!"
			game.stunt_toast_time = 2.8
			game.stunt_toast_col = Color("ff6254")
			if game.sound: game.sound.play("buzz", -11.0, 0.78)
		return false
	var car_present: bool = bool(game.driving) or (game.car != null and (game.car.position as Vector3).distance_to(at) < 36.0)
	var needs_repair: bool = car_present and game.car != null and game.car.needs_repair()
	var repaired := false
	var cleared := false
	var fee := 0
	if game.wanted and game.wanted.stars > 0:
		if not car_present:
			if not silent_toast:
				game.notify("请先将载具驶入赤隼车库再进行换漆消星！", 2.4)
			return false
		if int(game.progress.credits) < 80:
			if not silent_toast:
				game.notify("换漆消星需要 80 风屿币（当前 %d 币）" % int(game.progress.credits), 2.4)
			return false
		fee = 80
		game.progress.credits -= fee
		if game.car and game.car.has_method("repair_full"):
			repaired = game.car.repair_full()
		game.car.repaint()
		game.progress.car_paint = game.car.color_index
		game.progress.car_custom_paint = ""
		game.save()
		game.wanted.clear_wanted("赤隼车库换漆与全车修复 · 通缉解除! (-80 币)")
		cleared = true
	elif needs_repair:
		if int(game.progress.credits) < 40:
			if not silent_toast:
				game.notify("全车精修需要 40 风屿币（当前 %d 币）" % int(game.progress.credits), 2.4)
			return false
		fee = 40
		game.progress.credits -= fee
		repaired = game.car.repair_full()
		game.save()
		if not silent_toast:
			game.stunt_toast = "赤隼车库全车精修完成 · 车身完好度 100%! (-40 币)"
			game.stunt_toast_time = 2.6
			game.stunt_toast_col = Color("6ef8ff")
			if game.sound: game.sound.play("upgrade", -9.5, 1.15)
	if cleared or repaired:
		game.fx.pulse(at + Vector3.UP * 0.9, "5ef8ff", 9.5)
		game.fx.burst(at + Vector3.UP * 1.1, "ffe278", 24, 1.4)
	return cleared or repaired

func try_interact(pos3: Vector3) -> bool:
	if not visible or not game: return false
	for z in zones:
		var ip: Vector3 = z.interact_pos
		var hit_zone := pos3.distance_to(ip) < 4.5 or (String(z.kind) == "garage" and _point_in_zone(pos3, z))
		if not hit_zone: continue
		if String(z.kind) == "cafe":
			if int(game.progress.credits) < 25:
				game.notify("风铃手冲特调需要 25 风屿币（当前 %d 币）" % int(game.progress.credits), 2.4)
				return true
			game.progress.credits -= 25
			game.save()
			game.hp = game.max_hp()
			game.stamina = 100.0
			game.exhausted = false
			game.city_buff_timer = 90.0
			if game.car: game.car.juice = 100.0
			if game.hero.has_method("trigger_consume"):
				game.hero.trigger_consume()
			else:
				game.hero.trigger_interact()
			game.fx.interact_ripple(ip + Vector3.UP * 0.9, "ffcf7a")
			game.sound.play("upgrade", -10.5, 1.15)
			game.stunt_toast = "风铃室内手冲特调 · 全状态回满 + 90s 疾风! (-25 币)"
			game.stunt_toast_time = 2.6
			game.stunt_toast_col = Color("ffdc86")
			return true
		elif String(z.kind) == "garage":
			if _service_vehicle_at_garage(pos3):
				return true
			if game.wanted and game.wanted.stars > 0:
				return not game.driving
			game.open_garage()
			return true
		elif String(z.kind) == "safehouse":
			if game.wanted and game.wanted.stars > 0 and game.wanted.police_can_see(pos3):
				game.notify("警方正目击安全屋！先甩开追兵视线再进屋休整！", 2.6)
				return true
			if game.racing or (game.missions and not String(game.missions.active_job).is_empty()):
				game.notify("正在执行计时任务或竞速，请先完成或取消后再休整！", 2.6)
				return true
			game.world.set_hour(game.world.hour + 8.0)
			game.hp = game.max_hp()
			game.stamina = 100.0
			game.exhausted = false
			if game.survival: game.survival.bonus_shield = maxf(game.survival.bonus_shield, 45.0)
			if game.wanted and game.wanted.stars > 0:
				game.wanted.clear_wanted()
			game.save()
			game.hero.trigger_interact()
			game.fx.pulse(ip + Vector3.UP * 0.8, "d698ff", 8.5, Vector3.UP)
			game.sound.play("harp", -10.0, 1.12)
			game.stunt_toast = "海景安全屋休整 8 小时 · 存档完成 · 警方通缉已清除!"
			game.stunt_toast_time = 3.2
			game.stunt_toast_col = Color("d698ff")
			return true
		elif String(z.kind) == "mart":
			if bool(z.get("bag_ready", false)):
				z.bag_ready = false
				if is_instance_valid(z.get("cash_bag")): (z.cash_bag as Node3D).visible = false
				game.award_credits(350, "便利店劫案现金袋!!", true, Color("5ef2a8"))
				game.save()
				if game.sound: game.sound.play("upgrade", -8.0, 1.25)
				if game.fx: game.fx.burst(ip + Vector3.UP * 1.1, "5ef2a8", 24, 1.4)
				return true
			if bool(z.get("robbed", false)):
				game.notify("店员仍在惊恐躲避中，便利店暂未恢复营业！", 2.4)
				return true
			if int(game.progress.credits) < 60:
				game.notify("风屿币不足（需要 60 币）— 或举枪瞄准店员触发抢劫！", 2.6)
				return true
			game.progress.credits -= 60
			game.hp = game.max_hp()
			game.stamina = 100.0
			if game.survival:
				game.survival.bonus_shield = maxf(game.survival.bonus_shield, 45.0)
				game.survival.bag["pepper"] = int(game.survival.bag.get("pepper", 0)) + 1
				game.survival.bag["coconut"] = int(game.survival.bag.get("coconut", 0)) + 1
			if game.chemistry:
				game.chemistry.grenades = mini(9, int(game.chemistry.grenades) + 3)
			game.hero.trigger_interact()
			game.fx.interact_ripple(ip + Vector3.UP * 1.0, "5ef2a8")
			game.sound.play("upgrade", -9.5, 1.18)
			game.stunt_toast = "24H 便利店补给完成 · +45 护盾 / +3 手雷 / +2 食材 (-60 币)"
			game.stunt_toast_time = 2.8
			game.stunt_toast_col = Color("5ef2a8")
			game.save()
			return true
	return false

func trigger_store_robbery(z: Dictionary) -> bool:
	if bool(z.get("robbed", false)): return false
	z.robbed = true
	z.rob_cd = 65.0
	z.bag_ready = true
	if is_instance_valid(z.get("cash_bag")): (z.cash_bag as Node3D).visible = true
	var cp: Vector3 = z.cashier_pos
	if game.fx:
		game.fx.pulse(cp, "ff4a3a", 8.0)
		game.fx.burst(cp, "ffe278", 18, 1.3)
	if game.sound:
		game.sound.play("horn", -8.0, 1.62)
		game.sound.play("buzz", -10.0, 1.38)
	if world.life:
		world.life.disturb(cp, 46.0, "gun", game.fx, game.sound)
	if world.story:
		world.story.say("24H 便利店店员", "惊慌举手投降", "ff8c68", "别开枪！！钱都在柜台现金袋里，全给你！！（警报已拉响！）", 5.2, cp)
	if game.wanted:
		game.wanted.report_crime("hijack", cp, 2)
		game.wanted.report_crime("assault", cp, 1)
	game.stunt_toast = "便利店突袭警报!!  按 E 抓走现金袋 (+350 币) 并冲出警方包围!"
	game.stunt_toast_time = 3.2
	game.stunt_toast_col = Color("ff5c5c")
	return true

func check_store_robbery(cam_pos: Vector3, cam_dir: Vector3) -> bool:
	if not visible or not game: return false
	# Only real ranged weapons (Bow / Rifles / SMG / Sniper) can hold up the 24H Mart cashier!
	if not (game.hero.selected in [1, 3, 4, 5]): return false
	for z in zones:
		if String(z.kind) != "mart" or bool(z.get("robbed", false)): continue
		if not _point_in_zone(game.hero.position, z): continue
		var cp: Vector3 = z.cashier_pos
		var to_c := cp - cam_pos
		if to_c.length() < 9.5 and to_c.normalized().dot(cam_dir) > 0.72:
			return trigger_store_robbery(z)
	return false

func tick(dt: float, eye: Vector3):
	if not game or not is_instance_valid(world) or game.arena.visible or game.party.active or (game.royale and game.royale.active):
		visible = false
		current_interior = ""
		current_interior_sub = ""
		return
	visible = true
	time += dt
	var found_name := ""
	var found_sub := ""
	for z in zones:
		# Keep robbery cooldown ticking even when player leaves >165m away outdoors!
		if String(z.kind) == "mart" and float(z.get("rob_cd", 0.0)) > 0.0:
			z.rob_cd = maxf(0.0, float(z.rob_cd) - dt)
			if float(z.rob_cd) <= 0.0:
				z.robbed = false; z.bag_ready = false
				if is_instance_valid(z.get("cash_bag")): (z.cash_bag as Node3D).visible = false
		var zr: Node3D = z.get("root")
		if is_instance_valid(zr):
			var d2_z := eye.distance_squared_to(Vector3(z.center))
			# Cull all interior furniture surfaces cleanly when player is >165m away outdoors!
			zr.visible = d2_z < 165.0 * 165.0
			if not zr.visible: continue
		if z.has("holo") and is_instance_valid(z.holo):
			(z.holo as Node3D).rotation.y = time * 1.8
		if String(z.kind) == "mart":
			var cs: Skeleton3D = z.get("cashier_skel", null)
			if is_instance_valid(cs) and eye.distance_squared_to(Vector3(z.center)) < 28.0 * 28.0:
				var al: int = int(z.get("cashier_al", -2))
				var ar: int = int(z.get("cashier_ar", -2))
				var fl: int = int(z.get("cashier_fl", -2))
				var fr: int = int(z.get("cashier_fr", -2))
				if al == -2:
					al = cs.find_bone("J_Bip_L_UpperArm")
					ar = cs.find_bone("J_Bip_R_UpperArm")
					fl = cs.find_bone("J_Bip_L_LowerArm")
					fr = cs.find_bone("J_Bip_R_LowerArm")
					z["cashier_al"] = al; z["cashier_ar"] = ar
					z["cashier_fl"] = fl; z["cashier_fr"] = fr
				if bool(z.get("robbed", false)):
					var trm := sin(time * 22.0) * 0.06
					# Anatomical Y-axis elbow bend for cashier hands-up surrender (ZERO 54deg lateral Z snap!)
					if ar >= 0: cs.set_bone_pose_rotation(ar, cs.get_bone_rest(ar).basis.get_rotation_quaternion() * Quaternion.from_euler(Vector3(0.45, 0.25, 1.18 + trm)))
					if al >= 0: cs.set_bone_pose_rotation(al, cs.get_bone_rest(al).basis.get_rotation_quaternion() * Quaternion.from_euler(Vector3(0.45, -0.25, -1.18 - trm)))
					if fr >= 0: cs.set_bone_pose_rotation(fr, cs.get_bone_rest(fr).basis.get_rotation_quaternion() * Quaternion.from_euler(Vector3(0.0, 1.22, 0.0)))
					if fl >= 0: cs.set_bone_pose_rotation(fl, cs.get_bone_rest(fl).basis.get_rotation_quaternion() * Quaternion.from_euler(Vector3(0.0, -1.22, 0.0)))
				else:
					if ar >= 0: cs.set_bone_pose_rotation(ar, cs.get_bone_rest(ar).basis.get_rotation_quaternion() * Quaternion.from_euler(Vector3(0.0, 0.0, -1.12)))
					if al >= 0: cs.set_bone_pose_rotation(al, cs.get_bone_rest(al).basis.get_rotation_quaternion() * Quaternion.from_euler(Vector3(0.0, 0.0, 1.12)))
					if fr >= 0: cs.set_bone_pose_rotation(fr, cs.get_bone_rest(fr).basis.get_rotation_quaternion())
					if fl >= 0: cs.set_bone_pose_rotation(fl, cs.get_bone_rest(fl).basis.get_rotation_quaternion())
		if _point_in_zone(eye, z):
			found_name = String(z.name)
			found_sub = String(z.sub)
			z["service_cd"] = maxf(0.0, float(z.get("service_cd", 0.0)) - dt)
			if String(z.kind) == "garage" and game.driving and float(z["service_cd"]) <= 0.0:
				var needs_paynspray: bool = (game.wanted != null and game.wanted.stars > 0) or (game.car != null and game.car.has_method("needs_repair") and game.car.needs_repair())
				if needs_paynspray:
					z["service_cd"] = 3.0
					_service_vehicle_at_garage(eye)
	current_interior = found_name
	current_interior_sub = found_sub
	if not current_interior.is_empty() and world and world.story:
		world.story.clear_ambient_line()
