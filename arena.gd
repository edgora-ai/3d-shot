extends Node3D

const Art = preload("res://art.gd")
enum Match { WAVES, TEAM, BOSS }
const NAMES = ["机群围攻", "小队对战", "首领决斗"]
const KEYS = [KEY_B, KEY_G, KEY_J]
const CENTER = Vector2(301,84)
const FLOOR = 69.
const RADIUS = 22.
const START = CENTER+Vector2(0,10)
const COVER = [Vector2(-7,-5),Vector2(7,-5),Vector2(-7,5),Vector2(7,5)]
const HALF = Vector2(1.9,1.46)
const TOP = 2.68
const WAVES = [[0,0,1],[0,1,0,1,0],[2,0,1]]
var match_id := Match.WAVES
var wave := 0
var elapsed := 0.
var interval := 0.
var paths := AStar2D.new()
var corners: Array[Vector2] = []

func _init():
	visible = false
	position = Vector3(CENTER.x,FLOOR,CENTER.y)

func build():
	var art := Art.new()
	var deck := CylinderMesh.new()
	deck.radial_segments = 96
	deck.top_radius = RADIUS+.7
	deck.bottom_radius = RADIUS-1.6
	deck.height = 2.
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shaders/deck.gdshader")
	art.mesh_node(self,deck,mat,Vector3.DOWN)
	for i in 48:
		var angle := TAU*i/48.
		var out := Vector3(sin(angle),0,cos(angle))
		var rot := Vector3(0,angle,0)
		var col := "67f9ff" if out.z>0. else "ff7448"
		var base := out*(RADIUS+.28)
		art.stamp("box",base,Vector3(2.82,.45,.68),"1a2b42",rot)
		art.stamp("box",base+Vector3.UP*.24,Vector3(2.68,.068,.27),col,rot,"",1.36)
		if i%4!=2: continue
		var post := out*(RADIUS+.8)
		art.stamp("hex",post+Vector3.UP*1.44,Vector3(1.1,4.7,1.1),"24405f",rot)
		art.stamp("hex",post+Vector3.UP*3.47,Vector3(1.23,.33,1.23),"fbde8b",rot)
		art.stamp("box",post+Vector3.UP*1.89-out*.54,Vector3(.15,2.84,.14),col,rot,"",2.)
		art.stamp("gem",post+Vector3.UP*4.63,Vector3(.65,1.52,.65),col,rot,"",1.85)
		art.stamp("tube",post+Vector3.UP*8.,Vector3(.037,9.,.037),col,rot,"",1.48)
	for offset in COVER:
		var base := Vector3(offset.x,0,offset.y)
		var col := "56e1ff" if offset.y>0 else "ff765d"
		art.stamp("box",base+Vector3.UP*TOP*.5,Vector3(HALF.x*2.,TOP,HALF.y*2.),"263b55")
		for y in [.19,TOP-.16]:
			art.stamp("box",base+Vector3.UP*y,Vector3(HALF.x*2.+.05,.12,HALF.y*2.+.05),col,Vector3.ZERO,"",1.38)
		for x in [-1.,1.]:
			for z in [-1.,1.]:
				var edge := Vector3((HALF.x-.21)*x,TOP*.5,(HALF.y-.21)*z)
				art.stamp("hex",base+edge,Vector3(.68,TOP,.68),"5b829a")
				art.stamp("box",base+Vector3(.24*x,1.34,z*(HALF.y+.01)),Vector3(.22,1.15,.047),col,Vector3(0,0,-x*.48),"",.97)
				corners.append(CENTER+offset+Vector2(x,z)*(HALF+Vector2.ONE*.88))
	art.flush(self)
	for i in corners.size(): connect_point(i,corners[i])

func roof(p: Vector2, radius: float) -> float:
	for at in COVER:
		var edge: Vector2 = (p-CENTER-at).abs()-HALF
		if maxf(edge.x,edge.y)<radius: return FLOOR+TOP
	return -INF

# The player can stand closer to cover than the wider robots.
func approach(p: Vector2) -> Vector2:
	var span := HALF+Vector2.ONE*.52
	for offset in COVER:
		var delta: Vector2 = p-CENTER-offset
		var inset := span-delta.abs()
		if minf(inset.x,inset.y)<=0.: continue
		if inset.x<inset.y: delta.x = span.x if delta.x>=0. else -span.x
		else: delta.y = span.y if delta.y>=0. else -span.y
		return CENTER+offset+delta
	return p

func line_clear(a: Vector2, b: Vector2) -> bool:
	var span := HALF+Vector2.ONE*.475
	var clear := true
	for at in COVER:
		var start: Vector2 = CENTER+at-span
		var box := AABB(Vector3(start.x,-1,start.y),Vector3(span.x,1.,span.y)*2.)
		clear = box.intersects_segment(Vector3(a.x,0,a.y),Vector3(b.x,0,b.y))==null
		if not clear: break
	return clear

func connect_point(id: int, p: Vector2):
	paths.add_point(id,p)
	for i in mini(id,corners.size()):
		if line_clear(p,corners[i]): paths.connect_points(id,i)

func route(a: Vector2, b: Vector2) -> Vector2:
	if line_clear(a,b): return b
	var start := corners.size()
	connect_point(start,a)
	connect_point(start+1,b)
	var path := paths.get_point_path(start,start+1)
	paths.remove_point(start+1)
	paths.remove_point(start)
	return path[1] if path.size()>1 else b

func reset(id: Match):
	if corners.is_empty(): build()
	match_id = id
	elapsed = 0.
	interval = 0.
	wave = 0
	visible = true

func spawn_wave(game: Node):
	var lineup: Array = WAVES[wave] if match_id==Match.WAVES else ([0,1,0] if match_id==Match.TEAM else [2])
	var points := [Vector2(.6,.5),Vector2(-4.,-2.),Vector2(4.,-2.8),Vector2(-11.,1.),Vector2(11.,1.)]
	wave += 1
	interval = 0.
	for i in lineup.size():
		var p: Vector2 = CENTER+points[i]
		if lineup[i]==2: p = CENTER+Vector2(0.,-3.)
		game.duel.spawn(-3,lineup[i],p)
		game.fx.pulse(game.world.point(p,.1),"ff6452",3.8)
	if match_id==Match.TEAM:
		for i in 2: game.duel.spawn(-3,i,CENTER+Vector2(-3.5+i*7.,8.),true)
	game.sound.play("gong",-11.,.87+wave*.1)

func tick(dt: float, game: Node):
	elapsed += dt
	if not game.duel.foes.is_empty(): return
	if match_id!=Match.WAVES or wave==WAVES.size():
		game.switch(game.Mode.WIN)
	elif interval<=0.:
		interval = 2.6
		game.duel.clear_shots()
		game.hp = minf(game.max_hp(),game.hp+32.)
		game.sound.play("orb",-11.)
	else:
		interval -= dt
		if interval<=0.: spawn_wave(game)
