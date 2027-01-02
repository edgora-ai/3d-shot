extends "res://games/skywake/terrain.gd"

const TILE_SIZE = 20.5
const TILE_RADIUS = 2
const TILE_SIDE = TILE_RADIUS*2+1
const COVER_SPANS = [86.,69.]
const SHADE_SIZE = (GRID-1)*2+1
const SHADOW_COMPACT = 55.
const SHADOW_FAR = 185.
enum Weather { CLEAR, RAINBOW, STORM, AURORA, MIST }
const WEATHER_NAMES = ["晴岚", "虹霁", "骤雨惊雷", "极光星夜", "晨雾缭绕"]
const REEF_CENTER = Vector2(-420., -20.)
const Ecology = preload("res://games/skywake/ecology.gd")
const Story = preload("res://games/skywake/story.gd")
const WorldLife = preload("res://games/skywake/world_life.gd")
const IslandEnvBuilder = preload("res://games/skywake/island_environment_builder.gd")
const IslandTownBuilder = preload("res://games/skywake/island_town_builder.gd")
const IslandMegaWorld = preload("res://games/skywake/island_mega_world.gd")

var sun: DirectionalLight3D
var env := Environment.new()
var sky_mat := ShaderMaterial.new()
var sea_mat := ShaderMaterial.new()
var horizon_peak_mat: ShaderMaterial = null
var cloud_sea_mat: ShaderMaterial = null
var sky_falls_mat: ShaderMaterial = null
var sky_updraft_mat: ShaderMaterial = null
var mills: Array[Node3D] = []
var birds: Array[Node3D] = []
var jellies: Array[Dictionary] = []
var underwater_root: Node3D
var mega_root: Node3D
var rain_node: MultiMeshInstance3D
var rain_mat: ShaderMaterial
var rainbow_node: MeshInstance3D
var rainbow_mat: ShaderMaterial
var weather := Weather.CLEAR
var weather_cycle_t := 240.0
var lightning := 0.
var lightning_timer := 3.5
var lightning_struck := false
var underwater_depth := 0.
var underwater_active := false
var ecology: Node3D
var story: Node3D
var life: Node3D
var meadow: Array[MultiMesh] = []
var grass_materials: Array[ShaderMaterial] = []
var ground_cover: Node3D
var grass_tiles: Array[Node3D] = []
var cover_cell := Vector2i.MAX
var motes: MultiMeshInstance3D
var beacons: Array[Node3D] = []
var sky_relics: Array[Dictionary] = []
var orbital_rings: Array[Dictionary] = []
var tree_spots: Array[Dictionary] = []
var tree_grid := {}
var city_rooftops: Array[Dictionary] = []
var traffic: Array[Dictionary] = []
var traffic_lights: Array[Dictionary] = []
var signal_phase := 0.0
var _sig_mats := {}
var city_night_lights: Array[Dictionary] = []
var plaza_benches: Array[Vector3] = []
var _emerald_pier_info := {}
var _royale_hide_world := false
var time := 0.
var hour := 8.35
var _last_sky_hour := -999.
var _last_sun_hour := -999.
var _sun_cross := 1.
var light_level := 1.
var twilight := -1.
var dawn_level := 0.
var fast_shadows := false
var realtime_budget := false
var shade_pixels := PackedByteArray()
var shade_map: ImageTexture

func _init():
	add_child(arena)

func is_raining() -> bool:
	return weather == Weather.STORM and map_id == MapId.PACIFIC

func weather_name() -> String:
	if weather == Weather.STORM:
		if map_id == MapId.DESERT: return "沙暴骤起"
		if map_id == MapId.FROST: return "极地暴雪"
	return WEATHER_NAMES[weather]

func set_royale_world_hidden(hidden: bool):
	if _royale_hide_world == hidden:
		return
	_royale_hide_world = hidden
	sync_ground_cover()

func build(visuals := true):
	tree_spots.clear()
	tree_grid.clear()
	city_rooftops.clear()
	orbital_rings.clear()
	traffic.clear()
	traffic_lights.clear()
	_sig_mats.clear()
	city_night_lights.clear()
	plaza_benches.clear()
	art.batch_enabled = visuals
	build_ground(visuals)
	if visuals:
		build_sky()
		build_horizon()
		shade_pixels.resize(SHADE_SIZE*SHADE_SIZE)
		art.shapes.canopy = art.shapes.leaf_tuft
		art.shapes.branch = art.shapes.flared_trunk
		art.shapes.pine = art.shapes.pine_tier
		var _glb := func(k: String, path: String, scissor := true):
			if not art.glb_meshes.has(k):
				var sc: PackedScene = ResourceLoader.load(path)
				if sc: art.load_glb_mesh(k, sc, scissor)
		_glb.call("tree_hero","res://assets/nature/island_tree.glb")
		_glb.call("tree_lod","res://assets/nature/island_tree_lod.glb")
		_glb.call("tree_b","res://assets/nature/island_tree_b.glb")
		_glb.call("tree_b_lod","res://assets/nature/island_tree_b_lod.glb")
		_glb.call("tree_c","res://assets/nature/island_tree_c.glb")
		_glb.call("tree_c_lod","res://assets/nature/island_tree_c_lod.glb")
		_glb.call("palm","res://assets/nature/palm_tree.glb")
		_glb.call("palm_lod","res://assets/nature/palm_tree_lod.glb")
		_glb.call("pine","res://assets/nature/pine_tree.glb")
		_glb.call("maple","res://assets/nature/maple_tree.glb")
		_glb.call("maple_lod","res://assets/nature/maple_tree_lod.glb")
		_glb.call("blossom","res://assets/nature/blossom_tree.glb")
		_glb.call("snow_pine","res://assets/nature/snow_pine.glb")
		_glb.call("snow_crag","res://assets/nature/snow_crag.glb",false)
		_glb.call("mesa_arch","res://assets/nature/mesa_arch.glb",false)
		_glb.call("dry_tree","res://assets/nature/dry_tree.glb")
		_glb.call("camp_deck","res://assets/props/camp_deck.glb",false)
		_glb.call("boulder","res://assets/nature/boulder.glb",false)
		_glb.call("rock_moss","res://assets/nature/rock_moss.glb",false)
		_glb.call("rock_crag","res://assets/nature/rock_crag.glb",false)
		_glb.call("coastal_cliff","res://assets/nature/coastal_cliff.glb",false)
		_glb.call("coastal_cliff_b","res://assets/nature/coastal_cliff_b.glb",false)
		_glb.call("rock_face","res://assets/nature/rock_face.glb",false)
		_glb.call("rock_face_b","res://assets/nature/rock_face_b.glb",false)
		_glb.call("coast_rocks","res://assets/nature/coast_rocks.glb",false)
		_glb.call("shrub_a","res://assets/nature/shrub_a.glb")
		_glb.call("shrub_b","res://assets/nature/shrub_b.glb")
		_glb.call("fern","res://assets/nature/fern.glb")
		_glb.call("tropical_plant","res://assets/nature/tropical_plant.glb")
		_glb.call("orbital_ring","res://assets/scifi/orbital_ring.glb",false)
		_glb.call("research_gate","res://assets/scifi/research_gate.glb",false)
		_glb.call("arcology_a","res://assets/scifi/arcology_a.glb",false)
		_glb.call("arcology_b","res://assets/scifi/arcology_b.glb",false)
		_glb.call("arcology_c","res://assets/scifi/arcology_c.glb",false)
		# 6 Distinct Coastal Metropolis Architectural Palettes (eliminates uniform grey-box clones!)
		if not art.glb_meshes.has("arco_ivory"):
			art.clone_glb_tinted("arco_ivory",    "arcology_a", Color("eef2f5"), Color("c4b498"), Color("1c6c84"), Color("ffdc8e"), Color("4af2ff"), 1.6)
			art.clone_glb_tinted("arco_terra",    "arcology_b", Color("d89674"), Color("503a2e"), Color("1e4a60"), Color("ffd07a"), Color("ff7c4c"), 1.5)
			art.clone_glb_tinted("arco_obsidian", "arcology_c", Color("283648"), Color("788ca0"), Color("18426c"), Color("ffbe68"), Color("4cf6ff"), 2.1)
			art.clone_glb_tinted("arco_emerald",  "arcology_b", Color("a8c6b6"), Color("3c5c54"), Color("186a68"), Color("ffe294"), Color("5cfcb8"), 1.6)
			art.clone_glb_tinted("arco_gold",     "arcology_a", Color("dcd2be"), Color("ba9454"), Color("383c48"), Color("ffe084"), Color("ffd45c"), 1.8)
			art.clone_glb_tinted("arco_coral",    "arcology_c", Color("ead8cc"), Color("2c4a68"), Color("206c9c"), Color("ffd486"), Color("ff9268"), 1.6)
		_glb.call("mirror_spire","res://assets/scifi/mirror_spire.glb",false)
		_glb.call("relay_turbine","res://assets/scifi/relay_turbine.glb",false)
		_glb.call("turbine_rotor","res://assets/scifi/turbine_rotor.glb",false)
		_glb.call("bridge_pylon","res://assets/scifi/bridge_pylon.glb",false)
		_glb.call("streetlamp_pro","res://assets/scifi/streetlamp_pro.glb",false)
		_glb.call("beacon_core","res://assets/props/beacon_core.glb",false)
		_glb.call("submerged_arch","res://assets/props/submerged_arch.glb",false)
		_glb.call("coral_kelp","res://assets/props/coral_kelp_pro.glb",false)
		_glb.call("fort_ruin","res://assets/scifi/fort_ruin.glb",false)
		_glb.call("barrier","res://assets/scifi/barrier.glb",false)
		# GTA-Style Lived-In Coastal World Assets (Cafés, Piers, Highway Pit-Stops, Billboards & Story Terminals!)
		_glb.call("coastal_cafe","res://assets/world/coastal_cafe.glb",false)
		_glb.call("harbor_pier","res://assets/world/harbor_pier.glb",false)
		_glb.call("roadside_diner","res://assets/world/roadside_diner.glb",false)
		_glb.call("neon_billboard","res://assets/world/neon_billboard.glb",false)
		_glb.call("bus_shelter","res://assets/world/bus_shelter.glb",false)
		_glb.call("cafe_patio","res://assets/world/cafe_patio_set.glb",false)
		_glb.call("vending_kiosk","res://assets/world/vending_kiosk.glb",false)
		_glb.call("story_terminal","res://assets/world/story_beacon_terminal.glb",false)
		# Round 15 Sculpted Mirror City Civic Landmarks, Promenade Furniture & Glass Sky-Bridges (GPU-instanced MultiMesh!)
		_glb.call("plaza_fountain","res://assets/props/plaza_fountain_pro.glb",false)
		_glb.call("city_gateway","res://assets/props/city_gateway_pro.glb",false)
		_glb.call("plaza_bench","res://assets/props/plaza_bench_pro.glb",false)
		_glb.call("plaza_bollard","res://assets/props/plaza_bollard_pro.glb",false)
		_glb.call("sky_bridge","res://assets/props/sky_bridge_pro.glb",false)
	build_islets(visuals)
	build_town(visuals)
	build_relics(visuals)
	build_forest()
	build_mega_colliders()
	if not visuals: return
	build_bridges_and_rails()
	build_mega_world()
	build_underwater()
	build_weather()
	ecology = Ecology.new()
	add_child(ecology)
	ecology.setup(self)
	story = Story.new()
	add_child(story)
	story.setup(self)
	if not _emerald_pier_info.is_empty():
		story._register_pier(_emerald_pier_info.p, _emerald_pier_info.dir, float(_emerald_pier_info.yaw), float(_emerald_pier_info.deck_y), 20.8, 2.7)
	life = WorldLife.new()
	add_child(life)
	life.setup(self)
	var shade := Image.create_from_data(SHADE_SIZE,SHADE_SIZE,false,Image.FORMAT_R8,shade_pixels)
	shade.generate_mipmaps()
	shade_map = ImageTexture.create_from_image(shade)
	shade_pixels.clear()
	ground_material.set_shader_parameter("shade_map",shade_map)
	art.flush(self)
	ground_cover = art.node(self)
	ground_cover.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	arena.visibility_changed.connect(sync_ground_cover)
	sync_ground_cover()
	build_grass(false)
	if map_id == MapId.PACIFIC:
		build_grass(true)
	for index in TILE_SIDE*TILE_SIDE:
		var tile := art.node(ground_cover)
		grass_tiles.append(tile)
		for layer in meadow.size():
			var field := MultiMeshInstance3D.new()
			field.multimesh = meadow[layer]
			field.material_override = grass_materials[layer]
			field.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			tile.add_child(field)
	update_cover(START)
	build_wind()
	set_hour(hour)

func sync_ground_cover():
	var hide_living: bool = arena.visible or _royale_hide_world
	ground_cover.visible = not arena.visible
	if underwater_root: underwater_root.visible = not arena.visible
	if mega_root: mega_root.visible = not arena.visible
	if ecology: ecology.visible = not arena.visible
	if life: life.visible = not hide_living
	if story: story.visible = not hide_living
	for c in traffic:
		var cn: Node3D = c.get("node")
		if is_instance_valid(cn): cn.visible = not hide_living and float(c.get("hidden_t", 0.0)) <= 0.0
	if rain_node: rain_node.visible = false
	if rainbow_node: rainbow_node.visible = not arena.visible and weather==Weather.RAINBOW and not underwater_active
	apply_atmosphere()
	update_shadows()

func shade_ground(at: Vector2, radius: float):
	if shade_pixels.is_empty(): return
	var center := (at+Vector2.ONE*HALF)*(2./STEP)
	var reach := maxf(1.25,radius*(2./STEP))
	var first := Vector2i((center-Vector2.ONE*reach).floor()).clampi(0,SHADE_SIZE-1)
	var last := Vector2i((center+Vector2.ONE*reach).ceil()).clampi(0,SHADE_SIZE-1)
	for row in range(first.y,last.y+1):
		for column in range(first.x,last.x+1):
			var depth := 1.-center.distance_squared_to(Vector2(column,row))/(reach*reach)
			if depth<=0.: continue
			var index := row*SHADE_SIZE+column
			shade_pixels[index] = maxi(shade_pixels[index],roundi(255.*depth*depth))

func update_cover(eye: Vector2):
	if arena.visible or grass_tiles.is_empty(): return
	var center := Vector2i((eye/TILE_SIZE).round())
	if center==cover_cell: return
	var first := center-Vector2i.ONE*TILE_RADIUS
	for index in grass_tiles.size():
		var cell := first+Vector2i(index%TILE_SIDE,index/TILE_SIDE)
		var slot := posmod(cell.y,TILE_SIDE)*TILE_SIDE+posmod(cell.x,TILE_SIDE)
		var tile := grass_tiles[slot]
		var at := Vector2(cell)*TILE_SIZE
		if cover_cell!=Vector2i.MAX and tile.position==Vector3(at.x,0.,at.y): continue
		place_cover(tile,cell,at)
	cover_cell = center

func place_cover(tile: Node3D, cell: Vector2i, at: Vector2):
	tile.position = Vector3(at.x,0.,at.y)
	tile.rotation.y = (hash(cell)&3)*PI*.5
	var half := Vector2.ONE*TILE_SIZE*.5
	var town := (at-CITY).abs()
	tile.visible = (map_id != MapId.PACIFIC) or maxf(town.x,town.y)+half.x>=CITY_HALF
	if not tile.visible: return
	var low := Vector2i(((at-half+Vector2.ONE*HALF)/STEP).floor()).clampi(0,GRID-1)
	var high := Vector2i(((at+half+Vector2.ONE*HALF)/STEP).ceil()).clampi(0,GRID-1)
	var bottom := INF
	var top := -INF
	for row in range(low.y,high.y+1):
		for column in range(low.x,high.x+1):
			var level := heights[row*GRID+column]
			bottom = minf(bottom,level)
			top = maxf(top,level)
	tile.visible = top>5. and bottom<168.
	var bounds := AABB(Vector3(-half.x-1.,bottom-.2,-half.y-1.),Vector3(TILE_SIZE+2.,top-bottom+1.4,TILE_SIZE+2.))
	var radius := bounds.size.length()*.5
	for field: MultiMeshInstance3D in tile.get_children():
		field.custom_aabb = bounds
		field.visibility_range_end = COVER_SPANS[field.get_index()]*.5+radius

func build_wind():
	motes = MultiMeshInstance3D.new()
	var motes_mat := ShaderMaterial.new()
	motes_mat.shader = preload("res://shaders/pollen.gdshader")
	motes_mat.set_shader_parameter("atlas",atlas)
	motes_mat.set_shader_parameter("atlas_half",HALF+STEP*.5)
	motes_mat.set_shader_parameter("atlas_span",SPAN+STEP)
	var seeds := MultiMesh.new()
	seeds.transform_format = MultiMesh.TRANSFORM_3D
	seeds.mesh = art.shapes.gem
	seeds.instance_count = 318
	for i in seeds.instance_count:
		var at := Vector3(rng.randf()*35.,rng.randf()*12.,rng.randf()*35.)
		seeds.set_instance_transform(i,Transform3D(Basis.IDENTITY,at))
	motes.multimesh = seeds
	motes.material_override = motes_mat
	motes.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	motes.custom_aabb = AABB(Vector3(-HALF,-80,-HALF),Vector3(SPAN,920,SPAN))
	ground_cover.add_child(motes)

func build_sky():
	IslandEnvBuilder.build_sky(self)

func set_hour(value: float):
	IslandEnvBuilder.set_hour(self, value)

func set_weather(mode: int):
	weather = posmod(mode, WEATHER_NAMES.size())
	weather_cycle_t = 260.0
	lightning = 0.
	lightning_timer = 2.8
	apply_atmosphere()

func set_underwater(depth: float):
	# Zero deadband below SEA (switches fog strictly at camera.y < SEA!)
	var now_under := depth > 0.001 and not arena.visible
	if now_under == underwater_active and absf(depth - underwater_depth) < .4:
		return
	underwater_depth = depth if now_under else 0.
	underwater_active = now_under
	apply_atmosphere()

func apply_atmosphere():
	IslandEnvBuilder.apply_atmosphere(self)

func build_underwater():
	IslandEnvBuilder.build_underwater(self)

func build_weather():
	IslandEnvBuilder.build_weather(self)

func build_horizon():
	IslandEnvBuilder.build_horizon(self)

func build_islets(visuals: bool):
	# Preserve identical RNG draw count for deterministic simulation parity across build_town/build_forest!
	for i in 42:
		rng.randf_range(880.,2750.)
		rng.randf_range(210.,460.)
		rng.randf_range(10.,46.)
		for j in 6: rng.randf()
	for j in 6: rng.randf()
	if not visuals: return
	# Iconic Living Slowly-Rotating Pacific Orbital Acoustic Ring-Station (tilted 20 deg toward overlook!)
	var crown := Vector3(-340., 178., -460.)
	if art.glb_meshes.has("orbital_ring"):
		var orb_pivot := art.node(self, crown)
		orb_pivot.rotation = Vector3(0.34, 0.42, -0.08)
		var orb_mi := MeshInstance3D.new()
		orb_mi.mesh = art.glb_meshes["orbital_ring"]
		orb_mi.scale = Vector3.ONE * 1.58
		orb_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		orb_mi.visibility_range_end = 4900.0
		orb_pivot.add_child(orb_mi)
		orbital_rings.append({"node": orb_mi, "speed": 0.085, "base_y": 0.0, "bob": 1.6})
	else:
		art.stamp_glb("orbital_ring", crown, Vector3.ONE * 1.58, Vector3(0.34, 0.42, -0.08), 4900., false)
	# Secondary distant orbital telemetry relay above Northern Starfall Sanctuary for archipelago continuity
	art.stamp_glb("orbital_ring", Vector3(4., 242., -1288.), Vector3.ONE * 0.92, Vector3(0.28, 1.05, 0.06), 4900., false)
	# Silky translucent cyan harmonic resonance beam & sea-spray mist ring plunging into the turquoise lagoon
	var beam_mat := ShaderMaterial.new()
	beam_mat.shader = preload("res://shaders/orbital_beam.gdshader")
	var core_beam := art.mesh_node(self, art.shapes.tube, beam_mat, Vector3(crown.x, (crown.y - 22. + SEA) * 0.5, crown.z))
	core_beam.scale = Vector3(14.0, crown.y - 22. - SEA, 14.0)
	core_beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var spray := ShaderMaterial.new()
	spray.shader = preload("res://shaders/spray_glow.gdshader")
	spray.set_shader_parameter("tint", Vector3(0.72, 0.94, 1.0))
	spray.set_shader_parameter("opacity", 0.32)
	var mist := art.mesh_node(self, art.shapes.orb, spray, Vector3(crown.x, SEA + 2.5, crown.z))
	mist.scale = Vector3(42., 10., 42.)
	mist.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func islet(_at: Vector3, _r: float):
	pass

func build_grass(flowers: bool):
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var uv := PackedVector2Array()
	var indices := PackedInt32Array()
	var distant := PackedInt32Array()
	var stem_count := 2 if flowers else 8
	for i in stem_count:
		var a := i*2.4
		var start := Vector3(cos(a),0.,sin(a))*rng.randf_range(.04,.32)
		var wide := Vector3(cos(a*3.1),0.,sin(a*3.1))*(.008 if flowers else .032)
		var up := Vector3(sin(a)*.095,rng.randf_range(.26,.44) if flowers else rng.randf_range(.18,.36),cos(a)*.095)
		var k := verts.size()
		verts.append_array([start-wide,start+wide,start+.57*up+.55*wide,start+.57*up-.55*wide,start+up])
		uv.append_array([Vector2.ZERO,Vector2.ZERO,Vector2(0,.55),Vector2(0,.55),Vector2(0,1)])
		indices.append_array([k,k+1,k+2,k,k+2,k+3,k+3,k+2,k+4])
		distant.append_array([k,k+1,k+4])
		if flowers:
			for j in 5:
				k = verts.size()
				var right := Vector3(cos(j*TAU/5.),.50,sin(j*TAU/5.))*.036
				var side := right.cross(Vector3.UP)*.52
				var tip := start+up
				verts.append_array([tip,tip+right*.79+side,tip+right*1.18,tip+right*.79-side])
				uv.append_array([Vector2.ONE,Vector2.ONE,Vector2.ONE,Vector2.ONE])
				indices.append_array([k,k+1,k+2,k,k+2,k+3])
				distant.append_array([k,k+1,k+3])
	normals.resize(verts.size())
	normals.fill(Vector3.UP)
	var mesh := MultiMesh.new()
	mesh.transform_format = MultiMesh.TRANSFORM_3D
	mesh.use_colors = true
	mesh.mesh = art.array_mesh(verts,indices,normals,uv,PackedVector2Array(),{.024:distant})
	var span: float = COVER_SPANS[int(flowers)]
	mesh.instance_count = roundi((2000 if flowers else 14000)*TILE_SIZE*TILE_SIZE/(span*span))
	meadow.append(mesh)
	var colors := [Color("ece7d6"),Color("dec26b"),Color("9fb4d8"),Color("c97462"),Color("f2efe4")]
	for i in mesh.instance_count:
		var cell := Vector3(rng.randf()-.5,0.,rng.randf()-.5)*TILE_SIZE
		mesh.set_instance_transform(i,Transform3D(Basis.IDENTITY,cell))
		mesh.set_instance_color(i,colors[floori(cell.x*.29+cell.z*.08+sin(cell.z*.55)*2.+5.)%colors.size()].srgb_to_linear())
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shaders/grass.gdshader")
	mat.set_shader_parameter("atlas",atlas)
	mat.set_shader_parameter("atlas_half",HALF+STEP*.5)
	mat.set_shader_parameter("atlas_span",SPAN+STEP)
	mat.set_shader_parameter("shade_map",shade_map)
	mat.set_shader_parameter("shade_half",HALF+STEP*.25)
	mat.set_shader_parameter("shade_span",SPAN+STEP*.5)
	mat.set_shader_parameter("map_id",map_id)
	mat.set_shader_parameter("flowers",flowers)
	mat.set_shader_parameter("span",span)
	grass_materials.append(mat)

func preview_ground(active: bool):
	for material in grass_materials: material.set_shader_parameter("near_fade",3.8 if active else .7)

func set_grass_wake(pos3: Vector3, radius: float, strength: float):
	for material in grass_materials:
		material.set_shader_parameter("wake_pos", pos3)
		material.set_shader_parameter("wake_radius", radius)
		material.set_shader_parameter("wake_strength", strength)

const _RT_CULL_KEYS := ["tree_hero", "tree_lod", "tree_b", "tree_b_lod", "tree_c", "tree_c_lod", "palm", "palm_lod", "pine", "maple", "maple_lod", "blossom", "snow_pine", "dry_tree", "boulder", "rock_moss", "rock_crag"]

func set_detail(fast: bool):
	fast_shadows = fast
	apply_realtime_budget(realtime_budget, fast)

func apply_realtime_budget(enabled: bool, fast := false):
	realtime_budget = enabled
	fast_shadows = fast
	var is_fwd_plus := RenderingServer.get_current_rendering_method() == "forward_plus"
	var is_gles3 := RenderingServer.get_current_rendering_method() == "gl_compatibility"
	var is_mob := OS.has_feature("mobile") or not is_fwd_plus
	var grass_ratio := (0.14 if (OS.has_feature("mobile") and fast) else (0.22 if (is_mob and fast) else (0.34 if fast else 0.56))) if enabled else (0.42 if fast else 1.0)
	for li in meadow.size():
		if enabled and is_gles3 and fast and li == 1:
			meadow[li].visible_instance_count = 0
		else:
			meadow[li].visible_instance_count = roundi(meadow[li].instance_count * grass_ratio) if grass_ratio < 0.99 else -1
	if is_instance_valid(motes) and motes.multimesh:
		motes.multimesh.visible_instance_count = 96 if (enabled and is_gles3) else -1
	# Disable costly Forward+ SSAO/SSR on real-time Retina / mobile displays (saves ~95ms/frame; avoids Forward Mobile warnings!)
	env.ssao_enabled = is_fwd_plus and (not fast) and (not enabled)
	env.ssr_enabled = is_fwd_plus and (not fast) and (not enabled)
	var tree_cap := (220.0 if (OS.has_feature("mobile") or is_gles3) else 420.0) if fast else (300.0 if is_gles3 else 580.0)
	for ch in get_children():
		if ch is MultiMeshInstance3D and ch.has_meta("_glb_key"):
			var k := String(ch.get_meta("_glb_key"))
			var bv := float(ch.get_meta("_base_vis"))
			var mmi := ch as MultiMeshInstance3D
			if enabled and is_gles3 and k in ["fern", "tropical_plant", "shrub_a", "shrub_b"]:
				mmi.visibility_range_end = minf(bv, 48.0 + minf(mmi.get_aabb().size.length() * 0.5, 40.0))
			elif enabled and is_gles3 and k in ["rock_face", "rock_face_b", "coastal_cliff", "coastal_cliff_b", "coast_rocks"]:
				mmi.visibility_range_end = minf(bv, tree_cap + minf(mmi.get_aabb().size.length() * 0.5, 220.0))
			elif enabled and k in _RT_CULL_KEYS:
				var hd := mmi.get_aabb().size.length() * 0.5
				var cap_k := 185.0 if (is_gles3 and k in ["boulder", "rock_moss", "rock_crag"]) else tree_cap
				mmi.visibility_range_end = minf(bv, cap_k + (minf(hd, 220.0) if is_gles3 else hd))
				if is_gles3 and fast: mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			else:
				mmi.visibility_range_end = bv
	apply_atmosphere()
	update_shadows()

func update_shadows():
	if not sun: return
	var is_gles3 := RenderingServer.get_current_rendering_method() == "gl_compatibility"
	var compact := fast_shadows or arena.visible
	if compact:
		if (OS.has_feature("mobile") or is_gles3) and not arena.visible:
			# 2-split mobile cascade: 14.5m near split with smooth blend eliminates foreground road seam & mosaic shimmer!
			sun.directional_shadow_max_distance = 52.0
			sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
			sun.directional_shadow_split_1 = 0.28
			sun.directional_shadow_pancake_size = 18.0
			sun.directional_shadow_blend_splits = true
		else:
			sun.directional_shadow_max_distance = SHADOW_COMPACT
			sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
			sun.directional_shadow_blend_splits = false
	elif realtime_budget:
		sun.directional_shadow_max_distance = 110.0
		sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
		sun.directional_shadow_split_1 = 0.16
		sun.directional_shadow_blend_splits = false
	else:
		sun.directional_shadow_max_distance = SHADOW_FAR
		sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
		sun.directional_shadow_split_1 = 0.06
		sun.directional_shadow_split_2 = 0.18
		sun.directional_shadow_split_3 = 0.44
		sun.directional_shadow_blend_splits = true
	sun.shadow_bias = 0.045 if is_gles3 else 0.035
	sun.shadow_normal_bias = 1.35 if is_gles3 else 0.68

func build_town(visuals: bool):
	IslandTownBuilder.build_town(self, visuals)

func build_traffic_signals():
	IslandTownBuilder.build_traffic_signals(self)

func is_red_for_axis(axis: int) -> bool:
	var cyc := fposmod(signal_phase, 12.0)
	if axis == 0:
		return cyc >= 5.0
	return cyc < 6.2 or cyc >= 11.0

var _traffic_car_src: PackedScene = null
var _traffic_sedan_src: PackedScene = null
var _traffic_suv_src: PackedScene = null
var _traffic_meshes: Array = []
var _traffic_sedan_meshes: Array = []
var _traffic_suv_meshes: Array = []
var _city_head_mat: StandardMaterial3D = null
var _city_tail_cruise_mat: StandardMaterial3D = null
var _city_tail_brake_mat: StandardMaterial3D = null

func _prepare_city_vehicle_parts(scene: PackedScene) -> Array:
	return IslandTownBuilder.prepare_city_vehicle_parts(self, scene)

func build_traffic_car(color: String, idx := 0):
	IslandTownBuilder.build_traffic_car(self, color, idx)

func _register_tree(base: Vector3, top_y: float, rad: float, kind: int, has_solid := false):
	var xz := Vector2(base.x, base.z)
	var cell := Vector2i(int(floorf(xz.x / 24.0)), int(floorf(xz.y / 24.0)))
	if not tree_grid.has(cell):
		tree_grid[cell] = []
	(tree_grid[cell] as Array).append({"xz": xz, "base_y": base.y, "top_y": maxf(base.y + 3.2, top_y), "radius": clampf(rad, 0.34, 1.48), "kind": kind, "has_solid": has_solid})

func find_tree_trunk(xz: Vector2, alt: float, max_dist := 1.05) -> Dictionary:
	if tree_grid.is_empty(): return {"hit": false}
	var cx := int(floorf(xz.x / 24.0))
	var cz := int(floorf(xz.y / 24.0))
	var best: Dictionary = {}
	var best_d := 1e9
	for ox in range(-1, 2):
		for oz in range(-1, 2):
			var cell := Vector2i(cx + ox, cz + oz)
			if not tree_grid.has(cell): continue
			for tr: Dictionary in tree_grid[cell]:
				if alt < float(tr.base_y) - 0.8 or alt > float(tr.top_y) + 0.35: continue
				var d := xz.distance_to(tr.xz as Vector2)
				var lim: float = float(tr.radius) + max_dist
				if d <= lim and d < best_d:
					best_d = d
					best = tr
	if best.is_empty(): return {"hit": false}
	var n2 := xz - (best.xz as Vector2)
	n2 = n2.normalized() if n2.length_squared() > 0.001 else Vector2.UP
	return {"hit": true, "xz": best.xz, "base_y": best.base_y, "top_y": best.top_y, "radius": best.radius, "kind": best.kind, "normal": n2}

func nearest_plaza_bench(pos3: Vector3, max_dist := 3.6) -> Vector3:
	var best := Vector3.INF
	var best_d := max_dist
	for bp in plaza_benches:
		var d := pos3.distance_to(bp)
		if d < best_d:
			best_d = d
			best = bp
	return best

func build_relics(visuals: bool):
	for i in SITES.size():
		var p: Vector2 = SITES[i]
		var base := point(p)
		var boss := i == SITES.size()-1
		var r := 19. if boss else 7.8
		var gate_sc := 2.38 if boss else 1.02
		var gate_pos := point(p + Vector2(0., -4.))
		for side: float in [-1.,1.]:
			var pier_xz := p + Vector2(side * 8.0 * gate_sc, -4.0)
			solid(pier_xz, Vector2(2.35, 5.5) * gate_sc, gate_pos.y + 17.4 * gate_sc)
			if not in_city(p):
				var flank_c := r + (8.0 if boss else 4.6)
				var fp_c := p + Vector2(side * flank_c, -3.2)
				solid(fp_c, Vector2(2.4, 2.2) * (1.45 if boss else 0.85), point(fp_c).y + (5.8 if boss else 3.4))
		if not visuals: continue
		# Realistic Brutalist Concrete & Brushed-Steel Pacific Acoustic Research Outpost Gate + Deep Retaining Pier Caissons!
		art.stamp_glb("research_gate", gate_pos - Vector3.UP * 0.45, Vector3.ONE * gate_sc, Vector3.ZERO, 2400., i == 0)
		for side: float in [-1., 1.]:
			var pc := p + Vector2(side * 8.0 * gate_sc, -4.0)
			var pmin := gate_pos.y
			for ox_p: float in [-2.3, 2.3]:
				for oz_p: float in [-5.3, 5.3]:
					pmin = minf(pmin, height(pc + Vector2(ox_p, oz_p) * gate_sc))
			var ph := maxf(1.2, (gate_pos.y - 0.35) - (pmin - 2.0))
			art.stamp("box", Vector3(pc.x, gate_pos.y - 0.35 - ph * 0.5, pc.y), Vector3(4.65 * gate_sc, ph, 10.7 * gate_sc), "66707a")
		# Ground wilderness outposts organically with volcanic coastal rock faces & biome-accurate foliage!
		if not in_city(p):
			var flank := r + (8.0 if boss else 4.6)
			for side: float in [-1., 1.]:
				var fp := p + Vector2(side * flank, -3.2)
				art.stamp_glb("rock_face", point(fp, -1.4), Vector3(4.8, 5.2, 4.4) * (1.45 if boss else 0.85), Vector3(0.05, side * 0.65 + i * 0.4, 0.), 1500., false)
				var bp := p + Vector2(side * (r * 0.78), 3.6)
				art.stamp_glb("barrier", point(bp, -0.08), Vector3.ONE * 1.15, Vector3(0., side * 0.28, 0.), 550., false)
				var rkey_o := "rock_moss" if map_id == MapId.PACIFIC else "boulder"
				var ro_p := p + Vector2(side * (r + 3.4), -5.8)
				art.stamp_glb(rkey_o, Vector3(ro_p.x, _rock_ground_y(ro_p, 2.8, 0.45), ro_p.y), Vector3.ONE * 2.8, Vector3(0., side * 1.1 + i, 0.), 680., false)
				if map_id == MapId.PACIFIC:
					art.stamp_glb("fern", point(p + Vector2(side * (r + 2.2), 1.4), -0.06), Vector3(0.42, 0.65, 0.42), Vector3(0., i * 1.3 + side, 0.), 320., false)
					art.stamp_glb("tropical_plant", point(p + Vector2(side * (r + 4.4), 0.2), -0.06), Vector3(0.36, 0.48, 0.36), Vector3(0., i * 2.1 - side, 0.), 260., false)
		var relic := art.node(self,base+Vector3.UP*4.7)
		var core_mi := MeshInstance3D.new()
		core_mi.mesh = art.glb_meshes["beacon_core"]
		core_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		core_mi.visibility_range_end = 900.0
		relic.add_child(core_mi)
		var beam_mat := ShaderMaterial.new()
		beam_mat.shader = preload("res://shaders/tower_beam.gdshader")
		var sky_beam := art.mesh_node(relic,art.shapes.tube,beam_mat,Vector3.UP*44.)
		sky_beam.name = "SkyBeam"
		sky_beam.scale = Vector3(.65,86.,.65)
		sky_beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		sky_beam.visibility_range_end = 1200.0
		if boss: relic.scale = Vector3.ONE*1.58
		beacons.append(relic)
	# Sleek Modern Coastal Sci-Fi Research Wind Turbines (100% dry land + deep concrete retaining plinths!)
	for p in [Vector2(-108,480),Vector2(-185,425),Vector2(196,380),Vector2(-680,515),Vector2(945,820),Vector2(-345,-920),Vector2(-1240,-610),Vector2(310,1180),Vector2(-1180,740),Vector2(1140,-1040)]:
		var b := point(p)
		if b.y < SEA + 2.5: continue
		solid(p,Vector2.ONE*3.1,b.y+18.)
		if not visuals: continue
		shade_ground(p,7.5)
		var t_min := b.y
		for ox_t: float in [-3.4, 3.4]:
			for oz_t: float in [-3.4, 3.4]:
				t_min = minf(t_min, height(p + Vector2(ox_t, oz_t)))
		var plinth_th := maxf(1.2, (b.y - 0.15) - (t_min - 1.5))
		art.stamp("tube", Vector3(p.x, b.y - 0.15 - plinth_th * 0.5, p.y), Vector3(7.1, plinth_th, 7.1), "6a7682")
		art.stamp_glb("relay_turbine", b - Vector3.UP * 0.25, Vector3.ONE, Vector3.ZERO, 2600., false)
		var rkey_t := "rock_moss" if map_id == MapId.PACIFIC else "boulder"
		var rt1: Vector2 = (p as Vector2) + Vector2(-4.2, 2.4)
		var rt2: Vector2 = (p as Vector2) + Vector2(4.0, -2.1)
		art.stamp_glb(rkey_t, Vector3(rt1.x, _rock_ground_y(rt1, 2.5, 0.45), rt1.y), Vector3.ONE * 2.5, Vector3(0., .8, 0.), 680., false)
		art.stamp_glb("boulder", Vector3(rt2.x, _rock_ground_y(rt2, 2.2, 0.50), rt2.y), Vector3.ONE * 2.2, Vector3(0., 2.4, 0.), 680., false)
		if map_id == MapId.PACIFIC:
			art.stamp_glb("fern", Vector3(p.x + 2.8, height(p + Vector2(2.8, 3.2)) - 0.06, p.y + 3.2), Vector3(0.55, 0.65, 0.55), Vector3(0., p.x, 0.), 320., false)
		# High-Poly Twisted NACA-Airfoil 3-Blade Sculpted Fiberglass Wind-Turbine Rotor aligned strictly to lowered nacelle hub (19.55 - 0.25 = 19.30m)!
		var blades := art.node(self, b + Vector3(0., 19.30, 2.75))
		var rotor_mi := MeshInstance3D.new()
		rotor_mi.mesh = art.glb_meshes["turbine_rotor"]
		rotor_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		rotor_mi.visibility_range_end = 820.0
		blades.add_child(rotor_mi)
		mills.append(blades)
	if not visuals: return
	for i in range(1,39):
		var p := track.sample_baked(i*track.get_baked_length()/39.)
		if in_city(p): continue
		var next := track.sample_baked(i*track.get_baked_length()/39.+4.)
		var dir := (next-p).normalized().orthogonal()
		for side in [-1,1]:
			var foot := point(p+dir*8.6*side)
			art.stamp("hex",foot+Vector3.UP*.75,Vector3(.26,1.4,.26),"cfd6dc")
			art.stamp("hex",foot+Vector3.UP*1.32,Vector3(.30,.28,.30),"38e8ff",Vector3.ZERO,"",.85)

func build_bridges_and_rails():
	IslandMegaWorld.build_bridges_and_rails(self)

func slide_trees(xz: Vector2, alt: float, radius := 0.35) -> Vector2:
	if tree_grid.is_empty(): return xz
	var p := xz
	var cx := int(floorf(p.x / 24.0))
	var cz := int(floorf(p.y / 24.0))
	for ox in range(-1, 2):
		for oz in range(-1, 2):
			var cell := Vector2i(cx + ox, cz + oz)
			if not tree_grid.has(cell): continue
			for ts in tree_grid[cell]:
				if bool(ts.get("has_solid", false)): continue
				if alt < float(ts.base_y) - 1.2 or alt > float(ts.top_y) + 0.5: continue
				var txz: Vector2 = ts.xz
				var min_d := float(ts.radius) + radius
				var diff := p - txz
				var d2 := diff.length_squared()
				if d2 < min_d * min_d:
					var d := sqrt(d2)
					p = txz + ((diff / d) if d > 0.001 else Vector2.RIGHT) * min_d
	return p

func tree_blocked(xz: Vector2, alt: float, radius := 0.26) -> bool:
	if tree_grid.is_empty(): return false
	var cx := int(floorf(xz.x / 24.0))
	var cz := int(floorf(xz.y / 24.0))
	for ox in range(-1, 2):
		for oz in range(-1, 2):
			var cell := Vector2i(cx + ox, cz + oz)
			if not tree_grid.has(cell): continue
			for ts in tree_grid[cell]:
				if alt < float(ts.base_y) - 0.8 or alt > float(ts.top_y) + 0.35: continue
				var min_d := float(ts.radius) + radius
				if xz.distance_squared_to(ts.xz as Vector2) < min_d * min_d:
					return true
	return false

func build_mega_colliders():
	IslandMegaWorld.build_mega_colliders(self)

func build_mega_world():
	IslandMegaWorld.build_mega_world(self)

func _make_sky_disc(r: float, segs: int) -> ArrayMesh:
	return IslandMegaWorld.make_sky_disc(art, r, segs)

func _make_sky_cone(r: float, depth: float, segs: int) -> ArrayMesh:
	return IslandMegaWorld.make_sky_cone(art, r, depth, segs)

const CORE_GROUNDING = preload("res://core/world/grounding_placer.gd")
var _ground_height_fn: Callable = func(x: float, z: float) -> float: return height(Vector2(x, z))

func _tree_bury(p: Vector2, sc: float, base_pad := 0.55) -> float:
	# Delegate perimeter root-flare slope grounding to Layer 1 CoreGroundingPlacer (zero floating roots!)
	var r_root := maxf(1.2, sc * 0.18)
	var stats := CORE_GROUNDING.sample_footprint(_ground_height_fn, p, r_root, 4)
	return maxf(0.0, float(stats["center_y"]) - float(stats["min_y"])) + base_pad + (1.0 - slope(p).y) * sc * 0.35

func _rock_ground_y(p: Vector2, rad: float, sink := 0.36) -> float:
	# Delegate 8-point perimeter rock grounding to Layer 1 CoreGroundingPlacer (zero downhill floating edges!)
	var r_s := maxf(1.0, rad * 1.18)
	return CORE_GROUNDING.grounded_y(_ground_height_fn, p, r_s, sink + 0.24, 8)

func build_forest():
	for i in 12400:
		var p := Vector2(rng.randf_range(-2220,2220),rng.randf_range(-2220,2220))
		if i<360: p = START+Vector2.from_angle(i*2.4)*rng.randf_range(16.,245.)
		if in_city(p) or height(p)<SEA+.8 or road_distance(p)<13. or p.distance_to(START)<13.5: continue
		if absf(p.x)<34. and p.y>460. and p.y<642.: continue
		var clear := false
		for site in SITES:
			if p.distance_to(site)<32.: clear = true
		if clear: continue
		var h := height(p)
		# Natural BotW forest clustering: lush woodlands separated by vast sweeping sunlit meadows!
		var density := sin(p.x*.016+p.y*.004)+cos(p.y*.023)+sin(p.x*.010-p.y*.011)
		if density<-.22 or rng.randf()<.14 or h>215.:
			if rng.randf()<.62: continue
			var r := rng.randf_range(.52,5.4)
			var rise := r*rng.randf_range(.47,.68)
			shade_ground(p,r*1.67)
			var ry := rng.randf()*TAU
			var rock_key := "boulder" if (r>2.4 or map_id != MapId.PACIFIC) else ("rock_moss" if h<135. else "rock_crag")
			var rock_y := _rock_ground_y(p, r * 1.35, rise * 0.34 + 0.28)
			art.stamp_glb(rock_key,Vector3(p.x, rock_y, p.y),Vector3(r*1.35,rise*1.45,r*1.35),Vector3(0.,ry,0.),360.,false)
			solid(p,Vector2.ONE*r*.83,h+rise,rise)
		else:
			tree(p,rng.randf_range(5.2,14.8),h>135. or (p.x>960. and p.y>440.))
	for off in [Vector2(-12.8,-5.3),Vector2(30,-12),Vector2(-28,-32),Vector2(-44,-30),Vector2(-45,-55),Vector2(38,-42),Vector2(42,-20)]:
		tree(START+off,rng.randf_range(8.5,12.),false)
	# Natural photogrammetry coastal cliffs, leaning palms & lush ferns framing the Overlook (Tidefall 3-layer key-art framing!)
	if not art.batch_enabled: return
	var over_rng := RandomNumberGenerator.new()
	over_rng.seed = 44219
	# Left foreground dramatic volcanic cliff wall & gnarled rooted island tree framing the title vista cleanly
	if map_id == MapId.DESERT:
		art.stamp_glb("mesa_arch", point(START + Vector2(-42.0, -58.0), -1.8), Vector3(1.85, 1.95, 1.85), Vector3(0.0, 0.62, 0.0), 2400., true)
		art.stamp_glb("palm", point(START + Vector2(-16.2, -7.8), -0.55), Vector3.ONE * 14.5, Vector3(0.03, 1.32, -0.05), 2000., true)
		var fg_b0 := point(START + Vector2(-16.2, -7.8))
		tree_spots.append({"pos": fg_b0 + Vector3.UP * 7.2, "base": fg_b0, "kind": 4})
		_register_tree(fg_b0, fg_b0.y + 8.5, 0.56, 4)
	elif map_id == MapId.FROST:
		art.stamp_glb("snow_crag", point(START + Vector2(-34.0, -42.0), -1.6), Vector3(1.55, 1.75, 1.55), Vector3(0.0, 0.72, 0.0), 2200., true)
		art.stamp_glb("snow_pine", point(START + Vector2(-16.2, -7.8), -0.45), Vector3(11.8, 12.8, 11.8), Vector3(0.02, 1.32, -0.03), 2000., true)
		var fg_b1 := point(START + Vector2(-16.2, -7.8))
		tree_spots.append({"pos": fg_b1 + Vector3.UP * 7.2, "base": fg_b1, "kind": 3})
		_register_tree(fg_b1, fg_b1.y + 8.5, 0.58, 3)
	else:
		art.stamp_glb("rock_face", point(START + Vector2(-18.5, -9.2), -1.6), Vector3(7.5, 8.2, 6.8), Vector3(0.05, 0.72, -0.06), 1400., true)
		art.stamp_glb("tree_hero", point(START + Vector2(-16.2, -7.8), -0.45), Vector3(11.6, 11.4, 11.6), Vector3(0.04, 1.32, -0.08), 1800., true)
		var fg_b2 := point(START + Vector2(-16.2, -7.8))
		tree_spots.append({"pos": fg_b2 + Vector3.UP * 6.8, "base": fg_b2, "kind": 2})
		_register_tree(fg_b2, fg_b2.y + 8.2, 0.65, 2)
	# Right foreground iconic leaning Pacific Coconut Palms (or Frost snow-pines) cleanly OFF the highway!
	var fg_key := "snow_pine" if map_id == MapId.FROST else "palm"
	for palm_cfg in [
		[START + Vector2(7.1, -8.8), 14.2, 2.85],   # Left of highway, arching gracefully above Ferrari 458 in title.png!
		[START + Vector2(28.5, -34.0), 17.5, 2.45], # Right bank of highway, rich midground coastal framing!
		[START + Vector2(-18.5, -19.5), 14.8, 0.55],# Left valley bluff palm
	]:
		var pp: Vector2 = palm_cfg[0]
		if road_distance(pp) >= 8.6:
			var pb := point(pp)
			art.stamp_glb(fg_key, pb - Vector3.UP * 0.58, Vector3.ONE * float(palm_cfg[1]), Vector3(0.03, float(palm_cfg[2]), 0.04), 2200., true)
			_register_tree(pb, pb.y + clampf(float(palm_cfg[1]) * 0.52, 5.5, 9.5), 0.48, 4 if map_id != MapId.FROST else 3)
	for c_off in [Vector3(-6.4,-3.8,2.6),Vector3(-10.8,-6.2,3.4),Vector3(-15.5,-9.8,4.0),Vector3(12.8,-11.5,2.6),Vector3(-22.,-18.,4.2),Vector3(24.,-22.,3.8)]:
		var cp := START+Vector2(c_off.x,c_off.y)
		if road_distance(cp)<9.2: continue
		art.stamp_glb(("rock_moss" if (c_off.x<0. and map_id == MapId.PACIFIC) else "boulder"),Vector3(cp.x, _rock_ground_y(cp, c_off.z, 0.46), cp.y),Vector3.ONE*c_off.z,Vector3(0.,over_rng.randf()*TAU,0.),420.,false)
	# Biome-accurate Overlook undergrowth (lush ferns/calathea on Archipelago; weathered boulders & arid scrub on Desert/Frost!)
	for i in 44:
		var ang := i*2.399
		var rad := over_rng.randf_range(5.4, 38.)
		var sp := START+Vector2(cos(ang),sin(ang))*rad
		if road_distance(sp)<8.6 or sp.distance_to(START)<4.6 or sp.distance_to(START+Vector2(5.68,-4.55))<5.6: continue
		var kind := i % 4
		if map_id == MapId.DESERT:
			if kind == 0:
				art.stamp_glb("boulder", point(sp, -0.35), Vector3.ONE * over_rng.randf_range(0.65, 1.35), Vector3(0., over_rng.randf()*TAU, 0.), 320., false)
		elif map_id == MapId.FROST:
			if kind == 0:
				art.stamp_glb("boulder", point(sp, -0.35), Vector3.ONE * over_rng.randf_range(0.75, 1.45), Vector3(0., over_rng.randf()*TAU, 0.), 320., false)
		elif kind == 0:
			art.stamp_glb("fern", point(sp, -0.06), Vector3.ONE * over_rng.randf_range(0.45, 0.85), Vector3(0., over_rng.randf()*TAU, 0.), 115., false)
		elif kind == 1:
			art.stamp_glb("tropical_plant", point(sp, -0.06), Vector3.ONE * over_rng.randf_range(0.32, 0.58), Vector3(0., over_rng.randf()*TAU, 0.), 105., false)
		else:
			var ssc := over_rng.randf_range(1.0, 1.7)
			if kind == 2:
				art.stamp_glb("shrub_a", point(sp, -0.08), Vector3(ssc * 0.34, ssc * 0.92, ssc * 1.15), Vector3(0., over_rng.randf()*TAU, 0.), 120., false)
			else:
				art.stamp_glb("shrub_b", point(sp, -0.08), Vector3.ONE * ssc, Vector3(0., over_rng.randf()*TAU, 0.), 120., false)
	# Dramatic Poly Haven vertical coastal sea-cliff faces & granite outcrops anchoring the bay volcanic massifs!
	var cliff_rng := RandomNumberGenerator.new()
	cliff_rng.seed = 55109
	for massif_c: Vector2 in [Vector2(-510.,-420.), Vector2(-190.,-550.), Vector2(330.,-390.), Vector2(-650.,110.)]:
		for k in 36:
			var ang := cliff_rng.randf()*TAU
			var rad := cliff_rng.randf_range(22., 245.)
			var mp: Vector2 = massif_c + Vector2(cos(ang),sin(ang))*rad
			if in_city(mp) or road_distance(mp)<26.: continue
			var mh := height(mp)
			if mh<SEA+6. or slope(mp).y>.92: continue
			var msc := cliff_rng.randf_range(14., 26.)
			var cmode := k % 5
			if cmode == 0:
				# coastal_cliff is 8.96 wide x 1.0 tall -> normalize X so it forms a grounded coastal bastion (ZERO flying shelves!)
				art.stamp_glb("coastal_cliff", Vector3(mp.x, mh - msc * 0.55, mp.y), Vector3(msc * 0.17, msc * 1.15, msc * 0.95), Vector3(0., ang + PI * 0.5, 0.), 3200., false)
			elif cmode == 1:
				# coastal_cliff_b is 4.08 wide x 1.0 tall -> normalize X cleanly
				art.stamp_glb("coastal_cliff_b", Vector3(mp.x, mh - msc * 0.55, mp.y), Vector3(msc * 0.34, msc * 1.12, msc * 0.95), Vector3(0., ang + PI * 0.5, 0.), 3200., false)
			elif cmode == 2:
				art.stamp_glb("rock_face", Vector3(mp.x, mh - msc * 0.52, mp.y), Vector3(msc * 1.05, msc * 1.10, msc * 1.05), Vector3(cliff_rng.randf_range(-.06,.06), cliff_rng.randf()*TAU, cliff_rng.randf_range(-.06,.06)), 3200., false)
			elif cmode == 3:
				art.stamp_glb("rock_face_b", Vector3(mp.x, mh - msc * 0.52, mp.y), Vector3(msc * 1.08, msc * 1.10, msc * 1.08), Vector3(cliff_rng.randf_range(-.06,.06), cliff_rng.randf()*TAU, cliff_rng.randf_range(-.06,.06)), 3200., false)
			else:
				# coast_rocks is 18.22 x 1 x 13.02 -> scale XZ down 10x so it is a grounded 22m volcanic rock outcrop!
				art.stamp_glb("coast_rocks", Vector3(mp.x, mh - msc * 0.58, mp.y), Vector3(msc * 0.11, msc * 0.95, msc * 0.14), Vector3(0., cliff_rng.randf()*TAU, 0.), 3000., false)
	# Dense Multi-Species Pacific Tropical Rainforest Canopy & Shoreline Coconut Palm Groves carpeting every island headland!
	var lush_rng := RandomNumberGenerator.new()
	lush_rng.seed = 88241
	for i in 4400:
		var lp := Vector2(lush_rng.randf_range(-2180.,2180.),lush_rng.randf_range(-2180.,2180.))
		if i < 1400:
			# Extra lush continuous tropical rainforest density across the iconic bay headlands facing START!
			lp = Vector2(lush_rng.randf_range(-780., 460.), lush_rng.randf_range(-680., 280.))
		if in_city(lp) or road_distance(lp)<15. or lp.distance_to(START)<42.: continue
		var lh := height(lp)
		if lh<SEA+1.5 or lh>178. or slope(lp).y<.68: continue
		var near_site := false
		for site in SITES:
			if lp.distance_to(site)<34.: near_site = true
		if near_site: continue
		var grove := sin(lp.x*.011+lp.y*.006)+cos(lp.y*.014-lp.x*.008)
		if grove<-.32 and i >= 1400: continue
		# Lush overlapping 3-species rainforest clusters + coastal coconut palm groves (2 lush full-canopy trees/cluster for 60+ FPS!)
		for c in 2:
			var cp := lp + (Vector2.ZERO if c==0 else Vector2.from_angle(lush_rng.randf()*TAU)*lush_rng.randf_range(6.4,17.5))
			if in_city(cp) or road_distance(cp)<13.5: continue
			var ch := height(cp)
			if ch<SEA+1.4 or ch>180. or slope(cp).y<.65: continue
			var th := lush_rng.randf_range(13.8, 26.2)
			shade_ground(cp, th * 0.72)
			var lt_kind := 4 if (map_id == MapId.DESERT or ch < SEA + 18.0) else (3 if (map_id == MapId.FROST or ch > 142.) else 0)
			_register_tree(Vector3(cp.x, ch, cp.y), ch + clampf(th * 0.52, 5.5, 11.5), clampf(th * 0.032, 0.42, 0.74), lt_kind)
			if map_id == MapId.DESERT:
				if ch < SEA + 18.0:
					art.stamp_glb("palm_lod", Vector3(cp.x, ch - _tree_bury(cp, th * 1.04, 0.45), cp.y), Vector3.ONE * th * 1.04, Vector3(0., lush_rng.randf()*TAU, 0.), 2600., false)
				elif c == 0:
					art.stamp_glb("dry_tree", Vector3(cp.x, ch - _tree_bury(cp, th * 0.68, 0.35), cp.y), Vector3.ONE * th * 0.68, Vector3(0., lush_rng.randf()*TAU, 0.), 1950., false)
			elif map_id == MapId.FROST:
				art.stamp_glb("snow_pine", Vector3(cp.x, ch - _tree_bury(cp, th * 1.12, 0.40), cp.y), Vector3(th*1.12, th*1.18, th*1.12), Vector3(0., lush_rng.randf()*TAU, 0.), 2600., false)
			elif cp.distance_to(Vector2(1140., 980.)) < 540.:
				if c == 0:
					art.stamp_glb("dry_tree", Vector3(cp.x, ch - _tree_bury(cp, th * 0.68, 0.35), cp.y), Vector3.ONE * th * 0.68, Vector3(0., lush_rng.randf()*TAU, 0.), 1950., false)
			elif cp.distance_to(Vector2(-820., 340.)) < 480.:
				art.stamp_glb("maple_lod", Vector3(cp.x, ch - _tree_bury(cp, th * 1.22, 0.48), cp.y), Vector3(th*1.22, th*1.12, th*1.22), Vector3(0., lush_rng.randf()*TAU, 0.), 2600., false)
			elif ch > 142.:
				art.stamp_glb("snow_pine", Vector3(cp.x, ch - _tree_bury(cp, th * 1.10, 0.40), cp.y), Vector3(th*1.10, th*1.16, th*1.10), Vector3(0., lush_rng.randf()*TAU, 0.), 2600., false)
			elif ch < SEA + 18.0 and (c == 0 or lush_rng.randf() < 0.62):
				art.stamp_glb("palm_lod", Vector3(cp.x, ch - _tree_bury(cp, th * 1.06, 0.45), cp.y), Vector3.ONE * th * 1.06, Vector3(0., lush_rng.randf()*TAU, 0.), 2600., false)
			else:
				var species: String = ["tree_lod", "tree_b_lod", "tree_c_lod"][(i + c) % 3]
				var slope_bury := _tree_bury(cp, th, 0.55)
				art.stamp_glb(species, Vector3(cp.x, ch - slope_bury, cp.y), Vector3(th*1.28, th*1.20, th*1.28), Vector3(0., lush_rng.randf()*TAU, 0.), 2750., false)

func tree(p: Vector2, h: float, pine: bool):
	var b := point(p)
	shade_ground(p,h*.65)
	rng.randf() # keep deterministic RNG draw parity
	if p.distance_to(SITES[1])<540.: rng.randf()
	# Keep Windbell Café Lounge walkable interior 100% clear of overhanging tree branches (RNG parity preserved!)
	if p.distance_to(Vector2(-32.5, 560.5)) < 11.5: return
	var size := h*.092
	solid(p,Vector2.ONE*size*.33,b.y+h*.71)
	var yaw := fposmod(p.x*.37+p.y*.53,TAU)
	var near_overlook := p.distance_to(START)<105.
	var cast_tree_sh := p.distance_to(START)<420.
	var in_mesa := p.distance_to(Vector2(1140., 980.)) < 540.
	var in_maple := p.distance_to(Vector2(-820., 340.)) < 480.
	var coastal_palm := not pine and not in_mesa and not in_maple and b.y < SEA + 14.5
	var t_kind := 3 if (map_id == MapId.FROST or (pine and b.y > 145.)) else (4 if (map_id == MapId.DESERT or in_mesa) else (1 if in_maple else 0))
	var sp_idx_reg := int(absf(p.x * 3. + p.y * 7.)) % 3
	# Calibrated directly to upgraded centered organic bark trunks (mid_r: 0.062/0.056/0.058 * 1.16 scale!)
	var visual_r := h * (0.072 if coastal_palm else (0.092 if in_maple else (0.088 if (map_id == MapId.DESERT or in_mesa) else (0.074 if (pine or map_id == MapId.FROST) else (0.065 if sp_idx_reg == 1 else (0.067 if sp_idx_reg == 2 else 0.072))))))
	var climb_h := clampf(h * 0.68, 4.0, 11.5)
	_register_tree(b, b.y + climb_h, maxf(0.42, visual_r), t_kind, true)
	if art.batch_enabled and tree_spots.size() < 2600:
		tree_spots.append({"pos": b + Vector3.UP * clampf(h * 0.62, 3.5, 11.5), "base": b, "kind": t_kind})
	if map_id == MapId.DESERT:
		if b.y < SEA + 16.5:
			art.stamp_glb("palm" if near_overlook else "palm_lod", b - Vector3.UP * _tree_bury(p, h * 1.24, 0.38), Vector3.ONE * h * 1.24, Vector3(0., yaw, 0.), 2450., near_overlook)
		else:
			art.stamp_glb("dry_tree", b - Vector3.UP * _tree_bury(p, h * 0.78, 0.30), Vector3.ONE * h * 0.78, Vector3(0., yaw, 0.), 2200., false)
	elif map_id == MapId.FROST:
		art.stamp_glb("snow_pine", b - Vector3.UP * _tree_bury(p, h * 1.14, 0.36), Vector3(h*1.14, h*1.20, h*1.14), Vector3(0., yaw, 0.), 2850., near_overlook)
	elif in_mesa:
		# Barren Red-Rock Highlands: wind-sculpted gnarled desert junipers!
		art.stamp_glb("dry_tree", b - Vector3.UP * _tree_bury(p, h * 0.78, 0.30), Vector3.ONE * h * 0.78, Vector3(0., yaw, 0.), 2200., false)
	elif in_maple:
		# Autumn Crimson Maple Valley: fiery vermilion & golden Japanese maples!
		var near_site1 := p.distance_to(SITES[1]) < 180.
		art.stamp_glb("maple" if near_site1 else "maple_lod", b - Vector3.UP * _tree_bury(p, h * 1.18, 0.44), Vector3(h*1.18, h*1.08, h*1.18), Vector3(0., yaw, 0.), 2600., near_site1)
	elif coastal_palm:
		# High-Poly leaning Pacific Coconut Palm (Hero 4.8K tris near overlook/foreground, 1.15K LOD1 across 5km archipelago!)
		art.stamp_glb("palm" if near_overlook else "palm_lod", b - Vector3.UP * _tree_bury(p, h * 1.28, 0.42), Vector3.ONE * h * 1.28, Vector3(0., yaw, 0.), 2450., near_overlook)
		if near_overlook or (int(absf(p.x + p.y)) % 3 == 0):
			art.stamp_glb("fern", b + Vector3(cos(yaw)*1.4, -0.06, sin(yaw)*1.4), Vector3.ONE * clampf(h*0.055, 0.38, 0.72), Vector3(0., yaw+0.8, 0.), 260., false)
	elif not pine:
		# Mix THREE distinct Poly Haven photogrammetry tropical coastal tree species (Hero near overlook, LOD1 across 5km!)
		var sp_idx := int(absf(p.x * 3. + p.y * 7.)) % 3
		var tkey: String = ("tree_hero" if near_overlook else "tree_lod") if sp_idx == 0 else (("tree_b" if near_overlook else "tree_b_lod") if sp_idx == 1 else ("tree_c" if near_overlook else "tree_c_lod"))
		var sbury := _tree_bury(p, h, 0.42)
		art.stamp_glb(tkey, b - Vector3.UP * sbury, Vector3(h*1.16, h*1.18, h*1.16), Vector3(0., yaw, 0.), 2750., cast_tree_sh)
		if near_overlook or (int(absf(p.x+p.y))%3==0):
			var ukey := "fern" if int(absf(p.x))%3==0 else ("tropical_plant" if int(absf(p.y))%3==1 else "shrub_a")
			var usc := clampf(h*0.052, 0.36, 0.68) if ukey in ["fern","tropical_plant"] else clampf(h*0.14, 0.85, 1.45)
			var uvec := Vector3(usc * 0.34, usc * 0.90, usc * 1.15) if ukey == "shrub_a" else Vector3.ONE * usc
			art.stamp_glb(ukey, b + Vector3(cos(yaw)*h*0.22, -0.07, sin(yaw)*h*0.22), uvec, Vector3(0., yaw+1.2, 0.), 95., false)
	else:
		# High-Poly Alpine Conifers: heavily snow-blanketed spruces above 145m, green pines below!
		var pkey := "snow_pine" if b.y > 145. else "pine"
		art.stamp_glb(pkey, b - Vector3.UP * _tree_bury(p, h * 1.12, 0.38), Vector3(h*1.12, h*1.18, h*1.12), Vector3(0., yaw, 0.), 2850., false)
	# Keep identical RNG sequence for deterministic simulation/visual parity (only broadleaf/palm draw 6x4!)
	if not pine:
		for j in 6:
			rng.randf_range(-.24,.24)
			rng.randf()
			rng.randf_range(.43,.63)
			rng.randf()

func tick(dt: float, visuals := true, eye := Vector3(0., 92., 620.), player_stealth := false, in_interior := false):
	time += dt
	lightning_struck = false
	set_meta("in_interior", in_interior)
	if not visuals:
		hour = fposmod(hour+dt/72.,24.)
		return
	set_hour(hour+dt/72.)
	if is_instance_valid(motes):
		motes.visible = not arena.visible and not underwater_active and not in_interior
	if ecology: ecology.tick(dt, eye, player_stealth, in_interior)
	for n in mills: n.rotation.z = time*.46
	if underwater_root:
		underwater_root.visible = not arena.visible and (underwater_active or eye.y < SEA + 28.0)
	if underwater_root and underwater_root.visible:
		for jelly in jellies:
			var jn: Node3D = jelly.node
			jn.position.y = jelly.base_y + sin(time*1.35 + jelly.phase)*jelly.amp
			jn.rotation.y = time*.18 + jelly.phase
	if is_raining() and not underwater_active:
		lightning_timer -= dt
		if lightning_timer<=0.:
			lightning = 1.0
			lightning_struck = true
			lightning_timer = 3.2+fposmod(time*1.73,4.2)
			if ecology: ecology.trigger_lightning_bolt(time)
		if lightning>0.:
			lightning = maxf(0.,lightning-dt*4.5)
			apply_atmosphere()
	# Gentle clear-visibility weather cycle in Open World only (never abruptly blinds player with fog/storm; F5 toggles any weather on demand!)
	if not arena.visible and not underwater_active and not _royale_hide_world:
		weather_cycle_t -= dt
		if weather_cycle_t <= 0.0:
			weather_cycle_t = rng.randf_range(360.0, 480.0)
			var next_w := Weather.CLEAR
			if map_id == MapId.FROST:
				next_w = Weather.AURORA if light_level < 0.35 else Weather.CLEAR
			elif map_id == MapId.PACIFIC:
				if weather == Weather.CLEAR and light_level < 0.32: next_w = Weather.AURORA
				elif weather == Weather.CLEAR: next_w = Weather.RAINBOW
				else: next_w = Weather.CLEAR
			set_weather(next_w)
	for i in beacons.size():
		beacons[i].rotation.y = time*.66
		beacons[i].position.y = height(SITES[i])+5.5+sin(time*1.8+i)*.42
	for sr in sky_relics:
		var rn: Node3D = sr.node
		if rn.visible:
			rn.rotation.y = time * 1.4
			rn.position.y = float(sr.pos.y) + sin(time * 2.2) * 0.48
	for oring in orbital_rings:
		var on: Node3D = oring.node
		on.rotation.y = time * float(oring.speed)
		on.position.y = float(oring.base_y) + sin(time * 0.55) * float(oring.bob)
	if arena.visible or _royale_hide_world:
		return
	var eye_xz := Vector2(eye.x, eye.z)
	if eye_xz.distance_squared_to(CITY) > 700.0 * 700.0:
		return
	# Cycle live Mirror City Intersection Traffic Lights (12s N/S <-> E/W cycle)!
	signal_phase = fposmod(signal_phase + dt, 12.0)
	if not _sig_mats.is_empty():
		var ns_g := signal_phase < 5.0
		var ns_a := signal_phase >= 5.0 and signal_phase < 6.2
		var ns_r := signal_phase >= 6.2
		var ew_g := signal_phase >= 6.2 and signal_phase < 11.0
		var ew_a := signal_phase >= 11.0
		var ew_r := signal_phase < 6.2
		(_sig_mats["ns_g"] as StandardMaterial3D).emission_energy_multiplier = 5.4 if ns_g else 0.12
		(_sig_mats["ns_a"] as StandardMaterial3D).emission_energy_multiplier = 5.4 if ns_a else 0.12
		(_sig_mats["ns_r"] as StandardMaterial3D).emission_energy_multiplier = 5.4 if ns_r else 0.12
		(_sig_mats["ew_g"] as StandardMaterial3D).emission_energy_multiplier = 5.4 if ew_g else 0.12
		(_sig_mats["ew_a"] as StandardMaterial3D).emission_energy_multiplier = 5.4 if ew_a else 0.12
		(_sig_mats["ew_r"] as StandardMaterial3D).emission_energy_multiplier = 5.4 if ew_r else 0.12
	for c in traffic:
		var cn: Node3D = c.node
		if float(c.bubble_t) > 0.0:
			c.bubble_t = maxf(0.0, float(c.bubble_t) - dt)
			if float(c.bubble_t) <= 0.0: c.bubble = ""
		if float(c.hidden_t) > 0.0:
			c.hidden_t = maxf(0.0, float(c.hidden_t) - dt)
			cn.visible = false
			continue
		cn.visible = true
		var sign_dir: float = float(c.dir)
		var lane: float = float(c.lane)
		var axis: int = int(c.axis)
		var cur_p := Vector2(lane, -float(c.along) * sign_dir) if axis == 0 else Vector2(float(c.along) * sign_dir, lane)
		var world_p := CITY + cur_p
		var fwd2 := Vector2(0.0, -sign_dir) if axis == 0 else Vector2(sign_dir, 0.0)
		var right2 := Vector2(fwd2.y, -fwd2.x)
		var target_spd: float = float(c.base_speed)
		if float(c.stopped_t) > 0.0:
			c.stopped_t = maxf(0.0, float(c.stopped_t) - dt)
			target_spd = 0.0
		else:
			# Politely yield & brake if player, parked player car, crosswalk pedestrian, or another city vehicle is directly ahead!
			var to_eye := eye_xz - world_p
			var ahead := to_eye.dot(fwd2)
			var lateral := absf(to_eye.dot(right2))
			if ahead > -2.5 and ahead < 16.5 and lateral < 4.4 and absf(eye.y - cn.position.y) < 4.0:
				target_spd = 0.0
			if target_spd > 0.5 and has_meta("parked_car_pos"):
				var pc3: Vector3 = get_meta("parked_car_pos")
				var to_pc := Vector2(pc3.x, pc3.z) - world_p
				if to_pc.dot(fwd2) > -2.0 and to_pc.dot(fwd2) < 16.0 and absf(to_pc.dot(right2)) < 4.2 and absf(pc3.y - cn.position.y) < 3.5:
					target_spd = 0.0
			if target_spd > 0.5 and life:
				for cit in life.citizens:
					if not bool(cit.get("crosswalk", false)): continue
					var to_cit := Vector2(cit.pos) - world_p
					if to_cit.dot(fwd2) > 0.5 and to_cit.dot(fwd2) < 12.5 and absf(to_cit.dot(right2)) < 4.2:
						target_spd = 0.0
						break
			# Inter-vehicle following distance + orthogonal intersection cross-traffic yield (ZERO ghost pass-through!)
			if target_spd > 0.5:
				var cur_along: float = float(c.along)
				for oc in traffic:
					if oc == c or float(oc.hidden_t) > 0.0: continue
					var ocn: Node3D = oc.get("node")
					if not is_instance_valid(ocn): continue
					if int(oc.axis) != axis:
						# Yield to orthogonal cross-traffic directly ahead in the intersection box
						var to_oc := Vector2(ocn.position.x, ocn.position.z) - world_p
						var oc_ahead := to_oc.dot(fwd2)
						if oc_ahead > 1.0 and oc_ahead < 12.5 and absf(to_oc.dot(right2)) < 5.5:
							target_spd = 0.0
							break
						continue
					if signf(float(oc.dir)) != signf(sign_dir): continue
					if absf(float(oc.lane) - lane) > 2.2: continue
					var gap: float = float(oc.along) - cur_along
					if gap > 0.5 and gap < 12.5:
						target_spd = minf(target_spd, 0.0 if gap < 8.0 else float(oc.speed) * 0.75)
						break
			# Obey live Mirror City intersection Red / Amber traffic lights at the EXACT 4 gantry intersections (0, ±110) & (±110, 0)!
			if target_spd > 0.5 and is_red_for_axis(axis):
				var cur_a: float = float(c.along)
				var stop_pts: Array[float] = []
				if absf(lane) < 20.0:
					stop_pts = [-110.0, 110.0]
				elif absf(absf(lane) - 110.0) < 20.0:
					stop_pts = [0.0]
				for stop_x: float in stop_pts:
					var dist_to_stop := (stop_x - 16.0) - cur_a
					if dist_to_stop > 0.0 and dist_to_stop < 11.5:
						target_spd = 0.0
						break
		c.speed = move_toward(float(c.speed), target_spd, dt * (26.0 if target_spd < 1.0 else 11.0))
		var want_brake := target_spd < 1.0
		if bool(c.get("braking", false)) != want_brake:
			c["braking"] = want_brake
			var bmat: StandardMaterial3D = _city_tail_brake_mat if want_brake else _city_tail_cruise_mat
			for tr in c.get("tail_refs", []):
				(tr[0] as MeshInstance3D).set_surface_override_material(int(tr[1]), bmat)
		var raw_along: float = float(c.along) + float(c.speed) * dt
		if raw_along > 240.0:
			# Smoothly turn around onto the opposite paved lane at the avenue end (stays 100% on Mirror City asphalt, NEVER drives onto grass or teleports!)
			raw_along = 240.0
			c.dir = -sign_dir
			sign_dir = -sign_dir
			var g_idx := roundi(lane / 110.0)
			c.lane = float(g_idx) * 110.0 + sign_dir * (7.8 if g_idx == 0 else 4.8)
			lane = float(c.lane)
			raw_along = -240.0
		c.along = raw_along
		var np := Vector2(lane, -raw_along * sign_dir) if axis == 0 else Vector2(raw_along * sign_dir, lane)
		var next := point(CITY + np, 0.04)
		var wrapped := cn.position.distance_squared_to(next) > 100.0
		cn.position = next
		cn.rotation.y = (0. if axis == 0 else -PI * .5) + (0. if sign_dir > 0. else PI)
		if wrapped: cn.reset_physics_interpolation()

func _exit_tree():
	# Unbind ALL runtime ImageTextures & Sky radiance cubemaps from ShaderMaterials so Metal 4 exits with 0 Texture RID leaks!
	if ground_material:
		ground_material.set_shader_parameter("atlas", null)
		ground_material.set_shader_parameter("shade_map", null)
	if sea_mat:
		sea_mat.set_shader_parameter("atlas", null)
		sea_mat.set_shader_parameter("day_hdri", null)
		sea_mat.set_shader_parameter("sunset_hdri", null)
	if sky_mat:
		sky_mat.set_shader_parameter("day_hdri", null)
		sky_mat.set_shader_parameter("sunset_hdri", null)
	if is_instance_valid(motes) and motes.material_override is ShaderMaterial:
		(motes.material_override as ShaderMaterial).set_shader_parameter("atlas", null)
	for gm in grass_materials:
		if gm:
			gm.set_shader_parameter("atlas", null)
			gm.set_shader_parameter("shade_map", null)
	grass_materials.clear()
	if is_instance_valid(ecology) and ecology.critters_mat:
		ecology.critters_mat.set_shader_parameter("atlas", null)
	for we_n in find_children("*", "WorldEnvironment", true, false):
		(we_n as WorldEnvironment).environment = null
	if env:
		env.sky = null
		env = null
	sky_mat = null
	sea_mat = null
	ground_material = null
	atlas = null
	map_texture = null
	shade_map = null
	if art:
		art.clear()
