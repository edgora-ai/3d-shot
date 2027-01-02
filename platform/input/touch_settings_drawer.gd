class_name PlatformTouchSettingsDrawer
extends RefCounted
## Layer 2 Platform Landscape 2-Column Touch, Layout & Performance Settings Drawer.
## Single source of truth for [mobile] preference keys, persistence, and UI rendering.

const _LayoutEditor = preload("res://platform/input/touch_layout_editor.gd")

const MOBILE_PREF_KEYS := [
	"sens_mul", "fire_mode", "aim_assist", "sound_radar", "gyro_mode",
	"quick_scope", "haptics", "btn_scale_idx", "btn_alpha_idx",
	"layout_preset", "custom_layout", "fps_cap_idx", "render_scale_idx",
]

const SCALE_PRESETS := [0.88, 1.00, 1.14]
const SCALE_LABELS := ["小 88%", "标准 100%", "大 114%"]
const ALPHA_PRESETS := [0.58, 0.82, 1.00]
const ALPHA_LABELS := ["淡雅 58%", "标准 82%", "高亮 100%"]
const FPS_LABELS := ["30 FPS 省电", "60 FPS 流畅", "90 FPS 高刷", "120 FPS 旗舰"]
const RES_LABELS := ["自动适配", "65% 省电", "75% 均衡", "85% 高清", "100% 原生"]
const FIRE_MODE_LABELS := ["标准双键", "开镜自动射", "智能锁敌射"]

var open := false
var anim := 0.0
var btn_scale_idx := 1
var btn_alpha_idx := 1
var fps_cap_idx := 1
var res_scale_idx := 0
var rects: Array[Dictionary] = []

var _prefs_loaded := false


func button_scale() -> float:
	return float(SCALE_PRESETS[clampi(btn_scale_idx, 0, 2)])


func button_alpha() -> float:
	return float(ALPHA_PRESETS[clampi(btn_alpha_idx, 0, 2)])


func tick_anim(dt: float) -> bool:
	var target := 1.0 if open else 0.0
	var prev := anim
	anim = lerpf(anim, target, 1.0 - exp(-dt * 20.0))
	if absf(anim - target) < 0.008:
		anim = target
	return absf(anim - prev) > 0.001


func load_prefs(game: Node, assist: RefCounted, editor: _LayoutEditor, haptics_setter: Callable) -> void:
	if _prefs_loaded or not is_instance_valid(game) or game.preferences == null:
		return
	_prefs_loaded = true
	var p: ConfigFile = game.preferences
	assist.look_sens_mul = clampf(float(p.get_value("mobile", "sens_mul", 1.0)), 0.6, 1.8)
	assist.fire_mode = clampi(int(p.get_value("mobile", "fire_mode", 0)), 0, 2)
	assist.aim_assist_enabled = bool(p.get_value("mobile", "aim_assist", true))
	assist.sound_radar_enabled = bool(p.get_value("mobile", "sound_radar", true))
	assist.gyro_mode = clampi(int(p.get_value("mobile", "gyro_mode", 0)), 0, 2)
	assist.gyro_sens_mul = clampf(float(p.get_value("mobile", "gyro_sens_mul", 1.0)), 0.4, 2.2)
	assist.quick_scope_fire = bool(p.get_value("mobile", "quick_scope", true))
	if haptics_setter.is_valid():
		haptics_setter.call(bool(p.get_value("mobile", "haptics", true)))
	btn_scale_idx = clampi(int(p.get_value("mobile", "btn_scale_idx", 1)), 0, 2)
	btn_alpha_idx = clampi(int(p.get_value("mobile", "btn_alpha_idx", 1)), 0, 2)
	editor.layout_preset = clampi(int(p.get_value("mobile", "layout_preset", 0)), 0, 2)
	fps_cap_idx = clampi(int(p.get_value("mobile", "fps_cap_idx", 1)), 0, 3)
	res_scale_idx = clampi(int(p.get_value("mobile", "render_scale_idx", 0)), 0, 4)
	editor.deserialize_offsets(String(p.get_value("mobile", "custom_layout", "")))
	if game.has_method("apply_mobile_perf_prefs"):
		game.apply_mobile_perf_prefs(fps_cap_idx, res_scale_idx - 1)


func save_prefs(game: Node, assist: RefCounted, editor: _LayoutEditor, haptics_on: bool) -> void:
	if not is_instance_valid(game) or game.preferences == null:
		return
	var p: ConfigFile = game.preferences
	p.set_value("mobile", "sens_mul", assist.look_sens_mul)
	p.set_value("mobile", "fire_mode", assist.fire_mode)
	p.set_value("mobile", "aim_assist", assist.aim_assist_enabled)
	p.set_value("mobile", "sound_radar", assist.sound_radar_enabled)
	p.set_value("mobile", "gyro_mode", assist.gyro_mode)
	p.set_value("mobile", "gyro_sens_mul", assist.gyro_sens_mul)
	p.set_value("mobile", "quick_scope", assist.quick_scope_fire)
	p.set_value("mobile", "haptics", haptics_on)
	p.set_value("mobile", "btn_scale_idx", btn_scale_idx)
	p.set_value("mobile", "btn_alpha_idx", btn_alpha_idx)
	p.set_value("mobile", "layout_preset", editor.layout_preset)
	p.set_value("mobile", "fps_cap_idx", fps_cap_idx)
	p.set_value("mobile", "render_scale_idx", res_scale_idx)
	p.set_value("mobile", "custom_layout", editor.serialize_offsets())
	if game.has_method("apply_mobile_perf_prefs"):
		game.apply_mobile_perf_prefs(fps_cap_idx, res_scale_idx - 1)
	if not bool(game.headless_test) and game.has_method("preferences_path"):
		var pref_path := String(game.preferences_path())
		var base_dir := pref_path.get_base_dir()
		if not base_dir.is_empty():
			DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(base_dir))
		p.save(pref_path)


func panel_rect(vp: Vector2, s: float) -> Rect2:
	var pw := minf(768.0 * s, vp.x - 28.0)
	var ph := minf(456.0 * s, vp.y - 24.0)
	return Rect2((vp.x - pw) * 0.5, (vp.y - ph) * 0.5, pw, ph)


func _metrics(panel: Rect2, s: float) -> Dictionary:
	var col_w := (panel.size.x - 44.0 * s) * 0.5
	var row_h := minf(48.0 * s, (panel.size.y - 84.0 * s) / 7.0)
	var btn_h := minf(33.0 * s, row_h - 8.0 * s)
	var ctrl_w := minf(166.0 * s, col_w * 0.48)
	return {"col_w": col_w, "row_h": row_h, "btn_h": btn_h, "ctrl_w": ctrl_w, "c0_x": panel.position.x + 16.0 * s, "c1_x": panel.position.x + 28.0 * s + col_w, "y0": panel.position.y + 52.0 * s}


func rebuild_rects(vp: Vector2, s: float) -> void:
	rects.clear()
	if not open:
		return
	var panel := panel_rect(vp, s)
	var m := _metrics(panel, s)
	var col_w: float = m.col_w; var row_h: float = m.row_h; var btn_h: float = m.btn_h; var ctrl_w: float = m.ctrl_w
	var c0_x: float = m.c0_x; var c1_x: float = m.c1_x; var y0: float = m.y0
	rects.append({"rect": Rect2(panel.end.x - 92.0 * s, panel.position.y + 8.0 * s, 78.0 * s, 36.0 * s), "action": "close"})
	var sd_x := c0_x + col_w - ctrl_w
	rects.append({"rect": Rect2(sd_x, y0 + 2.0 * s, 44.0 * s, row_h - 4.0 * s), "action": "sens_down"})
	rects.append({"rect": Rect2(sd_x + ctrl_w - 44.0 * s, y0 + 2.0 * s, 44.0 * s, row_h - 4.0 * s), "action": "sens_up"})
	var left_acts := ["fire_mode", "aim_assist", "sound_radar", "gyro", "quick_scope", "haptics"]
	for i in left_acts.size():
		rects.append({"rect": Rect2(c0_x, y0 + float(i + 1) * row_h + 2.0 * s, col_w, row_h - 4.0 * s), "action": left_acts[i]})
	var right_acts := ["layout_preset", "edit_layout", "btn_scale", "btn_alpha", "fps_cap", "res_scale"]
	for j in right_acts.size():
		rects.append({"rect": Rect2(c1_x, y0 + float(j) * row_h + 2.0 * s, col_w, row_h - 4.0 * s), "action": right_acts[j]})


func handle_tap(game: Node, assist: RefCounted, editor: _LayoutEditor, pos: Vector2, vp: Vector2, s: float, haptics_on: bool, toggle_haptics: Callable, on_haptic: Callable) -> bool:
	if not open:
		return false
	if rects.is_empty() and vp.x > 10.0:
		rebuild_rects(vp, s)
	for entry in rects:
		var rc: Rect2 = entry.rect
		if rc.grow(4.0).has_point(pos):
			var act := String(entry.action)
			if on_haptic.is_valid(): on_haptic.call("tap")
			var hap_now := haptics_on
			match act:
				"close": open = false
				"sens_down": assist.look_sens_mul = snappedf(clampf(assist.look_sens_mul - 0.15, 0.60, 1.80), 0.05)
				"sens_up": assist.look_sens_mul = snappedf(clampf(assist.look_sens_mul + 0.15, 0.60, 1.80), 0.05)
				"fire_mode":
					assist.fire_mode = (int(assist.fire_mode) + 1) % 3
					if on_haptic.is_valid(): on_haptic.call("hit")
				"aim_assist": assist.aim_assist_enabled = not assist.aim_assist_enabled
				"sound_radar": assist.sound_radar_enabled = not assist.sound_radar_enabled
				"gyro":
					if assist.gyro_mode == 2:
						assist.gyro_sens_mul = snappedf(clampf(assist.gyro_sens_mul + 0.30, 0.50, 2.00), 0.05) if assist.gyro_sens_mul < 1.95 else 0.70
					assist.gyro_mode = (assist.gyro_mode + 1) % 3
				"quick_scope": assist.quick_scope_fire = not assist.quick_scope_fire
				"haptics":
					hap_now = bool(toggle_haptics.call()) if toggle_haptics.is_valid() else (not haptics_on)
					if hap_now and on_haptic.is_valid(): on_haptic.call("hit")
				"layout_preset":
					editor.cycle_preset()
					if on_haptic.is_valid(): on_haptic.call("hit")
				"edit_layout":
					open = false
					editor.begin_edit()
					if on_haptic.is_valid(): on_haptic.call("hit")
					return true
				"btn_scale": btn_scale_idx = (btn_scale_idx + 1) % 3
				"btn_alpha": btn_alpha_idx = (btn_alpha_idx + 1) % 3
				"fps_cap":
					fps_cap_idx = (fps_cap_idx + 1) % 4
					if on_haptic.is_valid(): on_haptic.call("hit")
				"res_scale":
					res_scale_idx = (res_scale_idx + 1) % 5
					if on_haptic.is_valid(): on_haptic.call("hit")
			save_prefs(game, assist, editor, hap_now)
			return true
	# Only dismiss drawer when tapping the darkened backdrop OUTSIDE the panel (never on an accidental inside miss-tap!)
	if not panel_rect(vp, s).has_point(pos):
		open = false
	return true


func draw(canvas: CanvasItem, vp: Vector2, s: float, assist: RefCounted, editor: _LayoutEditor, haptics_on: bool, font: Font = null) -> void:
	if not open and anim <= 0.01:
		rects.clear()
		return
	rebuild_rects(vp, s)
	var a := clampf(anim, 0.0, 1.0)
	if a <= 0.01 and open: a = 1.0
	var slide_y := (1.0 - a) * 26.0 * s
	if font == null: font = ThemeDB.fallback_font
	canvas.draw_rect(Rect2(Vector2.ZERO, vp), Color(0.02, 0.05, 0.09, 0.60 * a))
	var panel := panel_rect(vp, s)
	panel.position.y += slide_y
	canvas.draw_rect(panel, Color(0.035, 0.088, 0.142, 0.96 * a))
	canvas.draw_rect(Rect2(panel.position, Vector2(panel.size.x, 3.0 * s)), Color("5ef6ff", a))
	canvas.draw_rect(panel, Color("5ef6ff", 0.65 * a), false, 1.5 * s)

	var hfs := roundi(17.5 * s)
	canvas.draw_string(font, panel.position + Vector2(18.0 * s, 30.0 * s), "移动端手感 · 键位布局 · 画质性能设置", HORIZONTAL_ALIGNMENT_LEFT, -1, hfs, Color("ffdc86", a))
	var close_r := Rect2(panel.end.x - 92.0 * s, panel.position.y + 8.0 * s, 78.0 * s, 36.0 * s)
	canvas.draw_rect(close_r, Color(0.08, 0.20, 0.28, 0.94 * a))
	canvas.draw_rect(close_r, Color("5ef6ff", 0.80 * a), false, 1.2 * s)
	var cfs := roundi(13.0 * s)
	canvas.draw_string(font, Vector2(close_r.get_center().x - font.get_string_size("完成", HORIZONTAL_ALIGNMENT_LEFT, -1, cfs).x * 0.5, close_r.get_center().y + cfs * 0.36), "完成", HORIZONTAL_ALIGNMENT_LEFT, -1, cfs, Color(1.0, 1.0, 1.0, a))

	var m := _metrics(panel, s)
	var col_w: float = m.col_w; var row_h: float = m.row_h; var btn_h: float = m.btn_h; var ctrl_w: float = m.ctrl_w
	var c0_x: float = m.c0_x; var c1_x: float = m.c1_x; var y0: float = m.y0
	var div_x := (c0_x + col_w + c1_x) * 0.5
	canvas.draw_line(Vector2(div_x, y0), Vector2(div_x, panel.end.y - 34.0 * s), Color("5ef6ff", 0.22 * a), 1.0 * s)

	var lfs := roundi(13.5 * s); var vfs := roundi(12.5 * s)
	canvas.draw_string(font, Vector2(c0_x, y0 + row_h * 0.56), "触控视角倍率", HORIZONTAL_ALIGNMENT_LEFT, -1, lfs, Color(0.93, 0.96, 1.0, a))
	var sd_x := c0_x + col_w - ctrl_w
	var r_dn := Rect2(sd_x, y0 + 4.0 * s, 40.0 * s, btn_h)
	var r_up := Rect2(sd_x + ctrl_w - 40.0 * s, y0 + 4.0 * s, 40.0 * s, btn_h)
	for pair in [[r_dn, "-", "sens_down"], [r_up, "+", "sens_up"]]:
		var pr: Rect2 = pair[0]
		canvas.draw_rect(pr, Color(0.05, 0.14, 0.21, 0.94 * a))
		canvas.draw_rect(pr, Color("5ef6ff", 0.72 * a), false, 1.2 * s)
		canvas.draw_string(font, Vector2(pr.get_center().x - font.get_string_size(String(pair[1]), HORIZONTAL_ALIGNMENT_LEFT, -1, vfs).x * 0.5, pr.get_center().y + vfs * 0.36), String(pair[1]), HORIZONTAL_ALIGNMENT_LEFT, -1, vfs, Color(1.0, 1.0, 1.0, a))
	var sv_txt := "%.2fx" % float(assist.look_sens_mul)
	canvas.draw_string(font, Vector2((r_dn.end.x + r_up.position.x) * 0.5 - font.get_string_size(sv_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, vfs).x * 0.5, y0 + row_h * 0.56), sv_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, vfs, Color("ffdc86", a))

	var fm_idx := clampi(int(assist.fire_mode), 0, 2)
	var left_rows := [
		["开火操控模式", FIRE_MODE_LABELS[fm_idx], fm_idx != 0, "fire_mode", fm_idx == 2],
		["双层辅助瞄准", "已开启" if assist.aim_assist_enabled else "已关闭", assist.aim_assist_enabled, "aim_assist", false],
		["可视化声纹雷达", "已开启" if assist.sound_radar_enabled else "已关闭", assist.sound_radar_enabled, "sound_radar", false],
		["陀螺仪微调", ["关闭", "仅开镜 %.1fx" % assist.gyro_sens_mul, "全程 %.1fx" % assist.gyro_sens_mul][clampi(assist.gyro_mode, 0, 2)], assist.gyro_mode != 0, "gyro", false],
		["狙击松手开火", "开启 (AWP)" if assist.quick_scope_fire else "独立开镜", assist.quick_scope_fire, "quick_scope", false],
		["触觉震动反馈", "已开启" if haptics_on else "已关闭", haptics_on, "haptics", false],
	]
	var right_rows := [
		["指法布局预设", _LayoutEditor.LAYOUT_LABELS[clampi(editor.layout_preset, 0, 2)], editor.layout_preset != 0, "layout_preset", editor.layout_preset == 2],
		["自定义拖拽键位", "进入拖拽编辑 >", true, "edit_layout", true],
		["触控按键尺寸", SCALE_LABELS[clampi(btn_scale_idx, 0, 2)], btn_scale_idx != 1, "btn_scale", false],
		["触控按键透明度", ALPHA_LABELS[clampi(btn_alpha_idx, 0, 2)], btn_alpha_idx != 1, "btn_alpha", false],
		["目标帧率上限", FPS_LABELS[clampi(fps_cap_idx, 0, 3)], fps_cap_idx >= 2, "fps_cap", fps_cap_idx == 3],
		["3D 渲染精度", ("自动 (%d%%)" % roundi(float(canvas.get_viewport().scaling_3d_scale) * 100.0)) if (res_scale_idx == 0 and canvas.get_viewport() != null) else RES_LABELS[clampi(res_scale_idx, 0, 4)], res_scale_idx != 0, "res_scale", res_scale_idx == 4],
	]
	for side in [[c0_x, y0 + row_h, left_rows], [c1_x, y0, right_rows]]:
		var sx: float = side[0]; var sy: float = side[1]; var arr: Array = side[2]
		for r_item in arr:
			canvas.draw_string(font, Vector2(sx, sy + row_h * 0.56), String(r_item[0]), HORIZONTAL_ALIGNMENT_LEFT, -1, lfs, Color(0.93, 0.96, 1.0, a))
			var pill := Rect2(sx + col_w - ctrl_w, sy + 4.0 * s, ctrl_w, btn_h)
			var is_on: bool = bool(r_item[2]); var is_gold: bool = bool(r_item[4])
			var col := Color("ffdc86") if is_gold else (Color("5ef6ff") if is_on else Color("8ea4b8"))
			canvas.draw_rect(pill, Color(0.16, 0.14, 0.05, 0.92 * a) if is_gold else (Color(0.09, 0.25, 0.34, 0.92 * a) if is_on else Color(0.06, 0.13, 0.20, 0.88 * a)))
			canvas.draw_rect(pill, Color(col, 0.84 * a), false, 1.2 * s)
			var vtxt := String(r_item[1])
			canvas.draw_string(font, Vector2(pill.get_center().x - font.get_string_size(vtxt, HORIZONTAL_ALIGNMENT_LEFT, -1, vfs).x * 0.5, pill.get_center().y + vfs * 0.36), vtxt, HORIZONTAL_ALIGNMENT_LEFT, -1, vfs, Color(col.lightened(0.22), a) if (is_on or is_gold) else Color(0.82, 0.86, 0.91, a))
			sy += row_h

	var tip := "所有设置即时生效并自动保存 · 支持二/三/四指拖拽改键 · 桌面端零影响"
	var tip_fs := roundi(11.5 * s)
	canvas.draw_string(font, Vector2(panel.get_center().x - font.get_string_size(tip, HORIZONTAL_ALIGNMENT_LEFT, -1, tip_fs).x * 0.5, panel.end.y - 11.0 * s), tip, HORIZONTAL_ALIGNMENT_LEFT, -1, tip_fs, Color("84f4ff", 0.84 * a))
