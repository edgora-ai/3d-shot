class_name PlatformMobileTouchIcons
extends RefCounted
## Layer 2 Platform Vector Icon Renderer for Commercial Mobile Touch Controls, Title Hub & Forge Cards.
## Pure 2D geometric vector glyphs (zero textures, zero upward dependencies on games/* or root *.gd).


static func draw_button_icon(canvas: CanvasItem, bid: String, lbl: String, c: Vector2, r: float, col: Color, lw: float) -> bool:
	var w := maxf(1.4, lw)
	if bid == "fire" or bid == "fire_l":
		if "攻击" in lbl or "近战" in lbl or "斩" in lbl:
			# Curved martial energy blade + hilt
			canvas.draw_arc(c + Vector2(-r * 0.25, r * 0.20), r * 0.85, -PI * 0.72, -PI * 0.08, 14, col, w * 1.45, true)
			canvas.draw_line(c + Vector2(-r * 0.42, r * 0.42), c + Vector2(r * 0.46, -r * 0.46), col, w * 1.25, true)
			canvas.draw_line(c + Vector2(-r * 0.36, r * 0.14), c + Vector2(-r * 0.10, r * 0.40), col, w * 1.15, true)
			return true
		if "瞬狙" in lbl:
			# High-precision sniper cross + inner diamond
			canvas.draw_arc(c, r * 0.68, 0.0, TAU, 24, col, w * 1.15, true)
			canvas.draw_line(c + Vector2(-r * 0.92, 0.0), c + Vector2(-r * 0.26, 0.0), col, w, true)
			canvas.draw_line(c + Vector2(r * 0.26, 0.0), c + Vector2(r * 0.92, 0.0), col, w, true)
			canvas.draw_line(c + Vector2(0.0, -r * 0.92), c + Vector2(0.0, -r * 0.26), col, w, true)
			canvas.draw_line(c + Vector2(0.0, r * 0.26), c + Vector2(0.0, r * 0.92), col, w, true)
			canvas.draw_circle(c, r * 0.14, col)
			return true
		# Dual rifle cartridges / muzzle burst reticle (commercial FPS fire button)
		for ox: float in [-r * 0.24, r * 0.24]:
			var bx := c.x + ox
			canvas.draw_colored_polygon(PackedVector2Array([
				Vector2(bx, c.y - r * 0.64),
				Vector2(bx + r * 0.15, c.y - r * 0.22),
				Vector2(bx + r * 0.15, c.y + r * 0.50),
				Vector2(bx - r * 0.15, c.y + r * 0.50),
				Vector2(bx - r * 0.15, c.y - r * 0.22),
			]), col)
			canvas.draw_line(Vector2(bx - r * 0.16, c.y + r * 0.62), Vector2(bx + r * 0.16, c.y + r * 0.62), col, w * 1.1, true)
		return true

	if bid == "alt":
		if "弹反" in lbl or "格挡" in lbl or "盾" in lbl:
			var pts := PackedVector2Array([
				c + Vector2(0.0, -r * 0.68),
				c + Vector2(r * 0.58, -r * 0.36),
				c + Vector2(r * 0.48, r * 0.26),
				c + Vector2(0.0, r * 0.72),
				c + Vector2(-r * 0.48, r * 0.26),
				c + Vector2(-r * 0.58, -r * 0.36),
				c + Vector2(0.0, -r * 0.68),
			])
			canvas.draw_polyline(pts, col, w * 1.25, true)
			canvas.draw_line(c + Vector2(0.0, -r * 0.42), c + Vector2(0.0, r * 0.44), col, w, true)
			return true
		# Tactical optical reticle
		canvas.draw_arc(c, r * 0.62, 0.0, TAU, 24, col, w * 1.15, true)
		canvas.draw_line(c + Vector2(-r * 0.86, 0.0), c + Vector2(-r * 0.34, 0.0), col, w, true)
		canvas.draw_line(c + Vector2(r * 0.34, 0.0), c + Vector2(r * 0.86, 0.0), col, w, true)
		canvas.draw_line(c + Vector2(0.0, -r * 0.86), c + Vector2(0.0, -r * 0.34), col, w, true)
		canvas.draw_line(c + Vector2(0.0, r * 0.34), c + Vector2(0.0, r * 0.86), col, w, true)
		canvas.draw_circle(c, r * 0.12, col)
		return true

	if bid == "jump":
		if "滑翔" in lbl or "翼" in lbl:
			canvas.draw_polyline(PackedVector2Array([
				c + Vector2(-r * 0.78, r * 0.18),
				c + Vector2(-r * 0.24, -r * 0.44),
				c + Vector2(0.0, -r * 0.12),
				c + Vector2(r * 0.24, -r * 0.44),
				c + Vector2(r * 0.78, r * 0.18),
			]), col, w * 1.3, true)
			canvas.draw_line(c + Vector2(-r * 0.56, r * 0.44), c + Vector2(r * 0.56, r * 0.44), col, w, true)
			return true
		# Crisp upward leap chevrons + ground baseline
		canvas.draw_polyline(PackedVector2Array([
			c + Vector2(-r * 0.54, r * 0.04), c + Vector2(0.0, -r * 0.56), c + Vector2(r * 0.54, r * 0.04)
		]), col, w * 1.35, true)
		canvas.draw_polyline(PackedVector2Array([
			c + Vector2(-r * 0.36, r * 0.38), c + Vector2(0.0, -r * 0.02), c + Vector2(r * 0.36, r * 0.38)
		]), col, w * 1.1, true)
		canvas.draw_line(c + Vector2(-r * 0.46, r * 0.62), c + Vector2(r * 0.46, r * 0.62), col, w, true)
		return true

	if bid == "crouch":
		if "卧" in lbl or "匍" in lbl or "趴" in lbl:
			# Prone silhouette (head + low horizontal spine + ground line)
			canvas.draw_circle(c + Vector2(-r * 0.46, -r * 0.02), r * 0.18, col)
			canvas.draw_line(c + Vector2(-r * 0.24, r * 0.14), c + Vector2(r * 0.62, r * 0.20), col, w * 1.45, true)
			canvas.draw_line(c + Vector2(-r * 0.68, r * 0.46), c + Vector2(r * 0.68, r * 0.46), col, w, true)
			return true
		# Tactical crouch figure + downward stance chevron
		canvas.draw_circle(c + Vector2(0.0, -r * 0.46), r * 0.19, col)
		canvas.draw_polyline(PackedVector2Array([
			c + Vector2(-r * 0.40, r * 0.48), c + Vector2(-r * 0.10, r * 0.06),
			c + Vector2(r * 0.18, r * 0.06), c + Vector2(r * 0.44, r * 0.48)
		]), col, w * 1.35, true)
		canvas.draw_line(c + Vector2(0.0, -r * 0.22), c + Vector2(0.0, r * 0.12), col, w * 1.35, true)
		return true

	if bid == "reload":
		canvas.draw_arc(c, r * 0.56, -PI * 0.32, PI * 1.28, 22, col, w * 1.3, true)
		var tip := c + Vector2(cos(-PI * 0.32), sin(-PI * 0.32)) * (r * 0.56)
		canvas.draw_colored_polygon(PackedVector2Array([
			tip + Vector2(r * 0.16, r * 0.24), tip + Vector2(-r * 0.24, r * 0.10), tip + Vector2(r * 0.08, -r * 0.20)
		]), col)
		return true

	if bid == "interact":
		if "C4" in lbl or "安放" in lbl or "拆" in lbl:
			canvas.draw_rect(Rect2(c - Vector2(r * 0.52, r * 0.36), Vector2(r * 1.04, r * 0.72)), col, false, w * 1.2)
			canvas.draw_circle(c + Vector2(0.0, -r * 0.04), r * 0.18, col)
			canvas.draw_line(c + Vector2(-r * 0.32, r * 0.16), c + Vector2(r * 0.32, r * 0.16), col, w, true)
			return true
		# Tactical diamond-in-ring interact trigger
		canvas.draw_colored_polygon(PackedVector2Array([
			c + Vector2(0.0, -r * 0.58), c + Vector2(r * 0.54, 0.0), c + Vector2(0.0, r * 0.58), c + Vector2(-r * 0.54, 0.0)
		]), Color(col.r, col.g, col.b, col.a * 0.28))
		canvas.draw_polyline(PackedVector2Array([
			c + Vector2(0.0, -r * 0.58), c + Vector2(r * 0.54, 0.0), c + Vector2(0.0, r * 0.58),
			c + Vector2(-r * 0.54, 0.0), c + Vector2(0.0, -r * 0.58)
		]), col, w * 1.25, true)
		canvas.draw_circle(c, r * 0.16, col)
		return true

	if bid == "dash" or bid == "stag_spur":
		# Swept twin speed chevrons
		for ox: float in [-r * 0.24, r * 0.18]:
			canvas.draw_polyline(PackedVector2Array([
				c + Vector2(ox - r * 0.24, -r * 0.48), c + Vector2(ox + r * 0.26, 0.0), c + Vector2(ox - r * 0.24, r * 0.48)
			]), col, w * 1.35, true)
		return true

	if bid == "ult":
		# Radiant 4-point storm star
		var pts := PackedVector2Array([
			c + Vector2(0.0, -r * 0.72), c + Vector2(r * 0.22, -r * 0.22),
			c + Vector2(r * 0.72, 0.0), c + Vector2(r * 0.22, r * 0.22),
			c + Vector2(0.0, r * 0.72), c + Vector2(-r * 0.22, r * 0.22),
			c + Vector2(-r * 0.72, 0.0), c + Vector2(-r * 0.22, -r * 0.22),
		])
		canvas.draw_colored_polygon(pts, col)
		return true

	if bid == "br_heal":
		# Crisp medical cross
		var bar := r * 0.62
		var th := r * 0.24
		canvas.draw_rect(Rect2(c.x - th * 0.5, c.y - bar, th, bar * 2.0), col)
		canvas.draw_rect(Rect2(c.x - bar, c.y - th * 0.5, bar * 2.0, th), col)
		return true

	if bid == "br_nade" or bid == "ow_grenade":
		canvas.draw_circle(c + Vector2(0.0, r * 0.14), r * 0.44, Color(col.r, col.g, col.b, col.a * 0.25))
		canvas.draw_arc(c + Vector2(0.0, r * 0.14), r * 0.44, 0.0, TAU, 20, col, w * 1.25, true)
		canvas.draw_line(c + Vector2(-r * 0.18, -r * 0.34), c + Vector2(r * 0.18, -r * 0.34), col, w * 1.3, true)
		canvas.draw_line(c + Vector2(0.0, -r * 0.34), c + Vector2(0.0, -r * 0.56), col, w * 1.2, true)
		canvas.draw_arc(c + Vector2(r * 0.24, -r * 0.50), r * 0.16, 0.0, TAU, 12, col, w, true)
		return true

	if bid == "br_det_c4":
		canvas.draw_circle(c, r * 0.20, col)
		for ri: float in [0.46, 0.72]:
			canvas.draw_arc(c, r * ri, -PI * 0.78, -PI * 0.22, 10, col, w, true)
			canvas.draw_arc(c, r * ri, PI * 0.22, PI * 0.78, 10, col, w, true)
		return true

	if bid == "drop":
		canvas.draw_line(c + Vector2(0.0, -r * 0.56), c + Vector2(0.0, r * 0.28), col, w * 1.3, true)
		canvas.draw_polyline(PackedVector2Array([
			c + Vector2(-r * 0.36, -r * 0.02), c + Vector2(0.0, r * 0.34), c + Vector2(r * 0.36, -r * 0.02)
		]), col, w * 1.3, true)
		canvas.draw_line(c + Vector2(-r * 0.52, r * 0.58), c + Vector2(r * 0.52, r * 0.58), col, w * 1.15, true)
		return true

	if bid == "lean_l" or bid == "lean_r":
		var sx := -1.0 if bid == "lean_l" else 1.0
		canvas.draw_polyline(PackedVector2Array([
			c + Vector2(-sx * r * 0.38, r * 0.46), c + Vector2(-sx * r * 0.38, -r * 0.12), c + Vector2(sx * r * 0.44, -r * 0.12)
		]), col, w * 1.3, true)
		canvas.draw_polyline(PackedVector2Array([
			c + Vector2(sx * r * 0.12, -r * 0.44), c + Vector2(sx * r * 0.48, -r * 0.12), c + Vector2(sx * r * 0.12, r * 0.20)
		]), col, w * 1.3, true)
		return true

	if bid == "gas":
		canvas.draw_rect(Rect2(c.x - r * 0.28, c.y - r * 0.52, r * 0.56, r * 1.04), col, false, w * 1.25)
		for gy: float in [-0.22, 0.02, 0.26]:
			canvas.draw_line(c + Vector2(-r * 0.18, r * gy), c + Vector2(r * 0.18, r * gy), col, w, true)
		return true

	if bid == "brake":
		canvas.draw_arc(c, r * 0.54, 0.0, TAU, 22, col, w * 1.25, true)
		canvas.draw_line(c + Vector2(-r * 0.22, -r * 0.28), c + Vector2(-r * 0.22, r * 0.28), col, w * 1.3, true)
		canvas.draw_line(c + Vector2(r * 0.22, -r * 0.28), c + Vector2(r * 0.22, r * 0.28), col, w * 1.3, true)
		return true

	if bid == "nitro":
		# Twin flame thruster chevrons
		canvas.draw_colored_polygon(PackedVector2Array([
			c + Vector2(0.0, -r * 0.68), c + Vector2(r * 0.46, r * 0.18), c + Vector2(0.0, r * 0.0), c + Vector2(-r * 0.46, r * 0.18)
		]), col)
		canvas.draw_polyline(PackedVector2Array([
			c + Vector2(-r * 0.36, r * 0.50), c + Vector2(0.0, r * 0.16), c + Vector2(r * 0.36, r * 0.50)
		]), col, w * 1.3, true)
		return true

	if bid == "drift":
		canvas.draw_arc(c + Vector2(-r * 0.14, 0.0), r * 0.50, -PI * 0.75, PI * 0.25, 16, col, w * 1.3, true)
		canvas.draw_arc(c + Vector2(r * 0.18, 0.0), r * 0.50, -PI * 0.75, PI * 0.25, 16, Color(col.r, col.g, col.b, col.a * 0.65), w * 1.15, true)
		return true

	if bid == "wings":
		canvas.draw_polyline(PackedVector2Array([
			c + Vector2(-r * 0.74, r * 0.24), c + Vector2(0.0, -r * 0.46), c + Vector2(r * 0.74, r * 0.24)
		]), col, w * 1.35, true)
		canvas.draw_line(c + Vector2(0.0, -r * 0.44), c + Vector2(0.0, r * 0.52), col, w * 1.25, true)
		return true

	if bid == "vtol_up" or bid == "vtol_down":
		var sy := -1.0 if bid == "vtol_up" else 1.0
		for oy: float in [-r * 0.20, r * 0.22]:
			canvas.draw_polyline(PackedVector2Array([
				c + Vector2(-r * 0.46, oy - sy * r * 0.18), c + Vector2(0.0, oy + sy * r * 0.24), c + Vector2(r * 0.46, oy - sy * r * 0.18)
			]), col, w * 1.3, true)
		return true

	if bid == "horn":
		canvas.draw_polyline(PackedVector2Array([
			c + Vector2(-r * 0.54, -r * 0.16), c + Vector2(-r * 0.16, -r * 0.16), c + Vector2(r * 0.26, -r * 0.46),
			c + Vector2(r * 0.26, r * 0.46), c + Vector2(-r * 0.16, r * 0.16), c + Vector2(-r * 0.54, r * 0.16),
			c + Vector2(-r * 0.54, -r * 0.16)
		]), col, w * 1.2, true)
		canvas.draw_arc(c + Vector2(r * 0.30, 0.0), r * 0.30, -0.7, 0.7, 10, col, w, true)
		return true

	if bid == "telekinesis":
		canvas.draw_arc(c, r * 0.52, PI * 0.18, PI * 1.82, 18, col, w * 1.25, true)
		canvas.draw_circle(c, r * 0.16, col)
		return true

	if bid == "stasis":
		canvas.draw_polyline(PackedVector2Array([
			c + Vector2(-r * 0.42, -r * 0.54), c + Vector2(r * 0.42, -r * 0.54),
			c + Vector2(-r * 0.42, r * 0.54), c + Vector2(r * 0.42, r * 0.54),
			c + Vector2(-r * 0.42, -r * 0.54)
		]), col, w * 1.15, true)
		return true

	if bid == "duo_ward":
		canvas.draw_arc(c, r * 0.56, 0.0, TAU, 22, col, w * 1.25, true)
		canvas.draw_arc(c, r * 0.30, 0.0, TAU, 16, Color(col.r, col.g, col.b, col.a * 0.7), w, true)
		return true

	if bid == "qs_cancel":
		var d := r * 0.44
		canvas.draw_line(c + Vector2(-d, -d), c + Vector2(d, d), col, w * 1.4, true)
		canvas.draw_line(c + Vector2(d, -d), c + Vector2(-d, d), col, w * 1.4, true)
		return true

	return false


static func draw_mode_emblem(canvas: CanvasItem, kind: String, c: Vector2, sz: float, col: Color) -> void:
	## Crisp commercial game-mode vector emblem for Title Hub flagship cards.
	var lw := maxf(1.5, sz * 0.14)
	if kind == "open_world":
		# Compass wind-rose star
		canvas.draw_arc(c, sz * 0.86, 0.0, TAU, 24, Color(col, 0.48), lw * 0.85, true)
		var pts := PackedVector2Array([
			c + Vector2(0.0, -sz * 0.92), c + Vector2(sz * 0.24, -sz * 0.24),
			c + Vector2(sz * 0.92, 0.0), c + Vector2(sz * 0.24, sz * 0.24),
			c + Vector2(0.0, sz * 0.92), c + Vector2(-sz * 0.24, sz * 0.24),
			c + Vector2(-sz * 0.92, 0.0), c + Vector2(-sz * 0.24, -sz * 0.24),
		])
		canvas.draw_colored_polygon(pts, col)
	elif kind == "battle_royale":
		# Ram-air chute canopy + drop lines
		canvas.draw_arc(c + Vector2(0.0, sz * 0.12), sz * 0.84, PI * 1.08, PI * 1.92, 16, col, lw * 1.45, true)
		canvas.draw_line(c + Vector2(-sz * 0.72, -sz * 0.14), c + Vector2(0.0, sz * 0.74), Color(col, 0.75), lw * 0.8, true)
		canvas.draw_line(c + Vector2(sz * 0.72, -sz * 0.14), c + Vector2(0.0, sz * 0.74), Color(col, 0.75), lw * 0.8, true)
		canvas.draw_line(c + Vector2(0.0, -sz * 0.68), c + Vector2(0.0, sz * 0.74), Color(col, 0.65), lw * 0.75, true)
		canvas.draw_circle(c + Vector2(0.0, sz * 0.74), sz * 0.18, col)
	elif kind == "cs_defusal":
		# Tactical precision crosshair + shield chevron
		canvas.draw_arc(c, sz * 0.72, 0.0, TAU, 22, col, lw * 1.15, true)
		canvas.draw_line(c + Vector2(-sz, 0.0), c + Vector2(-sz * 0.34, 0.0), col, lw, true)
		canvas.draw_line(c + Vector2(sz * 0.34, 0.0), c + Vector2(sz, 0.0), col, lw, true)
		canvas.draw_line(c + Vector2(0.0, -sz), c + Vector2(0.0, -sz * 0.34), col, lw, true)
		canvas.draw_line(c + Vector2(0.0, sz * 0.34), c + Vector2(0.0, sz), col, lw, true)
		canvas.draw_circle(c, sz * 0.16, col)
	else:
		# Crossed arena blades
		canvas.draw_line(c + Vector2(-sz * 0.72, sz * 0.72), c + Vector2(sz * 0.72, -sz * 0.72), col, lw * 1.25, true)
		canvas.draw_line(c + Vector2(-sz * 0.72, -sz * 0.72), c + Vector2(sz * 0.72, sz * 0.72), col, lw * 1.25, true)
		canvas.draw_circle(c, sz * 0.22, col)


static func draw_garage_icon(canvas: CanvasItem, idx: int, c: Vector2, sz: float, col: Color) -> void:
	## Vector icons for Showroom / Forge weapons (0..7), GT mods (8..10) and Core Builds (11..14).
	var lw := maxf(1.3, sz * 0.16)
	match idx:
		0: # Wind Blade
			canvas.draw_line(c + Vector2(-sz * 0.7, sz * 0.7), c + Vector2(sz * 0.75, -sz * 0.75), col, lw * 1.4, true)
			canvas.draw_line(c + Vector2(-sz * 0.55, sz * 0.15), c + Vector2(-sz * 0.15, sz * 0.55), col, lw, true)
		1: # Wind Bow
			canvas.draw_arc(c + Vector2(-sz * 0.2, 0.0), sz * 0.76, -PI * 0.44, PI * 0.44, 14, col, lw * 1.25, true)
			canvas.draw_line(c + Vector2(-sz * 0.75, 0.0), c + Vector2(sz * 0.80, 0.0), col, lw, true)
		2: # Gauntlet
			canvas.draw_rect(Rect2(c - Vector2(sz * 0.48, sz * 0.42), Vector2(sz * 0.96, sz * 0.84)), col, false, lw * 1.25)
			canvas.draw_line(c + Vector2(-sz * 0.48, 0.0), c + Vector2(sz * 0.48, 0.0), col, lw, true)
		3: # Pulse Rifle
			canvas.draw_line(c + Vector2(-sz * 0.82, sz * 0.12), c + Vector2(sz * 0.82, -sz * 0.18), col, lw * 1.5, true)
			canvas.draw_line(c + Vector2(-sz * 0.10, 0.0), c + Vector2(-sz * 0.22, sz * 0.55), col, lw * 1.2, true)
		4: # Flare Cannon
			canvas.draw_circle(c, sz * 0.48, Color(col, 0.28))
			canvas.draw_arc(c, sz * 0.52, 0.0, TAU, 16, col, lw * 1.2, true)
			canvas.draw_circle(c, sz * 0.18, col)
		5: # Rail Lance
			canvas.draw_line(c + Vector2(-sz * 0.85, 0.0), c + Vector2(sz * 0.85, 0.0), col, lw * 1.35, true)
			canvas.draw_arc(c, sz * 0.42, 0.0, TAU, 14, col, lw, true)
		6: # Orbit Daggers
			canvas.draw_arc(c, sz * 0.62, 0.0, TAU, 18, Color(col, 0.6), lw, true)
			for k in 3:
				var a := float(k) * TAU / 3.0 - PI * 0.5
				canvas.draw_circle(c + Vector2(cos(a), sin(a)) * sz * 0.62, sz * 0.18, col)
		7: # Healing Bell
			canvas.draw_arc(c + Vector2(0.0, sz * 0.12), sz * 0.54, PI, TAU, 14, col, lw * 1.25, true)
			canvas.draw_line(c + Vector2(-sz * 0.64, sz * 0.36), c + Vector2(sz * 0.64, sz * 0.36), col, lw * 1.2, true)
			canvas.draw_circle(c + Vector2(0.0, sz * 0.56), sz * 0.16, col)
		8: # GT Turbo
			canvas.draw_arc(c, sz * 0.60, PI * 0.8, PI * 2.2, 16, col, lw * 1.25, true)
			canvas.draw_line(c, c + Vector2(sz * 0.48, -sz * 0.34), col, lw * 1.3, true)
		9: # GT Nitro
			canvas.draw_colored_polygon(PackedVector2Array([
				c + Vector2(0.0, -sz * 0.72), c + Vector2(sz * 0.48, sz * 0.28), c + Vector2(0.0, sz * 0.06), c + Vector2(-sz * 0.48, sz * 0.28)
			]), col)
		10: # GT Aero
			canvas.draw_polyline(PackedVector2Array([
				c + Vector2(-sz * 0.78, sz * 0.22), c + Vector2(0.0, -sz * 0.46), c + Vector2(sz * 0.78, sz * 0.22)
			]), col, lw * 1.3, true)
		_: # Core Builds (11..14)
			var pts := PackedVector2Array([
				c + Vector2(0.0, -sz * 0.74), c + Vector2(sz * 0.64, 0.0),
				c + Vector2(0.0, sz * 0.74), c + Vector2(-sz * 0.64, 0.0)
			])
			canvas.draw_colored_polygon(pts, Color(col, 0.26))
			canvas.draw_polyline(PackedVector2Array([pts[0], pts[1], pts[2], pts[3], pts[0]]), col, lw * 1.25, true)
			canvas.draw_circle(c, sz * 0.22, col)


static func draw_pill_icon(canvas: CanvasItem, bid: String, c: Vector2, sz: float, col: Color, lw: float) -> bool:
	## Compact crisp vector icons for top/bottom mobile utility pills (zero text clipping!).
	var w := maxf(1.2, lw)
	match bid:
		"pause":
			canvas.draw_line(c + Vector2(-sz * 0.28, -sz * 0.56), c + Vector2(-sz * 0.28, sz * 0.56), col, w * 1.45, true)
			canvas.draw_line(c + Vector2(sz * 0.28, -sz * 0.56), c + Vector2(sz * 0.28, sz * 0.56), col, w * 1.45, true)
			return true
		"map", "cs_map":
			canvas.draw_polyline(PackedVector2Array([
				c + Vector2(-sz * 0.64, -sz * 0.42), c + Vector2(-sz * 0.16, -sz * 0.58),
				c + Vector2(sz * 0.22, -sz * 0.36), c + Vector2(sz * 0.64, -sz * 0.52),
				c + Vector2(sz * 0.64, sz * 0.44), c + Vector2(sz * 0.22, sz * 0.58),
				c + Vector2(-sz * 0.16, sz * 0.36), c + Vector2(-sz * 0.64, sz * 0.52),
				c + Vector2(-sz * 0.64, -sz * 0.42)
			]), col, w, true)
			canvas.draw_line(c + Vector2(-sz * 0.16, -sz * 0.56), c + Vector2(-sz * 0.16, sz * 0.34), Color(col, 0.7), w * 0.85, true)
			return true
		"touch_cfg":
			canvas.draw_arc(c, sz * 0.48, 0.0, TAU, 14, col, w * 1.15, true)
			canvas.draw_circle(c, sz * 0.16, col)
			for i in 4:
				var d := Vector2.from_angle(float(i) * PI * 0.5)
				canvas.draw_line(c + d * sz * 0.48, c + d * sz * 0.76, col, w * 1.1, true)
			return true
		"gyro":
			canvas.draw_arc(c, sz * 0.60, 0.0, TAU, 16, col, w, true)
			canvas.draw_line(c + Vector2(-sz * 0.62, 0.0), c + Vector2(sz * 0.62, 0.0), Color(col, 0.75), w * 0.9, true)
			canvas.draw_circle(c, sz * 0.16, col)
			return true
		"br_bag":
			canvas.draw_rect(Rect2(c.x - sz * 0.48, c.y - sz * 0.28, sz * 0.96, sz * 0.82), col, false, w * 1.1)
			canvas.draw_arc(c + Vector2(0.0, -sz * 0.28), sz * 0.28, PI, TAU, 10, col, w, true)
			canvas.draw_line(c + Vector2(-sz * 0.44, sz * 0.08), c + Vector2(sz * 0.44, sz * 0.08), Color(col, 0.8), w * 0.9, true)
			return true
		"call_car":
			canvas.draw_polyline(PackedVector2Array([
				c + Vector2(-sz * 0.68, sz * 0.24), c + Vector2(-sz * 0.50, -sz * 0.26),
				c + Vector2(sz * 0.36, -sz * 0.26), c + Vector2(sz * 0.68, sz * 0.06),
				c + Vector2(sz * 0.68, sz * 0.24), c + Vector2(-sz * 0.68, sz * 0.24)
			]), col, w * 1.05, true)
			canvas.draw_circle(c + Vector2(-sz * 0.36, sz * 0.34), sz * 0.16, col)
			canvas.draw_circle(c + Vector2(sz * 0.36, sz * 0.34), sz * 0.16, col)
			return true
		"cs_buy", "cs_fullbuy":
			canvas.draw_polyline(PackedVector2Array([
				c + Vector2(-sz * 0.66, -sz * 0.44), c + Vector2(-sz * 0.38, -sz * 0.44),
				c + Vector2(-sz * 0.20, sz * 0.24), c + Vector2(sz * 0.56, sz * 0.24),
				c + Vector2(sz * 0.68, -sz * 0.22), c + Vector2(-sz * 0.30, -sz * 0.22)
			]), col, w * 1.05, true)
			canvas.draw_circle(c + Vector2(-sz * 0.12, sz * 0.48), sz * 0.13, col)
			canvas.draw_circle(c + Vector2(sz * 0.44, sz * 0.48), sz * 0.13, col)
			return true
		"score":
			canvas.draw_rect(Rect2(c.x - sz * 0.58, c.y - sz * 0.04, sz * 0.30, sz * 0.56), col)
			canvas.draw_rect(Rect2(c.x - sz * 0.15, c.y - sz * 0.48, sz * 0.30, sz * 1.00), col)
			canvas.draw_rect(Rect2(c.x + sz * 0.28, c.y + sz * 0.12, sz * 0.30, sz * 0.40), col)
			return true
		"garage":
			canvas.draw_line(c + Vector2(-sz * 0.54, sz * 0.54), c + Vector2(sz * 0.54, -sz * 0.54), col, w * 1.35, true)
			canvas.draw_arc(c + Vector2(sz * 0.40, -sz * 0.40), sz * 0.26, 0.2, TAU - 0.8, 10, col, w, true)
			return true
		"phone":
			canvas.draw_rect(Rect2(c.x - sz * 0.34, c.y - sz * 0.58, sz * 0.68, sz * 1.16), col, false, w * 1.1)
			canvas.draw_circle(c + Vector2(0.0, sz * 0.36), sz * 0.10, col)
			return true
		"photo":
			canvas.draw_rect(Rect2(c.x - sz * 0.60, c.y - sz * 0.34, sz * 1.20, sz * 0.78), col, false, w * 1.05)
			canvas.draw_circle(c + Vector2(0.0, sz * 0.05), sz * 0.22, col)
			return true
		"radio":
			canvas.draw_circle(c + Vector2(-sz * 0.24, sz * 0.28), sz * 0.22, col)
			canvas.draw_polyline(PackedVector2Array([
				c + Vector2(-sz * 0.04, sz * 0.24), c + Vector2(-sz * 0.04, -sz * 0.52), c + Vector2(sz * 0.54, -sz * 0.36)
			]), col, w * 1.15, true)
			return true
		"prone":
			canvas.draw_circle(c + Vector2(-sz * 0.44, -sz * 0.04), sz * 0.18, col)
			canvas.draw_line(c + Vector2(-sz * 0.22, sz * 0.12), c + Vector2(sz * 0.58, sz * 0.18), col, w * 1.35, true)
			canvas.draw_line(c + Vector2(-sz * 0.62, sz * 0.44), c + Vector2(sz * 0.62, sz * 0.44), Color(col, 0.7), w, true)
			return true
		"cs_skip":
			for ox: float in [-sz * 0.26, sz * 0.20]:
				canvas.draw_polyline(PackedVector2Array([
					c + Vector2(ox - sz * 0.18, -sz * 0.42), c + Vector2(ox + sz * 0.22, 0.0), c + Vector2(ox - sz * 0.18, sz * 0.42)
				]), col, w * 1.2, true)
			return true
		"cs_inspect":
			canvas.draw_arc(c + Vector2(0.0, sz * 0.26), sz * 0.68, PI * 1.18, PI * 1.82, 12, col, w * 1.1, true)
			canvas.draw_arc(c + Vector2(0.0, -sz * 0.26), sz * 0.68, PI * 0.18, PI * 0.82, 12, col, w * 1.1, true)
			canvas.draw_circle(c, sz * 0.22, col)
			return true
		"w_next":
			canvas.draw_line(c + Vector2(-sz * 0.56, -sz * 0.24), c + Vector2(sz * 0.50, -sz * 0.24), col, w * 1.15, true)
			canvas.draw_polyline(PackedVector2Array([
				c + Vector2(sz * 0.24, -sz * 0.50), c + Vector2(sz * 0.56, -sz * 0.24), c + Vector2(sz * 0.24, sz * 0.02)
			]), col, w * 1.15, true)
			canvas.draw_line(c + Vector2(sz * 0.56, sz * 0.28), c + Vector2(-sz * 0.50, sz * 0.28), Color(col, 0.82), w * 1.1, true)
			canvas.draw_polyline(PackedVector2Array([
				c + Vector2(-sz * 0.24, sz * 0.02), c + Vector2(-sz * 0.56, sz * 0.28), c + Vector2(-sz * 0.24, sz * 0.54)
			]), Color(col, 0.82), w * 1.1, true)
			return true
		_:
			return false
