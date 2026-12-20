extends "res://terrain.gd"

const TILE_SIZE = 14.5
const TILE_RADIUS = 3
const TILE_SIDE = TILE_RADIUS*2+1
const COVER_SPANS = [86.,69.]
const SHADE_SIZE = (GRID-1)*2+1
const SHADOW_COMPACT = 55.
const SHADOW_FAR = 86.
enum Weather { CLEAR, RAINBOW, STORM, AURORA, MIST }
const WEATHER_NAMES = ["晴岚", "虹霁", "骤雨惊雷", "极光星夜", "晨雾缭绕"]
const REEF_CENTER = Vector2(-420., -20.)
const Ecology = preload("res://ecology.gd")
const Story = preload("res://story.gd")
const WorldLife = preload("res://world_life.gd")

var sun: DirectionalLight3D
var env := Environment.new()
var sky_mat := ShaderMaterial.new()
var sea_mat := ShaderMaterial.new()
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
var city_rooftops: Array[Dictionary] = []
var traffic: Array[Dictionary] = []
var time := 0.
var hour := 8.35
var _last_sky_hour := -999.
var light_level := 1.
var twilight := -1.
var dawn_level := 0.
var fast_shadows := false
var shade_pixels := PackedByteArray()
var shade_map: ImageTexture

func _init():
	add_child(arena)

func build(visuals := true):
	tree_spots.clear()
	city_rooftops.clear()
	orbital_rings.clear()
	traffic.clear()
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
	build_islets(visuals)
	build_town(visuals)
	build_relics(visuals)
	build_forest()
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
	ground_cover.visible = not arena.visible
	if underwater_root: underwater_root.visible = not arena.visible
	if mega_root: mega_root.visible = not arena.visible
	if ecology: ecology.visible = not arena.visible
	if life: life.visible = not arena.visible
	if rain_node: rain_node.visible = not arena.visible and weather==Weather.STORM and not underwater_active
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
	tile.visible = maxf(town.x,town.y)+half.x>=CITY_HALF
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
	sun = DirectionalLight3D.new()
	var world_env := WorldEnvironment.new()
	world_env.environment = env
	env.background_mode = Environment.BG_SKY
	env.sky = Sky.new()
	sky_mat.shader = preload("res://shaders/sky.gdshader")
	sky_mat.set_shader_parameter("day_hdri",preload("res://assets/hdri/day_puresky_2k.hdr"))
	sky_mat.set_shader_parameter("sunset_hdri",preload("res://assets/hdri/sunset_puresky_2k.hdr"))
	sky_mat.set_shader_parameter("map_id",map_id)
	env.sky.sky_material = sky_mat
	env.sky.radiance_size = Sky.RADIANCE_SIZE_128
	env.sky.process_mode = Sky.PROCESS_MODE_INCREMENTAL
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_sky_contribution = .50
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	# Cinema AgX tonemapper: rich velvety shadows, crisp highlight rolloff, ZERO milky washout!
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.tonemap_exposure = 0.96
	env.tonemap_white = 6.5
	env.ssao_enabled = true
	env.ssao_radius = 1.05
	env.ssao_intensity = 1.50
	env.ssao_power = 1.65
	env.ssao_horizon = .06
	env.ssao_light_affect = .20
	env.ssil_enabled = false
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_depth_begin = 340.
	env.fog_depth_end = 5600.
	env.fog_depth_curve = .78
	env.fog_aerial_perspective = .48
	env.fog_sky_affect = .0
	env.fog_light_energy = .92
	env.fog_sun_scatter = .28
	env.fog_height = 18.
	env.fog_height_density = 0.
	env.volumetric_fog_enabled = false
	env.volumetric_fog_density = .0004
	env.volumetric_fog_albedo = Color(.82,.94,1.)
	env.volumetric_fog_anisotropy = .68
	env.volumetric_fog_length = 180.
	env.volumetric_fog_sky_affect = .02
	# Razor-sharp selective glow (ZERO full-screen haze/bloom blurring!)
	env.glow_enabled = true
	env.glow_normalized = true
	env.glow_intensity = .26
	env.glow_strength = .76
	env.glow_bloom = .0
	env.glow_hdr_threshold = 1.30
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_ADDITIVE
	env.set_glow_level(1,.0)
	env.set_glow_level(2,.48)
	env.set_glow_level(3,.18)
	env.set_glow_level(4,.0)
	env.adjustment_enabled = true
	env.adjustment_brightness = 0.99
	env.adjustment_saturation = 1.12
	env.adjustment_contrast = 1.10
	add_child(world_env)
	add_child(sun)
	sun.shadow_enabled = true
	sun.directional_shadow_split_1 = .05
	sun.directional_shadow_split_2 = .16
	sun.directional_shadow_split_3 = .42
	sun.directional_shadow_blend_splits = false
	sun.directional_shadow_fade_start = .88
	sun.shadow_bias = .035
	sun.shadow_normal_bias = 1.25
	sun.shadow_blur = .85
	sea_mat.shader = preload("res://shaders/sea.gdshader")
	sea_mat.set_shader_parameter("atlas",atlas)
	sea_mat.set_shader_parameter("atlas_half",HALF+STEP*.5)
	sea_mat.set_shader_parameter("atlas_span",SPAN+STEP)
	sea_mat.set_shader_parameter("map_id",map_id)
	sea_mat.set_shader_parameter("day_hdri",preload("res://assets/hdri/day_puresky_2k.hdr"))
	sea_mat.set_shader_parameter("sunset_hdri",preload("res://assets/hdri/sunset_puresky_2k.hdr"))
	var ocean := art.mesh_node(self,art.shapes.flat,sea_mat,Vector3.UP*SEA)
	ocean.scale = Vector3(28000.,1.,28000.)
	ocean.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func set_hour(value: float):
	hour = fposmod(value,24.)
	var theta := (hour-6.)*TAU/24.
	var up := sin(theta)*.86
	var dir := Vector3(.61*cos(theta),up,-.77*cos(theta)+.18).normalized()
	var day := smoothstep(-.23,.24,up)
	var dusk := 1.-smoothstep(.02,.34,absf(up))
	var dawn := dusk*(1.-smoothstep(10.,14.,hour))
	var lit := dir if up>=0. else -dir
	lit.y = maxf(.11,lit.y)
	sun.position = lit*200.
	sun.look_at(Vector3.ZERO)
	sea_mat.set_shader_parameter("sun_dir",dir)
	var sky_step := absf(hour - _last_sky_hour)
	if sky_step >= 0.015 or sky_step > 12.0 or light_level != day or twilight != dusk:
		_last_sky_hour = hour
		sky_mat.set_shader_parameter("sun_dir",dir)
	if light_level==day and twilight==dusk and absf(dawn_level-dawn)<.01: return
	light_level = day
	twilight = dusk
	dawn_level = dawn
	var twi_sun := Color("ff7228").lerp(Color("ffb07e"),dawn)
	var twi_fog := Color("e67448").lerp(Color("f09c88"),dawn)
	sun.light_energy = lerpf(.38,2.30,day)*(1.-.10*dusk)
	sun.light_color = Color("74a2ff").lerp(Color("fff2dc"),day).lerp(twi_sun,dusk*.94)
	env.ambient_light_color = Color("243c78").lerp(Color("5ca0e0"),day).lerp(Color("684274"),dusk*.62)
	env.ambient_light_energy = .18+.17*day
	env.fog_light_color = Color("162c5e").lerp(Color("4fa6e8"),day).lerp(twi_fog,dusk*.80)
	env.volumetric_fog_emission = Color("0a1838").lerp(Color("1c4060"),day).lerp(Color("603024"),dusk*.70)*.14
	sky_mat.set_shader_parameter("day",day)
	sky_mat.set_shader_parameter("dusk",dusk)
	sky_mat.set_shader_parameter("dawn",dawn)
	sea_mat.set_shader_parameter("day",day)
	sea_mat.set_shader_parameter("dusk",dusk)
	motes.material_override.set_shader_parameter("day",day)
	art.glass.set_shader_parameter("night",1.-day)
	ground_material.set_shader_parameter("night",1.-day)
	ground_material.set_shader_parameter("dusk",dusk)
	ground_material.set_shader_parameter("dawn",dawn)
	apply_atmosphere()

func set_weather(mode: int):
	weather = posmod(mode,WEATHER_NAMES.size())
	lightning = 0.
	lightning_timer = 2.8
	apply_atmosphere()

func set_underwater(depth: float):
	var now_under := depth>.05 and not arena.visible
	if now_under==underwater_active and absf(depth-underwater_depth)<.4: return
	underwater_depth = depth if now_under else 0.
	underwater_active = now_under
	apply_atmosphere()

func apply_atmosphere():
	if not sun: return
	var storm_amt := 1. if weather==Weather.STORM else 0.
	var aurora_amt := 1. if weather==Weather.AURORA else 0.
	var rainbow_amt := 1. if weather==Weather.RAINBOW else 0.
	var mist_amt := 1. if weather==Weather.MIST else 0.
	sky_mat.set_shader_parameter("storm",storm_amt)
	sky_mat.set_shader_parameter("aurora",aurora_amt)
	sky_mat.set_shader_parameter("mist",mist_amt)
	sky_mat.set_shader_parameter("lightning",lightning)
	sea_mat.set_shader_parameter("storm",storm_amt)
	sea_mat.set_shader_parameter("aurora",aurora_amt)
	var wet := .88 if weather==Weather.STORM else (.26 if weather in [Weather.MIST, Weather.RAINBOW] else 0.)
	var gust := 2.15 if weather==Weather.STORM else (1.15 if weather==Weather.RAINBOW else 1.0)
	ground_material.set_shader_parameter("wetness",wet)
	ground_material.set_shader_parameter("aurora",aurora_amt)
	for gm in grass_materials:
		gm.set_shader_parameter("wind_strength",gust)
		gm.set_shader_parameter("wetness",wet)
	if rain_node:
		rain_node.visible = weather==Weather.STORM and not arena.visible and not underwater_active
		rain_mat.set_shader_parameter("intensity",1. if rain_node.visible else 0.)
	if rainbow_node:
		rainbow_node.visible = weather==Weather.RAINBOW and not arena.visible and not underwater_active
		rainbow_mat.set_shader_parameter("strength",rainbow_amt*clampf(light_level*1.2,0.,1.))
	if underwater_active:
		var deep := clampf(underwater_depth/14.,0.,1.)
		env.fog_enabled = true
		env.fog_mode = Environment.FOG_MODE_EXPONENTIAL
		env.fog_density = lerpf(.024,.036,deep)
		env.fog_aerial_perspective = 0.
		env.fog_sky_affect = .92
		env.fog_light_color = Color("0d526e").lerp(Color("041f36"),deep)
		env.fog_sun_scatter = .25
		env.fog_height_density = 0.
		env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		env.ambient_light_color = Color("196b88").lerp(Color("0a3452"),deep)
		env.ambient_light_energy = .72
		env.volumetric_fog_enabled = not fast_shadows
		env.volumetric_fog_density = .018
		env.volumetric_fog_albedo = Color(.18,.68,.84)
		env.volumetric_fog_emission = Color(.02,.10,.16)
		env.volumetric_fog_length = 68.
		sun.light_energy = lerpf(.85,.35,deep)*(0.35+0.65*light_level)
		sun.light_color = Color("6ae0ff")
		return
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = .18+.17*light_level
	env.fog_sky_affect = .0
	if arena.visible or weather==Weather.STORM or weather==Weather.MIST:
		env.fog_mode = Environment.FOG_MODE_EXPONENTIAL
		env.fog_density = .0014 if arena.visible else (.00084 if weather==Weather.STORM else .00046)
		env.fog_aerial_perspective = .30 if weather!=Weather.MIST else .45
		env.fog_height = 56.0
		env.fog_height_density = .028 if (weather==Weather.MIST and not arena.visible) else 0.
	else:
		# Razor-sharp foreground (0-380m crisp) -> dreamy Pacific/Desert/Arctic aerial perspective across 8.32km!
		env.fog_mode = Environment.FOG_MODE_DEPTH
		env.fog_depth_begin = 320. if weather==Weather.RAINBOW else 420.
		env.fog_depth_end = 7400. if weather==Weather.RAINBOW else 9800.
		env.fog_depth_curve = .84
		env.fog_aerial_perspective = .38
		env.fog_height_density = 0.
	env.fog_sun_scatter = .72 if weather==Weather.MIST else (.56 if twilight > 0.35 else (.42 if weather==Weather.RAINBOW else (.12 if weather==Weather.STORM else .34)))
	var twi_fog2 := Color("f08c68").lerp(Color("f5a8a0"),dawn_level)
	var day_fog := Color("e2b278") if map_id==MapId.DESERT else (Color("8ec8f0") if map_id==MapId.FROST else Color("5cbcf8"))
	env.fog_light_color = Color("162c5e").lerp(day_fog,light_level).lerp(twi_fog2,twilight*.82)
	if weather==Weather.STORM: env.fog_light_color = env.fog_light_color.lerp(Color("2c4058"),.80)
	elif weather==Weather.MIST: env.fog_light_color = env.fog_light_color.lerp(Color("f4d4be").lerp(Color("d6e6f2"),light_level*.45),.72)
	elif weather==Weather.AURORA: env.fog_light_color = env.fog_light_color.lerp(Color("124454"),.45*(1.-light_level))
	env.volumetric_fog_enabled = (weather in [Weather.STORM, Weather.MIST]) and not fast_shadows and not arena.visible
	env.volumetric_fog_density = .00095 if weather==Weather.STORM else (.00055 if weather==Weather.MIST else 0.)
	env.volumetric_fog_albedo = Color(.72,.84,.96) if weather==Weather.STORM else Color(.98,.92,.86)
	env.volumetric_fog_length = 180. if weather==Weather.STORM else 220.
	env.volumetric_fog_emission = Color("0a1838").lerp(Color("1c4060"),light_level).lerp(Color("603024"),twilight*.70)*.14
	if weather==Weather.AURORA: env.volumetric_fog_emission += Color(.03,.16,.12)*(1.-light_level)
	elif weather==Weather.MIST: env.volumetric_fog_emission += Color(.12,.09,.07)*(0.3+0.7*light_level)
	sun.light_energy = lerpf(.36,2.85,light_level)*(1.-.15*twilight)*(1.-.58*storm_amt)+lightning*2.6
	var twi_sun2 := Color("ff803e").lerp(Color("ffb68c"),dawn_level)
	sun.light_color = Color("7aa8ff").lerp(Color("fff0d4"),light_level).lerp(twi_sun2,twilight*.86)
	if weather==Weather.STORM: sun.light_color = sun.light_color.lerp(Color("a4c2e0"),.75)

func build_underwater():
	# Sunken Moon Jellyfish Reef（「沉月水母湾」）beneath the central turquoise bay!
	underwater_root = art.node(self)
	underwater_root.name = "MoonJellyBay"
	var u_rng := RandomNumberGenerator.new()
	u_rng.seed = 90210
	var jelly_mesh := art.make_jellyfish_mesh()
	var jelly_shader := preload("res://shaders/jellyfish.gdshader")
	var palettes := [
		[Color("62e8ff"),Color("f75cc4")],
		[Color("7cf4e0"),Color("c468ff")],
		[Color("4dc8ff"),Color("ff74b8")]
	]
	var jelly_mats: Array[ShaderMaterial] = []
	for pal in palettes:
		var jm := ShaderMaterial.new()
		jm.shader = jelly_shader
		jm.set_shader_parameter("bell_color",pal[0])
		jm.set_shader_parameter("core_color",pal[1])
		jm.set_shader_parameter("pulse_speed",1.55+jelly_mats.size()*.22)
		jelly_mats.append(jm)
	# Heroic giant Queen Moon Jellyfish + surrounding bioluminescent school
	var spots := [
		Vector3(REEF_CENTER.x,-4.2,REEF_CENTER.y),
		Vector3(REEF_CENTER.x-14.,-5.8,REEF_CENTER.y-12.),
		Vector3(REEF_CENTER.x+16.,-5.2,REEF_CENTER.y+11.)
	]
	for idx in 24:
		var pos3: Vector3
		var sc: float
		if idx<spots.size():
			pos3 = spots[idx]
			sc = 2.65 if idx==0 else 1.85
		else:
			var ang := u_rng.randf()*TAU
			var rad := u_rng.randf_range(8.,108.)
			var px := REEF_CENTER.x+cos(ang)*rad
			var pz := REEF_CENTER.y+sin(ang)*rad
			var floor_h := height(Vector2(px,pz))
			if floor_h>SEA-4.2: continue
			pos3 = Vector3(px,lerpf(floor_h+3.2,SEA-2.2,u_rng.randf()),pz)
			sc = u_rng.randf_range(.72,1.55)
		var jn := art.mesh_node(underwater_root,jelly_mesh,jelly_mats[idx%jelly_mats.size()],pos3)
		jn.scale = Vector3.ONE*sc
		jn.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		jellies.append({"node":jn,"base_y":pos3.y,"phase":u_rng.randf()*TAU,"amp":u_rng.randf_range(.35,.95)})
	# Glowing sanctuary light inside Moon Jellyfish Bay
	var grotto_light := OmniLight3D.new()
	grotto_light.position = Vector3(REEF_CENTER.x,-3.6,REEF_CENTER.y)
	grotto_light.light_color = Color("5ef0ff")
	grotto_light.light_energy = 5.5
	grotto_light.omni_range = 48.
	grotto_light.omni_attenuation = 1.15
	underwater_root.add_child(grotto_light)
	# High-Poly Submerged Acoustic Sanctuary Arches & volcanic seabed reef outcrops inside Moon Jellyfish Bay!
	for i in 6:
		var a := TAU * i / 6.
		var rp := REEF_CENTER + Vector2(cos(a) * 26., sin(a) * 26.)
		var rb := point(rp)
		if rb.y > SEA - 3.: continue
		art.stamp_glb("submerged_arch", rb - Vector3.UP * 0.4, Vector3.ONE * 1.15, Vector3(0., a + PI * 0.5, 0.), 260., false)
	for i in 12:
		var a := TAU * i / 12. + 0.25
		var rp := REEF_CENTER + Vector2(cos(a) * u_rng.randf_range(14., 42.), sin(a) * u_rng.randf_range(14., 42.))
		var rb := point(rp)
		if rb.y > SEA - 3.2: continue
		var rs := u_rng.randf_range(2.4, 4.4)
		art.stamp_glb("coast_rocks", rb - Vector3.UP * 0.8, Vector3(rs * 0.26, rs * 1.15, rs * 0.32), Vector3(0., a, 0.), 220., false)
	# Coral fans, glowing sea-anemone gems & swaying kelp clusters
	for i in 85:
		var ang := u_rng.randf()*TAU
		var rad := u_rng.randf_range(5.,96.)
		var cp := REEF_CENTER+Vector2(cos(ang)*rad,sin(ang)*rad)
		var cb := point(cp)
		if cb.y>SEA-3.5: continue
		if i%3==0:
			art.stamp("crag",cb+Vector3.UP*.6,Vector3(2.8,1.9,2.6)*u_rng.randf_range(.6,1.5),"224254",Vector3(0.,ang,0.))
			art.stamp("gem",cb+Vector3.UP*1.9,Vector3(.55,1.4,.55),"ff6bb8" if i%2==0 else "4cf8e8",Vector3(.2,ang,.15),"",1.45)
		else:
			var kh := u_rng.randf_range(2.8,7.4)
			art.stamp("branch",cb+Vector3.UP*kh*.48,Vector3(.24,kh,.24),"1c6a5e",Vector3(.12,ang,.08))

func build_weather():
	# 3D GPU Rain streaks around the camera (Storm weather)
	rain_node = MultiMeshInstance3D.new()
	rain_mat = ShaderMaterial.new()
	rain_mat.shader = preload("res://shaders/rain.gdshader")
	var drops := MultiMesh.new()
	drops.transform_format = MultiMesh.TRANSFORM_3D
	drops.mesh = art.shapes.box
	drops.instance_count = 1500
	var w_rng := RandomNumberGenerator.new()
	w_rng.seed = 31415
	for i in drops.instance_count:
		var at := Vector3(w_rng.randf()*34.,w_rng.randf()*22.,w_rng.randf()*34.)
		drops.set_instance_transform(i,Transform3D(Basis.IDENTITY,at))
	rain_node.multimesh = drops
	rain_node.material_override = rain_mat
	rain_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	rain_node.custom_aabb = AABB(Vector3(-HALF,-80,-HALF),Vector3(SPAN,920,SPAN))
	rain_node.visible = false
	add_child(rain_node)
	# Volumetric coastal rainbow arching grandly across the 5km central bay & waterfall (Rainbow weather)
	rainbow_mat = ShaderMaterial.new()
	rainbow_mat.shader = preload("res://shaders/rainbow.gdshader")
	rainbow_node = art.mesh_node(self,art.make_rainbow_mesh(),rainbow_mat,Vector3(-260.,SEA-12.,-180.))
	rainbow_node.scale = Vector3.ONE*1.85
	rainbow_node.rotation.y = -.24
	rainbow_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	rainbow_node.visible = false

func build_horizon():
	# Sweeping 12.4 km Hyrule-scale continental horizon ranges separated by vast open ocean straits (NO spiky fence!)
	var noise := FastNoiseLite.new()
	noise.frequency = .00068
	noise.fractal_octaves = 4
	noise.fractal_type = FastNoiseLite.FRACTAL_FBM
	var ridge_n := FastNoiseLite.new()
	ridge_n.seed = 42
	ridge_n.frequency = .00095
	ridge_n.fractal_octaves = 3
	ridge_n.fractal_type = FastNoiseLite.FRACTAL_RIDGED
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var indices := PackedInt32Array()
	var steps := 512
	var rings := 26
	for ring in rings:
		var t := float(ring)/(rings-1)
		var r := lerpf(4500.,8600.,t)
		for i in steps:
			var ang := TAU*i/steps
			var dir := Vector2.from_angle(ang)
			# 4 broad distant continental massifs with wide open sunlit ocean vistas between them!
			var massifs := smoothstep(.05,.68,sin(ang*3.+.45)*.62+cos(ang*2.-1.1)*.52+sin(ang*5.+2.2)*.24)
			var profile := smoothstep(0.,.32,t)*(1.-smoothstep(.62,1.,t))
			var broad := (noise.get_noise_2dv(dir*r)*.5+.5)
			var spine := absf(ridge_n.get_noise_2dv(dir*r*.85))
			var h := (40.+380.*broad+320.*spine*spine)*massifs*profile - 58.
			var k := verts.size()
			verts.append(Vector3(dir.x*r,h,dir.y*r))
			normals.append(Vector3.UP)
			if ring==0: continue
			var a := k-steps
			var b := k-i+(i+1)%steps
			indices.append_array([a,k,b,a,b,b-steps])
	for i in range(0,indices.size(),3):
		var a := indices[i]
		var b := indices[i+1]
		var c := indices[i+2]
		var n := (verts[c]-verts[a]).cross(verts[b]-verts[a]).normalized()
		normals[a] += n
		normals[b] += n
		normals[c] += n
	for i in normals.size(): normals[i] = normals[i].normalized()
	var peak := ShaderMaterial.new()
	peak.shader = Shader.new()
	peak.shader.code = """shader_type spatial;
render_mode cull_disabled;
varying vec3 wp;
varying vec3 wn;
void vertex() {
	wp = VERTEX;
	wn = NORMAL;
}
void fragment() {
	float strata = sin(wp.y*.018 + sin(wp.x*.003+wp.z*.003)*1.8)*.5+.5;
	float foliage = (1.-smoothstep(65.,215.,wp.y))*smoothstep(.52,.86,wn.y);
	float snow = smoothstep(325.,430.,wp.y + wn.y*75. + sin(wp.x*.005)*28.);
	vec3 rock = mix(vec3(.18,.28,.40),vec3(.38,.44,.48),strata);
	vec3 base = mix(rock,vec3(.16,.38,.26),foliage);
	ALBEDO = mix(base,vec3(.92,.96,1.0),snow);
	ROUGHNESS = mix(.88,.55,snow);
}
void light() {
	float cel = smoothstep(-0.10, 0.25, dot(NORMAL, LIGHT));
	DIFFUSE_LIGHT += ALBEDO * LIGHT_COLOR / PI * (0.28 + 0.92 * cel) + ALBEDO * vec3(0.32, 0.56, 0.88) * (1.0 - cel) * 0.36;
}
"""
	var ridge := art.mesh_node(self,art.array_mesh(verts,indices,normals),peak)
	ridge.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Drifting Tears-of-the-Kingdom distant cloud-sea halo hovering along the far mountain foothills!
	var c_verts := PackedVector3Array()
	var c_uv := PackedVector2Array()
	var c_idx := PackedInt32Array()
	var c_segs := 96
	for i in c_segs+1:
		var a := TAU*i/c_segs
		var u := float(i)/c_segs
		for j in 2:
			var rr := 4100. if j==0 else 7800.
			c_verts.append(Vector3(cos(a)*rr,78.+j*22.,sin(a)*rr))
			c_uv.append(Vector2(u*8.,float(j)))
		if i<c_segs:
			var k := i*2
			c_idx.append_array([k,k+2,k+1,k+1,k+2,k+3])
	var cloud_sea_mat := ShaderMaterial.new()
	cloud_sea_mat.shader = Shader.new()
	cloud_sea_mat.shader.code = """shader_type spatial;
render_mode cull_disabled, depth_draw_never, unshaded;
void fragment() {
	float edge = sin(UV.y * PI);
	float billow = sin(UV.x * 6.283 + TIME * 0.04) * 0.5 + 0.5;
	float puff = sin(UV.x * 18.85 - TIME * 0.07 + UV.y * 2.5) * 0.5 + 0.5;
	float a = smoothstep(0.28, 0.86, edge * (0.55 + 0.45 * billow) * (0.62 + 0.38 * puff));
	ALBEDO = mix(vec3(0.76, 0.90, 1.0), vec3(1.0, 1.0, 0.99), puff * 0.7 + 0.3);
	ALPHA = a * 0.36;
}
"""
	var cloud_sea := art.mesh_node(self,art.array_mesh(c_verts,c_idx,PackedVector3Array(),c_uv),cloud_sea_mat)
	cloud_sea.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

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
	beam_mat.shader = Shader.new()
	beam_mat.shader.code = """shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_add;
varying float vy;
void vertex() { vy = clamp(VERTEX.y + 0.5, 0.0, 1.0); }
void fragment() {
	float fres = pow(max(0.0, abs(dot(NORMAL, VIEW))), 1.85);
	float pulse = 0.74 + 0.26 * sin(vy * 34.0 + TIME * 2.8);
	float edge = smoothstep(0.0, 0.08, vy) * smoothstep(1.0, 0.88, vy);
	ALBEDO = mix(vec3(0.14, 0.72, 0.96), vec3(0.55, 0.96, 1.0), fres);
	ALPHA = edge * fres * pulse * 0.34;
}"""
	var core_beam := art.mesh_node(self, art.shapes.tube, beam_mat, Vector3(crown.x, (crown.y - 22. + SEA) * 0.5, crown.z))
	core_beam.scale = Vector3(14.0, crown.y - 22. - SEA, 14.0)
	core_beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var spray := ShaderMaterial.new()
	spray.shader = Shader.new()
	spray.shader.code = """shader_type spatial;
render_mode cull_disabled, depth_draw_never, unshaded;
void fragment() {
	float f = pow(max(0.,dot(NORMAL,VIEW)),1.8);
	ALBEDO = vec3(.72,.94,1.);
	ALPHA = f*.32;
}"""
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

func set_detail(fast: bool):
	for layer in meadow:
		layer.visible_instance_count = roundi(layer.instance_count*.42) if fast else -1
	fast_shadows = fast
	env.ssao_enabled = not fast
	apply_atmosphere()
	update_shadows()

func update_shadows():
	var compact := fast_shadows or arena.visible
	sun.directional_shadow_max_distance = SHADOW_COMPACT if compact else SHADOW_FAR
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL

func build_town(visuals: bool):
	# Sculpted Pacific Sci-Fi Coastal Arcology Metropolis — 6 Distinct Architectural Styles,
	# Exact Flush Visual-to-Collision Parity (ZERO wall/roof clipping!) & Lively Central Plaza!
	var paint := ["e6eaee","d94a1c","1a98a8","f0c24b","283c54","e87654","52c49c"]
	var arco_styles := [
		{"key": "arco_ivory",    "mh": 1.0500, "podium": "e4e8ec", "trim": "3a5268", "neon": "48f0ff"},
		{"key": "arco_terra",    "mh": 1.0125, "podium": "c9825e", "trim": "4a3428", "neon": "ff8a52"},
		{"key": "arco_obsidian", "mh": 1.0300, "podium": "202c3c", "trim": "5c7288", "neon": "52f6ff"},
		{"key": "arco_emerald",  "mh": 1.0125, "podium": "8cb0a0", "trim": "2f4f48", "neon": "5efcb8"},
		{"key": "arco_gold",     "mh": 1.0500, "podium": "cfc4ae", "trim": "8c6e3a", "neon": "ffd662"},
		{"key": "arco_coral",    "mh": 1.0300, "podium": "dfc4b4", "trim": "2a4460", "neon": "ff9870"},
	]
	for row in range(-2,3):
		for col in range(-2,3):
			var center := CITY+Vector2(col,row)*110.
			for sx in [-1,1]:
				for sz in [-1,1]:
					var p := center+Vector2(sx,sz)*30.
					if p.distance_to(CITY+Vector2(80.,-80.))<20.:
						solid(CITY+Vector2(80.,-80.),Vector2.ONE*13.6,298.)
						continue
					if p.distance_to(CITY)<64. or rng.randf()<.18:
						if visuals:
							if p.distance_to(CITY) < 64.:
								# Clean single-slab coastal sandstone promenade (ZERO stacked Z-fighting boxes!)
								art.stamp("box", point(p, .09), Vector3(33., .18, 33.), "dcd6c4")
								art.stamp("box", point(p, .19), Vector3(25.4, .03, .28), "4eece4", Vector3.ZERO, "", 0.95)
								art.stamp("box", point(p, .19), Vector3(.28, .03, 25.4), "4eece4", Vector3.ZERO, "", 0.95)
								art.stamp_glb("fern", point(p + Vector2(-sx*10., -sz*10.), .18), Vector3(1.15, 0.95, 1.15), Vector3(0., float(col+row), 0.), 320., false)
							else:
								# Pocket Neighborhood Park with Timber Walkways & Tropical Planters!
								art.stamp("box", point(p, .07), Vector3(31., .16, 31.), "38683e")
								art.stamp("box", point(p, .14), Vector3(32.4, .22, 32.4), "c4beb0")
								art.stamp("box", point(p, .19), Vector3(28.0, .06, 2.8), "a6784e")
								art.stamp("box", point(p, .19), Vector3(2.8, .06, 28.0), "a6784e")
								art.stamp_glb("fern", point(p, .22), Vector3(1.3, 1.05, 1.3), Vector3(0., float(col+row), 0.), 340., false)
						for i in 4: tree(p+Vector2.from_angle(i*1.57)*11.,rng.randf_range(8.5,14.),false)
						continue
					var h := rng.randf_range(26.,96.)*(1.82-p.distance_to(CITY)*.0024)
					var w := rng.randf_range(22.,35.)
					var l := rng.randf_range(24.,35.)
					var b := point(p)
					rng.randi() # keep RNG sequence parity
					var style := absi(row*7+col*13+sx*3+sz*5)%6
					var top_y := b.y+h+7.
					solid(p,Vector2(w,l)*.5,top_y)
					if not visuals: continue
					var cfg: Dictionary = arco_styles[style]
					var yaw := float(style % 4)*PI*.5
					var swapped := (style % 2) == 1
					var vis_w := (l if swapped else w) * 0.93
					var vis_l := (w if swapped else l) * 0.93
					var vis_h := (h + 7.04) / float(cfg.mh)
					# Exact flush visual fit strictly inside solid(w*0.5, l*0.5) & exact roof plane top_y (ZERO clipping & ZERO floating awning stick!)
					art.stamp_glb(String(cfg.key), b - Vector3.UP*.10, Vector3(vis_w, vis_h, vis_l), Vector3(0., yaw, 0.), 3200., false)
					var neon := String(cfg.neon)
					# Distinct Architectural Crown / Rooftop Identity seated snugly inside tapered crown (ZERO floating overhang!)
					var roof_c := Vector3(p.x, top_y, p.y)
					if style == 0 or style == 4:
						# Illuminated Rooftop Helipad Ring seated flush on tower crown!
						art.stamp("ring", roof_c + Vector3(0., 0.16, 0.), Vector3(minf(w, l) * 0.44, 0.16, minf(w, l) * 0.44), neon, Vector3.ZERO, "", 2.3)
					elif style == 1 or style == 3:
						# Biophilic Sky-Garden Terrace tucked cleanly inside tower crown!
						art.stamp("box", roof_c + Vector3(0., 0.08, 0.), Vector3(w * 0.50, 0.16, l * 0.50), "3b7644")
						art.stamp_glb("palm_lod", roof_c + Vector3(-w * 0.12, 0.12, -l * 0.12), Vector3.ONE * 6.2, Vector3(0., yaw, 0.), 950., false)
						art.stamp_glb("fern", roof_c + Vector3(w * 0.12, 0.16, l * 0.10), Vector3(1.05, 0.88, 1.05), Vector3(0., yaw + 1.0, 0.), 420., false)
					else:
						# Cyber District Vertical Neon Accent Blade + Rooftop Comm Spire!
						var corner := b + Vector3(-sx * w * 0.44, h * 0.56, -sz * l * 0.44)
						art.stamp("box", corner, Vector3(0.28, h * 0.40, 0.28), neon, Vector3.ZERO, "", 2.2)
						art.stamp("trunk", roof_c + Vector3(0.0, 4.6, 0.0), Vector3(0.38, 9.2, 0.38), String(cfg.trim))
						art.stamp("orb", roof_c + Vector3(0.0, 9.4, 0.0), Vector3(0.48, 0.48, 0.48), neon, Vector3.ZERO, "", 3.2)
					city_rooftops.append({"pos": roof_c, "half": Vector2(w * 0.42, l * 0.42), "h": h, "style": style, "neon": neon})
					# Only place aerial sky-bridges when BOTH adjacent plots are real skyscrapers (NEVER jutting into plaza or spire!)
					if h > 46. and sx == 1 and col < 2:
						var nb_p := CITY + Vector2(col + 1, row) * 110. + Vector2(-30., sz * 30.)
						if nb_p.distance_to(CITY) >= 64. and nb_p.distance_to(CITY + Vector2(80., -80.)) >= 20.:
							var bridge_y := 26. + float((row + col) & 1) * 8.
							art.stamp("box", b + Vector3(25., bridge_y, 0.), Vector3(28., 3.2, 4.8), "243444")
							art.stamp("box", b + Vector3(25., bridge_y + .15, 0.), Vector3(27., 1.4, 5.0), neon, Vector3.ZERO, "", 1.25)
					var lamp := point(center+Vector2(sx*11.5,sz*11.5))
					art.stamp_glb("streetlamp_pro", lamp, Vector3.ONE, Vector3(0., 0. if sx > 0 else PI, 0.), 420., false)
	if not visuals: return
	# Centerpiece Mirror City Illuminated Plaza Fountain seated cleanly in NW Plaza Courtyard (clear of SITES[2] Wind Beacon!)
	var plaza_c := point(CITY + Vector2(-30., -30.))
	art.stamp("tube", plaza_c + Vector3(0., 0.38, 0.), Vector3(8.2, 0.76, 8.2), "cfd7dd")
	art.stamp("tube", plaza_c + Vector3(0., 0.72, 0.), Vector3(7.2, 0.14, 7.2), "26c4d8", Vector3.ZERO, "", 0.95)
	art.stamp("tube", plaza_c + Vector3(0., 1.50, 0.), Vector3(3.8, 1.25, 3.8), "e4eaf0")
	art.stamp("tube", plaza_c + Vector3(0., 2.15, 0.), Vector3(3.2, 0.14, 3.2), "48ecff", Vector3.ZERO, "", 1.45)
	art.stamp("spire", plaza_c + Vector3(0., 4.1, 0.), Vector3(0.95, 4.4, 0.95), "eef4f8")
	art.stamp("ring", plaza_c + Vector3(0., 3.8, 0.), Vector3(2.4, 0.22, 2.4), "5ef8ff", Vector3.ZERO, "", 2.8)
	# Iconic Bespoke High-Poly Mirror Command Mega-Spire — scaled horizontally to 0.62 (radius 13.64m = EXACT match to solid 13.6m!)
	var tower := point(CITY+Vector2(80.,-80.))
	art.stamp_glb("mirror_spire", tower - Vector3.UP*.2, Vector3(0.62, 1.0, 0.62), Vector3(0., PI*.125, 0.), 4800., false)
	if art.glb_meshes.has("orbital_ring"):
		var spire_pivot := art.node(self, tower + Vector3.UP * 206.)
		spire_pivot.rotation = Vector3(0.06, 0.4, 0.0)
		var spire_mi := MeshInstance3D.new()
		spire_mi.mesh = art.glb_meshes["orbital_ring"]
		spire_mi.scale = Vector3.ONE * 0.36
		spire_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		spire_mi.visibility_range_end = 4800.0
		spire_pivot.add_child(spire_mi)
		orbital_rings.append({"node": spire_mi, "speed": -0.22, "base_y": 0.0, "bob": 0.9})
	else:
		art.stamp_glb("orbital_ring", tower + Vector3.UP*206., Vector3.ONE*0.36, Vector3(0.06, 0.4, 0.0), 4800., false)
	for i in 14: build_traffic_car(paint[i%paint.size()], i)

var _traffic_car_src: PackedScene = null
var _traffic_meshes: Array = []

func build_traffic_car(color: String, idx := 0):
	if _traffic_meshes.is_empty():
		_traffic_car_src = preload("res://assets/vehicles/supercar.glb")
		var tmp := _traffic_car_src.instantiate()
		for mi_node in tmp.find_children("*","MeshInstance3D",true,false):
			var mi := mi_node as MeshInstance3D
			if mi and mi.mesh:
				var mdup: Mesh = mi.mesh.duplicate() as Mesh
				# Ground traffic tires, dark forged alloys & smoked cockpit glass (eliminates chalky pale wheels!)
				for s in mdup.get_surface_count():
					var sm := mdup.surface_get_material(s)
					if sm is StandardMaterial3D:
						var dup_m := (sm as StandardMaterial3D).duplicate() as StandardMaterial3D
						var sn := dup_m.resource_name.to_lower()
						if "glass" in sn and "taillight" not in sn:
							dup_m.albedo_color = Color(0.05, 0.10, 0.16)
							dup_m.roughness = 0.08
							dup_m.metallic = 0.32
						elif "taillight" in sn:
							dup_m.emission_enabled = true
							dup_m.emission = Color(1.0, 0.14, 0.06)
							dup_m.emission_energy_multiplier = 2.2
						elif "projector" in sn or "led" in sn:
							dup_m.emission_enabled = true
							dup_m.emission = Color(0.92, 0.96, 1.0)
							dup_m.emission_energy_multiplier = 2.2
						elif "tire" in sn or "rubber" in sn or "chassis" in sn or "under" in sn or "dark" in sn or "black" in sn or dup_m.albedo_color.get_luminance() < 0.22:
							dup_m.albedo_color = Color(0.055, 0.06, 0.07)
							dup_m.roughness = 0.86
							dup_m.metallic = 0.05
						elif "rim" in sn or "alloy" in sn or "chrome" in sn or "silver" in sn or mi.name.begins_with("Wheel"):
							dup_m.albedo_color = Color(0.24, 0.27, 0.31)
							dup_m.metallic = 0.72
							dup_m.roughness = 0.30
						mdup.surface_set_material(s, dup_m)
				_traffic_meshes.append([mi.name, mdup, mi.position])
		tmp.free()
	var n := art.node(self)
	var paint_mat := art.paint(color,0.,"lacquer")
	for entry in _traffic_meshes:
		var part := MeshInstance3D.new()
		part.mesh = entry[1]
		part.position = entry[2]
		if entry[0] == "BodyPaint": part.material_override = paint_mat
		part.visibility_range_end = 650.
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		n.add_child(part)
	var sh := art.blob(n,Vector2(3.72,6.48),true)
	sh.position.y = .04
	sh.visibility_range_end = 420.
	var sign_dir := 1. if idx % 2 == 0 else -1.
	var grid_idx := (idx % 5) - 2
	var lane := float(grid_idx) * 110. + sign_dir * (7.8 if grid_idx == 0 else 4.8)
	var along := fposmod(float(idx) * 116.0, 480.0) - 240.0
	var axis := 0 if idx < 8 else 1
	var p := Vector2(lane, -along * sign_dir) if axis == 0 else Vector2(along * sign_dir, lane)
	n.position = point(CITY + p)
	n.rotation.y = (0. if axis == 0 else -PI * .5) + (0. if sign_dir > 0. else PI)
	var names := ["镜海超跑", "赤霞轿跑", "青澜跑车", "琥珀GT", "午夜巡航车", "珊瑚敞篷车", "翡翠概念车"]
	traffic.append({
		"node": n, "lane": lane, "along": along, "dir": sign_dir, "axis": axis,
		"base_speed": 12.5 + float(idx) * 0.42, "speed": 12.5 + float(idx) * 0.42,
		"paint": color, "label": names[idx % names.size()],
		"stopped_t": 0.0, "hidden_t": 0.0, "bubble": "", "bubble_t": 0.0,
	})

func build_relics(visuals: bool):
	for i in SITES.size():
		var p: Vector2 = SITES[i]
		var base := point(p)
		var boss := i == SITES.size()-1
		var r := 19. if boss else 7.8
		var s := 1.65 if boss else 1.
		for side: float in [-1.,1.]:
			var foot := point(p+Vector2(r*side,-4.))
			solid(Vector2(foot.x,foot.z),Vector2.ONE*s,foot.y+14.*s)
		if not visuals: continue
		# Realistic Brutalist Concrete & Brushed-Steel Pacific Acoustic Research Outpost Gate (ZERO cylinder/box pillars!)
		var gate_pos := point(p + Vector2(0., -4.))
		var gate_sc := 2.38 if boss else 1.02
		art.stamp_glb("research_gate", gate_pos - Vector3.UP * 0.45, Vector3.ONE * gate_sc, Vector3.ZERO, 2400., i == 0)
		# Ground every outpost organically with volcanic coastal rock faces, concrete jersey barriers, mossy boulders & tropical ferns!
		var flank := r + (8.0 if boss else 4.6)
		for side: float in [-1., 1.]:
			var fp := p + Vector2(side * flank, -3.2)
			art.stamp_glb("rock_face", point(fp, -1.4), Vector3(4.8, 5.2, 4.4) * (1.45 if boss else 0.85), Vector3(0.05, side * 0.65 + i * 0.4, 0.), 1500., false)
			var bp := p + Vector2(side * (r * 0.78), 3.6)
			art.stamp_glb("barrier", point(bp, -0.08), Vector3.ONE * 1.15, Vector3(0., side * 0.28, 0.), 550., false)
			art.stamp_glb("rock_moss", point(p + Vector2(side * (r + 3.4), -5.8), -0.35), Vector3.ONE * 2.8, Vector3(0., side * 1.1 + i, 0.), 680., false)
			art.stamp_glb("fern", point(p + Vector2(side * (r + 2.2), 1.4), -0.06), Vector3(0.62, 0.72, 0.62), Vector3(0., i * 1.3 + side, 0.), 320., false)
			art.stamp_glb("tropical_plant", point(p + Vector2(side * (r + 4.4), 0.2), -0.06), Vector3(0.42, 0.48, 0.42), Vector3(0., i * 2.1 - side, 0.), 260., false)
		var relic := art.node(self,base+Vector3.UP*4.7)
		var core_mi := MeshInstance3D.new()
		core_mi.mesh = art.glb_meshes["beacon_core"]
		core_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		relic.add_child(core_mi)
		var beam_mat := ShaderMaterial.new()
		beam_mat.shader = Shader.new()
		beam_mat.shader.code = """shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_add;
uniform vec3 beam_col = vec3(0.32, 0.88, 1.0);
varying float vy;
void vertex() { vy = clamp(VERTEX.y + 0.5, 0.0, 1.0); }
void fragment() {
	float fres = pow(max(0.0, abs(dot(NORMAL, VIEW))), 1.6);
	float pulse = 0.72 + 0.28 * sin(vy * 22.0 - TIME * 4.5);
	ALBEDO = beam_col * 1.35;
	ALPHA = smoothstep(0.0, 0.08, vy) * pow(1.0 - vy, 1.35) * fres * pulse * 0.44;
}"""
		var sky_beam := art.mesh_node(relic,art.shapes.tube,beam_mat,Vector3.UP*44.)
		sky_beam.name = "SkyBeam"
		sky_beam.scale = Vector3(.65,86.,.65)
		sky_beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if boss: relic.scale = Vector3.ONE*1.58
		beacons.append(relic)
	# Sleek Modern Coastal Sci-Fi Research Wind Turbines (replaces goofy Dutch windmills!)
	for p in [Vector2(-108,480),Vector2(-185,425),Vector2(196,380),Vector2(-680,515),Vector2(945,820),Vector2(-345,-920),Vector2(-1240,-610),Vector2(310,1180),Vector2(-1880,1510),Vector2(1860,-1550)]:
		var b := point(p)
		solid(p,Vector2.ONE*3.1,b.y+18.)
		if not visuals: continue
		shade_ground(p,7.5)
		art.stamp_glb("relay_turbine", b - Vector3.UP * 0.25, Vector3.ONE, Vector3.ZERO, 2600., false)
		art.stamp_glb("rock_moss", b + Vector3(-4.2, -0.35, 2.4), Vector3.ONE * 2.5, Vector3(0., .8, 0.), 680., false)
		art.stamp_glb("boulder", b + Vector3(4.0, -0.45, -2.1), Vector3.ONE * 2.2, Vector3(0., 2.4, 0.), 680., false)
		art.stamp_glb("fern", b + Vector3(2.8, -0.05, 3.2), Vector3(0.55, 0.65, 0.55), Vector3(0., p.x, 0.), 320., false)
		# High-Poly Twisted NACA-Airfoil 3-Blade Sculpted Fiberglass Wind-Turbine Rotor!
		var blades := art.node(self, b + Vector3(0., 19.55, 2.75))
		var rotor_mi := MeshInstance3D.new()
		rotor_mi.mesh = art.glb_meshes["turbine_rotor"]
		rotor_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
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
	var length := track.get_baked_length()
	var step := 6.0
	var count := floori(length/step)
	var span_start := -1
	var bridge_runs: Array[Vector2i] = []
	for i in count:
		var p := track.sample_baked(i*step)
		var over_water := not in_city(p) and base_height(p.x,p.y)<SEA+3.2
		if over_water and span_start<0: span_start = i
		elif not over_water and span_start>=0:
			if i-span_start>=4: bridge_runs.append(Vector2i(span_start,i-1))
			span_start = -1
	if span_start>=0 and count-span_start>=4: bridge_runs.append(Vector2i(span_start,count-1))
	for run in bridge_runs:
		var mid := (run.x+run.y)/2
		var tower_p := track.sample_baked(mid*step)
		var tower_next := track.sample_baked(fposmod(mid*step+4.,length))
		var tower_fwd := (tower_next-tower_p).normalized()
		var tower_right := tower_fwd.orthogonal()
		var tower_yaw := atan2(tower_fwd.x,tower_fwd.y)
		var deck_y := height(tower_p)
		var tower_h := 34. if run.y-run.x>=12 else 22.
		# Sculpted High-Poly Cable-Stayed Coastal Bridge Portal Pylon (bridge_pylon.glb!)
		art.stamp_glb("bridge_pylon", Vector3(tower_p.x, deck_y, tower_p.y), Vector3(1.0, tower_h / 34.0, 1.0), Vector3(0., tower_yaw, 0.), 2800., false)
		# Bridge side barriers, deck apron, submerged piers & diagonal steel stay cables
		for i in range(run.x,run.y+1):
			var p := track.sample_baked(i*step)
			var q := track.sample_baked(fposmod((i+1)*step,length))
			var dir := (q-p).normalized().orthogonal()
			var y0 := height(p)
			var y1 := height(q)
			for side: float in [-1.,1.]:
				var a := Vector3((p+dir*7.55*side).x,y0,(p+dir*7.55*side).y)
				var b := Vector3((q+dir*7.55*side).x,y1,(q+dir*7.55*side).y)
				art.beam("box",a+Vector3.UP*.82,b+Vector3.UP*.82,.34,"e2ded4")
				art.beam("box",a-Vector3.UP*.55,b-Vector3.UP*.55,.95,"8f99a3")
				if (i-run.x)%2==0:
					art.stamp("box",a+Vector3.UP*.42,Vector3(.26,1.1,.26),"5f6f7e")
				if (i-run.x)%3==0:
					var pier_top := a-Vector3.UP*.8
					var pier_bot := Vector3(a.x,SEA-10.,a.z)
					art.beam("hex",pier_bot,pier_top,1.35,"69747e")
				if (i-run.x)%4==0:
					var lamp_top := a+Vector3.UP*4.8
					art.beam("tube",a+Vector3.UP*.6,lamp_top,.14,"4d5d6e")
					art.stamp("orb",lamp_top,Vector3(.42,.3,.42),"ffe4a0",Vector3.ZERO,"",2.1)
				# Fanning steel suspension cables back to the pylon crown
				var delta_i := absi(i-mid)
				if delta_i>=2 and delta_i<=11 and delta_i%2==0:
					var anchor := Vector3((tower_p+tower_right*8.2*side).x,deck_y+tower_h-2.5-float(delta_i)*.75,(tower_p+tower_right*8.2*side).y)
					art.beam("tube",a+Vector3.UP*.9,anchor,.12,"d8e1e8")
	# Scenic steel highway guardrails along non-city hillsides (keep START overlook turnout wide & visually clean!)
	for i in range(0,count,2):
		var p := track.sample_baked(i*step)
		if in_city(p) or base_height(p.x,p.y)<SEA+3.2 or p.distance_to(START)<42.: continue
		var q := track.sample_baked(fposmod((i+2)*step,length))
		if in_city(q) or base_height(q.x,q.y)<SEA+3.2 or q.distance_to(START)<42.: continue
		var dir := (q-p).normalized().orthogonal()
		var y0 := height(p)
		var y1 := height(q)
		for side: float in [-1.,1.]:
			var a := Vector3((p+dir*7.75*side).x,y0,(p+dir*7.75*side).y)
			var b := Vector3((q+dir*7.75*side).x,y1,(q+dir*7.75*side).y)
			art.stamp("box",a+Vector3.UP*.38,Vector3(.16,.84,.16),"4a5866")
			art.beam("box",a+Vector3.UP*.64,b+Vector3.UP*.64,.17,"b6c2cc")
			if i % 12 == 0:
				# Warm glowing coastal highway reflector cat-eye stud atop guardrail post!
				art.stamp("box",a+Vector3.UP*.82,Vector3(.08,.10,.14),"ffba48",Vector3.ZERO,"",1.85)

func build_mega_world():
	mega_root = art.node(self)
	mega_root.name = "MegaWorld"
	# 1. Three Monumental Drivable Cross-Sea Suspension Bridges (spanning open turquoise straits to the outer continents!)
	var deck_mat := ShaderMaterial.new()
	deck_mat.shader = Shader.new()
	deck_mat.shader.code = """shader_type spatial;
render_mode cull_disabled;
uniform sampler2D asphalt_diff : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
varying vec2 buv;
void vertex() { buv = UV; }
void fragment() {
	float x_m = buv.x;
	float s_m = buv.y;
	vec3 asp = texture(asphalt_diff, vec2(x_m * 0.24, s_m * 0.24)).rgb * 0.36;
	float dash = abs(fract(s_m / 9.0) - 0.5);
	float center_l = (1.0 - smoothstep(0.12, 0.22, abs(x_m))) * (1.0 - smoothstep(0.22, 0.28, dash));
	float edge_l = 1.0 - smoothstep(0.08, 0.16, abs(abs(x_m) - 6.2));
	float curb = smoothstep(6.65, 6.95, abs(x_m));
	vec3 col = mix(asp, vec3(0.86, 0.64, 0.18), center_l * 0.94);
	col = mix(col, vec3(0.88, 0.92, 0.96), edge_l * 0.88);
	col = mix(col, vec3(0.46, 0.50, 0.54), curb);
	ALBEDO = col;
	ROUGHNESS = mix(0.72, 0.52, curb);
}"""
	deck_mat.set_shader_parameter("asphalt_diff", preload("res://assets/terrain/asphalt_diff.jpg"))
	var girder_mat := art.paint("3a4a58", 0., "metal")
	for br in CROSS_BRIDGES:
		var a: Vector2 = br.a
		var b: Vector2 = br.b
		var span_v := b - a
		var length := span_v.length()
		var dir := span_v / length
		var right := Vector2(-dir.y, dir.x)
		var yaw := atan2(dir.x, dir.y)
		var ya := height(a) + 0.14
		var yb := height(b) + 0.14
		var arch: float = br.arch
		var hw: float = br.hw
		var segs := maxi(36, roundi(length / 10.0))
		var verts := PackedVector3Array()
		var norms := PackedVector3Array()
		var uvs := PackedVector2Array()
		var idx := PackedInt32Array()
		var g_verts := PackedVector3Array()
		var g_norms := PackedVector3Array()
		var g_idx := PackedInt32Array()
		for i in segs + 1:
			var t := float(i) / float(segs)
			var p := a.lerp(b, t)
			var y := lerpf(ya, yb, t) + sin(t * PI) * arch
			var lp := p - right * hw
			var rp := p + right * hw
			verts.append(Vector3(lp.x, y, lp.y))
			verts.append(Vector3(rp.x, y, rp.y))
			norms.append(Vector3.UP)
			norms.append(Vector3.UP)
			uvs.append(Vector2(-hw, t * length))
			uvs.append(Vector2(hw, t * length))
			# Steel box-girder underside apron
			g_verts.append(Vector3(lp.x, y - 1.85, lp.y))
			g_verts.append(Vector3(rp.x, y - 1.85, rp.y))
			g_verts.append(Vector3(lp.x, y, lp.y))
			g_verts.append(Vector3(rp.x, y, rp.y))
			for _k in 4: g_norms.append(Vector3.DOWN)
			if i > 0:
				var k := i * 2
				idx.append_array([k - 2, k, k - 1, k - 1, k, k + 1])
				var gk := i * 4
				var gp := gk - 4
				# Bottom + two outer steel side fascias
				g_idx.append_array([gp, gk, gp + 1, gp + 1, gk, gk + 1])
				g_idx.append_array([gp, gp + 2, gk, gk, gp + 2, gk + 2])
				g_idx.append_array([gp + 1, gk + 1, gp + 3, gp + 3, gk + 1, gk + 3])
		var d_mi := art.mesh_node(mega_root, art.array_mesh(verts, idx, norms, uvs), deck_mat)
		d_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var g_mi := art.mesh_node(mega_root, art.array_mesh(g_verts, g_idx, g_norms), girder_mat)
		g_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		# Monumental Cable-Stayed Pylons at 1/3 & 2/3 spans (or 3 pylons for >800m skyway!)
		var pylon_ts := [0.28, 0.50, 0.72] if length > 780. else [0.34, 0.66]
		for pt: float in pylon_ts:
			var pp := a.lerp(b, pt)
			var py := lerpf(ya, yb, pt) + sin(pt * PI) * arch
			var tower_h := 44.0
			art.stamp_glb("bridge_pylon", Vector3(pp.x, py, pp.y), Vector3(1.12, tower_h / 34.0, 1.12), Vector3(0., yaw, 0.), 2600., false)
			# Fanning steel suspension cables radiating cleanly down to the bridge deck!
			for side: float in [-1., 1.]:
				for ci in range(-5, 6):
					if ci == 0: continue
					var ct := clampf(pt + float(ci) * (24.0 / length), 0.04, 0.96)
					var cp := a.lerp(b, ct) + right * (hw * 0.96 * side)
					var cy := lerpf(ya, yb, ct) + sin(ct * PI) * arch + 0.9
					var anchor := Vector3((pp + right * (8.8 * side)).x, py + tower_h - 3.0 - absf(float(ci)) * 2.2, (pp + right * (8.8 * side)).y)
					art.beam("tube", Vector3(cp.x, cy, cp.y), anchor, 0.14, "dfe8f0")
		# Bridge side guardrails, submerged piers & warm golden suspension bridge streetlamps
		var post_count := maxi(16, roundi(length / 24.0))
		for i in post_count:
			var t0 := float(i) / float(post_count)
			var t1 := float(i + 1) / float(post_count)
			var p0 := a.lerp(b, t0)
			var p1 := a.lerp(b, t1)
			var y0 := lerpf(ya, yb, t0) + sin(t0 * PI) * arch
			var y1 := lerpf(ya, yb, t1) + sin(t1 * PI) * arch
			for side: float in [-1., 1.]:
				var s0 := Vector3((p0 + right * (hw + 0.12) * side).x, y0, (p0 + right * (hw + 0.12) * side).y)
				var s1 := Vector3((p1 + right * (hw + 0.12) * side).x, y1, (p1 + right * (hw + 0.12) * side).y)
				art.beam("box", s0 + Vector3.UP * 0.92, s1 + Vector3.UP * 0.92, 0.36, "dce2e8")
				if i % 2 == 1 and t0 > 0.06 and t0 < 0.94:
					art.beam("hex", Vector3(s0.x, SEA - 12.0, s0.z), s0 - Vector3.UP * 2.1, 1.85, "63707c")
					var ltop := s0 + Vector3.UP * 5.6
					art.beam("tube", s0 + Vector3.UP * 0.7, ltop, 0.16, "4a5b6c")
					art.stamp("orb", ltop, Vector3(0.48, 0.34, 0.48), "ffe6a6", Vector3.ZERO, "", 2.4)

	# 2. Five Explorable Floating Sky Islands (high in the clouds at Y=176m..234m with Sky Updrafts, Waterfalls & Sky Relics!)
	var sky_top_mat := StandardMaterial3D.new()
	sky_top_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	sky_top_mat.roughness = 0.86
	if map_id == MapId.DESERT:
		sky_top_mat.albedo_texture = preload("res://assets/terrain/sand_diff.jpg")
		sky_top_mat.albedo_color = Color("d8aa6a")
	elif map_id == MapId.FROST:
		sky_top_mat.albedo_texture = preload("res://assets/terrain/snow_diff.jpg")
		sky_top_mat.albedo_color = Color("e8f4fc")
	else:
		sky_top_mat.albedo_texture = preload("res://assets/terrain/grass_diff.jpg")
		sky_top_mat.albedo_color = Color("469842")
	var sky_rock_sh := Shader.new()
	sky_rock_sh.code = """shader_type spatial;
uniform sampler2D cliff_diff : source_color, filter_linear_mipmap, repeat_enable;
uniform int map_id = 0;
varying vec3 lpos;
varying vec3 lnorm;
void vertex() {
	lpos = VERTEX;
	lnorm = NORMAL;
}
void fragment() {
	vec3 wn = normalize(lnorm);
	vec2 uv_cyl = vec2(atan(lpos.z, lpos.x) * 0.65, lpos.y * 0.045);
	vec3 raw = texture(cliff_diff, uv_cyl).rgb;
	float lum = dot(raw, vec3(0.299, 0.587, 0.114));
	float strata = 0.72 + 0.28 * sin(lpos.y * 0.48 + sin(atan(lpos.z, lpos.x) * 4.0) * 1.4);
	vec3 rock = mix(vec3(0.08, 0.10, 0.12), vec3(0.28, 0.31, 0.34), clamp(lum * 1.85, 0.0, 1.0)) * strata;
	if (map_id == 1) {
		rock = mix(vec3(0.36, 0.14, 0.07), vec3(0.62, 0.34, 0.16), clamp(lum * 1.65, 0.0, 1.0)) * strata;
	} else if (map_id == 2) {
		rock = mix(vec3(0.10, 0.16, 0.24), vec3(0.42, 0.58, 0.72), clamp(lum * 1.75, 0.0, 1.0)) * strata;
	} else {
		float rim_moss = smoothstep(-9.0, -1.2, lpos.y) * smoothstep(0.15, 0.75, 0.5 + 0.5 * sin(atan(lpos.z, lpos.x) * 7.0 + lpos.y * 0.25));
		rock = mix(rock, vec3(0.06, 0.18, 0.05), rim_moss * 0.78);
	}
	float core_glow = smoothstep(-28.0, -56.0, lpos.y) * pow(0.5 + 0.5 * sin(atan(lpos.z, lpos.x) * 6.0 - lpos.y * 0.18 + TIME * 1.5), 3.0);
	vec3 aether = map_id == 1 ? vec3(1.0, 0.72, 0.24) : vec3(0.28, 0.94, 1.0);
	ALBEDO = rock;
	EMISSION = aether * core_glow * 1.35;
	ROUGHNESS = 0.84;
}"""
	var sky_rock_mat := ShaderMaterial.new()
	sky_rock_mat.shader = sky_rock_sh
	sky_rock_mat.set_shader_parameter("cliff_diff", preload("res://assets/terrain/cliff_diff.jpg"))
	sky_rock_mat.set_shader_parameter("map_id", map_id)
	var updraft_mat := ShaderMaterial.new()
	updraft_mat.shader = Shader.new()
	updraft_mat.shader.code = """shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_add;
varying float vy;
void vertex() { vy = clamp(VERTEX.y + 0.5, 0.0, 1.0); }
void fragment() {
	float fres = pow(max(0.0, abs(dot(NORMAL, VIEW))), 1.4);
	float helix = pow(0.5 + 0.5 * sin(vy * 28.0 - TIME * 5.2 + atan(NORMAL.x, NORMAL.z) * 3.0), 2.0);
	float edge = smoothstep(0.0, 0.08, vy) * smoothstep(1.0, 0.85, vy);
	ALBEDO = mix(vec3(0.20, 0.82, 1.0), vec3(0.75, 1.0, 0.98), helix);
	ALPHA = edge * fres * (0.22 + 0.52 * helix) * 0.42;
}"""
	var falls_mat := ShaderMaterial.new()
	falls_mat.shader = preload("res://shaders/falls.gdshader")
	var crystal_mesh: Mesh = art.load_glb_mesh("wind_crystal", preload("res://assets/props/wind_crystal.glb"), false)
	sky_relics.clear()
	for idx_s in SKY_ISLANDS.size():
		var sk: Dictionary = SKY_ISLANDS[idx_s]
		var sp: Vector2 = sk.pos
		var sy: float = sk.y
		var sr: float = sk.r
		var snode := art.node(mega_root, Vector3(sp.x, sy, sp.y))
		# Sculpted Floating Island Plateau Disk + Craggy Stratified Rock Spire + Orbiting Monoliths & Hanging Vines!
		var top_mi := art.mesh_node(snode, _make_sky_disc(sr, 28), sky_top_mat)
		top_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var bot_mi := art.mesh_node(snode, _make_sky_cone(sr, sr * 1.24, 28), sky_rock_mat)
		bot_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		# Glowing anti-gravity underside crystal core + orbiting levitation energy halo!
		var core_hex := "ffbe48" if map_id == MapId.DESERT else "4ef2ff"
		art.stamp("gem", Vector3(sp.x, sy - sr * 1.18, sp.y), Vector3(6.2, 16.5, 6.2), core_hex, Vector3.ZERO, "", 3.6)
		art.stamp("ring", Vector3(sp.x, sy - sr * 0.88, sp.y), Vector3(sr * 0.72, 1.2, sr * 0.72), core_hex, Vector3(0.12, float(idx_s), -0.08), "", 2.4)
		# Orbiting floating satellite boulder ring + dramatic cliff-edge moss crags & hanging sky vines!
		for fi in 7:
			var fa := float(fi) * TAU / 7.0 + float(idx_s) * 0.7
			var fr := sr * (1.28 + 0.16 * sin(float(fi) * 2.3))
			var fy := sy - sr * (0.28 + 0.32 * float(fi % 3) * 0.5)
			art.stamp_glb("boulder" if fi % 2 == 0 else "rock_moss", Vector3(sp.x + cos(fa) * fr, fy, sp.y + sin(fa) * fr), Vector3.ONE * (3.2 + float(fi % 3) * 1.4), Vector3(0.28 * sin(fa), fa, 0.22 * cos(fa)), 1550., false)
			if map_id == MapId.PACIFIC and fi % 2 == 0:
				var vx := sp.x + cos(fa + 0.3) * (sr * 0.96)
				var vz := sp.y + sin(fa + 0.3) * (sr * 0.96)
				var vlen := 14.0 + float(fi % 3) * 7.5
				art.stamp("tube", Vector3(vx, sy - vlen * 0.5 - 0.5, vz), Vector3(0.55, vlen, 0.55), "2f7d42", Vector3(0.06 * sin(fa), 0., 0.06 * cos(fa)))
		# Ancient floating sanctuary gate, lush trees & moss boulders on the sky deck!
		var sky_yaw := float(idx_s) * 1.25
		art.stamp_glb("research_gate", Vector3(sp.x, sy - 0.35, sp.y - sr * 0.42), Vector3.ONE * 0.92, Vector3(0., sky_yaw, 0.), 1450., false)
		var tree_key := "palm_lod" if map_id == MapId.DESERT else ("snow_pine" if map_id == MapId.FROST else ("blossom" if idx_s == 0 else "tree_lod"))
		for ti in 6:
			var ta := float(ti) * TAU / 6.0 + float(idx_s) * 0.4
			var tr := sr * (0.58 if ti % 2 == 0 else 0.74)
			var tp := Vector3(sp.x + cos(ta) * tr, sy - 0.25, sp.y + sin(ta) * tr)
			art.stamp_glb(tree_key, tp, Vector3.ONE * (11.5 + float(ti % 3) * 2.2), Vector3(0., ta, 0.), 1650., false)
			if ti % 2 == 0:
				art.stamp_glb("rock_moss", tp + Vector3(cos(ta + 0.5) * 4.2, -0.1, sin(ta + 0.5) * 4.2), Vector3.ONE * 2.4, Vector3(0., ta, 0.), 750., false)
		# Shimmering Sky Waterfall spilling off the rim into the clouds below!
		var wf_dir := Vector2.from_angle(sky_yaw + 0.8)
		var wf_p := sp + wf_dir * (sr * 0.92)
		var wf_mi := art.mesh_node(mega_root, art.make_waterfall_mesh(11.0, 96.0, 14.0), falls_mat, Vector3(wf_p.x, sy - 0.2, wf_p.y))
		wf_mi.rotation.y = atan2(wf_dir.x, wf_dir.y)
		wf_mi.visibility_range_end = 1550.
		wf_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		# Towering Translucent Cyan Sky-Updraft Column lifting gliders from ground straight onto the Sky Island!
		var up: Vector2 = sk.updraft
		var up_bot := maxf(SEA, height(up))
		var up_h := (sy + 26.0) - up_bot
		var beam := art.mesh_node(mega_root, art.shapes.tube, updraft_mat, Vector3(up.x, up_bot + up_h * 0.5, up.y))
		beam.scale = Vector3(11.5, up_h, 11.5)
		beam.visibility_range_end = 1350.
		beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		# Ancient Sky Shrine Altar Pedestal + 4 Glowing Runestones + Collectible Floating Sky Relic (+120 Credits!)
		art.stamp("hex", Vector3(sp.x, sy + 0.22, sp.y), Vector3(7.6, 0.44, 7.6), "cfd6dc")
		art.stamp("ring", Vector3(sp.x, sy + 0.48, sp.y), Vector3(6.8, 0.18, 6.8), core_hex, Vector3.ZERO, "", 2.8)
		for ri in 4:
			var ra := float(ri) * PI * 0.5 + sky_yaw
			art.stamp("gem", Vector3(sp.x + cos(ra) * 4.4, sy + 1.35, sp.y + sin(ra) * 4.4), Vector3(0.55, 2.2, 0.55), core_hex, Vector3.ZERO, "", 3.2)
		var relic := art.node(mega_root, Vector3(sp.x, sy + 2.6, sp.y))
		var rmi := MeshInstance3D.new()
		rmi.mesh = crystal_mesh
		rmi.scale = Vector3.ONE * 2.2
		rmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		relic.add_child(rmi)
		sky_relics.append({"node": relic, "pos": Vector3(sp.x, sy + 2.6, sp.y), "name": sk.name, "collected": false})

	# 3. Populate the 5 Massive Outer Continents with Signature Architecture & Batched Biome Forests!
	var out_rng := RandomNumberGenerator.new()
	out_rng.seed = 99417
	for isle in OUTER_ISLES:
		var ip: Vector2 = isle.pos
		var ir: float = isle.r
		var biome: int = isle.biome
		# Signature outer continent landmarks!
		if biome == 0:
			# Emerald Atoll: Tropical waterfront cafés, harbor pier & palm resort!
			var cp := ip + Vector2(-210., -40.)
			if height(cp) > SEA + 2.:
				art.stamp_glb("coastal_cafe", point(cp, -0.1), Vector3.ONE * 1.15, Vector3(0., 0.8, 0.), 780., false)
			var pp := ip + Vector2(-360., 25.)
			art.stamp_glb("harbor_pier", Vector3(pp.x, SEA + 0.35, pp.y), Vector3.ONE * 1.2, Vector3(0., -1.4, 0.), 950., false)
		elif biome == 1:
			# Mirror Aero-Port Isle: Futuristic Skyline Terminal & Illuminated 550m Runway!
			for ti in 4:
				var tp := ip + Vector2(-180. + float(ti) * 115., -190.)
				var ak: String = ["arcology_a", "arcology_b", "arcology_c"][ti % 3]
				art.stamp_glb(ak, point(tp, -0.2), Vector3(28., 58. + float(ti % 2) * 28., 28.), Vector3(0., float(ti) * PI * 0.5, 0.), 4200., false)
			art.stamp_glb("orbital_ring", point(ip, 155.), Vector3.ONE * 0.85, Vector3(0.22, 0.65, -0.06), 5400., false)
			# Glowing runway edge beacons along the flat central airstrip
			for ri in 14:
				var rx := ip.x - 240. + float(ri) * 38.
				for side: float in [-1., 1.]:
					var rp := Vector2(rx, ip.y + side * 24.)
					var rh := height(rp)
					if rh > SEA + 4.:
						art.stamp("orb", Vector3(rp.x, rh + 0.65, rp.y), Vector3(0.65, 0.65, 0.65), "56f6ff" if ri % 2 == 0 else "ffd86b", Vector3.ZERO, "", 3.0)
		elif biome == 2:
			# Glacial Volcano Snow-Peak Isle: Towering crystalline ice crags & alpine outpost!
			for ci in 10:
				var a := float(ci) * TAU / 10.
				var cp := ip + Vector2(cos(a), sin(a)) * out_rng.randf_range(120., 360.)
				if height(cp) > SEA + 18.:
					art.stamp_glb("snow_crag", point(cp, -2.5), Vector3.ONE * out_rng.randf_range(12., 24.), Vector3(0., a, 0.), 3600., false)
		elif biome == 3:
			# Crimson Dragon Canyon Isle: Monumental sandstone arches & ancient fort ruins!
			for ai in 7:
				var a := float(ai) * TAU / 7.
				var ap := ip + Vector2(cos(a), sin(a)) * out_rng.randf_range(110., 340.)
				if height(ap) > SEA + 12.:
					art.stamp_glb("mesa_arch" if ai % 2 == 0 else "fort_ruin", point(ap, -1.8), Vector3.ONE * (14.0 if ai % 2 == 0 else 1.8), Vector3(0., a, 0.), 3600., false)
		elif biome == 4:
			# Sakura Lighthouse Peninsula: Dreamy pink blossom bluff + coastal beacon!
			art.stamp_glb("relay_turbine", point(ip + Vector2(0., -60.), -0.2), Vector3.ONE * 1.45, Vector3.ZERO, 3800., false)
			art.stamp_glb("coastal_cafe", point(ip + Vector2(-95., 110.), -0.1), Vector3.ONE * 1.05, Vector3(0., 2.2, 0.), 780., false)
		# Rich batched foliage & coastal rock outcrops carpeting every outer continent (distance-culled cleanly at 1550m for 55+ FPS!)
		for k in 260:
			var ang := out_rng.randf() * TAU
			var rad := sqrt(out_rng.randf()) * (ir * 0.88)
			var tp := ip + Vector2(cos(ang), sin(ang)) * rad
			var th_y := height(tp)
			if th_y < SEA + 2.2 or slope(tp).y < 0.64: continue
			if biome == 1 and absf(tp.x - ip.x) < 270. and absf(tp.y - ip.y) < 42.: continue
			var sc := out_rng.randf_range(12.5, 24.0)
			var key := "tree_lod"
			if map_id == MapId.DESERT:
				key = "palm_lod" if th_y < SEA + 14. else "dry_tree"
			elif map_id == MapId.FROST:
				key = "snow_pine"
			else:
				if biome == 0: key = "palm_lod" if (th_y < SEA + 20. or k % 3 == 0) else "tree_lod"
				elif biome == 1: key = "tree_c_lod" if k % 2 == 0 else "palm_lod"
				elif biome == 2: key = "snow_pine"
				elif biome == 3: key = "dry_tree"
				elif biome == 4: key = "blossom" if k < 42 else "tree_lod"
			var sc_mul := 0.68 if key == "dry_tree" else 1.15
			art.stamp_glb(key, Vector3(tp.x, th_y - 0.55, tp.y), Vector3.ONE * (sc * sc_mul), Vector3(0., out_rng.randf() * TAU, 0.), 1550., false)
		for ci in 8:
			var ca := float(ci) * TAU / 8. + 0.2
			var cp := ip + Vector2(cos(ca), sin(ca)) * (ir * 0.72)
			var ch_y := height(cp)
			if ch_y > SEA + 8. and slope(cp).y < 0.88:
				art.stamp_glb("rock_face", Vector3(cp.x, ch_y - 6.0, cp.y), Vector3(14., 15., 14.), Vector3(0., ca, 0.), 1650., false)

func _make_sky_disc(r: float, segs: int) -> ArrayMesh:
	var verts := PackedVector3Array([Vector3.ZERO])
	var norms := PackedVector3Array([Vector3.UP])
	var uvs := PackedVector2Array([Vector2(0.5, 0.5)])
	var idx := PackedInt32Array()
	for i in segs:
		var a := TAU * float(i) / float(segs)
		verts.append(Vector3(cos(a) * r, 0.0, sin(a) * r))
		norms.append(Vector3.UP)
		uvs.append(Vector2(0.5 + cos(a) * r * 0.14, 0.5 + sin(a) * r * 0.14))
		idx.append_array([0, 1 + i, 1 + (i + 1) % segs])
	return art.array_mesh(verts, idx, norms, uvs)

func _make_sky_cone(r: float, depth: float, segs: int) -> ArrayMesh:
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var idx := PackedInt32Array()
	# 7 sculpted terraced rock strata rings with organic overhanging crags & jagged mountain-root spire!
	var rings := [
		[r * 1.01, 0.0],
		[r * 0.96, -depth * 0.11],
		[r * 0.88, -depth * 0.24],
		[r * 0.74, -depth * 0.42],
		[r * 0.52, -depth * 0.62],
		[r * 0.32, -depth * 0.78],
		[r * 0.15, -depth * 0.91],
	]
	for ri in rings.size():
		var rr: float = rings[ri][0]
		var ry: float = rings[ri][1]
		for i in segs:
			var a := TAU * float(i) / float(segs)
			var shelf := 1.0 + 0.18 * sin(a * 5.0 + float(ri) * 1.35) + 0.12 * cos(a * 9.0 - float(ri) * 0.9) + 0.06 * sin(a * 13.0)
			var cr := rr * (1.0 if ri == 0 else shelf)
			var cy := ry + (0.0 if ri == 0 else (2.4 * sin(a * 4.0 + float(ri) * 2.1)))
			verts.append(Vector3(cos(a) * cr, cy, sin(a) * cr))
			norms.append(Vector3(cos(a), -0.38 - float(ri) * 0.06, sin(a)).normalized())
			if ri > 0:
				var p0 := (ri - 1) * segs + i
				var p1 := (ri - 1) * segs + (i + 1) % segs
				var c0 := ri * segs + i
				var c1 := ri * segs + (i + 1) % segs
				idx.append_array([p0, p1, c0, p1, c1, c0])
	var tip := verts.size()
	verts.append(Vector3(0.0, -depth, 0.0))
	norms.append(Vector3.DOWN)
	var last_r := (rings.size() - 1) * segs
	for i in segs:
		idx.append_array([last_r + i, last_r + (i + 1) % segs, tip])
	return art.array_mesh(verts, idx, norms)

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
			var rock_key := "boulder" if r>2.4 else ("rock_moss" if h<135. else "rock_crag")
			art.stamp_glb(rock_key,point(p,-rise*.18),Vector3(r*1.35,rise*1.45,r*1.35),Vector3(0.,ry,0.),420.,r>2.8)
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
		tree_spots.append({"pos": point(START + Vector2(-16.2, -7.8), 7.2), "base": point(START + Vector2(-16.2, -7.8)), "kind": 4})
	elif map_id == MapId.FROST:
		art.stamp_glb("snow_crag", point(START + Vector2(-34.0, -42.0), -1.6), Vector3(1.55, 1.75, 1.55), Vector3(0.0, 0.72, 0.0), 2200., true)
		art.stamp_glb("snow_pine", point(START + Vector2(-16.2, -7.8), -0.45), Vector3(11.8, 12.8, 11.8), Vector3(0.02, 1.32, -0.03), 2000., true)
		tree_spots.append({"pos": point(START + Vector2(-16.2, -7.8), 7.2), "base": point(START + Vector2(-16.2, -7.8)), "kind": 3})
	else:
		art.stamp_glb("rock_face", point(START + Vector2(-18.5, -9.2), -1.6), Vector3(7.5, 8.2, 6.8), Vector3(0.05, 0.72, -0.06), 1400., true)
		art.stamp_glb("tree_hero", point(START + Vector2(-16.2, -7.8), -0.45), Vector3(11.6, 11.4, 11.6), Vector3(0.04, 1.32, -0.08), 1800., true)
		tree_spots.append({"pos": point(START + Vector2(-16.2, -7.8), 6.8), "base": point(START + Vector2(-16.2, -7.8)), "kind": 2})
	# Right foreground iconic leaning Pacific Coconut Palms (or Frost snow-pines) cleanly OFF the highway!
	var fg_key := "snow_pine" if map_id == MapId.FROST else "palm"
	for palm_cfg in [
		[START + Vector2(7.1, -8.8), 14.2, 2.85],   # Left of highway, arching gracefully above Ferrari 458 in title.png!
		[START + Vector2(28.5, -34.0), 17.5, 2.45], # Right bank of highway, rich midground coastal framing!
		[START + Vector2(-18.5, -19.5), 14.8, 0.55],# Left valley bluff palm
	]:
		var pp: Vector2 = palm_cfg[0]
		if road_distance(pp) >= 8.6:
			art.stamp_glb(fg_key, point(pp, -0.58), Vector3.ONE * float(palm_cfg[1]), Vector3(0.03, float(palm_cfg[2]), 0.04), 2200., true)
	for c_off in [Vector3(-6.4,-3.8,2.6),Vector3(-10.8,-6.2,3.4),Vector3(-15.5,-9.8,4.0),Vector3(12.8,-11.5,2.6),Vector3(-22.,-18.,4.2),Vector3(24.,-22.,3.8)]:
		var cp := START+Vector2(c_off.x,c_off.y)
		if road_distance(cp)<9.2: continue
		art.stamp_glb("rock_moss" if c_off.x<0. else "boulder",point(cp,-0.32),Vector3.ONE*c_off.z,Vector3(0.,over_rng.randf()*TAU,0.),520.)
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
			art.stamp_glb("fern", point(sp, -0.06), Vector3.ONE * over_rng.randf_range(0.45, 0.85), Vector3(0., over_rng.randf()*TAU, 0.), 240., false)
		elif kind == 1:
			art.stamp_glb("tropical_plant", point(sp, -0.06), Vector3.ONE * over_rng.randf_range(0.32, 0.58), Vector3(0., over_rng.randf()*TAU, 0.), 220., false)
		else:
			art.stamp_glb("shrub_a" if kind==2 else "shrub_b", point(sp, -0.08), Vector3.ONE * over_rng.randf_range(1.0, 1.9), Vector3(0., over_rng.randf()*TAU, 0.), 220., false)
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
			if map_id == MapId.DESERT:
				if ch < SEA + 18.0:
					art.stamp_glb("palm_lod", Vector3(cp.x, ch - 0.45, cp.y), Vector3.ONE * th * 1.04, Vector3(0., lush_rng.randf()*TAU, 0.), 2600., false)
				elif c == 0:
					art.stamp_glb("dry_tree", Vector3(cp.x, ch - 0.35, cp.y), Vector3.ONE * th * 0.68, Vector3(0., lush_rng.randf()*TAU, 0.), 1950., false)
			elif map_id == MapId.FROST:
				art.stamp_glb("snow_pine", Vector3(cp.x, ch - 0.35, cp.y), Vector3(th*1.12, th*1.18, th*1.12), Vector3(0., lush_rng.randf()*TAU, 0.), 2600., false)
			elif cp.distance_to(Vector2(1140., 980.)) < 540.:
				if c == 0:
					art.stamp_glb("dry_tree", Vector3(cp.x, ch - 0.35, cp.y), Vector3.ONE * th * 0.68, Vector3(0., lush_rng.randf()*TAU, 0.), 1950., false)
			elif cp.distance_to(Vector2(-820., 340.)) < 480.:
				art.stamp_glb("maple_lod", Vector3(cp.x, ch - 0.42, cp.y), Vector3(th*1.22, th*1.12, th*1.22), Vector3(0., lush_rng.randf()*TAU, 0.), 2600., false)
			elif ch > 142.:
				art.stamp_glb("snow_pine", Vector3(cp.x, ch - 0.35, cp.y), Vector3(th*1.10, th*1.16, th*1.10), Vector3(0., lush_rng.randf()*TAU, 0.), 2600., false)
			elif ch < SEA + 18.0 and (c == 0 or lush_rng.randf() < 0.62):
				art.stamp_glb("palm_lod", Vector3(cp.x, ch - 0.45, cp.y), Vector3.ONE * th * 1.06, Vector3(0., lush_rng.randf()*TAU, 0.), 2600., false)
			else:
				var species: String = ["tree_lod", "tree_b_lod", "tree_c_lod"][(i + c) % 3]
				var slope_bury := (1.0 - slope(cp).y) * th * 0.42 + 0.55
				art.stamp_glb(species, Vector3(cp.x, ch - slope_bury, cp.y), Vector3(th*1.28, th*1.20, th*1.28), Vector3(0., lush_rng.randf()*TAU, 0.), 2750., false)

func tree(p: Vector2, h: float, pine: bool):
	var b := point(p)
	shade_ground(p,h*.65)
	rng.randf() # keep deterministic RNG draw parity
	if p.distance_to(SITES[1])<540.: rng.randf()
	var size := h*.092
	solid(p,Vector2.ONE*size*.33,b.y+h*.71)
	var yaw := fposmod(p.x*.37+p.y*.53,TAU)
	var near_overlook := p.distance_to(START)<105.
	var in_mesa := p.distance_to(Vector2(1140., 980.)) < 540.
	var in_maple := p.distance_to(Vector2(-820., 340.)) < 480.
	var coastal_palm := not pine and not in_mesa and not in_maple and b.y < SEA + 14.5
	var t_kind := 3 if (map_id == MapId.FROST or (pine and b.y > 145.)) else (4 if (map_id == MapId.DESERT or in_mesa) else (1 if in_maple else 0))
	if art.batch_enabled and tree_spots.size() < 2600:
		tree_spots.append({"pos": b + Vector3.UP * clampf(h * 0.62, 3.5, 11.5), "base": b, "kind": t_kind})
	if map_id == MapId.DESERT:
		if b.y < SEA + 16.5:
			art.stamp_glb("palm" if near_overlook else "palm_lod", b - Vector3.UP * 0.38, Vector3.ONE * h * 1.24, Vector3(0., yaw, 0.), 2450., near_overlook)
		else:
			art.stamp_glb("dry_tree", b - Vector3.UP * 0.25, Vector3.ONE * h * 0.78, Vector3(0., yaw, 0.), 2200., false)
	elif map_id == MapId.FROST:
		art.stamp_glb("snow_pine", b - Vector3.UP * 0.30, Vector3(h*1.14, h*1.20, h*1.14), Vector3(0., yaw, 0.), 2850., near_overlook)
	elif in_mesa:
		# Barren Red-Rock Highlands: wind-sculpted gnarled desert junipers!
		art.stamp_glb("dry_tree", b - Vector3.UP * 0.25, Vector3.ONE * h * 0.78, Vector3(0., yaw, 0.), 2200., false)
	elif in_maple:
		# Autumn Crimson Maple Valley: fiery vermilion & golden Japanese maples!
		var near_site1 := p.distance_to(SITES[1]) < 180.
		art.stamp_glb("maple" if near_site1 else "maple_lod", b - Vector3.UP * 0.30, Vector3(h*1.18, h*1.08, h*1.18), Vector3(0., yaw, 0.), 2600., near_site1)
	elif coastal_palm:
		# High-Poly leaning Pacific Coconut Palm (Hero 4.8K tris near overlook/foreground, 1.15K LOD1 across 5km archipelago!)
		art.stamp_glb("palm" if near_overlook else "palm_lod", b - Vector3.UP * 0.38, Vector3.ONE * h * 1.28, Vector3(0., yaw, 0.), 2450., near_overlook)
		if near_overlook or (int(absf(p.x + p.y)) % 3 == 0):
			art.stamp_glb("fern", b + Vector3(cos(yaw)*1.4, -0.06, sin(yaw)*1.4), Vector3.ONE * clampf(h*0.055, 0.38, 0.72), Vector3(0., yaw+0.8, 0.), 260., false)
	elif not pine:
		# Mix THREE distinct Poly Haven photogrammetry tropical coastal tree species (Hero near overlook, LOD1 across 5km!)
		var sp_idx := int(absf(p.x * 3. + p.y * 7.)) % 3
		var tkey: String = ("tree_hero" if near_overlook else "tree_lod") if sp_idx == 0 else (("tree_b" if near_overlook else "tree_b_lod") if sp_idx == 1 else ("tree_c" if near_overlook else "tree_c_lod"))
		var sbury := (1.0 - slope(p).y) * h * 0.38 + 0.42
		art.stamp_glb(tkey, b - Vector3.UP * sbury, Vector3(h*1.16, h*1.18, h*1.16), Vector3(0., yaw, 0.), 2750., near_overlook)
		if near_overlook or (int(absf(p.x+p.y))%3==0):
			var ukey := "fern" if int(absf(p.x))%3==0 else ("tropical_plant" if int(absf(p.y))%3==1 else "shrub_a")
			var usc := clampf(h*0.052, 0.36, 0.68) if ukey in ["fern","tropical_plant"] else clampf(h*0.17, 1.0, 2.2)
			art.stamp_glb(ukey, b + Vector3(cos(yaw)*h*0.22, -0.07, sin(yaw)*h*0.22), Vector3.ONE * usc, Vector3(0., yaw+1.2, 0.), 250., false)
	else:
		# High-Poly Alpine Conifers: heavily snow-blanketed spruces above 145m, green pines below!
		var pkey := "snow_pine" if b.y > 145. else "pine"
		art.stamp_glb(pkey, b - Vector3.UP * 0.30, Vector3(h*1.12, h*1.18, h*1.12), Vector3(0., yaw, 0.), 2850., false)
	# Keep identical RNG sequence for deterministic simulation/visual parity (only broadleaf/palm draw 6x4!)
	if not pine:
		for j in 6:
			rng.randf_range(-.24,.24)
			rng.randf()
			rng.randf_range(.43,.63)
			rng.randf()

func tick(dt: float, visuals := true, eye := Vector3(0., 92., 620.)):
	time += dt
	lightning_struck = false
	if not visuals:
		hour = fposmod(hour+dt/72.,24.)
		return
	set_hour(hour+dt/72.)
	if ecology: ecology.tick(dt, eye)
	for n in mills: n.rotation.z = time*.46
	for jelly in jellies:
		var jn: Node3D = jelly.node
		jn.position.y = jelly.base_y + sin(time*1.35 + jelly.phase)*jelly.amp
		jn.rotation.y = time*.18 + jelly.phase
	if weather==Weather.STORM and not underwater_active:
		lightning_timer -= dt
		if lightning_timer<=0.:
			lightning = 1.0
			lightning_struck = true
			lightning_timer = 3.2+fposmod(time*1.73,4.2)
			if ecology: ecology.trigger_lightning_bolt(time)
		if lightning>0.:
			lightning = maxf(0.,lightning-dt*4.5)
			apply_atmosphere()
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
	var eye_xz := Vector2(eye.x, eye.z)
	if eye_xz.distance_squared_to(CITY) > 740.0 * 740.0:
		return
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
			# Politely yield & brake if player, player's car, or another city vehicle is directly ahead!
			var to_eye := eye_xz - world_p
			var ahead := to_eye.dot(fwd2)
			var lateral := absf(to_eye.dot(right2))
			if ahead > -2.5 and ahead < 16.5 and lateral < 4.4 and absf(eye.y - cn.position.y) < 4.0:
				target_spd = 0.0
		c.speed = move_toward(float(c.speed), target_spd, dt * (26.0 if target_spd < 1.0 else 11.0))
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
