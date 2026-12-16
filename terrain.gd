extends Node3D

const Art = preload("res://art.gd")
const Arena = preload("res://arena.gd")
var arena := Arena.new()
const GRID = 641
const PATCH_CELLS = 80
const STEP = 4.0
const HALF = 1280.0
const EDGE = 1170.0
const SEA = 3.5
const START = Vector2(0,300)
const CITY = Vector2(320,-210)
const SITES = [Vector2(-15,246),Vector2(-422,158),Vector2(-507,-399),Vector2(320,-210),Vector2(536,473),Vector2(2,-644)]
const NAMES = ["风铃坡", "丹枫渡", "霜冠岭", "镜海城", "赤霞台", "垂星圣殿"]
const ROUTE = [Vector2(12,300),Vector2(12,232),Vector2(55,129),Vector2(140,33),Vector2(140,-40),Vector2(140,-280),Vector2(140,-462),Vector2(31,-624),Vector2(-232,-610),Vector2(-480,-416),Vector2(-545,-212),Vector2(-454,132),Vector2(-277,361),Vector2(-206,548),Vector2(44,719),Vector2(312,723),Vector2(513,474),Vector2(431,299),Vector2(217,357),Vector2(45,425)]
const TRACK_WIDTH = 6.6
var art := Art.new()
var rng := RandomNumberGenerator.new()
var heights := PackedFloat32Array()
var lanes := PackedVector2Array()
var atlas: ImageTexture
var ground_material := ShaderMaterial.new()
var track := Curve2D.new()
var obstacles := {}
var gates: Array[Vector2] = []
var map_texture: ImageTexture

func base_height(x: float, z: float) -> float:
	var p := Vector2(x,z)
	var city := (p-CITY).abs()
	var urban := smoothstep(226.,300.,maxf(city.x,city.y))
	if urban <= 0.0: return 14.
	var wave := 6.*sin(.015*x+.003*z)+5.*sin(.024*z-.009*x)+3.*cos(.023*x+.028*z)+1.25*sin(.051*x)*cos(.043*z)
	var h := 19. + wave + 7.*cos(.007*x+.013*z)
	var high := maxf(0.,1.-p.distance_to(Vector2(-506,-550))/600.)
	h += high*high*(203.+46.*sin(.024*x)*cos(.016*z)+27.*sin(.039*z+.026*x))
	h += 85.*(1.-smoothstep(194.,335.,p.distance_to(Vector2(0,-739))))
	h += smoothstep(0.,1.,1.-p.distance_to(Vector2(612,561))/430.)*(68.+19.*sin(.029*x)+16.*cos(.036*z))
	h += (23.+wave)*smoothstep(650.,850.,p.length())
	h += 27.*smoothstep(50.,155.,-x+z-805.)
	var lake := Vector2((x+210.)*.81,z+9.).length()+wave*.95
	h = lerpf(-14.+wave*.55,h,smoothstep(113.,225.,lake))
	var river := absf(z-80.-sin(x*.015)*38.+x*.07)
	h = lerpf(-4.,h,smoothstep(15.,94.,river+wave*.36))
	var hill := 1.-smoothstep(0.,1.,Vector2(x/210.,(z-325.)/191.).length())
	h += 45.*hill
	var ridge := clampf((z-270.)/30.,-1.6,1.)
	h = lerpf(h,58.+ridge*11.+.9*sin(x*.16)+.45*cos(z*.08),1.-smoothstep(13.,96.,(p-START).length()))
	h = lerpf(h,-8.+wave,smoothstep(1030.,1182.,maxf(absf(x),absf(z))+wave*2.))
	return lerpf(14.,h,urban)

func build_ground(visuals := true):
	rng.seed = 516212
	track.bake_interval = 2.
	for i in ROUTE.size():
		var tangent: Vector2 = (ROUTE[(i+1)%ROUTE.size()] - ROUTE[i-1]).normalized()
		var reach: float = minf(ROUTE[i].distance_to(ROUTE[i-1]), ROUTE[i].distance_to(ROUTE[(i+1)%ROUTE.size()]))*.32
		if i in [0,1,3,4,5,6]: tangent = Vector2.UP
		track.add_point(ROUTE[i],-tangent*reach,tangent*reach)
	track.add_point(ROUTE[0],track.get_point_in(0),track.get_point_out(0))
	for i in 30: gates.append(track.sample_baked((i+1)*track.get_baked_length()/30.))
	var count := GRID*GRID
	heights.resize(count)
	lanes.resize(count)
	lanes.fill(Vector2(99.,0.))
	var levels := PackedFloat32Array()
	levels.resize(count)
	var dist := 0.
	while dist<track.get_baked_length():
		var p := track.sample_baked(dist)
		var q := track.sample_baked(dist+3.)
		var dir := (q-p).normalized()
		var x0 := roundi((p.x+HALF)/STEP)
		var z0 := roundi((p.y+HALF)/STEP)
		var level := maxf(8.5,base_height(p.x,p.y))
		var end := maxf(8.5,base_height(q.x,q.y))
		for z in range(z0-6,z0+7):
			for x in range(x0-6,x0+7):
				var k := z*GRID+x
				var v := Vector2(x*STEP-HALF,z*STEP-HALF)-p
				var along := clampf(v.dot(dir),0.,p.distance_to(q))
				var d := (v-dir*along).length()
				if d<absf(lanes[k].x):
					lanes[k] = Vector2(d if v.cross(dir)>0. else -d,dist+along)
					levels[k] = lerpf(level,end,along/3.)
		dist += 3.
	var field := PackedFloat32Array()
	if visuals: field.resize(count*2)
	for k in count:
		var x := (k%GRID)*STEP-HALF
		var z := floorf(k/float(GRID))*STEP-HALF
		var d := absf(lanes[k].x)
		var h := lerpf(levels[k],base_height(x,z),smoothstep(8.,21.,d))
		heights[k] = h
		if not visuals: continue
		field[2*k] = h
		field[2*k+1] = d
	if not visuals: return
	atlas = ImageTexture.create_from_image(Image.create_from_data(GRID,GRID,false,Image.FORMAT_RGF,field.to_byte_array()))
	build_ground_patches()
	make_map()

func ground_indices(stride: int) -> PackedInt32Array:
	assert(PATCH_CELLS%stride==0)
	var width := PATCH_CELLS+1
	var indices := PackedInt32Array()
	for row in range(0,PATCH_CELLS,stride):
		for column in range(0,PATCH_CELLS,stride):
			var corner := row*width+column
			var right := corner+stride
			var bottom := corner+width*stride
			var inner := mini(row,column)>0 and maxi(row,column)+stride<PATCH_CELLS
			if stride==1 or inner:
				indices.append_array([corner,right,bottom,right,bottom+stride,bottom])
				continue
			var middle := corner+(width+1)*(stride/2)
			var start := corner
			var borders := [row==0,column+stride==PATCH_CELLS,row+stride==PATCH_CELLS,column==0]
			for side in 4:
				var advance: int = [1,width,-1,-width][side]
				if not borders[side]: advance *= stride
				for segment in (stride if borders[side] else 1):
					indices.append_array([middle,start,start+advance])
					start += advance
	return indices

func build_ground_patches():
	assert((GRID-1)%PATCH_CELLS==0)
	ground_material.shader = preload("res://shaders/land.gdshader")
	var width := PATCH_CELLS+1
	var indices := ground_indices(1)
	var lods := {.32:ground_indices(2),1.05:ground_indices(4)}
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var roads := PackedVector2Array()
	var distances := PackedVector2Array()
	vertices.resize(width*width)
	normals.resize(width*width)
	roads.resize(width*width)
	distances.resize(width*width)
	var last := heights.size()-1
	for top in range(0,GRID-1,PATCH_CELLS):
		for left in range(0,GRID-1,PATCH_CELLS):
			for row in width:
				for column in width:
					var source := (top+row)*GRID+left+column
					var local := row*width+column
					vertices[local] = Vector3((left+column)*STEP-HALF,heights[source],(top+row)*STEP-HALF)
					var across := heights[maxi(0,source-1)]-heights[mini(last,source+1)]
					var along := heights[maxi(0,source-GRID)]-heights[mini(last,source+GRID)]
					normals[local] = Vector3(across,2.*STEP,along).normalized()
					roads[local] = lanes[source]
					distances[local] = Vector2(absf(lanes[source].x),0.)
			var ground := art.mesh_node(self,art.array_mesh(vertices,indices,normals,roads,distances,lods),ground_material)
			ground.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func height(at: Vector2) -> float:
	if arena.visible and at.distance_squared_to(Arena.CENTER)<1600.: return Arena.FLOOR
	var fx := clampf((at.x+HALF)/STEP,0.,GRID-1.001)
	var fz := clampf((at.y+HALF)/STEP,0.,GRID-1.001)
	var k := floori(fz)*GRID+floori(fx)
	var x := fx-floorf(fx)
	var z := fz-floorf(fz)
	if x+z<1.: return heights[k]+(heights[k+1]-heights[k])*x+(heights[k+GRID]-heights[k])*z
	return heights[k+GRID+1]+(heights[k+GRID]-heights[k+GRID+1])*(1.-x)+(heights[k+1]-heights[k+GRID+1])*(1.-z)

func point(p: Vector2, offset := 0.) -> Vector3:
	return Vector3(p.x,height(p)+offset,p.y)

func slope(p: Vector2) -> Vector3:
	return Vector3(height(p-Vector2.RIGHT)-height(p+Vector2.RIGHT),2.,height(p-Vector2.DOWN)-height(p+Vector2.DOWN)).normalized()

func in_city(p: Vector2) -> bool:
	var rel := (p-CITY).abs()
	return maxf(rel.x,rel.y)<225.

func road_distance(p: Vector2) -> float:
	if in_city(p):
		var a := (p-CITY+Vector2(45,45)).posmod(90.)-Vector2(45,45)
		return minf(absf(a.x),absf(a.y))-3.
	var k := roundi((p.y+HALF)/STEP)*GRID+roundi((p.x+HALF)/STEP)
	return absf(lanes[clampi(k,0,lanes.size()-1)].x)

func region(p: Vector2) -> String:
	if in_city(p): return NAMES[3]
	if height(p)<SEA: return "镜蓝水域"
	if p.distance_to(SITES[5])<195.: return NAMES[5]
	if p.distance_to(SITES[1])<240.: return NAMES[1]
	if p.distance_to(SITES[2])<410.: return NAMES[2]
	if p.distance_to(SITES[4])<380.: return NAMES[4]
	if p.distance_to(START)<282.: return NAMES[0]
	return "沉云原野"

func make_map():
	var map := Image.create(GRID,GRID,false,Image.FORMAT_RGBA8)
	var low := Color("477963")
	var high := Color("c6bb86")
	var peak := Color("cae2e0")
	var water := Color("23516a")
	var town := Color("4c6681")
	for i in heights.size():
		var x := i%GRID
		var z := floori(i/float(GRID))
		var p := Vector2(x*STEP-HALF,z*STEP-HALF)
		var h := heights[i]
		var col := low.lerp(high,smoothstep(0.,100.,h)).lerp(peak,smoothstep(90.,148.,h))
		if h<SEA: col = water.lightened(.12*smoothstep(-10.,3.,h))
		elif in_city(p): col = town
		else:
			var d_autumn := p.distance_to(Vector2(-420.,197.))
			if d_autumn<390.:
				var w := sin(p.x*.023+p.y*.017)*28.+cos(p.y*.031-p.x*.019)*22.
				col = col.lerp(Color("b6834c"),1.-smoothstep(185.,365.,d_autumn+w))
			var d_mesa := p.distance_to(Vector2(620.,535.))
			if d_mesa<460.:
				var w := sin(p.x*.019-p.y*.024)*34.+cos(p.y*.027+p.x*.016)*26.
				col = col.lerp(Color("c17756"),1.-smoothstep(245.,430.,d_mesa+w))
		if road_distance(p)<7.: col = Color("e7d9a8")
		var n := heights[maxi(0,i-GRID)]-h
		map.set_pixel(x,z,Color(col*clampf(1.+n*.065,.65,1.25),1.))
	map_texture = ImageTexture.create_from_image(map)

class Obstacle:
	var at: Vector2
	var half_size: Vector2
	var top: float
	var rise: float

	func surface(p: Vector2, radius: float) -> float:
		var edge := (p-at).abs()-half_size
		if maxf(edge.x,edge.y)>=radius: return -INF
		if rise<=0.: return top
		var d := maxf(0.,p.distance_to(at)-radius)/half_size.x
		return top-rise+rise*sqrt(1.-d*d) if d<1. else -INF

func solid(p: Vector2, half_size: Vector2, top: float, rise := 0.):
	var first := Vector2i(((p-half_size-Vector2(3,3))/32.).floor())
	var last := Vector2i(((p+half_size+Vector2(3,3))/32.).floor())
	var o := Obstacle.new()
	o.at = p
	o.half_size = half_size
	o.top = top
	o.rise = rise
	for x in range(first.x,last.x+1):
		for z in range(first.y,last.y+1):
			var cell := Vector2i(x,z)
			if not obstacles.has(cell): obstacles[cell] = []
			obstacles[cell].append(o)

func surface(p: Vector2, radius: float) -> float:
	if arena.visible: return arena.roof(p,radius)
	var high := -INF
	var cell := Vector2i((p/32.).floor())
	if obstacles.has(cell):
		for o: Obstacle in obstacles[cell]: high = maxf(high,o.surface(p,radius))
	return high

func footing(p: Vector2, radius := 0.) -> float:
	return maxf(height(p),surface(p,radius))

func blocked(p: Vector2, y: float, radius: float) -> bool:
	return maxf(absf(p.x),absf(p.y))>EDGE or surface(p,radius)>=y

func slide(p: Vector2, delta: Vector2, y: float, radius: float) -> Vector2:
	var result := p
	var parts := maxi(1,ceili(delta.length()/.42))
	for i in parts:
		var step := delta/parts
		var next := result+step
		if arena.visible: next = Arena.CENTER+(next-Arena.CENTER).limit_length(Arena.RADIUS-radius)
		if not blocked(next,y,radius):
			result = next
			continue
		if not arena.visible:
			var cell := Vector2i((next/32.).floor())
			for o: Obstacle in obstacles.get(cell,[]):
				if o.rise<=0. or o.surface(next,radius)<y: continue
				var normal := o.at.direction_to(result)
				if normal.is_zero_approx(): break
				var tangent := result+step.slide(normal)
				if not blocked(tangent,y,radius): next = tangent
				break
		if not blocked(next,y,radius): result = next
		elif not blocked(Vector2(next.x,result.y),y,radius): result.x = next.x
		elif not blocked(Vector2(result.x,next.y),y,radius): result.y = next.y
	return result
