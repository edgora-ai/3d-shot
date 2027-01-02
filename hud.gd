extends Control

const Island = preload("res://island.gd")
const Avatar = preload("res://avatar.gd")
const Arena = preload("res://arena.gd")
const Field = preload("res://games/arena_coop/expedition.gd")
const HudAtlas = preload("res://games/skywake/hud_atlas.gd")
const HudMenus = preload("res://games/skywake/hud_menus.gd")
const GameHubTitle = preload("res://platform/ui/game_hub_title.gd")
const HudGameplay = preload("res://games/skywake/hud_gameplay_layer.gd")
const HudRadar = preload("res://games/skywake/hud_radar_layer.gd")
const HudWorldLabels = preload("res://games/skywake/hud_world_labels.gd")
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
var _markers_redraw_ms := 0
var _road_cache_map := -1
var _road_cache := PackedVector2Array()
var map_zoom := 1.0
var map_pan := Vector2.ZERO
var map_drag := false
var map_drag_start := Vector2.ZERO
var map_pan_start := Vector2.ZERO
var map_dragged := false
var _fast_hud := false

func _ready():
	_fast_hud = RenderingServer.get_current_rendering_method() == "gl_compatibility" or OS.has_feature("mobile")
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	markers.visible = false
	markers.show_behind_parent = true
	markers.draw.connect(world_labels)
	add_child(markers)
	ui.font_names = PackedStringArray(["STHeiti","Heiti SC","PingFang SC","Songti SC","Microsoft YaHei","Noto Sans CJK SC","Noto Sans SC","Roboto","sans-serif"])
	ui.font_weight = 500
	serif.font_names = PackedStringArray(["Songti SC","STSong","PingFang SC","Heiti SC","Kaiti SC","SimSun","Noto Serif CJK SC","Noto Serif SC","Noto Sans CJK SC","sans-serif"])
	serif.font_weight = 800
	letters.font_names = PackedStringArray(["Avenir Next","Helvetica Neue","PingFang SC","Heiti SC","Roboto","Noto Sans CJK SC","Noto Sans SC","DejaVu Sans","sans-serif"])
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

func _exit_tree():
	if is_inside_tree():
		RenderingServer.canvas_item_clear(get_canvas_item())
		if is_instance_valid(markers):
			RenderingServer.canvas_item_clear(markers.get_canvas_item())
	if is_instance_valid(address):
		address.remove_theme_font_override("font")
	veil = null
	shade = null
	footing = null
	vignette = null
	chrono_vignette = null
	storm_vignette = null
	ui = null
	serif = null
	letters = null

func edit_address():
	address.visible = true
	if not game.is_mobile_ui():
		address.grab_focus()
		address.select_all()

func position_address():
	var has_vk := DisplayServer.has_feature(DisplayServer.FEATURE_VIRTUAL_KEYBOARD)
	var kb_shift := minf(float(DisplayServer.virtual_keyboard_get_height()) * 0.35, size.y * 0.22) if (has_vk and game != null and game.is_mobile_ui()) else 0.0
	if game.mode==game.Mode.PARTY:
		address.position = size*.5+Vector2(-320,42.-kb_shift)
		address.size = Vector2(640,53)
		return
	address.position = size*.5+Vector2(-296,71.-kb_shift)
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
		if not _fast_hud or outline>=2:
			canvas.draw_string(font,p+Vector2(0.,1.5),s,HORIZONTAL_ALIGNMENT_LEFT,-1,px,Color(.01,.035,.075,color.a*.72))
		if outline>=2 and not _fast_hud:
			canvas.draw_string_outline(font,p,s,HORIZONTAL_ALIGNMENT_LEFT,-1,px,mini(outline, 4),Color(.01,.04,.09,color.a*.76))
	canvas.draw_string(font,p,s,HORIZONTAL_ALIGNMENT_LEFT,-1,px,color)

func glass_pill(rect: Rect2, hovered := false, accent := false, left_bar := Color.TRANSPARENT):
	var fill := Color("0f2c3cc8") if hovered else (Color("0a2432ae") if accent else Color("0614207a"))
	chamfer_panel(rect, fill, Color(GOLD if hovered else Color(MINT,.46 if accent else .18)), left_bar, false, 6.0)

func chamfer_panel(rect: Rect2, fill: Color, border: Color, accent_bar := Color.TRANSPARENT, right_bar := false, cut := 8.0):
	var c := minf(cut, minf(rect.size.x, rect.size.y) * 0.35)
	var x0 := rect.position.x; var y0 := rect.position.y
	var x1 := rect.end.x; var y1 := rect.end.y
	var poly := PackedVector2Array([
		Vector2(x0 + c, y0), Vector2(x1, y0),
		Vector2(x1, y1 - c), Vector2(x1 - c, y1),
		Vector2(x0, y1), Vector2(x0, y0 + c),
	])
	draw_colored_polygon(poly, fill)
	if not _fast_hud:
		# Subtle glass top-edge specular hairline highlight
		draw_line(Vector2(x0 + c, y0 + 1.0), Vector2(x1 - 1.0, y0 + 1.0), Color(1.0, 1.0, 1.0, fill.a * 0.16), 1.0, true)
	var ring := PackedVector2Array([poly[0], poly[1], poly[2], poly[3], poly[4], poly[5], poly[0]])
	draw_polyline(ring, border, 1.2, true)
	if accent_bar.a > 0.01:
		if right_bar:
			draw_rect(Rect2(x1 - 3.5, y0, 3.5, rect.size.y - c), accent_bar)
		else:
			draw_rect(Rect2(x0, y0 + c, 3.5, rect.size.y - c), accent_bar)

func draw_star(p: Vector2, r_out: float, col: Color, filled := true):
	var r_in := r_out * 0.44
	var pts := PackedVector2Array()
	for i in 10:
		var ang := -PI * 0.5 + float(i) * (PI / 5.0)
		var r := r_out if i % 2 == 0 else r_in
		pts.append(p + Vector2(cos(ang), sin(ang)) * r)
	if filled:
		draw_colored_polygon(pts, col)
	else:
		pts.append(pts[0])
		draw_polyline(pts, col, 1.4, true)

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
	var in_cs: bool = game.cs_mode != null and game.cs_mode.active
	var want_markers: bool = game.mode==game.Mode.PLAY and not game.hide_ui and not game.photo_mode and not in_cs
	var vis_changed := markers.visible != want_markers
	markers.visible = want_markers
	if markers.visible:
		var now_ms := Time.get_ticks_msec()
		if vis_changed or not game.is_mobile_ui() or (now_ms - _markers_redraw_ms) >= 33:
			_markers_redraw_ms = now_ms
			markers.queue_redraw()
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
		var nx := clampf(garage_panel_rect().end.x + (size.x - garage_panel_rect().end.x) * 0.5, width * 0.5 + 12., size.x - width * 0.5 - 12.) if game.mode == game.Mode.GARAGE else center.x
		draw_rect(Rect2(nx-width*.5,17.,width,42.),Color(INK,.94))
		text(game.notice,Vector2(nx,45.),19,GOLD,1,ui,0)
	var left := maxf(game.party.reconnecting,game.duo.reconnecting)
	if left>0.:
		var rc_txt := ("连接中断  ·  正在重连  %d 秒     /     点下方「离开重连」退出" if game.is_mobile_ui() else "连接中断  ·  正在重连  %d 秒     /     Tab  离开") % ceili(left)
		var rc_w := maxf(544., ui.get_string_size(rc_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 21).x + 48.)
		draw_rect(Rect2(center-Vector2(rc_w*.5,37),Vector2(rc_w,74)),Color(INK,.95))
		text(rc_txt,center+Vector2.DOWN*7,21,GOLD,1,ui,0)
	# Commercial World-Warp Arrival Curtain on Map Switch (only in PLAY, never over Pause/Title, tip cleanly below title!)
	if game.warp_alpha > 0.02 and game.mode == game.Mode.PLAY and not game.headless_test:
		var wa := clampf(game.warp_alpha, 0.0, 1.0)
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.03, 0.07, 0.12, wa * 0.86))
		diamond(center - Vector2(0., 46.), 18., Color(GOLD, wa), false)
		diamond(center - Vector2(0., 46.), 9., Color(MINT, wa))
		text("SKYWAKE  ·  WORLD TRANSIT", center - Vector2(0., 12.), 13, Color(MINT, wa * 0.85), 1, letters, 0)
		text(game.warp_title, center + Vector2(0., 28.), 34, Color(WHITE, wa), 1, serif, 0)
		text(game.warp_tip, center + Vector2(0., 76.), 14, Color(MILK, wa * 0.90), 1, ui, 0)

func title_settings_rect() -> Rect2:
	return GameHubTitle.title_settings_rect(size)

func start_rect() -> Rect2:
	return GameHubTitle.start_rect(size)

func royale_rect() -> Rect2:
	return GameHubTitle.royale_rect(size)

func map_selector_rect() -> Rect2:
	return GameHubTitle.map_selector_rect(size)

func cs_rect() -> Rect2:
	return GameHubTitle.cs_rect(size)

func cs_map_chip_rect(index: int) -> Rect2:
	return GameHubTitle.cs_map_chip_rect(size, index)

func cs_team_chip_rect() -> Rect2:
	return GameHubTitle.cs_team_chip_rect(size)

func cs_diff_chip_rect() -> Rect2:
	return GameHubTitle.cs_diff_chip_rect(size)

func cs_fmt_chip_rect() -> Rect2:
	return GameHubTitle.cs_fmt_chip_rect(size)

func online_rect() -> Rect2:
	return GameHubTitle.online_rect(size)

func studio_rect() -> Rect2:
	return GameHubTitle.studio_rect(size)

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
	var mob_p: bool = game.is_mobile_ui()
	option(party_rect(0),Field.LABELS[link.kind] if room else ("" if mob_p else "F5     ")+Field.LABELS[link.kind]+"      ›",not room)
	var captions := ["真人同队，机器人补齐空位。率先达到目标分获胜。","真人交替分入两队，空位由 AI 补齐。击破得分，3 秒重生。","共探全岛、击退守卫、点亮六塔。独立旅程，不改个人存档。"]
	text(captions[link.kind],center+Vector2(0,-103),17,MILK,1,ui,0)
	if room:
		var rule: String = ("群岛共游 · " + Island.MAP_SHORT[game.world.map_id]) if island else game.arena.team_label()+"    /    "+Arena.LEVELS[game.arena.difficulty]
		text("真人  %d / %d     ·     %s" % [link.profiles.size(),link.capacity(),rule],center+Vector2(0,-43),20,GOLD,1,ui,0)
		var n_prof: int = link.profiles.size()
		for index in n_prof:
			var spot := center+Vector2((float(index) - float(n_prof - 1) * 0.5) * 160., 20.)
			var tint := Color("ff947c") if link.kind==1 and index%2==1 else MINT
			diamond(spot,8.,tint)
			text("%02d · " % (index+1)+Avatar.RUNNERS[link.profiles[index].x],spot+Vector2.DOWN*38.,18,tint,1,ui,0)
			if link.seat==index: text("你",spot+Vector2.DOWN*64.,15,MILK,1,ui,0)
		if link.hosting: option(party_rect(4),("" if mob_p else "Enter    ")+"全队出发" if link.can_begin() else "等待队友加入",true,link.can_begin())
		elif link.countdown>0.: text("匹配成功    ·    %d 秒后启程" % ceili(link.countdown),center+Vector2(0,140),22,MINT,1,ui,0)
	else:
		if not island:
			option(party_rect(1),("" if mob_p else "F2   ")+"人机 · "+Arena.LEVELS[game.arena.difficulty]+"   ›")
			option(party_rect(2),("" if mob_p else "F3   ")+game.arena.team_label()+"   ›")
		else: text("当前域 · %s   /   共享风塔与传送点 · 徒步滑翔游泳" % Island.MAP_SHORT[game.world.map_id],center+Vector2(0,-46),18,MINT,1,ui,0)
		text("局域网直连  ·  UDP 24717      /      匹配需填写专用服务器地址",center+Vector2(0,16),16,GOLD,1,ui,0)
		option(party_rect(3),("" if mob_p else "H    ")+"局域网开房")
		option(party_rect(4),("" if mob_p else "Enter    ")+"直连房主",true)
		option(party_rect(5),("" if mob_p else "F6    ")+"在线匹配")
	var note: String = link.message
	if note.is_empty(): note = "2 – %d 名行者    ·    掉线后保留席位 30 秒" % link.capacity()
	text(note,center+Vector2(0,205),18,GOLD,1,ui,0)
	option(party_rect(6),("" if mob_p else "Esc    ")+("离开房间" if room else "返回"))

func studio_button(index: int) -> Rect2:
	return SkywakeCosmetics.studio_button_rect(size, index)

func studio():
	SkywakeCosmetics.draw_studio_ui(self)

func battle_rect(id: int) -> Rect2:
	return GameHubTitle.battle_rect(size, id)

func bot_rect(index: int) -> Rect2:
	return GameHubTitle.bot_rect(size, index)

func runner_rect() -> Rect2:
	return GameHubTitle.runner_rect(size)

func duo_rect() -> Rect2:
	return GameHubTitle.duo_rect(size)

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
	var mob_l: bool = game.is_mobile_ui()
	var solo := ("" if mob_l else "A     ")+("关闭房间，改用 AI 队友" if waiting else "AI 队友  ·  离线挑战")
	var labels := [("" if mob_l else "H     ")+"创建房间",("" if mob_l else "Enter     ")+"加入房间",("" if mob_l else "Esc     ")+("取消连接" if waiting else "返回"),solo,("" if mob_l else "F2   ")+"离线难度 · "+Arena.LEVELS[game.arena.difficulty]+"   ›"]
	if game.duo.hosting: labels.append(("" if mob_l else "F4     ")+"队友离开时 AI 接替  ·  "+("开" if game.duo.bot_on_leave else "关"))
	for index in labels.size():
		if waiting and (index<2 or (index>2 and not game.duo.hosting)): continue
		var rect := lobby_button(index)
		var hovered := rect.has_point(get_local_mouse_position())
		draw_rect(rect,Color("295467") if hovered else (Color("19565e") if index==3 else Color("193d50")))
		if hovered: draw_rect(rect,GOLD,false,1.5)
		text(labels[index],rect.get_center()+Vector2(0,7),19,MINT if index in [0,3] else MILK,1,ui,0)

func title():
	var cs_sel_id: String = game.cs_mode.selected_map_id if game.cs_mode else "de_dust2"
	var cs_info: Dictionary = CSClassicMaps.map_info(cs_sel_id)
	var rk: Dictionary = CSMatchMeta.rank_for_elo(int(game.progress.cs_elo)) if game.progress else {"name": "白银新星", "col": GOLD}
	var diff_i: int = game.cs_mode.bot_difficulty if game.cs_mode else 1
	var fmt_i: int = game.cs_mode.match_format if game.cs_mode else 0
	GameHubTitle.draw_title(self, {
		"maps": CSClassicMaps.MAPS,
		"selected_map_id": cs_sel_id,
		"selected_map_cn": String(cs_info.name_cn),
		"is_ct": (game.cs_mode.selected_start_team == CoreDefusalRules.Team.CT) if game.cs_mode else true,
		"diff_label": CSMatchMeta.DIFF_LABELS[clampi(diff_i, 0, 3)],
		"fmt_label": CSMatchMeta.FORMAT_LABELS[clampi(fmt_i, 0, 2)].left(4),
		"rank_name": String(rk.name),
		"rank_col": rk.col,
		"elo": int(game.progress.cs_elo) if game.progress else 1000,
		"wins": int(game.progress.cs_wins) if game.progress else 0,
	})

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
	if game.cs_mode and game.cs_mode.active:
		CSHudLayer.draw_cs_hud(self, game.cs_mode)
		return
	HudGameplay.draw_gameplay(self)

func story_comms(st):
	var ln: Dictionary = st.active_line
	var fade := clampf(minf(st.line_timer * 2.5, (st.line_duration - st.line_timer) * 4.0 + 0.15), 0.0, 1.0)
	var accent: Color = ln.accent.lightened(0.18)
	var header: String = "%s   ·   %s" % [String(ln.speaker), String(ln.role)]
	var body: String = String(ln.text)
	var mob_cm: bool = game != null and game.is_mobile_ui()
	var max_bw := maxf(300. if mob_cm else 380., size.x - (740. if mob_cm else 500.))
	var bw := clampf(maxf(ui.get_string_size(body, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x + 48., 300. if mob_cm else 380.), 300. if mob_cm else 380., max_bw)
	var cx_cm := (center.x - 46.) if mob_cm else center.x
	var cy_cm := size.y - (232. if (mob_cm and game.driving) else (216. if mob_cm else 138.))
	var rect := Rect2(cx_cm - bw * 0.5, cy_cm, bw, 66.)
	draw_rect(rect, Color(0.018, 0.052, 0.095, 0.94 * fade))
	draw_rect(rect, Color(accent.r, accent.g, accent.b, 0.62 * fade), false, 1.2)
	draw_rect(Rect2(rect.position, Vector2(3.5, rect.size.y)), Color(accent.r, accent.g, accent.b, 0.98 * fade))
	# Animated 5-bar live encrypted comms voice equalizer
	var eq_x := rect.position.x + 16.
	var eq_y := rect.position.y + 21.
	for bi in 5:
		var bh := 4.0 + 8.0 * absf(sin(animation * 7.8 + float(bi) * 1.35))
		stroke(Vector2(eq_x + float(bi) * 5.0, eq_y - bh * 0.5), Vector2(eq_x + float(bi) * 5.0, eq_y + bh * 0.5), Color(accent, fade), 2.2)
	text(header, Vector2(eq_x + 32., rect.position.y + 26.), 14, Color(accent.lightened(0.22), fade), 0, ui, 2)
	text(body, Vector2(rect.position.x + 16., rect.position.y + 52.), 16, Color(WHITE, fade * 0.98), 0, ui, 2)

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
	# Clean Forza/GTA toast cleanly clear of mobile virtual joystick & desktop speedometer!
	var r_y := 136. if (game != null and game.is_mobile_ui()) else (size.y - 232.)
	var r := Rect2(42., r_y, w, 54.)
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
	var half_w := clampf(size.x * 0.17, 132., 242.)
	var px_rad := half_w * 0.68
	chamfer_panel(Rect2(center.x - half_w, 24., half_w * 2., 36.), Color("05121eb4"), Color(MINT, 0.24), Color.TRANSPARENT, false, 6.0)
	var step_c := 2 if _fast_hud else 1
	for i in range(0, 32, step_c):
		var angle := wrapf(i*PI/16.+game.yaw,-PI,PI)
		if absf(angle)>1.34: continue
		var p := base+Vector2.RIGHT*angle*px_rad
		var col := Color(MILK,1.-smoothstep(.79,1.35,absf(angle)))
		if i%8==0: text(label[i/8],p+Vector2.DOWN*5.,17,col,1,letters,3)
		else: stroke(p,p+Vector2.UP*(8. if i%4==0 else 4.),col,1.7)
	var target: Vector2 = game.target()
	if not target.is_finite(): return
	var offset: Vector2 = target-game.pos
	var angle := wrapf(atan2(offset.x,-offset.y)+game.yaw,-PI,PI)
	var p := base+Vector2(clampf(angle,-1.32,1.32)*px_rad,22.)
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
		var pill := Rect2(size.x - 284., 32., 242., 76.)
		draw_rect(pill, Color("071422dc"))
		draw_rect(pill, Color(GOLD if alive <= 5 else MINT, 0.55), false, 1.2)
		draw_rect(Rect2(pill.position, Vector2(3.5, pill.size.y)), GOLD if alive <= 5 else Color("ff8c42"))
		text("存活", Vector2(pill.position.x + 18., pill.position.y + 23.), 13, Color("a8f4ff"), 0, ui, 1)
		text("%02d" % alive, Vector2(pill.position.x + 18., pill.position.y + 61.), 34, GOLD if alive <= 5 else WHITE, 0, letters, 1)
		text("/ %d" % br.TOTAL, Vector2(pill.position.x + 62., pill.position.y + 59.), 15, Color(MILK, 0.78), 0, letters, 0)
		stroke(Vector2(pill.position.x + 128., pill.position.y + 14.), Vector2(pill.position.x + 128., pill.end.y - 14.), Color(MILK, 0.25), 1.)
		text("淘汰", Vector2(pill.position.x + 146., pill.position.y + 23.), 13, Color("ffdf88"), 0, ui, 1)
		text("%d" % br.kills, Vector2(pill.position.x + 146., pill.position.y + 61.), 34, MINT, 0, letters, 1)
		var sec := maxi(0, ceili(br.phase_timer))
		var z_txt := ("第 %d 圈 · 风暴收缩 %02d:%02d" if br.shrinking else "第 %d 圈 · 缩圈倒计时 %02d:%02d") % [mini(br.phase + 1, br.PHASES.size()), sec / 60, sec % 60]
		var z_box := Rect2(size.x - 284., 114., 242., 30. if game.is_mobile_ui() else 48.)
		draw_rect(z_box, Color("071422dc"))
		draw_rect(Rect2(z_box.position, Vector2(3.5, z_box.size.y)), Color("c876ff") if br.shrinking else MINT)
		draw_rect(z_box, Color(MILK, 0.20), false, 1.0)
		text(z_txt, Vector2(size.x - 52., 134.), 14, Color("e8a6ff") if br.shrinking else WHITE, 2, ui, 1)
		if not game.is_mobile_ui():
			text("Tab / M 战术地图  ·  V 召车  ·  Esc 暂停", Vector2(size.x - 52., 154.), 12, Color(MINT, 0.92), 2, ui, 0)
		# Live 4-row Kill Feed (shifts clear of compact top-right radar AND 4-finger claw buttons on mobile!)
		var fy := 172.
		var br_4f: bool = game.is_mobile_ui() and is_instance_valid(game.mobile_hud) and int(game.mobile_hud.overlays.editor.layout_preset) == 2
		var kf_right_x := size.x - (348. if br_4f else (194. if game.is_mobile_ui() else 42.))
		for item in br.feed:
			var ffade := clampf(float(item.time) * 1.8, 0., 1.)
			var ft := String(item.text)
			var fw := ui.get_string_size(ft, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x + 38.
			var fr := Rect2(kf_right_x - fw, fy, fw, 24.)
			draw_rect(fr, Color(0.03, 0.08, 0.14, 0.80 * ffade))
			draw_rect(Rect2(fr.end.x - 3., fr.position.y, 3., fr.size.y), Color(item.col, ffade))
			text(ft, Vector2(fr.end.x - 18., fy + 17.), 13, Color(item.col, ffade), 2, ui, 0)
			fy += 28.
		return
	if game.party.active:
		var field: Field = game.party.field
		var side := field.local.side
		var mob_pt: bool = game.is_mobile_ui()
		var has_ord: bool = not field.roaming and field.can_order(side)
		var pcard_h := (118. if has_ord else 96.) if mob_pt else (136. if has_ord else 108.)
		var pcard := Rect2(size.x - 322., 24., 300., pcard_h)
		draw_rect(pcard, Color("061320c4"))
		draw_rect(Rect2(pcard.end.x - 3.5, pcard.position.y, 3.5, pcard.size.y), MINT)
		draw_rect(pcard, Color(MILK, 0.18), false, 1.0)
		var pp := Vector2(pcard.end.x - 18., 50. if mob_pt else 54.)
		var dy1 := 24. if mob_pt else 30.
		var dy2 := 48. if mob_pt else 58.
		var dy3 := 72. if mob_pt else 86.
		if field.roaming:
			text("群岛共游    %d / 6" % game.progress.lit.size(),pp,21 if mob_pt else 22,MILK,2,serif)
			if game.goal>=0: text(game.world.site_name(game.goal)+"    ·    守卫 %d" % game.duel.remaining(game.goal),pp+Vector2.DOWN*dy1,15 if mob_pt else 16,GOLD,2)
		else:
			text(Field.LABELS[game.party.kind]+"    %d : %d" % [field.scores[side],field.scores[1-side]],pp,21 if mob_pt else 22,MILK,2,serif)
			text("先得 %d 分    ·    剩余 %d 秒" % [field.limit,maxi(0,ceili(Field.LIMIT-field.elapsed))],pp+Vector2.DOWN*dy1,15 if mob_pt else 16,GOLD,2)
			if has_ord: text("指令  /  "+game.duel.ORDER_NAMES[game.duel.order],pp+Vector2.DOWN*dy3,14 if mob_pt else 15,MINT,2)
		text("点「离队」退出  ·  联机不暂停" if mob_pt else "Tab  离队    ·    菜单不暂停",pp+Vector2.DOWN*dy2,13 if mob_pt else 14,MILK,2)
		var pfy := pcard.end.y + 8.
		var pkf_rx := size.x - (188. if mob_pt else 22.)
		for item in field.kill_feed:
			var pfade := clampf(float(item.t) * 1.8, 0., 1.)
			var pft := String(item.text)
			var pfw := ui.get_string_size(pft, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x + 28.
			var pfr := Rect2(pkf_rx - pfw, pfy, pfw, 22.)
			draw_rect(pfr, Color(0.03, 0.08, 0.14, 0.80 * pfade))
			draw_rect(Rect2(pfr.end.x - 3., pfr.position.y, 3., pfr.size.y), Color(item.col, pfade))
			text(pft, Vector2(pfr.end.x - 12., pfy + 16.), 13, Color(item.col, pfade), 2, ui, 0)
			pfy += 25.
		return
	if game.duo.active:
		var trial = game.duo.trial
		var mob_d: bool = game.is_mobile_ui()
		var dcard := Rect2(size.x - 318., 24., 296., 122. if mob_d else 138.)
		draw_rect(dcard, Color("061320c4"))
		draw_rect(Rect2(dcard.end.x - 3.5, dcard.position.y, 3.5, dcard.size.y), RED if trial.open else BLUE)
		draw_rect(dcard, Color(MILK, 0.18), false, 1.0)
		var dp := Vector2(dcard.end.x - 18., 50. if mob_d else 54.)
		var mode := "双人共鸣"
		if game.duo.bot: mode += " · "+Arena.LEVELS[trial.difficulty]
		text(mode+"    %d / 3" % (trial.stage+1),dp,20 if mob_d else 21,MILK,2,serif)
		text(("剩余  %d 秒" if mob_d else "剩余  %d 秒     ·     Tab  离开") % maxi(0,ceili(trial.LIMIT-game.arena.elapsed)),dp+Vector2.DOWN*(24. if mob_d else 30.),14 if mob_d else 15,GOLD,2)
		text("垂星之主   /   "+("可攻击" if trial.open else "屏障中"),dp+Vector2.DOWN*(49. if mob_d else 62.),15 if mob_d else 16,MILK,2)
		var bar_y := 66. if mob_d else 80.
		bar(dp+Vector2(-236,bar_y),236.,trial.boss.hp/trial.boss.max_hp,RED if trial.open else BLUE)
		for index in [1,2]: stroke(dp+Vector2(-78*index,bar_y-5.),dp+Vector2(-78*index,bar_y+5.),INK,3.)
		return
	if game.arena.visible:
		var arena: Arena = game.arena
		var team := arena.match_id==Arena.Match.TEAM
		var mob_a: bool = game.is_mobile_ui()
		var has_a_ord: bool = team and not game.duel.allies.is_empty()
		var acard := Rect2(size.x - 294., 24., 272., (118. if has_a_ord else 96.) if mob_a else (134. if has_a_ord else 108.))
		draw_rect(acard, Color("061320c4"))
		draw_rect(Rect2(acard.end.x - 3.5, acard.position.y, 3.5, acard.size.y), GOLD)
		draw_rect(acard, Color(MILK, 0.18), false, 1.0)
		var ap := Vector2(acard.end.x - 18., 50. if mob_a else 54.)
		var title: String = Arena.NAMES[arena.match_id]
		if arena.match_id==Arena.Match.WAVES: title += "   %d / %d" % [arena.wave,Arena.WAVES.size()]
		if arena.match_id==Arena.Match.TEAM: title += "   "+arena.team_label()
		text(title,ap,20 if mob_a else 22,WHITE,2,serif)
		var a_dy1 := 24. if mob_a else 30.
		var enemy := ap+Vector2(-53. if not team else -158.,a_dy1)
		draw_circle(enemy+Vector2(-15,-7),8.,INK)
		draw_circle(enemy+Vector2(-15,-7),5.,RED)
		text("对手  %d" % game.duel.foes.size(),enemy,15 if mob_a else 16,MILK)
		if team:
			diamond(ap+Vector2(-68,a_dy1-7.),10.,INK)
			diamond(ap+Vector2(-68,a_dy1-7.),7.,BLUE)
			text("队友  %d" % game.duel.allies.size(),ap+Vector2(-53,a_dy1),15 if mob_a else 16,MILK)
		text(Arena.LEVELS[arena.difficulty] + ("" if mob_a else "   ·   Tab 返回探索"),ap+Vector2.DOWN*(48. if mob_a else 58.),13 if mob_a else 14,GOLD,2)
		if has_a_ord:
			text("指令  /  "+game.duel.ORDER_NAMES[game.duel.order],ap+Vector2.DOWN*(72. if mob_a else 86.),14 if mob_a else 15,MINT,2)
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
	var mob_obj: bool = game.is_mobile_ui()
	var shortcuts := [] if mob_obj else (DRIVE_HINTS if game.driving else FIELD_HINTS)
	var total_w := 0.
	for item in shortcuts:
		total_w += maxf(24.,letters.get_string_size(item[0],HORIZONTAL_ALIGNMENT_LEFT,-1,13).x+14.)+7.+ui.get_string_size(item[1],HORIZONTAL_ALIGNMENT_LEFT,-1,14).x+18.
	var has_story_line: bool = game.world.story != null and not game.driving
	var ch_obj: String = game.world.story.current_objective() if has_story_line else ""
	var max_w := maxf(total_w, ui.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x + 28.)
	if has_story_line:
		max_w = maxf(max_w, ui.get_string_size("剧情 · " + ch_obj, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x + 28.)
	var max_obj_w := maxf(236., size.x * 0.5 - clampf(size.x * 0.17, 132., 242.) - 34.)
	max_w = clampf(max_w + 26., 236., minf(440., max_obj_w))
	var card_h := (104. if has_story_line else 76.) if mob_obj else (134. if has_story_line else 104.)
	var card := Rect2(size.x - max_w - 22., 24., max_w, card_h)
	chamfer_panel(card, Color("061320cc"), Color(MILK, 0.22), GOLD, true, 9.0)
	var tp := Vector2(card.end.x - 18., 52.)
	text("风塔共鸣  %d / 6" % game.progress.lit.size(),tp - Vector2(26., 0.),21,WHITE,2,serif,1)
	diamond(tp+Vector2(-10,-7),9.,GOLD,false)
	diamond(tp+Vector2(-10,-7),4.2,GOLD)
	text(line,tp+Vector2(0,28.),16,GOLD,2,ui,1)
	if not mob_obj:
		var cx := tp.x - total_w + 18.
		for index in shortcuts.size():
			cx += keycap(Vector2(cx,tp.y+58.),shortcuts[index][0],shortcuts[index][1])
	if has_story_line:
		var sy_off := 38. if mob_obj else 68.
		stroke(Vector2(card.position.x + 14., tp.y + sy_off), Vector2(card.end.x - 16., tp.y + sy_off), Color(MINT, 0.24), 1.0)
		text("剧情 · " + ch_obj, tp + Vector2(0, sy_off + 20.), 13, Color("b8fff6"), 2, ui, 1)
	# GTA-Style 1..5 Star Wanted Level Strip right below the top-right objective card (true 5-pointed stars!)
	if game.wanted and game.wanted.stars > 0:
		var w_stars: int = int(game.wanted.stars)
		var evading: bool = bool(game.wanted.evading)
		var w_y := card.end.y + 10.0
		var w_w := 254.0
		var w_h := 50.0 if evading else 38.0
		var w_box := Rect2(size.x - w_w - 22.0, w_y, w_w, w_h)
		var flash_red: bool = game.wanted.siren_flash > 0.5
		var accent := Color("88d8ff") if evading else (Color("ff7076") if flash_red else Color("5eb6ff"))
		chamfer_panel(w_box, Color("061220ea"), Color(accent, 0.90), accent, true, 7.0)
		text("甩脱追踪" if evading else "镜海通缉", Vector2(w_box.position.x + 14.0, w_y + 24.0), 14, accent.lightened(0.15), 0, ui, 2)
		var star_pulse := (0.45 + 0.55 * absf(sin(animation * 7.0))) if evading else 1.0
		for si in 5:
			var sx := w_box.end.x - 124.0 + float(si) * 24.0
			var sy := w_y + 19.0
			var active := si < w_stars
			var scol := Color(accent if not evading else WHITE, star_pulse) if active else Color(MILK, 0.24)
			draw_star(Vector2(sx, sy), 9.6 if active else 7.2, scol, active)
			if active:
				draw_star(Vector2(sx, sy), 4.2, WHITE, true)
		if evading:
			var ratio := clampf(1.0 - float(game.wanted.evade_timer) / maxf(1.0, float(game.wanted.evade_duration)), 0.0, 1.0)
			bar(Vector2(w_box.position.x + 14.0, w_y + 39.0), w_w - 30.0, ratio, Color("72f4ff"), 4.0)
		# Compact Active Police Gunship HP Strip directly beneath Wanted Stars!
		if not game.wanted.heli.is_empty() and not bool(game.wanted.heli.get("crashing", false)):
			var h_y := w_box.end.y + 6.0
			var h_box := Rect2(w_box.position.x, h_y, w_w, 34.0)
			draw_rect(h_box, Color("071422dc"))
			draw_rect(h_box, Color("ff6e52", 0.78), false, 1.1)
			var h_hp: float = float(game.wanted.heli.hp)
			var h_max: float = maxf(1.0, float(game.wanted.heli.max_hp))
			text("武装警用直升机", Vector2(h_box.position.x + 12.0, h_y + 16.0), 12, Color("ff9e78"), 0, ui, 0)
			text("%d/%d" % [roundi(h_hp), roundi(h_max)], Vector2(h_box.end.x - 12.0, h_y + 16.0), 11, MILK, 2, letters, 0)
			bar(Vector2(h_box.position.x + 12.0, h_y + 25.0), w_w - 24.0, clampf(h_hp / h_max, 0.0, 1.0), Color("ff5c42"), 4.0)

func nameplate(label: String, at: Vector2, tint: Color):
	var span := ui.get_string_size(label,HORIZONTAL_ALIGNMENT_LEFT,-1,17).x+20.
	markers.draw_rect(Rect2(at-Vector2(span*.5,20),Vector2(span,27)),Color(INK,.82))
	text(label,at,17,tint,1,ui,0,markers)

func _edge_marker(cam: Camera3D, world_pos: Vector3, label: String, tint: Color):
	var local_p := cam.to_local(world_pos)
	var dir2 := Vector2(local_p.x, -local_p.y)
	if dir2.length_squared() < 0.001: dir2 = Vector2.RIGHT
	dir2 = dir2.normalized()
	var margin_x := maxf(86., size.x * 0.5 - 86.)
	var margin_y := maxf(110., size.y * 0.5 - 122.)
	var edge := center + Vector2(dir2.x * margin_x, dir2.y * margin_y)
	edge = Vector2(clampf(edge.x, 78., size.x - 78.), clampf(edge.y, 128., size.y - 166.))
	var tip := edge + dir2 * 13.
	var wing := dir2.orthogonal() * 7.
	markers.draw_colored_polygon(PackedVector2Array([tip, edge - dir2 * 4. + wing, edge - dir2 * 4. - wing]), tint)
	nameplate(label, edge + Vector2(0., -14.), tint)

func duo_markers():
	var trial = game.duo.trial
	var cam: Camera3D = get_viewport().get_camera_3d()
	if cam == null: cam = game.camera
	var mate: Node3D = game.duo.partner
	var anchor := mate.position+Vector3.UP*2.36
	var mate_lbl: String = ("AI · " if game.duo.bot else "队友 · ")+String(Avatar.RUNNERS[game.duo.partner_runner])
	var safe_r := Rect2(72.,120.,size.x-144.,size.y-252.)
	if mate.visible:
		if not cam.is_position_behind(anchor):
			var spot: Vector2 = cam.unproject_position(anchor)
			if safe_r.has_point(spot):
				nameplate(mate_lbl,spot,MINT)
				diamond(spot+Vector2.DOWN*13.,6.,MINT,true,markers)
			else:
				_edge_marker(cam, anchor, mate_lbl, MINT)
		else:
			_edge_marker(cam, anchor, mate_lbl, MINT)
	if not trial.open:
		var seal_r := Rect2(50.,154.,size.x-100.,size.y-274.)
		for index in 2:
			var at: Vector3 = trial.pads[index].position+Vector3.UP*.85
			var held := bool(trial.occupied & (1<<index))
			var s_lbl: String = trial.LABELS[index]+("  ✓" if held else "")
			var s_col := Color(trial.COLORS[index])
			if not cam.is_position_behind(at):
				var spot: Vector2 = cam.unproject_position(at)
				if seal_r.has_point(spot):
					nameplate(s_lbl,spot,s_col)
					continue
			if not held:
				_edge_marker(cam, at, s_lbl, s_col)

func duo_hint() -> String:
	var trial = game.duo.trial
	var mob_dh: bool = game.is_mobile_ui()
	if not trial.open:
		var by := size.y - (196. if mob_dh else 102.)
		bar(Vector2(center.x-119.,by),238.,trial.fill,MINT,5.5)
		text("双印共鸣  %d%%" % roundi(clampf(trial.fill, 0., 1.) * 100.), Vector2(center.x, by - 11.), 13, MINT, 1, ui, 1)
	if trial.exposed_to_blast(game.hero.position):
		var prompt := "离开红圈" if game.stamina<game.DASH_COST or game.dodge_cooldown>0. else ("点「瞬步」闪出红圈" if mob_dh else "Q 闪出红圈")
		if game.duel.ward_cooldown<=0.: prompt += "    /    点「结界」展开护盾" if mob_dh else "    /    8 + 左键展开结界"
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
	HudRadar.draw_radar(self, p)

func underwater_overlay():
	HudRadar.draw_underwater_overlay(self)

func draw_clipped_circle(c: Vector2, r: float, clip_c: Vector2, clip_r: float, col: Color, width: float):
	if r <= 0.5: return
	var d := c.distance_to(clip_c)
	if d > r + clip_r or d + clip_r < r - 1.0: return
	var segs := 36 if _fast_hud else 72
	var run := PackedVector2Array()
	for i in range(segs + 1):
		var a := TAU * float(i) / float(segs)
		var cur := c + Vector2(cos(a) * r, sin(a) * r)
		if cur.distance_to(clip_c) <= clip_r:
			run.append(cur)
		else:
			if run.size() >= 2:
				draw_polyline(run, col, width, true)
			run.clear()
	if run.size() >= 2:
		draw_polyline(run, col, width, true)

func party_marks(origin: Vector2, at: Vector2, factor: float, radius: float):
	var field: Field = game.party.field
	for member in field.actors:
		if member==field.local or member.hp<=0.: continue
		var dot := origin+((member.pos-at)*factor).limit_length(radius-3.)
		var col := MINT if member.side==field.local.side else Color("ff805e")
		diamond(dot,10.,INK)
		diamond(dot,7.,col)
		if field.focus_ids[field.local.side]==member.seat: draw_arc(dot,10.,0.,TAU,24,GOLD,2.,true)
		if radius >= 54.:
			text("%02d" % (member.seat + 1), dot + Vector2(0., -12.), 11, col, 1, letters, 1)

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
	HudRadar.draw_weapon(self)

func crosshair():
	HudRadar.draw_crosshair(self)

func place_label(box: Rect2, blocked: Rect2, used: Array[Rect2], can_shift: bool) -> Rect2:
	return HudWorldLabels.place_label(self, box, blocked, used, can_shift)

func world_labels():
	HudWorldLabels.draw_world_labels(self)

func map_rect() -> Rect2:
	var width := minf(size.y-138.,size.x*.64)
	return Rect2(size.x*.635-width*.5,center.y-width*.5,width,width)

func _clamp_map_pan(): HudAtlas.clamp_map_pan(self)

func reset_map_view(): HudAtlas.reset_view(self)

func screen_to_world_map(scr: Vector2) -> Vector2: return HudAtlas.screen_to_world(self, scr)

func on_map(pos: Vector2) -> Vector2: return HudAtlas.world_to_screen(self, pos)

func zoom_map(factor: float, mouse: Vector2): HudAtlas.zoom(self, factor, mouse)

func begin_map_drag(mouse: Vector2): HudAtlas.begin_drag(self, mouse)

func drag_map(mouse: Vector2): HudAtlas.drag(self, mouse)

func end_map_drag(_mouse: Vector2) -> bool: return HudAtlas.end_drag(self)

func map_target(mouse: Vector2) -> int: return HudAtlas.target_at(self, mouse)

func map_scale() -> Rect2: return HudAtlas.scale_rect(self)

func pick(mouse: Vector2): HudAtlas.pick(self, mouse)

func chart(): HudAtlas.draw_chart(self)

func photo_overlay(): HudMenus.draw_photo_overlay(self)

func garage_panel_rect() -> Rect2:
	return Rect2(26., 26., 564., maxf(648., size.y - 52.))

func garage_card_rect(idx: int) -> Rect2:
	var p := garage_panel_rect()
	if idx < 8:
		var col := idx % 2
		var row := idx / 2
		var cw := 258.
		var ch := 48.
		return Rect2(p.position.x + 18. + float(col) * (cw + 12.), p.position.y + 98. + float(row) * (ch + 6.), cw, ch)
	var ci := idx - 8
	var cw3 := 168.
	var ch3 := 58.
	return Rect2(p.position.x + 18. + float(ci) * (cw3 + 12.), p.position.y + 332., cw3, ch3)

func garage_core_rect(idx: int) -> Rect2:
	var p := garage_panel_rect()
	var cw := 258.
	var ch := 44.
	return Rect2(p.position.x + 18. + float(idx % 2) * (cw + 12.), p.position.y + 418. + float(idx / 2) * (ch + 6.), cw, ch)

func garage_paint_rect(idx: int) -> Rect2:
	var p := garage_panel_rect()
	var sw := 46.
	var sh := 28.
	var gap := 11.
	return Rect2(p.position.x + 18. + float(idx) * (sw + gap), p.position.y + 530., sw, sh)

func garage_close_rect() -> Rect2:
	var p := garage_panel_rect()
	return Rect2(p.position.x + 18., p.end.y - 46., p.size.x - 36., 36.)

func garage_menu(): HudMenus.draw_garage_menu(self)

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

func pause_title_rect() -> Rect2:
	var panel := pause_panel_rect()
	return Rect2(panel.position.x + 56., panel.end.y - 56., 184., 38.)

func pause_quit_rect() -> Rect2:
	var panel := pause_panel_rect()
	return Rect2(panel.end.x - 240., panel.end.y - 56., 184., 38.)

func setting_btn_rect(row: int, side: int) -> Rect2:
	var panel := pause_panel_rect()
	var y := panel.position.y + 162. + float(row) * 52.
	var bx := center.x + 68. if side == 0 else center.x + 286.
	return Rect2(bx, y, 42., 34.)

func setting_toggle_rect(row: int) -> Rect2:
	var panel := pause_panel_rect()
	var y := panel.position.y + 162. + float(row) * 52.
	return Rect2(center.x + 68., y, 260., 34.)

func pause_menu(): HudMenus.draw_pause_menu(self)

func phone_panel_rect() -> Rect2:
	var mob_ph: bool = game != null and game.is_mobile_ui()
	var has_act: bool = mob_ph and game.missions != null and not String(game.missions.active_job).is_empty()
	var ph_h := 240. if has_act else 210.
	if mob_ph:
		var ph_x := size.x - 426. if size.x >= 840. else size.x - 252.
		var ph_y := clampf(size.y - ph_h - 134., 74., size.y - ph_h - 24.)
		return Rect2(ph_x, ph_y, 238., ph_h)
	var ph_x := size.x - 510. if (game != null and game.wanted and game.wanted.stars > 0 and size.y <= 780.) else (size.x - 260.)
	var ph_y := clampf(size.y - 494., 76., size.y - ph_h - 24.)
	return Rect2(ph_x, ph_y, 238., ph_h)

func scorecard_panel_rect() -> Rect2:
	return Rect2(size.x * 0.5 - 368., size.y * 0.5 - 196., 736., 410.)

func scorecard_left_rect() -> Rect2:
	var p := scorecard_panel_rect()
	return Rect2(size.x * 0.5 - 244., p.end.y - 62., 224., 42.)

func scorecard_right_rect() -> Rect2:
	var p := scorecard_panel_rect()
	return Rect2(size.x * 0.5 + 20., p.end.y - 62., 224., 42.)

func handle_scorecard_click(event: InputEvent) -> bool:
	if not (event is InputEventMouseButton): return false
	var mb := event as InputEventMouseButton
	if mb.button_index != MOUSE_BUTTON_LEFT or not mb.pressed: return false
	if game == null or not (game.mode in [game.Mode.DOWN, game.Mode.WIN]): return false
	var has_sc: bool = (game.royale != null and game.royale.active) or game.party.active or game.duo.active or game.arena.visible
	if not has_sc: return false
	if scorecard_left_rect().has_point(mb.position):
		game.confirm()
		return true
	if scorecard_right_rect().has_point(mb.position):
		if game.royale != null and game.royale.active: game.royale.leave()
		elif game.party.active: game.party.leave()
		elif game.duo.active: game.duo.leave()
		elif game.arena.visible: game.leave_battle()
		return true
	return false

func draw_scorecard(grade: String, g_col: Color, headline: String, sub_title: String, tiles: Array, left_btn: String, right_btn: String, win: bool):
	var panel := scorecard_panel_rect()
	draw_rect(panel, Color("071522ec"))
	draw_rect(Rect2(panel.position, Vector2(panel.size.x, 4.0)), GOLD if win else g_col)
	draw_rect(panel, Color(GOLD if win else g_col, 0.55), false, 1.4)
	var badge := Rect2(panel.position.x + 32., panel.position.y + 30., 116., 112.)
	draw_rect(badge, Color("0d2234f0"))
	draw_rect(badge, Color(g_col, 0.85), false, 1.6)
	text(grade, Vector2(badge.get_center().x, badge.position.y + 66.), 46, g_col, 1, letters, 2)
	text("战力评级", Vector2(badge.get_center().x, badge.end.y - 16.), 13, Color(MILK, 0.80), 1, ui, 0)
	text(headline, Vector2(panel.position.x + 174., panel.position.y + 78.), 38, GOLD if win else WHITE, 0, serif, 2)
	text(sub_title, Vector2(panel.position.x + 176., panel.position.y + 114.), 15, g_col, 0, ui, 0)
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
	var btn_l := scorecard_left_rect()
	var btn_r := scorecard_right_rect()
	var mp := get_local_mouse_position()
	draw_rect(btn_l, Color("1d5466f2") if btn_l.has_point(mp) else Color("133c4ce8")); draw_rect(btn_l, Color(GOLD, 0.96 if btn_l.has_point(mp) else 0.82), false, 1.6 if btn_l.has_point(mp) else 1.3)
	text(left_btn, btn_l.get_center() + Vector2(0., 6.), 16, GOLD, 1, ui, 0)
	draw_rect(btn_r, Color("14364cf0") if btn_r.has_point(mp) else Color("0c2132e2")); draw_rect(btn_r, Color(MINT, 0.92 if btn_r.has_point(mp) else 0.62), false, 1.5 if btn_r.has_point(mp) else 1.2)
	text(right_btn, btn_r.get_center() + Vector2(0., 6.), 16, MINT, 1, ui, 0)

func ending():
	var win: bool = game.mode==game.Mode.WIN
	var mob_e: bool = game.is_mobile_ui()
	draw_rect(Rect2(Vector2.ZERO,size),Color("0c1b30bc"))
	if game.royale and game.royale.active:
		var br = game.royale
		var gr: Dictionary = br.match_grade()
		var reward_c: int = br.calc_reward(win, int(br.placement), int(br.kills))
		var tiles := [
			["最终排名", "#%d / %d" % [int(br.placement), int(br.TOTAL)], GOLD if win else WHITE],
			["淘汰人数", "%d 人" % int(br.kills), MINT],
			["造成伤害", "%d" % roundi(float(br.damage_dealt)), Color("ff9e58")],
			["搜刮补给", "%d 箱" % int(br.crates_opened), Color("d688ff")],
			["存活时间", game.clock_text(float(br.elapsed)), MILK],
			["战局奖励", "+%d 币" % reward_c, GOLD],
		]
		var career_s := ""
		if game.return_state.has("progress"):
			var prg = game.return_state.progress
			career_s = "  ·  生涯 %d 胜 / 最高 %d 杀" % [int(prg.br_wins), int(prg.br_best_kills)]
			if win and bool(br.get("ach9_unlocked")):
				career_s += "  ·  「苍穹之王」"
		draw_scorecard(String(gr.grade), gr.col, "大吉大利 · 苍穹吃鸡!" if win else ("第 #%d / %d 名  ·  遗憾淘汰" % [br.placement, br.TOTAL]), "%s   ·   %s%s" % [String(gr.title), Island.MAP_SHORT[game.world.map_id], career_s], tiles, "再来一局" if mob_e else "Enter   再来一局", "返回自由探索" if mob_e else "Esc   返回自由探索", win)
		return
	if game.party.active:
		var field: Field = game.party.field
		var headline := "全队胜利" if win else ("双方战平" if field.result==Field.DRAW else "对手获胜")
		var score := "六座风塔" if field.roaming else "%d : %d" % [field.scores[field.local.side],field.scores[1-field.local.side]]
		var prompt := (("" if mob_e else "Enter   ")+"再战一局") if game.party.hosting else ("即将返回探索" if game.party.automatic else "等待房主再战")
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
		draw_scorecard(p_grade, p_col, "六塔齐鸣" if field.roaming else headline, "群岛联机行动   ·   %s" % Field.LABELS[game.party.kind], tiles, prompt, "离队" if mob_e else "Tab   离队", win)
		return
	if game.duo.active:
		var result := "双印齐鸣  ·  共鸣凯旋" if win else ("共鸣中断" if game.hp<=0. else "时间耗尽")
		var team: String = "AI 合作 · "+Arena.LEVELS[game.duo.trial.difficulty] if game.duo.bot else "双人共鸣"
		var restart := (("" if mob_e else "Enter   ")+"再战一局") if game.duo.leads() else "等待房主再战"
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
		draw_scorecard(d_grade, d_col, result, "垂星之主双人试炼   ·   %s" % team, tiles, restart, "返回自由探索" if mob_e else "Tab   返回自由探索", win)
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
		draw_scorecard(a_grade, a_col, "挑战成功 · 凯旋!" if win else "挑战失败 · 整备再战", a_sub, tiles, "再战一局" if mob_e else "Enter   再战一局", "返回探索" if mob_e else "Tab   返回探索", win)
		return
	if not win and float(game.busted_timer) > 0.0:
		# GTA Signature Slow-Mo Blue-Washed «已被拘捕 · BUSTED» Police Precinct Release Curtain!
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.02, 0.06, 0.18, 0.54))
		var bband := Rect2(0.0, center.y - 74.0, size.x, 148.0)
		draw_rect(bband, Color(0.02, 0.04, 0.08, 0.86))
		stroke(Vector2(0.0, bband.position.y), Vector2(size.x, bband.position.y), Color("449eff", 0.90), 2.2)
		stroke(Vector2(0.0, bband.end.y), Vector2(size.x, bband.end.y), Color("449eff", 0.90), 2.2)
		text("已   被   拘   捕", center + Vector2(0.0, 4.0), 56, Color("58b4ff"), 1, serif, 4)
		text("D  E  T  A  I  N  E  D", center + Vector2(0.0, 42.0), 18, Color(MILK, 0.88), 1, letters, 2)
		var b_fac := "赤沙治安哨站" if game.world.map_id == Island.MapId.DESERT else ("霜镜治安指挥所" if game.world.map_id == Island.MapId.FROST else "镜海治安分局")
		text(("押送%s保释 %.1fs  ·  罚金 -%d 风币  (" + ("轻触屏幕立刻离开)" if mob_e else "Enter 立刻离开)")) % [b_fac, float(game.busted_timer), int(game.busted_fine)], center + Vector2(0.0, 108.0), 16, GOLD, 1, ui, 1)
		return
	if not win and float(game.wasted_timer) > 0.0:
		# GTA Signature Slow-Mo Crimson-Washed «重伤送医 · WASTED» Hospital Respawn Curtain!
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.16, 0.02, 0.03, 0.52))
		var band := Rect2(0.0, center.y - 74.0, size.x, 148.0)
		draw_rect(band, Color(0.03, 0.02, 0.04, 0.84))
		stroke(Vector2(0.0, band.position.y), Vector2(size.x, band.position.y), Color("ff4442", 0.85), 2.2)
		stroke(Vector2(0.0, band.end.y), Vector2(size.x, band.end.y), Color("ff4442", 0.85), 2.2)
		text("重   伤   送   医", center + Vector2(0.0, 4.0), 56, Color("ff4a48"), 1, serif, 4)
		text("E  M  E  R  G  E  N  C  Y    E  V  A  C", center + Vector2(0.0, 42.0), 18, Color(MILK, 0.88), 1, letters, 2)
		var w_fac := "赤沙医疗前哨" if game.world.map_id == Island.MapId.DESERT else ("霜镜极地医疗站" if game.world.map_id == Island.MapId.FROST else "镜海医疗中心")
		text(("%s急救转运中 %.1fs  ·  预计医疗费 -%d 风币  (" + ("轻触屏幕立刻苏醒)" if mob_e else "Enter 立刻苏醒)")) % [w_fac, float(game.wasted_timer), int(game.wasted_fee)], center + Vector2(0.0, 108.0), 16, GOLD, 1, ui, 1)
		return
	emblem(center-Vector2(0,116),39.)
	text("六塔齐鸣，长风归来" if win else "风息未止",center+Vector2(0,8),54,MILK,1,serif)
	text("群岛重获光明，你仍可以自由探索。" if win else "在最近点亮的风塔重生，已收集的风晶保留。",center+Vector2(0,66),21,GOLD,1)
	text("轻触屏幕继续" if mob_e else "按 Enter 继续",center+Vector2(0,153),19,MINT,1)
