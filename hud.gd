extends Control

const Island = preload("res://island.gd")
const Avatar = preload("res://avatar.gd")
const Arena = preload("res://arena.gd")
const Field = preload("res://expedition.gd")
const PARTY_KEYS = [KEY_F5,KEY_F2,KEY_F3,KEY_H,KEY_ENTER,KEY_F6,KEY_ESCAPE]
const STUDIO_KEYS = [KEY_P,KEY_C,KEY_R,KEY_LEFT,KEY_RIGHT,KEY_ENTER]
const FIELD_HINTS = [["Z","改装"],["M","地图"],["F1","帮助"]]
const DRIVE_HINTS = [["Z","改装"],["X","电台"],["E","下车"],["R","竞速"]]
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
var chrono_vignette: GradientTexture2D
var storm_vignette: GradientTexture2D
var center := Vector2.ZERO
var animation := 0.
var calm_alpha := 1.0
var address := LineEdit.new()
var address_drafts := {}
var markers := Node2D.new()
var _road_cache_map := -1
var _road_cache := PackedVector2Array()

func _ready():
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	markers.visible = false
	markers.show_behind_parent = true
	markers.draw.connect(world_labels)
	add_child(markers)
	ui.font_names = PackedStringArray(["STHeiti","Heiti SC","PingFang SC","Songti SC","Microsoft YaHei","Noto Sans CJK SC"])
	ui.font_weight = 500
	serif.font_names = PackedStringArray(["Songti SC","STSong","PingFang SC","Heiti SC","Kaiti SC","SimSun","Noto Serif CJK SC"])
	serif.font_weight = 800
	letters.font_names = PackedStringArray(["Avenir Next","Helvetica Neue","PingFang SC","Heiti SC","DejaVu Sans"])
	letters.font_weight = 700
	veil = gradient(Color("04101aa8"),Color("04101a00"),Vector2(.0,0.),Vector2(.38,0.))
	shade = gradient(Color("05111e62"),Color("05111e00"),Vector2.ZERO,Vector2(0.,1.))
	shade.gradient.add_point(.48,Color("05111e2a"))
	footing = gradient(Color("04111cb0"),Color("04111c00"),Vector2(0.,1.),Vector2(1.,1.))
	footing.fill = GradientTexture2D.FILL_RADIAL
	footing.gradient.add_point(.45,Color("04111c66"))
	vignette = gradient(Color("ff290900"),Color("ff2909ff"),Vector2(.5,.5),Vector2(.5,1.12))
	vignette.gradient.add_point(.46,Color("ff290900"))
	vignette.fill = GradientTexture2D.FILL_RADIAL
	chrono_vignette = gradient(Color("4cf6ff00"),Color("4cf6ffbf"),Vector2(.5,.5),Vector2(.5,1.08))
	chrono_vignette.gradient.add_point(.54,Color("4cf6ff00"))
	chrono_vignette.fill = GradientTexture2D.FILL_RADIAL
	storm_vignette = gradient(Color("a83cff00"),Color("a83cffe0"),Vector2(.5,.5),Vector2(.5,1.06))
	storm_vignette.gradient.add_point(.48,Color("a83cff00"))
	storm_vignette.fill = GradientTexture2D.FILL_RADIAL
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

func text(s: String, at: Vector2, px: int, color := MILK, align := 0, font: Font = null, outline := 2, canvas: CanvasItem = self):
	if font==null: font = ui
	var width := font.get_string_size(s,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x if align!=0 else 0.
	var p := (at-Vector2(width*align*.5,0)).round()
	if outline>0:
		canvas.draw_string(font,p+Vector2(0.,1.5),s,HORIZONTAL_ALIGNMENT_LEFT,-1,px,Color(.01,.035,.075,color.a*.58))
		if outline>=3:
			canvas.draw_string_outline(font,p,s,HORIZONTAL_ALIGNMENT_LEFT,-1,px,1,Color(.01,.04,.09,color.a*.42))
	canvas.draw_string(font,p,s,HORIZONTAL_ALIGNMENT_LEFT,-1,px,color)

func glass_pill(rect: Rect2, hovered := false, accent := false, left_bar := Color.TRANSPARENT):
	var fill := Color("0f2c3cc8") if hovered else (Color("0a2432ae") if accent else Color("0614207a"))
	draw_rect(rect,fill)
	draw_rect(rect,Color(GOLD if hovered else Color(MINT,.46 if accent else .18)),false,1.)
	if left_bar.a>.01:
		draw_rect(Rect2(rect.position,Vector2(3.,rect.size.y)),left_bar)

func keycap(p: Vector2, key_label: String, caption: String, key_col := MINT, canvas: CanvasItem = self) -> float:
	var kw := maxf(24.,letters.get_string_size(key_label,HORIZONTAL_ALIGNMENT_LEFT,-1,13).x+14.)
	var cw := ui.get_string_size(caption,HORIZONTAL_ALIGNMENT_LEFT,-1,14).x
	var box := Rect2(p.x,p.y-16.,kw,22.)
	canvas.draw_rect(box,Color("071624c8"))
	canvas.draw_rect(box,Color(MILK,.38),false,1.)
	text(key_label,Vector2(box.get_center().x,p.y),13,key_col,1,letters,0,canvas)
	text(caption,Vector2(box.end.x+7.,p.y),14,MILK,0,ui,1,canvas)
	return kw+7.+cw+18.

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
	markers.visible = game.mode==game.Mode.PLAY and not game.hide_ui and not game.photo_mode
	if markers.visible: markers.queue_redraw()
	center = size*.5
	animation = Time.get_ticks_msec()*.001
	match game.mode:
		game.Mode.TITLE: title()
		game.Mode.LOBBY: lobby()
		game.Mode.PARTY: party_lobby()
		game.Mode.STUDIO: studio()
		game.Mode.GARAGE: garage_menu()
		game.Mode.PLAY:
			if game.photo_mode: photo_overlay()
			elif not game.hide_ui: gameplay()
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
	# Commercial World-Warp Arrival Curtain on Map Switch (only in PLAY, never over Pause/Title, tip cleanly below title!)
	if game.warp_alpha > 0.02 and game.mode == game.Mode.PLAY and not game.headless_test:
		var wa := clampf(game.warp_alpha, 0.0, 1.0)
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.03, 0.07, 0.12, wa * 0.86))
		diamond(center - Vector2(0., 46.), 18., Color(GOLD, wa), false)
		diamond(center - Vector2(0., 46.), 9., Color(MINT, wa))
		text("SKYWAKE  ·  WORLD TRANSIT", center - Vector2(0., 12.), 13, Color(MINT, wa * 0.85), 1, letters, 0)
		text(game.warp_title, center + Vector2(0., 28.), 34, Color(WHITE, wa), 1, serif, 0)
		text(game.warp_tip, center + Vector2(0., 76.), 14, Color(MILK, wa * 0.90), 1, ui, 0)

func royale_rect() -> Rect2:
	return Rect2(size.x-312.,38.,268.,56.)

func map_selector_rect() -> Rect2:
	return Rect2(size.x-312.,102.,268.,56.)

func online_rect() -> Rect2:
	return Rect2(size.x-312.,size.y-277.,268.,56.)

func studio_rect() -> Rect2:
	return Rect2(size.x-312.,size.y-212.,268.,56.)

func option(rect: Rect2, label: String, accent := false, enabled := true):
	var hovered := enabled and rect.has_point(get_local_mouse_position())
	glass_pill(rect,hovered,accent,GOLD if hovered else (MINT if accent else Color(MILK,.22)))
	text(label,rect.get_center()+Vector2(0,7),18,(MINT if accent else MILK) if enabled else Color(MILK,.48),1,ui,0)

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
	# GPU-interpolated 4-vertex horizontal alpha scrim (1 draw call, ZERO banding or stripes!)
	var scrim_w := size.x * 0.46
	draw_polygon(
		PackedVector2Array([Vector2(0., 0.), Vector2(scrim_w, 0.), Vector2(scrim_w, size.y), Vector2(0., size.y)]),
		PackedColorArray([Color(0.02, 0.07, 0.12, 0.48), Color(0.02, 0.07, 0.12, 0.0), Color(0.02, 0.07, 0.12, 0.0), Color(0.02, 0.07, 0.12, 0.48)])
	)
	var p := Vector2(size.x*.058,size.y*.235)
	# Minimalist coastal coordinate header (editorial sci-fi framing)
	draw_arc(p+Vector2(14,-82),11.,0.,TAU,28,Color(MINT,.82),1.4,true)
	stroke(p+Vector2(14,-96),p+Vector2(14,-68),Color(MINT,.58),1.2)
	diamond(p+Vector2(14,-82),3.5,MINT)
	text(Island.MAP_TAGS[game.world.map_id],p+Vector2(36,-77),13,Color(MINT,.92),0,letters,1)
	text("风屿行者",p+Vector2(-2,32),80,MILK,0,serif,2)
	text("S   K   Y   W   A   K   E",p+Vector2(5,68),19,MINT,0,letters,1)
	stroke(p+Vector2(4,86),p+Vector2(362,86),Color(GOLD,.42),1.2)
	var y := size.y*.485
	var x := p.x+4.
	var pulse := .72+.28*sin(animation*3.0)
	var primary := Rect2(x,y-36.,388.,48.)
	var hovered_start := primary.has_point(get_local_mouse_position())
	draw_rect(primary, Color("072634e2") if not hovered_start else Color("0d3a4df0"))
	draw_rect(Rect2(primary.position, Vector2(4.0, primary.size.y)), GOLD if hovered_start else MINT)
	draw_rect(primary, Color(GOLD if hovered_start else MINT, 0.78), false, 1.4)
	diamond(Vector2(x+22,y-12),5.5,Color(MINT,pulse))
	text("继续旅途" if game.progress.lit.size()>0 else "自由探索",Vector2(x+44,y-4),24,WHITE,0,serif,1)
	text("ENTER",Vector2(x+370,y-6),14,Color(GOLD if hovered_start else MINT,.95),2,letters,0)
	var duo := duo_rect()
	var base_duo := duo.position+Vector2(20,31)
	var hovered_duo := duo.has_point(get_local_mouse_position())
	glass_pill(duo,hovered_duo,false,MINT if hovered_duo else Color(MINT,.42))
	text("O",base_duo,14,MINT,1,letters,0)
	text("双人共鸣",base_duo+Vector2.RIGHT*26.,18,MILK,0,ui,0)
	text("AI 队友 / 局域网",base_duo+Vector2(352,-1),13,Color(MILK,.70),2,ui,0)
	text("ARENA  ·  机器人对战",Vector2(x+2,size.y*.65-16),12,Color(GOLD,.90),0,letters,1)
	stroke(Vector2(x+156,size.y*.65-21),Vector2(x+388,size.y*.65-21),Color(MILK,.22),1.)
	for i in Arena.KEYS.size():
		var rect := battle_rect(i)
		var hovered := rect.has_point(get_local_mouse_position())
		var base := rect.position+Vector2(20,30)
		glass_pill(rect,hovered,false,GOLD if hovered else Color(MILK,.20))
		text(OS.get_keycode_string(Arena.KEYS[i]),base,13,MINT if hovered else GOLD,1,letters,0)
		text(Arena.NAMES[i],base+Vector2(26,0),17,MILK,0,ui,0)
		text(["三波生存",game.arena.team_label(),"单人挑战"][i],base+Vector2(352,-1),13,Color(MILK,.72),2,ui,0)
	var options := ["F2 难度 · "+Arena.LEVELS[game.arena.difficulty],"F3 "+game.arena.team_label()]
	for index in 2:
		var rect := bot_rect(index)
		var hovered := rect.has_point(get_local_mouse_position())
		glass_pill(rect,hovered,false,Color(MILK,.18))
		text(options[index]+" ›",rect.get_center()+Vector2(0,6),14,MINT if hovered else Color(MILK,.82),1,ui,0)
	var selector := runner_rect()
	var active := selector.has_point(get_local_mouse_position())
	var tint := MINT if game.hero.runner==0 else Color("ffbe5c")
	draw_rect(selector, Color("071522cc") if not active else Color("102a3de2"))
	draw_rect(Rect2(selector.end.x - 3.5, selector.position.y, 3.5, selector.size.y), tint)
	draw_rect(selector, Color(tint, 0.55 if not active else 0.92), false, 1.1)
	var tag := selector.position+Vector2(22,35)
	text("P",tag,14,tint,1,letters,0)
	text(Avatar.RUNNERS[game.hero.runner],tag+Vector2(24,0),19,WHITE,0,serif,0)
	text("切换 ›",tag+Vector2(228,0),13,Color(MILK,.78),2,ui,0)
	var br_r := royale_rect()
	var br_hov := br_r.has_point(get_local_mouse_position())
	draw_rect(br_r, Color("1a1014dc") if not br_hov else Color("2c181ce8"))
	draw_rect(Rect2(br_r.end.x - 4.0, br_r.position.y, 4.0, br_r.size.y), Color("ff8c42"))
	draw_rect(br_r, Color(GOLD if br_hov else Color("ff8c42"), 0.80), false, 1.3)
	diamond(br_r.position+Vector2(20,28),5.5,Color("ff9b48",pulse))
	text("R",br_r.position+Vector2(38,34),14,GOLD,1,letters,0)
	text("苍穹吃鸡 · 30人",br_r.position+Vector2(54,35),19,WHITE,0,serif,0)
	var ms_r := map_selector_rect()
	var ms_hov := ms_r.has_point(get_local_mouse_position())
	var map_tint := MINT if game.world.map_id==0 else (Color("ffb05c") if game.world.map_id==1 else Color("8ce4ff"))
	draw_rect(ms_r, Color("071522cc") if not ms_hov else Color("102a3de2"))
	draw_rect(Rect2(ms_r.end.x - 3.5, ms_r.position.y, 3.5, ms_r.size.y), map_tint)
	draw_rect(ms_r, Color(map_tint, 0.50 if not ms_hov else 0.88), false, 1.1)
	text("T",ms_r.position+Vector2(22,34),14,map_tint,1,letters,0)
	text("地图 · "+Island.MAP_SHORT[game.world.map_id],ms_r.position+Vector2(44,35),18,WHITE,0,serif,0)
	text("切换 ›",ms_r.position+Vector2(250,35),13,Color(MILK,.78),2,ui,0)
	option(online_rect(),"I   多人组队 · 2–4 人",true)
	option(studio_rect(),"Y   行者工坊 · 试装")
	# Sleek Commercial Realm Telemetry Card aligned directly under T Map Selector (ZERO overlap with R/T buttons!)
	var realm_desc := [
		["7.8 km² 太平洋群岛 · 多生态开放世界", "晴空浮岛 · 镜海都会 · 外岛领主"],
		["7.8 km² 炽阳大漠 · 赤沙峡谷开放世界", "红岩拱门 · 绿洲秘潭 · 沙暴飞跃"],
		["7.8 km² 极光雪原 · 冰川峡湾开放世界", "极光星夜 · 寒松盘山 · 冰峰奇境"],
	]
	var rd: Array = realm_desc[clampi(game.world.map_id, 0, 2)]
	var rc := Rect2(size.x - 312., 166., 268., 96.)
	draw_rect(rc, Color("071522cc"))
	draw_rect(Rect2(rc.end.x - 3.5, rc.position.y, 3.5, rc.size.y), map_tint)
	draw_rect(rc, Color(map_tint, 0.42), false, 1.0)
	text("REALM %02d / 03  ·  %s" % [game.world.map_id + 1, Island.MAP_SHORT[game.world.map_id]], Vector2(rc.position.x + 14., rc.position.y + 22.), 12, map_tint, 0, ui, 0)
	text(String(rd[0]), Vector2(rc.position.x + 14., rc.position.y + 44.), 11, Color(MILK, 0.90), 0, ui, 0)
	text(String(rd[1]), Vector2(rc.position.x + 14., rc.position.y + 62.), 11, Color(map_tint, 0.92), 0, ui, 0)
	stroke(Vector2(rc.position.x + 14., rc.position.y + 72.), Vector2(rc.end.x - 14., rc.position.y + 72.), Color(MILK, 0.14), 1.0)
	text("风塔 %d/6 · 风晶 %d/24 · %d币" % [game.progress.lit.size(), game.progress.shards.size(), game.progress.credits], Vector2(rc.position.x + 14., rc.position.y + 88.), 11, GOLD, 0, ui, 0)
	var footer := "K 镜头："+("减弱" if game.reduced_motion else "标准")
	footer += "   ·   N "+("静音" if game.sound.muted else "声音开")
	footer += "   ·   L "+("流畅" if game.performance_mode else "清晰")+"   ·   F11 全屏"
	var fw := ui.get_string_size(footer,HORIZONTAL_ALIGNMENT_LEFT,-1,14).x
	draw_rect(Rect2(Vector2(size.x-fw-56,size.y-54),Vector2(fw+32,28)),Color("06131fa0"))
	text(footer,Vector2(size.x-40,size.y-35),14,Color(MILK,.82),2,ui,0)

func heart(p: Vector2, scale: float, col: Color):
	var poly := PackedVector2Array()
	for v in [Vector2(0,-.44),Vector2(.35,-.84),Vector2(.76,-.79),Vector2(1.,-.42),Vector2(.92,.08),Vector2(0.,1.),Vector2(-.92,.08),Vector2(-1.,-.42),Vector2(-.76,-.79),Vector2(-.35,-.84)]: poly.append(p+v*scale)
	draw_colored_polygon(poly,col)

func bar(p: Vector2, wide: float, ratio: float, col: Color, h := 6., canvas: CanvasItem = self):
	canvas.draw_line(p,p+Vector2.RIGHT*wide,Color(INK,.94),h+4.,true)
	if ratio>.002: canvas.draw_line(p,p+Vector2.RIGHT*wide*clampf(ratio,0.,1.),col,h,true)

func damage_cue():
	var flash := maxf(0.,game.red_edge-.22)*(.28 if game.reduced_motion else .91)
	if flash>0.: draw_texture_rect(vignette,Rect2(Vector2.ZERO,size),false,Color(WHITE,flash))
	var base_r := minf(size.x,size.y)*.118
	if not game.damage_arcs.is_empty():
		for da in game.damage_arcs:
			var fade := clampf(float(da.t) / 0.95, 0.0, 1.0)
			var bearing: Vector2 = Vector2(da.dir).rotated(game.yaw)
			if bearing.is_zero_approx(): continue
			var radius := base_r + (1.0 - clampf(float(da.t) / 1.35, 0.0, 1.0)) * 12.0
			var angle := bearing.angle()
			var tip := center + bearing * (radius + 13.)
			var wing := bearing.orthogonal() * 10.5
			draw_arc(center, radius, angle - .36, angle + .36, 28, Color(INK, .78 * fade), 8.5, true)
			draw_arc(center, radius, angle - .35, angle + .35, 28, Color("ff4c3b", fade), 4.8, true)
			draw_polyline(PackedVector2Array([tip - bearing * 8.5 + wing, tip, tip - bearing * 8.5 - wing]), Color(MILK, fade), 2.8, true)
		return
	var fade := smoothstep(0.,.36,game.red_edge)
	var bearing: Vector2 = game.damage_bearing()
	if bearing.is_zero_approx(): return
	var angle := bearing.angle()
	var tip := center+bearing*(base_r+13.)
	var wing := bearing.orthogonal()*11.
	draw_arc(center,base_r,angle-.39,angle+.39,32,Color(INK,.82*fade),9.,true)
	draw_arc(center,base_r,angle-.38,angle+.38,32,Color("ff573e",fade),5.,true)
	draw_polyline(PackedVector2Array([tip-bearing*9.+wing,tip,tip-bearing*9.-wing]),Color(MILK,fade),3.,true)

func gameplay():
	draw_texture_rect(shade,Rect2(0,0,size.x,88),false)
	draw_texture_rect(footing,Rect2(0,size.y-184,390,184),false)
	if game.red_edge>0. or not game.damage_arcs.is_empty(): damage_cue()
	if game.bullet_time>0.:
		var b_fade := clampf(game.bullet_time / 0.35, 0., 1.) * (.28 if game.reduced_motion else .62)
		draw_texture_rect(chrono_vignette, Rect2(Vector2.ZERO, size), false, Color(WHITE, b_fade))
	var in_br: bool = game.royale != null and game.royale.active
	if in_br and game.royale.storm_edge > 0.02:
		var sf: float = float(game.royale.storm_edge) * (0.45 + 0.18 * sin(animation * 6.0))
		draw_texture_rect(storm_vignette, Rect2(Vector2.ZERO, size), false, Color(WHITE, sf))
		var warn := "⚠ 已进入电磁风暴圈  ·  速向安全白圈撤离"
		var ww := ui.get_string_size(warn, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x + 36.
		var wr := Rect2(center.x - ww * 0.5, 96., ww, 34.)
		draw_rect(wr, Color("48146ce2"))
		draw_rect(wr, Color("d882ff"), false, 1.4)
		text(warn, Vector2(center.x, 119.), 16, WHITE, 1, ui, 1)
	elif in_br and game.royale.alive_count() <= 5 and game.royale.final_slowmo <= 0.0:
		var hb := 0.14 + 0.12 * sin(animation * 8.0)
		draw_rect(Rect2(Vector2.ZERO, Vector2(size.x, 10.)), Color(1.0, 0.44, 0.22, hb))
		draw_rect(Rect2(Vector2(0., size.y - 10.), Vector2(size.x, 10.)), Color(1.0, 0.44, 0.22, hb))
		text("决赛圈 · 仅剩 %d 人!" % game.royale.alive_count(), Vector2(center.x, 98.), 15, Color("ffbe68"), 1, ui, 1)
	# Contextual commercial auto-fade: keep the Pacific vista & hero clean when calm and full HP!
	var hp_ratio: float = clampf(game.hp/game.max_hp(),0.,1.)
	var active_combat: bool = in_br or game.duel.danger or hp_ratio < 0.99 or game.stamina < 98. or game.dodge_cooldown > 0. or game.counter_ready > 0. or game.arena.visible or game.party.active
	var want_vital := 1.0 if active_combat else 0.78
	calm_alpha = lerpf(calm_alpha, want_vital, 0.14)
	var show_vitals: bool = in_br or not game.driving or hp_ratio < 0.98 or game.red_edge > 0.
	# Sleek frosted dark backdrop pill behind top-left HUD cluster so HP/resources/skills are ALWAYS legible over foliage or sky!
	if show_vitals or not game.driving:
		var tl_h := 134. if not game.driving else (82. if show_vitals else 40.)
		var tl_y := 16. if in_br else 26.
		var tl_box := Rect2(28., tl_y, 246., tl_h)
		draw_rect(tl_box, Color(0.025, 0.075, 0.125, 0.62 * calm_alpha))
		draw_rect(Rect2(tl_box.position, Vector2(3.0, tl_box.size.y)), Color(MINT, 0.72 * calm_alpha))
		draw_rect(tl_box, Color(MILK, 0.14 * calm_alpha), false, 1.0)
	if show_vitals:
		var va := calm_alpha
		if in_br:
			# Battle Royale 4-segment Cyan Armor Shield bar directly above HP!
			var sh_ratio: float = clampf(game.royale.shield / game.royale.max_shield, 0., 1.)
			for si in 4:
				var sseg := Rect2(42. + si * 43.5, 24., 39.5, 7.)
				draw_rect(sseg, Color(0.02, 0.08, 0.14, 0.72))
				var samt := clampf(sh_ratio * 4. - si, 0., 1.)
				if samt > 0.: draw_rect(Rect2(sseg.position, Vector2(sseg.size.x * samt, sseg.size.y)), Color("5cf4ff"))
				draw_rect(sseg, Color("84ffeb", 0.45), false, 1.)
			text("甲 %03d" % roundi(game.royale.shield), Vector2(224, 32), 13, Color("6cf8ff"), 0, ui, 1)
		var hp_col := Color("58f3c6", va) if hp_ratio>.55 else (Color(GOLD, va) if hp_ratio>.28 else Color("ff5c5c", va))
		for i in 6:
			var seg := Rect2(42.+i*29.,40.,25.,8.)
			draw_rect(seg,Color(0.02,0.08,0.13,0.62*va))
			var amount := clampf(hp_ratio*6.-i,0.,1.)
			if amount>0.:
				draw_rect(Rect2(seg.position,Vector2(seg.size.x*amount,seg.size.y)),hp_col)
			draw_rect(seg,Color(MILK,.22*va),false,1.)
		text("%03d" % ceili(game.hp),Vector2(224,49),15,Color(WHITE,va),0,letters,1)
		if not game.driving:
			bar(Vector2(42,62),172.,game.stamina/100.,Color(GOLD if game.exhausted else MINT, va),3.2)
			var threshold: float = 42.+1.72*game.DASH_COST
			stroke(Vector2(threshold,58),Vector2(threshold,66),Color(INK,va),2.2)
			stroke(Vector2(threshold,59),Vector2(threshold,65),Color(WHITE,va),1.1)
	if in_br:
		text("苍穹吃鸡  ·  " + Island.MAP_SHORT[game.world.map_id], Vector2(42, 88), 14, GOLD, 0, ui, 1)
	elif game.duo.active:
		var role := "房主" if game.duo.hosting else "队员"
		if game.duo.bot: role = "AI 队友  "+Avatar.RUNNERS[game.duo.partner_runner]
		elif game.duo.bot_on_leave: role += "  ·  AI 候补"
		text("共享生命  ·  "+role,Vector2(42,90),15,MINT,0,ui,1)
	elif game.party.active:
		text("行者 %02d  ·  击破 %d" % [game.party.seat+1,game.duel.defeated],Vector2(42,90),15,MINT,0,ui,1)
	elif game.arena.visible:
		text("击破  %02d" % game.duel.defeated,Vector2(42,90),15,MILK,0,ui,1)
	else:
		var res_y := 52. if (game.driving and not show_vitals) else 88.
		diamond(Vector2(48,res_y-5.),5.5,Color(INK,.75))
		diamond(Vector2(48,res_y-5.),3.8,MINT)
		text("%02d/24" % game.progress.shards.size(),Vector2(61,res_y),13,Color(MILK,.88),0,letters,1)
		diamond(Vector2(126,res_y-5.),5.5,Color(INK,.75))
		diamond(Vector2(126,res_y-5.),3.8,GOLD)
		text("%d 币" % game.progress.credits,Vector2(139,res_y),13,GOLD,0,ui,1)
	if not game.driving:
		var va := calm_alpha
		var wind: float = game.duel.wind
		var p := Vector2(56.,126.)
		draw_circle(p,15.,Color(0.02,0.08,0.13,0.62*va))
		draw_arc(p,14.,-PI*.5,TAU*wind*.01-PI*.5,36,Color(GOLD,va),2.0,true)
		text("F",p+Vector2(0,5),14,Color(WHITE,va),1,letters,0)
		text("天风破" if wind>=100. else "%d%%" % floori(wind),p+Vector2(23,5),14,Color(GOLD,va),0,ui,1)
		if not game.swimming:
			var ready_ratio: float = 1.-game.dodge_cooldown/game.DASH_COOLDOWN
			var tint := Color(MINT if game.stamina>=game.DASH_COST else GOLD, va)
			var label := "瞬步"
			if game.stamina<game.DASH_COST: label = "体力不足"
			elif game.dodge_cooldown>0.: label = "%.1fs" % (ceilf(game.dodge_cooldown*10.)*.1)
			p.x += 108.
			draw_circle(p,15.,Color(0.02,0.08,0.13,0.62*va))
			draw_arc(p,14.,-PI*.5,TAU*ready_ratio-PI*.5,36,tint,2.0,true)
			text("Q",p+Vector2(0,5),14,Color(WHITE,va),1,letters,0)
			text(label,p+Vector2(23,5),14,tint,0,ui,1)
		var feet: Vector3 = game.party.field.local.feet() if game.party.active else game.hero.position
		var protection: float = game.duel.ward_remaining(feet)
		if protection>0.:
			text("潮生守护   %.1f s" % protection,Vector2(42,174),15,MINT,0,ui,1)
			bar(Vector2(42,184),148.,protection/game.duel.WARD_DURATION,MINT,3.)
	var speed: float = (1. if game.car.boosting else 0.) if game.driving else maxf(game.dodge*4.,game.duel.tempest)
	if speed>.01 and not game.reduced_motion: rush(speed)
	if game.world.underwater_active:
		underwater_overlay()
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
	elif game.boating:
		hint = "WASD 破浪航行  ·  Shift 水翼推进  ·  E 离艇"
	elif game.driving:
		hint = "空格 上升  ·  Q 下降  ·  Shift 推进  ·  F 收翼" if game.car.aero_mode else ("左键 喇叭  ·  空格 漂移  ·  Shift 氮气  ·  F 展翼  ·  E 下车" if game.clock < 16. else "")
	elif game.can_light()>=0: hint = "E    点亮风塔"
	elif game.car.position.distance_to(game.hero.position)<9.5: hint = "E    驾驶赤隼"
	elif not game.world_interact_hint().is_empty(): hint = game.world_interact_hint()
	elif game.swimming:
		hint = "V 召唤快艇  ·  C 下潜  ·  空格 上浮  ·  Shift 潜航加速" if game.altitude>Island.SEA-1.2 else "空格 上浮  ·  C 继续下潜  ·  Shift 潜航加速"
	elif game.gliding: hint = "按住空格 持续滑翔  ·  Shift 俯冲加速  ·  松开空格 收翼"
	elif in_br:
		hint = "WASD 滑翔选点  ·  松开空格俯冲着陆" if game.royale.dropping else ("X 打药充能  ·  C 破片雷  ·  Shift+C 烟雾弹  ·  V 召车" if game.royale.elapsed < 18. else "")
	elif game.clock<14. and not game.duel.danger: hint = "空格 滑翔   ·   V 召车   ·   Z 改装   ·   F1 帮助"
	var has_comms: bool = not in_br and game.world.story != null and not game.world.story.active_line.is_empty() and not game.arena.visible and not game.party.active
	var has_banner: bool = not in_br and game.world.story != null and game.world.story.banner_timer > 0.0 and not game.arena.visible and not game.party.active
	var urgent: bool = game.duo.active and game.duo.trial.exposed_to_blast(game.hero.position)
	# Never stack generic bottom hints under live story subtitles — only show urgent / interactable prompts!
	var show_hint := not hint.is_empty() and (not has_comms or urgent or hint.begins_with("E "))
	if show_hint:
		var w := ui.get_string_size(hint,HORIZONTAL_ALIGNMENT_LEFT,-1,14).x
		var root := Vector2(center.x, size.y - (176. if has_comms else 56.))
		var box := Rect2(root-Vector2(w*.5+20,20),Vector2(w+40,30))
		draw_rect(box,Color("7a2030e2") if urgent else Color("0614209e"))
		draw_rect(box,Color(GOLD if urgent else Color(MINT,.34)),false,1.)
		text(hint,root,14,GOLD if game.wrong_way() else MILK,1,ui,0)
	if has_comms:
		story_comms(game.world.story)
	if has_banner:
		story_banner(game.world.story)
	if game.world.story != null and game.world.story.radio_toast_timer > 0.0 and game.driving:
		radio_dial_toast(game.world.story)
	# Compact Mirror City Neon Circuit HUD pill + Café/Vending Speed Buff Pill!
	if not in_br and not game.arena.visible and not game.party.active:
		var pill_y := 104.0
		if game.events and game.events.city_circuit.get("active", false):
			var cc: Dictionary = game.events.city_circuit
			var c_label := "镜海霓虹巡回赛  ·  光门 %d/%d  ·  %s" % [int(cc.gate) + 1, (cc.gates as Array).size(), game.clock_text(float(cc.time))]
			var cw := ui.get_string_size(c_label, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x + 30.0
			var cbox := Rect2(center.x - cw * 0.5, pill_y, cw, 28.0)
			draw_rect(cbox, Color("071826cc"))
			draw_rect(cbox, Color(MINT, 0.72), false, 1.2)
			text(c_label, Vector2(center.x, pill_y + 19.0), 14, GOLD, 1, ui, 0)
			pill_y += 34.0
		var btimer: float = float(game.city_buff_timer)
		if btimer > 0.0:
			var blabel := "都市特调疾风加速  ·  %ds" % ceili(btimer)
			var bw := ui.get_string_size(blabel, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x + 26.0
			var bbox := Rect2(center.x - bw * 0.5, pill_y, bw, 24.0)
			draw_rect(bbox, Color("091a24b8"))
			draw_rect(bbox, Color(GOLD, 0.62), false, 1.0)
			text(blabel, Vector2(center.x, pill_y + 17.0), 13, GOLD, 1, ui, 0)
	# Unified non-overlapping left-rail notification stack (stunt/combat/pickup toasts NEVER collide with car or subtitles!)
	var rail_y := size.y * 0.30
	if game.counter_ready > 0. and not game.driving:
		var pulse_c := 0.72 + 0.28 * sin(animation * 14.)
		var badge := Rect2(42., rail_y, 204., 30.)
		draw_rect(badge, Color(0.04, 0.14, 0.20, 0.86))
		draw_rect(badge, Color(GOLD, 0.88 * pulse_c), false, 1.4)
		draw_rect(Rect2(badge.position, Vector2(3.5, badge.size.y)), GOLD)
		text("时空反击 READY  ·  ×2.2", Vector2(56., rail_y + 21.), 14, GOLD, 0, ui, 1)
		rail_y += 38.
	if game.events and not game.arena.visible and not game.party.active and not in_br:
		if not game.events.active_boss.is_empty():
			var ab: Dictionary = game.events.active_boss
			var bfoe = ab.get("foe")
			if is_instance_valid(bfoe) and bfoe.hp > 0.0:
				var bw := 420.
				var bx := center.x - bw * 0.5
				var by := 84.
				draw_rect(Rect2(bx - 14., by - 26., bw + 28., 54.), Color("0a121ed8"))
				draw_rect(Rect2(bx - 14., by - 26., bw + 28., 54.), Color(String(ab.accent), 0.72), false, 1.3)
				text("外岛镇岛领主 · %s" % String(ab.name), Vector2(center.x, by - 7.), 16, Color(String(ab.accent)), 1, serif, 1)
				bar(Vector2(bx, by + 6.), bw, clampf(bfoe.hp / bfoe.max_hp, 0.0, 1.0), Color("ff5c48"), 7.)
				text("击败解锁传奇涂装 · %s  (%d / %d)" % [String(ab.paint_name), roundi(bfoe.hp), roundi(bfoe.max_hp)], Vector2(center.x, by + 24.), 12, Color(MILK, 0.85), 1, ui, 0)
		if game.events.rescue.get("active", false):
			var r_rem: int = game.events.rescue.foes.size()
			var r_dist := roundi(Vector2(game.events.rescue.xz).distance_to(game.pos))
			var rb := Rect2(42., rail_y, 276., 48.)
			draw_rect(rb, Color("1a0a10d8"))
			draw_rect(rb, Color("ff5c4c", 0.85), false, 1.2)
			draw_rect(Rect2(rb.position, Vector2(4., rb.size.y)), Color("ff4a3a"))
			text("随机奇遇 · 红色信号弹救援", Vector2(56., rail_y + 19.), 13, Color("ff9486"), 0, ui, 1)
			text("击败围攻机甲 · 剩余 %d  (%d m)" % [r_rem, r_dist], Vector2(56., rail_y + 39.), 14, WHITE, 0, ui, 1)
			rail_y += 56.
		elif not game.events.street.is_empty():
			var st: Dictionary = game.events.street
			var sb := Rect2(42., rail_y, 296., 48.)
			draw_rect(sb, Color("120a20d8"))
			draw_rect(sb, Color("ffbe48", 0.85), false, 1.2)
			draw_rect(Rect2(sb.position, Vector2(4., sb.size.y)), Color("ff3ea8"))
			if String(st.state) == "challenge":
				text("即兴挑衅 · 街头车神「夜影」", Vector2(56., rail_y + 19.), 13, GOLD, 0, ui, 1)
				text("左键鸣笛或加速 · 开启 600m 冲刺!", Vector2(56., rail_y + 39.), 14, WHITE, 0, ui, 1)
			else:
				var rem_m := maxi(0, roundi(float(st.race_len) - float(st.player_prog)))
				var gap_m := roundi(float(st.player_prog) - float(st.rival_prog))
				var gtxt := ("领先 +%dm" % gap_m) if gap_m >= 0 else ("落后 %dm" % gap_m)
				text("街头即兴飙车 · 距终点 %d m" % rem_m, Vector2(56., rail_y + 19.), 13, GOLD, 0, ui, 1)
				text("实时差距 · %s  (冠军 +180 币)" % gtxt, Vector2(56., rail_y + 39.), 14, MINT if gap_m >= 0 else Color("ff7868"), 0, ui, 1)
			rail_y += 56.
	if game.stunt_toast_time > 0. and not game.stunt_toast.is_empty():
		var sf := clampf(game.stunt_toast_time * 2.2, 0., 1.)
		var sw := ui.get_string_size(game.stunt_toast, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x + 34.
		var srect := Rect2(42., rail_y, sw, 34.)
		draw_rect(srect, Color(0.03, 0.09, 0.14, 0.84 * sf))
		draw_rect(srect, Color(game.stunt_toast_col, 0.58 * sf), false, 1.0)
		draw_rect(Rect2(srect.position, Vector2(3.5, srect.size.y)), Color(game.stunt_toast_col, sf))
		text(game.stunt_toast, Vector2(srect.position.x + 15., srect.position.y + 22.), 15, Color(game.stunt_toast_col, sf), 0, ui, 1)
		rail_y += 42.
	if game.notice_time > 0. and not game.notice.is_empty() and game.boss_intro_timer <= 0.0:
		var nf := clampf(minf(1., game.notice_time * 2.), 0., 1.)
		var nw := ui.get_string_size(game.notice, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x + 34.
		var nrect := Rect2(42., rail_y, nw, 34.)
		draw_rect(nrect, Color(0.03, 0.09, 0.14, 0.82 * nf))
		draw_rect(nrect, Color(GOLD, 0.52 * nf), false, 1.0)
		draw_rect(Rect2(nrect.position, Vector2(3.5, nrect.size.y)), Color(GOLD, nf))
		text(game.notice, Vector2(nrect.position.x + 15., nrect.position.y + 22.), 15, Color(GOLD, nf), 0, ui, 1)
		rail_y += 42.
	elif game.region_time>0. and not game.duel.danger and not game.racing and not has_banner and game.boss_intro_timer <= 0.0 and not (game.events and game.events.ring_combo_timer > 0.0):
		var alpha := minf(1.,game.region_time*1.33)
		var p := Vector2(center.x,size.y*.212)
		text(game.region,p,39,Color(MILK,alpha),1,serif)
		stroke(p+Vector2(-85,16),p+Vector2(85,16),Color(GOLD,alpha))
		diamond(p+Vector2(0,16),6.,Color(GOLD,alpha))
	if game.driving and game.car.drift_time > 0.22:
		text("DRIFT  %.1f s" % game.car.drift_time, Vector2(42., rail_y + 24.), 24, GOLD, 0, letters, 2)
		rail_y += 36.
	if game.boss_intro_timer > 0.0:
		var bi_a := sin(clampf(game.boss_intro_timer / 2.6, 0., 1.) * PI)
		var bar_h := 20.0 * bi_a
		draw_rect(Rect2(0., 0., size.x, bar_h), Color(0.02, 0.04, 0.07, 0.92 * bi_a))
		draw_rect(Rect2(0., size.y - bar_h, size.x, bar_h), Color(0.02, 0.04, 0.07, 0.92 * bi_a))
		var bp := Vector2(center.x, size.y * 0.27)
		var bpanel := Rect2(center.x - 270., bp.y - 54., 540., 116.)
		draw_rect(bpanel, Color(0.03, 0.07, 0.12, 0.78 * bi_a))
		draw_rect(bpanel, Color(game.boss_intro_col, 0.75 * bi_a), false, 1.3)
		text("OUTER ARCHIPELAGO  ·  WORLD BOSS", bp - Vector2(0., 32.), 13, Color(game.boss_intro_col, bi_a * 0.96), 1, letters, 1)
		text(game.boss_intro_title, bp + Vector2(0., 6.), 40, Color(WHITE, bi_a), 1, serif, 2)
		stroke(bp + Vector2(-156., 22.), bp + Vector2(156., 22.), Color(game.boss_intro_col, bi_a * 0.85), 1.6)
		text(game.boss_intro_sub, bp + Vector2(0., 46.), 14, Color(GOLD, bi_a * 0.96), 1, ui, 1)
	# Battle Royale Commercial Kill-Streak Elimination Callout Banner (First Blood / Double / Triple / Dominating!)
	if in_br and float(game.royale.kill_banner_timer) > 0.0:
		var br_kb = game.royale
		var kb_t: float = float(br_kb.kill_banner_timer)
		var kb_tot: float = maxf(0.1, float(br_kb.kill_banner_total))
		var kb_fade := clampf(minf(kb_t * 2.2, (kb_tot - kb_t) * 5.0 + 0.15), 0.0, 1.0)
		var kb_col: Color = br_kb.kill_banner_col
		var kb_title := String(br_kb.kill_banner_title)
		var kb_sub := String(br_kb.kill_banner_sub)
		var kb_w := clampf(maxf(serif.get_string_size(kb_title, HORIZONTAL_ALIGNMENT_LEFT, -1, 24).x, ui.get_string_size(kb_sub, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x) + 74., 340., 560.)
		var kb_y := 136. if (float(br_kb.storm_edge) > 0.02 or int(br_kb.alive_count()) <= 5) else 102.
		var kb_box := Rect2(center.x - kb_w * 0.5, kb_y, kb_w, 64.)
		draw_rect(kb_box, Color(0.03, 0.07, 0.13, 0.88 * kb_fade))
		draw_rect(Rect2(kb_box.position, Vector2(5.0, kb_box.size.y)), Color(kb_col, kb_fade))
		draw_rect(Rect2(kb_box.end.x - 5.0, kb_box.position.y, 5.0, kb_box.size.y), Color(kb_col, kb_fade))
		draw_rect(kb_box, Color(kb_col, 0.72 * kb_fade), false, 1.4)
		text(kb_title, Vector2(center.x, kb_y + 30.), 24, Color(kb_col, kb_fade), 1, serif, 2)
		text(kb_sub, Vector2(center.x, kb_y + 52.), 13, Color(MILK, 0.94 * kb_fade), 1, ui, 0)
	# Gilded Commercial Achievement Unlock Trophy Toast (Top-Center, zero overlap with compass!)
	if float(game.ach_toast_timer) > 0.0 and not in_br:
		var at_t: float = float(game.ach_toast_timer)
		var at_fade := clampf(minf(at_t * 2.2, (3.4 - at_t) * 4.5 + 0.15), 0.0, 1.0)
		var at_w := 396.
		var at_box := Rect2(center.x - at_w * 0.5, 96., at_w, 60.)
		draw_rect(at_box, Color(0.03, 0.08, 0.14, 0.90 * at_fade))
		draw_rect(Rect2(at_box.position, Vector2(at_box.size.x, 2.5)), Color(GOLD, at_fade))
		draw_rect(at_box, Color(GOLD, 0.72 * at_fade), false, 1.3)
		var crest := Vector2(at_box.position.x + 32., at_box.get_center().y)
		diamond(crest, 16., Color(GOLD, 0.25 * at_fade))
		diamond(crest, 10., Color(GOLD, at_fade))
		diamond(crest, 5., Color(WHITE, at_fade))
		text("成就解锁  ·  ACHIEVEMENT", Vector2(at_box.position.x + 60., at_box.position.y + 21.), 11, Color(GOLD, 0.92 * at_fade), 0, ui, 0)
		text("%s  ·  %s" % [String(game.ach_toast_title), String(game.ach_toast_sub)], Vector2(at_box.position.x + 60., at_box.position.y + 45.), 15, Color(WHITE, at_fade), 0, serif, 1)
		text("+%d 币" % int(game.ach_toast_reward), Vector2(at_box.end.x - 14., at_box.position.y + 44.), 14, Color(GOLD, at_fade), 2, letters, 1)
	# Arena Wave-Clear Intermission Fanfare Pill!
	if game.arena.visible and game.arena.interval > 0.0:
		var wb := Rect2(center.x - 216., 104., 432., 50.)
		draw_rect(wb, Color("071a28e4"))
		draw_rect(Rect2(wb.position, Vector2(4.0, wb.size.y)), MINT)
		draw_rect(Rect2(wb.end.x - 4.0, wb.position.y, 4.0, wb.size.y), MINT)
		draw_rect(wb, Color(MINT, 0.72), false, 1.3)
		text("WAVE %02d CLEARED  ·  波次肃清" % maxi(1, game.arena.wave), Vector2(center.x, wb.position.y + 22.), 17, GOLD, 1, serif, 1)
		text("生命与天风破已补给   ·   下一波倒计时 %d 秒" % ceili(game.arena.interval), Vector2(center.x, wb.position.y + 42.), 12, Color(MINT, 0.94), 1, ui, 0)
	# Live Aerial Sky-Ring Chain Combo Pill!
	if game.events and game.events.ring_combo_timer > 0.0 and not game.arena.visible and not game.party.active and not in_br:
		var rc_box := Rect2(center.x - 142., 96., 284., 38.)
		draw_rect(rc_box, Color("061928dc"))
		draw_rect(rc_box, Color(GOLD, 0.78), false, 1.3)
		text("苍穹穿环连击  ×%d    ·    %.1fs" % [game.events.ring_combo, game.events.ring_combo_timer], Vector2(center.x, rc_box.position.y + 21.), 14, GOLD, 1, ui, 1)
		bar(Vector2(rc_box.position.x + 12., rc_box.end.y - 8.), rc_box.size.x - 24., clampf(game.events.ring_combo_timer / 15.0, 0., 1.), MINT, 3.2)
	# Action-Game Commercial Style Combat Rank Badge (B 疾风 -> A 破浪 -> S 苍穹 -> SS 垂星 -> SSS 绝尘!)
	if game.duel.streak >= 2:
		var st_y := maxf(rail_y + 12., size.y * 0.44)
		var rk: int = game.duel.style_rank
		var rk_letters := ["C", "B", "A", "S", "SS", "SSS"]
		var rk_titles := ["连击", "疾风", "破浪", "苍穹", "垂星", "绝尘"]
		var rk_cols := [Color("9be8ff"), Color("64f4ff"), Color("5ef2a8"), GOLD, Color("ff9238"), Color("ff4ca8")]
		var rc: Color = rk_cols[clampi(rk, 0, 5)]
		var pulse_r: float = 1.0 + float(game.duel.style_flash) * 0.25
		var sbox := Rect2(28., st_y, 168., 64.)
		draw_rect(sbox, Color("061320cc"))
		draw_rect(Rect2(sbox.position, Vector2(4.0, sbox.size.y)), rc)
		draw_rect(sbox, Color(rc, 0.75 if game.duel.style_flash > 0.0 else 0.38), false, 1.3)
		text(rk_letters[clampi(rk, 0, 5)], Vector2(sbox.position.x + 16., st_y + 38.), roundi(32. * pulse_r), rc, 0, letters, 1)
		text(rk_titles[clampi(rk, 0, 5)], Vector2(sbox.position.x + 92., st_y + 24.), 15, WHITE, 0, serif, 1)
		text("%d HIT" % game.duel.streak, Vector2(sbox.position.x + 92., st_y + 44.), 13, GOLD, 0, letters, 0)
		bar(Vector2(sbox.position.x + 12., sbox.end.y - 9.), sbox.size.x - 24., clampf(game.duel.streak_time / 3.2, 0., 1.), rc, 3.0)

func story_comms(st):
	var ln: Dictionary = st.active_line
	var fade := clampf(minf(st.line_timer * 2.5, (st.line_duration - st.line_timer) * 4.0 + 0.15), 0.0, 1.0)
	var accent: Color = ln.accent
	var header: String = "%s   ·   %s" % [String(ln.speaker), String(ln.role)]
	var body: String = String(ln.text)
	var bw := clampf(maxf(ui.get_string_size(body, HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x + 64., 420.), 420., size.x - 160.)
	var rect := Rect2(center.x - bw * 0.5, size.y - 162., bw, 74.)
	draw_rect(rect, Color(0.03, 0.08, 0.13, 0.84 * fade))
	draw_rect(rect, Color(accent.r, accent.g, accent.b, 0.45 * fade), false, 1.0)
	draw_rect(Rect2(rect.position, Vector2(4.0, rect.size.y)), Color(accent.r, accent.g, accent.b, 0.95 * fade))
	# Animated 5-bar live encrypted comms voice equalizer
	var eq_x := rect.position.x + 18.
	var eq_y := rect.position.y + 24.
	for bi in 5:
		var bh := 4.0 + 9.0 * absf(sin(animation * 7.8 + float(bi) * 1.35))
		stroke(Vector2(eq_x + float(bi) * 5.0, eq_y - bh * 0.5), Vector2(eq_x + float(bi) * 5.0, eq_y + bh * 0.5), Color(accent, fade), 2.5)
	text(header, Vector2(eq_x + 34., rect.position.y + 29.), 14, Color(accent, fade), 0, ui, 1)
	text(body, Vector2(rect.position.x + 18., rect.position.y + 57.), 17, Color(MILK, fade), 0, ui, 1)

func story_banner(st):
	var fade := clampf(minf(st.banner_timer * 1.8, (st.banner_total - st.banner_timer) * 2.4), 0.0, 1.0)
	var p := Vector2(center.x, size.y * 0.215)
	text(st.banner_tag, p + Vector2(0, -40), 14, Color(MINT, fade * 0.92), 1, letters, 2)
	text(st.banner_title, p, 42, Color(MILK, fade), 1, serif, 3)
	stroke(p + Vector2(-128, 18), p + Vector2(128, 18), Color(GOLD, fade * 0.85), 1.6)
	diamond(p + Vector2(0, 18), 6.0, Color(GOLD, fade))
	text(st.banner_sub, p + Vector2(0, 44), 16, Color(GOLD, fade * 0.94), 1, ui, 2)

func radio_dial_toast(st):
	var station: Dictionary = st.RADIO_STATIONS[st.radio_index]
	var fade := clampf(minf(st.radio_toast_timer * 2.2, 1.0), 0.0, 1.0)
	var acc := Color(String(station.accent))
	var label := "%s   ·   %s" % [String(station.freq), String(station.name)]
	var sub := String(station.tagline)
	var w := maxf(ui.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x, ui.get_string_size(sub, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x) + 46.
	# Clean Forza/GTA bottom-left toast cleanly above speedometer (ZERO overlap with compass or Chapter Title!)
	var r := Rect2(42., size.y - 232., w, 54.)
	draw_rect(r, Color(0.03, 0.09, 0.14, 0.86 * fade))
	draw_rect(r, Color(acc, 0.52 * fade), false, 1.0)
	draw_rect(Rect2(r.position, Vector2(3.5, r.size.y)), Color(acc, fade))
	text(label, Vector2(r.position.x + 16., r.position.y + 24.), 17, Color(acc, fade), 0, ui, 1)
	text(sub, Vector2(r.position.x + 16., r.position.y + 44.), 13, Color(MILK, fade * 0.88), 0, ui, 0)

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
	var is_airdrop := false
	if game.royale and game.royale.active:
		var ad_p: Vector2 = game.royale.nearest_airdrop_xz()
		is_airdrop = ad_p.is_finite() and target.distance_to(ad_p) < 3.0
	diamond(p,11.5 if is_airdrop else 11.,INK)
	diamond(p,8.2 if is_airdrop else 8.,Color("ff7a38") if is_airdrop else GOLD)
	if is_airdrop: diamond(p,4.2,GOLD)
	if absf(angle)>1.32: text("‹" if angle<0. else "›",p+Vector2(signf(angle)*17.,6.),22,GOLD,1,letters)
	text(("空投 %dm" if is_airdrop else "%d m") % roundi(offset.length()),p+Vector2.DOWN*28.,14 if is_airdrop else 16,GOLD if is_airdrop else WHITE,1,ui if is_airdrop else letters)

func objective():
	var p := Vector2(size.x-51.,56.)
	if game.royale and game.royale.active:
		var br = game.royale
		var alive: int = br.alive_count()
		# Sleek Commercial Battle Royale Top-Right Counter (Alive + Eliminations + Storm Phase)
		var pill := Rect2(size.x - 284., 26., 242., 76.)
		draw_rect(pill, Color("071422c8"))
		draw_rect(pill, Color(GOLD if alive <= 5 else MINT, 0.55), false, 1.2)
		draw_rect(Rect2(pill.position, Vector2(3.5, pill.size.y)), GOLD if alive <= 5 else Color("ff8c42"))
		text("存活", Vector2(pill.position.x + 18., pill.position.y + 24.), 13, Color(MILK, 0.78), 0, ui, 0)
		text("%02d" % alive, Vector2(pill.position.x + 18., pill.position.y + 62.), 34, GOLD if alive <= 5 else WHITE, 0, letters, 1)
		text("/ %d" % br.TOTAL, Vector2(pill.position.x + 62., pill.position.y + 60.), 15, Color(MILK, 0.65), 0, letters, 0)
		stroke(Vector2(pill.position.x + 128., pill.position.y + 14.), Vector2(pill.position.x + 128., pill.end.y - 14.), Color(MILK, 0.22), 1.)
		text("淘汰", Vector2(pill.position.x + 146., pill.position.y + 24.), 13, Color(MILK, 0.78), 0, ui, 0)
		text("%d" % br.kills, Vector2(pill.position.x + 146., pill.position.y + 62.), 34, MINT, 0, letters, 1)
		var sec := maxi(0, ceili(br.phase_timer))
		var z_txt := ("第 %d 圈 · 风暴收缩 %02d:%02d" if br.shrinking else "第 %d 圈 · 缩圈倒计时 %02d:%02d") % [mini(br.phase + 1, br.PHASES.size()), sec / 60, sec % 60]
		var z_box := Rect2(size.x - 284., 108., 242., 48.)
		draw_rect(z_box, Color("071422c8"))
		draw_rect(Rect2(z_box.position, Vector2(3.5, z_box.size.y)), Color("c876ff") if br.shrinking else MINT)
		draw_rect(z_box, Color(MILK, 0.20), false, 1.0)
		text(z_txt, Vector2(size.x - 52., 128.), 14, Color("e8a6ff") if br.shrinking else WHITE, 2, ui, 1)
		text("M 战术地图  ·  V 召车  ·  Tab 退出", Vector2(size.x - 52., 148.), 12, Color(MINT, 0.92), 2, ui, 0)
		# Live 4-row Kill Feed!
		var fy := 166.
		for item in br.feed:
			var ffade := clampf(float(item.time) * 1.8, 0., 1.)
			var ft := String(item.text)
			var fw := ui.get_string_size(ft, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x + 24.
			var fr := Rect2(size.x - 42. - fw, fy, fw, 24.)
			draw_rect(fr, Color(0.03, 0.08, 0.14, 0.78 * ffade))
			draw_rect(Rect2(fr.end.x - 3., fr.position.y, 3., fr.size.y), Color(item.col, ffade))
			text(ft, Vector2(fr.end.x - 12., fy + 17.), 13, Color(item.col, ffade), 2, ui, 0)
			fy += 28.
		return
	if game.party.active:
		var field: Field = game.party.field
		var side := field.local.side
		var pcard := Rect2(size.x - 322., 24., 300., 136. if (not field.roaming and field.can_order(side)) else 108.)
		draw_rect(pcard, Color("061320c4"))
		draw_rect(Rect2(pcard.end.x - 3.5, pcard.position.y, 3.5, pcard.size.y), MINT)
		draw_rect(pcard, Color(MILK, 0.18), false, 1.0)
		var pp := Vector2(pcard.end.x - 18., 54.)
		if field.roaming:
			text("群岛共游    %d / 6" % game.progress.lit.size(),pp,22,MILK,2,serif)
			if game.goal>=0: text(game.world.site_name(game.goal)+"    ·    守卫 %d" % game.duel.remaining(game.goal),pp+Vector2.DOWN*30.,16,GOLD,2)
		else:
			text(Field.LABELS[game.party.kind]+"    %d : %d" % [field.scores[side],field.scores[1-side]],pp,22,MILK,2,serif)
			text("先得 %d 分    ·    剩余 %d 秒" % [field.limit,maxi(0,ceili(Field.LIMIT-field.elapsed))],pp+Vector2.DOWN*30.,16,GOLD,2)
			if field.can_order(side): text("指令  /  "+game.duel.ORDER_NAMES[game.duel.order],pp+Vector2.DOWN*86.,15,MINT,2)
		text("Tab  离队    ·    菜单不暂停",pp+Vector2.DOWN*58.,14,MILK,2)
		return
	if game.duo.active:
		var trial = game.duo.trial
		var dcard := Rect2(size.x - 318., 24., 296., 138.)
		draw_rect(dcard, Color("061320c4"))
		draw_rect(Rect2(dcard.end.x - 3.5, dcard.position.y, 3.5, dcard.size.y), RED if trial.open else BLUE)
		draw_rect(dcard, Color(MILK, 0.18), false, 1.0)
		var dp := Vector2(dcard.end.x - 18., 54.)
		var mode := "双人共鸣"
		if game.duo.bot: mode += " · "+Arena.LEVELS[trial.difficulty]
		text(mode+"    %d / 3" % (trial.stage+1),dp,21,MILK,2,serif)
		text("剩余  %d 秒     ·     Tab  离开" % maxi(0,ceili(trial.LIMIT-game.arena.elapsed)),dp+Vector2.DOWN*30.,15,GOLD,2)
		text("垂星之主   /   "+("可攻击" if trial.open else "屏障中"),dp+Vector2.DOWN*62.,16,MILK,2)
		bar(dp+Vector2(-236,80),236.,trial.boss.hp/trial.boss.max_hp,RED if trial.open else BLUE)
		for index in [1,2]: stroke(dp+Vector2(-78*index,75),dp+Vector2(-78*index,85),INK,3.)
		return
	if game.arena.visible:
		var arena: Arena = game.arena
		var team := arena.match_id==Arena.Match.TEAM
		var acard := Rect2(size.x - 294., 24., 272., 134. if (team and not game.duel.allies.is_empty()) else 108.)
		draw_rect(acard, Color("061320c4"))
		draw_rect(Rect2(acard.end.x - 3.5, acard.position.y, 3.5, acard.size.y), GOLD)
		draw_rect(acard, Color(MILK, 0.18), false, 1.0)
		var ap := Vector2(acard.end.x - 18., 54.)
		var title: String = Arena.NAMES[arena.match_id]
		if arena.match_id==Arena.Match.WAVES: title += "   %d / %d" % [arena.wave,Arena.WAVES.size()]
		if arena.match_id==Arena.Match.TEAM: title += "   "+arena.team_label()
		text(title,ap,22,WHITE,2,serif)
		var enemy := ap+Vector2(-53. if not team else -158.,30.)
		draw_circle(enemy+Vector2(-15,-7),8.,INK)
		draw_circle(enemy+Vector2(-15,-7),5.,RED)
		text("对手  %d" % game.duel.foes.size(),enemy,16,MILK)
		if team:
			diamond(ap+Vector2(-68,23),10.,INK)
			diamond(ap+Vector2(-68,23),7.,BLUE)
			text("队友  %d" % game.duel.allies.size(),ap+Vector2(-53,30),16,MILK)
		text(Arena.LEVELS[arena.difficulty]+"   ·   Tab 返回探索",ap+Vector2.DOWN*58.,14,GOLD,2)
		if team and not game.duel.allies.is_empty():
			text("指令  /  "+game.duel.ORDER_NAMES[game.duel.order],ap+Vector2.DOWN*86.,15,MINT,2)
		return
	if game.racing:
		var rcard := Rect2(size.x - 278., 24., 256., 116. if game.progress.best > 0. else 94.)
		draw_rect(rcard, Color("061320c4"))
		draw_rect(Rect2(rcard.end.x - 3.5, rcard.position.y, 3.5, rcard.size.y), GOLD)
		draw_rect(rcard, Color(MILK, 0.18), false, 1.0)
		var rp := Vector2(rcard.end.x - 18., 52.)
		text("环岛计时赛    %02d / %02d" % [game.gate,game.world.gates.size()],rp,19,GOLD,2)
		text(game.clock_text(game.lap_time),rp+Vector2.DOWN*38.,30,WHITE,2,letters)
		if game.progress.best>0.: text("最佳  "+game.clock_text(game.progress.best),rp+Vector2.DOWN*64.,15,MILK,2)
		return
	var line := "自由探索  ·  追寻遗落的风晶"
	if game.pin.is_finite(): line = "前往标记地点"
	elif game.goal>=0:
		var left: int = game.duel.remaining(game.goal)
		line = game.world.site_name(game.goal)+("  ·  击退守卫  ×%d" % left if left>0 else "  ·  点亮风塔")
	var shortcuts := DRIVE_HINTS if game.driving else FIELD_HINTS
	var total_w := 0.
	for item in shortcuts:
		total_w += maxf(24.,letters.get_string_size(item[0],HORIZONTAL_ALIGNMENT_LEFT,-1,13).x+14.)+7.+ui.get_string_size(item[1],HORIZONTAL_ALIGNMENT_LEFT,-1,14).x+18.
	var has_story_line: bool = game.world.story != null and not game.driving
	var ch_obj: String = game.world.story.current_objective() if has_story_line else ""
	var max_w := maxf(total_w, ui.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x + 28.)
	if has_story_line:
		max_w = maxf(max_w, ui.get_string_size("剧情 · " + ch_obj, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x + 28.)
	max_w = clampf(max_w + 26., 256., 440.)
	var card_h := 134. if has_story_line else 104.
	var card := Rect2(size.x - max_w - 22., 24., max_w, card_h)
	draw_rect(card, Color("061320c4"))
	draw_rect(Rect2(card.end.x - 3.5, card.position.y, 3.5, card.size.y), GOLD)
	draw_rect(card, Color(MILK, 0.18), false, 1.0)
	var tp := Vector2(card.end.x - 18., 52.)
	text("风塔共鸣  %d / 6" % game.progress.lit.size(),tp - Vector2(26., 0.),21,WHITE,2,serif,1)
	diamond(tp+Vector2(-10,-7),9.,GOLD,false)
	diamond(tp+Vector2(-10,-7),4.2,GOLD)
	text(line,tp+Vector2(0,28.),16,GOLD,2,ui,1)
	var cx := tp.x - total_w + 18.
	for index in shortcuts.size():
		cx += keycap(Vector2(cx,tp.y+58.),shortcuts[index][0],shortcuts[index][1])
	if has_story_line:
		text("剧情 · " + ch_obj, tp + Vector2(0, 86.), 13, Color(MINT, 0.96), 2, ui, 1)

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
		uvs.append((game.pos+dir*distance)/Island.SPAN+Vector2(.5,.5))
	draw_polygon(circle,PackedColorArray([Color(.9,.94,.91,.94)]),uvs,game.world.map_texture)
	# Crisp antialiased vector coastal highway ribbon using ~300-point cached polyline (22x faster than copying 6,703 baked points every frame!)
	if _road_cache_map != game.world.map_id or _road_cache.is_empty():
		_road_cache_map = game.world.map_id
		_road_cache.clear()
		var raw_pts: PackedVector2Array = game.world.track.get_baked_points()
		var stride := maxi(1, raw_pts.size() / 320)
		for ri in range(0, raw_pts.size(), stride):
			_road_cache.append(raw_pts[ri])
	var r_scale := radius / distance
	var road_seg := PackedVector2Array()
	var dist_sq := (distance * 0.98) * (distance * 0.98)
	for pt in _road_cache:
		var delta: Vector2 = pt - game.pos
		if delta.length_squared() < dist_sq:
			road_seg.append(p + delta * r_scale)
		elif road_seg.size() > 1:
			draw_polyline(road_seg, Color("071522bb"), 5.2, true)
			draw_polyline(road_seg, Color("f2e4b8ee"), 2.4, true)
			road_seg.clear()
		else:
			road_seg.clear()
	if road_seg.size() > 1:
		draw_polyline(road_seg, Color("071522bb"), 5.2, true)
		draw_polyline(road_seg, Color("f2e4b8ee"), 2.4, true)
	for sk in Island.SKY_ISLANDS:
		var sk_off: Vector2 = Vector2(sk.pos) - game.pos
		if sk_off.length() < distance + float(sk.r):
			draw_clipped_circle(p + sk_off * r_scale, float(sk.r) * r_scale, p, radius - 2.0, Color("72f6ff", 0.72), 1.6)
	# Subtle translucent player camera FOV cone
	var cam_dir := Vector2.UP.rotated(-game.yaw)
	var fov_l := p + cam_dir.rotated(-0.44) * (radius * 0.44)
	var fov_r := p + cam_dir.rotated(0.44) * (radius * 0.44)
	draw_colored_polygon(PackedVector2Array([p, fov_l, fov_r]), Color(MINT, 0.14))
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
	if game.royale and game.royale.active:
		var br = game.royale
		var scale_f := radius / distance
		# Draw live Storm Circle (violet) & Next Safe Zone (white) clipped razor-sharp inside the round radar bezel!
		var zc: Vector2 = p + (br.zone_center - game.pos) * scale_f
		var zr: float = br.zone_radius * scale_f
		draw_clipped_circle(zc, zr, p, radius - 1.5, Color("c86eff", 0.94), 2.4)
		var nc: Vector2 = p + (br.next_center - game.pos) * scale_f
		var nr: float = br.next_radius * scale_f
		if nr > 1.: draw_clipped_circle(nc, nr, p, radius - 1.5, Color(WHITE, 0.88), 1.6)
		var hc: Vector2 = p + (br.hot_zone_center - game.pos) * scale_f
		draw_clipped_circle(hc, br.hot_zone_radius * scale_f, p, radius - 1.5, Color("ff9e38", 0.72), 1.8)
		for box in br.loot_boxes:
			if box.opened: continue
			var boff: Vector2 = Vector2(box.pos.x, box.pos.z) - game.pos
			if boff.length() < distance:
				var bcol := Color("ffcf48") if int(box.tier) == 2 else (Color("d482ff") if int(box.tier) == 1 else Color("5ef4ff"))
				diamond(p + boff * scale_f, 5.2 if box.airdrop else 3.2, bcol)
			elif box.airdrop:
				var edge_pt: Vector2 = p + boff.normalized() * (radius - 4.0)
				diamond(edge_pt, 6.2, INK)
				diamond(edge_pt, 4.5, GOLD)
	elif game.world.story != null and not game.party.active:
		for t in game.world.story.terminals:
			var off: Vector2 = Vector2(t.pos.x, t.pos.z) - game.pos
			if off.length() < distance:
				var dot: Vector2 = p + off * radius / distance
				draw_rect(Rect2(dot - Vector2(3.5, 3.5), Vector2(7., 7.)), Color("5ef4eb", 0.45 if t.used else 0.96))
		for c in game.world.story.cafes:
			var off: Vector2 = Vector2(c.pos.x, c.pos.z) - game.pos
			if off.length() < distance:
				draw_circle(p + off * radius / distance, 4.0, Color("ffbe62"))
		for tr in game.world.story.speed_traps:
			var off: Vector2 = tr.xz - game.pos
			if off.length() < distance:
				diamond(p + off * radius / distance, 4.2, GOLD)
	if game.party.active: party_marks(p,game.pos,radius/distance,radius)
	else:
		if not game.driving:
			var car: Vector2 = game.car.flat()-game.pos
			if car.length()<distance and car.length()>16.:
				var dot := p+car*radius/distance
				draw_rect(Rect2(dot-Vector2(5,4),Vector2(10,8)),Color("e63640"))
		if game.boat and game.boat.visible and not game.boating:
			var bp: Vector2 = game.boat.flat() - game.pos
			if bp.length() < distance and bp.length() > 14.:
				diamond(p + bp * radius / distance, 5.2, MINT)
	var target: Vector2 = game.target()
	if target.is_finite(): marker(p+((target-game.pos)*radius/distance).limit_length(radius-4.),false)
	arrow(p,game.car.yaw if game.driving else (game.boat.yaw if game.boating else game.yaw))
	var hour: float = game.world.hour
	var bname: String = game.world.ecology.biome_name(game.car.position if game.driving else game.hero.position, game.world.underwater_active) if game.world.ecology else ""
	var stamp_txt := "%02d:%02d · %s · %s" % [floori(hour),int(fmod(hour,1.)*60.),Island.WEATHER_NAMES[game.world.weather],bname] if not bname.is_empty() else "%02d:%02d · %s" % [floori(hour),int(fmod(hour,1.)*60.),Island.WEATHER_NAMES[game.world.weather]]
	text(stamp_txt,p+Vector2(0.,118.),14,WHITE,1,ui,1)

func underwater_overlay():
	# Tidefall-inspired pelagic underwater Acoustics & Depth Telemetry HUD (clean frosted pills, ZERO mission-card overlap!)
	var depth := maxf(0.,Island.SEA-game.altitude)
	var ubox_l := Rect2(28., 172., 246., 54.)
	draw_rect(ubox_l, Color("041a28b8"))
	draw_rect(Rect2(ubox_l.position, Vector2(3.0, ubox_l.size.y)), MINT)
	text("MOON JELLY BAY   /   ACOUSTICS",Vector2(42.,191.),11,MINT,0,letters,1)
	text("沉月水母湾",Vector2(42.,217.),22,WHITE,0,serif,1)
	var hz := roundi(148.+24.*sin(animation*1.6)+depth*1.8)
	var ubox_r := Rect2(size.x - 242., 168., 220., 34.)
	draw_rect(ubox_r, Color("041a28c2"))
	draw_rect(Rect2(ubox_r.end.x - 3.0, ubox_r.position.y, 3.0, ubox_r.size.y), MINT)
	text("DEPTH  %.1f m   /   %d Hz" % [depth,hz],Vector2(ubox_r.end.x - 14., ubox_r.position.y + 22.),14,MINT,2,letters,1)
	# Live acoustic sonar waveform along bottom center
	var base := Vector2(center.x,size.y-108.)
	for i in range(-28,29):
		var env := exp(-float(i*i)/260.)
		var amp := (6.+24.*absf(sin(float(i)*.42+animation*4.5)*cos(float(i)*.19-animation*2.1)))*env
		var x := base.x+float(i)*6.5
		stroke(Vector2(x,base.y-amp),Vector2(x,base.y+amp),Color(MINT,.78),2.4)
	# Subtle translucent underwater sonar reticle ring
	var r := 68.+4.*sin(animation*2.2)
	draw_arc(center,r,0.,TAU,64,Color(MINT,.32),1.8,true)
	draw_arc(center,r*.35,0.,TAU,36,Color(MILK,.24),1.2,true)
	for i in 4:
		var d := Vector2.from_angle(i*PI*.5)
		stroke(center+d*(r-10.),center+d*(r+6.),Color(MINT,.55),1.8)

func draw_clipped_circle(c: Vector2, r: float, clip_c: Vector2, clip_r: float, col: Color, width: float):
	if r <= 0.5: return
	var d := c.distance_to(clip_c)
	if d > r + clip_r or d + clip_r < r - 1.0: return
	var segs := 96
	var prev := c + Vector2(r, 0.0)
	var prev_in := prev.distance_to(clip_c) <= clip_r
	for i in range(1, segs + 1):
		var a := TAU * float(i) / float(segs)
		var cur := c + Vector2(cos(a) * r, sin(a) * r)
		var cur_in := cur.distance_to(clip_c) <= clip_r
		if prev_in and cur_in:
			draw_line(prev, cur, col, width, true)
		prev = cur
		prev_in = cur_in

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
	var p := Vector2(78.,size.y-82.)
	if game.boating:
		var kmh := roundi(absf(game.boat.speed) * 3.6)
		var kts := roundi(absf(game.boat.speed) * 1.944)
		text("苍穹快艇  ·  " + ("水翼推进" if game.boat.boosting else "破浪巡航"), p + Vector2(-36, -62), 14, MINT, 0, ui, 1)
		text("%03d" % kmh, p + Vector2(-36, -10), 56, WHITE, 0, letters, 1)
		text("KM/H", p + Vector2(82, -14), 15, MINT, 0, letters, 1)
		text("%02d KTS" % kts, p + Vector2(150, -14), 15, Color(MILK, .88), 0, letters, 1)
		bar(p + Vector2(-34, 8), 184., game.boat.juice / 100., GOLD if game.boat.boosting else MINT, 4.)
		text("海洋尾流正常 · 可直航 5 座外海大陆" if kmh > 10 else "待命 · 按 W 破浪启航", p + Vector2(-34, 36), 14, Color(MILK, .85), 0, ui, 1)
		return
	if game.driving:
		var spd_ms: float = absf(float(game.car.speed))
		var kmh := roundi(spd_ms * 3.6)
		var alt := maxi(0,roundi(game.car.position.y-Island.SEA))
		# Forza-Grade Live Gear Badge + Color-Ramping RPM Bar!
		var gear_txt := "FLY" if game.car.aero_mode else ("R" if game.car.speed < -0.5 else ("N" if spd_ms < 0.6 else ("D5" if spd_ms >= 52. else ("D4" if spd_ms >= 38. else ("D3" if spd_ms >= 26. else ("D2" if spd_ms >= 14. else "D1"))))))
		var g_lo := 50. if spd_ms >= 52. else (36. if spd_ms >= 38. else (24. if spd_ms >= 26. else (12. if spd_ms >= 14. else 0.)))
		var g_hi := 84. if spd_ms >= 52. else (56. if spd_ms >= 38. else (40. if spd_ms >= 26. else (28. if spd_ms >= 14. else 15.)))
		var rpm_pct := clampf((spd_ms - g_lo) / maxf(1., g_hi - g_lo), 0.08, 1.0) if spd_ms > 0.6 else 0.08
		var rpm_col := Color("ff4c42") if rpm_pct > 0.86 else (GOLD if rpm_pct > 0.65 else MINT)
		var gbox := Rect2(p.x + 82., p.y - 58., 44., 24.)
		draw_rect(gbox, Color("071724d8"))
		draw_rect(gbox, Color(MINT if game.car.aero_mode else GOLD, 0.78), false, 1.2)
		text(gear_txt, Vector2(gbox.get_center().x, gbox.position.y + 17.), 13, MINT if game.car.aero_mode else GOLD, 1, letters, 0)
		text("赤隼  ·  "+("展翼飞行" if game.car.aero_mode else "陆地巡航"),p+Vector2(-36,-62),14,MINT if game.car.aero_mode else Color(MILK,.82),0,ui,1)
		text("%03d" % kmh,p+Vector2(-36,-10),56,WHITE,0,letters,1)
		text("KM/H",p+Vector2(82,-14),15,MINT,0,letters,1)
		text("ALT  +%03d m" % alt,p+Vector2(150,-14),15,Color(MILK,.88),0,letters,1)
		bar(p + Vector2(-34., 0.), 184., rpm_pct, rpm_col, 3.0)
		var status := "巡航"
		if game.car.aero_mode: status = "超频推进" if game.car.boosting else "悬停巡航"
		elif game.car.drifting: status = "漂移"
		elif game.car.braking: status = "制动"
		elif game.car.speed<-.5: status = "倒车"
		elif game.car.boosting: status = "超频"
		elif absf(game.car.speed)<.5: status = "待命"
		var energy := p+Vector2(-34,11)
		bar(energy,184.,game.car.juice/100.,GOLD if game.car.boost_recovering else MINT,4.)
		if game.car.boost_recovering and not game.car.boosting:
			var tick: Vector2 = energy+Vector2.RIGHT*1.84*game.car.BOOST_RESUME
			stroke(tick-Vector2.DOWN*6.,tick+Vector2.DOWN*6.,WHITE,2.)
			status += "  ·  能量恢复中"
		text(status,p+Vector2(-34,37),14,Color(MILK,.85),0,ui,1)
		if game.car.on_ice and not game.car.aero_mode:
			text("冰面低附着 · 极地漂移", p + Vector2(56, 36), 13, Color("9ce8ff"), 0, ui, 1)
		if game.royale and game.royale.active:
			var br = game.royale
			var ch_ratio := clampf(float(br.car_hp) / float(br.car_max_hp), 0.0, 1.0)
			var ch_col := Color("62ffaa") if ch_ratio > 0.5 else (GOLD if ch_ratio > 0.25 else Color("ff4c42"))
			bar(p + Vector2(-34, 54), 184., ch_ratio, ch_col, 4.)
			text("车体耐久 %d / %d" % [roundi(br.car_hp), roundi(br.car_max_hp)], p + Vector2(-34, 72), 13, ch_col, 0, ui, 1)
			if ch_ratio <= 0.25 and not br.car_wrecked:
				var w_alpha := 0.65 + 0.35 * sin(animation * 14.0)
				text("⚠ 引擎起火 · 即将爆炸 · 按 E 弃车!", Vector2(center.x, size.y * 0.24), 20, Color(1.0, 0.36, 0.28, w_alpha), 1, ui, 1)
		elif game.world.story != null and game.world.story.radio_index < 3:
			var rst: Dictionary = game.world.story.RADIO_STATIONS[game.world.story.radio_index]
			text("♪  %s  %s   (X 切台)" % [String(rst.freq), String(rst.name)], p + Vector2(-34, 58), 13, Color(String(rst.accent)), 0, ui, 1)
		return
	if game.gliding:
		var alt := maxi(0,roundi(game.altitude-Island.SEA))
		text("GLIDE   ·   %02d M/S   ·   ALT +%03d m" % [roundi(game.velocity.length()),alt],p+Vector2(-34,-58),14,MINT,0,letters,1)
		if game.world.ecology and game.world.ecology.sandstorm_tailwind().length_squared() > 0.25:
			text("沙暴顺风 · 滑翔加速 +68%", p + Vector2(-34, -78), 13, Color("ffcf68"), 0, ui, 1)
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
	var is_t2: bool = game.royale.has_tier2(id) if (game.royale and game.royale.active) else game.progress.has_weapon_tier2(id)
	var w_title: String = Avatar.NAMES[id] + ("  II" if is_t2 else "")
	text(w_title,p+Vector2(57,-2),25,GOLD if is_t2 else MILK,0,serif)
	# Compact live active Resonance Core Build badge beside weapon name (flashes bright on proc!)
	if not (game.royale and game.royale.active) and not game.party.active:
		var cb_idx := clampi(game.progress.core_build, 0, game.CORE_BUILDS.size() - 1)
		var cb: Dictionary = game.CORE_BUILDS[cb_idx]
		var cb_col := Color(String(cb.col))
		var proc_f: float = clampf(game.core_proc_flash, 0.0, 1.0)
		var cb_txt := "✦ " + String(cb.name)
		var cb_w := ui.get_string_size(cb_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x + 18.
		var cb_r := Rect2(p.x + 57., p.y - 46., cb_w, 22.)
		draw_rect(cb_r, Color(cb_col.r * 0.25, cb_col.g * 0.25, cb_col.b * 0.25, 0.72 + proc_f * 0.24) if proc_f > 0.05 else Color("061320b8"))
		draw_rect(cb_r, Color(GOLD if proc_f > 0.05 else cb_col, 0.55 + proc_f * 0.45), false, 1.2 + proc_f * 0.8)
		text(cb_txt, Vector2(cb_r.position.x + 9., cb_r.position.y + 15.), 12, WHITE if proc_f > 0.1 else cb_col, 0, ui, 0)
	for slot in Avatar.NAMES.size(): diamond(p+Vector2(65+slot*19,21),6.8 if slot==id else 4.65,c if slot==id else Color(INK,.81))
	var effect: String = Avatar.TYPES[id]
	if id==Avatar.BELL and remaining>0.: effect = "冷却  %.1f s" % game.duel.ward_cooldown
	text("1 – 8",p+Vector2(-34,59),16,MINT,0,letters)
	text("切换   /   "+effect,p+Vector2(15,59),16,MILK)
	if game.royale and game.royale.active:
		var br = game.royale
		var bp := p + Vector2(-36., -92. if not game.gliding else -118.)
		var pill_m := Rect2(bp, Vector2(106., 28.))
		var pill_g := Rect2(bp + Vector2(112., 0.), Vector2(102., 28.))
		var pill_s := Rect2(bp + Vector2(220., 0.), Vector2(118., 28.))
		draw_rect(pill_m, Color("071822cc"))
		draw_rect(pill_m, Color("6effcc" if br.medkits > 0 else "607080", 0.65), false, 1.1)
		text("X 医疗 ×%d" % br.medkits, pill_m.position + Vector2(53., 19.), 12, Color("86ffe0") if br.medkits > 0 else Color("788894"), 1, ui, 0)
		draw_rect(pill_g, Color("071822cc"))
		draw_rect(pill_g, Color("ff9e58" if br.grenades > 0 else "607080", 0.65), false, 1.1)
		text("C 手雷 ×%d" % br.grenades, pill_g.position + Vector2(51., 19.), 12, Color("ffbe78") if br.grenades > 0 else Color("788894"), 1, ui, 0)
		draw_rect(pill_s, Color("071822cc"))
		draw_rect(pill_s, Color("86f8ff" if br.smokes > 0 else "607080", 0.65), false, 1.1)
		text("Shift+C 烟 ×%d" % br.smokes, pill_s.position + Vector2(59., 19.), 12, Color("9ef8ff") if br.smokes > 0 else Color("788894"), 1, ui, 0)
		if float(br.heal_cast) > 0.0:
			var pct := clampf(1.0 - float(br.heal_cast) / float(br.heal_total), 0.0, 1.0)
			var cc := center + Vector2(0., 76.)
			draw_circle(cc, 34., Color(0.03, 0.09, 0.14, 0.80))
			draw_arc(cc, 30., 0., TAU, 48, Color(1., 1., 1., 0.16), 4.0, true)
			draw_arc(cc, 30., -PI * 0.5, -PI * 0.5 + TAU * pct, 48, Color("68ffce"), 4.6, true)
			text("%.1fs" % float(br.heal_cast), cc + Vector2(0., 6.), 15, WHITE, 1, letters, 1)
			text("正在使用战术医疗护盾包...", cc + Vector2(0., 52.), 14, Color("84ffeb"), 1, ui, 1)

func crosshair():
	var gap: float = 7.+game.duel.cooldown*12.
	draw_circle(center,3.,Color(INK,.74))
	draw_circle(center,1.8,WHITE)
	for i in 4:
		var d := Vector2.from_angle(i*PI*.5)
		stroke(center+d*gap,center+d*(gap+7.),Color(INK,.56),3.75)
		stroke(center+d*gap,center+d*(gap+7.),WHITE,1.89)
		if game.duel.headshot_mark > 0.:
			var hsm := clampf(game.duel.headshot_mark / .28, 0., 1.)
			var hd := d.rotated(PI * .25)
			stroke(center + hd * (8. + (1. - hsm) * 5.), center + hd * (22. + hsm * 9.), Color(INK, 0.72 * hsm), 4.8)
			stroke(center + hd * (8. + (1. - hsm) * 5.), center + hd * (22. + hsm * 9.), Color("ff4438", hsm), 3.0)
		elif game.duel.hit_mark>0.:
			var hm := clampf(game.duel.hit_mark / .22, 0., 1.)
			d = d.rotated(PI*.25)
			var inner := 7. + (1. - hm) * 4.
			var outer := 16. + hm * 7.
			stroke(center+d*inner,center+d*outer,Color(INK,.62*hm),4.2)
			stroke(center+d*inner,center+d*outer,Color(GOLD,hm),2.6)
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
		if not game.arena.visible and not game.party.active and not foe.ally and not foe.alert and foe.hp >= foe.max_hp and foe.flat().distance_to(game.pos) > 28.: continue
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
		elif foe.broken > 0.: label = "破韧 ×1.55"
		elif foe.windup > 0. and foe.windup <= 0.36: label = "✦ 闪避!"
		elif foe.windup>0.: label = "!"
		elif foe.kind==2: label = String(foe.get_meta("outer_boss_name")) if foe.has_meta("outer_boss_name") else "垂星之主"
		elif foe.has_meta("royale_name"): label = String(foe.get_meta("royale_name"))
		elif game.arena.visible or foe.site==-2: label = "巡刃机" if foe.kind==0 else "浮游机"
		var lift := 7. if compact else 30.
		var box_half := half if label.is_empty() else maxf(half, ui.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x * 0.5 + 8.)
		var box := Rect2(p-Vector2(box_half+5.,lift),Vector2(box_half*2.+10.,lift+6.))
		box = place_label(box,blocked,used,foe.alert)
		if not box.has_area(): continue
		p = Vector2(box.get_center().x,box.position.y+lift)
		if not label.is_empty():
			var dodge_glint := label == "✦ 闪避!"
			var broken_tag := label.begins_with("破韧")
			var warning := label == "!" or dodge_glint
			var tag_rect := Rect2(box.position,Vector2(box.size.x,27))
			markers.draw_rect(tag_rect,Color(INK,.92 if focus or dodge_glint else .76))
			if dodge_glint or broken_tag:
				markers.draw_rect(tag_rect, GOLD if dodge_glint else MINT, false, 1.4)
			text(label,p+Vector2.UP*10.,20 if label=="!" else 15,GOLD if focus or warning or foe.kind==2 else (MINT if broken_tag else MILK),1,letters if label=="!" else ui,0,markers)
		bar(p-Vector2(half,0),half*2.,foe.hp/foe.max_hp,BLUE if foe.ally else RED,4.,markers)
		if not foe.ally and not compact:
			var p_ratio: float = clampf(foe.broken / 2.65, 0., 1.) if foe.broken > 0. else clampf(foe.poise / maxf(1., foe.max_poise), 0., 1.)
			bar(p-Vector2(half,-6.),half*2.,p_ratio,MINT if foe.broken > 0. else GOLD,2.,markers)
	for n in game.fx.numbers:
		if not cam.is_position_behind(n.at):
			var heavy: bool = n.get("heavy", false)
			var pop := 1.0 + 0.38 * exp(-n.age * 16.0)
			var fsz := roundi((30. if heavy else 23.) * pop)
			var offset := Vector2(28. + n.age * 36., -10. - n.age * 14.)
			var alpha := 1. - smoothstep(.38, .72, n.age)
			text(n.text, cam.unproject_position(n.at) + offset, fsz, Color(n.color, alpha), 1, letters, 5 if heavy else 3, markers)
	# Floating comic-glass overhead chatter & reaction bubbles for Living World citizens!
	if game.notice_time > 0.0 or game.stunt_toast_time > 0.0:
		used.append(Rect2(20.0, 178.0, 560.0, 132.0))
	if float(game.city_buff_timer) > 0.0 or (game.events and game.events.city_circuit.get("active", false)):
		used.append(Rect2(center.x - 230.0, 96.0, 460.0, 74.0))
	if game.world.life and not game.arena.visible and not game.party.active:
		for c in game.world.life.citizens:
			var msg: String = c.bubble
			if msg.is_empty(): continue
			var cnode: Node3D = c.node
			if not cnode.visible: continue
			var anchor := cnode.position + Vector3.UP * 2.15
			var dist := cam.global_position.distance_to(anchor)
			if dist > 48.0 or cam.is_position_behind(anchor): continue
			var sp := cam.unproject_position(anchor)
			if not Rect2(64., 92., size.x - 128., size.y - 196.).has_point(sp): continue
			var label := "%s：%s" % [String(c.name), msg]
			var tw := ui.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x + 24.
			var box := place_label(Rect2(sp.x - tw * 0.5, sp.y - 34., tw, 28.), blocked, used, true)
			if not box.has_area(): continue
			var fade := clampf(minf(float(c.bubble_time) * 1.8, (1.0 - smoothstep(36.0, 48.0, dist))), 0.0, 1.0)
			var col: Color = c.bubble_col
			markers.draw_rect(box, Color(0.03, 0.09, 0.15, 0.84 * fade))
			markers.draw_rect(box, Color(col.r, col.g, col.b, 0.56 * fade), false, 1.1)
			markers.draw_rect(Rect2(box.position, Vector2(3.0, box.size.y)), Color(col, fade))
			var tip := Vector2(clampf(sp.x, box.position.x + 12., box.end.x - 12.), box.end.y)
			markers.draw_colored_polygon(PackedVector2Array([tip + Vector2(-5., 0.), tip + Vector2(5., 0.), tip + Vector2(0., 6.)]), Color(0.03, 0.09, 0.15, 0.84 * fade))
			text(label, Vector2(box.position.x + 12., box.position.y + 19.), 14, Color(col, fade), 0, ui, 0, markers)
	# Floating driver reaction bubbles above bumped/honked civilian traffic cars!
	if not game.arena.visible and not game.party.active:
		var car_lists: Array = []
		if game.world.story: car_lists.append(game.world.story.highway_cars)
		car_lists.append(game.world.traffic)
		for lst in car_lists:
			for tc in lst:
				var dmsg: String = String(tc.get("bubble", ""))
				if dmsg.is_empty(): continue
				var tnode: Node3D = tc.node
				if not is_instance_valid(tnode) or not tnode.visible: continue
				var anchor := tnode.position + Vector3.UP * 2.15
				var dist := cam.global_position.distance_to(anchor)
				if dist > 48.0 or cam.is_position_behind(anchor): continue
				var sp := cam.unproject_position(anchor)
				if not Rect2(64., 92., size.x - 128., size.y - 196.).has_point(sp): continue
				var label := "%s司机：%s" % [String(tc.get("label", "路人")), dmsg]
				var tw := ui.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x + 24.
				var box := place_label(Rect2(sp.x - tw * 0.5, sp.y - 34., tw, 28.), blocked, used, true)
				if not box.has_area(): continue
				var fade := clampf(minf(float(tc.get("bubble_t", 0.0)) * 1.8, (1.0 - smoothstep(36.0, 48.0, dist))), 0.0, 1.0)
				var col := Color("ffcf68")
				markers.draw_rect(box, Color(0.05, 0.08, 0.14, 0.88 * fade))
				markers.draw_rect(box, Color(col.r, col.g, col.b, 0.68 * fade), false, 1.1)
				markers.draw_rect(Rect2(box.position, Vector2(3.0, box.size.y)), Color(col, fade))
				text(label, Vector2(box.position.x + 12., box.position.y + 19.), 14, Color(col, fade), 0, ui, 0, markers)

func map_rect() -> Rect2:
	var width := minf(size.y-138.,size.x*.64)
	return Rect2(size.x*.635-width*.5,center.y-width*.5,width,width)

func on_map(pos: Vector2) -> Vector2:
	var rect := map_rect()
	return rect.get_center()+pos*rect.size.x/Island.SPAN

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
	var length := rect.size.x*1000./Island.SPAN
	return Rect2(rect.end-Vector2(length+24.,28.),Vector2(length,3.))

func pick(mouse: Vector2):
	var rect := map_rect()
	if not rect.has_point(mouse): return
	if game.royale and game.royale.active:
		game.pin = ((mouse-rect.get_center())*Island.SPAN/rect.size.x).clamp(Vector2.ONE*-Island.EDGE,Vector2.ONE*Island.EDGE)
		game.switch(game.Mode.PLAY)
		return
	var closest := map_target(mouse)
	if closest>=-1:
		if closest<0 or closest in game.progress.lit: game.travel(closest)
		else:
			game.pin = Island.SITES[closest]
			game.switch(game.Mode.PLAY)
		return
	# Click an unlocked Outer-Continent Fast-Travel Waypoint Beacon on the Atlas!
	if game.events:
		for ob in game.events.outer_beacons:
			var op := on_map(Vector2(ob.xz))
			if mouse.distance_to(op) < 18.0:
				if ob.unlocked:
					var dest := Vector2(ob.xz) + Vector2(6.0, 6.0)
					game.relocate(dest)
					game.car.park(game.world, dest + Vector2(5.0, -4.0), game.yaw)
					game.switch(game.Mode.PLAY)
					game.fx.pulse(game.hero.position + Vector3.UP * 0.6, "64fbff", 10.0)
					game.sound.play("orb", -10., 1.18)
					game.notify("已传送至外海大陆 · %s" % String(ob.name), 3.0)
				else:
					game.pin = Vector2(ob.xz)
					game.switch(game.Mode.PLAY)
				return
	game.pin = ((mouse-rect.get_center())*Island.SPAN/rect.size.x).clamp(Vector2.ONE*-Island.EDGE,Vector2.ONE*Island.EDGE)
	game.switch(game.Mode.PLAY)

func chart():
	draw_rect(Rect2(Vector2.ZERO,size),Color("071b29ea"))
	var root := Vector2(size.x*.055,center.y-249.)
	text("风屿全境 · " + Island.MAP_SHORT[game.world.map_id],root,36,MILK,0,serif,0)
	var km := Island.SPAN / 1000.
	text("%.2f KM × %.2f KM   /   %.1f KM²" % [km, km, km * km],root+Vector2(2,36),14,GOLD,0,letters,0)
	var rows := ["启程地 · 点击返回","已共鸣 · 点击传送","待点亮 · 点击追踪","风晶 · 永久强化","环岛赛道 · %.2f km" % (game.world.track.get_baked_length()/1000.)]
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
	if game.events and not game.party.active and not (game.royale and game.royale.active):
		for ob in game.events.outer_beacons:
			var op := on_map(Vector2(ob.xz))
			marker(op, bool(ob.unlocked))
		if game.events.rescue.get("active", false):
			var rp := on_map(Vector2(game.events.rescue.xz))
			draw_circle(rp, 7.5, Color("ff4238", 0.35))
			draw_circle(rp, 4.2, Color("ff5c4c"))
	if game.world.story != null and not game.party.active and not (game.royale and game.royale.active):
		for tr in game.world.story.speed_traps:
			var tp := on_map(tr.xz)
			diamond(tp, 5.2, Color(INK, 0.8))
			diamond(tp, 3.6, GOLD)
		for c in game.world.story.cafes:
			var cp := on_map(Vector2(c.pos.x, c.pos.z))
			draw_circle(cp, 5.5, Color(INK, 0.85))
			draw_circle(cp, 3.8, Color("ffbe62"))
		for t in game.world.story.terminals:
			var ep := on_map(Vector2(t.pos.x, t.pos.z))
			draw_rect(Rect2(ep - Vector2(5., 5.), Vector2(10., 10.)), Color(INK, 0.85))
			draw_rect(Rect2(ep - Vector2(3.5, 3.5), Vector2(7., 7.)), Color("5ef4eb", 0.45 if t.used else 1.0))
	if not game.party.active and not game.driving:
		var cp_car := on_map(game.car.flat())
		draw_rect(Rect2(cp_car - Vector2(5., 3.5), Vector2(10., 7.)), Color("e63640"))
	# Non-overlapping pill labels for all Main Sites, 5 Outer Continents & 5 Floating Sky Islands!
	var placed_boxes: Array[Rect2] = []
	var place_atlas_label := func(lbl: String, anchor_p: Vector2, pref_dy: float, fsize: int, col: Color, border_col: Color):
		var tw := ui.get_string_size(lbl, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize).x + 14.
		var th := float(fsize) + 6.
		var candidates := [Vector2(0., pref_dy), Vector2(0., -pref_dy), Vector2(tw * 0.5 + 12., 0.), Vector2(-tw * 0.5 - 12., 0.), Vector2(0., pref_dy + 20.), Vector2(0., -pref_dy - 20.)]
		var chosen := anchor_p + Vector2(0., pref_dy)
		for cand in candidates:
			var cp: Vector2 = anchor_p + cand
			var bx := Rect2(cp.x - tw * 0.5, cp.y - th * 0.5, tw, th)
			if bx.position.x < rect.position.x + 4. or bx.end.x > rect.end.x - 4. or bx.position.y < rect.position.y + 4. or bx.end.y > rect.end.y - 4.:
				continue
			var hit := false
			for pb in placed_boxes:
				if pb.intersects(bx.grow(2.)):
					hit = true
					break
			if not hit:
				chosen = cp
				break
		var final_box := Rect2(chosen.x - tw * 0.5, chosen.y - th * 0.5, tw, th)
		placed_boxes.append(final_box)
		draw_rect(final_box, Color("061320cf"))
		draw_rect(final_box, border_col, false, 1.0)
		text(lbl, Vector2(chosen.x, chosen.y + float(fsize) * 0.34), fsize, col, 1, ui, 0)
	for i in Island.SITES.size():
		var p := on_map(Island.SITES[i])
		marker(p,i in game.progress.lit)
		var hovered := target==i
		place_atlas_label.call(game.world.site_name(i), p, -22., 16 if hovered else 14, GOLD if hovered else WHITE, Color(GOLD if hovered else MINT, 0.65))
		if hovered and not (game.royale and game.royale.active): text(prompt if i in game.progress.lit else "追踪",p+Vector2(0,52 if i==0 else 39),15,MILK,1)
	for isle in Island.OUTER_ISLES:
		var ip := on_map(isle.pos)
		place_atlas_label.call(String(isle.name), ip, 24., 13, Color("fff0c8"), Color(GOLD, 0.52))
	for sk in Island.SKY_ISLANDS:
		var sp := on_map(sk.pos)
		draw_arc(sp, 7.5, 0., TAU, 24, Color("76f7ff", 0.92), 1.6, true)
		place_atlas_label.call(String(sk.name), sp, -20., 11, Color("8cf8ff"), Color("76f7ff", 0.48))
	if game.boat and game.boat.visible:
		var b_map := on_map(game.boat.flat())
		diamond(b_map, 6.2, MINT)
	# Interactive Frosted-Glass Hover Telemetry Card on M World Atlas!
	var mpos := get_local_mouse_position()
	var hover_title := ""
	var hover_sub := ""
	var hover_tag := ""
	var hover_col := MINT
	if game.events:
		for ob in game.events.outer_beacons:
			var op := on_map(Vector2(ob.xz))
			if mpos.distance_to(op) < 22.0:
				var bid: int = int(ob.id)
				var boss_d: Dictionary = game.events.outer_bosses[bid] if bid < game.events.outer_bosses.size() else {}
				hover_title = String(ob.name)
				hover_sub = ("已解锁 · 点击直达传送" if ob.unlocked else "未解锁 · 点击追踪导航")
				if not boss_d.is_empty():
					hover_tag = ("镇岛领主已讨伐 · 漆面「%s」已解锁" if boss_d.defeated else "镇岛领主：%s  (掉落: %s)") % ([String(boss_d.paint_name)] if boss_d.defeated else [String(boss_d.name), String(boss_d.paint_name)])
				hover_col = MINT if ob.unlocked else GOLD
				break
	if hover_title.is_empty():
		for sk in Island.SKY_ISLANDS:
			if mpos.distance_to(on_map(sk.pos)) < 18.0:
				hover_title = "天空浮岛 · " + String(sk.name)
				hover_sub = "海拔 +%dm · 沿青色气流柱滑翔登岛" % roundi(float(sk.y))
				hover_tag = "含高空星晶遗物 (+120 币)"
				hover_col = Color("86f8ff")
				break
	if not hover_title.is_empty():
		var cw := 284.
		var ch := 76. if not hover_tag.is_empty() else 54.
		var cx := clampf(mpos.x + 18., 16., size.x - cw - 16.)
		var cy := clampf(mpos.y - ch * 0.5, 16., size.y - ch - 16.)
		var hbox := Rect2(cx, cy, cw, ch)
		draw_rect(hbox, Color("071522eb"))
		draw_rect(hbox, Color(hover_col, 0.80), false, 1.3)
		draw_rect(Rect2(hbox.position, Vector2(3.5, hbox.size.y)), hover_col)
		text(hover_title, Vector2(cx + 14., cy + 21.), 15, WHITE, 0, serif, 0)
		text(hover_sub, Vector2(cx + 14., cy + 41.), 12, hover_col, 0, ui, 0)
		if not hover_tag.is_empty():
			text(hover_tag, Vector2(cx + 14., cy + 61.), 12, Color(MILK, 0.88), 0, ui, 0)
	if game.royale and game.royale.active:
		var br = game.royale
		var zc := on_map(br.zone_center)
		var zr: float = br.zone_radius * rect.size.x / Island.SPAN
		draw_arc(zc, zr, 0., TAU, 96, Color("d47aff", 0.95), 2.8, true)
		var nc := on_map(br.next_center)
		var nr: float = br.next_radius * rect.size.x / Island.SPAN
		if nr > 1.5: draw_arc(nc, nr, 0., TAU, 72, WHITE, 2.0, true)
		for box in br.loot_boxes:
			if box.opened: continue
			if box.airdrop or int(box.tier) == 2:
				var bp := on_map(Vector2(box.pos.x, box.pos.z))
				diamond(bp, 8.0 if box.airdrop else 5.0, GOLD)
				if box.airdrop: text("空投", bp + Vector2(0, -12), 13, GOLD, 1, ui, 2)
	draw_circle(on_map(Island.START),7.,WHITE)
	if target==-1: text("启程地 · "+prompt,on_map(Island.START)+Vector2(0,36),15,GOLD,1)
	if game.party.active: party_marks(rect.get_center(),Vector2.ZERO,rect.size.x/Island.SPAN,rect.size.x)
	if game.pin.is_finite(): diamond(on_map(game.pin),17.,GOLD,false)
	arrow(on_map(game.pos),game.yaw)
	text("N",Vector2(rect.end.x-24.,rect.position.y+33.),21,MILK,1,letters)
	var scale_bar := map_scale()
	stroke(scale_bar.position,scale_bar.position+Vector2.RIGHT*scale_bar.size.x,WHITE,scale_bar.size.y)
	text("1 km",scale_bar.position+Vector2(0,-12),14,MILK,0,letters)

func photo_overlay():
	if game.photo_flash > 0.02:
		draw_rect(Rect2(Vector2.ZERO, size), Color(1., 1., 1., game.photo_flash * 0.85))
	if not game.photo_ui: return
	# Commercial Cinema Viewfinder: Rule-of-Thirds grid + corner brackets + live lens telemetry!
	var pad := 34.
	var frame := Rect2(pad, pad, size.x - pad * 2., size.y - pad * 2.)
	var gc := Color(1., 1., 1., 0.16)
	for i in [1, 2]:
		var gx := frame.position.x + frame.size.x * float(i) / 3.0
		var gy := frame.position.y + frame.size.y * float(i) / 3.0
		draw_line(Vector2(gx, frame.position.y), Vector2(gx, frame.end.y), gc, 1.0)
		draw_line(Vector2(frame.position.x, gy), Vector2(frame.end.x, gy), gc, 1.0)
	var br := 22.
	for sx: float in [0.0, 1.0]:
		for sy: float in [0.0, 1.0]:
			var cx := lerpf(frame.position.x, frame.end.x, sx)
			var cy := lerpf(frame.position.y, frame.end.y, sy)
			var dx := 1.0 if sx < 0.5 else -1.0
			var dy := 1.0 if sy < 0.5 else -1.0
			draw_line(Vector2(cx, cy), Vector2(cx + dx * br, cy), GOLD, 2.0)
			draw_line(Vector2(cx, cy), Vector2(cx, cy + dy * br), GOLD, 2.0)
	var mm := roundi(clampf(1800.0 / maxf(20.0, game.photo_fov), 20.0, 85.0))
	var fname: String = game.PHOTO_FILTERS[game.photo_filter]
	var h_val: float = game.world.hour
	var top_bar := Rect2(frame.position.x, frame.position.y - 2., 348., 30.)
	draw_rect(top_bar, Color("06121cc8"))
	text("风屿摄影模式  ·  %dmm  f/1.8  ·  %02d:%02d  ·  %s" % [mm, floori(h_val), int(fmod(h_val, 1.) * 60.), fname], top_bar.position + Vector2(12., 20.), 13, GOLD, 0, ui, 0)
	var bot_txt := "WASD 运镜 · Q/E 升降 · 滚轮变焦 · F 滤镜 · T 时间 · F5 天气 · 空格 拍摄 · H 隐藏框 · P 退出"
	var bw := ui.get_string_size(bot_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x + 32.
	var bot_bar := Rect2(center.x - bw * 0.5, frame.end.y - 34., bw, 30.)
	draw_rect(bot_bar, Color("06121cd4"))
	draw_rect(bot_bar, Color(MINT, 0.42), false, 1.0)
	text(bot_txt, Vector2(center.x, bot_bar.position.y + 20.), 13, MILK, 1, ui, 0)

func garage_panel_rect() -> Rect2:
	return Rect2(26., 26., 564., maxf(648., size.y - 52.))

func garage_card_rect(idx: int) -> Rect2:
	var p := garage_panel_rect()
	if idx < 4:
		var col := idx % 2
		var row := idx / 2
		var cw := 258.
		var ch := 64.
		return Rect2(p.position.x + 18. + float(col) * (cw + 12.), p.position.y + 102. + float(row) * (ch + 8.), cw, ch)
	var ci := idx - 4
	var cw3 := 168.
	var ch3 := 74.
	return Rect2(p.position.x + 18. + float(ci) * (cw3 + 12.), p.position.y + 266., cw3, ch3)

func garage_core_rect(idx: int) -> Rect2:
	var p := garage_panel_rect()
	var cw := 258.
	var ch := 48.
	return Rect2(p.position.x + 18. + float(idx % 2) * (cw + 12.), p.position.y + 372. + float(idx / 2) * (ch + 8.), cw, ch)

func garage_paint_rect(idx: int) -> Rect2:
	var p := garage_panel_rect()
	var sw := 48.
	var sh := 34.
	var gap := 12.
	return Rect2(p.position.x + 18. + float(idx) * (sw + gap), p.position.y + 510., sw, sh)

func garage_close_rect() -> Rect2:
	var p := garage_panel_rect()
	return Rect2(p.position.x + 18., p.end.y - 52., p.size.x - 36., 38.)

func garage_menu():
	# Forza-Horizon Style Left-Dock Frosted Showroom Panel + Unobstructed Live 3D Ferrari GT Turntable on Right!
	var scrim_w := size.x * 0.56
	draw_polygon(
		PackedVector2Array([Vector2(0., 0.), Vector2(scrim_w, 0.), Vector2(scrim_w, size.y), Vector2(0., size.y)]),
		PackedColorArray([Color(0.02, 0.06, 0.11, 0.72), Color(0.02, 0.06, 0.11, 0.0), Color(0.02, 0.06, 0.11, 0.0), Color(0.02, 0.06, 0.11, 0.72)])
	)
	var panel := garage_panel_rect()
	draw_rect(panel, Color("071522e8"))
	draw_rect(panel, Color(MINT, 0.36), false, 1.2)
	stroke(panel.position, panel.position + Vector2.RIGHT * panel.size.x, GOLD, 2.4)
	text("赤 隼 展 台  ·  改 装 工 坊", Vector2(panel.position.x + 20., panel.position.y + 42.), 28, MILK, 0, serif, 0)
	text("SKYWAKE 3D SHOWROOM & FORGE", Vector2(panel.position.x + 22., panel.position.y + 64.), 11, Color(MINT, 0.88), 0, letters, 0)
	# Live credits wallet pill top-right of dock
	var wallet := Rect2(panel.end.x - 182., panel.position.y + 18., 164., 42.)
	draw_rect(wallet, Color("0d2638f2"))
	draw_rect(wallet, Color(GOLD, 0.68), false, 1.2)
	diamond(wallet.position + Vector2(20., 21.), 6.5, GOLD)
	text("%d 风屿币" % game.progress.credits, wallet.position + Vector2(36., 28.), 17, GOLD, 0, ui, 0)
	# Section 1: Weapons Tier II (1..4) & Section 2: Supercar Tuning (5..7)
	text("兵器二阶进化  ·  1–4", Vector2(panel.position.x + 20., panel.position.y + 92.), 13, MINT, 0, ui, 0)
	var short_titles := ["流岚刀 · 居合残月", "星弦弓 · 三矢追风", "惊雷拳 · 雷暴连击", "脉冲连铳 · 超频贯通", "双涡轮氮气增压", "赛用漂移抓地悬挂", "飞翼矢量推进引擎"]
	var short_descs := [
		"斩击范围+20% · 终结挥出 15m 剑气",
		"每次拉弓齐射三道光矢扇面",
		"破韧+35% · 重击必触发雷弧感电",
		"射速+28% · 金蓝高能脉冲 +22%伤",
		"极速+16% · 氮气加速回充",
		"过弯抓地更锐 · 漂移聚氮",
		"飞翼极速与爬升推力+28%",
	]
	var mp := get_local_mouse_position()
	for i in game.UPGRADES.size():
		if i == 4:
			text("赤隼性能调校  ·  5–7", Vector2(panel.position.x + 20., panel.position.y + 256.), 13, GOLD, 0, ui, 0)
		var item: Dictionary = game.UPGRADES[i]
		var r := garage_card_rect(i)
		var owned: bool = game.upgrade_owned(i)
		var cost: int = int(item.cost)
		var afford: bool = game.progress.credits >= cost
		var hovered := r.has_point(mp)
		var accent_col := GOLD if owned else (MINT if afford else Color(MILK, 0.35))
		draw_rect(r, Color("133447ee") if hovered else (Color("0d2836de") if owned else Color("081926d4")))
		draw_rect(r, Color(accent_col, 0.90 if hovered or owned else 0.36), false, 1.4 if hovered else 1.0)
		draw_rect(Rect2(r.position, Vector2(3.5, r.size.y)), accent_col)
		var kb := Rect2(r.position.x + 10., r.position.y + 10., 20., 20.)
		draw_rect(kb, Color("061420dc"))
		draw_rect(kb, Color(accent_col, 0.65), false, 1.)
		text(str(i + 1), kb.get_center() + Vector2(0., 5.), 11, accent_col, 1, letters, 0)
		var tag := "已装 ✓" if owned else ("%d币" % cost)
		if i < 4:
			text(short_titles[i], r.position + Vector2(36., 25.), 13, GOLD if owned else WHITE, 0, ui, 0)
			text(short_descs[i], r.position + Vector2(12., 50.), 11, Color(MILK, 0.82), 0, ui, 0)
			text(tag, Vector2(r.end.x - 10., r.position.y + 25.), 12, GOLD if owned else (MINT if afford else Color("ff8070")), 2, ui, 0)
		else:
			text(short_titles[i], r.position + Vector2(35., 25.), 12, GOLD if owned else WHITE, 0, ui, 0)
			text(short_descs[i], r.position + Vector2(10., 47.), 10, Color(MILK, 0.82), 0, ui, 0)
			text(tag, Vector2(r.end.x - 10., r.end.y - 8.), 11, GOLD if owned else (MINT if afford else Color("ff8070")), 2, ui, 0)
	# Section 3: 4 Swappable Resonance Core Build Augments (F1-F4)
	text("共鸣流派核心  ·  F1–F4 随时切换", Vector2(panel.position.x + 20., panel.position.y + 362.), 13, Color("72f6ff"), 0, ui, 0)
	for ci in game.CORE_BUILDS.size():
		var cb: Dictionary = game.CORE_BUILDS[ci]
		var cr := garage_core_rect(ci)
		var sel: bool = game.progress.core_build == ci
		var hov := cr.has_point(mp)
		var cc := Color(String(cb.col))
		draw_rect(cr, Color("143648f2") if sel else (Color("0d2636e4") if hov else Color("071724d2")))
		draw_rect(cr, Color(cc, 0.95 if sel else (0.65 if hov else 0.28)), false, 1.5 if sel else 1.0)
		draw_rect(Rect2(cr.position, Vector2(3.5, cr.size.y)), cc)
		text(String(cb.name) + ("  ✓" if sel else ""), cr.position + Vector2(10., 19.), 13, WHITE if sel else MILK, 0, ui, 0)
		text(String(cb.short), cr.position + Vector2(10., 37.), 10, Color(cc, 0.92), 0, ui, 0)
	# Section 4: Live 3D Paint Swatch Selector (4 Factory Lacquers + 5 Legendary Outer Boss Finishes!)
	text("实景金属车漆  ·  原厂 & 外岛领主传奇漆面 (C 切换)", Vector2(panel.position.x + 20., panel.position.y + 498.), 13, GOLD, 0, ui, 0)
	var cat: Array = game.garage_paint_catalog()
	var hover_paint := String(game.garage_paint_name)
	for pi in cat.size():
		var pt: Dictionary = cat[pi]
		var pr := garage_paint_rect(pi)
		var unlocked: bool = bool(pt.unlocked)
		var is_cur: bool = String(pt.name) == String(game.garage_paint_name)
		var hov := pr.has_point(mp)
		if hov:
			hover_paint = String(pt.name) if unlocked else ("%s  (击败「%s」解锁)" % [String(pt.name), String(pt.boss)])
		var pcol := Color(String(pt.hex))
		draw_rect(pr, pcol if unlocked else Color(pcol.r * 0.35, pcol.g * 0.35, pcol.b * 0.35, 0.85))
		draw_rect(pr, GOLD if is_cur else (WHITE if hov else Color(MILK, 0.30)), false, 2.4 if is_cur else 1.2)
		if not unlocked:
			text("锁", pr.get_center() + Vector2(0., 5.), 11, Color(MILK, 0.82), 1, ui, 0)
		elif is_cur:
			diamond(pr.get_center(), 4.5, WHITE)
	text("当前漆面：" + hover_paint, Vector2(panel.position.x + 20., panel.position.y + 566.), 13, Color(MILK, 0.92), 0, ui, 0)
	text("获取风屿币：风晶 +40 · 破韧 +35 · 擦车 +20 · 漂移 +15~75 · 点塔 +150", Vector2(panel.position.x + 20., panel.position.y + 592.), 11, Color(MILK, 0.68), 0, ui, 0)
	option(garage_close_rect(), "Esc / Z    返回开放世界", true)
	# Sleek floating showroom hint over right 3D Ferrari GT viewport
	var r_hint := "鼠标拖动 360° 赏车   ·   C 键换漆   ·   外岛领主解锁传奇涂装"
	var rw := ui.get_string_size(r_hint, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x + 32.
	var rbox := Rect2(panel.end.x + (size.x - panel.end.x - rw) * 0.5, size.y - 58., rw, 32.)
	draw_rect(rbox, Color("061420cc"))
	draw_rect(rbox, Color(GOLD, 0.48), false, 1.0)
	text(r_hint, Vector2(rbox.get_center().x, rbox.position.y + 21.), 13, GOLD, 1, ui, 0)

func pause_panel_rect() -> Rect2:
	return Rect2(center - Vector2(490., 318.), Vector2(980., 636.))

func pause_tab_rect(idx: int) -> Rect2:
	var panel := pause_panel_rect()
	var tw := 210.
	var sx := center.x - (tw * 3. + 24.) * 0.5
	return Rect2(sx + float(idx) * (tw + 12.), panel.position.y + 84., tw, 38.)

func pause_resume_rect() -> Rect2:
	var panel := pause_panel_rect()
	return Rect2(center.x - 138., panel.end.y - 58., 276., 42.)

func setting_btn_rect(row: int, side: int) -> Rect2:
	var panel := pause_panel_rect()
	var y := panel.position.y + 162. + float(row) * 52.
	var bx := center.x + 68. if side == 0 else center.x + 286.
	return Rect2(bx, y, 42., 34.)

func setting_toggle_rect(row: int) -> Rect2:
	var panel := pause_panel_rect()
	var y := panel.position.y + 162. + float(row) * 52.
	return Rect2(center.x + 68., y, 260., 34.)

func pause_menu():
	draw_rect(Rect2(Vector2.ZERO,size),Color("05121ee2"))
	var panel := pause_panel_rect()
	draw_rect(panel, Color("081a2af4"))
	draw_rect(panel, Color(MINT, 0.30), false, 1.2)
	stroke(panel.position, panel.position + Vector2.RIGHT * panel.size.x, GOLD, 2.2)
	var title_text := "双 人 暂 停" if game.duo.active else "旅 途 休 整  ·  中 枢 面 板"
	if game.party.active: title_text = "组队中  ·  对局仍在继续"
	text(title_text, Vector2(center.x, panel.position.y + 52.), 32, MILK, 1, serif, 0)
	var mp := get_local_mouse_position()
	var tab_names := ["1  概览操作", "2  画面与音频设置", "3  风屿全境档案"]
	for ti in 3:
		var tr := pause_tab_rect(ti)
		var sel: bool = game.pause_tab == ti
		var hov := tr.has_point(mp)
		draw_rect(tr, Color("13384cf0") if sel else (Color("0d2738dd") if hov else Color("071623cc")))
		draw_rect(tr, Color(GOLD if sel else MINT, 0.90 if sel else (0.55 if hov else 0.25)), false, 1.4 if sel else 1.0)
		text(tab_names[ti], tr.get_center() + Vector2(0., 6.), 15, GOLD if sel else MILK, 1, ui, 0)
	if game.pause_tab == 1:
		# Tab 2: Live Interactive Commercial Audio / Graphics / Camera Settings Panel!
		var rows := [
			["背景音乐 / 电台音量", "%d%%" % roundi(game.sound.bgm_volume * 100.), game.sound.bgm_volume],
			["空间战斗与环境音效", "%d%%" % roundi(game.sound.sfx_volume * 100.), game.sound.sfx_volume],
			["鼠标视角灵敏度", "%d" % roundi(game.sensitivity * 4000.), clampf((game.sensitivity - 0.001) / 0.005, 0., 1.)],
		]
		for ri in rows.size():
			var ry := panel.position.y + 162. + float(ri) * 52.
			text(String(rows[ri][0]), Vector2(panel.position.x + 88., ry + 23.), 17, MILK, 0, ui, 0)
			var bm := setting_btn_rect(ri, 0)
			var bp := setting_btn_rect(ri, 1)
			option(bm, "−", false)
			option(bp, "+", false)
			bar(Vector2(bm.end.x + 14., ry + 13.), bp.position.x - bm.end.x - 28., float(rows[ri][2]), MINT, 8.)
			text(String(rows[ri][1]), Vector2((bm.end.x + bp.position.x) * 0.5, ry + 32.), 13, GOLD, 1, letters, 0)
		var toggles := [
			[3, "渲染画质档位 (L)", "流畅模式 (72% 缩放)" if game.performance_mode else "清晰高画质 (100% MSAA)"],
			[4, "镜头动效强度 (K)", "减弱防晕模式" if game.reduced_motion else "标准商业动效"],
			[5, "全局音频开关 (N)", "已静音" if game.sound.muted else "空间立体声 · 开启"],
			[6, "显示模式 (F11)", "全屏沉浸" if DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN else "窗口模式"],
		]
		for tg in toggles:
			var r_idx: int = int(tg[0])
			var ry := panel.position.y + 162. + float(r_idx) * 52.
			text(String(tg[1]), Vector2(panel.position.x + 88., ry + 23.), 17, MILK, 0, ui, 0)
			option(setting_toggle_rect(r_idx), String(tg[2]), r_idx == 3 and not game.performance_mode)
	elif game.pause_tab == 2:
		# Tab 3: Commercial Skywake World Codex (6 Beacons, 5 Outer Bosses, 10 Achievement Medals, Speed Traps!)
		var cx_l := panel.position.x + 48.
		var cy := panel.position.y + 150.
		text("主岛进度  ·  风塔共鸣 %d / 6    |    风晶收集 %d / 24    |    风屿币 %d" % [game.progress.lit.size(), game.progress.shards.size(), game.progress.credits], Vector2(cx_l, cy), 15, GOLD, 0, ui, 0)
		var active_cb: Dictionary = game.CORE_BUILDS[clampi(game.progress.core_build, 0, game.CORE_BUILDS.size() - 1)]
		text("当前流派核心：%s  —  %s  (按 Z 进改装工坊切换)" % [String(active_cb.name), String(active_cb.short)], Vector2(cx_l, cy + 24.), 13, Color(String(active_cb.col)), 0, ui, 0)
		stroke(Vector2(cx_l, cy + 38.), Vector2(panel.end.x - 48., cy + 38.), Color(MILK, 0.18), 1.0)
		text("外海五大镇岛领主  &  传奇车漆解锁档案", Vector2(cx_l, cy + 59.), 14, MINT, 0, ui, 0)
		if game.events:
			for bi in game.events.outer_bosses.size():
				var ob: Dictionary = game.events.outer_bosses[bi]
				var by := cy + 70. + float(bi) * 35.
				var b_rect := Rect2(cx_l, by, panel.size.x - 96., 31.)
				var done: bool = bool(ob.defeated)
				var acc := Color(String(ob.accent))
				draw_rect(b_rect, Color("0f2d38d8") if done else Color("071522c8"))
				draw_rect(Rect2(b_rect.position, Vector2(3.5, b_rect.size.y)), acc)
				draw_rect(b_rect, Color(acc, 0.72 if done else 0.25), false, 1.0)
				text("%02d · %s  (%s)" % [bi + 1, String(ob.name), String(ob.isle_name)], Vector2(cx_l + 14., by + 21.), 14, WHITE if done else MILK, 0, ui, 0)
				text("掉落漆面：%s" % String(ob.paint_name), Vector2(center.x + 24., by + 21.), 13, acc, 0, ui, 0)
				text("已讨伐 · 已解锁 ✓" if done else "待讨伐 (+%d 币)" % int(ob.credits), Vector2(b_rect.end.x - 14., by + 21.), 13, GOLD if done else Color(MILK, 0.70), 2, ui, 0)
		# 10 Collectible Open-World Achievement Medals (2 rows x 5 cards)
		var ach_y := cy + 266.
		text("风屿成就勋章墙  ·  %d / %d" % [game.progress.achievements.size(), game.ACHIEVEMENTS.size()], Vector2(cx_l, ach_y), 14, GOLD, 0, ui, 0)
		var aw := 168.
		var ah := 38.
		for ai in game.ACHIEVEMENTS.size():
			var ac: Dictionary = game.ACHIEVEMENTS[ai]
			var got: bool = ai in game.progress.achievements
			var ar := Rect2(cx_l + float(ai % 5) * (aw + 11.), ach_y + 10. + float(ai / 5) * (ah + 8.), aw, ah)
			draw_rect(ar, Color("163442e8") if got else Color("071522cc"))
			draw_rect(Rect2(ar.position, Vector2(3.0, ar.size.y)), GOLD if got else Color(MILK, 0.22))
			draw_rect(ar, Color(GOLD, 0.78) if got else Color(MILK, 0.16), false, 1.0)
			text(String(ac.name) + (" ✓" if got else ""), Vector2(ar.position.x + 10., ar.position.y + 16.), 12, GOLD if got else Color(MILK, 0.65), 0, ui, 0)
			text(String(ac.desc), Vector2(ar.position.x + 10., ar.position.y + 32.), 10, Color(MILK, 0.85 if got else 0.48), 0, ui, 0)
		var best_s := 0
		var total_stars := 0
		for sp in game.progress.speed_best:
			best_s = maxi(best_s, sp)
			if sp >= 185: total_stars += 3
			elif sp >= 145: total_stars += 2
			elif sp >= 110: total_stars += 1
		text("环海测速三星总评：★ %d / 18  (极速 %d KM/H)    ·    环岛计时赛最佳：%s" % [total_stars, best_s, game.clock_text(game.progress.best) if game.progress.best > 0. else "未完赛"], Vector2(cx_l, panel.end.y - 82.), 14, GOLD if total_stars > 0 else Color(MILK, 0.85), 0, ui, 0)
	else:
		# Tab 1: Overview & Keybinds (preserves all mode-specific guidance cleanly inside the frosted command panel!)
		var left := [["WASD","移动 / 驾驶"],["Shift","疾跑 / 车辆加速"],["空格","跳跃 · 按住滑翔 / 漂移"],["Q / F","瞬步闪避 / 天风破升空"],["左键","攻击 · 长按蓄弓 · 弹反"],["右键","越肩精准瞄准"],["1 – 8 / 滚轮","切换装备 · 7 星链 / 8 结界"]]
		var audio := "静音" if game.sound.muted else "声音开"
		var look := ["− / =","视角灵敏度  %d" % roundi(game.sensitivity*4000.)]
		var quality := "流畅" if game.performance_mode else "清晰"
		var right := [["V / E","召车·快艇 / 上下车·交互"],["C / R","换车色 / 环岛计时赛"],["Z / P","改装工坊·核心 / 摄影模式"],["M / T","全境大地图 / 时光流转"],["N / F11",audio+" / 全屏"],look,["X","退出游戏"]]
		if game.party.active:
			left[0] = ["WASD","移动"]; left[1] = ["Shift","疾跑"]; left[2] = ["空格","跳跃 · 按住滑翔"]
			right = [["Tab","离开队伍 · 返回原位"],["Esc","关闭菜单"],["L","画质 · "+quality],["H / N","界面 / "+audio],look,["F11","全屏"],["X","退出游戏"]]
			if game.party.field.roaming: right[1] = ["M / E","地图 / 点亮风塔"]
			elif game.party.field.can_order(game.party.field.local.side): right[1] = ["Z / X / C / V","跟随 / 集火 / 守点 / 自主"]
		elif game.arena.visible:
			left[0] = ["WASD","移动"]; left[1] = ["Shift","疾跑"]; left[2] = ["空格","跳跃 · 按住滑翔"]
			right = [["Tab","退出对战，返回原位"],["胜负后 Enter","再战一局"],["L","画质 · "+quality],["H / N","界面 / "+audio],look,["F11","全屏"],["X","退出游戏"]]
			if game.duo.peer:
				right[0] = ["Tab","解散队伍，返回探索"]; right[1] = ["Esc","双方同步恢复"]
				if game.duo.hosting: right[5] = ["F4","队友离开时 AI 接替 · "+("开" if game.duo.bot_on_leave else "关")]
			elif game.arena.match_id==Arena.Match.TEAM:
				right[1] = ["Z / X / C / V","跟随 / 集火 / 守点 / 自主"]
		else:
			var extra := "B 机群围攻    G 小队对战    J 首领决斗    U 脱困    L "+quality+"画质"
			if game.driving:
				left = [["W / S","加速 / 制动、倒车"],["A / D","转向"],["鼠标","环视 · 行驶中自动回正"],["空格","制动 · 转向时漂移"],["Shift","超频加速"],["C / X","车身换色 / 车载电台"],["E","停稳下车"]]
				right[0] = ["R","退出计时赛" if game.racing else "开始环岛计时赛"]
				right[1] = ["U","返回上个检查点" if game.racing else "计时赛中返回赛道"]
				extra = "光门 %02d / %02d    用时 %s" % [game.gate,game.world.gates.size(),game.clock_text(game.lap_time)] if game.racing else "按 F 键可一键展开 VTOL 飞行翼冲向天空浮岛"
			stroke(Vector2(panel.position.x + 56., panel.end.y - 118.), Vector2(panel.end.x - 56., panel.end.y - 118.), Color(GOLD, .28))
			text(extra, Vector2(center.x, panel.end.y - 88.), 15, GOLD, 1, ui, 0)
		for c in 2:
			for i in left.size():
				var row: Array = left[i] if c==0 else right[i]
				var p := Vector2(panel.position.x + 56. + c * 468., panel.position.y + 168. + i * 42.)
				text(row[0], p, 16, GOLD, 0, letters, 0)
				text(row[1], p + Vector2(126., 0.), 16, WHITE, 0, ui, 0)
	option(pause_resume_rect(), "Esc   继续旅途", true)

func draw_scorecard(grade: String, g_col: Color, headline: String, sub_title: String, tiles: Array, left_btn: String, right_btn: String, win: bool):
	var panel := Rect2(center.x - 368., center.y - 196., 736., 410.)
	draw_rect(panel, Color("071522ec"))
	draw_rect(Rect2(panel.position, Vector2(panel.size.x, 4.0)), GOLD if win else g_col)
	draw_rect(panel, Color(GOLD if win else g_col, 0.55), false, 1.4)
	var badge := Rect2(panel.position.x + 32., panel.position.y + 30., 116., 112.)
	draw_rect(badge, Color("0d2234f0"))
	draw_rect(badge, Color(g_col, 0.85), false, 1.6)
	text(grade, Vector2(badge.get_center().x, badge.position.y + 66.), 46, g_col, 1, letters, 2)
	text("战力评级", Vector2(badge.get_center().x, badge.end.y - 16.), 13, Color(MILK, 0.80), 1, ui, 0)
	text(headline, Vector2(panel.position.x + 174., panel.position.y + 78.), 38, GOLD if win else WHITE, 0, serif, 2)
	text(sub_title, Vector2(panel.position.x + 176., panel.position.y + 114.), 16, g_col, 0, ui, 0)
	stroke(Vector2(panel.position.x + 32., panel.position.y + 164.), Vector2(panel.end.x - 32., panel.position.y + 164.), Color(MILK, 0.18), 1.0)
	for ti in tiles.size():
		var col_i := ti % 3
		var row_i := ti / 3
		var tr := Rect2(panel.position.x + 32. + float(col_i) * 230., panel.position.y + 184. + float(row_i) * 76., 214., 62.)
		draw_rect(tr, Color("0b1d2de0"))
		draw_rect(Rect2(tr.position, Vector2(3.0, tr.size.y)), tiles[ti][2])
		draw_rect(tr, Color(MILK, 0.14), false, 1.0)
		text(String(tiles[ti][0]), Vector2(tr.position.x + 14., tr.position.y + 22.), 13, Color(MILK, 0.72), 0, ui, 0)
		text(String(tiles[ti][1]), Vector2(tr.position.x + 14., tr.position.y + 49.), 20, tiles[ti][2], 0, letters, 1)
	var btn_l := Rect2(center.x - 244., panel.end.y - 62., 224., 42.)
	var btn_r := Rect2(center.x + 20., panel.end.y - 62., 224., 42.)
	draw_rect(btn_l, Color("133c4ce8")); draw_rect(btn_l, Color(GOLD, 0.82), false, 1.3)
	text(left_btn, btn_l.get_center() + Vector2(0., 6.), 16, GOLD, 1, ui, 0)
	draw_rect(btn_r, Color("0c2132e2")); draw_rect(btn_r, Color(MINT, 0.62), false, 1.2)
	text(right_btn, btn_r.get_center() + Vector2(0., 6.), 16, MINT, 1, ui, 0)

func ending():
	var win: bool = game.mode==game.Mode.WIN
	draw_rect(Rect2(Vector2.ZERO,size),Color("0c1b30bc"))
	if game.royale and game.royale.active:
		var br = game.royale
		var gr: Dictionary = br.match_grade()
		var reward_c := (300 if win else (90 if int(br.placement) <= 5 else 25)) + int(br.kills) * 35
		var tiles := [
			["最终排名", "#%d / %d" % [int(br.placement), int(br.TOTAL)], GOLD if win else WHITE],
			["淘汰人数", "%d 人" % int(br.kills), MINT],
			["造成伤害", "%d" % roundi(float(br.damage_dealt)), Color("ff9e58")],
			["搜刮补给", "%d 箱" % int(br.crates_opened), Color("d688ff")],
			["存活时间", game.clock_text(float(br.elapsed)), MILK],
			["战局奖励", "+%d 币" % reward_c, GOLD],
		]
		draw_scorecard(String(gr.grade), gr.col, "大吉大利 · 苍穹吃鸡!" if win else ("第 #%d / %d 名  ·  遗憾淘汰" % [br.placement, br.TOTAL]), "%s   ·   %s" % [String(gr.title), Island.MAP_SHORT[game.world.map_id]], tiles, "Enter   再来一局", "Tab   返回自由探索", win)
		return
	if game.party.active:
		var field: Field = game.party.field
		var headline := "全队胜利" if win else ("双方战平" if field.result==Field.DRAW else "对手获胜")
		var score := "六座风塔" if field.roaming else "%d : %d" % [field.scores[field.local.side],field.scores[1-field.local.side]]
		var prompt := "Enter   再战一局" if game.party.hosting else ("即将返回探索" if game.party.automatic else "等待房主再战")
		if game.party.hosting and not game.party.can_begin(): prompt = "真人不足 2 人，无法再战"
		var p_grade := "SSS" if (win and field.local.kills >= 6) else ("S" if win else "B")
		var p_col := GOLD if win else Color("8cc8ff")
		var tiles := [
			["联机模式", Field.LABELS[game.party.kind], MINT],
			["最终比分", score, GOLD if win else WHITE],
			["个人击破", "%d 台" % field.local.kills, Color("5ef2a8")],
			["队伍席位", "行者 %02d" % (game.party.seat + 1), MILK],
			["战斗用时", game.clock_text(field.elapsed), MILK],
			["战局状态", "凯旋归来" if win else "整备再战", p_col],
		]
		draw_scorecard(p_grade, p_col, "六塔齐鸣" if field.roaming else headline, "群岛联机行动   ·   %s" % Field.LABELS[game.party.kind], tiles, prompt, "Tab   离队", win)
		return
	if game.duo.active:
		var result := "双印齐鸣  ·  共鸣凯旋" if win else ("共鸣中断" if game.hp<=0. else "时间耗尽")
		var team: String = "AI 合作 · "+Arena.LEVELS[game.duo.trial.difficulty] if game.duo.bot else "双人共鸣"
		var restart := "Enter   再战一局" if game.duo.leads() else "等待房主再战"
		var d_grade := "SSS" if (win and game.hp >= 75. and game.arena.elapsed < 75.) else ("S" if win else "B")
		var d_col := GOLD if win else Color("ff8c68")
		var tiles := [
			["试炼模式", team, MINT],
			["剩余共享生命", "%d HP" % roundi(game.hp), Color("5ef2a8") if game.hp > 50. else Color("ff7868")],
			["通关阶段", "%d / 3" % (game.duo.trial.stage + 1), GOLD],
			["累计伤害", "%d" % roundi(float(game.duel.total_damage)), Color("ff9e58")],
			["战斗用时", game.clock_text(game.arena.elapsed), MILK],
			["连击峰值", "%d HIT" % int(game.duel.peak_streak), Color("d688ff")],
		]
		draw_scorecard(d_grade, d_col, result, "垂星之主双人试炼   ·   %s" % team, tiles, restart, "Tab   返回自由探索", win)
		return
	if game.arena.visible:
		var pk_r: int = clampi(int(game.duel.peak_style_rank), 0, 5)
		var rk_names := ["C 连击", "B 疾风", "A 破浪", "S 苍穹", "SS 垂星", "SSS 绝尘"]
		var a_grade := "SSS" if (win and (pk_r >= 4 or game.arena.difficulty >= 2)) else ("S" if win else ("A" if game.duel.defeated >= 4 else "B"))
		var a_col := GOLD if a_grade == "SSS" else (MINT if win else Color("ff8c68"))
		var a_sub := "%s   ·   %s难度" % [Arena.NAMES[game.arena.match_id], Arena.LEVELS[game.arena.difficulty]]
		var tiles := [
			["竞技项目", Arena.NAMES[game.arena.match_id], GOLD],
			["击破敌机", "%d 台" % int(game.duel.defeated), MINT],
			["巅峰连段", rk_names[pk_r], Color("ff9e58")],
			["最高连击", "%d HIT" % int(game.duel.peak_streak), Color("d688ff")],
			["累计伤害", "%d" % roundi(float(game.duel.total_damage)), WHITE],
			["战斗用时", game.clock_text(game.arena.elapsed), MILK],
		]
		draw_scorecard(a_grade, a_col, "挑战成功 · 凯旋!" if win else "挑战失败 · 整备再战", a_sub, tiles, "Enter   再战一局", "Tab   返回探索", win)
		return
	emblem(center-Vector2(0,116),39.)
	text("六塔齐鸣，长风归来" if win else "风息未止",center+Vector2(0,8),54,MILK,1,serif)
	text("群岛重获光明，你仍可以自由探索。" if win else "在最近点亮的风塔重生，已收集的风晶保留。",center+Vector2(0,66),21,GOLD,1)
	text("按 Enter 继续",center+Vector2(0,153),19,MINT,1)
