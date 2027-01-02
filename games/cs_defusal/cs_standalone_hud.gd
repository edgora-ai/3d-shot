class_name CSStandaloneHUD
extends Control
## Lightweight standalone CS 5v5 HUD surface implementing CSHudLayer's CanvasItem contract
## with ZERO open-world HUD coupling.

var cs_mode: CSMatchState
var host: Node
var ui: Font
var serif: Font
var letters: Font
var _pause_rects: Array[Dictionary] = []


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_init_fonts()


func _init_fonts() -> void:
	var sf := SystemFont.new()
	sf.font_names = PackedStringArray(["PingFang SC", "Hiragino Sans GB", "Noto Sans CJK SC", "Microsoft YaHei", "Helvetica Neue", "sans-serif"])
	var rf := SystemFont.new()
	rf.font_names = PackedStringArray(["Songti SC", "STSong", "Noto Serif CJK SC", "PingFang SC", "Georgia", "serif"])
	var lf := SystemFont.new()
	lf.font_names = PackedStringArray(["Avenir Next", "Helvetica Neue", "SF Pro Display", "Arial", "sans-serif"])
	ui = sf
	serif = rf
	letters = lf


func text(content: String, pos: Vector2, px: int, color: Color, align := 0, font: Font = null, shadow := 1) -> void:
	var f: Font = font if font != null else ui
	if f == null:
		return
	var s := f.get_string_size(content, HORIZONTAL_ALIGNMENT_LEFT, -1, px)
	var x := pos.x
	if align == 1:
		x -= s.x * 0.5
	elif align == 2:
		x -= s.x
	var p := Vector2(x, pos.y)
	if shadow > 0:
		draw_string(f, p + Vector2(1.0, 1.5), content, HORIZONTAL_ALIGNMENT_LEFT, -1, px, Color(0.02, 0.05, 0.08, color.a * 0.80))
	draw_string(f, p, content, HORIZONTAL_ALIGNMENT_LEFT, -1, px, color)


func _draw() -> void:
	if cs_mode == null or not cs_mode.active:
		return
	CSHudLayer.draw_cs_hud(self, cs_mode)
	if host != null and float(host.red_edge) > 0.01:
		var ra := clampf(float(host.red_edge) * 0.48, 0.0, 0.52)
		var b := clampf(minf(size.x, size.y) * 0.028, 12.0, 26.0)
		draw_rect(Rect2(0.0, 0.0, size.x, b), Color(0.95, 0.16, 0.16, ra))
		draw_rect(Rect2(0.0, size.y - b, size.x, b), Color(0.95, 0.16, 0.16, ra))
		draw_rect(Rect2(0.0, b, b, size.y - b * 2.0), Color(0.95, 0.16, 0.16, ra * 0.85))
		draw_rect(Rect2(size.x - b, b, b, size.y - b * 2.0), Color(0.95, 0.16, 0.16, ra * 0.85))
	if host != null and int(host.mode) == int(host.Mode.PAUSE):
		_draw_pause_overlay()
	if host != null and float(host.notice_time) > 0.0 and not String(host.notice).is_empty():
		var na := clampf(float(host.notice_time) * 2.5, 0.0, 1.0)
		var msg := String(host.notice)
		var tw := ui.get_string_size(msg, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
		var ny := (size.y - 54.0) if int(host.mode) == int(host.Mode.PAUSE) else (size.y - 116.0)
		var nr := Rect2(size.x * 0.5 - (tw + 38.0) * 0.5, ny, tw + 38.0, 32.0)
		draw_rect(nr, Color(0.03, 0.09, 0.15, 0.96 * na))
		draw_rect(nr, Color(0.37, 0.96, 1.0, 0.88 * na), false, 1.5)
		text(msg, Vector2(size.x * 0.5, nr.position.y + 21.0), 14, Color(0.93, 0.97, 1.0, na), 1, ui, 0)


func _draw_pause_overlay() -> void:
	_pause_rects.clear()
	var s := clampf(minf(size.y / 810.0, size.x / 1440.0), 0.78, 1.12)
	var mob: bool = host != null and host.is_mobile_ui()
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.02, 0.05, 0.09, 0.76))
	var fin_name := SkywakeCosmetics.finish_name(int(host.hero.get("finish", 0))) if (host and "hero" in host) else "原铸经典"
	var cr_n := int(host.progress.credits) if (host and host.progress) else 0
	var items: Array = [
		["resume", "继续对战" if mob else "继续对战  [Esc]", Color("5ef6b8")],
		["maps",   "地图 · 阵营 · 局域网联机" if mob else "切换地图 / 局域网联机  [F6]", Color("ffcf48")],
		["finish", "军械涂装：%s（%d 币）" % [fin_name, cr_n], Color("b892ff")],
	]
	if mob:
		items.append(["touch_cfg", "触控 · 帧率 · 陀螺仪设置", Color("5ef6ff")])
	var is_muted: bool = host != null and host.sound != null and bool(host.sound.muted)
	items.append(["sound", "声音：静音（点此开启）" if is_muted else "声音：开启（点此静音）", Color("a8d8ff")])
	items.append(["restart", "重新开局（当前地图）", Color("ffaa42")])
	items.append(["quit", "退出游戏" if mob else "退出独立客户端  [Q]", Color("ff6e54")])

	var row_h := roundf(42.0 * s)
	var gap := roundf(9.0 * s)
	var pw := roundf(426.0 * s)
	var hdr_h := roundf(104.0 * s)
	var ph := hdr_h + float(items.size()) * (row_h + gap) + roundf(16.0 * s)
	var ctr := size * 0.5
	var panel := Rect2(ctr.x - pw * 0.5, ctr.y - ph * 0.5, pw, ph)
	draw_rect(panel, Color(0.04, 0.09, 0.15, 0.96))
	draw_rect(panel, Color("5ef6ff"), false, 1.8)
	text("风屿反恐 CS 5v5 · 战术暂停", Vector2(ctr.x, panel.position.y + roundf(34.0 * s)), roundi(21.0 * s), Color("edf5ff"), 1, serif, 0)
	var map_cn := String(cs_mode.map_data.get("name_cn", "炙热沙城 II"))
	var elo_n := int(host.progress.cs_elo) if (host and host.progress) else 1000
	var rk := CSMatchMeta.rank_for_elo(elo_n)
	var cur_sc := float(get_viewport().scaling_3d_scale) if get_viewport() else 1.0
	var rs_s := ("自动 %d%%" if (host and host.render_scale_idx < 0) else "%d%%") % roundi(cur_sc * 100.0)
	var sub_t := "%s · %s (%d) · %d FPS · %s" % [map_cn, String(rk.name), elo_n, Engine.get_frames_per_second(), rs_s]
	text(sub_t, Vector2(ctr.x, panel.position.y + roundf(58.0 * s)), roundi(12.0 * s), Color("7de8ff"), 1, ui, 0)
	var career_s := ""
	if host and host.progress:
		var ck := int(host.progress.cs_kills)
		var hs_p := roundi(float(host.progress.cs_hs_kills) * 100.0 / maxf(1.0, float(ck)))
		career_s = "生涯 %d 胜 · %d 击杀 · 爆头 %d%% · 币 %d" % [int(host.progress.cs_wins), ck, hs_p, cr_n]
		text(career_s, Vector2(ctr.x, panel.position.y + roundf(80.0 * s)), roundi(11.5 * s), Color("c8dff2"), 1, ui, 0)

	var mp := get_local_mouse_position()
	for i in items.size():
		var it: Array = items[i]
		var r := Rect2(panel.position.x + roundf(28.0 * s), panel.position.y + hdr_h + float(i) * (row_h + gap), panel.size.x - roundf(56.0 * s), row_h)
		var hov := (not mob) and r.has_point(mp)
		var acc: Color = it[2]
		draw_rect(r, Color(acc, 0.24) if hov else Color(0.06, 0.13, 0.20, 0.94))
		draw_rect(r, acc if hov else Color(acc, 0.62), false, 1.5)
		text(String(it[1]), r.get_center() + Vector2(0.0, roundf(5.0 * s)), roundi(14.0 * s), Color("edf5ff") if hov else acc, 1, ui, 0)
		_pause_rects.append({"rect": r, "id": String(it[0])})


func handle_pause_click(pos: Vector2) -> String:
	for entry in _pause_rects:
		if (entry.rect as Rect2).has_point(pos):
			return String(entry.id)
	return ""
