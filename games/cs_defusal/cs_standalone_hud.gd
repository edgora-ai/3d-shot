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
	if host != null and host.get("cs_net") != null and host.cs_net.is_active():
		_draw_lan_badge()
	if host != null and int(host.mode) == int(host.Mode.PAUSE):
		_draw_pause_overlay()


func _draw_lan_badge() -> void:
	var net: Node = host.cs_net
	var pill := Rect2(16.0, 246.0, 172.0, 24.0)
	draw_rect(pill, Color(0.03, 0.09, 0.14, 0.88))
	var col := Color("5ef6b8") if net.is_connected_session() else Color("ffcf48")
	draw_rect(pill, Color(col, 0.65), false, 1.1)
	text(net.status_label(), pill.get_center() + Vector2(0.0, 4.0), 11, col, 1, ui, 0)


func _draw_pause_overlay() -> void:
	_pause_rects.clear()
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.02, 0.05, 0.09, 0.72))
	var ctr := size * 0.5
	var panel := Rect2(ctr.x - 190.0, ctr.y - 130.0, 380.0, 260.0)
	draw_rect(panel, Color(0.04, 0.09, 0.15, 0.95))
	draw_rect(panel, Color("5ef6ff"), false, 1.8)
	text("CS 5v5 · 战术暂停", Vector2(ctr.x, panel.position.y + 42.0), 22, Color("edf5ff"), 1, serif, 0)
	var items := [
		["resume", "继续对战  [Esc]", Color("5ef6b8")],
		["maps",   "切换地图 / 设置  [F6]", Color("ffcf48")],
		["quit",   "退出独立客户端  [Q]", Color("ff6e54")],
	]
	var mp := get_local_mouse_position()
	for i in items.size():
		var it: Array = items[i]
		var r := Rect2(panel.position.x + 34.0, panel.position.y + 72.0 + float(i) * 56.0, panel.size.x - 68.0, 44.0)
		var hov := r.has_point(mp)
		var acc: Color = it[2]
		draw_rect(r, Color(acc, 0.24) if hov else Color(0.06, 0.13, 0.20, 0.92))
		draw_rect(r, acc if hov else Color(acc, 0.55), false, 1.4)
		text(String(it[1]), r.get_center() + Vector2(0.0, 5.0), 14, Color("edf5ff") if hov else acc, 1, ui, 0)
		_pause_rects.append({"rect": r, "id": String(it[0])})


func handle_pause_click(pos: Vector2) -> String:
	for entry in _pause_rects:
		if (entry.rect as Rect2).has_point(pos):
			return String(entry.id)
	return ""
