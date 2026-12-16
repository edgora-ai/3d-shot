extends "res://terrain.gd"

const TILE_SIZE = 14.5
const TILE_RADIUS = 3
const TILE_SIDE = TILE_RADIUS*2+1
const COVER_SPANS = [86.,69.]
const SHADE_SIZE = (GRID-1)*2+1

var sun: DirectionalLight3D
var env := Environment.new()
var sky_mat := ShaderMaterial.new()
var sea_mat := ShaderMaterial.new()
var mills: Array[Node3D] = []
var birds: Array[Node3D] = []
var meadow: Array[MultiMesh] = []
var grass_materials: Array[ShaderMaterial] = []
var ground_cover: Node3D
var grass_tiles: Array[Node3D] = []
var cover_cell := Vector2i.MAX
var motes: MultiMeshInstance3D
var beacons: Array[Node3D] = []
var traffic: Array[Node3D] = []
var time := 0.
var hour := 8.4
var light_level := 1.
var twilight := -1.
var fast_shadows := false
var shade_pixels := PackedByteArray()
var shade_map: ImageTexture

func _init():
	add_child(arena)

func build(visuals := true):
	art.batch_enabled = visuals
	build_ground(visuals)
	if visuals:
		build_sky()
		build_horizon()
		shade_pixels.resize(SHADE_SIZE*SHADE_SIZE)
		art.shapes.canopy = art.sphere_lod(art.shapes.rock)
		art.shapes.boulder = art.sphere_lod(art.shapes.boulder)
		art.shapes.branch = art.tree_lod(art.shapes.trunk)
		art.shapes.pine = art.tree_lod(art.shapes.cone)
	build_islets(visuals)
	build_town(visuals)
	build_relics(visuals)
	build_forest()
	if not visuals: return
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
	env.fog_density = .00265 if arena.visible else .00113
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
	tile.visible = maxf(town.x,town.y)+half.x>=225.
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
	tile.visible = top>5. and bottom<115.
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
	motes.custom_aabb = AABB(Vector3(-1280,-80,-1280),Vector3(2560,680,2560))
	ground_cover.add_child(motes)
	for i in 13:
		var bird := art.node(self)
		for side in [-1.,1.]:
			var wing := art.node(bird)
			var elbow := Vector3(.91*side,.16,-.24)
			art.line(wing,Vector3.ZERO,elbow,.27,"fffae5",0.,"gem")
			art.line(wing,elbow,Vector3(1.57*side,.09,.68),.19,"31476b",0.,"cone")
			art.fuse(wing)
		art.piece(bird,"gem",Vector3.ZERO,Vector3(.32,.23,1.26),"ffe9cf")
		birds.append(bird)

func build_sky():
	sun = DirectionalLight3D.new()
	var world_env := WorldEnvironment.new()
	world_env.environment = env
	env.background_mode = Environment.BG_SKY
	env.sky = Sky.new()
	sky_mat.shader = preload("res://shaders/sky.gdshader")
	env.sky.sky_material = sky_mat
	env.sky.radiance_size = Sky.RADIANCE_SIZE_64
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	env.fog_enabled = true
	env.fog_sky_affect = 0.
	env.fog_light_energy = .89
	env.fog_sun_scatter = .12
	env.glow_enabled = true
	env.glow_intensity = .63
	env.glow_strength = .88
	env.glow_bloom = .04
	env.glow_hdr_threshold = 1.1
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_ADDITIVE
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.07
	env.adjustment_contrast = 1.04
	add_child(world_env)
	add_child(sun)
	sun.shadow_enabled = true
	sun.directional_shadow_split_1 = .24
	sun.shadow_bias = .045
	sun.shadow_normal_bias = 1.9
	sea_mat.shader = preload("res://shaders/sea.gdshader")
	sea_mat.set_shader_parameter("atlas",atlas)
	var ocean := art.mesh_node(self,art.shapes.flat,sea_mat,Vector3.UP*SEA)
	ocean.scale = Vector3(6300.,1.,6300.)
	ocean.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func set_hour(value: float):
	hour = fposmod(value,24.)
	var theta := (hour-6.)*TAU/24.
	var up := sin(theta)*.86
	var dir := Vector3(.61*cos(theta),up,-.77*cos(theta)+.18).normalized()
	var day := smoothstep(-.23,.24,up)
	var dusk := 1.-smoothstep(.02,.32,absf(up))
	var lit := dir if up>=0. else -dir
	lit.y = maxf(.12,lit.y)
	sun.position = lit*200.
	sun.look_at(Vector3.ZERO)
	sky_mat.set_shader_parameter("sun_dir",dir)
	sea_mat.set_shader_parameter("sun_dir",dir)
	if light_level==day and twilight==dusk: return
	light_level = day
	twilight = dusk
	sun.light_energy = lerpf(.38,1.01,day)*(1.-.42*dusk)
	sun.light_color = Color("aecbff").lerp(Color("fff3da"),day).lerp(Color("ff9966"),dusk*.87)
	env.ambient_light_color = Color("8194ed").lerp(Color("c1dafa"),day).lerp(Color("e0b5cd"),dusk*.5)
	env.ambient_light_energy = .23+.34*day
	env.fog_light_color = Color("374c87").lerp(Color("95c3ed"),day).lerp(Color("ffb590"),dusk*.79)
	sky_mat.set_shader_parameter("day",day)
	sea_mat.set_shader_parameter("day",day)
	motes.material_override.set_shader_parameter("day",day)
	sky_mat.set_shader_parameter("dusk",dusk)
	art.glass.set_shader_parameter("night",1.-day)
	ground_material.set_shader_parameter("night",1.-day)

func build_horizon():
	var noise := FastNoiseLite.new()
	noise.frequency = .0034
	noise.fractal_octaves = 5
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var indices := PackedInt32Array()
	var steps := 740
	for ring in 35:
		var r := 1350.+ring*28.
		for i in steps:
			var dir := Vector2.from_angle(TAU*i/steps)
			var rough := noise.get_noise_2dv(dir*r)
			var rise := smoothstep(0.,11.,ring)*(1.-smoothstep(25.,34.,ring))
			var h := (310.+216.*noise.get_noise_2dv(dir*480.)+270.*rough)*rise+75.*sin(ring*.52)*rise-37.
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
		normals[a] = n
		normals[b] = n
	var peak := ShaderMaterial.new()
	peak.shader = Shader.new()
	peak.shader.code = """shader_type spatial;
render_mode cull_disabled;
varying float snow;
void vertex() {snow = smoothstep(298.,312.,VERTEX.y + NORMAL.y*74. + sin(VERTEX.x*.05)*9.);}
void fragment() {ALBEDO = mix(vec3(.054,.133,.201),vec3(.83,.94,1.),snow);}
"""
	var ridge := art.mesh_node(self,art.array_mesh(verts,indices,normals),peak)
	ridge.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func build_islets(visuals: bool):
	for i in 29:
		var p := Vector2.from_angle(i*2.4)*rng.randf_range(540.,1440.)
		var h := rng.randf_range(151.,333.)
		islet(Vector3(p.x,h,p.y),rng.randf_range(6.,32.))
	var crown := Vector3(-144.,154.,-153.)
	islet(crown,46.)
	if not visuals: return
	for i in 7:
		var a := TAU*i/7.
		var b := crown+Vector3(cos(a)*24.,23.,sin(a)*24.)
		art.stamp("hex",b,Vector3(4.,36.,4.),"eae4c4")
		art.stamp("ring",b+Vector3.UP*15.,Vector3(7.,16.,7.),"fba941")
		art.stamp("cone",b+Vector3.UP*24.,Vector3(5.,16.,5.),"398887")
	art.stamp("ring",crown+Vector3.UP*56.,Vector3.ONE*97.,"ffe693",Vector3(1.23,.35,.17),"",.86)
	art.stamp("ring",crown+Vector3.UP*56.,Vector3.ONE*85.,"83ffff",Vector3(1.23,.35,.17),"",1.4)
	var water := ShaderMaterial.new()
	water.shader = preload("res://shaders/falls.gdshader")
	for i in 4:
		var fall := crown+Vector3(-9.+i*2.7,-74.,27.+cos(i)*3.)
		var stream := art.mesh_node(self,art.shapes.tube,water,fall)
		stream.scale = Vector3(4.,154.,3.1)
		art.stamp("orb",fall-Vector3.UP*73.,Vector3(23.,10.,25.),"e2feff")

func islet(at: Vector3, r: float):
	art.stamp("trunk",at-Vector3.UP*r*.12,Vector3(1.75,.63,1.46)*r,"766a73",Vector3(PI,.3,0))
	art.stamp("cone",at-Vector3.UP*r*.64,Vector3(1.3,1.1,1.2)*r,"434862",Vector3(PI,1.,0.))
	art.stamp("rock",at+Vector3.UP*r*.14,Vector3(1.81,.36,1.51)*r,"89bf48")
	for i in 6:
		var a := rng.randf()*TAU
		art.stamp("gem",at+Vector3(cos(a),-.65,sin(a))*r,Vector3(.13,.34,.14)*r,"708093",Vector3(.1,a,.2))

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
		var wide := Vector3(cos(a*3.1),0.,sin(a*3.1))*(.012 if flowers else .042)
		var up := Vector3(sin(a)*.102,rng.randf_range(.34,.65) if flowers else rng.randf_range(.23,.48),cos(a)*.1)
		var k := verts.size()
		verts.append_array([start-wide,start+wide,start+.57*up+.6*wide,start+.57*up-.6*wide,start+up])
		uv.append_array([Vector2.ZERO,Vector2.ZERO,Vector2(0,.55),Vector2(0,.55),Vector2(0,1)])
		indices.append_array([k,k+1,k+2,k,k+2,k+3,k+3,k+2,k+4])
		distant.append_array([k,k+1,k+4])
		if flowers:
			for j in 5:
				k = verts.size()
				var right := Vector3(cos(j*TAU/5.),.53,sin(j*TAU/5.))*.078
				var side := right.cross(Vector3.UP)*.53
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
	mesh.instance_count = roundi((2450 if flowers else 25800)*TILE_SIZE*TILE_SIZE/(span*span))
	meadow.append(mesh)
	var colors := [Color("fffce2"),Color("ffd643"),Color("ff7166"),Color("adb6ff"),Color("fefff3")]
	for i in mesh.instance_count:
		var cell := Vector3(rng.randf()-.5,0.,rng.randf()-.5)*TILE_SIZE
		mesh.set_instance_transform(i,Transform3D(Basis.IDENTITY,cell))
		mesh.set_instance_color(i,colors[floori(cell.x*.29+cell.z*.08+sin(cell.z*.55)*2.+5.)%colors.size()].srgb_to_linear())
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shaders/grass.gdshader")
	mat.set_shader_parameter("atlas",atlas)
	mat.set_shader_parameter("shade_map",shade_map)
	mat.set_shader_parameter("flowers",flowers)
	mat.set_shader_parameter("span",span)
	grass_materials.append(mat)

func preview_ground(active: bool):
	for material in grass_materials: material.set_shader_parameter("near_fade",3.8 if active else .7)

func set_detail(fast: bool):
	for layer in meadow:
		layer.visible_instance_count = roundi(layer.instance_count*.42) if fast else -1
	fast_shadows = fast
	update_shadows()

func update_shadows():
	var compact := fast_shadows or arena.visible
	sun.directional_shadow_max_distance = 55. if compact else 114.
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL if compact else DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS

func build_town(visuals: bool):
	var paint := ["fff2dc","bfcadc","7c96ac","f4bc87","7bbfcf"]
	for row in range(-2,3):
		for col in range(-2,3):
			var center := CITY+Vector2(col,row)*90.
			for sx in [-1,1]:
				for sz in [-1,1]:
					var p := center+Vector2(sx,sz)*25.
					if p.distance_to(CITY+Vector2(66.,-68.))<18.:
						solid(CITY+Vector2(66.,-68.),Vector2.ONE*12.4,258.)
						continue
					if p.distance_to(CITY)<49. or rng.randf()<.13:
						art.stamp("box",point(p,.07),Vector3(25.,.16,25.),"83b877")
						for i in 4: tree(p+Vector2.from_angle(i*1.57)*9.,rng.randf_range(6.,11.),false)
						continue
					var h := rng.randf_range(19.,75.)*(1.78-p.distance_to(CITY)*.0034)
					var w := rng.randf_range(20.,32.)
					var l := rng.randf_range(22.,32.)
					var b := point(p)
					var tint: String = paint[rng.randi()%paint.size()]
					art.stamp("box",b+Vector3.UP*h*.5,Vector3(w,h,l),tint,Vector3.ZERO,"window")
					solid(p,Vector2(w,l)*.5,b.y+h+7.)
					for level in [4.7,h*.56,h-1.4]:
						art.stamp("box",b+Vector3.UP*level,Vector3(w+.5,1.5,l+.5),tint)
					art.stamp("box",b+Vector3.UP*(h+1.85),Vector3(w*.78,4.,l*.7),"54708a")
					art.stamp("box",b+Vector3.UP*(h-.33),Vector3(w+.8,.52,l+.8),"94fff5",Vector3.ZERO,"",1.25)
					if h>63.:
						art.stamp("trunk",b+Vector3.UP*(h+12.),Vector3(1.1,25.,1.1),"376089")
						art.stamp("orb",b+Vector3.UP*(h+24.),Vector3.ONE*1.65,"ff573a",Vector3.ZERO,"",3.2)
						art.stamp("box",b+Vector3(w*.41,h*.54,sz*l*.502),Vector3(1.4,h*.9,.5),"ffd458",Vector3.ZERO,"",1.15)
					var neon := "fd588c" if (col+row)%2==0 else "52fbff"
					var awning := b+Vector3(-sx*(w*.5+1.47),4.3,0.)
					art.stamp("box",awning,Vector3(3.23,.6,l*.71),"263451")
					art.stamp("box",awning-Vector3(sx*1.62,0.,0.),Vector3(.16,.16,l*.71),neon,Vector3.ZERO,"",1.85)
					if sx==1 and sz==-1:
						var signpost := b+Vector3(-w*.5-.42,12.1,l*.22)
						art.stamp("box",signpost,Vector3(1.33,11.,3.63),"243a60")
						for j in 3:
							var jewel := signpost+Vector3(-.73,(j-1)*3.27,0.)
							art.stamp("box",jewel,Vector3(.22,1.64,1.64),neon,Vector3(PI*.25,0.,0.),"",2.4)
							art.stamp("box",jewel-Vector3.RIGHT*.13,Vector3(.19,.86,.86),"263755",Vector3(PI*.25,0.,0.))
					var lamp := point(center+Vector2(sx*11.5,sz*11.5))
					art.stamp("tube",lamp+Vector3.UP*3.3,Vector3(.19,6.6,.19),"304462")
					art.stamp("box",lamp+Vector3.UP*6.7,Vector3(1.3,.32,1.3),"ffdf93",Vector3.ZERO,"",2.)
	if not visuals: return
	var tower := point(CITY+Vector2(66.,-68.))
	art.stamp("trunk",tower+Vector3.UP*95.,Vector3(27.,190.,27.),"bfd7d8",Vector3.ZERO,"window")
	art.stamp("orb",tower+Vector3.UP*182.,Vector3(39.,25.,39.),"449bc3")
	art.stamp("ring",tower+Vector3.UP*182.,Vector3(49.,61.,49.),"ffe097",Vector3.ZERO,"",1.)
	art.stamp("cone",tower+Vector3.UP*213.,Vector3(13.,65.,13.),"f5fff7")
	for i in 14: build_traffic_car(paint[i%paint.size()])

func build_traffic_car(color: String):
	var n := art.node(self)
	var shell := art.loft(n,[[-2.18,.76,.21,-.55],[-1.58,1.,.34,-.59],[.22,.96,.41,-.63],[1.64,1.02,.39,-.66],[2.13,.91,.31,-.66]],color,10)
	shell.rotation.x = PI*.5
	var cabin := art.loft(n,[[-1.31,.79,.09,-.84],[-.38,.81,.29,-1.1],[.72,.81,.31,-1.12],[1.55,.83,.17,-.92]],"213955",10)
	cabin.rotation.x = PI*.5
	art.piece(n,"box",Vector3(0,1.384,.18),Vector3(1.29,.11,1.29),color)
	art.piece(n,"box",Vector3(0,.43,2.07),Vector3(1.63,.22,.19),"142138")
	art.piece(n,"box",Vector3(0,.59,2.141),Vector3(.44,.15,.04),"ead9ae")
	for side in [-1.,1.]:
		art.line(n,Vector3(side*.79,.9,1.51),Vector3(side*.63,1.4,.78),.12,color,0.,"box")
		for z in [-1.43,1.43]:
			art.piece(n,"tube",Vector3(side*.9,.35,z),Vector3(.71,.31,.71),"181e31",0.,Vector3(0,0,PI*.5))
			art.piece(n,"hex",Vector3(side*1.06,.35,z),Vector3(.43,.04,.43),"7593ac",0.,Vector3(0,0,PI*.5))
		art.piece(n,"box",Vector3(side*.54,.61,-2.18),Vector3(.46,.12,.05),"fff3cd",1.6)
		art.piece(n,"box",Vector3(side*.59,.76,2.14),Vector3(.56,.11,.05),"ff432c",1.6)
	art.fuse(n,"traffic/"+color)
	art.blob(n,Vector2(3.72,6.48),true).position.y = .04
	for part: MeshInstance3D in n.get_children(): part.visibility_range_end = 265.
	traffic.append(n)

func build_relics(visuals: bool):
	for i in SITES.size():
		var p: Vector2 = SITES[i]
		var base := point(p)
		var boss := i == SITES.size()-1
		var r := 19. if boss else 7.
		for side in [-1,1]:
			var foot := point(p+Vector2(r*side,-4.))
			var s := 1.6 if boss else 1.
			for j in 4:
				art.stamp("hex",foot+Vector3.UP*(j*2.5+1.2)*s,Vector3(2.45,2.42,2.45)*s,"ffedc0" if j%2==0 else "acc5be")
			art.stamp("hex",foot+Vector3.UP*10.*s,Vector3(3.1,.85,3.1)*s,"c59247")
			art.stamp("gem",foot+Vector3.UP*12.6*s,Vector3(1.7,4.6,1.7)*s,"48cce0",Vector3.ZERO,"",.75)
			solid(Vector2(foot.x,foot.z),Vector2.ONE*s,foot.y+14.*s)
		if not visuals: continue
		var relic := art.node(self,base+Vector3.UP*4.7)
		art.piece(relic,"ring",Vector3.ZERO,Vector3.ONE*5.2,"e7b968",.36,Vector3(PI*.5,0.,0.))
		art.piece(relic,"gem",Vector3.ZERO,Vector3(1.5,3.85,1.5),"ff734c",2.3)
		art.piece(relic,"tube",Vector3.UP*43.,Vector3(.12,83.,.12),"ffab67",1.7)
		if boss: relic.scale = Vector3.ONE*1.58
		beacons.append(relic)
	for p in [Vector2(-49,237),Vector2(-86,211),Vector2(93,185),Vector2(-333,256),Vector2(469,407),Vector2(-170,-459),Vector2(-624,-305),Vector2(152,583)]:
		var b := point(p)
		solid(p,Vector2.ONE*3.1,b.y+18.)
		if not visuals: continue
		shade_ground(p,7.)
		art.stamp("trunk",b+Vector3.UP*7.,Vector3(7.7,16.,7.7),"ffebbd")
		art.stamp("cone",b+Vector3.UP*17.,Vector3(6.2,6.,6.2),"ae4333")
		for j in 3: art.stamp("box",b+Vector3(0.,4.+j*3.,3.5-.38*j),Vector3(1.05,1.86,1.),"44657a")
		var blades := art.node(self,b+Vector3(0,14.5,3.6))
		for j in 4:
			var arm := art.node(blades)
			arm.rotation.z = j*PI*.5
			art.piece(arm,"box",Vector3(0,5.,0),Vector3(.34,10.,.3),"785444")
			art.piece(arm,"box",Vector3(.86,6.,0),Vector3(1.55,7.7,.15),"fff6c9")
			art.piece(arm,"box",Vector3(.86,8.9,.1),Vector3(1.59,.62,.13),"db6042")
			art.fuse(arm)
		art.piece(blades,"orb",Vector3.ZERO,Vector3.ONE*1.85,"835942")
		mills.append(blades)
	if not visuals: return
	for i in range(1,39):
		var p := track.sample_baked(i*track.get_baked_length()/39.)
		if in_city(p): continue
		var next := track.sample_baked(i*track.get_baked_length()/39.+4.)
		var dir := (next-p).normalized().orthogonal()
		for side in [-1,1]:
			var foot := point(p+dir*8.6*side)
			art.stamp("hex",foot+Vector3.UP*.75,Vector3(.32,1.5,.32),"ebdfba")
			art.stamp("hex",foot+Vector3.UP*1.34,Vector3(.36,.35,.36),"f89d3e",Vector3.ZERO,"",.4)

func build_forest():
	for i in 7300:
		var p := Vector2(rng.randf_range(-1115,1115),rng.randf_range(-1115,1115))
		if i<330: p = START+Vector2.from_angle(i*2.4)*rng.randf_range(15.,164.)
		if in_city(p) or height(p)<SEA+.8 or road_distance(p)<12. or p.distance_to(START)<13.: continue
		if absf(p.x)<28. and p.y>185. and p.y<321.: continue
		var clear := false
		for site in SITES:
			if p.distance_to(site)<30.: clear = true
		if clear: continue
		var h := height(p)
		var density := sin(p.x*.037+p.y*.006)+cos(p.y*.054)+sin(p.x*.019-p.y*.022)
		if density<-.47 or rng.randf()<.13 or h>165.:
			if rng.randf()<.56: continue
			var r := rng.randf_range(.48,4.6)
			var rise := r*rng.randf_range(.47,.68)
			shade_ground(p,r*1.67)
			art.stamp("boulder",point(p),Vector3(r*.83,rise,r*.83)*2.,"7d8985" if h<124. else "adbfcc",Vector3(0,rng.randf()*TAU,0))
			solid(p,Vector2.ONE*r*.83,h+rise,rise)
		else:
			tree(p,rng.randf_range(4.,12.8),h>94. or (p.x>490. and p.y>220.))
	for p in [Vector2(-12.8,294.7),Vector2(28,288),Vector2(-25,269),Vector2(-39,270),Vector2(-39,248),Vector2(34,259),Vector2(37,281)]:
		tree(p,rng.randf_range(8.,11.),false)
	for i in 90:
		var p := START+Vector2.from_angle(i*2.4)*rng.randf_range(3.,32.)
		if road_distance(p)<9.: continue
		var r := rng.randf_range(.08,.51)
		art.stamp("rock",point(p),Vector3(1.62,.91,1.04)*r,"838c78",Vector3(.5,i,.12))

func tree(p: Vector2, h: float, pine: bool):
	var b := point(p)
	shade_ground(p,h*.61)
	var autumn := p.distance_to(SITES[1])<273.
	var tint: Color = Color("348155").lerp(Color("b4ce38"),rng.randf())
	if autumn: tint = Color("c83823").lerp(Color("ffbb22"),rng.randf())
	var size := h*.084
	art.stamp("branch",b+Vector3.UP*h*.28,Vector3(size,h*.75,size),"715046")
	solid(p,Vector2.ONE*size*.36,b.y+h*.71)
	if pine:
		for j in 3:
			var radius := (.56-.096*j)*h
			art.stamp("pine",b+Vector3.UP*h*(.45+.193*j),Vector3(radius,h*.56,radius),"ccedef" if b.y>115. and j>0 else "267165")
	else:
		for j in 6:
			var a := 2.4*j+rng.randf_range(-.24,.24)
			var ball := b+Vector3(cos(a)*.265,.53+rng.randf()*.20,sin(a)*.245)*h
			if j==5: ball = b+Vector3.UP*h*.85
			elif j%2==0: art.beam("branch",b+Vector3.UP*h*.28,ball,h*.047,"755444")
			var scale_f := rng.randf_range(.43,.63)*h
			art.stamp("canopy",ball,Vector3(1.15,.78,1.08)*scale_f,tint.lightened(rng.randf()*.085),Vector3(.06,a,.1),"leaf")

func tick(dt: float, visuals := true):
	time += dt
	if not visuals:
		hour = fposmod(hour+dt/72.,24.)
		return
	set_hour(hour+dt/72.)
	for i in birds.size():
		var angle := time*.051+i*.032
		var bird := birds[i]
		bird.position = Vector3(-161.+(157.+sin(3.*i)*12.)*cos(angle),79.+cos(time*.72+4.*i)*3.62,21.+173.*sin(angle))
		bird.rotation.y = PI-angle
		bird.get_child(0).rotation.z = sin(4.*time+i*2.)*.49
		bird.get_child(1).rotation.z = -sin(4.*time+i*2.)*.49
	for n in mills: n.rotation.z = time*.46
	for i in beacons.size():
		beacons[i].rotation.y = time*.66
		beacons[i].position.y = height(SITES[i])+5.5+sin(time*1.8+i)*.42
	for i in traffic.size():
		var sign_dir := 1. if i%2==0 else -1.
		var lane := (i%5-2)*90.+sign_dir*4.
		var along := fposmod(time*(11.+i*.44)+i*112.,430.)-215.
		var p := Vector2(lane,-along*sign_dir) if i<8 else Vector2(along*sign_dir,lane)
		var next := point(CITY+p)
		var wrapped := traffic[i].position.distance_squared_to(next)>100.
		traffic[i].position = next
		traffic[i].rotation.y = (0. if i<8 else -PI*.5)+(0. if sign_dir>0 else PI)
		if wrapped: traffic[i].reset_physics_interpolation()
