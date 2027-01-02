class_name DressUpIcons
extends RefCounted

## Crisp pastel 2D vector icons for child-friendly UI cards, tabs, and playground buttons.
## Pure CanvasItem primitives (no external sprites needed).

static func draw_icon(canvas: CanvasItem, icon_id: String, center: Vector2, rad: float, primary := Color("ff6fa5"), accent := Color("ffd86b"), ink := Color("4a2e4b")) -> void:
	match icon_id:
		"none":
			canvas.draw_arc(center, rad * 0.72, 0.0, TAU, 20, Color(ink, 0.35), 2.0, true)
			canvas.draw_line(center + Vector2(-rad * 0.45, rad * 0.45), center + Vector2(rad * 0.45, -rad * 0.45), Color(ink, 0.45), 2.0, true)
		"char_muyu", "char_lingfeng", "tab_char":
			var hair_c := Color("ffd4e8") if icon_id == "char_muyu" else (Color("bff0ff") if icon_id == "char_lingfeng" else primary)
			canvas.draw_circle(center + Vector2(0.0, -rad * 0.05), rad * 0.72, hair_c)
			canvas.draw_circle(center + Vector2(0.0, rad * 0.08), rad * 0.48, Color("ffe2d4"))
			canvas.draw_circle(center + Vector2(-rad * 0.16, rad * 0.06), rad * 0.08, ink)
			canvas.draw_circle(center + Vector2(rad * 0.16, rad * 0.06), rad * 0.08, ink)
			canvas.draw_circle(center + Vector2(-rad * 0.25, rad * 0.20), rad * 0.09, Color("ff8aa8", 0.75))
			canvas.draw_circle(center + Vector2(rad * 0.25, rad * 0.20), rad * 0.09, Color("ff8aa8", 0.75))
			canvas.draw_arc(center + Vector2(0.0, rad * 0.20), rad * 0.14, 0.15 * PI, 0.85 * PI, 8, Color("e65a8a"), 1.6, true)
		"hair_short", "hair_twin", "hair_wave":
			canvas.draw_circle(center + Vector2(0.0, -rad * 0.10), rad * 0.54, primary)
			if icon_id == "hair_twin":
				canvas.draw_circle(center + Vector2(-rad * 0.62, rad * 0.18), rad * 0.30, primary)
				canvas.draw_circle(center + Vector2(rad * 0.62, rad * 0.18), rad * 0.30, primary)
			elif icon_id == "hair_wave":
				canvas.draw_circle(center + Vector2(-rad * 0.40, rad * 0.42), rad * 0.34, primary)
				canvas.draw_circle(center + Vector2(rad * 0.40, rad * 0.42), rad * 0.34, primary)
			canvas.draw_circle(center + Vector2(0.0, rad * 0.08), rad * 0.36, Color("ffe5d8"))
		"outfit_princess", "outfit_idol", "outfit_fairy", "outfit_bunny", "outfit_sailor", "tab_outfit":
			_draw_dress(canvas, icon_id, center, rad, primary, accent, ink)
		"acc_tiara":
			var pts := PackedVector2Array([
				center + Vector2(-rad * 0.78, rad * 0.36),
				center + Vector2(-rad * 0.64, -rad * 0.28),
				center + Vector2(-rad * 0.28, rad * 0.04),
				center + Vector2(0.0, -rad * 0.62),
				center + Vector2(rad * 0.28, rad * 0.04),
				center + Vector2(rad * 0.64, -rad * 0.28),
				center + Vector2(rad * 0.78, rad * 0.36),
			])
			canvas.draw_colored_polygon(pts, Color("ffd859"))
			canvas.draw_polyline(pts + PackedVector2Array([pts[0]]), Color("d4921c"), 1.6, true)
			canvas.draw_circle(center + Vector2(0.0, rad * 0.05), rad * 0.18, Color("ff4f93"))
		"acc_bunny", "acc_cat":
			canvas.draw_arc(center + Vector2(0.0, rad * 0.38), rad * 0.56, PI * 1.1, PI * 1.9, 14, primary, 2.4, true)
			if icon_id == "acc_bunny":
				for s in [-1.0, 1.0]:
					var e := center + Vector2(s * rad * 0.46, -rad * 0.24)
					canvas.draw_circle(e, rad * 0.27, primary)
					canvas.draw_arc(e, rad * 0.27, 0.0, TAU, 14, ink, 1.3, true)
					canvas.draw_circle(e + Vector2(s * 1.0, 2.0), rad * 0.14, Color("ff5c96"))
			else:
				for s in [-1.0, 1.0]:
					var tri := PackedVector2Array([
						center + Vector2(s * rad * 0.18, -rad * 0.02),
						center + Vector2(s * rad * 0.56, -rad * 0.64),
						center + Vector2(s * rad * 0.74, rad * 0.06),
					])
					canvas.draw_colored_polygon(tri, Color("fff4f8"))
					canvas.draw_polyline(tri + PackedVector2Array([tri[0]]), ink, 1.3, true)
				canvas.draw_circle(center + Vector2(-rad * 0.35, -rad * 0.04), rad * 0.15, Color("ffd24a"))
		"acc_bow", "wing_bow":
			var sc := 1.08 if icon_id == "wing_bow" else 0.94
			for s in [-1.0, 1.0]:
				var lobe := PackedVector2Array([
					center,
					center + Vector2(s * rad * 0.80 * sc, -rad * 0.48 * sc),
					center + Vector2(s * rad * 0.82 * sc, rad * 0.36 * sc),
				])
				canvas.draw_colored_polygon(lobe, primary)
				var tail := PackedVector2Array([
					center,
					center + Vector2(s * rad * 0.14 * sc, rad * 0.65 * sc),
					center + Vector2(s * rad * 0.50 * sc, rad * 0.52 * sc),
				])
				canvas.draw_colored_polygon(tail, primary.darkened(0.12))
			canvas.draw_circle(center, rad * 0.20 * sc, Color("fff8fc"))
		"acc_flower":
			for fi in 6:
				var a := float(fi) * (TAU / 6.0)
				var fp := center + Vector2(cos(a), sin(a)) * (rad * 0.44)
				var pcol := Color("ff7eb0") if fi % 2 == 0 else Color("ffe8f2")
				canvas.draw_circle(fp, rad * 0.25, pcol)
				canvas.draw_arc(fp, rad * 0.25, 0.0, TAU, 12, Color(ink, 0.55), 1.1, true)
			canvas.draw_circle(center, rad * 0.22, Color("ffc83b"))
		"acc_stars", "tab_star":
			_draw_star(canvas, center + Vector2(-rad * 0.18, -rad * 0.08), rad * 0.56, Color("ffe055"), Color("e39a19"))
			_draw_star(canvas, center + Vector2(rad * 0.38, rad * 0.30), rad * 0.34, Color("ffa6cc"), Color("e64986"))
		"acc_beret":
			var cap := PackedVector2Array([
				center + Vector2(-rad * 0.72, rad * 0.20),
				center + Vector2(-rad * 0.45, -rad * 0.46),
				center + Vector2(rad * 0.52, -rad * 0.40),
				center + Vector2(rad * 0.76, rad * 0.22),
			])
			canvas.draw_colored_polygon(cap, primary)
			canvas.draw_circle(center + Vector2(-rad * 0.08, -rad * 0.52), rad * 0.14, Color("fff2f8"))
			canvas.draw_line(center + Vector2(-rad * 0.68, rad * 0.22), center + Vector2(rad * 0.72, rad * 0.22), ink, 1.8, true)
		"acc_halo":
			canvas.draw_arc(center + Vector2(0.0, -rad * 0.18), rad * 0.62, 0.0, TAU, 24, Color("ffd84a"), 3.2, true)
			_draw_star(canvas, center + Vector2(0.0, rad * 0.30), rad * 0.28, Color("fff29c"), Color("ebb02d"))
		"wing_butterfly":
			for s in [-1.0, 1.0]:
				var wu := PackedVector2Array([
					center + Vector2(s * rad * 0.06, -rad * 0.04),
					center + Vector2(s * rad * 0.62, -rad * 0.62),
					center + Vector2(s * rad * 0.88, -rad * 0.24),
					center + Vector2(s * rad * 0.66, rad * 0.08),
				])
				canvas.draw_colored_polygon(wu, Color("7ee6ff"))
				canvas.draw_polyline(wu + PackedVector2Array([wu[0]]), Color("f0be58"), 1.6, true)
				canvas.draw_circle(center + Vector2(s * rad * 0.56, -rad * 0.30), rad * 0.14, Color("fff8fc"))
				var wl := PackedVector2Array([
					center + Vector2(s * rad * 0.06, rad * 0.04),
					center + Vector2(s * rad * 0.64, rad * 0.10),
					center + Vector2(s * rad * 0.50, rad * 0.58),
					center + Vector2(s * rad * 0.16, rad * 0.44),
				])
				canvas.draw_colored_polygon(wl, Color("ffa6da"))
				canvas.draw_polyline(wl + PackedVector2Array([wl[0]]), Color("f0be58"), 1.5, true)
			canvas.draw_rect(Rect2(center + Vector2(-2.2, -rad * 0.42), Vector2(4.4, rad * 0.84)), ink)
		"wing_angel":
			for s in [-1.0, 1.0]:
				var wp := PackedVector2Array([
					center + Vector2(s * rad * 0.08, rad * 0.05),
					center + Vector2(s * rad * 0.88, -rad * 0.58),
					center + Vector2(s * rad * 0.78, rad * 0.36),
					center + Vector2(s * rad * 0.24, rad * 0.32),
				])
				canvas.draw_colored_polygon(wp, Color("fff5fc"))
				var wi := PackedVector2Array([
					center + Vector2(s * rad * 0.16, rad * 0.06),
					center + Vector2(s * rad * 0.72, -rad * 0.38),
					center + Vector2(s * rad * 0.60, rad * 0.22),
				])
				canvas.draw_colored_polygon(wi, Color("ffdcf0"))
				canvas.draw_polyline(wp + PackedVector2Array([wp[0]]), Color("dfb868"), 1.7, true)
		"prop_wand":
			canvas.draw_line(center + Vector2(-rad * 0.42, rad * 0.54), center + Vector2(rad * 0.24, -rad * 0.18), Color("ff93c4"), 4.0, true)
			_draw_star(canvas, center + Vector2(rad * 0.28, -rad * 0.28), rad * 0.46, Color("ffe25a"), Color("db961c"))
		"prop_plush":
			for s in [-1.0, 1.0]:
				canvas.draw_circle(center + Vector2(s * rad * 0.36, -rad * 0.48), rad * 0.23, Color("ff99c2"))
				canvas.draw_arc(center + Vector2(s * rad * 0.36, -rad * 0.48), rad * 0.23, 0.0, TAU, 12, Color(ink, 0.55), 1.1, true)
			canvas.draw_circle(center + Vector2(0.0, rad * 0.12), rad * 0.54, Color("ffe3ee"))
			canvas.draw_arc(center + Vector2(0.0, rad * 0.12), rad * 0.54, 0.0, TAU, 18, Color(ink, 0.55), 1.3, true)
			canvas.draw_circle(center + Vector2(-rad * 0.18, rad * 0.08), rad * 0.09, ink)
			canvas.draw_circle(center + Vector2(rad * 0.18, rad * 0.08), rad * 0.09, ink)
			canvas.draw_circle(center + Vector2(0.0, rad * 0.22), rad * 0.09, Color("ff4f90"))
		"prop_parasol":
			var dome := PackedVector2Array([
				center + Vector2(-rad * 0.74, -rad * 0.02),
				center + Vector2(-rad * 0.42, -rad * 0.54),
				center + Vector2(0.0, -rad * 0.66),
				center + Vector2(rad * 0.42, -rad * 0.54),
				center + Vector2(rad * 0.74, -rad * 0.02),
			])
			canvas.draw_colored_polygon(dome, Color("9be0ff"))
			canvas.draw_line(center + Vector2(0.0, -rad * 0.66), center + Vector2(0.0, rad * 0.62), Color("d69d2c"), 2.6, true)
			canvas.draw_arc(center + Vector2(-rad * 0.14, rad * 0.62), rad * 0.14, 0.0, PI, 8, Color("d69d2c"), 2.4, true)
		"gift_box":
			var b := Rect2(center + Vector2(-rad * 0.62, -rad * 0.42), Vector2(rad * 1.24, rad * 1.02))
			canvas.draw_rect(b, primary)
			canvas.draw_rect(Rect2(b.position.x - 2.0, b.position.y - 2.0, b.size.x + 4.0, rad * 0.28), primary.lightened(0.16))
			canvas.draw_rect(Rect2(center.x - rad * 0.12, b.position.y - 2.0, rad * 0.24, b.size.y + 2.0), accent)
			canvas.draw_rect(Rect2(b.position.x, center.y - rad * 0.04, b.size.x, rad * 0.20), accent)
			canvas.draw_circle(center + Vector2(-rad * 0.22, -rad * 0.56), rad * 0.18, Color("ff4f90"))
			canvas.draw_circle(center + Vector2(rad * 0.22, -rad * 0.56), rad * 0.18, Color("ff4f90"))
		"bubble":
			canvas.draw_circle(center, rad * 0.72, Color("b4f0ff", 0.55))
			canvas.draw_arc(center, rad * 0.72, 0.0, TAU, 22, Color("ff8fc8"), 2.0, true)
			canvas.draw_circle(center + Vector2(-rad * 0.25, -rad * 0.25), rad * 0.18, Color(Color.WHITE, 0.85))
		"heart":
			for s in [-1.0, 1.0]:
				canvas.draw_circle(center + Vector2(s * rad * 0.28, -rad * 0.16), rad * 0.34, primary)
			var tri := PackedVector2Array([
				center + Vector2(-rad * 0.60, -rad * 0.04),
				center + Vector2(rad * 0.60, -rad * 0.04),
				center + Vector2(0.0, rad * 0.66),
			])
			canvas.draw_colored_polygon(tri, primary)
		"tab_color":
			var sw := [Color("ff78b0"), Color("ffd85a"), Color("6ce3c6"), Color("a77bff")]
			for si in 4:
				var a := float(si) * (PI * 0.5)
				canvas.draw_circle(center + Vector2(cos(a), sin(a)) * rad * 0.36, rad * 0.30, sw[si])
		"rainbow_ring":
			canvas.draw_arc(center + Vector2(0.0, rad * 0.20), rad * 0.72, PI, TAU, 16, Color("ff7eb2"), 3.2, true)
			canvas.draw_arc(center + Vector2(0.0, rad * 0.20), rad * 0.50, PI, TAU, 16, Color("ffe066"), 3.0, true)
			canvas.draw_arc(center + Vector2(0.0, rad * 0.20), rad * 0.28, PI, TAU, 14, Color("7ce2ff"), 2.8, true)
		"lock":
			var body := Rect2(center + Vector2(-rad * 0.48, -rad * 0.08), Vector2(rad * 0.96, rad * 0.76))
			canvas.draw_arc(center + Vector2(0.0, -rad * 0.14), rad * 0.30, PI, TAU, 12, Color("d4921c"), 2.2, true)
			canvas.draw_rect(body, Color("ffd859"))
			canvas.draw_rect(body, Color("c47d10"), false, 1.3)
			canvas.draw_circle(center + Vector2(0.0, rad * 0.26), rad * 0.14, Color("995c06"))
		"pet_bunny":
			for s in [-1.0, 1.0]:
				canvas.draw_circle(center + Vector2(s * rad * 0.28, -rad * 0.44), rad * 0.22, Color("ffe3f0"))
				canvas.draw_arc(center + Vector2(s * rad * 0.28, -rad * 0.44), rad * 0.22, 0.0, TAU, 12, Color(ink, 0.5), 1.1, true)
			canvas.draw_circle(center + Vector2(0.0, rad * 0.12), rad * 0.52, Color("fff8fc"))
			canvas.draw_arc(center + Vector2(0.0, rad * 0.12), rad * 0.52, 0.0, TAU, 16, Color(ink, 0.55), 1.3, true)
			canvas.draw_circle(center + Vector2(-rad * 0.18, rad * 0.06), rad * 0.08, ink)
			canvas.draw_circle(center + Vector2(rad * 0.18, rad * 0.06), rad * 0.08, ink)
			canvas.draw_circle(center + Vector2(0.0, rad * 0.46), rad * 0.15, Color("ff5c9c"))
		"pet_star":
			_draw_star(canvas, center, rad * 0.72, Color("ffe268"), Color("d49018"))
			canvas.draw_circle(center + Vector2(-rad * 0.15, -rad * 0.02), rad * 0.08, ink)
			canvas.draw_circle(center + Vector2(rad * 0.15, -rad * 0.02), rad * 0.08, ink)
		"pet_cat":
			for s in [-1.0, 1.0]:
				var ear := PackedVector2Array([
					center + Vector2(s * rad * 0.12, -rad * 0.26),
					center + Vector2(s * rad * 0.54, -rad * 0.68),
					center + Vector2(s * rad * 0.52, -rad * 0.04),
				])
				canvas.draw_colored_polygon(ear, Color("ffc4dd"))
			canvas.draw_circle(center + Vector2(0.0, rad * 0.14), rad * 0.52, Color("ffd6e7"))
			canvas.draw_circle(center + Vector2(-rad * 0.18, rad * 0.08), rad * 0.08, ink)
			canvas.draw_circle(center + Vector2(rad * 0.18, rad * 0.08), rad * 0.08, ink)
			canvas.draw_circle(center + Vector2(0.0, rad * 0.48), rad * 0.14, Color("ffd859"))
		"save_slot":
			var card := Rect2(center + Vector2(-rad * 0.52, -rad * 0.54), Vector2(rad * 1.04, rad * 1.08))
			canvas.draw_rect(card, Color("ffe3f0"))
			canvas.draw_rect(card, primary, false, 1.6)
			_draw_star(canvas, center + Vector2(0.0, rad * 0.06), rad * 0.34, accent, Color(ink, 0.45))
		"music_note":
			var n1 := center + Vector2(-rad * 0.28, rad * 0.34)
			var n2 := center + Vector2(rad * 0.28, rad * 0.22)
			canvas.draw_line(n1 + Vector2(rad * 0.14, 0.0), n1 + Vector2(rad * 0.14, -rad * 0.72), primary, 2.4, true)
			canvas.draw_line(n2 + Vector2(rad * 0.14, 0.0), n2 + Vector2(rad * 0.14, -rad * 0.68), primary, 2.4, true)
			canvas.draw_line(n1 + Vector2(rad * 0.14, -rad * 0.72), n2 + Vector2(rad * 0.14, -rad * 0.68), primary, 3.2, true)
			canvas.draw_circle(n1, rad * 0.20, primary)
			canvas.draw_circle(n2, rad * 0.20, primary)
		_:
			canvas.draw_circle(center, rad * 0.65, primary)
			canvas.draw_arc(center, rad * 0.65, 0.0, TAU, 18, Color(ink, 0.25), 1.6, true)


static func _draw_dress(canvas: CanvasItem, icon_id: String, c: Vector2, rad: float, primary: Color, accent: Color, ink: Color) -> void:
	var silk_hi := primary.lightened(0.32)
	var silk_sh := primary.darkened(0.20)
	# Puffed sleeves with highlight pearl sheen
	if icon_id in ["outfit_princess", "outfit_idol", "tab_outfit"]:
		for s in [-1.0, 1.0]:
			var sl_c := c + Vector2(s * rad * 0.44, -rad * 0.46)
			canvas.draw_circle(sl_c, rad * 0.21, silk_hi)
			canvas.draw_arc(sl_c, rad * 0.21, 0.0, TAU, 14, Color(silk_sh, 0.45), 1.2, true)
	# Corset Bodice + satin sweetheart V-sheen
	var bod := PackedVector2Array([
		c + Vector2(-rad * 0.34, -rad * 0.62),
		c + Vector2(rad * 0.34, -rad * 0.62),
		c + Vector2(rad * 0.26, -rad * 0.08),
		c + Vector2(-rad * 0.26, -rad * 0.08),
	])
	canvas.draw_colored_polygon(bod, primary.lightened(0.20) if icon_id == "outfit_sailor" else primary)
	var bod_hi := PackedVector2Array([
		c + Vector2(-rad * 0.16, -rad * 0.56),
		c + Vector2(rad * 0.16, -rad * 0.56),
		c + Vector2(rad * 0.10, -rad * 0.14),
		c + Vector2(-rad * 0.10, -rad * 0.14),
	])
	canvas.draw_colored_polygon(bod_hi, Color(Color.WHITE, 0.28))
	# Layered Skirt silhouette by dress style
	var skirt_w := 0.86 if icon_id == "outfit_princess" else (0.72 if icon_id == "outfit_fairy" else 0.64)
	var hem_tip := 0.78 if icon_id == "outfit_fairy" else 0.68
	var sk := PackedVector2Array([
		c + Vector2(-rad * 0.28, -rad * 0.08),
		c + Vector2(rad * 0.28, -rad * 0.08),
		c + Vector2(rad * skirt_w, rad * 0.68),
		c + Vector2(0.0, rad * hem_tip),
		c + Vector2(-rad * skirt_w, rad * 0.68),
	])
	canvas.draw_colored_polygon(sk, primary)
	# Multi-fold silk pleats converging at the waist for real fabric depth
	for pi in 5:
		var t := (float(pi) - 2.0) * 0.36
		var top_p := c + Vector2(t * rad * 0.26, -rad * 0.06)
		var bot_p := c + Vector2(t * rad * skirt_w * 0.82, rad * (0.66 if pi != 2 else hem_tip - 0.02))
		canvas.draw_line(top_p, bot_p, Color(silk_hi if pi % 2 == 1 else silk_sh, 0.55), 2.2, true)
	# Scalloped lace hem puffs
	for li in 7:
		var lt := lerpf(-0.76, 0.76, float(li) / 6.0)
		var lc := c + Vector2(lt * rad * skirt_w, rad * lerpf(0.64, hem_tip - 0.02, 1.0 - absf(lt)))
		canvas.draw_circle(lc, rad * 0.13, Color(Color.WHITE, 0.68))
	canvas.draw_polyline(sk + PackedVector2Array([sk[0]]), Color(silk_sh, 0.62), 1.5, true)
	if icon_id == "outfit_sailor":
		var col := PackedVector2Array([
			c + Vector2(-rad * 0.38, -rad * 0.62),
			c + Vector2(rad * 0.38, -rad * 0.62),
			c + Vector2(0.0, -rad * 0.16),
		])
		canvas.draw_colored_polygon(col, Color("3c6ed8"))
		canvas.draw_circle(c + Vector2(0.0, -rad * 0.22), rad * 0.13, accent)
	elif icon_id == "outfit_bunny":
		for s in [-1.0, 1.0]:
			canvas.draw_circle(c + Vector2(s * rad * 0.14, -rad * 0.72), rad * 0.14, Color("fff4f8"))
		canvas.draw_circle(c + Vector2(0.0, -rad * 0.32), rad * 0.18, Color("fff8fc"))
	else:
		# Satin waist ribbon + pearl star brooch
		canvas.draw_line(c + Vector2(-rad * 0.32, -rad * 0.08), c + Vector2(rad * 0.32, -rad * 0.08), accent, 3.0, true)
		_draw_star(canvas, c + Vector2(0.0, -rad * 0.08), rad * 0.15, Color("fff6cf"), Color(ink, 0.45))


static func _draw_star(canvas: CanvasItem, center: Vector2, r_out: float, fill: Color, border: Color) -> void:
	var pts := PackedVector2Array()
	var r_in := r_out * 0.46
	for i in 10:
		var a := -PI * 0.5 + float(i) * (TAU / 10.0)
		var rr := r_out if i % 2 == 0 else r_in
		pts.append(center + Vector2(cos(a), sin(a)) * rr)
	canvas.draw_colored_polygon(pts, fill)
	canvas.draw_polyline(pts + PackedVector2Array([pts[0]]), border, 1.4, true)
