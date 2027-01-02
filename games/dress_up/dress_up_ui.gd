class_name DressUpUI
extends Control

## Cute Candy-Pastel Kid-Friendly UI for Starlight Dress-Up
## Features vector icons, 4 one-click outfits, virtual joystick & star compass.

const COL_CREAM := Color("fff9fc")
const COL_CARD := Color("fff2f8")
const COL_PINK := Color("ff6fa5")
const COL_PINK_DEEP := Color("e64986")
const COL_LILAC := Color("a77bff")
const COL_MINT := Color("43cfa8")
const COL_GOLD := Color("ffb838")
const COL_INK := Color("4a2e4b")
const COL_SUB := Color("876589")

const TABS := ["小可爱", "漂亮裙", "头饰", "甜美色", "发型妆容", "魔法屋"]

var game: Node = null
var active_tab := 1
var _hit_rects: Array[Dictionary] = []

var _ui_font := SystemFont.new()
var _title_font := SystemFont.new()
var _box := StyleBoxFlat.new()
var _scroll_clip: Control = null
var _scroll_rect_raw := Rect2()

var _toast_text := ""
var _toast_col := COL_PINK
var _toast_timer := 0.0
var _hover_pos := Vector2(-999, -999)
var panel_scroll_y := 0.0
var _panel_max_scroll := 0.0
var _pulse_key := ""
var _pulse_t := 0.0
var _tip_idle_t := 5.5


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui_font.font_names = PackedStringArray(["PingFang SC", "Hiragino Sans GB", "Heiti SC", "Microsoft YaHei", "Arial"])
	_title_font.font_names = PackedStringArray(["PingFang SC", "Hiragino Sans GB", "Heiti SC", "Arial Rounded MT Bold", "Arial"])
	_title_font.font_weight = 700
	_ui_font.font_weight = 500
	_scroll_clip = Control.new()
	_scroll_clip.name = "ScrollClip"
	_scroll_clip.clip_contents = true
	_scroll_clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_scroll_clip.draw.connect(_draw_scroll_clip)
	add_child(_scroll_clip)


func is_portrait() -> bool:
	return size.y > size.x * 1.05


func is_mobile_ui() -> bool:
	return game != null and (bool(game.touch_ui_active) or is_portrait())


func virtual_scale() -> float:
	if is_portrait() and size.x > 640.0:
		return size.x / 520.0
	return 1.0


func _vsize() -> Vector2:
	return size / virtual_scale()


func _is_hov(vr: Rect2) -> bool:
	return vr.has_point(_hover_pos / virtual_scale())


func ui_scale() -> float:
	var vsz := _vsize()
	if is_portrait():
		return clampf(vsz.x / 480.0, 0.85, 1.25)
	return clampf(minf(vsz.y / 720.0, vsz.x / 1280.0), 0.74, 1.35)


func _vsafe_insets() -> Rect2:
	var vsz := _vsize()
	var sc := virtual_scale()
	var pad_x := 14.0 if is_portrait() else 16.0
	var pad_y := 12.0 if is_portrait() else 14.0
	if OS.has_feature("mobile"):
		var win_sz := DisplayServer.window_get_size()
		if win_sz.x > 0 and win_sz.y > 0 and size.x > 10.0 and size.y > 10.0:
			var sa := DisplayServer.get_display_safe_area()
			var sx := size.x / float(win_sz.x)
			var sy := size.y / float(win_sz.y)
			var l := maxf(pad_x, (float(sa.position.x) * sx + 8.0) / sc)
			var t := maxf(pad_y, (float(sa.position.y) * sy + 6.0) / sc)
			var r := maxf(pad_x, (float(win_sz.x - sa.end.x) * sx + 8.0) / sc)
			var b := maxf(pad_y, (float(win_sz.y - sa.end.y) * sy + 6.0) / sc)
			return Rect2(l, t, maxf(100.0, vsz.x - l - r), maxf(100.0, vsz.y - t - b))
	return Rect2(pad_x, pad_y, maxf(100.0, vsz.x - pad_x * 2.0), maxf(100.0, vsz.y - pad_y * 2.0))


func safe_insets() -> Rect2:
	var vr := _vsafe_insets()
	var sc := virtual_scale()
	return Rect2(vr.position * sc, vr.size * sc)


func scroll_panel(delta: float) -> void:
	panel_scroll_y = clampf(panel_scroll_y + delta / virtual_scale(), 0.0, maxf(0.0, _panel_max_scroll))
	queue_redraw()
	if _scroll_clip != null:
		_scroll_clip.queue_redraw()


func _vjoystick_radius() -> float:
	return 56.0 * ui_scale() if is_mobile_ui() else 56.0


func joystick_radius() -> float:
	return _vjoystick_radius() * virtual_scale()


func show_toast(msg: String, col := COL_PINK, dur := 2.2) -> void:
	_toast_text = msg
	_toast_col = col
	_toast_timer = dur
	queue_redraw()


func clear_toast() -> void:
	_toast_timer = 0.0
	_toast_text = ""
	queue_redraw()


func pulse_card(act: String, idx: int) -> void:
	_pulse_key = "%s:%d" % [act, idx]
	_pulse_t = 0.24
	if act != "open_wardrobe":
		_tip_idle_t = 0.0
	queue_redraw()


func tick(dt: float) -> void:
	if _tip_idle_t > 0.0 and not is_portrait():
		_tip_idle_t = maxf(0.0, _tip_idle_t - dt)
	if _pulse_t > 0.0:
		_pulse_t = maxf(0.0, _pulse_t - dt)
		queue_redraw()
	if _toast_timer > 0.0:
		_toast_timer = maxf(0.0, _toast_timer - dt)
		queue_redraw()
	elif game != null and (bool(game.dancing) or float(game.bubble_timer) > 0.0 or float(game.polaroid_timer) > 0.0 or float(game.showtime_t) > 0.0 or not bool(game.in_wardrobe)):
		queue_redraw()


func update_hover(pos: Vector2) -> void:
	_hover_pos = pos
	queue_redraw()


func hit_test(pos: Vector2) -> Dictionary:
	for i in range(_hit_rects.size() - 1, -1, -1):
		var r: Rect2 = _hit_rects[i]["rect"]
		if r.has_point(pos):
			return _hit_rects[i]
	return {}


func is_over_panel(pos: Vector2) -> bool:
	if game == null or not bool(game.in_wardrobe):
		return joystick_rect().has_point(pos) or not hit_test(pos).is_empty()
	return wardrobe_panel_rect().has_point(pos) or not hit_test(pos).is_empty()


func _vwardrobe_panel_rect() -> Rect2:
	var sr := _vsafe_insets()
	var vsz := _vsize()
	if is_portrait():
		var ph := clampf(vsz.y * 0.445, 348.0, 468.0)
		return Rect2(sr.position.x, sr.end.y - ph, sr.size.x, ph)
	var pw := clampf(sr.size.x * 0.34, 340.0, 456.0)
	var ph := clampf(sr.size.y - 6.0, 460.0, 748.0)
	return Rect2(sr.position.x, sr.position.y + (sr.size.y - ph) * 0.5, pw, ph)


func wardrobe_panel_rect() -> Rect2:
	var vr := _vwardrobe_panel_rect()
	var sc := virtual_scale()
	return Rect2(vr.position * sc, vr.size * sc)


func _vjoystick_center() -> Vector2:
	var sr := _vsafe_insets()
	var rad := _vjoystick_radius()
	var off := 32.0 if is_mobile_ui() else 38.0
	return Vector2(sr.position.x + rad + off * 0.5, sr.end.y - rad - 48.0)


func joystick_center() -> Vector2:
	return _vjoystick_center() * virtual_scale()


func joystick_rect() -> Rect2:
	var c: Vector2 = game.joy_anchor if (game != null and bool(game._joy_active) and Vector2(game.joy_anchor).x >= 0.0) else joystick_center()
	var rr := joystick_radius() + 14.0 * virtual_scale()
	return Rect2(c - Vector2(rr, rr), Vector2(rr * 2.0, rr * 2.0))


func _draw_pill(r: Rect2, fill: Color, border: Color, bw := 2, radius := 16, canvas: CanvasItem = null) -> void:
	var target: CanvasItem = self if canvas == null else canvas
	_box.bg_color = fill
	_box.border_color = border
	_box.set_border_width_all(bw)
	_box.set_corner_radius_all(radius)
	var tall := r.size.y >= 34.0 and fill.a > 0.75
	_box.shadow_color = Color(border.darkened(0.32), 0.22 if tall else 0.14)
	_box.shadow_size = 6 if tall else 3
	_box.shadow_offset = Vector2(0.0, 2.8 if tall else 2.0)
	target.draw_style_box(_box, r)
	if fill.a > 0.80 and r.size.x > 40.0 and r.size.y >= 26.0:
		var hi_y := r.position.y + float(bw) + 1.5
		target.draw_line(Vector2(r.position.x + float(radius) * 0.72, hi_y), Vector2(r.end.x - float(radius) * 0.72, hi_y), Color(Color.WHITE, 0.65), 1.6, true)


func _txt(s: String, pos: Vector2, px: int, col := COL_INK, align := 0, font: Font = null, canvas: CanvasItem = null, origin_v := Vector2.ZERO) -> void:
	if font == null:
		font = _ui_font
	var target: CanvasItem = self if canvas == null else canvas
	var sc := virtual_scale()
	if sc > 1.05:
		var rpx := roundi(float(px) * sc)
		var rw := font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, rpx).x if align != 0 else 0.0
		var rp := ((pos - origin_v) * sc - Vector2(rw * 0.5 * float(align), 0.0)).round()
		target.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		target.draw_string(font, rp, s, HORIZONTAL_ALIGNMENT_LEFT, -1, rpx, col)
		target.draw_set_transform(-origin_v * sc, 0.0, Vector2(sc, sc))
		return
	var w := font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x if align != 0 else 0.0
	var p := (pos - Vector2(w * 0.5 * float(align), 0.0)).round()
	target.draw_string(font, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, px, col)


func _add_hit(r: Rect2, action: String, idx := 0, extra := "", clip_scroll := false) -> void:
	var sc := virtual_scale()
	var use_r := r
	if clip_scroll and _scroll_rect_raw.size.y > 0.0:
		use_r = r.intersection(_scroll_rect_raw)
		if use_r.size.y < 14.0 or use_r.size.x < 14.0:
			return
	var sr := Rect2(use_r.position * sc, use_r.size * sc)
	var hr := sr.grow(6.0 * sc) if (is_mobile_ui() and not action.begins_with("rhythm_lane")) else sr
	_hit_rects.append({"rect": hr, "action": action, "idx": idx, "extra": extra})


func _draw() -> void:
	_hit_rects.clear()
	if game == null or size.x < 100.0:
		return
	var sc := virtual_scale()
	var vsz := _vsize()
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(sc, sc))

	_draw_top_right_tools()

	if bool(game.in_wardrobe):
		_draw_wardrobe_panel()
		_draw_wardrobe_stage_tools()
	else:
		if _scroll_clip != null:
			_scroll_clip.visible = false
		_draw_playground_hud()

	_draw_speech_bubble()
	_draw_polaroid_preview()
	_draw_rhythm_summary_modal()
	_draw_polaroid_modal()

	if _toast_timer > 0.0 and not _toast_text.is_empty():
		var a := clampf(minf(_toast_timer * 2.5, 1.0), 0.0, 1.0)
		var sr := _vsafe_insets()
		var port_w := is_portrait() and bool(game.in_wardrobe)
		var max_tw := (sr.size.x - 196.0) if port_w else (sr.size.x - 24.0)
		var tw := minf(max_tw, _ui_font.get_string_size(_toast_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 14 if is_portrait() else 16).x + 36.0)
		var use_mid := (not bool(game.in_wardrobe) and sr.size.x >= 1100.0 and not is_portrait())
		var r_act := game.rhythm != null and bool(game.rhythm.active)
		var play_ty := (sr.position.y + 114.0) if (r_act and is_portrait()) else ((sr.position.y + 114.0) if r_act else (sr.position.y + 166.0 if is_portrait() else sr.position.y + 64.0))
		var ty := (sr.position.y + 2.0) if use_mid else (play_ty if not bool(game.in_wardrobe) else (sr.position.y + 2.0 if port_w else sr.position.y + 4.0))
		var tx := sr.position.x if port_w else (lerpf(sr.position.x + 450.0, sr.end.x - 440.0, 0.5) - tw * 0.5 if use_mid else (vsz.x * 0.5 - tw * 0.5))
		var tr := Rect2(tx, ty, tw, 36.0 if is_portrait() else 38.0)
		_draw_pill(tr, Color(COL_CREAM, 0.96 * a), Color(_toast_col, 0.95 * a), 2, 19)
		_txt(_toast_text, Vector2(tr.get_center().x, tr.position.y + 25.0), 14 if is_portrait() else 16, Color(COL_INK, a), 1, _title_font)

	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw_top_right_tools() -> void:
	var sr := _vsafe_insets()
	var port := is_portrait()
	var mood_names := ["晴空", "晚霞", "粉夜"] if port else ["晴空草地", "蜜桃晚霞", "星光粉夜"]
	var m_lbl: String = ("" if port else "天气: ") + mood_names[int(game.world.sky_mood) % 3] if game.world != null else "天气"
	var snd_lbl := "静音" if (game.audio != null and game.audio.muted) else ("音乐" if port else "音乐开")
	var btns := [
		{"act": "sky", "lbl": m_lbl, "w": 64.0 if port else 114.0, "col": COL_LILAC},
		{"act": "photo", "lbl": "拍照" if port else "拍照留念", "w": 54.0 if port else 92.0, "col": COL_GOLD},
		{"act": "mute", "lbl": snd_lbl, "w": 54.0 if port else 72.0, "col": COL_MINT},
	]
	if not bool(game.in_wardrobe):
		btns.push_front({"act": "open_wardrobe", "lbl": "换装" if port else "回去换衣服", "w": 58.0 if port else 118.0, "col": COL_PINK})

	var rx := sr.end.x
	var y := sr.position.y
	for i in range(btns.size() - 1, -1, -1):
		var b: Dictionary = btns[i]
		var w := float(b["w"])
		var r := Rect2(rx - w, y, w, 34.0 if port else 38.0)
		var hov := _is_hov(r)
		var c: Color = b["col"]
		_draw_pill(r, Color(c, 0.22) if hov else Color(COL_CREAM, 0.95), c, 2, 18)
		_txt(String(b["lbl"]), Vector2(r.get_center().x, r.position.y + (22.0 if port else 24.0)), 12 if port else 13, COL_INK, 1, _title_font)
		_add_hit(r, String(b["act"]))
		rx -= w + 6.0


func _draw_wardrobe_panel() -> void:
	var pr := _vwardrobe_panel_rect()
	_draw_pill(pr, Color(COL_CREAM, 0.95), Color("ffb3d1"), 3, 24)

	var charm_val := int(game.toys.charm_score()) if (game != null and game.toys != null) else 100
	var prog: Dictionary = game.catalog.collection_progress()
	# Title Banner + Live Star Bank + Collection Progress + Charm Score
	var hdr := Rect2(pr.position.x + 14.0, pr.position.y + 10.0, pr.size.x - 28.0, 44.0)
	_draw_pill(hdr, Color("ffe3f0"), Color("ff9bc4"), 0, 16)
	_txt("✨ 星梦换装乐园", hdr.position + Vector2(12.0, 29.0), 19 if is_portrait() else 20, COL_PINK_DEEP, 0, _title_font)
	var wallet_r := Rect2(hdr.end.x - 166.0, hdr.position.y + 8.0, 74.0, 28.0)
	_draw_pill(wallet_r, Color("fff7d6"), COL_GOLD, 1, 14)
	_txt("⭐ %d" % int(game.catalog.star_bank), Vector2(wallet_r.get_center().x, wallet_r.position.y + 19.0), 12, COL_PINK_DEEP, 1, _title_font)
	var charm_r := Rect2(hdr.end.x - 86.0, hdr.position.y + 8.0, 78.0, 28.0)
	_draw_pill(charm_r, Color.WHITE, COL_PINK, 1, 14)
	_txt("📖 %d/%d" % [int(prog.get("owned", 0)), int(prog.get("total", 0))], Vector2(charm_r.get_center().x, charm_r.position.y + 19.0), 11, COL_LILAC, 1, _title_font)

	var cw := pr.size.x - 28.0
	var cx := pr.position.x + 14.0
	var cat: DressUpCatalog = game.catalog
	var sel: Dictionary = game.selection

	# Tappable Bunny Wish Order Banner (jumps directly to matching Wardrobe tab!)
	var pre_y := hdr.end.y + 6.0
	if game.session != null:
		var w_info: Dictionary = game.session.current_wish()
		var wr := Rect2(cx, pre_y, cw, 26.0)
		_draw_pill(wr, Color("fff9dd"), COL_GOLD, 1, 13)
		_txt("🐰 " + String(w_info.get("title", "")), wr.position + Vector2(10.0, 17.0), 11, COL_INK, 0, _title_font)
		_txt("+%d⭐ 去▶" % int(w_info.get("reward", 4)), Vector2(wr.end.x - 10.0, wr.position.y + 17.0), 11, COL_PINK_DEEP, 2, _title_font)
		_add_hit(wr, "wish_jump")
		pre_y += 32.0

	# One-Click Curated Presets Row ("魔法套装" with mini dress icons!)
	if not cat.presets.is_empty():
		var pn := mini(4, cat.presets.size())
		var pgap := 6.0
		var pw := (cw - pgap * float(pn - 1)) / float(pn)
		for pi in pn:
			var p: Dictionary = cat.presets[pi]
			var pre_r := Rect2(cx + float(pi) * (pw + pgap), pre_y, pw, 34.0)
			var pcol := Color(String(p.get("swatch", "ff8db8")))
			var hov := _is_hov(pre_r)
			_draw_pill(pre_r, Color(pcol, 0.32 if hov else 0.18), pcol, 2 if hov else 1, 15)
			DressUpIcons.draw_icon(self, String(p.get("icon", "outfit_princess")), Vector2(pre_r.position.x + 15.0, pre_r.get_center().y), 9.0, pcol, COL_GOLD, COL_INK)
			_txt(String(p.get("name", "")), Vector2(pre_r.position.x + 28.0, pre_r.position.y + 22.0), 11, COL_INK, 0, _title_font)
			_add_hit(pre_r, "preset", pi)
		pre_y += 42.0

	# 6 Illustrated Category Tabs (Icon on top + Label below so pre-readers recognize everything!)
	var tab_icons := ["char_muyu", "tab_outfit", "acc_tiara", "tab_color", "acc_stars", "wing_butterfly"]
	var tab_y := pre_y
	var gap := 5.0
	var tw := (cw - gap * float(TABS.size() - 1)) / float(TABS.size())
	for ti in TABS.size():
		var tr := Rect2(cx + float(ti) * (tw + gap), tab_y, tw, 44.0)
		var is_sel := ti == active_tab
		var hov := _is_hov(tr)
		_draw_pill(tr, COL_PINK if is_sel else (Color("ffeaf3") if hov else Color.WHITE), COL_PINK if is_sel else Color("f3c2d8"), 2 if is_sel else 1, 14)
		DressUpIcons.draw_icon(self, tab_icons[ti], Vector2(tr.get_center().x, tr.position.y + 15.0), 9.5, Color.WHITE if is_sel else COL_PINK, COL_GOLD, Color.WHITE if is_sel else COL_INK)
		_txt(TABS[ti], Vector2(tr.get_center().x, tr.position.y + 38.0), 11, Color.WHITE if is_sel else COL_INK, 1, _title_font if is_sel else _ui_font)
		_add_hit(tr, "tab", ti)

	# Smooth hardware-clipped Scrollable Toy-Box Content Area!
	var content_top := tab_y + 50.0
	var by := pr.end.y - 102.0
	var avail_h := maxf(80.0, by - content_top - 6.0)
	_scroll_rect_raw = Rect2(cx, content_top, cw, avail_h)
	if _scroll_clip != null:
		var sc := virtual_scale()
		_scroll_clip.visible = true
		_scroll_clip.position = _scroll_rect_raw.position * sc
		_scroll_clip.size = _scroll_rect_raw.size * sc
		_scroll_clip.queue_redraw()

	# Bottom Row: Mystery Box / Music Dance / Twirl / Wave + Primary "Go to Toy Playground!" button
	var is_dnc := game != null and bool(game.dancing)
	var bw4 := (cw - 18.0) / 4.0
	var mini_acts := [
		{"act": "mystery_box", "lbl": "🎁 盲盒", "col": COL_LILAC, "on": false},
		{"act": "dance", "lbl": "🎵 停舞" if is_dnc else "🎵 跳舞", "col": COL_PINK, "on": is_dnc},
		{"act": "twirl", "lbl": "💃 转圈", "col": COL_GOLD, "on": false},
		{"act": "wave", "lbl": "👋 比心", "col": COL_MINT, "on": false},
	]
	for mi in mini_acts.size():
		var m: Dictionary = mini_acts[mi]
		var mr := Rect2(cx + float(mi) * (bw4 + 6.0), by, bw4, 36.0)
		var mc: Color = m["col"]
		var m_on := bool(m["on"])
		_draw_pill(mr, mc if m_on else (Color(mc, 0.18) if _is_hov(mr) else Color.WHITE), COL_GOLD if m_on else mc, 2, 16)
		_txt(String(m["lbl"]), Vector2(mr.get_center().x, mr.position.y + 23.0), 12 if is_portrait() else 13, Color.WHITE if m_on else COL_INK, 1, _title_font)
		_add_hit(mr, String(m["act"]))

	var go_r := Rect2(cx, pr.end.y - 56.0, cw, 44.0)
	var go_hov := _is_hov(go_r)
	_draw_pill(go_r, Color("ff5c99") if go_hov else COL_PINK, COL_GOLD, 2, 22)
	_txt("换好啦 · 去彩虹乐园玩游戏！ ▶", Vector2(go_r.get_center().x, go_r.position.y + 28.0), 17, Color.WHITE, 1, _title_font)
	_add_hit(go_r, "go_play")


func _draw_scroll_clip() -> void:
	if game == null or _scroll_clip == null or not _scroll_clip.visible or _scroll_rect_raw.size.y < 10.0:
		return
	var sc := virtual_scale()
	var cx := _scroll_rect_raw.position.x
	var content_top := _scroll_rect_raw.position.y
	var cw := _scroll_rect_raw.size.x
	var avail_h := _scroll_rect_raw.size.y
	var orig := _scroll_rect_raw.position
	_scroll_clip.draw_set_transform(-orig * sc, 0.0, Vector2(sc, sc))

	var cat: DressUpCatalog = game.catalog
	var sel: Dictionary = game.selection
	var cy := content_top - panel_scroll_y
	var cols_n := 3 if is_portrait() else 2
	var cols_toy := 3 if is_portrait() else 2
	var content_end_y := cy
	match active_tab:
		0: # Characters + Stage Mood Expressions + Saved Wardrobe Slots
			_txt("选一位小可爱 (点她会害羞比心哦!)", Vector2(cx + 4.0, cy + 15.0), 13, COL_PINK_DEEP, 0, _title_font, _scroll_clip, orig)
			cy += 22.0
			var chw := (cw - 10.0) * 0.5
			for ci in cat.characters.size():
				var ch: Dictionary = cat.characters[ci]
				var r := Rect2(cx + float(ci) * (chw + 10.0), cy, chw, 66.0 if is_portrait() else 72.0)
				_draw_toy_card(r, String(ch.get("name", "")), Color(String(ch.get("accent", "ff85b3"))), int(sel.get("char_idx", 0)) == ci, "char", ci, "char_muyu" if ci == 0 else "char_lingfeng", _scroll_clip, orig)
			cy += 74.0 if is_portrait() else 80.0
			_txt("换个舞台小表情 😊", Vector2(cx + 4.0, cy + 14.0), 13, COL_LILAC, 0, _title_font, _scroll_clip, orig)
			cy += 20.0
			var moods := ["😊 甜美笑", "😉 俏皮眼", "🤩 星星眼", "🎵 欢唱"]
			var mw4 := (cw - 18.0) / 4.0
			var cur_mood := int(game.mood_preset)
			for mi in 4:
				var mr := Rect2(cx + float(mi) * (mw4 + 6.0), cy, mw4, 34.0)
				var msel := cur_mood == mi
				_draw_pill(mr, Color("ffe3f2") if msel else Color.WHITE, COL_PINK if msel else Color("e4c6da"), 2 if msel else 1, 14, _scroll_clip)
				_txt(moods[mi], Vector2(mr.get_center().x, mr.position.y + 22.0), 11, COL_PINK_DEEP if msel else COL_INK, 1, _title_font if msel else _ui_font, _scroll_clip, orig)
				_add_hit(mr, "stage_mood", mi, "", true)
			cy += 44.0
			_txt("我的专属搭配收藏 (点空位存当前/点已存直接穿)", Vector2(cx + 4.0, cy + 14.0), 12, COL_PINK_DEEP, 0, _title_font, _scroll_clip, orig)
			cy += 20.0
			var sw3 := (cw - 12.0) / 3.0
			for si in 3:
				var sr_slot := Rect2(cx + float(si) * (sw3 + 6.0), cy, sw3, 52.0)
				var has_s := game.session != null and bool(game.session.has_slot(si))
				var s_lbl := String(game.session.saved_slots[si].get("name", "套装%d" % (si + 1))) if has_s else "存为造型%d" % (si + 1)
				_draw_pill(sr_slot, Color("ffeaf4") if has_s else Color.WHITE, COL_PINK if has_s else Color("dec5d8"), 2 if has_s else 1, 14, _scroll_clip)
				DressUpIcons.draw_icon(_scroll_clip, "save_slot", Vector2(sr_slot.position.x + 18.0, sr_slot.get_center().y), 9.5, COL_PINK if has_s else COL_LILAC, COL_GOLD, COL_INK)
				_txt(s_lbl, Vector2(sr_slot.position.x + 32.0, sr_slot.get_center().y + 4.0), 11, COL_INK, 0, _title_font if has_s else _ui_font, _scroll_clip, orig)
				_add_hit(sr_slot, "slot_use", si, "", true)
				if has_s:
					var ovr := Rect2(sr_slot.end.x - 22.0, sr_slot.position.y + 3.0, 19.0, 18.0)
					_draw_pill(ovr, Color("fff7d6"), COL_GOLD, 1, 9, _scroll_clip)
					_txt("存", Vector2(ovr.get_center().x, ovr.position.y + 13.0), 10, COL_PINK_DEEP, 1, _title_font, _scroll_clip, orig)
					_add_hit(ovr, "slot_save", si, "", true)
			content_end_y = cy + 58.0

		1: # 2-Column Horizontal Dress Cards + 2x4 Large Quick Candy Color Dots!
			_txt("挑件漂亮小裙子 ✨", Vector2(cx + 4.0, cy + 15.0), 14, COL_PINK_DEEP, 0, _title_font, _scroll_clip, orig)
			cy += 22.0
			var pal: Dictionary = cat.palettes[clampi(int(sel.get("palette_idx", 0)), 0, cat.palettes.size() - 1)]
			var pcol := Color(String(pal.get("primary", "ff8db8")))
			var ocw := (cw - 8.0) * 0.5
			var card_h_d := 52.0 if is_portrait() else 64.0
			var row_gap_d := 6.0 if is_portrait() else 8.0
			for oi in cat.outfits.size():
				var o: Dictionary = cat.outfits[oi]
				var r := Rect2(cx + float(oi % 2) * (ocw + 8.0), cy + float(oi / 2) * (card_h_d + row_gap_d), ocw, card_h_d)
				_draw_outfit_card_horiz(r, String(o.get("name", o.get("tag", ""))), pcol, int(sel.get("outfit_idx", 0)) == oi, "outfit", oi, String(o.get("icon", "outfit_princess")), _scroll_clip, orig)
			cy += float((cat.outfits.size() + 1) / 2) * (card_h_d + row_gap_d) + 4.0
			_txt("点糖果珠立刻换色：", Vector2(cx + 4.0, cy + 14.0), 12, COL_LILAC, 0, _title_font, _scroll_clip, orig)
			cy += 20.0
			var p_n := cat.palettes.size()
			var dot_step := cw / 4.0
			for pi in p_n:
				var qpal: Dictionary = cat.palettes[pi]
				var qc := Color(String(qpal.get("primary", "ff8db8")))
				var center := Vector2(cx + (float(pi % 4) + 0.5) * dot_step, cy + 18.0 + float(pi / 4) * 38.0)
				var dot_r := Rect2(center - Vector2(20.0, 18.0), Vector2(40.0, 36.0))
				var is_psel := int(sel.get("palette_idx", 0)) == pi
				_scroll_clip.draw_circle(center + Vector2(0.0, 2.0), 14.5, Color(0.25, 0.08, 0.25, 0.16))
				_scroll_clip.draw_circle(center, 14.5 if not is_psel else 16.5, qc)
				_scroll_clip.draw_circle(center + Vector2(-4.2, -4.2), 4.0, Color(Color.WHITE, 0.68))
				_scroll_clip.draw_arc(center, 14.5 if not is_psel else 17.0, 0.0, TAU, 20, COL_PINK_DEEP if is_psel else Color.WHITE, 2.8 if is_psel else 1.8, true)
				if cat.unlock_cost("palette_idx", pi) > 0:
					var lkc := center + Vector2(12.5, -10.0)
					_scroll_clip.draw_circle(lkc, 7.0, Color("fff3c4"))
					DressUpIcons.draw_icon(_scroll_clip, "lock", lkc, 5.2, COL_GOLD, COL_GOLD, COL_INK)
				_add_hit(dot_r, "palette", pi, "", true)
			content_end_y = cy + float((p_n + 3) / 4) * 38.0 + 6.0

		2: # 3D Hair Accessories (Illustrated Toy Grid)
			_txt("戴上闪亮头饰！", Vector2(cx + 4.0, cy + 15.0), 14, COL_PINK_DEEP, 0, _title_font, _scroll_clip, orig)
			cy += 22.0
			var card_w := (cw - 8.0 * float(cols_n - 1)) / float(cols_n)
			for ai in cat.hair_accessories.size():
				var acc: Dictionary = cat.hair_accessories[ai]
				var r := Rect2(cx + float(ai % cols_n) * (card_w + 8.0), cy + float(ai / cols_n) * 74.0, card_w, 66.0)
				_draw_toy_card(r, String(acc.get("name", "")), Color(String(acc.get("swatch", "ffd86b"))), int(sel.get("hair_acc_idx", 0)) == ai, "hair_acc", ai, String(acc.get("icon", "acc_tiara")), _scroll_clip, orig)
			content_end_y = cy + float((cat.hair_accessories.size() + cols_n - 1) / cols_n) * 74.0

		3: # 8 Pastel Color Themes
			_txt("换个喜欢的糖果色", Vector2(cx + 4.0, cy + 15.0), 14, COL_PINK_DEEP, 0, _title_font, _scroll_clip, orig)
			cy += 22.0
			var card_w := (cw - 8.0 * float(cols_n - 1)) / float(cols_n)
			for pi in cat.palettes.size():
				var pal: Dictionary = cat.palettes[pi]
				var r := Rect2(cx + float(pi % cols_n) * (card_w + 8.0), cy + float(pi / cols_n) * 64.0, card_w, 56.0)
				_draw_palette_card(r, pal, int(sel.get("palette_idx", 0)) == pi, pi, _scroll_clip, orig)
			content_end_y = cy + float((cat.palettes.size() + cols_n - 1) / cols_n) * 64.0

		4: # Hairstyles + Hair Dye & Eye Colors (auto closeup focuses head!)
			_txt("换一个甜美发型", Vector2(cx + 4.0, cy + 15.0), 14, COL_PINK_DEEP, 0, _title_font, _scroll_clip, orig)
			cy += 22.0
			var hcw := (cw - 8.0 * float(cols_toy - 1)) / float(cols_toy)
			for hi in cat.hairstyles.size():
				var hs: Dictionary = cat.hairstyles[hi]
				var r := Rect2(cx + float(hi % cols_toy) * (hcw + 8.0), cy + float(hi / cols_toy) * 74.0, hcw, 66.0)
				_draw_toy_card(r, String(hs.get("name", "")), Color(String(hs.get("swatch", "ffd4e8"))), int(sel.get("hairstyle_idx", 0)) == hi, "hairstyle", hi, String(hs.get("icon", "hair_short")), _scroll_clip, orig)
			cy += float((cat.hairstyles.size() + cols_toy - 1) / cols_toy) * 74.0 + 6.0
			_txt("换个新发色", Vector2(cx + 4.0, cy + 14.0), 14, COL_PINK_DEEP, 0, _title_font, _scroll_clip, orig)
			cy += 20.0
			var card_w := (cw - 8.0 * float(cols_n - 1)) / float(cols_n)
			for hci in cat.hair_colors.size():
				var hc: Dictionary = cat.hair_colors[hci]
				var r := Rect2(cx + float(hci % cols_n) * (card_w + 8.0), cy + float(hci / cols_n) * 45.0, card_w, 39.0)
				_draw_choice_card(r, String(hc.get("name", "")), "", Color(String(hc.get("hex", "ffffff"))), int(sel.get("hair_color_idx", 0)) == hci, "hair_color", hci, "hair_short" if hci > 0 else "char_muyu", _scroll_clip, orig)
			cy += float((cat.hair_colors.size() + cols_n - 1) / cols_n) * 45.0 + 8.0
			_txt("宝石亮晶晶眼睛", Vector2(cx + 4.0, cy + 14.0), 14, COL_LILAC, 0, _title_font, _scroll_clip, orig)
			cy += 20.0
			for eci in cat.eye_colors.size():
				var ec: Dictionary = cat.eye_colors[eci]
				var r := Rect2(cx + float(eci % cols_n) * (card_w + 8.0), cy + float(eci / cols_n) * 44.0, card_w, 38.0)
				_draw_choice_card(r, String(ec.get("name", "")), "", Color(String(ec.get("hex", "ffffff"))), int(sel.get("eye_color_idx", 0)) == eci, "eye_color", eci, "tab_star", _scroll_clip, orig)
			content_end_y = cy + float((cat.eye_colors.size() + cols_n - 1) / cols_n) * 44.0

		5: # Follow Pet Companion + Back Wings & Handheld Toys
			_txt("选一位随行小萌宠", Vector2(cx + 4.0, cy + 15.0), 14, COL_GOLD, 0, _title_font, _scroll_clip, orig)
			cy += 22.0
			var pet_defs := [
				{"name": "云朵垂耳兔", "icon": "pet_bunny", "col": Color("ff9ac6")},
				{"name": "星月小精灵", "icon": "pet_star", "col": Color("ffe066")},
				{"name": "草莓布丁猫", "icon": "pet_cat", "col": Color("ffc4dd")},
			]
			var pet_cur := int(game.toys.pet_type) if game.toys != null else 0
			var pw3 := (cw - 12.0) / 3.0
			for pti in pet_defs.size():
				var pd: Dictionary = pet_defs[pti]
				var pr_card := Rect2(cx + float(pti) * (pw3 + 6.0), cy, pw3, 62.0)
				_draw_toy_card(pr_card, String(pd["name"]), pd["col"] as Color, pet_cur == pti, "pet_select", pti, String(pd["icon"]), _scroll_clip, orig)
			cy += 70.0
			_txt("背上魔法小翅膀", Vector2(cx + 4.0, cy + 15.0), 14, COL_PINK_DEEP, 0, _title_font, _scroll_clip, orig)
			cy += 22.0
			var card_w := (cw - 8.0 * float(cols_n - 1)) / float(cols_n)
			for wi in cat.back_wings.size():
				var wg: Dictionary = cat.back_wings[wi]
				var r := Rect2(cx + float(wi % cols_n) * (card_w + 8.0), cy + float(wi / cols_n) * 72.0, card_w, 64.0)
				_draw_toy_card(r, String(wg.get("name", "")), Color(String(wg.get("swatch", "9ef0ff"))), int(sel.get("wing_idx", 0)) == wi, "wing", wi, String(wg.get("icon", "wing_butterfly")), _scroll_clip, orig)
			cy += float((cat.back_wings.size() + cols_n - 1) / cols_n) * 72.0 + 8.0
			_txt("手里拿件宝贝吧", Vector2(cx + 4.0, cy + 15.0), 14, COL_LILAC, 0, _title_font, _scroll_clip, orig)
			cy += 22.0
			for pri in cat.hand_props.size():
				var hp: Dictionary = cat.hand_props[pri]
				var r := Rect2(cx + float(pri % cols_n) * (card_w + 8.0), cy + float(pri / cols_n) * 72.0, card_w, 64.0)
				_draw_toy_card(r, String(hp.get("name", "")), Color(String(hp.get("swatch", "ffd86b"))), int(sel.get("prop_idx", 0)) == pri, "prop", pri, String(hp.get("icon", "prop_wand")), _scroll_clip, orig)
			content_end_y = cy + float((cat.hand_props.size() + cols_n - 1) / cols_n) * 72.0

	_panel_max_scroll = maxf(0.0, (content_end_y + panel_scroll_y) - (content_top + avail_h))
	panel_scroll_y = clampf(panel_scroll_y, 0.0, _panel_max_scroll)
	if _panel_max_scroll > 4.0:
		var track_h := avail_h - 6.0
		var tx := cx + cw - 5.0
		_scroll_clip.draw_rect(Rect2(tx, content_top + 2.0, 4.0, track_h), Color("f2d5e6"))
		var thumb_h := clampf(track_h * (avail_h / (avail_h + _panel_max_scroll)), 24.0, track_h)
		var thumb_y := content_top + 2.0 + (panel_scroll_y / _panel_max_scroll) * (track_h - thumb_h)
		_scroll_clip.draw_rect(Rect2(tx, thumb_y, 4.0, thumb_h), COL_PINK)
		if _panel_max_scroll - panel_scroll_y > 16.0:
			var cue_r := Rect2(cx + cw - 118.0, content_top + avail_h - 21.0, 108.0, 19.0)
			_draw_pill(cue_r, Color(COL_CREAM, 0.94), Color("f0b4d2"), 1, 9, _scroll_clip)
			_txt("↓ 下滑更多", Vector2(cue_r.get_center().x, cue_r.position.y + 13.0), 10, COL_PINK_DEEP, 1, _title_font, _scroll_clip, orig)
	_scroll_clip.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw_toy_card(r: Rect2, label: String, swatch: Color, selected: bool, act: String, idx: int, icon_id: String, canvas: CanvasItem = null, origin_v := Vector2.ZERO) -> void:
	var target: CanvasItem = self if canvas == null else canvas
	var skey := String(game.SELECT_KEY_MAP.get(act, "")) if game != null else ""
	var cost: int = game.catalog.unlock_cost(skey, idx) if (game != null and not skey.is_empty()) else 0
	var is_locked := cost > 0
	var hov := _is_hov(r)
	var pulse := sin((_pulse_t / 0.24) * PI) * 3.5 if (_pulse_t > 0.0 and _pulse_key == "%s:%d" % [act, idx]) else 0.0
	var dr := r.grow(pulse)
	var bg := Color("f6eef4") if is_locked else (Color("ffe3f2") if selected else (Color("fff8fc") if hov else Color("fffbfd")))
	var bd := Color("d8c4d4") if is_locked else (COL_PINK if selected else (COL_LILAC if hov else Color("efcce0")))
	_draw_pill(dr, bg, bd, 3 if selected else 1, 16, target)
	var ic_c := Vector2(dr.get_center().x, dr.position.y + dr.size.y * 0.38)
	var ic_rad := minf(22.0, dr.size.y * 0.31)
	target.draw_circle(ic_c, ic_rad + 2.5, Color(Color.WHITE, 0.90))
	target.draw_circle(ic_c, ic_rad, Color(swatch, 0.14 if is_locked else (0.28 if selected else 0.14)))
	target.draw_arc(ic_c, ic_rad, 0.0, TAU, 24, Color(COL_GOLD if selected else swatch, 0.65 if selected else 0.45), 1.6, true)
	target.draw_arc(ic_c, ic_rad + 2.6, 0.0, TAU, 24, Color(COL_PINK if selected else Color("edd4e5"), 0.55), 1.0, true)
	DressUpIcons.draw_icon(target, icon_id, ic_c, ic_rad * 0.82, swatch, COL_GOLD, COL_INK)
	if is_locked:
		var lr := Rect2(dr.end.x - 46.0, dr.position.y + 5.0, 41.0, 18.0)
		_draw_pill(lr, Color("fff3c4"), COL_GOLD, 1, 9, target)
		DressUpIcons.draw_icon(target, "lock", Vector2(lr.position.x + 10.0, lr.get_center().y), 5.5, COL_GOLD, COL_GOLD, COL_INK)
		_txt("%d★" % cost, Vector2(lr.position.x + 18.0, lr.position.y + 13.0), 10, COL_PINK_DEEP, 0, _title_font, target, origin_v)
	elif selected:
		var badge_c := Vector2(dr.end.x - 13.0, dr.position.y + 13.0)
		target.draw_circle(badge_c, 8.5, COL_GOLD)
		_txt("★", badge_c + Vector2(0.0, 4.0), 10, Color.WHITE, 1, _title_font, target, origin_v)
	_txt(label, Vector2(dr.get_center().x, dr.end.y - 8.0), 12, COL_SUB if is_locked else (COL_PINK_DEEP if selected else COL_INK), 1, _title_font if selected else _ui_font, target, origin_v)
	_add_hit(r, act, idx, "", canvas != null)


func _draw_outfit_card_horiz(r: Rect2, label: String, swatch: Color, selected: bool, act: String, idx: int, icon_id: String, canvas: CanvasItem = null, origin_v := Vector2.ZERO) -> void:
	var target: CanvasItem = self if canvas == null else canvas
	var skey := String(game.SELECT_KEY_MAP.get(act, "")) if game != null else ""
	var cost: int = game.catalog.unlock_cost(skey, idx) if (game != null and not skey.is_empty()) else 0
	var is_locked := cost > 0
	var hov := _is_hov(r)
	var pulse := sin((_pulse_t / 0.24) * PI) * 3.0 if (_pulse_t > 0.0 and _pulse_key == "%s:%d" % [act, idx]) else 0.0
	var dr := r.grow(pulse)
	var bg := Color("f6eef4") if is_locked else (Color("ffe3f2") if selected else (Color("fff8fc") if hov else Color("fffbfd")))
	var bd := Color("d8c4d4") if is_locked else (COL_PINK if selected else (COL_LILAC if hov else Color("efcce0")))
	_draw_pill(dr, bg, bd, 3 if selected else 1, 16, target)
	var ic_c := Vector2(dr.position.x + 25.0, dr.get_center().y)
	target.draw_circle(ic_c, 17.5, Color.WHITE)
	target.draw_circle(ic_c, 16.0, Color(swatch, 0.16 if is_locked else (0.30 if selected else 0.15)))
	target.draw_arc(ic_c, 16.5, 0.0, TAU, 22, COL_GOLD if selected else swatch, 1.5, true)
	DressUpIcons.draw_icon(target, icon_id, ic_c, 12.5, swatch, COL_GOLD, COL_INK)
	_txt(label, Vector2(dr.position.x + 48.0, dr.get_center().y + 5.0), 13 if is_portrait() else 14, COL_SUB if is_locked else (COL_PINK_DEEP if selected else COL_INK), 0, _title_font if selected else _ui_font, target, origin_v)
	if is_locked:
		var lr := Rect2(dr.end.x - 42.0, dr.position.y + 4.0, 38.0, 17.0)
		_draw_pill(lr, Color("fff3c4"), COL_GOLD, 1, 8, target)
		DressUpIcons.draw_icon(target, "lock", Vector2(lr.position.x + 9.0, lr.get_center().y), 5.0, COL_GOLD, COL_GOLD, COL_INK)
		_txt("%d★" % cost, Vector2(lr.position.x + 16.0, lr.position.y + 12.0), 9, COL_PINK_DEEP, 0, _title_font, target, origin_v)
	elif selected:
		var badge_c := Vector2(dr.end.x - 12.0, dr.position.y + 12.0)
		target.draw_circle(badge_c, 8.0, COL_GOLD)
		_txt("★", badge_c + Vector2(0.0, 3.5), 9, Color.WHITE, 1, _title_font, target, origin_v)
	_add_hit(r, act, idx, "", canvas != null)


func _draw_choice_card(r: Rect2, label: String, sub: String, swatch: Color, selected: bool, act: String, idx: int, icon_id := "", canvas: CanvasItem = null, origin_v := Vector2.ZERO) -> void:
	var target: CanvasItem = self if canvas == null else canvas
	var hov := _is_hov(r)
	var bg := Color("ffe2f0") if selected else (Color("fff8fb") if hov else Color.WHITE)
	var bd := COL_PINK if selected else (COL_LILAC if hov else Color("f3d5e5"))
	_draw_pill(r, bg, bd, 3 if selected else 1, 14, target)
	var dot_c := Vector2(r.position.x + 21.0, r.get_center().y)
	target.draw_circle(dot_c, 13.0, Color("efe3f5"))
	target.draw_arc(dot_c, 13.0, 0.0, TAU, 18, Color(COL_LILAC, 0.35), 1.0, true)
	DressUpIcons.draw_icon(target, icon_id, dot_c, 10.5, swatch, COL_GOLD, COL_INK)
	if sub.is_empty():
		_txt(label, Vector2(r.position.x + 40.0, r.get_center().y + 5.0), 13, COL_INK, 0, _title_font if selected else _ui_font, target, origin_v)
	else:
		_txt(label, Vector2(r.position.x + 40.0, r.position.y + 20.0), 13, COL_INK, 0, _title_font if selected else _ui_font, target, origin_v)
		_txt(sub, Vector2(r.position.x + 40.0, r.position.y + 37.0), 11, COL_SUB, 0, null, target, origin_v)
	_add_hit(r, act, idx, "", canvas != null)


func _draw_palette_card(r: Rect2, pal: Dictionary, selected: bool, idx: int, canvas: CanvasItem = null, origin_v := Vector2.ZERO) -> void:
	var target: CanvasItem = self if canvas == null else canvas
	var hov := _is_hov(r)
	var bg := Color("ffe2f0") if selected else (Color("fff8fb") if hov else Color.WHITE)
	var bd := COL_PINK if selected else (COL_LILAC if hov else Color("f3d5e5"))
	_draw_pill(r, bg, bd, 3 if selected else 1, 14, target)
	var sw: Array = pal.get("swatch", ["ff8db8", "fff3f8", "ff4f8b"])
	var gem_y := r.position.y + 18.0
	var gem_gap := minf(18.0, (r.size.x - 28.0) * 0.30)
	for si in mini(3, sw.size()):
		var gx := r.get_center().x + (float(si) - 1.0) * gem_gap
		var gc := Vector2(gx, gem_y)
		var gcol := Color(String(sw[si]))
		target.draw_circle(gc, 10.0, Color.WHITE)
		target.draw_circle(gc, 8.6, gcol)
		target.draw_circle(gc + Vector2(-2.2, -2.5), 2.4, Color(Color.WHITE, 0.55))
		target.draw_arc(gc, 8.8, 0.0, TAU, 16, Color(COL_INK, 0.16), 1.1, true)
	var pal_cost: int = game.catalog.unlock_cost("palette_idx", idx) if game != null else 0
	if pal_cost > 0:
		var plr := Rect2(r.end.x - 44.0, r.position.y + 4.0, 40.0, 16.0)
		_draw_pill(plr, Color("fff3c4"), COL_GOLD, 1, 8, target)
		DressUpIcons.draw_icon(target, "lock", Vector2(plr.position.x + 9.0, plr.get_center().y), 5.0, COL_GOLD, COL_GOLD, COL_INK)
		_txt("%d★" % pal_cost, Vector2(plr.position.x + 16.0, plr.position.y + 12.0), 9, COL_PINK_DEEP, 0, _title_font, target, origin_v)
	_txt(String(pal.get("name", "")), Vector2(r.get_center().x, r.end.y - 8.0), 12, COL_SUB if pal_cost > 0 else COL_INK, 1, _title_font if selected else _ui_font, target, origin_v)
	_add_hit(r, "palette", idx, "", canvas != null)


func _draw_wardrobe_stage_tools() -> void:
	var sr := _vsafe_insets()
	var pr := _vwardrobe_panel_rect()
	var vsz := _vsize()
	var stage_cx := (vsz.x * 0.5) if is_portrait() else lerpf(pr.end.x, sr.end.x, 0.5)
	var cmode: int = int(game.wardrobe_closeup_mode)
	var zoom_lbl := "🔍 全身" if cmode == 1 else "🔍 近景"
	var stage_btns := [
		{"act": "spin_left", "lbl": "↺ 转左", "w": 66.0, "col": COL_LILAC},
		{"act": "toggle_closeup", "lbl": zoom_lbl, "w": 74.0, "col": COL_PINK},
		{"act": "runway_show", "lbl": "💃 走秀评分", "w": 96.0, "col": COL_GOLD},
		{"act": "spin_right", "lbl": "↻ 转右", "w": 66.0, "col": COL_LILAC},
	]
	# Placed cleanly below top-right tools so full-body boots & torso NEVER get occluded!
	var sx := sr.end.x
	var sy := sr.position.y + (40.0 if is_portrait() else 46.0)
	for i in range(stage_btns.size() - 1, -1, -1):
		var sb: Dictionary = stage_btns[i]
		var bw := float(sb["w"])
		var r := Rect2(sx - bw, sy, bw, 32.0)
		var col: Color = sb["col"]
		_draw_pill(r, Color(col, 0.22) if _is_hov(r) else Color(COL_CREAM, 0.94), col, 2, 16)
		_txt(String(sb["lbl"]), Vector2(r.get_center().x, r.position.y + 21.0), 12, COL_INK, 1, _title_font)
		_add_hit(r, String(sb["act"]))
		sx -= bw + 8.0
	if bool(game.dancing) and game.audio != null:
		var sbtn := Rect2(sr.end.x - 166.0, sy + 38.0, 166.0, 28.0)
		_draw_pill(sbtn, Color("ffeaf4"), COL_PINK, 2, 14)
		_txt("♪ %s ↻" % String(game.audio.current_song_name()), Vector2(sbtn.get_center().x, sbtn.position.y + 19.0), 11, COL_PINK_DEEP, 1, _title_font)
		_add_hit(sbtn, "rhythm_song")

	if float(game.showtime_t) > 0.0 and game.showtime_rating is Dictionary and not (game.showtime_rating as Dictionary).is_empty():
		var sr_r := game.showtime_rating as Dictionary
		var card_y := (pr.position.y - 98.0) if is_portrait() else (sr.end.y - 96.0)
		var sc_r := Rect2(stage_cx - 140.0, card_y, 280.0, 62.0)
		_draw_pill(sc_r, Color("fff7fa"), COL_GOLD, 3, 20)
		_txt("👑 走秀评价：%s  (%d分)" % [String(sr_r.get("grade", "SSS")), int(sr_r.get("score", 98))], Vector2(sc_r.get_center().x, sc_r.position.y + 25.0), 15, COL_PINK_DEEP, 1, _title_font)
		_txt("✨ " + String(sr_r.get("title", "梦幻小公主")), Vector2(sc_r.get_center().x, sc_r.position.y + 48.0), 12, COL_LILAC, 1, _title_font)

	if _tip_idle_t > 0.0 and not is_portrait():
		var tip_a := clampf(_tip_idle_t * 1.4, 0.0, 1.0)
		var tip := "点小可爱会比心 · 单指滑转圈 · 双指缩放 · 试着点 🎁 拆盲盒!" if is_mobile_ui() else "点小可爱会比心哦 · 拖动转圈 · 滚轮放大缩小 · 试试点 🎁 拆盲盒！"
		var tw := _ui_font.get_string_size(tip, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x + 32.0
		var tip_y := (pr.position.y - 34.0) if is_portrait() else (sr.end.y - 24.0)
		var hr := Rect2(stage_cx - tw * 0.5, tip_y, tw, 26.0)
		_draw_pill(hr, Color(COL_CREAM, 0.88 * tip_a), Color("e6c8f5", tip_a), 1, 13)
		_txt(tip, Vector2(hr.get_center().x, hr.position.y + 18.0), 12, Color(COL_INK, tip_a), 1)


func _draw_playground_hud() -> void:
	var sc := virtual_scale()
	var vsz := _vsize()
	var sr := _vsafe_insets()
	if game.rhythm != null and bool(game.rhythm.active):
		game.rhythm.draw_hud(self, sr, vsz, _box, _ui_font, _title_font, is_portrait())
		return
	var mob := is_mobile_ui()
	var star_count: int = int(game.world.collected_star_count()) if game.world != null else 0
	var total_stars: int = int(game.world.stars.size()) if game.world != null else 24
	var o_cfg: Dictionary = game.catalog.outfits[clampi(int(game.selection.get("outfit_idx", 0)), 0, game.catalog.outfits.size() - 1)]
	var a_cfg: Dictionary = game.catalog.hair_accessories[clampi(int(game.selection.get("hair_acc_idx", 0)), 0, game.catalog.hair_accessories.size() - 1)]

	var badge_w := 196.0 if is_portrait() else 316.0
	var badge := Rect2(sr.position.x, sr.position.y, badge_w, 54.0 if is_portrait() else 60.0)
	_draw_pill(badge, Color(COL_CREAM, 0.93), COL_GOLD, 2, 18)
	_txt("星星糖  ★ %d / %d" % [star_count, total_stars], badge.position + Vector2(12.0, 24.0), 15 if is_portrait() else 18, COL_PINK_DEEP, 0, _title_font)
	var acc_lbl := "" if int(game.selection.get("hair_acc_idx", 0)) == 0 else (" · " + String(a_cfg.get("name", "")))
	_txt("%s%s" % [String(o_cfg.get("name", "")), acc_lbl], badge.position + Vector2(12.0, 43.0), 10 if is_portrait() else 12, COL_SUB, 0)

	# 3 Cute Sticker Quests + Toy Counters directly below top badge
	if game.toys != null:
		var qs: Array = game.toys.sticker_quests()
		var qdone := int(game.toys.completed_quest_count())
		var qr := Rect2(sr.position.x, badge.end.y + 8.0, 250.0 if is_portrait() else 312.0, 52.0)
		_draw_pill(qr, Color(COL_CREAM, 0.90), COL_PINK if qdone < 3 else COL_GOLD, 2, 16)
		_txt("🌟 星梦小任务 %d/3  ·  🫧%d  🎁%d" % [qdone, int(game.toys.bubbles_popped), int(game.toys.gifts_opened)], qr.position + Vector2(12.0, 20.0), 11 if is_portrait() else 12, COL_INK, 0, _title_font)
		var qx := qr.position.x + 14.0
		var qstep := (qr.size.x - 24.0) / 3.0
		for qi in mini(3, qs.size()):
			var q: Dictionary = qs[qi]
			var ok := bool(q["done"])
			var dot_p := Vector2(qx + float(qi) * qstep + 7.0, qr.position.y + 37.0)
			draw_circle(dot_p, 6.5, COL_GOLD if ok else Color("eed8e8"))
			if ok:
				_txt("✓", dot_p + Vector2(0.0, 3.5), 10, Color.WHITE, 1, _title_font)
			_txt(String(q["label"]), dot_p + Vector2(11.0, 4.0), 10 if is_portrait() else 11, COL_PINK_DEEP if ok else COL_SUB, 0)
		if float(game.toys.rainbow_trail_t) > 0.1:
			var rbr := Rect2(sr.position.x if is_portrait() else (qr.end.x + 10.0), (qr.end.y + 8.0) if is_portrait() else (qr.position.y + 8.0), 148.0, 30.0)
			_draw_pill(rbr, Color("fff3fa"), COL_LILAC, 2, 15)
			_txt("🌈 彩虹加速 %.0fs" % float(game.toys.rainbow_trail_t), Vector2(rbr.get_center().x, rbr.position.y + 20.0), 12, COL_PINK_DEEP, 1, _title_font)

	# Star Compass pointing cleanly toward nearest uncollected star!
	if game.world != null and star_count < total_stars:
		var best_dir := _nearest_star_screen_dir()
		if best_dir.length_squared() > 0.01:
			var cx_comp := sr.position.x if is_portrait() else (badge.end.x + 10.0)
			var cy_comp := (badge.end.y + 66.0) if is_portrait() else sr.position.y
			var comp := Rect2(cx_comp, cy_comp, 114.0, 34.0)
			_draw_pill(comp, Color(COL_CREAM, 0.92), COL_PINK, 2, 17)
			var cc := Vector2(comp.position.x + 19.0, comp.get_center().y)
			var perp := Vector2(-best_dir.y, best_dir.x)
			var tip_pt := cc + best_dir * 8.5
			var tail_pt := cc - best_dir * 5.5
			draw_line(tail_pt, tip_pt - best_dir * 2.5, COL_PINK_DEEP, 2.6, true)
			var arrow := PackedVector2Array([tip_pt, tip_pt - best_dir * 6.5 + perp * 4.2, tip_pt - best_dir * 6.5 - perp * 4.2])
			draw_colored_polygon(arrow, COL_GOLD)
			draw_polyline(arrow + PackedVector2Array([arrow[0]]), COL_PINK_DEEP, 1.3, true)
			_txt("星星方向", Vector2(comp.position.x + 36.0, comp.position.y + 22.0), 12, COL_INK, 0, _title_font)
	elif star_count >= total_stars and total_stars > 0:
		var done_r := Rect2(sr.position.x if is_portrait() else (badge.end.x + 10.0), (badge.end.y + 66.0) if is_portrait() else sr.position.y, 178.0, 40.0)
		_draw_pill(done_r, Color("fff2a8"), COL_GOLD, 2, 20)
		_txt("🎉 集齐啦! 点我再玩", done_r.position + Vector2(12.0, 26.0), 13, COL_PINK_DEEP, 0, _title_font)
		_add_hit(done_r, "replay_stars")

	# Left Floating Virtual Candy Joystick (Thumb Drag anywhere in lower-left zone!)
	var j_rad := _vjoystick_radius()
	var jc: Vector2 = (Vector2(game.joy_anchor) / sc) if (game != null and bool(game._joy_active) and Vector2(game.joy_anchor).x >= 0.0) else _vjoystick_center()
	draw_circle(jc + Vector2(0.0, 3.0), j_rad, Color(0.24, 0.08, 0.24, 0.14))
	draw_circle(jc, j_rad, Color(COL_CREAM, 0.90))
	draw_arc(jc, j_rad, 0.0, TAU, 32, Color("ff93c4"), 2.5, true)
	var jv: Vector2 = game.joy_vec
	var knob_p := jc + jv * (j_rad * 0.62)
	draw_circle(knob_p, j_rad * 0.38, COL_PINK if jv.length_squared() > 0.04 else Color("ff9dc6"))
	draw_arc(knob_p, j_rad * 0.38, 0.0, TAU, 24, Color.WHITE, 2.5, true)
	var j_lbl_r := Rect2(jc.x - 32.0, jc.y + j_rad + 2.0, 64.0, 22.0)
	_draw_pill(j_lbl_r, Color(COL_CREAM, 0.92), Color("ff93c4"), 1, 11)
	_txt("拖动跑", Vector2(jc.x, j_lbl_r.position.y + 15.0), 11, COL_INK, 1, _title_font)

	# Bottom-center kid-friendly guide pill (hidden on compact mobile portrait to give thumbs full space)
	if not is_portrait():
		var guide := "拖左摇杆跑 · 踩彩虹琴键唱歌 · 戳泡泡 · 拆礼盒 · 跳花朵飞彩虹圈" if mob else "点草地或拖圆盘跑  ·  踩发光琴键唱歌  ·  戳彩虹泡泡  ·  拆礼物盒  ·  跳花朵飞彩虹圈"
		var gw := minf(sr.size.x - 360.0, _ui_font.get_string_size(guide, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x + 28.0)
		var gr := Rect2(maxf(sr.position.x + 150.0, vsz.x * 0.5 - gw * 0.5), sr.end.y - 26.0, gw, 26.0)
		_draw_pill(gr, Color(COL_CREAM, 0.88), Color("ffb3d1"), 1, 13)
		_txt(guide, Vector2(gr.get_center().x, gr.position.y + 18.0), 12, COL_INK, 1)

	# Bottom-right chunky interactive thumb buttons (ergonomic arc on mobile + dedicated Music Dance button!)
	var btn_sc := ui_scale() if mob else 1.0
	var dnc_on := bool(game.dancing)
	var act_btns := [
		{"act": "play_jump", "lbl": "跳起来", "col": Color("d9266f"), "txt": Color.WHITE, "r": (44.0 if mob else 42.0) * btn_sc},
		{"act": "play_twirl", "lbl": "转圈圈", "col": Color("ffd247"), "txt": Color("3b1234"), "r": (34.0 if mob else 34.0) * btn_sc},
		{"act": "play_wave", "lbl": "招招手", "col": Color("158268"), "txt": Color.WHITE, "r": (32.0 if mob else 32.0) * btn_sc},
		{"act": "magic_burst", "lbl": "变魔法", "col": Color("6e3aff"), "txt": Color.WHITE, "r": (30.0 if mob else 30.0) * btn_sc},
		{"act": "play_dance", "lbl": "停舞" if dnc_on else "音游秀", "col": Color("d9266f") if dnc_on else Color("7a2cff"), "txt": Color.WHITE, "r": (38.0 if mob else 37.0) * btn_sc},
	]
	var bx := sr.end.x - (48.0 if mob else 46.0)
	var by := sr.end.y - (54.0 if mob else 54.0)
	var port_offs: Array[Vector2] = [Vector2(0.0, -8.0), Vector2(-84.0 * btn_sc, 6.0), Vector2(-64.0 * btn_sc, -86.0 * btn_sc), Vector2(-156.0 * btn_sc, -24.0 * btn_sc), Vector2(-46.0 * btn_sc, -162.0 * btn_sc)]
	var land_offs: Array[Vector2] = [Vector2(0.0, -10.0), Vector2(-86.0 * btn_sc, 0.0), Vector2(-170.0 * btn_sc, 0.0), Vector2(-252.0 * btn_sc, 0.0), Vector2(-338.0 * btn_sc, 0.0)]
	var arc_offs: Array[Vector2] = port_offs if is_portrait() else land_offs
	for i in act_btns.size():
		var ab: Dictionary = act_btns[i]
		var rad := float(ab["r"])
		var center: Vector2 = Vector2(bx, by) + arc_offs[i]
		var rc := Rect2(center - Vector2.ONE * rad, Vector2.ONE * rad * 2.0)
		var hov := _is_hov(rc)
		var col: Color = ab["col"]
		draw_circle(center + Vector2(0.0, 3.0), rad, Color(0.22, 0.08, 0.24, 0.22))
		if String(ab["act"]) == "play_dance":
			var pulse_r := rad + 5.0 + sin(float(game._clock) * (8.0 if dnc_on else 3.8)) * 3.0
			draw_arc(center, pulse_r, 0.0, TAU, 28, Color("ffe26a") if dnc_on else Color("ffb8f0"), 3.0, true)
		draw_circle(center, rad, Color(col, 0.98 if hov else 0.92))
		draw_arc(center, rad, 0.0, TAU, 28, Color("ffe26a") if (String(ab["act"]) == "play_dance" and dnc_on) else Color.WHITE, 3.0, true)
		if String(ab["act"]) == "play_dance":
			DressUpIcons.draw_icon(self, "music_note", center + Vector2(0.0, -rad * 0.30), rad * 0.28, Color.WHITE, COL_GOLD, COL_INK)
		var lbl_col: Color = ab["txt"]
		var fs := 14 if i == 0 else (11 if String(ab["act"]) == "play_dance" else 12)
		var txt_y_off := (10.0 if String(ab["act"]) == "play_dance" else 5.0)
		if lbl_col == Color.WHITE:
			_txt(String(ab["lbl"]), center + Vector2(0.0, txt_y_off + 1.0), fs, Color(0.18, 0.05, 0.16, 0.45), 1, _title_font)
		_txt(String(ab["lbl"]), center + Vector2(0.0, txt_y_off), fs, lbl_col, 1, _title_font)
		_add_hit(rc, String(ab["act"]))


func _nearest_star_screen_dir() -> Vector2:
	if game.world == null or game.avatar == null:
		return Vector2.ZERO
	var hero_p: Vector3 = game.avatar.position
	var best_d := 1e9
	var best_v := Vector3.ZERO
	for s in game.world.stars:
		if bool(s["collected"]):
			continue
		var d := hero_p.distance_to(Vector3(s["pos"]))
		if d < best_d:
			best_d = d
			best_v = Vector3(s["pos"]) - hero_p
	if best_d > 1e8:
		return Vector2.ZERO
	var fwd := Vector2(-sin(float(game.cam_yaw)), -cos(float(game.cam_yaw)))
	var right := Vector2(cos(float(game.cam_yaw)), -sin(float(game.cam_yaw)))
	var d_xz := Vector2(best_v.x, best_v.z).normalized()
	return Vector2(d_xz.dot(right), -d_xz.dot(fwd)).normalized()


func _draw_speech_bubble() -> void:
	if float(game.bubble_timer) <= 0.0 or String(game.bubble_text).is_empty() or game.camera == null or game.avatar == null:
		return
	var is_w := bool(game.in_wardrobe)
	var focus_head := is_w and (int(game.wardrobe_closeup_mode) == 1 or (int(game.wardrobe_closeup_mode) == -1 and active_tab in [2, 4]))
	var head_wp: Vector3 = game.avatar.position + Vector3(0.0, 1.92 if focus_head else 1.88, 0.0)
	var cam_right: Vector3 = game.camera.global_transform.basis.x
	var wp: Vector3 = head_wp + cam_right * (-0.30 if focus_head else 0.30)
	var head_sp: Vector2 = game.camera.unproject_position(head_wp) / virtual_scale()
	var sp: Vector2 = game.camera.unproject_position(wp) / virtual_scale()
	var sr := _vsafe_insets()
	var msg := String(game.bubble_text)
	var bw := _ui_font.get_string_size(msg, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x + 28.0
	var min_x := (sr.position.x + 14.0) if is_portrait() else ((_vwardrobe_panel_rect().end.x + 18.0) if is_w else (sr.position.x + 20.0))
	var max_x := maxf(min_x, sr.end.x - bw - 14.0)
	var raw_x := (sp.x - bw - 26.0) if focus_head else (sp.x + 16.0)
	var bx := clampf(raw_x, min_x, max_x)
	var max_y := (_vwardrobe_panel_rect().position.y - 42.0) if (is_w and is_portrait()) else (sr.end.y - 110.0)
	var by := clampf(minf(sp.y, head_sp.y) - 36.0, sr.position.y + 84.0, maxf(sr.position.y + 84.0, max_y))
	var br := Rect2(bx, by, bw, 34.0)
	_draw_pill(br, Color(COL_CREAM, 0.96), COL_PINK, 2, 17)
	_txt(msg, Vector2(br.get_center().x, br.position.y + 22.0), 14, COL_PINK_DEEP, 1, _title_font)


func _draw_polaroid_preview() -> void:
	if float(game.polaroid_timer) <= 0.0 or game.polaroid_tex == null:
		return
	var tex: Texture2D = game.polaroid_tex
	var sr := _vsafe_insets()
	var tsz := tex.get_size()
	var aspect := tsz.x / maxf(1.0, tsz.y)
	var photo_w := 112.0 if aspect < 0.9 else 164.0
	var photo_h := clampf(photo_w / maxf(0.45, aspect), 88.0, 184.0)
	photo_w = clampf(photo_h * aspect, 84.0, 168.0)
	var card_w := photo_w + 20.0
	var card_h := photo_h + 52.0
	var card := Rect2(sr.end.x - card_w - 14.0, sr.position.y + 74.0, card_w, card_h)
	_draw_pill(card, Color("fffafc"), COL_GOLD, 3, 14)
	draw_texture_rect(tex, Rect2(card.position + Vector2(10.0, 10.0), Vector2(photo_w, photo_h)), false)
	var rate: Dictionary = game.catalog.rate_look(game.selection)
	_txt("✨ %s 认证" % String(rate.get("grade", "SSS")), Vector2(card.position.x + 12.0, card.end.y - 24.0), 11, COL_GOLD, 0, _title_font)
	_txt("📸 星梦纪念照!", Vector2(card.get_center().x, card.end.y - 8.0), 12, COL_PINK_DEEP, 1, _title_font)


func _draw_rhythm_summary_modal() -> void:
	if game.rhythm == null or not bool(game.rhythm.active) or not bool(game.rhythm.show_summary_modal):
		return
	var vsz := _vsize()
	var sum: Dictionary = game.rhythm.last_summary
	if sum.is_empty():
		return
	draw_rect(Rect2(Vector2.ZERO, vsz), Color(0.18, 0.06, 0.20, 0.42))
	var mw := minf(vsz.x - 28.0, 340.0)
	var mh := 246.0
	var mr := Rect2(vsz.x * 0.5 - mw * 0.5, vsz.y * 0.5 - mh * 0.5, mw, mh)
	_draw_pill(mr, COL_CREAM, COL_GOLD, 3, 24)
	_txt("🏆 演唱会圆满落幕！", Vector2(mr.get_center().x, mr.position.y + 34.0), 19, COL_PINK_DEEP, 1, _title_font)
	_txt("《%s》 · 评级 %s" % [String(sum.get("song", "")), String(sum.get("rank", "S"))], Vector2(mr.get_center().x, mr.position.y + 62.0), 13, COL_LILAC, 1, _title_font)
	var st_n := int(sum.get("stars", 0))
	_txt("%s %s %s" % ["★" if st_n >= 1 else "☆", "★" if st_n >= 2 else "☆", "★" if st_n >= 3 else "☆"], Vector2(mr.get_center().x, mr.position.y + 98.0), 26, COL_GOLD, 1, _title_font)
	_txt("总分 %d · 连击 %d · 准度 %d%%" % [int(sum.get("score", 0)), int(sum.get("combo", 0)), int(sum.get("acc", 100))], Vector2(mr.get_center().x, mr.position.y + 130.0), 14, COL_INK, 1, _title_font)
	_txt("PERFECT %d  /  GREAT %d  /  GOOD %d" % [int(sum.get("perfect", 0)), int(sum.get("great", 0)), int(sum.get("good", 0))], Vector2(mr.get_center().x, mr.position.y + 156.0), 11, COL_SUB, 1, _ui_font)
	var bw := (mw - 36.0) * 0.5
	var b1 := Rect2(mr.position.x + 14.0, mr.end.y - 54.0, bw, 40.0)
	var b2 := Rect2(b1.end.x + 8.0, b1.position.y, bw, 40.0)
	_draw_pill(b1, COL_PINK, COL_GOLD, 2, 20)
	_txt("🎵 再跳一首", Vector2(b1.get_center().x, b1.position.y + 26.0), 14, Color.WHITE, 1, _title_font)
	_add_hit(b1, "rhythm_replay")
	_draw_pill(b2, Color.WHITE, COL_LILAC, 2, 20)
	_txt("✨ 逛游乐园", Vector2(b2.get_center().x, b2.position.y + 26.0), 14, COL_INK, 1, _title_font)
	_add_hit(b2, "rhythm_summary_play")


func _draw_polaroid_modal() -> void:
	if not bool(game.polaroid_modal) or game.polaroid_tex == null:
		return
	var vsz := _vsize()
	draw_rect(Rect2(Vector2.ZERO, vsz), Color(0.20, 0.08, 0.22, 0.48))
	var fcols := [Color("ff85b8"), Color("ffd45a"), Color("8de4ff")]
	var fbgs := [Color("fff6fa"), Color("fffcf0"), Color("f4fbff")]
	var fnames := ["草莓框", "星金框", "云朵框"]
	var fi := clampi(int(game.polaroid_frame_idx), 0, 2)
	var tex: Texture2D = game.polaroid_tex
	var tsz := tex.get_size()
	var asp := tsz.x / maxf(1.0, tsz.y)
	var pw := minf(vsz.x - 56.0, 210.0 if is_portrait() else 300.0)
	var ph := clampf(pw / maxf(0.45, asp), 140.0, vsz.y * 0.42)
	pw = clampf(ph * asp, 140.0, vsz.x - 56.0)
	var mw := maxf(pw + 34.0, 276.0)
	var mh := ph + 168.0
	var mr := Rect2(vsz.x * 0.5 - mw * 0.5, vsz.y * 0.5 - mh * 0.5, mw, mh)
	_draw_pill(mr, fbgs[fi], fcols[fi], 4, 22)
	var pic_r := Rect2(mr.get_center().x - pw * 0.5, mr.position.y + 16.0, pw, ph)
	draw_texture_rect(tex, pic_r, false)
	draw_rect(pic_r, fcols[fi], false, 2.0)
	var rate: Dictionary = game.catalog.rate_look(game.selection)
	_txt("📸 星梦拍立得 · 【%s】认证" % String(rate.get("grade", "SSS")), Vector2(mr.get_center().x, pic_r.end.y + 24.0), 14, COL_PINK_DEEP, 1, _title_font)

	var fy := pic_r.end.y + 34.0
	var fw := (mw - 40.0) / 3.0
	for i in 3:
		var fr := Rect2(mr.position.x + 14.0 + float(i) * (fw + 6.0), fy, fw, 28.0)
		_draw_pill(fr, fcols[i] if fi == i else Color.WHITE, fcols[i], 2, 14)
		_txt(fnames[i], Vector2(fr.get_center().x, fr.position.y + 19.0), 11, Color.WHITE if fi == i else COL_INK, 1, _title_font)
		_add_hit(fr, "photo_frame", i)

	# 4-slot Mini Album Strip
	var ay := fy + 36.0
	var alb: Array = game.polaroid_album
	for i in mini(4, alb.size()):
		var ar := Rect2(mr.position.x + 16.0 + float(i) * 44.0, ay, 38.0, 34.0)
		_draw_pill(ar, Color.WHITE, fcols[int(alb[i]["frame"]) % 3], 2, 6)
		if alb[i].get("tex") != null:
			draw_texture_rect(alb[i]["tex"] as Texture2D, ar.grow(-3.0), false)
		_add_hit(ar, "photo_slot", i)

	var btn_w := (mw - 38.0) * 0.5
	var b_retake := Rect2(mr.position.x + 14.0, mr.end.y - 46.0, btn_w, 34.0)
	var b_close := Rect2(b_retake.end.x + 10.0, b_retake.position.y, btn_w, 34.0)
	_draw_pill(b_retake, Color.WHITE, COL_LILAC, 2, 17)
	_txt("🔄 再拍一张", Vector2(b_retake.get_center().x, b_retake.position.y + 22.0), 13, COL_INK, 1, _title_font)
	_add_hit(b_retake, "photo_retake")
	_draw_pill(b_close, COL_PINK, COL_GOLD, 2, 17)
	_txt("✓ 收入相册", Vector2(b_close.get_center().x, b_close.position.y + 22.0), 13, Color.WHITE, 1, _title_font)
	_add_hit(b_close, "photo_close")
