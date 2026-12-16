extends Control

const Island = preload("res://island.gd")
const Avatar = preload("res://avatar.gd")
const Arena = preload("res://arena.gd")
const Field = preload("res://expedition.gd")
const PARTY_KEYS = [KEY_F5,KEY_F2,KEY_F3,KEY_H,KEY_ENTER,KEY_F6,KEY_ESCAPE]
const STUDIO_KEYS = [KEY_P,KEY_C,KEY_R,KEY_LEFT,KEY_RIGHT,KEY_ENTER]
const FIELD_HINTS = [["I","组队"],["O","双人"],["B","对战"],["M","地图"],["F1","帮助"]]
const DRIVE_HINTS = [["E","下车"],["C","换色"],["R","竞速"],["M","地图"],["F1","帮助"]]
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
var footing: GradientTexture2D
var vignette: GradientTexture2D
var center := Vector2.ZERO
var animation := 0.
var address := LineEdit.new()
var address_drafts := {}
var markers := Node2D.new()

func _ready():
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	markers.visible = false
	markers.show_behind_parent = true
	markers.draw.connect(world_labels)
	add_child(markers)
	ui.font_names = PackedStringArray(["PingFang SC","Hiragino Sans GB","Microsoft YaHei","Noto Sans CJK SC"])
	ui.font_weight = 600
	serif.font_names = PackedStringArray(["Songti SC","STSong","Kaiti SC","SimSun","Noto Serif CJK SC"])
	serif.font_weight = 800
	letters.font_names = PackedStringArray(["Avenir Next","Helvetica Neue","DejaVu Sans"])
	letters.font_weight = 700
	veil = gradient(Color("061a30bc"),Color("09183000"),Vector2(.02,0.),Vector2(.50,0.))
	shade = gradient(Color("071427a1"),Color("07142700"),Vector2.ZERO,Vector2(0.,1.))
	shade.gradient.add_point(.54,Color("0714278a"))
	footing = gradient(Color("031727d4"),Color("03172700"),Vector2(0.,1.),Vector2(1.,1.))
	footing.fill = GradientTexture2D.FILL_RADIAL
	footing.gradient.add_point(.48,Color("0317279c"))
	vignette = gradient(Color("ff290900"),Color("ff2909ff"),Vector2(.5,.5),Vector2(.5,1.12))
	vignette.gradient.add_point(.46,Color("ff290900"))
	vignette.fill = GradientTexture2D.FILL_RADIAL
	address.visible = false
	address.placeholder_text = "房主的局域网 IPv4 地址"
	address.max_length = 15
	address.add_theme_font_override("font",ui)
	address.add_theme_font_size_override("font_size",21)
	address.add_theme_color_override("font_color",MILK)
	address.add_theme_color_override("caret_color",MINT)
	address.add_theme_color_override("font_placeholder_color",Color(MILK,.65))
	var field := StyleBoxFlat.new()
	field.bg_color = Color("091d31")
	field.content_margin_left = 18.
	field.border_width_bottom = 2
	field.border_color = MINT
	address.add_theme_stylebox_override("normal",field)
	address.add_theme_stylebox_override("focus",StyleBoxEmpty.new())
	add_child(address)
	resized.connect(position_address)
	position_address()

func edit_address():
	address.visible = true
	address.grab_focus()
	address.select_all()

func position_address():
	if game.mode==game.Mode.PARTY:
		address.position = size*.5+Vector2(-320,42)
		address.size = Vector2(640,53)
		return
	address.position = size*.5+Vector2(-296,71)
	address.size = Vector2(338,55)

func gradient(a: Color, b: Color, start: Vector2, end: Vector2) -> GradientTexture2D:
	var texture := GradientTexture2D.new()
	texture.gradient = Gradient.new()
	texture.gradient.colors = PackedColorArray([a,b])
	texture.fill_from = start
	texture.fill_to = end
	return texture

func text(s: String, at: Vector2, px: int, color := MILK, align := 0, font: Font = null, outline := 4, canvas: CanvasItem = self):
	if font==null: font = ui
	var width := font.get_string_size(s,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x if align!=0 else 0.
	var p := (at-Vector2(width*align*.5,0)).round()
	if outline>0: canvas.draw_string_outline(font,p,s,HORIZONTAL_ALIGNMENT_LEFT,-1,px,outline,Color(.015,.062,.13,color.a*.81))
	canvas.draw_string(font,p,s,HORIZONTAL_ALIGNMENT_LEFT,-1,px,color)

func stroke(a: Vector2, b: Vector2, c: Color, w := 1.5):
	draw_line(a,b,c,w,true)

func diamond(p: Vector2, r: float, c: Color, filled := true, canvas: CanvasItem = self):
	var v := PackedVector2Array([p+Vector2.UP*r,p+Vector2.RIGHT*r*.77,p+Vector2.DOWN*r,p+Vector2.LEFT*r*.77,p+Vector2.UP*r])
	if filled: canvas.draw_colored_polygon(v,c)
	else: canvas.draw_polyline(v,c,1.77,true)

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
	if game==null or not is_instance_valid(game.world) or game.party.dedicated: return
	markers.visible = game.mode==game.Mode.PLAY and not game.hide_ui
	if markers.visible: markers.queue_redraw()
	center = size*.5
	animation = Time.get_ticks_msec()*.001
	match game.mode:
		game.Mode.TITLE: title()
		game.Mode.LOBBY: lobby()
		game.Mode.PARTY: party_lobby()
		game.Mode.STUDIO: studio()
		game.Mode.PLAY:
			if not game.hide_ui: gameplay()
		game.Mode.MAP: chart()
		game.Mode.PAUSE: pause_menu()
		game.Mode.DOWN,game.Mode.WIN: ending()
	if game.mode!=game.Mode.PLAY and game.notice_mode==game.mode and game.notice_time>0.:
		var width := ui.get_string_size(game.notice,HORIZONTAL_ALIGNMENT_LEFT,-1,19).x+44.
		draw_rect(Rect2(center.x-width*.5,17.,width,42.),Color(INK,.94))
		text(game.notice,Vector2(center.x,45.),19,GOLD,1,ui,0)
	var left := maxf(game.party.reconnecting,game.duo.reconnecting)
	if left>0.:
		draw_rect(Rect2(center-Vector2(272,37),Vector2(544,74)),Color(INK,.95))
		text("连接中断  ·  正在重连  %d 秒     /     Tab  离开" % ceili(left),center+Vector2.DOWN*7,21,GOLD,1,ui,0)

func online_rect() -> Rect2:
	return Rect2(size.x-312.,size.y-277.,268.,56.)

func studio_rect() -> Rect2:
	return Rect2(size.x-312.,size.y-212.,268.,56.)

func option(rect: Rect2, label: String, accent := false, enabled := true):
	var hovered := enabled and rect.has_point(get_local_mouse_position())
	draw_rect(rect,Color("26596a") if hovered else (Color("185562") if accent else Color("153549ed")))
	if hovered or accent: draw_rect(rect,GOLD if hovered else Color(MINT,.64),false,1.5)
	text(label,rect.get_center()+Vector2(0,7),19,(MINT if accent else MILK) if enabled else Color(MILK,.52),1,ui,0)

func party_rect(index: int) -> Rect2:
	var base := size*.5
	var rects := [Rect2(-320,-191,640,53),Rect2(-320,-79,312,49),Rect2(8,-79,312,49),Rect2(-320,111,196,52),
		Rect2(-112,111,224,52),Rect2(124,111,196,52),Rect2(-132,234,264,45)]
	var rect: Rect2 = rects[index]
	rect.position += base
	return rect

func party_lobby():
	var link = game.party
	var room: bool = link.peer!=null
	var island: bool = link.kind==Field.Kind.WORLD
	draw_rect(Rect2(Vector2.ZERO,size),Color("03152499"))
	var panel := Rect2(center-Vector2(374,315),Vector2(748,630))
	draw_rect(panel,Color("0b2434f8"))
	stroke(panel.position,panel.position+Vector2.RIGHT*panel.size.x,GOLD,2.)
	text("组 队 大 厅",center+Vector2(0,-242),42,MILK,1,serif,0)
	option(party_rect(0),Field.LABELS[link.kind] if room else "F5     "+Field.LABELS[link.kind]+"      ›",not room)
	var captions := ["真人同队，机器人补齐空位。率先达到目标分获胜。","真人交替分入两队，空位由 AI 补齐。击破得分，3 秒重生。","共探全岛、击退守卫、点亮六塔。独立旅程，不改个人存档。"]
	text(captions[link.kind],center+Vector2(0,-103),17,MILK,1,ui,0)
	if room:
		var rule: String = "群岛共游" if island else game.arena.team_label()+"    /    "+Arena.LEVELS[game.arena.difficulty]
		text("真人  %d / %d     ·     %s" % [link.profiles.size(),link.capacity(),rule],center+Vector2(0,-43),20,GOLD,1,ui,0)
		for index in link.profiles.size():
			var spot := center+Vector2(-240+index*160,20)
			var tint := Color("ff947c") if link.kind==1 and index%2==1 else MINT
			diamond(spot,8.,tint)
			text("%02d · " % (index+1)+Avatar.RUNNERS[link.profiles[index].x],spot+Vector2.DOWN*38.,18,tint,1,ui,0)
			if link.seat==index: text("你",spot+Vector2.DOWN*64.,15,MILK,1,ui,0)
		if link.hosting: option(party_rect(4),"Enter    全队出发" if link.can_begin() else "等待队友加入",true,link.can_begin())
		elif link.countdown>0.: text("匹配成功    ·    %d 秒后启程" % ceili(link.countdown),center+Vector2(0,140),22,MINT,1,ui,0)
	else:
		if not island:
			option(party_rect(1),"F2   人机 · "+Arena.LEVELS[game.arena.difficulty]+"   ›")
			option(party_rect(2),"F3   "+game.arena.team_label()+"   ›")
		else: text("共享风塔与传送点   /   徒步、滑翔、游泳",center+Vector2(0,-46),19,MINT,1,ui,0)
		text("局域网直连  ·  UDP 24717      /      匹配需填写专用服务器地址",center+Vector2(0,16),16,GOLD,1,ui,0)
		option(party_rect(3),"H    局域网开房")
		option(party_rect(4),"Enter    直连房主",true)
		option(party_rect(5),"F6    在线匹配")
	var note: String = link.message
	if note.is_empty(): note = "2 – %d 名行者    ·    掉线后保留席位 30 秒" % link.capacity()
	text(note,center+Vector2(0,205),18,GOLD,1,ui,0)
	option(party_rect(6),"Esc    离开房间" if room else "Esc    返回")

func studio_button(index: int) -> Rect2:
	var base := Vector2(size.x*.068,size.y*.5)
	if index in [3,4]: return Rect2(base+Vector2(199*(index-3),87),Vector2(187,50))
	return Rect2(base+Vector2(0.,200. if index==5 else -174.+index*66.),Vector2(386,54))

func studio():
	draw_texture_rect(veil,Rect2(Vector2.ZERO,size),false)
	var base := Vector2(size.x*.068,size.y*.5)
	text("行 者 工 坊",base+Vector2(0,-236),46,MILK,0,serif)
	var labels := ["P     行者   /   "+Avatar.RUNNERS[game.hero.runner]+"    ›","C     衣装   /   "+Avatar.OUTFITS[game.hero.outfit]+"    ›",
		"R     器纹   /   "+Avatar.FINISHES[game.hero.finish]+"    ›","←   上一件","下一件   →","Enter    完成试装"]
	for index in labels.size(): option(studio_button(index),labels[index],index==5)
	var slot: int = game.hero.selected
	text("%02d   /   " % (slot+1)+Avatar.NAMES[slot],base+Vector2(193,62),25,GOLD,1,serif)
	var saving := "自动保存" if game.settings_saved else "仅本次有效"
	text("拖动转身  ·  滚轮或 1–8 预览  ·  "+saving,base+Vector2(193,176),16,MILK if game.settings_saved else GOLD,1)

func battle_rect(id: int) -> Rect2:
	return Rect2(size.x*.061+4.,size.y*.65+id*53.,388.,47.)

func bot_rect(index: int) -> Rect2:
	return Rect2(battle_rect(3).position+Vector2(198*index,3),Vector2(190,42))

func runner_rect() -> Rect2:
	return Rect2(size.x-312.,size.y-147.,268.,56.)

func duo_rect() -> Rect2:
	return Rect2(size.x*.061+4.,size.y*.51+10.,388.,48.)

func lobby_button(index: int) -> Rect2:
	var at := size*.5
	if index==0: return Rect2(at+Vector2(-296,3),Vector2(592,55))
	if index==1: return Rect2(at+Vector2(54,71),Vector2(242,55))
	if index==3: return Rect2(at+Vector2(-296,-122),Vector2(338,56))
	if index==4: return Rect2(at+Vector2(54,-122),Vector2(242,56))
	if index==5: return Rect2(at+Vector2(-186,130),Vector2(372,43))
	return Rect2(at+Vector2(-139,188),Vector2(278,46))

func lobby():
	draw_rect(Rect2(Vector2.ZERO,size),Color("071827ac"))
	var panel := Rect2(center-Vector2(352,278),Vector2(704,556))
	draw_rect(panel,Color("102638f5"))
	stroke(panel.position,panel.position+Vector2.RIGHT*panel.size.x,GOLD,2.)
	text("双 人 共 鸣",center+Vector2(0,-207),43,MILK,1,serif,0)
	text("分站双印破盾，躲开落雷，120 秒内击败垂星之主。",center+Vector2(0,-159),19,MILK,1,ui,0)
	text("局域网直连   /   2 人   /   UDP %d" % game.duo.PORT,center+Vector2(0,-20),16,GOLD,1,ui,0)
	var waiting: bool = game.duo.peer!=null
	if waiting:
		var label := "等待队友加入  ·  将下方地址告诉对方" if game.duo.hosting else "正在连接房主…"
		text(label,center+Vector2(0,43),21,MINT,1,ui,0)
		text(game.duo.message,center+Vector2(0,101),22,MILK,1,ui,0)
	else:
		text(game.duo.message,center+Vector2(0,162),17,GOLD,1,ui,0)
	var solo := "A     关闭房间，改用 AI 队友" if waiting else "A     AI 队友  ·  离线挑战"
	var labels := ["H     创建房间","Enter     加入房间","Esc     取消连接" if waiting else "Esc     返回",solo,"F2   离线难度 · "+Arena.LEVELS[game.arena.difficulty]+"   ›"]
	if game.duo.hosting: labels.append("F4     队友离开时 AI 接替  ·  "+("开" if game.duo.bot_on_leave else "关"))
	for index in labels.size():
		if waiting and (index<2 or (index>2 and not game.duo.hosting)): continue
		var rect := lobby_button(index)
		var hovered := rect.has_point(get_local_mouse_position())
		draw_rect(rect,Color("295467") if hovered else (Color("19565e") if index==3 else Color("193d50")))
		if hovered: draw_rect(rect,GOLD,false,1.5)
		text(labels[index],rect.get_center()+Vector2(0,7),19,MINT if index in [0,3] else MILK,1,ui,0)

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
	var duo := duo_rect()
	var base_duo := duo.position+Vector2(23,31)
	var hovered_duo := duo.has_point(get_local_mouse_position())
	draw_rect(duo,Color("195266ef") if hovered_duo else Color("103e53d9"))
	draw_rect(duo,GOLD if hovered_duo else Color(MINT,.69),false,1.5)
	diamond(base_duo-Vector2.DOWN*7.,19.,MINT,false)
	text("O",base_duo,16,MILK,1,letters,0)
	text("双人共鸣",base_duo+Vector2.RIGHT*32.,21,MINT,0,ui,0)
	text("AI 队友 / 局域网",base_duo+Vector2(344,-1),16,MILK,2,ui,0)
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
		text(["三波生存",game.arena.team_label(),"单人挑战"][i],base+Vector2(344,-1),16,Color(MILK,.9),2,ui,0)
	var options := ["F2   难度 · "+Arena.LEVELS[game.arena.difficulty],"F3   "+game.arena.team_label()]
	for index in 2:
		var rect := bot_rect(index)
		var hovered := rect.has_point(get_local_mouse_position())
		draw_rect(rect,Color(INK,.92 if hovered else .73))
		if hovered: draw_rect(rect,GOLD,false,1.5)
		text(options[index]+"   ›",rect.get_center()+Vector2(0,6),17,MINT if hovered else MILK,1,ui,0)
	var selector := runner_rect()
	var active := selector.has_point(get_local_mouse_position())
	draw_rect(selector,Color(INK,.91 if active else .75))
	var tint := MINT if game.hero.runner==0 else Color("ffadcb")
	var tag := selector.position+Vector2(26,35)
	diamond(tag-Vector2(0,7),18.,tint,false)
	text("P",tag,16,MILK,1,letters,0)
	text(Avatar.RUNNERS[game.hero.runner],tag+Vector2(32,1),24,tint,0,serif,0)
	text("切换行者  ›",tag+Vector2(220,0),17,MILK,2,ui,0)
	option(online_rect(),"I     多人组队  /  2–4 人",true)
	option(studio_rect(),"Y     行者工坊  /  试装")
	var footer := "K   镜头动效："+("减弱" if game.reduced_motion else "标准")
	footer += "     N   "+("静音" if game.sound.muted else "声音开")
	footer += "     L   "+("流畅" if game.performance_mode else "清晰")+"     F11   全屏"
	var fw := ui.get_string_size(footer,HORIZONTAL_ALIGNMENT_LEFT,-1,16).x
	draw_rect(Rect2(Vector2(size.x-fw-62,size.y-61),Vector2(fw+36,32)),Color(INK,.62))
	text(footer,Vector2(size.x-44,size.y-39),16,MILK,2)

func heart(p: Vector2, scale: float, col: Color):
	var poly := PackedVector2Array()
	for v in [Vector2(0,-.44),Vector2(.35,-.84),Vector2(.76,-.79),Vector2(1.,-.42),Vector2(.92,.08),Vector2(0.,1.),Vector2(-.92,.08),Vector2(-1.,-.42),Vector2(-.76,-.79),Vector2(-.35,-.84)]: poly.append(p+v*scale)
	draw_colored_polygon(poly,col)

func bar(p: Vector2, wide: float, ratio: float, col: Color, h := 6., canvas: CanvasItem = self):
	canvas.draw_line(p,p+Vector2.RIGHT*wide,Color(INK,.94),h+4.,true)
	if ratio>.002: canvas.draw_line(p,p+Vector2.RIGHT*wide*clampf(ratio,0.,1.),col,h,true)

func damage_cue():
	var fade := smoothstep(0.,.36,game.red_edge)
	var flash := maxf(0.,game.red_edge-.22)*(.28 if game.reduced_motion else .91)
	if flash>0.: draw_texture_rect(vignette,Rect2(Vector2.ZERO,size),false,Color(WHITE,flash))
	var bearing: Vector2 = game.damage_bearing()
	if bearing.is_zero_approx(): return
	var radius := minf(size.x,size.y)*.118
	var angle := bearing.angle()
	var tip := center+bearing*(radius+13.)
	var wing := bearing.orthogonal()*11.
	draw_arc(center,radius,angle-.39,angle+.39,32,Color(INK,.82*fade),9.,true)
	draw_arc(center,radius,angle-.38,angle+.38,32,Color("ff573e",fade),5.,true)
	draw_polyline(PackedVector2Array([tip-bearing*9.+wing,tip,tip-bearing*9.-wing]),Color(MILK,fade),3.,true)

func gameplay():
	draw_texture_rect(shade,Rect2(0,0,size.x,204),false)
	draw_texture_rect(footing,Rect2(0,size.y-208,424,208),false)
	if game.red_edge>0.: damage_cue()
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
	if not game.driving:
		bar(Vector2(43,79),167.,game.stamina/100.,GOLD if game.exhausted else MINT,4.)
		var threshold: float = 43.+1.67*game.DASH_COST
		stroke(Vector2(threshold,74),Vector2(threshold,84),INK,3.)
		stroke(Vector2(threshold,75),Vector2(threshold,83),MILK,1.25)
	if game.duo.active:
		var role := "房主" if game.duo.hosting else "队员"
		if game.duo.bot: role = "AI 队友  "+Avatar.RUNNERS[game.duo.partner_runner]
		elif game.duo.bot_on_leave: role += "  ·  AI 候补"
		text("共享生命  ·  "+role,Vector2(44,113),17,MINT)
	elif game.party.active:
		text("行者 %02d  ·  击破 %d" % [game.party.seat+1,game.duel.defeated],Vector2(44,113),17,MINT)
	elif game.arena.visible:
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
		if not game.swimming:
			var ready_ratio: float = 1.-game.dodge_cooldown/game.DASH_COOLDOWN
			var tint := MINT if game.stamina>=game.DASH_COST else GOLD
			var label := "瞬步"
			if game.stamina<game.DASH_COST: label = "体力不足"
			elif game.dodge_cooldown>0.: label = "%.1f s" % (ceilf(game.dodge_cooldown*10.)*.1)
			p.x += 126.
			draw_circle(p,19.,Color(INK,.82))
			draw_arc(p,18.,-PI*.5,TAU*ready_ratio-PI*.5,42,tint,2.5,true)
			text("Q",p+Vector2(0,6),18,WHITE,1,letters,0)
			text(label,p+Vector2(32,6),17,tint)
		var feet: Vector3 = game.party.field.local.feet() if game.party.active else game.hero.position
		var protection: float = game.duel.ward_remaining(feet)
		if protection>0.:
			text("潮生守护   %.1f s" % protection,Vector2(44,207),18,MINT)
			bar(Vector2(44,219),155.,protection/game.duel.WARD_DURATION,MINT,3.)
	var speed: float = (1. if game.car.boosting else 0.) if game.driving else maxf(game.dodge*4.,game.duel.tempest)
	if speed>.01 and not game.reduced_motion: rush(speed)
	compass()
	objective()
	var anchor := Vector2(size.x-132,size.y-139)
	radar(anchor)
	weapon()
	if not game.driving and (game.aim or game.fire or game.duel.charge>0. or game.duel.hit_mark>0. or game.arena.visible): crosshair()
	var hint := ""
	if game.party.active:
		var field: Field = game.party.field
		if field.local.hp<=0.: hint = "重新集结  ·  %d 秒" % ceili(field.local.respawn)
		elif field.roaming:
			if game.can_light()>=0: hint = "E  点亮风塔  ·  全队共享"
			elif field.elapsed<12.: hint = "M  查看队友和传送点    ·    清除守卫，点亮六塔"
		elif field.elapsed<12. and field.can_order(field.local.side): hint = "Z  跟随    X  集火    C  守点    V  自主"
	elif game.duo.active:
		hint = duo_hint()
	elif game.arena.visible:
		if game.arena.interval>0.: hint = "补给完成   ·   下一波 %d" % ceili(game.arena.interval)
		elif game.arena.match_id==Arena.Match.TEAM and not game.duel.allies.is_empty():
			hint = "Z  跟随    X  集火    C  守点    V  自主"
		elif game.arena.elapsed<6.: hint = "左键  攻击    右键  瞄准    Q  闪避    F  天风破"
	elif game.racing:
		if game.wrong_way(): hint = "正在远离 %02d 号光门     ·     U  返回赛道" % (game.gate+1)
		elif game.lap_time<6. or absf(game.car.speed)<3.: hint = "空格  漂移     Shift  超频     U  返回赛道     R  退赛"
	elif game.driving: hint = "空格  漂移     Shift  超频     C  换色     R  环岛赛     E  下车"
	elif game.can_light()>=0: hint = "E    点亮风塔"
	elif game.car.position.distance_to(game.hero.position)<9.5: hint = "E    驾驶赤隼"
	elif game.gliding: hint = "松开空格  ·  收起风翼"
	elif game.clock<18. and not game.duel.danger: hint = "按住空格滑翔     V  召唤赤隼     F1  操作说明"
	if not hint.is_empty():
		var w := ui.get_string_size(hint,HORIZONTAL_ALIGNMENT_LEFT,-1,18).x
		var root := Vector2(center.x,size.y-82)
		var urgent: bool = game.duo.active and game.duo.trial.exposed_to_blast(game.hero.position)
		draw_rect(Rect2(root-Vector2(w*.5+24,25),Vector2(w+48,40)),Color("862638ed") if urgent else Color(INK,.8))
		diamond(root-Vector2(w*.5+24,6),5.,GOLD)
		diamond(root+Vector2(w*.5+24,-6),5.,GOLD)
		text(hint,root,18,GOLD if game.wrong_way() else MILK,1)
	if game.notice_time>0.:
		text(game.notice,Vector2(center.x,size.y-139.),21,Color(GOLD,minf(1.,game.notice_time*2.)),1)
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
	if game.party.active:
		var field: Field = game.party.field
		var side := field.local.side
		if field.roaming:
			text("群岛共游    %d / 6" % game.progress.lit.size(),p,24,MILK,2,serif)
			if game.goal>=0: text(Island.NAMES[game.goal]+"    ·    守卫 %d" % game.duel.remaining(game.goal),p+Vector2.DOWN*34.,18,GOLD,2)
		else:
			text(Field.LABELS[game.party.kind]+"    %d : %d" % [field.scores[side],field.scores[1-side]],p,24,MILK,2,serif)
			text("先得 %d 分    ·    剩余 %d 秒" % [field.limit,maxi(0,ceili(Field.LIMIT-field.elapsed))],p+Vector2.DOWN*34.,18,GOLD,2)
			if field.can_order(side): text("指令  /  "+game.duel.ORDER_NAMES[game.duel.order],p+Vector2.DOWN*94.,16,MINT,2)
		text("Tab  离队    ·    菜单不暂停",p+Vector2.DOWN*64.,16,MILK,2)
		return
	if game.duo.active:
		var trial = game.duo.trial
		var mode := "双人共鸣"
		if game.duo.bot: mode += " · "+Arena.LEVELS[trial.difficulty]
		text(mode+"    %d / 3" % (trial.stage+1),p,24,MILK,2,serif)
		text("剩余  %d 秒     ·     Tab  离开" % maxi(0,ceili(trial.LIMIT-game.arena.elapsed)),p+Vector2.DOWN*33.,17,GOLD,2)
		text("垂星之主   /   "+("可攻击" if trial.open else "屏障中"),p+Vector2.DOWN*69.,18,MILK,2)
		bar(p+Vector2(-219,87),219.,trial.boss.hp/trial.boss.max_hp,RED if trial.open else BLUE)
		for index in [1,2]: stroke(p+Vector2(-73*index,82),p+Vector2(-73*index,92),INK,3.)
		return
	if game.arena.visible:
		var arena: Arena = game.arena
		var title: String = Arena.NAMES[arena.match_id]
		if arena.match_id==Arena.Match.WAVES: title += "   %d / %d" % [arena.wave,Arena.WAVES.size()]
		if arena.match_id==Arena.Match.TEAM: title += "   "+arena.team_label()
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
		text(Arena.LEVELS[arena.difficulty]+"    ·    Tab   返回探索",p+Vector2.DOWN*64.,16,GOLD,2)
		if team and not game.duel.allies.is_empty():
			text("指令  /  "+game.duel.ORDER_NAMES[game.duel.order],p+Vector2.DOWN*95.,17,MINT,2)
		return
	if game.racing:
		text("环岛计时赛    %02d / %02d" % [game.gate,game.world.gates.size()],p,22,GOLD,2)
		text(game.clock_text(game.lap_time),p+Vector2.DOWN*41.,32,WHITE,2,letters)
		if game.progress.best>0.: text("最佳  "+game.clock_text(game.progress.best),p+Vector2.DOWN*70.,17,MILK,2)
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
	var shortcuts := DRIVE_HINTS if game.driving else FIELD_HINTS
	for index in shortcuts.size():
		var at := p+Vector2((index+1-shortcuts.size())*79.-64.,66.)
		draw_rect(Rect2(at-Vector2(0,18),Vector2(27,23)),Color(INK,.83))
		text(shortcuts[index][0],at+Vector2(13.5,-1),15,MINT,1,letters,0)
		text(shortcuts[index][1],at+Vector2(33,0),16,MILK)

func nameplate(label: String, at: Vector2, tint: Color):
	var span := ui.get_string_size(label,HORIZONTAL_ALIGNMENT_LEFT,-1,17).x+20.
	markers.draw_rect(Rect2(at-Vector2(span*.5,20),Vector2(span,27)),Color(INK,.82))
	text(label,at,17,tint,1,ui,0,markers)

func duo_markers():
	var trial = game.duo.trial
	var mate: Node3D = game.duo.partner
	var anchor := mate.position+Vector3.UP*2.36
	if mate.visible and not game.camera.is_position_behind(anchor):
		var spot: Vector2 = game.camera.unproject_position(anchor)
		if Rect2(72.,120.,size.x-144.,size.y-252.).has_point(spot):
			nameplate(("AI · " if game.duo.bot else "队友 · ")+Avatar.RUNNERS[game.duo.partner_runner],spot,MINT)
			diamond(spot+Vector2.DOWN*13.,6.,MINT,true,markers)
	if not trial.open:
		for index in 2:
			var at: Vector3 = trial.pads[index].position+Vector3.UP*.85
			if game.camera.is_position_behind(at): continue
			var spot: Vector2 = game.camera.unproject_position(at)
			if not Rect2(50.,154.,size.x-100.,size.y-274.).has_point(spot): continue
			var held := bool(trial.occupied & (1<<index))
			nameplate(trial.LABELS[index]+("  ✓" if held else ""),spot,Color(trial.COLORS[index]))

func duo_hint() -> String:
	var trial = game.duo.trial
	if not trial.open: bar(Vector2(center.x-119,size.y-115),238.,trial.fill,MINT,5.)
	if trial.exposed_to_blast(game.hero.position):
		var prompt := "离开红圈" if game.stamina<game.DASH_COST or game.dodge_cooldown>0. else "Q 闪出红圈"
		if game.duel.ward_cooldown<=0.: prompt += "    /    8 + 左键展开结界"
		return "落雷  %.1f 秒    ·    " % trial.countdown+prompt
	if trial.open: return "屏障已破  ·  攻击垂星之主"
	if trial.occupied==3: return "保持站位  ·  双印共鸣中"
	if trial.pad_for(game.hero.position)!=0:
		if game.duo.bot and game.duo.bot.escape.is_finite(): return "守住光圈  ·  AI 避雷后会自动归位"
		return "守住光圈  ·  等待队友站上另一枚印记"
	if game.duo.bot:
		var seal: int = game.duo.bot.seal
		return "你去%s    ·    AI 去%s    ·    分站 1 秒破盾" % [trial.LABELS[1-seal],trial.LABELS[seal]]
	return "屏障重聚  ·  前往新光圈" if trial.stage>0 else "两人分站不同光圈，保持 1 秒破盾"

func gate_marker():
	var at: Vector3 = game.checkpoint_ring.position+Vector3.UP*11.
	if game.camera.is_position_behind(at): return
	var spot: Vector2 = game.camera.unproject_position(at)
	if not Rect2(35.,130.,size.x-70.,size.y-246.).has_point(spot): return
	var label := "%02d" % (game.gate+1)
	markers.draw_circle(spot,17.,Color(INK,.87),true,-1.,true)
	text(label,spot+Vector2.DOWN*6.,17,MILK,1,letters,0,markers)
	markers.draw_polyline(PackedVector2Array([spot+Vector2(-11,17),spot+Vector2(0,24),spot+Vector2(11,17)]),GOLD,3.,true)

func radar(p: Vector2):
	var radius := 83.
	var distance := 159. if not game.driving else 260.
	draw_circle(p,radius+9.,Color(INK,.89),true,-1.,true)
	if game.arena.visible:
		var factor := radius/Arena.RADIUS
		var crowded: bool = game.arena.match_id==Arena.Match.TEAM and game.arena.team_size>5
		draw_arc(p,radius,0.,TAU,90,MILK,1.7,true)
		for cover in Arena.COVER:
			draw_rect(Rect2(p+(cover-Arena.HALF)*factor,Arena.HALF*2.*factor),Color(MILK,.29))
		for foe in game.duel.foes:
			if foe.hp<=0.: continue
			var dot: Vector2 = p+(foe.flat()-Arena.CENTER)*factor
			draw_circle(dot,5. if crowded else 7.,INK)
			draw_circle(dot,3.5 if crowded else 5.,RED)
			if foe==game.duel.marked: draw_arc(dot,9.,0.,TAU,24,GOLD,2.,true)
		if game.duel.order==game.duel.Order.GUARD:
			draw_arc(p+(game.duel.guard-Arena.CENTER)*factor,6.*factor,0.,TAU,32,MINT,1.5,true)
		for mate in game.duel.allies:
			if mate.hp<=0.: continue
			var dot: Vector2 = p+(mate.flat()-Arena.CENTER)*factor
			diamond(dot,7. if crowded else 10.,INK)
			diamond(dot,5. if crowded else 7.,BLUE)
		if game.duo.active:
			var trial = game.duo.trial
			if not trial.open:
				for index in 2:
					var seal: Vector2 = p+(trial.pad_at(index)-Arena.CENTER)*factor
					draw_arc(seal,trial.RADIUS*factor,0.,TAU,24,Color(trial.COLORS[index]),2.,true)
			for target_at in trial.targets: draw_circle(p+(target_at-Arena.CENTER)*factor,trial.BLAST_RADIUS*factor,Color(RED,.68))
			var partner: Vector3 = game.duo.partner.position
			diamond(p+(Vector2(partner.x,partner.z)-Arena.CENTER)*factor,8.,MINT)
		if game.party.active: party_marks(p,Arena.CENTER,factor,radius)
		arrow(p+(game.pos-Arena.CENTER)*factor,game.yaw)
		text(game.clock_text(game.arena.elapsed),p+Vector2.DOWN*118.,17,MILK,1,letters)
		return
	var circle := PackedVector2Array()
	var uvs := PackedVector2Array()
	for i in 72:
		var dir := Vector2.from_angle(TAU*i/72.)
		circle.append(p+dir*radius)
		uvs.append((game.pos+dir*distance)/2560.+Vector2(.5,.5))
	draw_polygon(circle,PackedColorArray([Color(.9,.94,.91,.94)]),uvs,game.world.map_texture)
	if game.racing:
		var route := PackedVector2Array()
		for point: Vector2 in game.race_route:
			var delta: Vector2 = point-game.pos
			if delta.length()<distance: route.append(p+delta*radius/distance)
			elif not route.is_empty(): break
		if route.size()>1:
			draw_polyline(route,INK,6.,true)
			draw_polyline(route,MINT,3.,true)
	draw_arc(p,radius+4.,0.,TAU,90,Color(MILK,.77),1.7,true)
	for i in 24:
		var v := Vector2.from_angle(i*TAU/24.)
		stroke(p+v*(radius-1.),p+v*(radius+(5. if i%6==0 else 2.)),MILK,1.25)
	text("N",p+Vector2.UP*(radius+11.),17,GOLD,1,letters)
	for foe in game.duel.foes:
		if foe.hp<=0. or not foe.visible: continue
		var offset: Vector2 = foe.flat()-game.pos
		if offset.length()>distance: continue
		var dot := p+offset*radius/distance
		draw_circle(dot,5.4,INK)
		draw_circle(dot,3.78,RED)
	for shard in game.shards:
		if not shard.visible: continue
		var offset: Vector2 = Vector2(shard.position.x,shard.position.z)-game.pos
		if offset.length()<distance: diamond(p+offset*radius/distance,4.,MINT)
	if game.party.active: party_marks(p,game.pos,radius/distance,radius)
	elif not game.driving:
		var car: Vector2 = game.car.flat()-game.pos
		if car.length()<distance and car.length()>16.:
			var dot := p+car*radius/distance
			draw_rect(Rect2(dot-Vector2(5,4),Vector2(10,8)),WHITE)
	var target: Vector2 = game.target()
	if target.is_finite(): marker(p+((target-game.pos)*radius/distance).limit_length(radius-4.),false)
	arrow(p,game.car.yaw if game.driving else game.yaw)
	var hour: float = game.world.hour
	text("%02d : %02d" % [floori(hour),int(fmod(hour,1.)*60.)],p+Vector2(0.,118.),17,WHITE,1,letters)

func party_marks(origin: Vector2, at: Vector2, factor: float, radius: float):
	var field: Field = game.party.field
	for member in field.actors:
		if member==field.local or member.hp<=0.: continue
		var dot := origin+((member.pos-at)*factor).limit_length(radius-3.)
		diamond(dot,10.,INK)
		diamond(dot,7.,MINT if member.side==field.local.side else Color("ff805e"))
		if field.focus_ids[field.local.side]==member.seat: draw_arc(dot,10.,0.,TAU,24,GOLD,2.,true)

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
		var status := "巡航"
		if game.car.drifting: status = "漂移"
		elif game.car.braking: status = "制动"
		elif game.car.speed<-.5: status = "倒车"
		elif game.car.boosting: status = "超频"
		elif absf(game.car.speed)<.5: status = "停车"
		var energy := p+Vector2(-32,4)
		bar(energy,168.,game.car.juice/100.,GOLD if game.car.boost_recovering else MINT)
		if game.car.boost_recovering and not game.car.boosting:
			var tick: Vector2 = energy+Vector2.RIGHT*1.68*game.car.BOOST_RESUME
			stroke(tick-Vector2.DOWN*7.,tick+Vector2.DOWN*7.,WHITE,2.)
			status += "  ·  超频恢复中"
		text("赤隼   /   "+status,p+Vector2(-34,39),17,MILK)
		return
	var id: int = game.hero.selected
	var c := Color(Avatar.COLORS[id])
	draw_circle(p,40.,Color(INK,.71),true,-1.,true)
	var remaining: float = game.duel.cooldown/game.duel.DELAY[id]
	if id==Avatar.BELL: remaining = game.duel.ward_cooldown/game.duel.WARD_RECHARGE
	draw_arc(p,36.,-PI*.5,1.5*PI-TAU*clampf(remaining,0.,1.),52,c,2.23,true)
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
	elif id==Avatar.ORBIT:
		draw_arc(p,17.,0.,TAU,36,MILK,2.,true)
		for spoke in 3: diamond(p+Vector2.UP.rotated(spoke*TAU/3.)*17.,8.,c)
		diamond(p,8.,GOLD,false)
	elif id==Avatar.BELL:
		draw_arc(p,14.,PI,TAU,24,MILK,3.,true)
		for side in [-1.,1.]: stroke(p+Vector2(side*14,0),p+Vector2(side*18,11),MILK,3.)
		stroke(p+Vector2(-20,11),p+Vector2(20,11),c,3.)
		diamond(p+Vector2.DOWN*17.,5.,GOLD)
	else:
		for i in range(id-2): stroke(p+Vector2(-19,5+i*5),p+Vector2(21,-17+i*5),c,3.)
		diamond(p+Vector2(-12,11),9.,MILK)
	text(Avatar.NAMES[id],p+Vector2(57,-2),25,MILK,0,serif)
	for slot in Avatar.NAMES.size(): diamond(p+Vector2(65+slot*19,21),6.8 if slot==id else 4.65,c if slot==id else Color(INK,.81))
	var effect: String = Avatar.TYPES[id]
	if id==Avatar.BELL and remaining>0.: effect = "冷却  %.1f s" % game.duel.ward_cooldown
	text("1 – 8",p+Vector2(-34,59),16,MINT,0,letters)
	text("切换   /   "+effect,p+Vector2(15,59),16,MILK)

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

func place_label(box: Rect2, blocked: Rect2, used: Array[Rect2], can_shift: bool) -> Rect2:
	if blocked.intersects(box):
		if not can_shift: return Rect2()
		box.position.x = blocked.end.x+3. if box.get_center().x>blocked.get_center().x else blocked.position.x-box.size.x-3.
	if box.position.x<4. or box.end.x>size.x-4.: return Rect2()
	for attempt in used.size()+1:
		var original := box.position.y
		for previous in used:
			if box.intersects(previous): box.position.y = previous.position.y-box.size.y-3.
		if box.position.y==original: break
	if box.position.y<58. or box.end.y>size.y-48. or blocked.intersects(box): return Rect2()
	if box.position.y<171. and (box.end.x>size.x-308. or box.position.x<287.): return Rect2()
	used.append(box)
	return box

func world_labels():
	if game.racing: gate_marker()
	if game.duo.active: duo_markers()
	var cam: Camera3D = game.camera
	var squad: bool = game.arena.visible and game.arena.match_id==Arena.Match.TEAM
	var blocked := Rect2()
	if game.hero.visible:
		var feet := cam.unproject_position(game.hero.position)
		var crown := cam.unproject_position(game.hero.position+Vector3.UP*2.)
		blocked = Rect2(crown,feet-crown).abs().grow_individual(size.y*.067,12.,size.y*.067,12.)
	var used: Array[Rect2] = []
	if game.party.active:
		var field: Field = game.party.field
		for member in field.actors:
			if member==field.local or not member.actor.visible or member.pos.distance_to(game.pos)>64.: continue
			var point := member.actor.position+Vector3.UP*2.32
			if cam.is_position_behind(point) or not game.duel.unobstructed(cam.position,member.center()): continue
			var tag := cam.unproject_position(point)
			if not Rect2(70,124,size.x-140,size.y-260).has_point(tag): continue
			var area := place_label(Rect2(tag-Vector2(55,24),Vector2(110,40)),blocked,used,true)
			if not area.has_area(): continue
			tag = area.position+Vector2(55,24)
			var tint := MINT if member.side==field.local.side else Color("ff927a")
			var label: String = ("AI" if member.substitute else "%02d" % (member.seat+1))+" · "+Avatar.RUNNERS[member.actor.runner]
			nameplate(label,tag,tint)
			bar(tag+Vector2(-43.,10.),86.,member.hp/member.max_hp,tint,4.,markers)
	for foe in game.duel.foes+game.duel.allies:
		if not foe.visible or foe.flat().distance_to(game.pos)>47.: continue
		if game.racing and foe.windup<=0.: continue
		var at: Vector3 = foe.position+Vector3.UP*2.66*foe.scale.y
		if cam.is_position_behind(at): continue
		var p := cam.unproject_position(at)
		if not Rect2(Vector2.ZERO,size).has_point(p): continue
		if squad and not game.duel.unobstructed(cam.position,foe.center()): continue
		var focus: bool = foe==game.duel.marked
		var compact: bool = squad and game.arena.team_size>3 and not focus and (foe.ally or foe.windup<=0.)
		if compact and (p.y<110. or p.x<28. or p.x>size.x-28.): continue
		var half := 58. if foe.kind==2 else 28.
		var label := ""
		if compact: half = 19.
		elif focus: label = "集火 !" if foe.windup>0. else "集火"
		elif squad and foe.windup<=0.: label = foe.ROLES[foe.role]
		elif foe.ally: label = "队友"
		elif foe.windup>0.: label = "!"
		elif foe.kind==2: label = "垂星之主"
		elif game.arena.visible or foe.site==-2: label = "巡刃机" if foe.kind==0 else "浮游机"
		var lift := 7. if compact else 30.
		var box := Rect2(p-Vector2(half+5.,lift),Vector2(half*2.+10.,lift+6.))
		box = place_label(box,blocked,used,foe.alert)
		if not box.has_area(): continue
		p = Vector2(box.get_center().x,box.position.y+lift)
		if not label.is_empty():
			markers.draw_rect(Rect2(box.position,Vector2(box.size.x,27)),Color(INK,.91 if focus else .73))
			var warning := label=="!"
			text(label,p+Vector2.UP*10.,20 if warning else 15,GOLD if focus or warning or foe.kind==2 else MILK,1,letters if warning else ui,0,markers)
		bar(p-Vector2(half,0),half*2.,foe.hp/foe.max_hp,BLUE if foe.ally else RED,4.,markers)
	for n in game.fx.numbers:
		if not cam.is_position_behind(n.at):
			var offset := Vector2(39.+n.age*47.,-8.)
			text(n.text,cam.unproject_position(n.at)+offset,24,Color(n.color,1.-smoothstep(.39,.72,n.age)),1,letters,4,markers)

func map_rect() -> Rect2:
	var width := minf(size.y-138.,size.x*.64)
	return Rect2(size.x*.635-width*.5,center.y-width*.5,width,width)

func on_map(pos: Vector2) -> Vector2:
	var rect := map_rect()
	return rect.get_center()+pos*rect.size.x/2560.

func map_target(mouse: Vector2) -> int:
	var closest := -1
	var distance := mouse.distance_to(on_map(Island.START))
	for id in Island.SITES.size():
		var gap := mouse.distance_to(on_map(Island.SITES[id]))
		if gap<distance:
			closest = id
			distance = gap
	return closest if distance<17. else -2

func map_scale() -> Rect2:
	var rect := map_rect()
	var length := rect.size.x*500./2560.
	return Rect2(rect.end-Vector2(length+24.,28.),Vector2(length,3.))

func pick(mouse: Vector2):
	var rect := map_rect()
	if not rect.has_point(mouse): return
	var closest := map_target(mouse)
	if closest>=-1:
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
	if game.party.active:
		rows[3] = "队友 · 实时位置"
		rows[4] = "共游中时间继续流动"
	for i in rows.size():
		var at := root+Vector2(15.,104.+i*42.)
		if i==0: draw_circle(at,7.,WHITE)
		elif i in [1,2]: marker(at,i==1)
		elif i==3: diamond(at,6.,MINT)
		else: stroke(at-Vector2(9,0),at+Vector2(9,0),GOLD,3.)
		text(rows[i],at+Vector2(29,6),18,MILK,0,ui,0)
	if game.party.active:
		var member = game.party.field.local
		var label := "点击起点或已点亮的风塔传送"
		if member.hp<=0.: label = "重新集结中，暂时无法传送"
		elif member.recovery>0.: label = "受击后还需 %d 秒才能传送" % ceili(member.recovery)
		elif game.party.pending_travel: label = "正在确认传送地点…"
		text(label,root+Vector2(0,331),17,GOLD)
	else: text("个人最佳   "+(game.clock_text(game.progress.best) if game.progress.best>0. else "未完赛"),root+Vector2(0,331),17,GOLD)
	text("左键标记地点  ·  右键清除",root+Vector2(0,431),16,MILK)
	text("M  /  Esc    返回",root+Vector2(0,474),18,MINT)
	var rect := map_rect()
	draw_texture_rect(game.world.map_texture,rect,false)
	draw_rect(rect,Color(GOLD,.87),false,2.,true)
	var target := map_target(get_local_mouse_position())
	var available: bool = not game.party.active or (game.party.field.local.hp>0. and game.party.field.local.recovery<=0.)
	var prompt := "传送" if available else "暂不可传送"
	for s in game.shards:
		if s.visible: diamond(on_map(Vector2(s.position.x,s.position.z)),4.7,MINT)
	for i in Island.SITES.size():
		var p := on_map(Island.SITES[i])
		marker(p,i in game.progress.lit)
		var hovered := target==i
		text(Island.NAMES[i],p+Vector2(0,-21),21 if hovered else 17,GOLD if hovered else WHITE,1)
		if hovered: text(prompt if i in game.progress.lit else "追踪",p+Vector2(0,52 if i==0 else 39),15,MILK,1)
	draw_circle(on_map(Island.START),7.,WHITE)
	if target==-1: text("启程地 · "+prompt,on_map(Island.START)+Vector2(0,36),15,GOLD,1)
	if game.party.active: party_marks(rect.get_center(),Vector2.ZERO,rect.size.x/2560.,rect.size.x)
	if game.pin.is_finite(): diamond(on_map(game.pin),17.,GOLD,false)
	arrow(on_map(game.pos),game.yaw)
	text("N",Vector2(rect.end.x-24.,rect.position.y+33.),21,MILK,1,letters)
	var scale_bar := map_scale()
	stroke(scale_bar.position,scale_bar.position+Vector2.RIGHT*scale_bar.size.x,WHITE,scale_bar.size.y)
	text("500 m",scale_bar.position+Vector2(0,-12),14,MILK,0,letters)

func pause_menu():
	draw_rect(Rect2(Vector2.ZERO,size),Color("071826dc"))
	emblem(center+Vector2(0,-257),32.)
	var title_text := "双 人 暂 停" if game.duo.active else "旅 途 小 憩"
	if game.party.active: title_text = "组队中  ·  对局仍在继续"
	text(title_text,center+Vector2(0,-168),43,MILK,1,serif)
	var left := [["WASD","移动 / 驾驶"],["Shift","疾跑 / 车辆加速"],["空格","跳跃 · 按住滑翔 / 漂移"],["Q / F","瞬步闪避 / 天风破升空"],["左键","攻击 · 长按蓄弓，松开发射"],["右键","瞄准"],["1 – 8 / 滚轮","切换装备 · 7 星链 / 8 结界"]]
	var audio := "静音" if game.sound.muted else "声音开"
	var look := ["− / =","视角灵敏度  %d" % roundi(game.sensitivity*4000.)]
	var quality := "流畅" if game.performance_mode else "清晰"
	var right := [["V / E","召车 / 上下车 · 点亮风塔"],["C / R","换车色 / 开始或退出计时赛"],["M","地图 · 标记与传送"],["T / H","时光流转 / 隐藏界面"],["N / F11",audio+" / 全屏"],look,["X","退出游戏"]]
	if game.party.active:
		left[0] = ["WASD","移动"]
		left[1] = ["Shift","疾跑"]
		left[2] = ["空格","跳跃 · 按住滑翔"]
		right = [["Tab","离开队伍 · 返回原位"],["Esc","关闭菜单"],["L","画质  ·  "+quality],["H / N","界面 / "+audio],look,["F11","全屏"],["X","退出游戏"]]
		if game.party.field.roaming: right[1] = ["M / E","地图 / 点亮风塔"]
		elif game.party.field.can_order(game.party.field.local.side): right[1] = ["Z / X / C / V","跟随 / 集火 / 守点 / 自主"]
	elif game.arena.visible:
		left[0] = ["WASD","移动"]
		left[1] = ["Shift","疾跑"]
		left[2] = ["空格","跳跃 · 按住滑翔"]
		right = [["Tab","退出对战，返回原位"],["胜负后 Enter","再战一局"],["L","画质  ·  "+quality],["H / N","界面 / "+audio],look,["F11","全屏"],["X","退出游戏"]]
		if game.duo.peer:
			right[0] = ["Tab","解散队伍，返回探索"]
			right[1] = ["Esc","双方同步恢复"]
			if game.duo.hosting: right[5] = ["F4","队友离开时 AI 接替  ·  "+("开" if game.duo.bot_on_leave else "关")]
		elif game.arena.match_id==Arena.Match.TEAM:
			right[1] = ["Z / X / C / V","跟随 / 集火 / 守点 / 自主"]
	else:
		var extra := "B  机群围攻      G  小队对战      J  首领决斗      U  脱困"
		if game.driving:
			left = [["W / S","加速 / 制动、倒车"],["A / D","转向"],["鼠标","环视 · 行驶中自动回正"],["空格","制动 · 转向时漂移"],["Shift","超频加速"],["C","车身换色"],["E","停稳下车并退赛" if game.racing else "停稳后下车"]]
			right[0] = ["R","退出计时赛" if game.racing else "开始环岛计时赛"]
			right[1] = ["U","返回上个检查点 · 计时继续" if game.racing else "计时赛中返回赛道"]
			extra = "光门  %02d / %02d      用时  %s" % [game.gate,game.world.gates.size(),game.clock_text(game.lap_time)] if game.racing else "超频耗尽后，能量回到白线即可再次加速"
		stroke(center+Vector2(-380.,192.),center+Vector2(380.,192.),Color(GOLD,.35))
		text(extra+"      L  "+quality+"画质",center+Vector2(0,226.),18,GOLD,1)
	for c in 2:
		for i in left.size():
			var row: Array = left[i] if c==0 else right[i]
			var p := center+Vector2(-462.+c*504.,-98.+i*43.)
			text(row[0],p,19,GOLD)
			text(row[1],p+Vector2(133.,0.),19,WHITE)
	text("K  镜头动效："+("减弱" if game.reduced_motion else "标准")+"        Esc  /  点击画面继续",center+Vector2(0,282.),20,MINT,1)

func ending():
	var win: bool = game.mode==game.Mode.WIN
	draw_rect(Rect2(Vector2.ZERO,size),Color("0c1b30bc"))
	emblem(center-Vector2(0,116),39.)
	if game.party.active:
		var field: Field = game.party.field
		var headline := "全队胜利" if win else ("双方战平" if field.result==Field.DRAW else "对手获胜")
		text("六塔齐鸣" if field.roaming else headline,center+Vector2(0,8),54,MILK,1,serif)
		var score := "六座风塔" if field.roaming else "%d : %d" % [field.scores[field.local.side],field.scores[1-field.local.side]]
		text("%s    ·    个人击破 %d    ·    %.1f 秒" % [score,field.local.kills,field.elapsed],center+Vector2(0,67),21,GOLD,1)
		var prompt := "Enter   再战一局" if game.party.hosting else ("即将返回探索" if game.party.automatic else "等待房主再战")
		if game.party.hosting and not game.party.can_begin(): prompt = "真人不足 2 人，无法再战"
		text(prompt+"          Tab   离队",center+Vector2(0,149),19,MINT,1)
		return
	if game.duo.active:
		var result := "双印齐鸣" if win else ("共鸣中断" if game.hp<=0. else "时间耗尽")
		text(result,center+Vector2(0,8),54,MILK,1,serif)
		var team: String = "AI 合作 · "+Arena.LEVELS[game.duo.trial.difficulty] if game.duo.bot else "双人共鸣"
		text(team+"   ·   共享生命 %d   ·   %.1f 秒" % [game.hp,game.arena.elapsed],center+Vector2(0,66),21,GOLD,1)
		var restart := "Enter   再战一局" if game.duo.leads() else "等待房主再战"
		text(restart+"          Tab   返回探索",center+Vector2(0,153),19,MINT,1)
		return
	if game.arena.visible:
		text("挑战成功" if win else "挑战失败",center+Vector2(0,8),54,MILK,1,serif)
		text("%s   ·   击破 %d 台   ·   %.1f 秒" % [Arena.NAMES[game.arena.match_id],game.duel.defeated,game.arena.elapsed],center+Vector2(0,66),21,GOLD,1)
		text("Enter   再战一局          Tab   返回探索",center+Vector2(0,153),19,MINT,1)
		return
	text("六塔齐鸣，长风归来" if win else "风息未止",center+Vector2(0,8),54,MILK,1,serif)
	text("群岛重获光明，你仍可以自由探索。" if win else "在最近点亮的风塔重生，已收集的风晶保留。",center+Vector2(0,66),21,GOLD,1)
	text("按 Enter 继续",center+Vector2(0,153),19,MINT,1)
