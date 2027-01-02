class_name PlatformWarmupOverlay
extends RefCounted
## Layer 2 Platform Branded Scene Transition & Pre-Warm Veil.
## Holds smoothly across initial shader-compile frame spikes (>=2 real frames) before fading out.

var remaining := 0.0
var total := 0.68
var frames := 0
var label := ""


func trigger(p_label: String, dur := 0.68) -> void:
	label = p_label
	total = maxf(0.30, dur)
	remaining = total
	frames = 0


func is_active() -> bool:
	return remaining > 0.0


func tick(dt: float) -> bool:
	if remaining <= 0.0:
		return false
	frames += 1
	if frames >= 2:
		remaining = maxf(0.0, remaining - minf(dt, 0.05))
	return true


func draw(canvas: CanvasItem, vp: Vector2, s: float, anim_t: float, font: Font = null) -> void:
	if remaining <= 0.0:
		return
	if font == null:
		font = ThemeDB.fallback_font
	var prog := clampf(1.0 - remaining / maxf(0.01, total), 0.0, 1.0)
	var fade := 1.0 if prog < 0.62 else clampf(1.0 - (prog - 0.62) / 0.38, 0.0, 1.0)
	var a := fade * fade * (3.0 - 2.0 * fade)
	canvas.draw_rect(Rect2(Vector2.ZERO, vp), Color(0.018, 0.044, 0.080, 0.992 * a))
	var c := vp * 0.5
	var r := 34.0 * s
	canvas.draw_arc(c + Vector2(0.0, -48.0 * s), r, 0.0, TAU, 36, Color("5ef6ff", 0.20 * a), 3.0 * s, true)
	var ang0 := anim_t * 5.2
	canvas.draw_arc(c + Vector2(0.0, -48.0 * s), r, ang0, ang0 + PI * 1.15, 28, Color("5ef6ff", 0.96 * a), 3.4 * s, true)
	canvas.draw_arc(c + Vector2(0.0, -48.0 * s), r * 0.66, -ang0 * 1.4, -ang0 * 1.4 + PI * 0.85, 20, Color("ffdc86", 0.86 * a), 2.4 * s, true)
	var tfs := roundi(22.0 * s)
	var title := String(ProjectSettings.get_setting("application/config/name", "风屿行者 · SKYWAKE"))
	canvas.draw_string(font, Vector2(c.x - font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, tfs).x * 0.5, c.y + 14.0 * s), title, HORIZONTAL_ALIGNMENT_LEFT, -1, tfs, Color(0.96, 0.98, 1.0, a))
	var lfs := roundi(14.0 * s)
	var lbl := label if not label.is_empty() else "正在载入战术场景..."
	canvas.draw_string(font, Vector2(c.x - font.get_string_size(lbl, HORIZONTAL_ALIGNMENT_LEFT, -1, lfs).x * 0.5, c.y + 42.0 * s), lbl, HORIZONTAL_ALIGNMENT_LEFT, -1, lfs, Color("84f4ff", 0.92 * a))
	var bw := minf(320.0 * s, vp.x * 0.56); var bh := 6.0 * s
	var bar_rc := Rect2(c.x - bw * 0.5, c.y + 58.0 * s, bw, bh)
	canvas.draw_rect(bar_rc, Color(0.10, 0.22, 0.32, 0.85 * a))
	canvas.draw_rect(Rect2(bar_rc.position, Vector2(bw * clampf(0.18 + prog * 0.82, 0.0, 1.0), bh)), Color("5ef6ff", 0.95 * a))
	var sfs := roundi(11.5 * s)
	var sub := "场景光影预热与动态帧率稳控已启用"
	canvas.draw_string(font, Vector2(c.x - font.get_string_size(sub, HORIZONTAL_ALIGNMENT_LEFT, -1, sfs).x * 0.5, c.y + 84.0 * s), sub, HORIZONTAL_ALIGNMENT_LEFT, -1, sfs, Color("ffdc86", 0.78 * a))
