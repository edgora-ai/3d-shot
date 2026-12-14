extends Control

const Island = preload("res://island.gd")
const Avatar = preload("res://avatar.gd")
const Arena = preload("res://arena.gd")
const INK = Color("102638")
const MILK = Color("fff7dc")
const MINT = Color("84ffeb")
const GOLD = Color("ffdc86")
const RED = Color("d64255")
const BLUE = Color("259ed6")
const AMBER = Color("bc8a0c")
const WHITE = Color.WHITE
var game: Node
var ui := SystemFont.new()
var serif := SystemFont.new()
var letters := SystemFont.new()
var veil: GradientTexture2D
var shade: GradientTexture2D
var vignette: GradientTexture2D
var center := Vector2.ZERO
var animation := 0.

func _ready():
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.font_names = PackedStringArray(["PingFang SC","Hiragino Sans GB","Microsoft YaHei","Noto Sans CJK SC"])
	ui.font_weight = 600
	serif.font_names = PackedStringArray(["Songti SC","STSong","Kaiti SC","SimSun","Noto Serif CJK SC"])
	serif.font_weight = 800
	letters.font_names = PackedStringArray(["Avenir Next","Helvetica Neue","DejaVu Sans"])
	letters.font_weight = 700
	veil = gradient(Color("061a30bc"),Color("09183000"),Vector2(.02,0.),Vector2(.50,0.))
	shade = gradient(Color("071427a1"),Color("07142700"),Vector2.ZERO,Vector2(0.,1.))
	vignette = gradient(Color("ff290900"),Color("ff2909ff"),Vector2(.5,.5),Vector2(.5,1.12))
	vignette.fill = GradientTexture2D.FILL_RADIAL

func gradient(a: Color, b: Color, start: Vector2, end: Vector2) -> GradientTexture2D:
	var texture := GradientTexture2D.new()
	texture.gradient = Gradient.new()
	texture.gradient.colors = PackedColorArray([a,b])
	texture.fill_from = start
	texture.fill_to = end
	return texture

func text(s: String, at: Vector2, px: int, color := MILK, align := 0, font: Font = null, outline := 4):
	if font==null: font = ui
	var width := font.get_string_size(s,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x
	var p := (at-Vector2(width*align*.5,0)).round()
	if outline>0: draw_string_outline(font,p,s,HORIZONTAL_ALIGNMENT_LEFT,-1,px,outline,Color(.015,.062,.13,color.a*.81))
	draw_string(font,p,s,HORIZONTAL_ALIGNMENT_LEFT,-1,px,color)

func stroke(a: Vector2, b: Vector2, c: Color, w := 1.5):
	draw_line(a,b,c,w,true)

func diamond(p: Vector2, r: float, c: Color, filled := true):
	var v := PackedVector2Array([p+Vector2.UP*r,p+Vector2.RIGHT*r*.77,p+Vector2.DOWN*r,p+Vector2.LEFT*r*.77,p+Vector2.UP*r])
	if filled: draw_colored_polygon(v,c)
	else: draw_polyline(v,c,1.77,true)

func emblem(p: Vector2, radius: float):
	for i in 2:
		var s := 1. if i==0 else -1.
		for j in 3:
			var b := p+Vector2(s*(.17+j*.054),.56-j*.27)*radius
			var feather := PackedVector2Array([b,b+Vector2(s*.087,-.235)*radius,b+Vector2(s*(.63+j*.146),-.36-j*.16)*radius,b+Vector2(s*.42,-.088)*radius])
			draw_colored_polygon(feather,MILK)
	diamond(p,radius*.95,GOLD,false)
	diamond(p,radius*.51,GOLD)
	draw_arc(p,radius*.92,.51,2.63,40,GOLD,1.64,true)

func _draw():
	if game==null or not is_instance_valid(game.world): return
	center = size*.5
	animation = Time.get_ticks_msec()*.001
	match game.mode:
		game.Mode.TITLE: title()
		game.Mode.PLAY:
			if not game.hide_ui: gameplay()
		game.Mode.MAP: chart()
		game.Mode.PAUSE: pause_menu()
		game.Mode.DOWN,game.Mode.WIN: ending()

func battle_rect(id: int) -> Rect2:
	return Rect2(size.x*.061+4.,size.y*.65+id*53.,388.,47.)

func title():
	draw_texture_rect(veil,Rect2(Vector2.ZERO,size),false)
	var p := Vector2(size.x*.061,size.y*.255)
	emblem(p+Vector2(38,-54),29.)
	stroke(p+Vector2(94,-52),p+Vector2(344,-52),Color(GOLD,.7))
	diamond(p+Vector2(352,-52),5.,GOLD)
	text("风屿行者",p+Vector2(-2,51),85,MILK,0,serif,3)
	text("S   K   Y   W   A   K   E",p+Vector2(8,92),24,GOLD,0,letters,2)
	var y := size.y*.51
	var x := p.x+9.
	var pulse := .75+.25*sin(animation*3.2)
	diamond(Vector2(x+8,y-7),12.,Color(GOLD,pulse),false)
	diamond(Vector2(x+8,y-7),5.,GOLD)
	text("继续旅途" if game.progress.lit.size()>0 else "自由探索",Vector2(x+34,y),28,MILK,0,serif)
	text("ENTER",Vector2(x+380,y-1),17,GOLD,2,letters)
	text("机器人对战",Vector2(x,size.y*.65-19),18,GOLD)
	stroke(Vector2(x+108,size.y*.65-25),Vector2(x+379,size.y*.65-25),Color(GOLD,.7))
	for i in Arena.KEYS.size():
		var rect := battle_rect(i)
		var hovered := rect.has_point(get_local_mouse_position())
		var base := rect.position+Vector2(23,31)
		draw_rect(rect,Color(INK,.9 if hovered else .63))
		if hovered: draw_rect(rect,GOLD,false,1.5)
		diamond(base-Vector2(0,7),19.,MINT if hovered else GOLD,false)
		text(OS.get_keycode_string(Arena.KEYS[i]),base,16,MILK,1,letters,0)
		text(Arena.NAMES[i],base+Vector2(32,0),21,MILK,0,ui,0)
		text(["三波生存","3 对 3","单人挑战"][i],base+Vector2(344,-1),16,Color(MILK,.9),2,ui,0)
	var footer := "L   "+("流畅" if game.performance_mode else "清晰")+"     F11   全屏"
	var fw := ui.get_string_size(footer,HORIZONTAL_ALIGNMENT_LEFT,-1,16).x
	draw_rect(Rect2(Vector2(size.x-fw-62,size.y-61),Vector2(fw+36,32)),Color(INK,.62))
	text(footer,Vector2(size.x-44,size.y-39),16,MILK,2)

func heart(p: Vector2, scale: float, col: Color):
	var poly := PackedVector2Array()
	for v in [Vector2(0,-.44),Vector2(.35,-.84),Vector2(.76,-.79),Vector2(1.,-.42),Vector2(.92,.08),Vector2(0.,1.),Vector2(-.92,.08),Vector2(-1.,-.42),Vector2(-.76,-.79),Vector2(-.35,-.84)]: poly.append(p+v*scale)
	draw_colored_polygon(poly,col)

func bar(p: Vector2, wide: float, ratio: float, col: Color, h := 6.):
	stroke(p,p+Vector2.RIGHT*wide,Color(INK,.94),h+4.)
	if ratio>.002: stroke(p,p+Vector2.RIGHT*wide*clampf(ratio,0.,1.),col,h)

func gameplay():
	draw_texture_rect(shade,Rect2(0,0,size.x,204),false)
	if game.red_edge>0.: draw_texture_rect(vignette,Rect2(Vector2.ZERO,size),false,Color(WHITE,game.red_edge*1.4))
	var hp_ratio: float = game.hp/game.max_hp()
	for i in 6:
		var p := Vector2(54+i*29,51)
		heart(p,14.,Color(INK,.92))
		heart(p,11.75,Color("653645"))
		var amount := clampf(hp_ratio*6.-i,0.,1.)
		if amount>0.:
			heart(p,11.71*sqrt(amount),RED)
			stroke(p+Vector2(-6,-4),p+Vector2(-4,-6),Color("ffb8a1"),2.45)
	text(str(ceili(game.hp)),Vector2(224,58),17,WHITE,0,letters)
	bar(Vector2(43,79),167.,game.stamina/100.,GOLD if game.exhausted else MINT,4.)
	if game.arena.visible:
		text("击破  %02d" % game.duel.defeated,Vector2(44,113),17,MILK)
	else:
		diamond(Vector2(49,107),8.,Color(INK,.94))
		diamond(Vector2(49,107),5.,MINT)
		text("%02d / 24" % game.progress.shards.size(),Vector2(67,113),16,MILK,0,letters)
	if not game.driving:
		var wind: float = game.duel.wind
		var p := Vector2(59.,156.)
		draw_circle(p,19.,Color(INK,.82))
		draw_arc(p,18.,-PI*.5,TAU*wind*.01-PI*.5,42,GOLD,2.5,true)
		text("F",p+Vector2(0,6),18,WHITE,1,letters,0)
		text("天风破" if wind>=100. else "%d%%" % floori(wind),p+Vector2(32,6),17,GOLD)
	var speed: float = (1. if game.car.boosting else 0.) if game.driving else maxf(game.dodge*4.,game.duel.tempest)
	if speed>.01: rush(speed)
	compass()
	objective()
	var anchor := Vector2(size.x-132,size.y-139)
	radar(anchor)
	weapon()
	if game.aim or game.fire or game.duel.charge>0. or game.duel.hit_mark>0. or game.arena.visible: crosshair()
	world_labels()
	var hint := ""
	if game.arena.visible:
		if game.arena.interval>0.: hint = "补给完成   ·   下一波 %d" % ceili(game.arena.interval)
		elif game.arena.elapsed<6.: hint = "左键  攻击    右键  瞄准    Q  闪避    F  天风破"
	elif game.driving: hint = "空格  漂移     Shift  加速     C  换色     R  "+("退赛" if game.racing else "环岛赛")+"     E  下车"
	elif game.can_light()>=0: hint = "E    点亮风塔"
	elif game.car.position.distance_to(game.hero.position)<9.5: hint = "E    驾驶赤隼"
	elif game.gliding: hint = "松开空格  ·  收起风翼"
	elif game.clock<18. and not game.duel.danger: hint = "按住空格滑翔     V  召唤赤隼     F1  操作说明"
	if not hint.is_empty():
		var w := ui.get_string_size(hint,HORIZONTAL_ALIGNMENT_LEFT,-1,18).x
		var root := Vector2(center.x,size.y-82)
		draw_rect(Rect2(root-Vector2(w*.5+24,25),Vector2(w+48,40)),Color(INK,.71))
		diamond(root-Vector2(w*.5+24,6),5.,GOLD)
		diamond(root+Vector2(w*.5+24,-6),5.,GOLD)
		text(hint,root,18,MILK,1)
	if game.notice_time>0.:
		text(game.notice,Vector2(center.x,size.y*.73),21,Color(GOLD,minf(1.,game.notice_time*2.)),1)
	elif game.region_time>0. and not game.duel.danger and not game.racing:
		var alpha := minf(1.,game.region_time*1.33)
		var p := Vector2(center.x,size.y*.212)
		text(game.region,p,39,Color(MILK,alpha),1,serif)
		stroke(p+Vector2(-85,16),p+Vector2(85,16),Color(GOLD,alpha))
		diamond(p+Vector2(0,16),6.,Color(GOLD,alpha))
	if game.duel.streak>1:
		text("%d   连击" % game.duel.streak,Vector2(52,size.y*.43),30,GOLD,0,serif)

func rush(strength: float):
	for i in 48:
		var angle := i*2.39996
		var v := Vector2.from_angle(angle)*center
		var t := fposmod(animation*2.4+i*.378,1.)
		var a := center+v*(.68+t*.61)
		var b := a+v*(.085+.044*cos(i))
		var alpha := strength*sin(t*PI)*.53
		draw_colored_polygon(PackedVector2Array([a,b+v.orthogonal()*.0026,b-v.orthogonal()*.0026]),Color(MINT if i%3==0 else MILK,alpha))

func compass():
	var label := ["N","E","S","W"]
	var base := Vector2(center.x,47)
	for i in 32:
		var angle := wrapf(i*PI/16.+game.yaw,-PI,PI)
		if absf(angle)>1.34: continue
		var p := base+Vector2.RIGHT*angle*165.
		var col := Color(MILK,1.-smoothstep(.79,1.35,absf(angle)))
		if i%8==0: text(label[i/8],p+Vector2.DOWN*5.,17,col,1,letters,3)
		else: stroke(p,p+Vector2.UP*(8. if i%4==0 else 4.),col,1.7)
	var target: Vector2 = game.target()
	if not target.is_finite(): return
	var offset: Vector2 = target-game.pos
	var angle := wrapf(atan2(offset.x,-offset.y)+game.yaw,-PI,PI)
	var p := base+Vector2(clampf(angle,-1.32,1.32)*165.,22.)
	diamond(p,11.,INK)
	diamond(p,8.,GOLD)
	if absf(angle)>1.32: text("‹" if angle<0. else "›",p+Vector2(signf(angle)*17.,6.),22,GOLD,1,letters)
	text("%d m" % roundi(offset.length()),p+Vector2.DOWN*28.,16,WHITE,1,letters)

func objective():
	var p := Vector2(size.x-51.,56.)
	if game.arena.visible:
		var arena: Arena = game.arena
		var title: String = Arena.NAMES[arena.match_id]
		if arena.match_id==Arena.Match.WAVES: title += "   %d / %d" % [arena.wave,Arena.WAVES.size()]
		text(title,p,24,MILK,2,serif)
		var team := arena.match_id==Arena.Match.TEAM
		var enemy := p+Vector2(-53. if not team else -158.,33.)
		draw_circle(enemy+Vector2(-15,-7),8.,INK)
		draw_circle(enemy+Vector2(-15,-7),5.,RED)
		text("对手  %d" % game.duel.foes.size(),enemy,18,MILK)
		if team:
			diamond(p+Vector2(-68,26),10.,INK)
			diamond(p+Vector2(-68,26),7.,BLUE)
			text("队友  %d" % game.duel.allies.size(),p+Vector2(-53,33),18,MILK)
		text("Tab   返回探索",p+Vector2.DOWN*64.,16,GOLD,2)
		return
	if game.racing:
		text("环岛计时赛    %02d / 30" % game.gate,p,22,GOLD,2)
		text("%02d : %05.2f" % [int(game.lap_time/60.),fmod(game.lap_time,60.)],p+Vector2.DOWN*41.,32,WHITE,2,letters)
		return
	text("风塔共鸣   %d / 6" % game.progress.lit.size(),p,23,MILK,2,serif)
	diamond(p+Vector2(20,-8),11.,GOLD,false)
	diamond(p+Vector2(20,-8),5.,GOLD)
	var line := "自由探索  ·  追寻遗落的风晶"
	if game.pin.is_finite(): line = "前往标记地点"
	elif game.goal>=0:
		var left: int = game.duel.remaining(game.goal)
		line = Island.NAMES[game.goal]+("  ·  击退守卫  ×%d" % left if left>0 else "  ·  点亮风塔")
	text(line,p+Vector2.DOWN*32.,18,GOLD,2)
	text("B   机器人对战     M   地图     F1   帮助",p+Vector2.DOWN*63.,15,Color(MILK,.91),2)

func radar(p: Vector2):
	var radius := 83.
	var distance := 159. if not game.driving else 260.
	draw_circle(p,radius+9.,Color(INK,.89),true,-1.,true)
	if game.arena.visible:
		var factor := radius/Arena.RADIUS
		draw_arc(p,radius,0.,TAU,90,MILK,1.7,true)
		for cover in Arena.COVER:
			draw_rect(Rect2(p+(cover-Arena.HALF)*factor,Arena.HALF*2.*factor),Color(MILK,.29))
		for foe in game.duel.foes:
			var dot: Vector2 = p+(foe.flat()-Arena.CENTER)*factor
			draw_circle(dot,7.,INK)
			draw_circle(dot,5.,RED)
		for mate in game.duel.allies:
			var dot: Vector2 = p+(mate.flat()-Arena.CENTER)*factor
			diamond(dot,10.,INK)
			diamond(dot,7.,BLUE)
		arrow(p+(game.pos-Arena.CENTER)*factor,game.yaw)
		text("%02d : %05.2f" % [int(game.arena.elapsed/60.),fmod(game.arena.elapsed,60.)],p+Vector2.DOWN*118.,17,MILK,1,letters)
		return
	var circle := PackedVector2Array()
	var uvs := PackedVector2Array()
	for i in 72:
		var dir := Vector2.from_angle(TAU*i/72.)
		circle.append(p+dir*radius)
		uvs.append((game.pos+dir*distance)/2560.+Vector2(.5,.5))
	draw_polygon(circle,PackedColorArray([Color(.9,.94,.91,.94)]),uvs,game.world.map_texture)
	draw_arc(p,radius+4.,0.,TAU,90,Color(MILK,.77),1.7,true)
	for i in 24:
		var v := Vector2.from_angle(i*TAU/24.)
		stroke(p+v*(radius-1.),p+v*(radius+(5. if i%6==0 else 2.)),MILK,1.25)
	text("N",p+Vector2.UP*(radius+11.),17,GOLD,1,letters)
	for foe in game.duel.foes:
		var offset: Vector2 = foe.flat()-game.pos
		if offset.length()>distance: continue
		var dot := p+offset*radius/distance
		draw_circle(dot,5.4,INK)
		draw_circle(dot,3.78,RED)
	for shard in game.shards:
		if not shard.visible: continue
		var offset: Vector2 = Vector2(shard.position.x,shard.position.z)-game.pos
		if offset.length()<distance: diamond(p+offset*radius/distance,4.,MINT)
	if not game.driving:
		var car: Vector2 = game.car.flat()-game.pos
		if car.length()<distance and car.length()>16.:
			var dot := p+car*radius/distance
			draw_rect(Rect2(dot-Vector2(5,4),Vector2(10,8)),WHITE)
	var target: Vector2 = game.target()
	if target.is_finite(): marker(p+((target-game.pos)*radius/distance).limit_length(radius-4.),false)
	arrow(p,game.yaw)
	var hour: float = game.world.hour
	text("%02d : %02d" % [floori(hour),int(fmod(hour,1.)*60.)],p+Vector2(0.,118.),17,WHITE,1,letters)

func arrow(p: Vector2, yaw: float):
	var dir := Vector2.UP.rotated(-yaw)
	var side := dir.orthogonal()
	for i in 2:
		var r := 12.-i*2.
		draw_colored_polygon(PackedVector2Array([p+dir*r*1.42,p-dir*r+side*r*.93,p-dir*r*.58,p-dir*r-side*r*.93]),INK if i==0 else WHITE)
	diamond(p,5.,BLUE)

func marker(p: Vector2, lit: bool):
	diamond(p,12.,INK)
	diamond(p,9.,MINT if lit else GOLD)
	diamond(p,5.,BLUE if lit else AMBER)
	if lit: draw_arc(p,15.,0.,TAU,24,MINT,1.6,true)

func weapon():
	var p := Vector2(82.,size.y-87.)
	if game.driving:
		text("%03d" % roundi(absf(game.car.speed)*3.6),p+Vector2(-36,-16),61,WHITE,0,letters)
		text("KM/H",p+Vector2(92,-19),17,GOLD,0,letters)
		bar(p+Vector2(-32,4),168.,game.car.juice/100.,MINT)
		text("赤隼   /   "+("漂移" if game.car.drifting else ("超频" if game.car.boosting else "巡航")),p+Vector2(-34,39),17,MILK)
		return
	var id: int = game.hero.selected
	var c := Color(Avatar.COLORS[id])
	draw_circle(p,40.,Color(INK,.71),true,-1.,true)
	draw_arc(p,36.,-PI*.5,1.5*PI-TAU*game.duel.cooldown/1.25,52,c,2.23,true)
	if id==0:
		stroke(p+Vector2(-16,19),p+Vector2(16,-19),MILK,4.)
		stroke(p+Vector2(-16,1),p+Vector2(0,15),GOLD,3.)
		stroke(p+Vector2(-5,9),p+Vector2(16,-19),c,2.)
	elif id==1:
		draw_arc(p-Vector2(8,0),23.,-1.31,1.31,20,GOLD,3.,true)
		stroke(p+Vector2(-2,-22),p+Vector2(-2,22),MILK)
		stroke(p+Vector2(-18,0),p+Vector2(21,0),MILK,3.)
	elif id==2:
		for i in 4: stroke(p+Vector2(i*8-12,-14),p+Vector2(i*8-12,3),MILK,6.)
		stroke(p+Vector2(-13,10),p+Vector2(14,10),c,6.)
	else:
		for i in range(id-2): stroke(p+Vector2(-19,5+i*5),p+Vector2(21,-17+i*5),c,3.)
		diamond(p+Vector2(-12,11),9.,MILK)
	text(Avatar.NAMES[id],p+Vector2(57,-2),25,MILK,0,serif)
	for i in 6: diamond(p+Vector2(65+i*19,21),6.8 if i==id else 4.65,c if i==id else Color(INK,.81))
	text("1 – 6   切换     /     "+Avatar.TYPES[id],p+Vector2(-34,59),15,MILK)

func crosshair():
	var gap: float = 7.+game.duel.cooldown*12.
	draw_circle(center,3.,Color(INK,.74))
	draw_circle(center,1.8,WHITE)
	for i in 4:
		var d := Vector2.from_angle(i*PI*.5)
		stroke(center+d*gap,center+d*(gap+7.),Color(INK,.56),3.75)
		stroke(center+d*gap,center+d*(gap+7.),WHITE,1.89)
		if game.duel.hit_mark>0.:
			d = d.rotated(PI*.25)
			stroke(center+d*9.,center+d*18.,GOLD,2.28)
	if game.duel.charge>0.: draw_arc(center,23.,-PI*.5,TAU*game.duel.charge-PI*.5,46,GOLD,2.5,true)

func world_labels():
	var cam: Camera3D = game.camera
	var blocked := Rect2()
	if game.hero.visible:
		var feet := cam.unproject_position(game.hero.position)
		var crown := cam.unproject_position(game.hero.position+Vector3.UP*2.)
		blocked = Rect2(crown,feet-crown).abs().grow_individual(size.y*.067,12.,size.y*.067,12.)
	var used: Array[Rect2] = []
	for foe in game.duel.foes+game.duel.allies:
		if not foe.visible or foe.flat().distance_to(game.pos)>47.: continue
		var at: Vector3 = foe.position+Vector3.UP*2.66*foe.scale.y
		if cam.is_position_behind(at): continue
		var p := cam.unproject_position(at)
		if not Rect2(Vector2.ZERO,size).has_point(p): continue
		var half := 58. if foe.kind==2 else 28.
		var label := ""
		if foe.ally: label = "队友"
		elif foe.windup>0.: label = "!"
		elif foe.kind==2: label = "垂星之主"
		elif game.arena.visible or foe.site==-2: label = "巡刃机" if foe.kind==0 else "浮游机"
		var box := Rect2(p-Vector2(half+5.,30.),Vector2(half*2.+10.,36.))
		if blocked.intersects(box):
			if not foe.alert: continue
			box.position.x = blocked.end.x+3. if p.x>blocked.get_center().x else blocked.position.x-box.size.x-3.
		for prev in used:
			if box.intersects(prev): box.position.y = prev.position.y-box.size.y-2.
		used.append(box)
		p = Vector2(box.get_center().x,box.position.y+30.)
		if not label.is_empty():
			draw_rect(Rect2(box.position,Vector2(box.size.x,27)),Color(INK,.73))
			var warning := label=="!"
			text(label,p+Vector2.UP*10.,20 if warning else 15,GOLD if warning or foe.kind==2 else MILK,1,letters if warning else ui,0)
		bar(p-Vector2(half,0),half*2.,foe.hp/foe.max_hp,BLUE if foe.ally else RED,4.)
	for n in game.fx.numbers:
		if not cam.is_position_behind(n.at):
			var offset := Vector2(39.+n.age*47.,-8.)
			text(n.text,cam.unproject_position(n.at)+offset,24,Color(n.color,1.-smoothstep(.39,.72,n.age)),1,letters)

func map_rect() -> Rect2:
	var width := minf(size.y-138.,size.x*.64)
	return Rect2(size.x*.635-width*.5,center.y-width*.5,width,width)

func on_map(pos: Vector2) -> Vector2:
	var rect := map_rect()
	return rect.get_center()+pos*rect.size.x/2560.

func pick(mouse: Vector2):
	var rect := map_rect()
	if not rect.has_point(mouse): return
	var closest := -1
	var distance := mouse.distance_to(on_map(Island.START))
	for id in Island.SITES.size():
		var d := mouse.distance_to(on_map(Island.SITES[id]))
		if d<distance:
			closest = id
			distance = d
	if distance<17.:
		if closest<0 or closest in game.progress.lit: game.travel(closest)
		else:
			game.pin = Island.SITES[closest]
			game.switch(game.Mode.PLAY)
		return
	game.pin = ((mouse-rect.get_center())*2560./rect.size.x).clamp(Vector2.ONE*-Island.EDGE,Vector2.ONE*Island.EDGE)
	game.switch(game.Mode.PLAY)

func chart():
	draw_rect(Rect2(Vector2.ZERO,size),Color("071b29ea"))
	var root := Vector2(size.x*.055,center.y-249.)
	text("风屿全境",root,40,MILK,0,serif,0)
	text("S K Y W A K E   /   A T L A S",root+Vector2(2,36),15,GOLD,0,letters,0)
	var rows := ["启程地 · 点击返回","已共鸣 · 点击传送","待点亮 · 点击追踪","风晶 · 永久强化","环岛赛道 · 4.32 km"]
	for i in rows.size():
		var at := root+Vector2(15.,104.+i*42.)
		if i==0: draw_circle(at,7.,WHITE)
		elif i in [1,2]: marker(at,i==1)
		elif i==3: diamond(at,6.,MINT)
		else: stroke(at-Vector2(9,0),at+Vector2(9,0),GOLD,3.)
		text(rows[i],at+Vector2(29,6),18,MILK,0,ui,0)
	text("个人最佳   "+("%.2f 秒" % game.progress.best if game.progress.best>0. else "未完赛"),root+Vector2(0,331),17,GOLD)
	text("左键标记地点  ·  右键清除",root+Vector2(0,431),16,MILK)
	text("M  /  Esc    返回",root+Vector2(0,474),18,MINT)
	var rect := map_rect()
	draw_texture_rect(game.world.map_texture,rect,false)
	draw_rect(rect,Color(GOLD,.87),false,2.,true)
	for s in game.shards:
		if s.visible: diamond(on_map(Vector2(s.position.x,s.position.z)),4.7,MINT)
	for i in Island.SITES.size():
		var p := on_map(Island.SITES[i])
		marker(p,i in game.progress.lit)
		var hovered := get_local_mouse_position().distance_to(p)<18.
		text(Island.NAMES[i],p+Vector2(0,-21),21 if hovered else 17,GOLD if hovered else WHITE,1)
		if hovered: text("传送" if i in game.progress.lit else "追踪",p+Vector2(0,39),15,MILK,1)
	draw_circle(on_map(Island.START),7.,WHITE)
	if game.pin.is_finite(): diamond(on_map(game.pin),17.,GOLD,false)
	arrow(on_map(game.pos),game.yaw)
	text("N",Vector2(rect.end.x-24.,rect.position.y+33.),21,MILK,1,letters)
	var b := rect.end-Vector2(157,28)
	stroke(b,b+Vector2.RIGHT*rect.size.x/5.12,WHITE,3.)
	text("500 m",b+Vector2(0,-12),14,MILK,0,letters)

func pause_menu():
	draw_rect(Rect2(Vector2.ZERO,size),Color("071826dc"))
	emblem(center+Vector2(0,-257),32.)
	text("旅 途 小 憩",center+Vector2(0,-168),47,MILK,1,serif)
	var left := [["WASD","移动 / 驾驶"],["Shift","疾跑 / 车辆加速"],["空格","跳跃 · 按住滑翔 / 漂移"],["Q / F","瞬步闪避 / 天风破升空"],["左键","攻击 · 长按蓄弓，松开发射"],["右键","瞄准"],["1 – 6 / 滚轮","切换装备"]]
	var right := [["V / E","召车 / 上下车 · 点亮风塔"],["C / R","换车色 / 开始或退出计时赛"],["M","地图 · 标记与传送"],["T / H","时光流转 / 隐藏界面"],["N / F11","音效与音乐 / 全屏"],["− / +","视角灵敏度  %d" % roundi(game.sensitivity*4000.)],["X","退出游戏"]]
	if game.arena.visible:
		right = [["Tab","退出对战，返回原位"],["胜负后 Enter","再战一局"],["L","画质  ·  "+("流畅" if game.performance_mode else "清晰")],["H / N","界面 / 声音开关"],["− / +","视角灵敏度  %d" % roundi(game.sensitivity*4000.)],["F11","全屏"],["X","退出游戏"]]
	else:
		stroke(center+Vector2(-380.,192.),center+Vector2(380.,192.),Color(GOLD,.35))
		text("B  机群围攻      G  小队对战      J  首领决斗      U  脱困      L  "+("流畅" if game.performance_mode else "清晰")+"画质",center+Vector2(0,226.),18,GOLD,1)
	for c in 2:
		for i in left.size():
			var row: Array = left[i] if c==0 else right[i]
			var p := center+Vector2(-462.+c*504.,-98.+i*43.)
			text(row[0],p,19,GOLD)
			text(row[1],p+Vector2(133.,0.),19,WHITE)
	text("Esc    /    点击画面继续",center+Vector2(0,282.),20,MINT,1)

func ending():
	var win: bool = game.mode==game.Mode.WIN
	draw_rect(Rect2(Vector2.ZERO,size),Color("0c1b30bc"))
	emblem(center-Vector2(0,116),39.)
	if game.arena.visible:
		text("挑战成功" if win else "挑战失败",center+Vector2(0,8),54,MILK,1,serif)
		text("%s   ·   击破 %d 台   ·   %.1f 秒" % [Arena.NAMES[game.arena.match_id],game.duel.defeated,game.arena.elapsed],center+Vector2(0,66),21,GOLD,1)
		text("Enter   再战一局          Tab   返回探索",center+Vector2(0,153),19,MINT,1)
		return
	text("六塔齐鸣，长风归来" if win else "风息未止",center+Vector2(0,8),54,MILK,1,serif)
	text("群岛重获光明，你仍可以自由探索。" if win else "在最近点亮的风塔重生，已收集的风晶保留。",center+Vector2(0,66),21,GOLD,1)
	text("按 Enter 继续",center+Vector2(0,153),19,MINT,1)
