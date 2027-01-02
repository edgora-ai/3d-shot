extends RefCounted

const Arena = preload("res://arena.gd")
const PlatIcons = preload("res://platform/input/mobile_touch_icons.gd")

static func draw_photo_overlay(h):
	var g = h.game
	if g.photo_flash > 0.02:
		h.draw_rect(Rect2(Vector2.ZERO, h.size), Color(1., 1., 1., g.photo_flash * 0.85))
	if not g.photo_ui: return
	var pad := 34.
	var frame := Rect2(pad, pad, h.size.x - pad * 2., h.size.y - pad * 2.)
	var gc := Color(1., 1., 1., 0.16)
	for i in [1, 2]:
		var gx := frame.position.x + frame.size.x * float(i) / 3.0
		var gy := frame.position.y + frame.size.y * float(i) / 3.0
		h.draw_line(Vector2(gx, frame.position.y), Vector2(gx, frame.end.y), gc, 1.0)
		h.draw_line(Vector2(frame.position.x, gy), Vector2(frame.end.x, gy), gc, 1.0)
	var br := 22.
	for sx: float in [0.0, 1.0]:
		for sy: float in [0.0, 1.0]:
			var cx := lerpf(frame.position.x, frame.end.x, sx)
			var cy := lerpf(frame.position.y, frame.end.y, sy)
			var dx := 1.0 if sx < 0.5 else -1.0
			var dy := 1.0 if sy < 0.5 else -1.0
			h.draw_line(Vector2(cx, cy), Vector2(cx + dx * br, cy), h.GOLD, 2.0)
			h.draw_line(Vector2(cx, cy), Vector2(cx, cy + dy * br), h.GOLD, 2.0)
	var mm := roundi(clampf(1800.0 / maxf(20.0, g.photo_fov), 20.0, 85.0))
	var fname: String = g.PHOTO_FILTERS[g.photo_filter]
	var h_val: float = g.world.hour
	var tb_x: float = maxf(frame.position.x, 162.0) if g.is_mobile_ui() else frame.position.x
	var top_txt := "风屿摄影模式  ·  %dmm  f/1.8  ·  %02d:%02d  ·  %s" % [mm, floori(h_val), int(fmod(h_val, 1.) * 60.), fname]
	var top_w: float = maxf(348., h.ui.get_string_size(top_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x + 26.)
	var top_bar := Rect2(tb_x, frame.position.y - 2., minf(top_w, h.size.x - tb_x - pad), 30.)
	h.draw_rect(top_bar, Color("06121cc8"))
	h.text(top_txt, top_bar.position + Vector2(12., 20.), 13, h.GOLD, 0, h.ui, 0)
	if not g.is_mobile_ui():
		var bot_txt := "WASD 运镜 · Q/E 升降 · 滚轮变焦 · F 滤镜 · T 时间 · F5 天气 · 空格 拍摄 · H 隐藏框 · P 退出"
		var bw: float = h.ui.get_string_size(bot_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x + 32.
		var bot_bar := Rect2(h.center.x - bw * 0.5, frame.end.y - 34., bw, 30.)
		h.draw_rect(bot_bar, Color("06121cd4"))
		h.draw_rect(bot_bar, Color(h.MINT, 0.42), false, 1.0)
		h.text(bot_txt, Vector2(h.center.x, bot_bar.position.y + 20.), 13, h.MILK, 1, h.ui, 0)

static func draw_garage_menu(h):
	var g = h.game
	var scrim_w: float = h.size.x * 0.56
	h.draw_polygon(
		PackedVector2Array([Vector2(0., 0.), Vector2(scrim_w, 0.), Vector2(scrim_w, h.size.y), Vector2(0., h.size.y)]),
		PackedColorArray([Color(0.02, 0.06, 0.11, 0.72), Color(0.02, 0.06, 0.11, 0.0), Color(0.02, 0.06, 0.11, 0.0), Color(0.02, 0.06, 0.11, 0.72)])
	)
	var panel: Rect2 = h.garage_panel_rect()
	h.draw_rect(panel, Color("071522e8"))
	h.draw_rect(panel, Color(h.MINT, 0.36), false, 1.2)
	h.stroke(panel.position, panel.position + Vector2.RIGHT * panel.size.x, h.GOLD, 2.4)
	h.text("赤 隼 展 台  ·  改 装 工 坊", Vector2(panel.position.x + 20., panel.position.y + 42.), 28, h.MILK, 0, h.serif, 0)
	h.text("SKYWAKE 3D SHOWROOM & FORGE", Vector2(panel.position.x + 22., panel.position.y + 64.), 11, Color(h.MINT, 0.88), 0, h.letters, 0)
	var wallet := Rect2(panel.end.x - 182., panel.position.y + 18., 164., 42.)
	h.draw_rect(wallet, Color("0d2638f2"))
	h.draw_rect(wallet, Color(h.GOLD, 0.68), false, 1.2)
	h.diamond(wallet.position + Vector2(20., 21.), 6.5, h.GOLD)
	h.text("%d 风屿币" % g.progress.credits, wallet.position + Vector2(36., 28.), 17, h.GOLD, 0, h.ui, 0)
	h.text("兵器二阶进化" if g.is_mobile_ui() else "兵器二阶进化  ·  1–8", Vector2(panel.position.x + 20., panel.position.y + 90.), 13, h.MINT, 0, h.ui, 0)
	var mp: Vector2 = h.get_local_mouse_position()
	for i in g.UPGRADES.size():
		if i == 8:
			h.text("赤隼性能调校" if g.is_mobile_ui() else "赤隼性能调校  ·  9 / 0 / -", Vector2(panel.position.x + 20., panel.position.y + 324.), 13, h.GOLD, 0, h.ui, 0)
		var item: Dictionary = g.UPGRADES[i]
		var r: Rect2 = h.garage_card_rect(i)
		var owned: bool = g.upgrade_owned(i)
		var cost: int = int(item.cost)
		var afford: bool = g.progress.credits >= cost
		var hovered := r.has_point(mp)
		var accent_col: Color = h.GOLD if owned else (h.MINT if afford else Color(h.MILK, 0.35))
		h.draw_rect(r, Color("133447ee") if hovered else (Color("0d2836de") if owned else Color("081926d4")))
		h.draw_rect(r, Color(accent_col, 0.90 if hovered or owned else 0.36), false, 1.4 if hovered else 1.0)
		h.draw_rect(Rect2(r.position, Vector2(3.5, r.size.y)), accent_col)
		var kb := Rect2(r.position.x + 8., r.position.y + 7., 20., 20.)
		h.draw_rect(kb, Color("061420dc"))
		h.draw_rect(kb, Color(accent_col, 0.65), false, 1.)
		PlatIcons.draw_garage_icon(h, i, kb.get_center(), 7.5, accent_col)
		var tag := "已装 ✓" if owned else ("%d币" % cost)
		var title_s := String(item.name).replace(" · 二阶「", " · ").replace("二阶 · ", "").replace("「", "·").replace("」", "")
		var desc_s := String(item.desc)
		if desc_s.length() > 21: desc_s = desc_s.substr(0, 20) + "…"
		if i < 8:
			h.text(title_s, r.position + Vector2(34., 21.), 12, h.GOLD if owned else h.WHITE, 0, h.ui, 0)
			h.text(desc_s, r.position + Vector2(10., 40.), 10, Color(h.MILK, 0.82), 0, h.ui, 0)
			h.text(tag, Vector2(r.end.x - 8., r.position.y + 21.), 11, h.GOLD if owned else (h.MINT if afford else Color("ff8070")), 2, h.ui, 0)
		else:
			var c_title := title_s.split("（")[0]
			h.text(c_title, r.position + Vector2(33., 21.), 11, h.GOLD if owned else h.WHITE, 0, h.ui, 0)
			var c_desc := desc_s.substr(0, 13) + ("…" if desc_s.length() > 13 else "")
			h.text(c_desc, r.position + Vector2(9., 39.), 9, Color(h.MILK, 0.82), 0, h.ui, 0)
			h.text(tag, Vector2(r.end.x - 8., r.end.y - 6.), 10, h.GOLD if owned else (h.MINT if afford else Color("ff8070")), 2, h.ui, 0)
	var mob_g: bool = g.is_mobile_ui()
	h.text("共鸣流派核心  ·  点选切换" if mob_g else "共鸣流派核心  ·  工坊内 F1–F4 或点击切换", Vector2(panel.position.x + 20., panel.position.y + 408.), 13, Color("72f6ff"), 0, h.ui, 0)
	for ci in g.CORE_BUILDS.size():
		var cb: Dictionary = g.CORE_BUILDS[ci]
		var cr: Rect2 = h.garage_core_rect(ci)
		var sel: bool = g.progress.core_build == ci
		var hov := cr.has_point(mp)
		var cc := Color(String(cb.col))
		h.draw_rect(cr, Color("143648f2") if sel else (Color("0d2636e4") if hov else Color("071724d2")))
		h.draw_rect(cr, Color(cc, 0.95 if sel else (0.65 if hov else 0.28)), false, 1.5 if sel else 1.0)
		h.draw_rect(Rect2(cr.position, Vector2(3.5, cr.size.y)), cc)
		PlatIcons.draw_garage_icon(h, 11 + ci, cr.position + Vector2(18., 22.), 8.5, cc)
		h.text(String(cb.name) + ("  ✓" if sel else ""), cr.position + Vector2(32., 18.), 12, h.WHITE if sel else h.MILK, 0, h.ui, 0)
		h.text(String(cb.short), cr.position + Vector2(32., 35.), 10, Color(cc, 0.92), 0, h.ui, 0)
	h.text("实景金属车漆  ·  原厂 & 外岛领主传奇漆面" if mob_g else "实景金属车漆  ·  原厂 & 外岛领主传奇漆面 (C 切换)", Vector2(panel.position.x + 20., panel.position.y + 522.), 13, h.GOLD, 0, h.ui, 0)
	var cat: Array = g.garage_paint_catalog()
	var hover_paint := String(g.garage_paint_name)
	for pi in cat.size():
		var pt: Dictionary = cat[pi]
		var pr: Rect2 = h.garage_paint_rect(pi)
		var unlocked: bool = bool(pt.unlocked)
		var is_cur: bool = String(pt.name) == String(g.garage_paint_name)
		var hov := pr.has_point(mp)
		if hov:
			hover_paint = String(pt.name) if unlocked else ("%s  (击败「%s」解锁)" % [String(pt.name), String(pt.boss)])
		var pcol := Color(String(pt.hex))
		h.draw_rect(pr, pcol if unlocked else Color(pcol.r * 0.35, pcol.g * 0.35, pcol.b * 0.35, 0.85))
		h.draw_rect(pr, h.GOLD if is_cur else (h.WHITE if hov else Color(h.MILK, 0.30)), false, 2.4 if is_cur else 1.2)
		if not unlocked:
			h.text("锁", pr.get_center() + Vector2(0., 5.), 11, Color(h.MILK, 0.82), 1, h.ui, 0)
		elif is_cur:
			h.diamond(pr.get_center(), 4.5, h.WHITE)
	h.text("当前漆面：" + hover_paint, Vector2(panel.position.x + 20., panel.position.y + 577.), 13, Color(h.MILK, 0.92), 0, h.ui, 0)
	h.text("获取风屿币：风晶 +40 · 破韧 +35 · 擦车 +20 · 漂移 +15~75 · 点塔 +150", Vector2(panel.position.x + 20., panel.position.y + 597.), 11, Color(h.MILK, 0.68), 0, h.ui, 0)
	h.option(h.garage_close_rect(), "返回开放世界" if mob_g else "Esc / Z    返回开放世界", true)
	var avail_rw: float = maxf(220., h.size.x - panel.end.x - 24.)
	var r_hint := "单指拖动 360° 赏车 · 点选左侧色块换漆" if (mob_g and avail_rw < 470.) else ("单指拖动 360° 赏车   ·   点选左侧色块换漆   ·   外岛领主解锁传奇涂装" if mob_g else "鼠标拖动 360° 赏车   ·   C 键换漆   ·   外岛领主解锁传奇涂装")
	var rw: float = minf(avail_rw, h.ui.get_string_size(r_hint, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x + 28.)
	var rbox := Rect2(clampf(panel.end.x + (h.size.x - panel.end.x - rw) * 0.5, panel.end.x + 12., h.size.x - rw - 12.), h.size.y - 58., rw, 32.)
	h.draw_rect(rbox, Color("061420cc"))
	h.draw_rect(rbox, Color(h.GOLD, 0.48), false, 1.0)
	h.text(r_hint, Vector2(rbox.get_center().x, rbox.position.y + 21.), 13, h.GOLD, 1, h.ui, 0)

static func draw_pause_menu(h):
	var g = h.game
	h.draw_rect(Rect2(Vector2.ZERO, h.size), Color("05121ee2"))
	var panel: Rect2 = h.pause_panel_rect()
	h.draw_rect(panel, Color("081a2af4"))
	h.draw_rect(panel, Color(h.MINT, 0.30), false, 1.2)
	h.stroke(panel.position, panel.position + Vector2.RIGHT * panel.size.x, h.GOLD, 2.2)
	var title_text: String = "双 人 暂 停" if g.duo.active else "旅 途 休 整  ·  中 枢 面 板"
	if g.party.active: title_text = "组队中  ·  对局仍在继续"
	h.text(title_text, Vector2(h.center.x, panel.position.y + 52.), 32, h.MILK, 1, h.serif, 0)
	var mp: Vector2 = h.get_local_mouse_position()
	var mob_p: bool = g.is_mobile_ui()
	var tab_names := ["触控指南", "画面与音频设置", "风屿全境档案"] if mob_p else ["1  概览操作", "2  画面与音频设置", "3  风屿全境档案"]
	for ti in 3:
		var tr: Rect2 = h.pause_tab_rect(ti)
		var sel: bool = g.pause_tab == ti
		var hov := tr.has_point(mp)
		h.draw_rect(tr, Color("13384cf0") if sel else (Color("0d2738dd") if hov else Color("071623cc")))
		h.draw_rect(tr, Color(h.GOLD if sel else h.MINT, 0.90 if sel else (0.55 if hov else 0.25)), false, 1.4 if sel else 1.0)
		h.text(tab_names[ti], tr.get_center() + Vector2(0., 6.), 15, h.GOLD if sel else h.MILK, 1, h.ui, 0)
	if g.pause_tab == 1:
		var mob_s: bool = g.is_mobile_ui()
		var rows := [
			["背景音乐 / 电台音量", "%d%%" % roundi(g.sound.bgm_volume * 100.), g.sound.bgm_volume],
			["空间战斗与环境音效", "%d%%" % roundi(g.sound.sfx_volume * 100.), g.sound.sfx_volume],
			["触控视角灵敏度" if mob_s else "鼠标视角灵敏度", "%d" % roundi(g.sensitivity * 4000.), clampf((g.sensitivity - 0.001) / 0.005, 0., 1.)],
		]
		for ri in rows.size():
			var ry := panel.position.y + 162. + float(ri) * 52.
			h.text(String(rows[ri][0]), Vector2(panel.position.x + 88., ry + 23.), 17, h.MILK, 0, h.ui, 0)
			var bm: Rect2 = h.setting_btn_rect(ri, 0)
			var bp: Rect2 = h.setting_btn_rect(ri, 1)
			h.option(bm, "−", false)
			h.option(bp, "+", false)
			h.bar(Vector2(bm.end.x + 14., ry + 13.), bp.position.x - bm.end.x - 28., float(rows[ri][2]), h.MINT, 8.)
			h.text(String(rows[ri][1]), Vector2((bm.end.x + bp.position.x) * 0.5, ry + 32.), 13, h.GOLD, 1, h.letters, 0)
		var is_gles3 := RenderingServer.get_current_rendering_method() == "gl_compatibility"
		var qual_lbl := ("流畅省电" if g.performance_mode else "均衡高清") if is_gles3 else ("流畅省电" if g.performance_mode else ("均衡高清" if h.get_viewport().scaling_3d_mode == Viewport.SCALING_3D_MODE_FSR else "原生清晰"))
		var toggles := [
			[3, "渲染画质档位" if mob_s else "渲染画质档位 (L)", qual_lbl],
			[4, "镜头动效强度" if mob_s else "镜头动效强度 (K)", "减弱防晕模式" if g.reduced_motion else "标准商业动效"],
			[5, "全局音频开关" if mob_s else "全局音频开关 (N)", "已静音" if g.sound.muted else "空间立体声 · 开启"],
			[6, "触控与手感设置" if mob_s else "显示模式 (F11)", "打开设置抽屉 ›" if mob_s else ("全屏沉浸" if DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN else "窗口模式")],
		]
		for tg in toggles:
			var r_idx: int = int(tg[0])
			var ry := panel.position.y + 162. + float(r_idx) * 52.
			h.text(String(tg[1]), Vector2(panel.position.x + 88., ry + 23.), 17, h.MILK, 0, h.ui, 0)
			h.option(h.setting_toggle_rect(r_idx), String(tg[2]), r_idx == 3 and not g.performance_mode)
	elif g.pause_tab == 2:
		var cx_l := panel.position.x + 48.
		var cy := panel.position.y + 150.
		h.text("主岛进度  ·  风塔共鸣 %d / 6    |    风晶收集 %d / 24    |    风屿币 %d" % [g.progress.lit.size(), g.progress.shards.size(), g.progress.credits], Vector2(cx_l, cy), 15, h.GOLD, 0, h.ui, 0)
		var active_cb: Dictionary = g.CORE_BUILDS[clampi(g.progress.core_build, 0, g.CORE_BUILDS.size() - 1)]
		h.text(("当前流派核心：%s  —  %s" if mob_p else "当前流派核心：%s  —  %s  (按 Z 进改装工坊切换)") % [String(active_cb.name), String(active_cb.short)], Vector2(cx_l, cy + 24.), 13, Color(String(active_cb.col)), 0, h.ui, 0)
		h.stroke(Vector2(cx_l, cy + 38.), Vector2(panel.end.x - 48., cy + 38.), Color(h.MILK, 0.18), 1.0)
		h.text("外海五大镇岛领主  &  传奇车漆解锁档案", Vector2(cx_l, cy + 59.), 14, h.MINT, 0, h.ui, 0)
		if g.events:
			for bi in g.events.outer_bosses.size():
				var ob: Dictionary = g.events.outer_bosses[bi]
				var by := cy + 70. + float(bi) * 35.
				var b_rect := Rect2(cx_l, by, panel.size.x - 96., 31.)
				var done: bool = bool(ob.defeated)
				var acc := Color(String(ob.accent))
				h.draw_rect(b_rect, Color("0f2d38d8") if done else Color("071522c8"))
				h.draw_rect(Rect2(b_rect.position, Vector2(3.5, b_rect.size.y)), acc)
				h.draw_rect(b_rect, Color(acc, 0.72 if done else 0.25), false, 1.0)
				h.text("%02d · %s  (%s)" % [bi + 1, String(ob.name), String(ob.isle_name)], Vector2(cx_l + 14., by + 21.), 14, h.WHITE if done else h.MILK, 0, h.ui, 0)
				h.text("掉落漆面：%s" % String(ob.paint_name), Vector2(h.center.x + 24., by + 21.), 13, acc, 0, h.ui, 0)
				h.text("已讨伐 · 已解锁 ✓" if done else "待讨伐 (+%d 币)" % int(ob.credits), Vector2(b_rect.end.x - 14., by + 21.), 13, h.GOLD if done else Color(h.MILK, 0.70), 2, h.ui, 0)
		var ach_y := cy + 266.
		h.text("风屿成就勋章墙  ·  %d / %d" % [g.progress.achievements.size(), g.ACHIEVEMENTS.size()], Vector2(cx_l, ach_y), 14, h.GOLD, 0, h.ui, 0)
		var aw := 168.
		var ah := 38.
		for ai in g.ACHIEVEMENTS.size():
			var ac: Dictionary = g.ACHIEVEMENTS[ai]
			var got: bool = ai in g.progress.achievements
			var ar := Rect2(cx_l + float(ai % 5) * (aw + 11.), ach_y + 10. + float(ai / 5) * (ah + 8.), aw, ah)
			h.draw_rect(ar, Color("163442e8") if got else Color("071522cc"))
			h.draw_rect(Rect2(ar.position, Vector2(3.0, ar.size.y)), h.GOLD if got else Color(h.MILK, 0.22))
			h.draw_rect(ar, Color(h.GOLD, 0.78) if got else Color(h.MILK, 0.16), false, 1.0)
			h.text(String(ac.name) + (" ✓" if got else ""), Vector2(ar.position.x + 10., ar.position.y + 16.), 12, h.GOLD if got else Color(h.MILK, 0.65), 0, h.ui, 0)
			h.text(String(ac.desc), Vector2(ar.position.x + 10., ar.position.y + 32.), 11, Color(h.MILK, 0.85 if got else 0.48), 0, h.ui, 0)
		var best_s := 0
		var total_stars := 0
		for sp in g.progress.speed_best:
			best_s = maxi(best_s, sp)
			if sp >= 185: total_stars += 3
			elif sp >= 140: total_stars += 2
			elif sp >= 80: total_stars += 1
		h.text("环海测速三星总评：★ %d / 18  (极速 %d KM/H)    ·    环岛计时赛最佳：%s" % [total_stars, best_s, g.clock_text(g.progress.best) if g.progress.best > 0. else "未完赛"], Vector2(cx_l, panel.end.y - 82.), 14, h.GOLD if total_stars > 0 else Color(h.MILK, 0.85), 0, h.ui, 0)
	else:
		var left := [["WASD / Shift", "移动 · 疾跑 · 骑鹿冲刺"], ["空格 / Ctrl", "跳跃滑翔攀爬 / 潜行·空中踏盾滑坡"], ["Q / F", "瞬步闪避 / 天风破(卷火龙卷)"], ["Y / Alt·~", "念力抓抛 / 时间静止蓄力弹射"], ["左 / 右键", "攻击·重击 / 精准弹反·瞄准"], ["中键 / [", "慢动作 8 扇区战术武器轮盘"], ["1–8 / X", "切换装备 / 投掷破片手雷"]]
		var audio: String = "静音" if g.sound.muted else "声音开"
		var look := ["− / =", "视角灵敏度  %d" % roundi(float(g.sensitivity) * 4000.)]
		var quality: String = "流畅" if g.performance_mode else "清晰"
		var right := [["E / V", "采摘烹饪·驯鹿·劫车·安全屋 / 召车"], ["Tab", "掏出「镜海智联手机」接镜海派单"], ["Z / P", "改装工坊·核心 / 摄影模式"], ["M / T", "全境大地图 / 时光流转"], ["C / R", "换车色 / 环岛计时赛"], ["N / F11 / L", audio + " / 全屏 / " + quality + "画质"], ["X (菜单)", "退出游戏"]]
		if g.cs_mode and g.cs_mode.active:
			left = [["WASD/Shift/Ctrl", "移动 · 静步 · 蹲伏"], ["空格", "跳跃 · 准备期跳过冻结"], ["左 / 右键", "开火·投掷 / AWP 两段开镜"], ["1–7 / R", "切换武器道具 / 换弹"], ["B / F4", "军械购买 / 一键全装"], ["E", "安放或拆除 C4 炸弹"], ["F6", "切换 Dust2 / Mirage / Inferno / Skyport"]]
			right = [["Tab", "按住查看 5v5 实时战绩"], ["Esc", "继续对局 / 关闭面板"], ["返回主标题", "彻底退出 5v5 爆破模式"], ["L / N", quality + "画质 / " + audio], look, ["F11", "全屏模式"], ["X (菜单)", "退出游戏"]]
			h.stroke(Vector2(panel.position.x + 56., panel.end.y - 118.), Vector2(panel.end.x - 56., panel.end.y - 118.), Color(h.GOLD, .28))
			var cs_mn := String(g.cs_mode.map_data.get("name_cn", "晴港沙城"))
			h.text("%s · %s (5v5)  ·  CT %d : %d T  ·  第 %d 回合" % [cs_mn, g.cs_mode.current_map_id, g.cs_mode.rules.ct_score, g.cs_mode.rules.t_score, g.cs_mode.rules.round_num], Vector2(h.center.x, panel.end.y - 88.), 15, h.GOLD, 1, h.ui, 0)
		elif g.royale and g.royale.active:
			left = [["WASD / Shift", "战术移动 · 疾跑"], ["空格 / Ctrl", "跳跃 · 伞降滑翔 / 蹲伏"], ["Z / Q·E", "卧倒隐匿 / 左右探头闪身"], ["左 / 右键", "开火 / 倍镜瞄准射击"], ["1–5 / B·I", "切枪·投掷 / 战术背包配件"], ["R / G / X", "换弹 / 捏雷投掷 / 医疗补给"], ["Shift+G", "遥控引爆已贴附 C4"]]
			right = [["Tab / M", "打开战术缩圈大地图"], ["V", "召唤空投载具（限未损毁）"], ["返回主标题", "退出吃鸡，返回自由探索"], ["Esc", "继续对局"], ["L / H / N", quality + "画质 / 界面 / " + audio], look, ["F11 / X", "全屏 / 退出游戏"]]
			h.stroke(Vector2(panel.position.x + 56., panel.end.y - 118.), Vector2(panel.end.x - 56., panel.end.y - 118.), Color(h.GOLD, .28))
			h.text("苍穹吃鸡 · 30人空降决战  ·  剩余 %d 人  ·  已淘汰 %d 人" % [g.royale.alive_count(), int(g.royale.kills)], Vector2(h.center.x, panel.end.y - 88.), 15, h.GOLD, 1, h.ui, 0)
		elif g.party.active:
			left[0] = ["WASD", "移动"]; left[1] = ["Shift", "疾跑"]; left[2] = ["空格", "跳跃 · 按住滑翔"]
			right = [["Tab", "离开队伍 · 返回原位"], ["Esc", "关闭菜单"], ["L", "画质 · " + quality], ["H / N", "界面 / " + audio], look, ["F11", "全屏"], ["X", "退出游戏"]]
			if g.party.field.roaming: right[1] = ["M / E", "地图 / 点亮风塔"]
			elif g.party.field.can_order(g.party.field.local.side): right[1] = ["Z / X / C / V", "跟随 / 集火 / 守点 / 自主"]
		elif g.arena.visible:
			left[0] = ["WASD", "移动"]; left[1] = ["Shift", "疾跑"]; left[2] = ["空格", "跳跃 · 按住滑翔"]
			right = [["Tab", "退出对战，返回原位"], ["胜负后 Enter", "再战一局"], ["L", "画质 · " + quality], ["H / N", "界面 / " + audio], look, ["F11", "全屏"], ["X", "退出游戏"]]
			if g.duo.peer:
				right[0] = ["Tab", "解散队伍，返回探索"]; right[1] = ["Esc", "双方同步恢复"]
				if g.duo.hosting: right[5] = ["F4", "队友离开时 AI 接替 · " + ("开" if g.duo.bot_on_leave else "关")]
			elif g.arena.match_id == Arena.Match.TEAM:
				right[1] = ["Z / X / C / V", "跟随 / 集火 / 守点 / 自主"]
		else:
			var extra := "点顶栏「触控」可随时调灵敏度、辅助瞄准、陀螺仪、瞬狙松手开火与按键缩放" if mob_p else ("B 机群围攻 · G(空手) 小队对战 · J 首领决斗 · 赤隼车库(进室内) 精修换漆消星 · L " + quality + "画质")
			if g.driving and not mob_p:
				left = [["W / S", "加速 / 制动、倒车"], ["A / D", "转向"], ["鼠标", "环视 · 行驶中自动回正"], ["空格", "制动 · 转向时漂移"], ["Shift", "超频加速"], ["C / X", "车身换色 / 车载电台"], ["E", "停稳下车"]]
				right[0] = ["R", "退出计时赛" if g.racing else "开始环岛计时赛"]
				right[1] = ["U", "返回上个检查点" if g.racing else "计时赛中返回赛道"]
				extra = "光门 %02d / %02d    用时 %s" % [g.gate, g.world.gates.size(), g.clock_text(g.lap_time)] if g.racing else "按 F 键可一键展开 VTOL 飞行翼冲向天空浮岛"
			h.stroke(Vector2(panel.position.x + 56., panel.end.y - 118.), Vector2(panel.end.x - 56., panel.end.y - 118.), Color(h.GOLD, .28))
			h.text(extra, Vector2(h.center.x, panel.end.y - 88.), 15, h.GOLD, 1, h.ui, 0)
		if mob_p:
			if g.cs_mode and g.cs_mode.active:
				left = [["左手摇杆", "移动 · 轻推静步走 · 推满疾跑"], ["右手滑屏", "非线性压枪跟瞄 · 辅助瞄准吸附"], ["开火 / 瞬狙", "AWP 按住开火自动开镜 · 松手击发"], ["开镜 / 换弹", "点「开镜」切倍率 · 点「换弹」装填"], ["蹲伏 / 跳跃", "点按下蹲控弹道 · 点「跳跃」连跳"], ["投掷道具", "点切烟雾/闪光/燃烧/高爆手雷"], ["C4 / 拆弹", "靠近包点按住「安放/拆除」交互"]]
				right = [["顶栏 · 购买", "准备期一键买枪买甲或全装速购"], ["顶栏 · 切图", "切换 Dust2/Mirage/Inferno/Skyport"], ["顶栏 · 触控", "调灵敏度/三四指爪/帧率/清晰度"], ["顶栏 · 战绩", "查看 5v5 实时经济与击杀"], ["丢弃 / 切枪", "底部快捷槽切主枪/副枪/战术刃"], ["声源雷达", "外圈方向弧线指示敌方脚步与枪声"], ["安卓返回键", "快捷关闭面板或呼出暂停菜单"]]
			elif g.royale and g.royale.active:
				left = [["左手摇杆", "跳伞选点 / 移动 · 上滑锁自动奔跑"], ["右手滑屏", "非线性跟瞄 · 倍镜开镜精准射击"], ["开火 / 瞄准", "按住开火扫射 · 点「瞄准」切换倍镜"], ["卧倒 / 蹲伏", "点「蹲」潜行 · 长按卧倒草丛隐匿"], ["左右探头", "点按左侧/右侧探头键掩体闪身枪"], ["医疗 / 投掷", "一键自动打药 · 长按「投掷」捏雷"], ["情景交互", "靠近补给箱自动拾取 · 点交互登车"]]
				right = [["顶栏 · 背包", "实时换倍镜/枪口/扩容/道具/涂装"], ["顶栏 · 地图", "查看电磁风暴安全区与空投落点"], ["顶栏 · 触控", "调灵敏度/开火模式/帧率/按键缩放"], ["载具驾驶", "靠近超跑登乘 · 独立漂移与加速键"], ["遥控 C4", "贴附后点右侧「引爆」键远程起爆"], ["声源雷达", "外圈提示枪声与近处载具方位"], ["安卓返回键", "快捷关闭背包地图或呼出暂停"]]
			else:
				left = [["左手摇杆", "移动 · 上滑过圈松手锁自动奔跑"], ["右手滑屏", "非线性调镜 · 甩镜惯性 · 辅助瞄准"], ["攻击 / 开火", "拖屏跟瞄 · 近战长按重击 · 空中下落斩"], ["跳跃 / 滑翔", "地面跳不误开翼 · 空中再点展翼滑翔"], ["蹲伏 / 卧倒", "点按下蹲 · 长按 0.3s 匍匐 · 水中下潜"], ["瞬步 / 大招", "极限闪避时空反击 · 满能金光天风破"], ["情景交互", "自动切上车/登艇/点亮/对话/拾取"]]
				right = [["顶栏 · 触控", "调灵敏度/辅瞄/陀螺仪/帧率/缩放"], ["顶栏 · 地图", "全境大地图 · 双指捏合与按钮缩放"], ["顶栏 · 派单", "打开镜海手机直触接单 / 召车召艇"], ["载具 / 飞行", "独立漂移键 · 展翼自动切上升/下降"], ["武器轮盘", "底部快捷切装或呼出 8 扇区轮盘"], ["改装 / 试装", "主标题或车库随时换皮肤与枪械涂装"], ["安卓返回键", "快捷关闭任意弹窗或呼出暂停菜单"]]
		for c in 2:
			for i in left.size():
				var row: Array = left[i] if c == 0 else right[i]
				var p := Vector2(panel.position.x + 56. + c * 468., panel.position.y + 168. + i * 42.)
				var k_str := String(row[0])
				h.text(k_str, p, 14 if k_str.length() > 12 else 16, h.GOLD, 0, h.ui if mob_p else h.letters, 0)
				h.text(row[1], p + Vector2(142., 0.), 16, h.WHITE, 0, h.ui, 0)
	h.option(h.pause_title_rect(), "返回主标题", false)
	h.option(h.pause_resume_rect(), "继续旅途" if mob_p else "Esc   继续旅途", true)
	h.option(h.pause_quit_rect(), "退出游戏" if mob_p else "X   退出游戏", false)
