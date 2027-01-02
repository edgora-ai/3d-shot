class_name PlatformTouchLayoutEditor
extends RefCounted
## Layer 2 Platform Reusable Touch Layout Editor & 2/3/4-Finger Claw Preset Engine.
## Zero game-specific imports: operates purely on normalized button descriptors and viewport metrics.

const LAYOUT_LABELS := ["标准二指", "竞技三指", "职业四指"]
const LOCKED_LAYOUT_IDS := [
	"pause", "map", "score", "cs_map", "touch_cfg", "gyro", "back",
	"map_zin", "map_zout", "map_zrst", "qs_cancel", "cs_spec", "cs_takeover",
	"cs_ff", "cs_skip", "cs_inspect",
]

var layout_preset := 0
var custom_offsets := {} # id: String -> Vector2 normalized delta
var open := false
var toolbar_rects: Array[Dictionary] = []

var _drag_finger := -1
var _drag_id := ""
var _drag_start := Vector2.ZERO
var _drag_pos := Vector2.ZERO
var _base_off := Vector2.ZERO


func begin_edit() -> void:
	open = true
	_drag_finger = -1
	_drag_id = ""


func cycle_preset() -> void:
	layout_preset = (layout_preset + 1) % 3
	for k_clr in ["fire_l", "alt", "jump"]:
		custom_offsets.erase(k_clr)


func reset_defaults() -> void:
	custom_offsets.clear()
	layout_preset = 0


func serialize_offsets() -> String:
	var ser := {}
	for k in custom_offsets.keys():
		var o: Vector2 = custom_offsets[k]
		if o.length_squared() > 0.000004:
			ser[String(k)] = [snappedf(o.x, 0.001), snappedf(o.y, 0.001)]
	return "" if ser.is_empty() else JSON.stringify(ser)


func deserialize_offsets(raw: String) -> void:
	custom_offsets.clear()
	if raw.is_empty():
		return
	var parsed: Variant = JSON.parse_string(raw)
	if parsed is Dictionary:
		for k in (parsed as Dictionary).keys():
			var v: Variant = (parsed as Dictionary)[k]
			if v is Array and (v as Array).size() >= 2:
				custom_offsets[String(k)] = Vector2(clampf(float(v[0]), -0.45, 0.45), clampf(float(v[1]), -0.45, 0.45))


func joy_offset(vp: Vector2) -> Vector2:
	if not custom_offsets.has("joy"):
		return Vector2.ZERO
	var o: Vector2 = custom_offsets["joy"]
	return Vector2(o.x * vp.x, o.y * vp.y)


func apply_overrides(buttons: Array[Dictionary], vp: Vector2, s: float, bs: float, mx: float, my: float, in_cs: bool, in_veh: bool) -> void:
	## Applies 2/3/4-Finger Claw presets and user-dragged custom offsets safely within viewport bounds.
	var top_left_bot := 0.0
	for b0 in buttons:
		if String(b0.kind) == "pill":
			var r0: Rect2 = b0.rect
			if r0.position.x < vp.x * 0.45 and r0.position.y < vp.y * 0.45:
				top_left_bot = maxf(top_left_bot, r0.end.y)
	for b in buttons:
		var bid := String(b.id)
		if bid in LOCKED_LAYOUT_IDS:
			continue
		if not in_veh and layout_preset >= 1 and String(b.kind) == "circle":
			if bid == "fire_l":
				var r_fl := 42.0 * bs
				# Clear CS top-left radar / stacked pills AND OW/BR top-left pills at every button scale (including 114%)!
				var cs_min_y := maxf(maxf(my + 264.0 * s, 250.0 + r_fl), top_left_bot + r_fl + 8.0 * s)
				var ow_min_y := maxf(my + 192.0 * s, top_left_bot + r_fl + 10.0 * s)
				var c_fl := Vector2(mx + 96.0 * s, cs_min_y if in_cs else ow_min_y)
				b.center = c_fl; b.radius = r_fl; b.sub = "四指" if layout_preset == 2 else "三指"
				b.rect = Rect2(c_fl - Vector2.ONE * r_fl, Vector2.ONE * r_fl * 2.0)
			elif layout_preset == 2 and bid == "alt":
				var r_alt := 36.0 * bs
				var r_j_ref := 34.0 * bs
				var j_x := (vp.x - mx - 166.0 * s) if in_cs else minf(vp.x - mx - 166.0 * s, vp.x - 184.0 - r_j_ref)
				var c_alt := Vector2((vp.x - mx - 252.0 * s) if in_cs else (j_x - 84.0 * s), my + (182.0 if in_cs else 170.0) * s)
				b.center = c_alt; b.radius = r_alt
				b.rect = Rect2(c_alt - Vector2.ONE * r_alt, Vector2.ONE * r_alt * 2.0)
			elif layout_preset == 2 and bid == "jump":
				var r_j := 34.0 * bs
				var j_x := (vp.x - mx - 166.0 * s) if in_cs else minf(vp.x - mx - 166.0 * s, vp.x - 184.0 - r_j)
				var c_j := Vector2(j_x, my + (182.0 if in_cs else 170.0) * s)
				b.center = c_j; b.radius = r_j
				b.rect = Rect2(c_j - Vector2.ONE * r_j, Vector2.ONE * r_j * 2.0)
		if custom_offsets.has(bid):
			var off: Vector2 = custom_offsets[bid]
			var shift := Vector2(off.x * vp.x, off.y * vp.y)
			if String(b.kind) == "circle":
				var r: float = float(b.radius)
				var nc: Vector2 = (b.center as Vector2) + shift
				nc = Vector2(clampf(nc.x, mx + r, vp.x - mx - r), clampf(nc.y, my + r + 42.0 * s, vp.y - my - r))
				b.center = nc
				b.rect = Rect2(nc - Vector2.ONE * r, Vector2.ONE * r * 2.0)
			else:
				var rc: Rect2 = b.rect
				rc.position += shift
				rc.position.x = clampf(rc.position.x, mx, maxf(mx, vp.x - mx - rc.size.x))
				rc.position.y = clampf(rc.position.y, my + 42.0 * s, maxf(my + 42.0 * s, vp.y - my - rc.size.y))
				b.rect = rc
				b.center = rc.get_center()


func rebuild_toolbar(vp: Vector2, s: float) -> void:
	toolbar_rects.clear()
	var items := [
		["ed_preset", "预设: " + LAYOUT_LABELS[clampi(layout_preset, 0, 2)], Color("5ef6ff"), false],
		["ed_reset", "重置默认", Color("ff8a6b"), false],
		["ed_save", "保存并返回", Color("ffdc86"), true],
	]
	var pw := 124.0 * s; var ph := 36.0 * s; var gap := 10.0 * s
	var total_w := float(items.size()) * pw + float(items.size() - 1) * gap
	var x := (vp.x - total_w) * 0.5; var y := 14.0 * s
	for it in items:
		toolbar_rects.append({"rect": Rect2(x, y, pw, ph), "action": String(it[0]), "label": String(it[1]), "accent": it[2], "hot": bool(it[3])})
		x += pw + gap


func handle_input(event: InputEvent, vp: Vector2, s: float, buttons: Array[Dictionary], joy_center: Vector2, joy_r: float, on_save: Callable, on_haptic: Callable, on_notify: Callable) -> bool:
	if not open:
		return false
	if toolbar_rects.is_empty():
		rebuild_toolbar(vp, s)
	if event is InputEventKey:
		var ek := event as InputEventKey
		if ek.pressed and not ek.echo and (ek.physical_keycode == KEY_ESCAPE or ek.keycode == KEY_ESCAPE):
			if on_save.is_valid(): on_save.call()
			open = false; _drag_finger = -1; _drag_id = ""
			return true
		return false
	if event is InputEventScreenTouch:
		var st := event as InputEventScreenTouch
		if st.pressed:
			for tb in toolbar_rects:
				if (tb.rect as Rect2).grow(4.0).has_point(st.position):
					var act := String(tb.action)
					if on_haptic.is_valid(): on_haptic.call("hit" if act == "ed_save" else "tap")
					match act:
						"ed_preset":
							cycle_preset()
							rebuild_toolbar(vp, s)
						"ed_reset":
							reset_defaults()
							rebuild_toolbar(vp, s)
						"ed_save":
							if on_save.is_valid(): on_save.call()
							open = false; _drag_finger = -1; _drag_id = ""
							if on_notify.is_valid(): on_notify.call("触控键位已保存 · " + LAYOUT_LABELS[layout_preset])
					return true
			if _drag_finger == -1:
				if st.position.distance_to(joy_center) <= joy_r * 1.15:
					_drag_finger = st.index; _drag_id = "joy"
					_drag_start = st.position; _drag_pos = st.position
					_base_off = custom_offsets.get("joy", Vector2.ZERO)
					if on_haptic.is_valid(): on_haptic.call("tick")
					return true
				for b in buttons:
					var bid := String(b.id)
					if bid in LOCKED_LAYOUT_IDS: continue
					var hit := (st.position.distance_to(b.center) <= float(b.radius) * 1.18) if String(b.kind) == "circle" else (b.rect as Rect2).grow(6.0).has_point(st.position)
					if hit:
						_drag_finger = st.index; _drag_id = bid
						_drag_start = st.position; _drag_pos = st.position
						_base_off = custom_offsets.get(bid, Vector2.ZERO)
						if on_haptic.is_valid(): on_haptic.call("tick")
						return true
			return true
		else:
			if st.index == _drag_finger:
				_drag_finger = -1; _drag_id = ""
				if on_haptic.is_valid(): on_haptic.call("tick")
			return true
	if event is InputEventScreenDrag:
		var sd := event as InputEventScreenDrag
		if sd.index == _drag_finger and not _drag_id.is_empty():
			var d := (sd.position - _drag_start) / Vector2(maxf(vp.x, 1.0), maxf(vp.y, 1.0))
			custom_offsets[_drag_id] = Vector2(clampf(_base_off.x + d.x, -0.45, 0.45), clampf(_base_off.y + d.y, -0.45, 0.45))
			_drag_pos = sd.position
			return true
		return true
	return false


func draw(canvas: CanvasItem, vp: Vector2, s: float, buttons: Array[Dictionary], joy_center: Vector2, joy_r: float, pill_sb: StyleBoxFlat, font: Font = null) -> void:
	if font == null: font = ThemeDB.fallback_font
	rebuild_toolbar(vp, s)
	canvas.draw_rect(Rect2(Vector2.ZERO, vp), Color(0.02, 0.055, 0.095, 0.64))
	var step := 48.0 * s
	var gx := step
	while gx < vp.x:
		canvas.draw_line(Vector2(gx, 0.0), Vector2(gx, vp.y), Color("5ef6ff", 0.09), 1.0)
		gx += step
	var gy := step
	while gy < vp.y:
		canvas.draw_line(Vector2(0.0, gy), Vector2(vp.x, gy), Color("5ef6ff", 0.09), 1.0)
		gy += step
	canvas.draw_line(Vector2(vp.x * 0.5, 0.0), Vector2(vp.x * 0.5, vp.y), Color("ffdc86", 0.22), 1.2 * s)
	canvas.draw_line(Vector2(0.0, vp.y * 0.5), Vector2(vp.x, vp.y * 0.5), Color("ffdc86", 0.22), 1.2 * s)

	var joy_sel := _drag_id == "joy"
	var jc_col := Color("ffdc86") if joy_sel else Color("5ef6ff")
	canvas.draw_circle(joy_center, joy_r, Color(0.05, 0.14, 0.22, 0.52))
	canvas.draw_arc(joy_center, joy_r, 0.0, TAU, 40, jc_col, (3.0 if joy_sel else 2.0) * s, true)
	canvas.draw_arc(joy_center, joy_r * 0.36, 0.0, TAU, 24, Color(jc_col, 0.72), 1.5 * s, true)
	var jfs := roundi(12.5 * s)
	var jlbl := "摇杆 · 可拖拽"
	canvas.draw_string(font, joy_center + Vector2(-font.get_string_size(jlbl, HORIZONTAL_ALIGNMENT_LEFT, -1, jfs).x * 0.5, jfs * 0.36), jlbl, HORIZONTAL_ALIGNMENT_LEFT, -1, jfs, Color.WHITE)

	for b in buttons:
		var bid := String(b.id)
		var locked := bid in LOCKED_LAYOUT_IDS
		var sel := bid == _drag_id
		var col := Color("ffdc86") if sel else (Color(0.55, 0.64, 0.72, 0.45) if locked else Color("5ef6ff"))
		var lbl := String(b.label)
		if String(b.kind) == "circle":
			var c: Vector2 = b.center; var r: float = float(b.radius)
			canvas.draw_circle(c, r, Color(0.18, 0.14, 0.04, 0.68) if sel else Color(0.04, 0.11, 0.18, 0.36 if locked else 0.58))
			canvas.draw_arc(c, r, 0.0, TAU, 32, col, (3.0 if sel else 1.8) * s, true)
			if not locked:
				canvas.draw_arc(c, r + 4.5 * s, 0.0, TAU, 32, Color(col, 0.48), 1.2 * s, true)
			var fs := roundi(clampf(r * 0.38, 11.0, 20.0))
			canvas.draw_string(font, Vector2(c.x - font.get_string_size(lbl, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x * 0.5, c.y + fs * 0.36), lbl, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(1.0, 1.0, 1.0, 0.55 if locked else 0.98))
		else:
			var rc: Rect2 = b.rect
			pill_sb.bg_color = Color(0.18, 0.14, 0.04, 0.72) if sel else Color(0.04, 0.11, 0.18, 0.36 if locked else 0.62)
			pill_sb.border_color = col
			pill_sb.set_border_width_all(maxi(1, roundi((2.4 if sel else 1.4) * s)))
			pill_sb.set_corner_radius_all(roundi(9.0 * s))
			canvas.draw_style_box(pill_sb, rc)
			var pfs := roundi(12.5 * s)
			canvas.draw_string(font, Vector2(rc.get_center().x - font.get_string_size(lbl, HORIZONTAL_ALIGNMENT_LEFT, -1, pfs).x * 0.5, rc.get_center().y + pfs * 0.36), lbl, HORIZONTAL_ALIGNMENT_LEFT, -1, pfs, Color(1.0, 1.0, 1.0, 0.55 if locked else 0.98))

	if not _drag_id.is_empty():
		var badge := "正在拖动 [%s]  (%.0f%%, %.0f%%)" % [_drag_id, (_drag_pos.x / maxf(vp.x, 1.0)) * 100.0, (_drag_pos.y / maxf(vp.y, 1.0)) * 100.0]
		var bfs := roundi(12.5 * s)
		var bw := font.get_string_size(badge, HORIZONTAL_ALIGNMENT_LEFT, -1, bfs).x + 22.0 * s
		var brc := Rect2((vp.x - bw) * 0.5, 58.0 * s, bw, 26.0 * s)
		canvas.draw_rect(brc, Color(0.04, 0.10, 0.16, 0.92))
		canvas.draw_rect(brc, Color("ffdc86", 0.88), false, 1.2 * s)
		canvas.draw_string(font, Vector2(brc.position.x + 11.0 * s, brc.get_center().y + bfs * 0.36), badge, HORIZONTAL_ALIGNMENT_LEFT, -1, bfs, Color("ffecaa"))

	for tb in toolbar_rects:
		var tr: Rect2 = tb.rect; var acc: Color = tb.accent; var hot: bool = bool(tb.hot)
		pill_sb.bg_color = Color(0.18, 0.14, 0.04, 0.92) if hot else Color(0.04, 0.11, 0.18, 0.90)
		pill_sb.border_color = Color(acc, 0.92)
		pill_sb.set_border_width_all(maxi(1, roundi(1.6 * s)))
		pill_sb.set_corner_radius_all(roundi(9.0 * s))
		canvas.draw_style_box(pill_sb, tr)
		var tfs := roundi(13.0 * s); var tlbl := String(tb.label)
		canvas.draw_string(font, Vector2(tr.get_center().x - font.get_string_size(tlbl, HORIZONTAL_ALIGNMENT_LEFT, -1, tfs).x * 0.5, tr.get_center().y + tfs * 0.36), tlbl, HORIZONTAL_ALIGNMENT_LEFT, -1, tfs, Color("ffecaa") if hot else Color.WHITE)

	var htxt := "拖动任意高亮按键或摇杆自定义位置 · 顶部可一键切换二/三/四指预设"
	var hfs2 := roundi(12.0 * s)
	var hw := font.get_string_size(htxt, HORIZONTAL_ALIGNMENT_LEFT, -1, hfs2).x
	canvas.draw_string(font, Vector2((vp.x - hw) * 0.5, vp.y - 16.0 * s), htxt, HORIZONTAL_ALIGNMENT_LEFT, -1, hfs2, Color("84f4ff", 0.90))
