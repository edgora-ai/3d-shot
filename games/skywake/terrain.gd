extends Node3D

const Art = preload("res://platform/render/art.gd")
const Arena = preload("res://arena.gd")
var arena := Arena.new()
const GRID = 1025
const PATCH_CELLS = 128
const STEP = 8.0
const HALF = 4096.0
const SPAN = HALF * 2.0
const EDGE = 3920.0
const SEA = 3.5
enum MapId { PACIFIC, DESERT, FROST }
const MAP_NAMES = ["苍穹风屿 · 太平洋群岛", "赤沙古国 · 炽阳大峡谷", "霜渊极境 · 冰川极光峡湾"]
const MAP_SHORT = ["苍穹风屿", "赤沙古国", "霜渊极境"]
const MAP_TAGS = ["PACIFIC ARCHIPELAGO · 67 km²", "CRIMSON BADLANDS · 67 km²", "FROSTSPIRE FJORDS · 67 km²"]
const OUTER_ISLES = [
	{"name": "翡翠礁群岛", "pos": Vector2(2840., 220.), "r": 760., "peak": 108., "biome": 0},
	{"name": "镜海新空港", "pos": Vector2(2560., -2440.), "r": 750., "peak": 74., "biome": 1},
	{"name": "冰渊雪峰岛", "pos": Vector2(-2760., -2340.), "r": 840., "peak": 290., "biome": 2},
	{"name": "赤龙大峡谷", "pos": Vector2(-2680., 2340.), "r": 820., "peak": 162., "biome": 3},
	{"name": "樱海灯塔岛", "pos": Vector2(260., 2960.), "r": 730., "peak": 118., "biome": 4},
]
const CROSS_BRIDGES = [
	{"name": "翡翠跨海大桥", "a": Vector2(1740., 175.), "b": Vector2(2360., 212.), "hw": 7.6, "arch": 19.0},
	{"name": "镜海天际大桥", "a": Vector2(1590., -1520.), "b": Vector2(2150., -2040.), "hw": 7.6, "arch": 25.0},
	{"name": "樱海悬索大桥", "a": Vector2(205., 1800.), "b": Vector2(252., 2490.), "hw": 7.6, "arch": 19.0},
]
const SKY_ISLANDS = [
	{"name": "晴空浮岛", "pos": Vector2(-240., 220.), "y": 176., "r": 46., "updraft": Vector2(-180., 290.)},
	{"name": "镜海浮空苑", "pos": Vector2(1180., -240.), "y": 196., "r": 50., "updraft": Vector2(1100., -175.)},
	{"name": "赤霞云巅岛", "pos": Vector2(920., 1160.), "y": 210., "r": 44., "updraft": Vector2(845., 1110.)},
	{"name": "霜冠天极岛", "pos": Vector2(-1280., -580.), "y": 234., "r": 48., "updraft": Vector2(-1200., -495.)},
	{"name": "翡翠云礁岛", "pos": Vector2(2760., 180.), "y": 190., "r": 46., "updraft": Vector2(2675., 245.)},
]
const START = Vector2(0,620)
const CITY = Vector2(780,-480)
const CITY_HALF = 310.0
const SITES = [Vector2(-32,492),Vector2(-844,316),Vector2(-1014,-798),Vector2(780,-480),Vector2(1072,946),Vector2(4,-1288)]
const NAMES = ["风铃坡", "丹枫渡", "霜冠岭", "镜海城", "赤霞台", "垂星圣殿"]
const MAP_SITE_NAMES = [
	["风铃坡", "丹枫渡", "霜冠岭", "镜海城", "赤霞台", "垂星圣殿"],
	["赤阳哨塔", "绿洲古渡", "圣碑高原", "沙海古城", "炽岩峡谷", "烈日神殿"],
	["雪岭哨站", "冰河古渡", "极光雪巅", "霜镜要塞", "冰晶裂谷", "永冬圣殿"],
]

func site_name(idx: int) -> String:
	var arr: Array = MAP_SITE_NAMES[clampi(map_id, 0, MAP_SITE_NAMES.size() - 1)]
	return String(arr[clampi(idx, 0, arr.size() - 1)])
const ROUTE = [Vector2(16,620),Vector2(16,470),Vector2(118,258),Vector2(355,66),Vector2(560,-180),Vector2(560,-480),Vector2(560,-840),Vector2(72,-1248),Vector2(-464,-1220),Vector2(-960,-832),Vector2(-1090,-424),Vector2(-908,264),Vector2(-554,722),Vector2(-412,1096),Vector2(88,1438),Vector2(624,1446),Vector2(1026,948),Vector2(862,598),Vector2(434,714),Vector2(90,850)]
const TRACK_WIDTH = 6.6
var art := Art.new()
var rng := RandomNumberGenerator.new()
var heights := PackedFloat32Array()
var lanes := PackedVector2Array()
var atlas: ImageTexture
var ground_material := ShaderMaterial.new()
var track := Curve2D.new()
var obstacles := {}
var sky_decks: Array[Dictionary] = []
var map_id := MapId.PACIFIC
var gates: Array[Vector2] = []
var map_texture: ImageTexture

const MASSIFS = [
	[Vector2(-255., -210.), Vector2(185., 112.), 0.42, 132.],
	[Vector2(-95., -275.), Vector2(142., 96.), -0.35, 108.],
	[Vector2(165., -195.), Vector2(158., 88.), 0.58, 86.],
	[Vector2(-325., 55.), Vector2(130., 95.), -0.52, 102.],
]

func base_height(x: float, z: float) -> float:
	var p := Vector2(x,z)
	var sx := x*.5
	var sz := z*.5
	var sp := Vector2(sx,sz)
	var p_r2 := x * x + z * z
	var urban := 1.0
	if p_r2 < 2600000.0:
		var city := (p-CITY).abs()
		urban = smoothstep(CITY_HALF,CITY_HALF+105.,maxf(city.x,city.y))
		if urban <= 0.0: return 16.
	var wave := 7.5*sin(.014*sx+.003*sz)+6.*sin(.023*sz-.009*sx)+3.8*cos(.022*sx+.026*sz)+1.6*sin(.048*sx)*cos(.041*sz)
	var h := -16. + wave * .32
	if p_r2 < 7800000.0:
		h = 24. + wave + 11.*cos(.0068*sx+.0125*sz)
		# Colossal Northwest Alpine Snow Peaks (Frost Crown Massif with sharp asymmetric glacial ridges!)
		var high := maxf(0.,1.-sp.distance_to(Vector2(-520,-550))/620.)
		if high > 0.:
			var ridge_a := 1.-absf(sin(.016*sx+.011*sz))
			var ridge_b := 1.-absf(cos(.021*sz-.014*sx))
			h += high*high*(275.+78.*ridge_a*ridge_a+52.*ridge_b*ridge_b)
		# Dramatic Asymmetric Multi-Ridged Coastal Granite Massifs (const table — ZERO per-vertex heap allocations!)
		for massif in MASSIFS:
			var m_pos: Vector2 = massif[0]
			var m_rad: Vector2 = massif[1]
			if sp.distance_squared_to(m_pos) > 40000.0: continue
			var rel: Vector2 = (sp - m_pos).rotated(float(massif[2]))
			var ell := Vector2(rel.x / m_rad.x, rel.y / m_rad.y)
			var d2 := ell.length()
			if d2 < 1.0:
				var pk_m := 1.-smoothstep(0., 1., d2)
				var asym := clampf(1.0 + ell.y * .42 - absf(ell.x) * .28, .45, 1.35)
				var spine := 1.-absf(sin(.038*sx-.029*sz+.6*sin(.014*sz)))
				var crag := 1.-absf(cos(.052*sx+.044*sz))
				var terrace := .84 + .16 * sin(pk_m * 11.0 + spine * 2.2)
				h += float(massif[3]) * pow(pk_m, 1.35) * asym * (.64 + .26 * spine * spine + .16 * crag) * terrace
		# Grand Northern Starfall Twin-Flank Highlands
		h += 124.*(1.-smoothstep(200.,370.,sp.distance_to(Vector2(0,-740))))
		# Dramatic Southeast Red-Rock Canyon & Stepped Mesas
		var mesa_d := sp.distance_to(Vector2(618,556))
		if mesa_d < 445.:
			h += smoothstep(0.,1.,1.-mesa_d/445.)*(96.+24.*sin(.027*sx)+19.*cos(.034*sz))
		# Sweeping outer coastal headlands & cliff walls
		h += (32.+wave)*smoothstep(650.,870.,sp.length())
		h += 34.*smoothstep(50.,165.,-sx+sz-800.)
		# Vast Central Turquoise Lagoon & Sunken Moon Jellyfish Bay
		var lake := Vector2((sx+210.)*.80,sz+10.).length()+wave*.95
		h = lerpf(-16.+wave*.55,h,smoothstep(115.,235.,lake))
		# Winding emerald valley river canyon
		var river := absf(sz-80.-sin(sx*.015)*38.+sx*.07)
		h = lerpf(-5.,h,smoothstep(16.,98.,river+wave*.36))
		# Dramatic Great Plateau Overlook at START (high cliff drop looking over Hyrule-scale valley & bay!)
		var hill := 1.-smoothstep(0.,1.,Vector2(sx/225.,(sz-325.)/198.).length())
		h += 58.*hill
		var start_d := (p-START).length()
		if start_d < 175.:
			var ridge := clampf((z-565.)/55.,-1.5,1.)
			h = lerpf(h,76.+ridge*15.+1.1*sin(x*.08)+.55*cos(z*.04),1.-smoothstep(24.,175.,start_d))
		# Organic natural Hyrule archipelago coastline (bays, headlands & peninsulas instead of a square box!)
		var ang := atan2(sz,sx)
		var coast := sp.length()+115.*sin(ang*3.+.55)+78.*cos(ang*5.-1.15)+48.*sin(ang*7.+2.1)
		h = lerpf(h,-16.+wave*.32,smoothstep(960.,1115.,coast+wave*1.6))
	# 5 Massive Explorable Outer Continent-Islands across the 8.19 km (67.1 km²) open sea!
	if p_r2 > 2250000.0:
		for isle in OUTER_ISLES:
			var ip: Vector2 = isle.pos
			var ir: float = isle.r
			var lim := ir * 1.18
			if p.distance_squared_to(ip) > lim * lim: continue
			var idist := p.distance_to(ip)
			var ipk: float = isle.peak
			var rel := p - ip
			var ia := atan2(rel.y, rel.x)
			var warp := ir * (0.14 * sin(ia * 3. + ip.x * 0.01) + 0.09 * cos(ia * 5. - ip.y * 0.01))
			var imask := 1. - smoothstep(ir * 0.24, ir, idist + warp + wave * 3.2)
			if imask > 0.:
				var biome: int = isle.biome
				var ih := lerpf(-10., 18. + ipk * pow(imask, 1.55) + wave * 1.25, imask)
				if biome == 1:
					var flat_p := 1. - smoothstep(0.18, 0.52, idist / ir)
					ih = lerpf(ih, 22.0, flat_p * 0.88)
				elif biome == 2:
					var crag := 1. - absf(sin(0.014 * x + 0.011 * z))
					ih += ipk * 0.36 * imask * imask * crag * crag
				elif biome == 3:
					ih = floorf(ih / 26.0) * 26.0 + smoothstep(0.18, 0.82, fposmod(ih, 26.0) / 26.0) * 26.0
				elif biome == 0:
					var lagoon := 1. - smoothstep(95., 225., p.distance_to(ip + Vector2(65., -45.)))
					ih = lerpf(ih, -2.5, lagoon * 0.92)
				h = maxf(h, ih)
	# Ensure smooth shore abutments & clear mountain-free corridor along every Cross-Sea Suspension Bridge!
	if p_r2 > 2100000.0:
		for br in CROSS_BRIDGES:
			var ba: Vector2 = br.a
			var bb: Vector2 = br.b
			for end_p: Vector2 in [ba, bb]:
				if p.distance_squared_to(end_p) < 9216.0:
					var ed := p.distance_to(end_p)
					var em := 1. - smoothstep(24., 96., ed)
					h = lerpf(h, maxf(h, 13.5), em)
			var bspan := bb - ba
			var blen := bspan.length()
			var bdir := bspan / blen
			var rel_b := p - ba
			var bproj := rel_b.dot(bdir)
			if bproj > 24.0 and bproj < blen - 24.0:
				var blat := (rel_b - bdir * bproj).length()
				if blat < 28.0:
					var bt := bproj / blen
					var approx_deck := 16.0 + sin(bt * PI) * float(br.arch)
					var cut_w := (1.0 - smoothstep(10.0, 28.0, blat)) * smoothstep(24.0, 68.0, bproj) * smoothstep(blen - 24.0, blen - 68.0, bproj)
					if h > approx_deck - 2.5:
						h = lerpf(h, approx_deck - 2.8, cut_w)
	# Biome-specific dramatic macro-sculpting for Map 1 (赤沙古国) and Map 2 (霜渊极境)!
	if map_id == MapId.DESERT:
		var dune := 14. * absf(sin(x * 0.0095 + z * 0.0052 + sin(z * 0.004) * 1.6)) + 7.5 * cos(x * 0.018 - z * 0.014)
		var flat_safe := smoothstep(45., 185., (p - START).length())
		if h > SEA + 1.5:
			var mesa_step := floorf(h / 28.) * 28. + smoothstep(0.15, 0.85, fposmod(h, 28.) / 28.) * 28.
			h = lerpf(h, lerpf(h + dune * 0.72, mesa_step + dune * 0.35, smoothstep(52., 135., h)), flat_safe * 0.78)
	elif map_id == MapId.FROST:
		var flat_safe := smoothstep(45., 185., (p - START).length())
		if h > SEA + 2.0:
			var fjord_ridge := 1. - absf(sin(x * 0.011 - z * 0.009))
			h = lerpf(h, h * 1.18 + 32. * fjord_ridge * fjord_ridge * smoothstep(26., 110., h), flat_safe * 0.72)
	return lerpf(16.,h,urban)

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
		var q := track.sample_baked(dist+4.)
		var dir := (q-p).normalized()
		var x0 := roundi((p.x+HALF)/STEP)
		var z0 := roundi((p.y+HALF)/STEP)
		var level := maxf(9.5,base_height(p.x,p.y))
		var end := maxf(9.5,base_height(q.x,q.y))
		for z in range(z0-4,z0+5):
			if z<0 or z>=GRID: continue
			for x in range(x0-4,x0+5):
				if x<0 or x>=GRID: continue
				var k := z*GRID+x
				var v := Vector2(x*STEP-HALF,z*STEP-HALF)-p
				var along := clampf(v.dot(dir),0.,p.distance_to(q))
				var d := (v-dir*along).length()
				if d<absf(lanes[k].x):
					lanes[k] = Vector2(d if v.cross(dir)>0. else -d,dist+along)
					levels[k] = lerpf(level,end,along/4.)
		dist += 4.
	var field := PackedFloat32Array()
	if visuals: field.resize(count*2)
	for k in count:
		var x := (k%GRID)*STEP-HALF
		var z := floorf(k/float(GRID))*STEP-HALF
		var d := absf(lanes[k].x)
		var h := lerpf(levels[k],base_height(x,z),smoothstep(9.5,27.,d))
		heights[k] = h
		if not visuals: continue
		field[2*k] = h
		field[2*k+1] = d
	build_sky_decks()
	if not visuals: return
	atlas = ImageTexture.create_from_image(Image.create_from_data(GRID,GRID,false,Image.FORMAT_RGF,field.to_byte_array()))
	build_ground_patches()
	make_map()

func build_sky_decks():
	sky_decks.clear()
	for br in CROSS_BRIDGES:
		var a: Vector2 = br.a
		var b: Vector2 = br.b
		var span_v := b - a
		var length := span_v.length()
		sky_decks.append({
			"kind": 1, "name": br.name, "a": a, "b": b, "dir": span_v / length, "len": length,
			"hw": float(br.hw), "ya": height(a) + 0.14, "yb": height(b) + 0.14, "arch": float(br.arch),
		})
	for sk in SKY_ISLANDS:
		sky_decks.append({
			"kind": 0, "name": sk.name, "at": sk.pos, "r": float(sk.r), "y": float(sk.y), "updraft": sk.updraft,
		})

func deck_height(p: Vector2, cur_y: float) -> float:
	if arena.visible: return -INF
	var best := -INF
	for d in sky_decks:
		if int(d.kind) == 0:
			var at: Vector2 = d.at
			var r: float = d.r
			if p.distance_squared_to(at) <= r * r:
				var y: float = d.y
				if cur_y >= y - 0.65: best = maxf(best, y)
		else:
			var a: Vector2 = d.a
			var dir: Vector2 = d.dir
			var length: float = d.len
			var rel := p - a
			var proj := rel.dot(dir)
			if proj < -4.0 or proj > length + 4.0: continue
			var t := clampf(proj / length, 0.0, 1.0)
			var lat := (rel - dir * (t * length)).length()
			if lat <= float(d.hw):
				var y := lerpf(float(d.ya), float(d.yb), t) + sin(t * PI) * float(d.arch)
				if cur_y >= y - 0.65: best = maxf(best, y)
	return best

func deck_ceiling_y(p: Vector2, cur_y: float) -> float:
	if arena.visible: return INF
	var low := INF
	for d in sky_decks:
		if int(d.kind) == 0:
			var at: Vector2 = d.at
			var r: float = d.r
			var dist_sq := p.distance_squared_to(at)
			if dist_sq <= r * r:
				var y: float = d.y
				var cone_depth := r * 1.24
				var frac := clampf(1.0 - sqrt(dist_sq) / maxf(1.0, r), 0.05, 1.0)
				var underside := y - maxf(2.2, cone_depth * frac)
				if cur_y < y - 0.65 and cur_y >= underside - 6.0:
					low = minf(low, underside)
		else:
			var a: Vector2 = d.a
			var dir: Vector2 = d.dir
			var length: float = d.len
			var rel := p - a
			var proj := rel.dot(dir)
			if proj < -4.0 or proj > length + 4.0: continue
			var t := clampf(proj / length, 0.0, 1.0)
			var lat := (rel - dir * (t * length)).length()
			if lat <= float(d.hw):
				var y := lerpf(float(d.ya), float(d.yb), t) + sin(t * PI) * float(d.arch)
				var underside := y - 1.8
				if cur_y < y - 0.65 and cur_y >= underside - 4.5:
					low = minf(low, underside)
	return low

func deck_normal(p: Vector2, cur_y: float) -> Vector3:
	if arena.visible: return Vector3.UP
	for d in sky_decks:
		if int(d.kind) == 1:
			var a: Vector2 = d.a
			var dir: Vector2 = d.dir
			var length: float = d.len
			var rel := p - a
			var proj := rel.dot(dir)
			if proj < -4.0 or proj > length + 4.0: continue
			var t := clampf(proj / length, 0.0, 1.0)
			var lat := (rel - dir * (t * length)).length()
			if lat <= float(d.hw):
				var y := lerpf(float(d.ya), float(d.yb), t) + sin(t * PI) * float(d.arch)
				if cur_y >= y - 0.90:
					var dy_ds := (float(d.yb) - float(d.ya) + cos(t * PI) * PI * float(d.arch)) / length
					var tang := Vector3(dir.x, dy_ds, dir.y).normalized()
					var side := Vector3(-dir.y, 0.0, dir.x)
					return side.cross(tang).normalized()
	return Vector3.UP

func sky_updraft(pos3: Vector3) -> float:
	if arena.visible: return 0.0
	var xz := Vector2(pos3.x, pos3.z)
	for sk in SKY_ISLANDS:
		var u: Vector2 = sk.updraft
		var dist := xz.distance_to(u)
		if dist < 24.0 and pos3.y <= float(sk.y) + 22.0:
			return 1.0 - smoothstep(8.0, 24.0, dist)
	return 0.0

func ground_indices(stride: int, cells := PATCH_CELLS) -> PackedInt32Array:
	assert(cells%stride==0)
	var width := cells+1
	var indices := PackedInt32Array()
	for row in range(0,cells,stride):
		for column in range(0,cells,stride):
			var corner := row*width+column
			var right := corner+stride
			var bottom := corner+width*stride
			var inner := mini(row,column)>0 and maxi(row,column)+stride<cells
			if stride==1 or inner:
				indices.append_array([corner,right,bottom,right,bottom+stride,bottom])
				continue
			var middle := corner+(width+1)*(stride/2)
			var start := corner
			var borders := [row==0,column+stride==cells,row+stride==cells,column==0]
			for side in 4:
				var advance: int = [1,width,-1,-width][side]
				if not borders[side]: advance *= stride
				for segment in (stride if borders[side] else 1):
					indices.append_array([middle,start,start+advance])
					start += advance
	return indices

func build_ground_patches():
	assert((GRID-1)%PATCH_CELLS==0)
	var is_gles3 := RenderingServer.get_current_rendering_method() == "gl_compatibility"
	ground_material.shader = preload("res://shaders/land_mobile.gdshader") if is_gles3 else preload("res://shaders/land.gdshader")
	ground_material.set_shader_parameter("grass_diff",preload("res://assets/terrain/grass_diff.jpg"))
	ground_material.set_shader_parameter("grass_nor",preload("res://assets/terrain/grass_nor.jpg"))
	ground_material.set_shader_parameter("cliff_diff",preload("res://assets/terrain/cliff_diff.jpg"))
	ground_material.set_shader_parameter("cliff_nor",preload("res://assets/terrain/cliff_nor.jpg"))
	ground_material.set_shader_parameter("sand_diff",preload("res://assets/terrain/sand_diff.jpg"))
	ground_material.set_shader_parameter("asphalt_diff",preload("res://assets/terrain/asphalt_diff.jpg"))
	ground_material.set_shader_parameter("snow_diff",preload("res://assets/terrain/snow_diff.jpg"))
	if not is_gles3:
		ground_material.set_shader_parameter("grass_arm",preload("res://assets/terrain/grass_arm.jpg"))
		ground_material.set_shader_parameter("cliff_arm",preload("res://assets/terrain/cliff_arm.jpg"))
		ground_material.set_shader_parameter("sand_nor",preload("res://assets/terrain/sand_nor.jpg"))
		ground_material.set_shader_parameter("sand_arm",preload("res://assets/terrain/sand_arm.jpg"))
		ground_material.set_shader_parameter("asphalt_nor",preload("res://assets/terrain/asphalt_nor.jpg"))
		ground_material.set_shader_parameter("asphalt_arm",preload("res://assets/terrain/asphalt_arm.jpg"))
		ground_material.set_shader_parameter("snow_nor",preload("res://assets/terrain/snow_nor.jpg"))
		ground_material.set_shader_parameter("snow_arm",preload("res://assets/terrain/snow_arm.jpg"))
	ground_material.set_shader_parameter("shade_half",HALF+STEP*.25)
	ground_material.set_shader_parameter("shade_span",SPAN+STEP*.5)
	ground_material.set_shader_parameter("map_id",map_id)
	# Mobile GLES3 builds compact 65x65 vertex buffers (sampling stride=2) -> cuts 75% dead vertices & VRAM!
	var v_step := 2 if is_gles3 else 1
	var eff_cells := PATCH_CELLS / v_step
	var width := eff_cells + 1
	var indices := ground_indices(1, eff_cells)
	var lods := {.10:ground_indices(2, eff_cells),.28:ground_indices(4, eff_cells)} if is_gles3 else {.12:ground_indices(2, eff_cells),.34:ground_indices(4, eff_cells),.85:ground_indices(8, eff_cells)}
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
			var max_h := -INF
			for row in width:
				for column in width:
					var gr := top + row * v_step
					var gc := left + column * v_step
					var source := gr * GRID + gc
					var local := row * width + column
					var hy := heights[source]
					max_h = maxf(max_h,hy)
					vertices[local] = Vector3(gc*STEP-HALF,hy,gr*STEP-HALF)
					var across := heights[maxi(0,source-1)]-heights[mini(last,source+1)]
					var along := heights[maxi(0,source-GRID)]-heights[mini(last,source+GRID)]
					normals[local] = Vector3(across,2.*STEP,along).normalized()
					roads[local] = lanes[source]
					distances[local] = Vector2(absf(lanes[source].x),0.)
			var ground := art.mesh_node(self,art.array_mesh(vertices,indices,normals,roads,distances,lods),ground_material)
			ground.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if is_gles3 else (GeometryInstance3D.SHADOW_CASTING_SETTING_ON if max_h>SEA else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)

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
	return maxf(rel.x,rel.y)<CITY_HALF

func road_distance(p: Vector2) -> float:
	if in_city(p):
		var a := (p-CITY+Vector2(55,55)).posmod(110.)-Vector2(55,55)
		return minf(absf(a.x),absf(a.y))-3.5
	var k := roundi((p.y+HALF)/STEP)*GRID+roundi((p.x+HALF)/STEP)
	return absf(lanes[clampi(k,0,lanes.size()-1)].x)

func surface_kind(p: Vector2, cur_y := -INF) -> int:
	# 0=Asphalt/Concrete, 1=Grass/Earth, 2=Sand/Desert, 3=Snow/Frost, 4=Water
	if cur_y > -1e5 and deck_height(p, cur_y) > height(p) + 0.5:
		for sk in SKY_ISLANDS:
			if p.distance_squared_to(sk.pos) <= float(sk.r) * float(sk.r):
				return 2 if map_id == MapId.DESERT else (3 if map_id == MapId.FROST else 1)
		return 0
	var h := height(p)
	if h < SEA + 0.35: return 4
	if in_city(p) or road_distance(p) < 7.8: return 0
	if map_id == MapId.DESERT: return 2
	if map_id == MapId.FROST: return 3
	if p.distance_to(Vector2(1240., 1070.)) < 680. or p.distance_to(Vector2(-2680., 2340.)) < 780.: return 2
	if h > 142.: return 3
	if h < SEA + 2.8: return 2
	return 1

func region(p: Vector2, cur_y := INF) -> String:
	for sk in SKY_ISLANDS:
		if p.distance_to(sk.pos) < float(sk.r) + 12. and cur_y >= float(sk.y) - 18.0: return String(sk.name)
	for isle in OUTER_ISLES:
		if p.distance_to(isle.pos) < float(isle.r) + 45.: return String(isle.name)
	if in_city(p): return "炽阳古城" if map_id == MapId.DESERT else ("霜镜要塞" if map_id == MapId.FROST else NAMES[3])
	if height(p)<SEA:
		if p.distance_to(Vector2(-420.,-20.))<285.: return "绿洲秘潭" if map_id == MapId.DESERT else ("极冰海湾" if map_id == MapId.FROST else "沉月水母湾")
		return "翡翠沙海" if map_id == MapId.DESERT else ("凛冬峡湾" if map_id == MapId.FROST else "镜蓝水域")
	if p.distance_to(SITES[5])<390.: return site_name(5)
	if p.distance_to(SITES[1])<480.: return site_name(1)
	if p.distance_to(SITES[2])<780.: return site_name(2)
	if p.distance_to(SITES[4])<720.: return site_name(4)
	if p.distance_to(START)<540.: return "沙海观景台" if map_id == MapId.DESERT else ("霜原瞭望台" if map_id == MapId.FROST else NAMES[0])
	if p.length()>1650.: return "沧溟外岛"
	return "炽阳沙原" if map_id == MapId.DESERT else ("霜雪冰原" if map_id == MapId.FROST else "沉云原野")

func make_map():
	var map_side := (GRID - 1) / 2 + 1
	var map := Image.create(map_side, map_side, false, Image.FORMAT_RGBA8)
	var low := Color("498c68")
	var high := Color("ced28a")
	var peak := Color("e4f2f8")
	var water := Color("1c6ea4")
	var town := Color("4f7496")
	if map_id == MapId.DESERT:
		low = Color("c99858")
		high = Color("ba6338")
		peak = Color("ebd1a6")
		water = Color("1f867b")
		town = Color("8c6852")
	elif map_id == MapId.FROST:
		low = Color("b6cde0")
		high = Color("dcebf5")
		peak = Color("f6fbff")
		water = Color("164d7d")
		town = Color("526d88")
	for mz in map_side:
		var z := mz * 2
		for mx in map_side:
			var x := mx * 2
			var i := z * GRID + x
			var p := Vector2(x * STEP - HALF, z * STEP - HALF)
			var h := heights[i]
			var col := low.lerp(high, smoothstep(0., 145., h)).lerp(peak, smoothstep(138., 215., h))
			var on_land := h >= SEA
			if not on_land:
				# Clean silky bathymetric sea gradient (true shoreline turquoise ring, ZERO deep-sea wave polka-dots!)
				var shore_t := smoothstep(0.6, 3.45, h)
				col = water.darkened(0.16).lerp(Color("3bc9d8"), shore_t * 0.45)
			elif in_city(p): col = town
			elif map_id == MapId.PACIFIC:
				var d_autumn := p.distance_to(Vector2(-840., 394.))
				if d_autumn < 760.:
					var w := sin(p.x * .012 + p.y * .009) * 56. + cos(p.y * .015 - p.x * .010) * 44.
					col = col.lerp(Color("c68542"), 1. - smoothstep(360., 710., d_autumn + w))
				var d_mesa := p.distance_to(Vector2(1240., 1070.))
				var d_sw := p.distance_to(Vector2(-2680., 2340.))
				if d_mesa < 900. or d_sw < 920.:
					var w := sin(p.x * .010 - p.y * .012) * 68. + cos(p.y * .013 + p.x * .008) * 52.
					var dm := minf(d_mesa, d_sw)
					col = col.lerp(Color("cc754e"), 1. - smoothstep(480., 840., dm + w))
				if p.distance_to(Vector2(260., 2960.)) < 680.:
					col = col.lerp(Color("e6a0b8"), 0.42 * (1. - smoothstep(260., 680., p.distance_to(Vector2(260., 2960.)))))
			if road_distance(p) < 10.5:
				col = Color("efe1b2")
			elif deck_height(p, 50.0) > -1e5:
				# Bake ground-level bridges/piers only; floating Sky Islands render as crisp vector rings on HUD!
				col = Color("e8dcb2")
			var shade_mul := clampf(1. + (heights[maxi(0, i - GRID * 2)] - h) * .032, .72, 1.24) if on_land else 1.0
			map.set_pixel(mx, mz, Color(col * shade_mul, 1.))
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
		var rel := p - at
		var dist := rel.length()
		var near_rel := rel * (maxf(0.0, dist - radius) / maxf(0.0001, dist))
		var rx := maxf(0.01, half_size.x)
		var ry := maxf(0.01, half_size.y)
		var d := sqrt((near_rel.x * near_rel.x) / (rx * rx) + (near_rel.y * near_rel.y) / (ry * ry))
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
	if radius <= 3.0:
		var cell := Vector2i((p/32.).floor())
		if obstacles.has(cell):
			for o: Obstacle in obstacles[cell]: high = maxf(high,o.surface(p,radius))
	else:
		var lo := Vector2i(((p - Vector2.ONE * radius) / 32.).floor())
		var hi := Vector2i(((p + Vector2.ONE * radius) / 32.).floor())
		for cx in range(lo.x, hi.x + 1):
			for cz in range(lo.y, hi.y + 1):
				var cell := Vector2i(cx, cz)
				if obstacles.has(cell):
					for o: Obstacle in obstacles[cell]: high = maxf(high, o.surface(p, radius))
	return high

func footing(p: Vector2, radius := 0.) -> float:
	return maxf(height(p),surface(p,radius))

func sky_cone_blocked(p: Vector2, y: float, radius: float) -> bool:
	if arena.visible: return false
	for d in sky_decks:
		if int(d.kind) != 0: continue
		var sy: float = float(d.y)
		var sr: float = float(d.r)
		var cone_bot := sy - sr * 1.24
		if y >= sy - 0.65 or y < cone_bot: continue
		var frac := clampf((y - cone_bot) / maxf(1.0, sr * 1.24), 0.06, 1.0)
		var rad_here := sr * frac + radius
		if p.distance_squared_to(d.at as Vector2) < rad_here * rad_here:
			return true
	return false

func blocked(p: Vector2, y: float, radius: float) -> bool:
	return maxf(absf(p.x),absf(p.y))>EDGE or surface(p,radius)>=y or sky_cone_blocked(p, y, radius)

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
			var slid := false
			for cx in range(cell.x - 1, cell.x + 2):
				for cz in range(cell.y - 1, cell.y + 2):
					var ckey := Vector2i(cx, cz)
					if not obstacles.has(ckey): continue
					for o: Obstacle in obstacles[ckey]:
						if o.rise<=0. or o.surface(next,radius)<y: continue
						var normal := o.at.direction_to(result)
						if normal.is_zero_approx(): continue
						var tangent := result+step.slide(normal)
						if not blocked(tangent,y,radius):
							next = tangent
							slid = true
							break
					if slid: break
				if slid: break
		if not blocked(next,y,radius): result = next
		elif not blocked(Vector2(next.x,result.y),y,radius): result.x = next.x
		elif not blocked(Vector2(result.x,next.y),y,radius): result.y = next.y
	return result
