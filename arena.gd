extends Node3D

const Art = preload("res://platform/render/art.gd")
const BUNKER_SCENE = preload("res://assets/props/arena_bunker_pro.glb")
const PYLON_SCENE = preload("res://assets/props/arena_pylon_pro.glb")
static var _team_glow_mats := {}

static func clear_caches():
	_team_glow_mats.clear()
enum Match { WAVES, TEAM, BOSS, DUO }
const NAMES = ["机群围攻", "小队对战", "首领决斗", "双人共鸣"]
const KEYS = [KEY_B, KEY_G, KEY_J]
const LEVELS = ["简单","普通","困难","专家"]
const TEMPOS = [.76,1.,1.16,1.34]
const HP_SCALES = [0.80, 1.0, 1.25, 1.55]
const REWARD_SCALES = [0.75, 1.0, 1.40, 1.85]
const SIZES = [3,5,10]
const CENTER = Vector2(301,84)
const FLOOR = 69.
const RADIUS = 22.
const START = CENTER+Vector2(0,10)
const COVER = [Vector2(-7,-5),Vector2(7,-5),Vector2(-7,5),Vector2(7,5)]
const HALF = Vector2(1.9,1.46)
const TOP = 2.68
const WAVES = [[0,0,1],[0,1,0,1,0],[2,0,1]]
const FORMATION = [Vector2(0,10),Vector2(-3.5,8),Vector2(3.5,8),Vector2(-11,8),Vector2(11,8),
	Vector2(-7,11),Vector2(7,11),Vector2(-14,6),Vector2(14,6),Vector2(-3.5,12.5)]
var difficulty := 1
var team_size := 3
var match_id := Match.WAVES
var wave := 0
var elapsed := 0.
var interval := 0.
var wave_dmg_mul := 1.0
var paths := AStar2D.new()
var corners: Array[Vector2] = []
var routes: Array[AABB] = []
var sight: Array[AABB] = []

func _init():
	visible = false
	position = Vector3(CENTER.x,FLOOR,CENTER.y)
	for offset in COVER:
		var base: Vector2 = CENTER+offset-HALF
		var bounds := AABB(Vector3(base.x,FLOOR,base.y),Vector3(HALF.x*2.,TOP,HALF.y*2.))
		routes.append(bounds.grow(.475))
		var margin := Vector3(.03,0.,.03)
		sight.append(AABB(bounds.position-margin,bounds.size+margin*2.))

func team_label() -> String:
	return "%d 对 %d" % [team_size,team_size]

func build():
	var art := Art.new()
	var deck := CylinderMesh.new()
	deck.radial_segments = 96
	deck.top_radius = RADIUS+.7
	deck.bottom_radius = RADIUS-1.6
	deck.height = 2.
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shaders/deck.gdshader")
	mat.set_shader_parameter("cover_offset",COVER[0].abs())
	mat.set_shader_parameter("cover_half",HALF)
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
		var post := out*(RADIUS-.25)
		var gmat := _get_team_glow_mat(col)
		var p_inst := PYLON_SCENE.instantiate() as Node3D
		p_inst.name = "ArenaPylonPro_%d" % i
		p_inst.position = post
		p_inst.rotation = rot
		for mn in p_inst.find_children("*", "MeshInstance3D", true, false):
			var mi := mn as MeshInstance3D
			if not mi or not mi.mesh: continue
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			for s in mi.mesh.get_surface_count():
				var sm := mi.mesh.surface_get_material(s)
				if sm is StandardMaterial3D and "teamglow" in sm.resource_name.to_lower():
					mi.set_surface_override_material(s, gmat)
		add_child(p_inst)
	var bi := 0
	for offset in COVER:
		var base := Vector3(offset.x,0,offset.y)
		var col := "56e1ff" if offset.y>0 else "ff765d"
		var bmat := _get_team_glow_mat(col)
		var b_inst := BUNKER_SCENE.instantiate() as Node3D
		b_inst.name = "ArenaBunkerPro_%d" % bi
		bi += 1
		b_inst.position = base
		for mn in b_inst.find_children("*", "MeshInstance3D", true, false):
			var mi := mn as MeshInstance3D
			if not mi or not mi.mesh: continue
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			for s in mi.mesh.get_surface_count():
				var sm := mi.mesh.surface_get_material(s)
				if sm is StandardMaterial3D and "teamglow" in sm.resource_name.to_lower():
					mi.set_surface_override_material(s, bmat)
		add_child(b_inst)
	# Esports-grade sleek glowing floor radial conduit lines & terminal nodes (complements deck.gdshader native rings, zero extra draw calls!)
	for ai in 4:
		var a := float(ai) * PI * 0.5 + PI * 0.25
		var col := "5ef4ff" if ai < 2 else "ff7e54"
		art.stamp("box", Vector3(sin(a) * 14.5, 0.025, cos(a) * 14.5), Vector3(0.10, 0.025, 8.6), col, Vector3(0., a, 0.), "", 1.55)
		art.stamp("hex", Vector3(sin(a) * 10.1, 0.04, cos(a) * 10.1), Vector3(0.42, 0.06, 0.42), col, Vector3(0., a, 0.), "", 1.9)
		art.stamp("hex", Vector3(sin(a) * 18.9, 0.04, cos(a) * 18.9), Vector3(0.42, 0.06, 0.42), col, Vector3(0., a, 0.), "", 1.9)
	art.flush(self)

static func _get_team_glow_mat(col_hex: String) -> StandardMaterial3D:
	if _team_glow_mats.has(col_hex):
		return _team_glow_mats[col_hex]
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(col_hex)
	m.metallic = 0.12; m.roughness = 0.14
	m.emission_enabled = true; m.emission = Color(col_hex); m.emission_energy_multiplier = 2.0
	_team_glow_mats[col_hex] = m
	return m

func build_routes():
	for offset in COVER:
		for horizontal in [-1.,1.]:
			for vertical in [-1.,1.]:
				corners.append(CENTER+offset+Vector2(horizontal,vertical)*(HALF+Vector2.ONE*.88))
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
	return segment_clear(Vector3(a.x,FLOOR,a.y),Vector3(b.x,FLOOR,b.y),routes)

func sight_clear(start: Vector3, end: Vector3) -> bool:
	return segment_clear(start,end,sight)

func segment_clear(start: Vector3, end: Vector3, boxes: Array[AABB]) -> bool:
	for box in boxes:
		if box.intersects_segment(start,end)!=null: return false
	return true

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

func reset(id: Match, visuals := true):
	if corners.is_empty():
		if visuals: build()
		build_routes()
	match_id = id
	elapsed = 0.
	interval = 0.
	wave = 0
	wave_dmg_mul = 1.0
	visible = true

func spawn_wave(game: Node):
	var lineup: Array = WAVES[wave] if match_id==Match.WAVES else [2]
	var points := [Vector2(.6,.5),Vector2(-4.,-2.),Vector2(4.,-2.8),Vector2(-11.,1.),Vector2(11.,1.)]
	if match_id==Match.TEAM:
		lineup = []
		if team_size>3: points.clear()
		for index in team_size:
			lineup.append(1 if index%3==2 else index%3)
			if team_size>3: points.append(FORMATION[index]*Vector2(1,-1))
			if index>0: game.duel.spawn(-3,int(index%3!=1),CENTER+FORMATION[index],true,index%3==0)
	wave += 1
	interval = 0.
	var hp_sc: float = float(HP_SCALES[clampi(difficulty, 0, HP_SCALES.size() - 1)])
	for i in lineup.size():
		var p: Vector2 = CENTER+points[i]
		if lineup[i]==2: p = CENTER+Vector2(0.,-3.)
		if match_id != Match.TEAM and p.distance_to(game.pos) < 8.8:
			var away: Vector2 = CENTER - game.pos
			away = away.normalized() if away.length_squared() > 0.25 else Vector2(0.0, -1.0)
			var spread := (float(i) - float(lineup.size() - 1) * 0.5) * 0.34
			p = approach(CENTER + away.rotated(spread) * (RADIUS - 5.5))
		var spawned = game.duel.spawn(-3,lineup[i],p,false,match_id==Match.TEAM and i%3==2)
		if spawned != null:
			if spawned.kind == 0 and ((match_id == Match.WAVES and (wave >= 2 or i >= 1)) or (match_id == Match.TEAM and i >= 1)):
				spawned.apply_variant(1 + ((wave + i) % 3))
			spawned.max_hp = roundf(spawned.max_hp * hp_sc)
			spawned.hp = spawned.max_hp
		game.fx.pulse(game.world.point(p,.1),"ff6452",4.6)
		game.fx.burst(game.world.point(p, 1.0), "ff9e58", 10, 1.0)
	game.sound.play("gong",-11.,.87+wave*.1)
	if match_id == Match.WAVES:
		var w_msg := "终局第 3 波 · 垂星守卫长降临!" if wave == WAVES.size() else ("第 %d / %d 波 · 机群来袭!" % [wave, WAVES.size()])
		game.stunt_toast = w_msg; game.stunt_toast_time = 2.4; game.stunt_toast_col = Color("ff9e58" if wave == WAVES.size() else "6ef8ff")
	elif match_id == Match.BOSS:
		game.stunt_toast = "首领决斗 · 三阶段垂星之主降临!"; game.stunt_toast_time = 2.6; game.stunt_toast_col = Color("ffdc86")
	elif match_id == Match.TEAM:
		game.stunt_toast = "%s 小队对战开始!" % team_label(); game.stunt_toast_time = 2.2; game.stunt_toast_col = Color("5ef6ff")

func tick(dt: float, game: Node):
	elapsed += dt
	if not game.duel.foes.is_empty(): return
	if match_id!=Match.WAVES or wave==WAVES.size():
		if game.progress and not game.headless_test:
			var base_cr := 180 if match_id == Match.BOSS else (150 if match_id == Match.WAVES else 130)
			var rw := roundi(float(base_cr) * float(REWARD_SCALES[clampi(difficulty, 0, REWARD_SCALES.size() - 1)]))
			game.award_credits(rw, "竞技场凯旋 [%s]" % LEVELS[clampi(difficulty, 0, LEVELS.size() - 1)], true, Color("ffdc86"), true)
			if match_id == Match.WAVES:
				game.progress.arena_best_wave = maxi(int(game.progress.arena_best_wave), wave)
			elif match_id == Match.BOSS and (float(game.progress.boss_best_time) <= 0.01 or elapsed < float(game.progress.boss_best_time)):
				game.progress.boss_best_time = elapsed
			game.save()
		game.switch(game.Mode.WIN)
	elif interval<=0.:
		interval = 2.6
		game.duel.clear_shots()
		game.hp = minf(game.max_hp(),game.hp+36.)
		game.stamina = 100.
		if game.duel: game.duel.wind = minf(100., game.duel.wind + 55.)
		# Between-wave tactical surge buff so each wave feels stronger & more kinetic!
		wave_dmg_mul = minf(1.45, wave_dmg_mul + 0.18)
		game.stunt_toast = "波次补给 · 火力增幅 ×%.2f · 全额体能恢复!" % wave_dmg_mul
		game.stunt_toast_time = 2.2; game.stunt_toast_col = Color("64ffda")
		game.sound.play("orb",-11.)
	else:
		interval -= dt
		if interval<=0.: spawn_wave(game)
